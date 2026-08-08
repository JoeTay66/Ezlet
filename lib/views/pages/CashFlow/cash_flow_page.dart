import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/data/currency.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/services/currency_service.dart';
import 'package:fyptest1/views/widgets/transaction_item.dart';
import 'dart:math';

// ── Category model ────────────────────────────────────────────────────────────
class _CategoryData {
  final String name;
  double amount;
  int count;
  final Color color;
  final IconData icon;
  final List<Map<String, dynamic>> transactions;

  _CategoryData(this.name, this.amount, this.count, this.color, this.icon,
      this.transactions);
}

class CashFlowPage extends StatefulWidget {
  final int userId;
  final String baseCurrency;
  final DateTime? userCreatedAt;

  const CashFlowPage({
    super.key,
    required this.userId,
    required this.baseCurrency,
    this.userCreatedAt,
  });

  @override
  State<CashFlowPage> createState() => _CashFlowPageState();
}

class _CashFlowPageState extends State<CashFlowPage> {
  bool _isLoading = true;
  bool _isMoneyOut = true;

  // ✅ Default to current month (not null/All)
  late DateTime? _selectedMonth;
  late int _selectedYear;

  List<Map<String, dynamic>> _allTransactions = [];
  List<_CategoryData> _chartData = [];
  double _totalAmount = 0.0;

  String _selectedCurrency = 'ALL';
  List<String> _availableCurrencies = [];
  Map<String, double> _exchangeRates = {};

  // ── Category definitions ──────────────────────────────────────────────────
  static const Map<String, Color> _categoryColors = {
    'Food & Drink': Color(0xFFF43F5E),
    'Transport': Color(0xFF3B82F6),
    'Shopping': Color(0xFF8B5CF6),
    'Entertainment': Color(0xFFF59E0B),
    'Services': Color(0xFF06B6D4),
    'Transfer': Color(0xFF10B981),
    'Reload': Color(0xFFEC4899),
    'Others': Color(0xFF6B7280),
  };

  static const Map<String, IconData> _categoryIcons = {
    'Food & Drink': Icons.restaurant,
    'Transport': Icons.directions_car,
    'Shopping': CupertinoIcons.bag_fill,
    'Entertainment': CupertinoIcons.film_fill,
    'Services': CupertinoIcons.wrench_fill,
    'Transfer': CupertinoIcons.arrow_right_arrow_left_circle_fill,
    'Reload': CupertinoIcons.creditcard_fill,
    'Others': CupertinoIcons.ellipsis_circle_fill,
  };

  String _categorise(Map<String, dynamic> tx) {
    final type = (tx['transaction_type'] ?? '').toString().toLowerCase();
    final desc = (tx['description'] ?? '').toString().toLowerCase();

    if (type == 'deposit' ||
        desc.contains('reload') ||
        desc.contains('top-up') ||
        desc.contains('topup') ||
        desc.contains('stripe') ||
        desc.contains('add money')) {
      return 'Reload';
    }

    if (type == 'transfer_in' || type == 'transfer_out') return 'Transfer';
    if (type == 'conversion') return 'Transfer';

    const foodKw = [
      'food', 'drink', 'cafe', 'coffee', 'restaurant', 'mamak', 'makan',
      'burger', 'pizza', 'kfc', 'mcdonalds', 'mcd', 'subway', 'sushi',
      'nasi', 'mee', 'roti', 'teh', 'boba', 'bubble tea', 'bakery',
      'grocery', 'market', 'supermarket', 'mydin', 'tesco', 'aeon',
      'jaya grocer', 'village grocer', 'giant', 'lotus', 'billion',
    ];
    if (foodKw.any((k) => desc.contains(k))) return 'Food & Drink';

    const transportKw = [
      'grab', 'uber', 'taxi', 'bus', 'train', 'lrt', 'mrt', 'ktm',
      'monorail', 'rapidkl', 'touch n go', 'tng', 'parking', 'toll',
      'petrol', 'shell', 'petronas', 'petron', 'caltex', 'fuel',
    ];
    if (transportKw.any((k) => desc.contains(k))) return 'Transport';

    const entertainKw = [
      'cinema', 'movie', 'film', 'gsc', 'tgv', 'mbo', 'netflix',
      'spotify', 'youtube', 'game', 'steam', 'playstation', 'xbox',
      'concert', 'ticket', 'event', 'theme park',
    ];
    if (entertainKw.any((k) => desc.contains(k))) return 'Entertainment';

    const serviceKw = [
      'service', 'bill', 'utility', 'electricity', 'water', 'internet',
      'unifi', 'maxis', 'celcom', 'digi', 'umobile', 'broadband',
      'insurance', 'hospital', 'clinic', 'doctor', 'pharmacy', 'medical',
      'subscription', 'fee', 'charge', 'repair', 'maintenance',
    ];
    if (serviceKw.any((k) => desc.contains(k))) return 'Services';

    const shoppingKw = [
      'shop', 'store', 'mall', 'online', 'lazada', 'shopee', 'zalora',
      'fashion', 'clothes', 'shoes', 'electronics', 'apple', 'samsung',
      'ikea', 'hardware', 'book', 'stationery',
    ];
    if (shoppingKw.any((k) => desc.contains(k))) return 'Shopping';

    return 'Others';
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    // ✅ Default to current month
    _selectedMonth = DateTime(now.year, now.month);
    _selectedYear = now.year;
    _loadData();
  }

  int get _startYear {
    if (widget.userCreatedAt != null) return widget.userCreatedAt!.year;
    return DateTime.now().year;
  }

  List<int> get _availableYears {
    final now = DateTime.now().year;
    return List.generate(now - _startYear + 1, (i) => _startYear + i);
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        ApiService.getUserTransactions(widget.userId, limit: 500),
        CurrencyService.getExchangeRates(widget.baseCurrency)
            .catchError((_) => <String, double>{}),
      ]);

      final transactions = results[0] as List<Map<String, dynamic>>;
      final rates = results[1] as Map<String, double>;

      final Set<String> currencies = {widget.baseCurrency};
      for (var t in transactions) {
        if (t['currency_code'] != null) currencies.add(t['currency_code']);
      }

      setState(() {
        _allTransactions = transactions;
        _exchangeRates = rates;
        _availableCurrencies = currencies.toList();
      });
      _processData();
    } catch (e) {
      debugPrint('Error loading cash flow data: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _processData() {
    final Map<String, _CategoryData> grouped = {};
    _totalAmount = 0.0;
    final now = DateTime.now();

    for (var t in _allTransactions) {
      DateTime tDate;
      try {
        tDate = DateTime.parse(
                t['created_at']?.toString() ?? now.toIso8601String())
            .toLocal();
      } catch (_) {
        tDate = now;
      }

      // ── Year filter ──────────────────────────────────────────────────
      if (tDate.year != _selectedYear) continue;

      // ── Month filter: null = All months in year ──────────────────────
      if (_selectedMonth != null && tDate.month != _selectedMonth!.month) {
        continue;
      }

      // ── Currency filter ──────────────────────────────────────────────
      final String txCurrency = t['currency_code'] ?? widget.baseCurrency;
      if (_selectedCurrency != 'ALL' && txCurrency != _selectedCurrency) {
        continue;
      }

      // ── Amount conversion ────────────────────────────────────────────
      double rawAmount = (t['amount'] as num?)?.toDouble() ?? 0.0;
      double convertedAmount = rawAmount.abs();

      if (_selectedCurrency == 'ALL' && txCurrency != widget.baseCurrency) {
        final rate = _exchangeRates[txCurrency] ?? 1.0;
        convertedAmount = rawAmount.abs() / (rate > 0 ? rate : 1.0);
      }

      // ── Direction filter ─────────────────────────────────────────────
      final String type = t['transaction_type']?.toString().toLowerCase() ?? '';
      final String descLower = (t['description'] ?? '').toString().toLowerCase();

      final bool isCredit = type == 'deposit' ||
          type == 'transfer_in' ||
          (type == 'conversion' && descLower.contains('| from:'));

      if (_isMoneyOut && isCredit) continue;
      if (!_isMoneyOut && !isCredit) continue;

      // ── Categorise ───────────────────────────────────────────────────
      final String cat = _categorise(t);

      if (grouped.containsKey(cat)) {
        grouped[cat]!.amount += convertedAmount;
        grouped[cat]!.count += 1;
        grouped[cat]!.transactions.add(t);
      } else {
        grouped[cat] = _CategoryData(
          cat,
          convertedAmount,
          1,
          _categoryColors[cat]!,
          _categoryIcons[cat]!,
          [t],
        );
      }
      _totalAmount += convertedAmount;
    }

    setState(() {
      _chartData = grouped.values.toList()
        ..sort((a, b) => b.amount.compareTo(a.amount));
    });
  }

  // ── TNG-style month/year picker ───────────────────────────────────────────
  void _showMonthYearPicker() {
    final now = DateTime.now();
    int sheetYear = _selectedYear;
    int? sheetMonth = _selectedMonth?.month; // null = All

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setS) {
          final years = _availableYears;

          List<int?> months = [null]; // null = All
          final int maxMonth = sheetYear == now.year ? now.month : 12;
          for (int m = 1; m <= maxMonth; m++) months.add(m);

          const mNames = [
            'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
            'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
          ];

          return Container(
            height: MediaQuery.of(ctx).size.height * 0.55,
            decoration: BoxDecoration(
              color: AppColors.getSurfaceColor(context),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(
              children: [
                const SizedBox(height: 12),
                Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.getDividerColor(context),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Select Period',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.getTextPrimaryColor(context))),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancel',
                            style: TextStyle(color: AppColors.primaryPink)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: Row(
                    children: [
                      // ── Left: Month list ─────────────────────────
                      Expanded(
                        child: ListView.builder(
                          itemCount: months.length,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemBuilder: (_, i) {
                            final m = months[i];
                            final label = m == null ? 'All' : mNames[m - 1];
                            final isSelected = sheetMonth == m;
                            return GestureDetector(
                              onTap: () => setS(() => sheetMonth = m),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    vertical: 14, horizontal: 24),
                                decoration: BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(
                                        color: AppColors.getDividerColor(context)
                                            .withOpacity(0.3)),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(label,
                                        style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: isSelected
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: isSelected
                                                ? AppColors.primaryPink
                                                : AppColors.getTextPrimaryColor(context))),
                                    if (isSelected)
                                      const Icon(CupertinoIcons.checkmark,
                                          color: AppColors.primaryPink, size: 16),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      VerticalDivider(
                          width: 1,
                          color: AppColors.getDividerColor(context)),
                      // ── Right: Year list ─────────────────────────
                      SizedBox(
                        width: 120,
                        child: ListView.builder(
                          itemCount: years.length,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemBuilder: (_, i) {
                            final y = years[i];
                            final isSelected = sheetYear == y;
                            return GestureDetector(
                              onTap: () {
                                setS(() {
                                  sheetYear = y;
                                  final maxM = y == now.year ? now.month : 12;
                                  if (sheetMonth != null && sheetMonth! > maxM) {
                                    sheetMonth = null;
                                  }
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    vertical: 14, horizontal: 16),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.primaryPink.withOpacity(0.1)
                                      : Colors.transparent,
                                  border: Border(
                                    bottom: BorderSide(
                                        color: AppColors.getDividerColor(context)
                                            .withOpacity(0.3)),
                                  ),
                                ),
                                child: Text('$y',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: isSelected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: isSelected
                                            ? AppColors.primaryPink
                                            : AppColors.getTextPrimaryColor(context))),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                    child: SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryPink,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(26)),
                          elevation: 0,
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          setState(() {
                            _selectedYear = sheetYear;
                            _selectedMonth = sheetMonth == null
                                ? null
                                : DateTime(sheetYear, sheetMonth!);
                            _processData();
                          });
                        },
                        child: const Text('Confirm',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        });
      },
    );
  }

  String get _periodLabel {
    const mNames = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    if (_selectedMonth == null) return 'All $_selectedYear';
    return '${mNames[_selectedMonth!.month - 1]} $_selectedYear';
  }

  void _showCurrencyPicker() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.getSurfaceColor(context),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.75),
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48, height: 5,
                decoration: BoxDecoration(
                    color: AppColors.getDividerColor(context).withOpacity(0.5),
                    borderRadius: BorderRadius.circular(10)),
              ),
              const SizedBox(height: 20),
              Align(
                alignment: Alignment.centerLeft,
                child: Text('Filter by Currency',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.getTextPrimaryColor(context))),
              ),
              const SizedBox(height: 20),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      _buildCurrencyOption(ctx, 'ALL', 'All (in ${widget.baseCurrency})'),
                      ..._availableCurrencies.map((c) => _buildCurrencyOption(ctx, c, c)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCurrencyOption(BuildContext ctx, String value, String label) {
    final bool isSelected = _selectedCurrency == value;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedCurrency = value;
          _processData();
        });
        Navigator.pop(ctx);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primaryPink.withOpacity(0.08)
              : AppColors.getCardColor(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: isSelected
                  ? AppColors.primaryPink.withOpacity(0.5)
                  : AppColors.getDividerColor(context).withOpacity(0.3),
              width: isSelected ? 1.5 : 1),
        ),
        child: Row(
          children: [
            Container(
              width: 40, height: 40,
              decoration: BoxDecoration(
                color: (value == 'ALL' && isSelected)
                    ? AppColors.primaryPink
                    : (value == 'ALL'
                        ? Theme.of(context).colorScheme.surfaceContainerHighest
                        : Colors.transparent),
                shape: BoxShape.circle,
              ),
              child: value == 'ALL'
                  ? Icon(CupertinoIcons.globe,
                      color: isSelected
                          ? Colors.white
                          : AppColors.getTextSecondaryColor(context),
                      size: 20)
                  : ClipOval(
                      child: Image.asset(CurrencyData.getCurrencyFlag(value),
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Icon(CupertinoIcons.flag,
                              color: AppColors.getTextSecondaryColor(context)))),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(label,
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: isSelected
                          ? AppColors.primaryPink
                          : AppColors.getTextPrimaryColor(context))),
            ),
            if (isSelected)
              const Icon(CupertinoIcons.checkmark_alt_circle_fill,
                  color: AppColors.primaryPink, size: 24),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final displayCurrency =
        _selectedCurrency == 'ALL' ? widget.baseCurrency : _selectedCurrency;

    return Scaffold(
      backgroundColor: AppColors.getBackgroundColor(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(CupertinoIcons.back,
              color: AppColors.getTextPrimaryColor(context)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Cash Flow',
            style: TextStyle(
                color: AppColors.getTextPrimaryColor(context),
                fontWeight: FontWeight.w800,
                fontSize: 18)),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: _showCurrencyPicker,
            child: Text(
                _selectedCurrency == 'ALL' ? 'All' : _selectedCurrency,
                style: const TextStyle(
                    color: AppColors.primaryPink,
                    fontWeight: FontWeight.w700,
                    fontSize: 15)),
          )
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryPink))
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
                  child: Column(
                    children: [
                      GestureDetector(
                        onTap: _showMonthYearPicker,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerHighest
                                .withOpacity(0.5),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(CupertinoIcons.calendar,
                                  color: AppColors.primaryPink, size: 18),
                              const SizedBox(width: 8),
                              Text(_periodLabel,
                                  style: TextStyle(
                                      color: AppColors.getTextPrimaryColor(context),
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15)),
                              const SizedBox(width: 6),
                              Icon(CupertinoIcons.chevron_down,
                                  color: AppColors.getTextSecondaryColor(context),
                                  size: 14),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        height: 48,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest
                              .withOpacity(0.5),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          children: [
                            Expanded(child: _buildToggle('Money out', _isMoneyOut)),
                            Expanded(child: _buildToggle('Money in', !_isMoneyOut)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      children: [
                        if (_totalAmount > 0)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 16),
                            child: SizedBox(
                              height: 320,
                              child: CustomPaint(
                                painter: _LabelledDonutPainter(
                                  data: _chartData,
                                  total: _totalAmount,
                                  centerLabel: _isMoneyOut
                                      ? 'Total Spent'
                                      : 'Total Received',
                                  centerAmount:
                                      '$displayCurrency ${_totalAmount.toStringAsFixed(2)}',
                                  textColor:
                                      AppColors.getTextPrimaryColor(context),
                                  secondaryTextColor:
                                      AppColors.getTextSecondaryColor(context),
                                ),
                                child: const SizedBox.expand(),
                              ),
                            ),
                          )
                        else
                          SizedBox(
                            height: 220,
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(CupertinoIcons.chart_pie,
                                      size: 48,
                                      color: AppColors.getDividerColor(context)),
                                  const SizedBox(height: 12),
                                  Text(
                                      'No ${_isMoneyOut ? 'expenses' : 'income'} this period',
                                      style: TextStyle(
                                          color: AppColors.getTextSecondaryColor(
                                              context),
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                          ),
                        if (_chartData.isNotEmpty)
                          ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 24, vertical: 8),
                            itemCount: _chartData.length,
                            itemBuilder: (context, index) {
                              final item = _chartData[index];
                              final pct = (item.amount / _totalAmount) * 100;
                              return GestureDetector(
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => CategoryTransactionsPage(
                                      categoryName: item.name,
                                      transactions: item.transactions,
                                      selectedCurrency: _selectedCurrency,
                                      baseCurrency: widget.baseCurrency,
                                      exchangeRates: _exchangeRates,
                                      isMoneyOut: _isMoneyOut,
                                      periodLabel: _periodLabel,
                                      // ✅ Pass selected month so detail page knows the context
                                      selectedMonth: _selectedMonth,
                                      selectedYear: _selectedYear,
                                    ),
                                  ),
                                ),
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 16),
                                  padding: const EdgeInsets.all(18),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        AppColors.primaryPink.withOpacity(0.06),
                                        AppColors.getCardColor(context),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(
                                        color: AppColors.primaryPink
                                            .withOpacity(0.2)),
                                    boxShadow: [
                                      BoxShadow(
                                          color: AppColors.primaryPink
                                              .withOpacity(0.06),
                                          blurRadius: 10,
                                          offset: const Offset(0, 4)),
                                    ],
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 52, height: 52,
                                        decoration: BoxDecoration(
                                            color: item.color.withOpacity(0.12),
                                            shape: BoxShape.circle),
                                        child: Icon(item.icon,
                                            color: item.color, size: 24),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.spaceBetween,
                                              children: [
                                                Text(item.name,
                                                    style: TextStyle(
                                                        fontSize: 16,
                                                        fontWeight: FontWeight.w700,
                                                        color: AppColors.getTextPrimaryColor(context))),
                                                Row(children: [
                                                  Text(
                                                      '$displayCurrency ${item.amount.toStringAsFixed(2)}',
                                                      style: TextStyle(
                                                          fontSize: 15,
                                                          fontWeight: FontWeight.w800,
                                                          color: AppColors.getTextPrimaryColor(context))),
                                                  const SizedBox(width: 4),
                                                  Icon(CupertinoIcons.chevron_right,
                                                      size: 13,
                                                      color: AppColors.getTextSecondaryColor(context)
                                                          .withOpacity(0.6)),
                                                ]),
                                              ],
                                            ),
                                            const SizedBox(height: 5),
                                            Text(
                                                '${item.count} transaction${item.count > 1 ? 's' : ''}  •  ${pct.toStringAsFixed(1)}%',
                                                style: TextStyle(
                                                    fontSize: 13,
                                                    color: AppColors.getTextSecondaryColor(context),
                                                    fontWeight: FontWeight.w500)),
                                            const SizedBox(height: 10),
                                            Container(
                                              height: 6,
                                              width: double.infinity,
                                              decoration: BoxDecoration(
                                                  color: AppColors.getDividerColor(context)
                                                      .withOpacity(0.5),
                                                  borderRadius: BorderRadius.circular(3)),
                                              child: FractionallySizedBox(
                                                alignment: Alignment.centerLeft,
                                                widthFactor: item.amount / _totalAmount,
                                                child: Container(
                                                  decoration: BoxDecoration(
                                                    color: item.color,
                                                    borderRadius: BorderRadius.circular(3),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildToggle(String title, bool isSelected) {
    return GestureDetector(
      onTap: () => setState(() {
        _isMoneyOut = title == 'Money out';
        _processData();
      }),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryPink : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            color: isSelected
                ? Colors.white
                : AppColors.getTextSecondaryColor(context),
          ),
        ),
      ),
    );
  }
}

// ── Donut painter ─────────────────────────────────────────────────────────────
class _LabelledDonutPainter extends CustomPainter {
  final List<_CategoryData> data;
  final double total;
  final String centerLabel;
  final String centerAmount;
  final Color textColor;
  final Color secondaryTextColor;

  _LabelledDonutPainter({
    required this.data,
    required this.total,
    required this.centerLabel,
    required this.centerAmount,
    required this.textColor,
    required this.secondaryTextColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (total == 0) return;

    final cx = size.width / 2;
    final cy = size.height / 2;
    final outerR = min(cx, cy) - 60;
    const strokeW = 22.0;
    final arcRect = Rect.fromCircle(
        center: Offset(cx, cy), radius: outerR - strokeW / 2);

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.butt
      ..isAntiAlias = true;

    double startAngle = -pi / 2;
    final List<double> sweeps = [];
    final List<double> midAngles = [];

    for (var item in data) {
      final sweep = (item.amount / total) * 2 * pi;
      sweeps.add(sweep);
      midAngles.add(startAngle + sweep / 2);
      arcPaint.color = item.color;
      canvas.drawArc(arcRect, startAngle, sweep, false, arcPaint);
      startAngle += sweep;
    }

    final labelPainter = TextPainter(
      text: TextSpan(
        text: centerLabel,
        style: TextStyle(
            color: secondaryTextColor,
            fontSize: 12,
            fontWeight: FontWeight.w600),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    labelPainter.paint(
      canvas,
      Offset(cx - labelPainter.width / 2, cy - labelPainter.height - 4),
    );

    final amtPainter = TextPainter(
      text: TextSpan(
        text: centerAmount,
        style: TextStyle(
            color: textColor, fontSize: 16, fontWeight: FontWeight.w900),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: outerR * 1.6);
    amtPainter.paint(
      canvas,
      Offset(cx - amtPainter.width / 2, cy + 4),
    );

    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..isAntiAlias = true;

    for (int i = 0; i < data.length; i++) {
      final sweep = sweeps[i];
      if (sweep / (2 * pi) < 0.05) continue;

      final mid = midAngles[i];
      final item = data[i];
      final pct = (item.amount / total * 100);

      final arcEdge = Offset(
        cx + outerR * cos(mid),
        cy + outerR * sin(mid),
      );
      final elbowDist = outerR + 18;
      final elbow = Offset(
        cx + elbowDist * cos(mid),
        cy + elbowDist * sin(mid),
      );
      final isRight = cos(mid) >= 0;
      final textEndX = isRight ? elbow.dx + 12 : elbow.dx - 12;
      final textEnd = Offset(textEndX, elbow.dy);

      linePaint.color = item.color.withOpacity(0.8);
      final path = Path()
        ..moveTo(arcEdge.dx, arcEdge.dy)
        ..lineTo(elbow.dx, elbow.dy)
        ..lineTo(textEnd.dx, textEnd.dy);
      canvas.drawPath(path, linePaint);
      canvas.drawCircle(
          elbow, 3, Paint()..color = item.color..isAntiAlias = true);

      final label = '${item.name}\n${pct.toStringAsFixed(1)}%';
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
              color: item.color,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              height: 1.3),
        ),
        textAlign: isRight ? TextAlign.left : TextAlign.right,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 70);

      final labelX = isRight ? textEnd.dx + 4 : textEnd.dx - tp.width - 4;
      final labelY = textEnd.dy - tp.height / 2;
      tp.paint(canvas, Offset(labelX, labelY));
    }
  }

  @override
  bool shouldRepaint(covariant _LabelledDonutPainter old) =>
      old.data != data || old.total != total;
}

// ═══════════════════════════════════════════════════════════════════════════════
// ── Category detail page with custom calendar date range picker ────────────────
// ═══════════════════════════════════════════════════════════════════════════════

class CategoryTransactionsPage extends StatefulWidget {
  final String categoryName;
  final List<Map<String, dynamic>> transactions;
  final String selectedCurrency;
  final String baseCurrency;
  final Map<String, double> exchangeRates;
  final bool isMoneyOut;
  final String periodLabel;
  final DateTime? selectedMonth; // null = All months
  final int selectedYear;

  const CategoryTransactionsPage({
    super.key,
    required this.categoryName,
    required this.transactions,
    required this.selectedCurrency,
    required this.baseCurrency,
    required this.exchangeRates,
    required this.isMoneyOut,
    required this.periodLabel,
    required this.selectedMonth,
    required this.selectedYear,
  });

  @override
  State<CategoryTransactionsPage> createState() =>
      _CategoryTransactionsPageState();
}

class _CategoryTransactionsPageState extends State<CategoryTransactionsPage> {
  late DateTime _filterStart;
  late DateTime _filterEnd;

  // For calendar grid (only used in specific-month mode)
  late int _daysInMonth;
  late int _firstWeekday;

  // Whether we're in "All months" mode
  bool get _isAllMode => widget.selectedMonth == null;

  @override
  void initState() {
    super.initState();

    if (_isAllMode) {
      // All mode: show entire year range
      _filterStart = DateTime(widget.selectedYear, 1, 1);
      _filterEnd = DateTime(widget.selectedYear, 12, 31, 23, 59, 59);
    } else {
      final y = widget.selectedMonth!.year;
      final m = widget.selectedMonth!.month;
      _daysInMonth = DateTime(y, m + 1, 0).day;
      _firstWeekday = DateTime(y, m, 1).weekday % 7;

      if (widget.transactions.isEmpty) {
        _filterStart = DateTime(y, m, 1);
        _filterEnd = DateTime(y, m, _daysInMonth, 23, 59, 59);
      } else {
        final dates = widget.transactions
            .map((t) => DateTime.parse(
                    t['created_at']?.toString() ??
                        DateTime.now().toIso8601String())
                .toLocal())
            .toList()
          ..sort();
        _filterStart =
            DateTime(dates.first.year, dates.first.month, dates.first.day);
        _filterEnd = DateTime(
            dates.last.year, dates.last.month, dates.last.day, 23, 59, 59);
      }
    }
  }

  // ── Calendar date range picker (only shown in specific-month mode) ──────────
  void _showCustomDateRangePicker() {
    if (_isAllMode) return; // No calendar in All mode

    DateTime tempStart = _filterStart;
    DateTime tempEnd = _filterEnd;
    bool isSelectingEnd = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.getSurfaceColor(context),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (ctx) {
        return StatefulBuilder(builder: (context, setModalState) {
          String formatDate(DateTime d) {
            const mths = [
              'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
              'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
            ];
            return '${d.day} ${mths[d.month - 1]} ${d.year.toString().substring(2)}';
          }

          void onDayTapped(int day) {
            final tappedDate = DateTime(
                widget.selectedMonth!.year, widget.selectedMonth!.month, day);

            setModalState(() {
              if (!isSelectingEnd) {
                tempStart = tappedDate;
                tempEnd = DateTime(
                    tappedDate.year, tappedDate.month, tappedDate.day, 23, 59, 59);
                isSelectingEnd = true;
              } else {
                if (tappedDate.isBefore(tempStart)) {
                  tempStart = tappedDate;
                  tempEnd = DateTime(
                      tappedDate.year, tappedDate.month, tappedDate.day, 23, 59, 59);
                } else {
                  tempEnd = DateTime(
                      tappedDate.year, tappedDate.month, tappedDate.day, 23, 59, 59);
                  isSelectingEnd = false;
                }
              }
            });
          }

          const mNames = [
            'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
            'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
          ];

          return Container(
            height: 580,
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Custom date range',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.getTextPrimaryColor(context))),
                const SizedBox(height: 24),
                // ── Start / End selectors ────────────────────────────────
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        decoration: BoxDecoration(
                          color: !isSelectingEnd
                              ? AppColors.primaryPink.withOpacity(0.15)
                              : AppColors.getCardColor(context),
                          border: Border.all(
                              color: !isSelectingEnd
                                  ? AppColors.primaryPink
                                  : AppColors.getDividerColor(context)),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignment: Alignment.center,
                        child: Text(formatDate(tempStart),
                            style: TextStyle(
                                color: !isSelectingEnd
                                    ? AppColors.primaryPink
                                    : AppColors.getTextPrimaryColor(context),
                                fontWeight: FontWeight.w600,
                                fontSize: 15)),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Text('–',
                          style:
                              TextStyle(color: Colors.grey, fontSize: 16)),
                    ),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        decoration: BoxDecoration(
                          color: isSelectingEnd
                              ? AppColors.primaryPink.withOpacity(0.15)
                              : AppColors.getCardColor(context),
                          border: Border.all(
                              color: isSelectingEnd
                                  ? AppColors.primaryPink
                                  : AppColors.getDividerColor(context)),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignment: Alignment.center,
                        child: Text(formatDate(tempEnd),
                            style: TextStyle(
                                color: isSelectingEnd
                                    ? AppColors.primaryPink
                                    : AppColors.getTextPrimaryColor(context),
                                fontWeight: FontWeight.w600,
                                fontSize: 15)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),
                // ── Month label ──────────────────────────────────────────
                Center(
                  child: Text(
                    '${mNames[widget.selectedMonth!.month - 1]} ${widget.selectedMonth!.year}',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.getTextPrimaryColor(context)),
                  ),
                ),
                const SizedBox(height: 24),
                // ── Day-of-week header ───────────────────────────────────
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: ['S', 'M', 'T', 'W', 'T', 'F', 'S']
                      .map((d) => SizedBox(
                          width: 30,
                          child: Text(d,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  color: Colors.grey,
                                  fontWeight: FontWeight.w600))))
                      .toList(),
                ),
                const SizedBox(height: 16),
                // ── Calendar grid ────────────────────────────────────────
                Expanded(
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 7,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8),
                    itemCount: _daysInMonth + _firstWeekday,
                    itemBuilder: (ctx, index) {
                      if (index < _firstWeekday) return const SizedBox();

                      int day = index - _firstWeekday + 1;
                      DateTime cellDate = DateTime(
                          widget.selectedMonth!.year,
                          widget.selectedMonth!.month,
                          day);

                      final now = DateTime.now();
                      final todayDate = DateTime(now.year, now.month, now.day);
                      bool isFuture = cellDate.isAfter(todayDate);

                      bool isStart = cellDate.year == tempStart.year &&
                          cellDate.month == tempStart.month &&
                          cellDate.day == tempStart.day;
                      bool isEnd = cellDate.year == tempEnd.year &&
                          cellDate.month == tempEnd.month &&
                          cellDate.day == tempEnd.day;
                      bool inRange = cellDate.isAfter(tempStart) &&
                          cellDate.isBefore(tempEnd);

                      return GestureDetector(
                        onTap: isFuture ? null : () => onDayTapped(day),
                        child: Container(
                          decoration: BoxDecoration(
                            color: (isStart || isEnd)
                                ? AppColors.primaryPink
                                : (inRange
                                    ? AppColors.primaryPink.withOpacity(0.15)
                                    : Colors.transparent),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            day.toString(),
                            style: TextStyle(
                              color: isFuture
                                  ? AppColors.getDividerColor(context)
                                  : ((isStart || isEnd)
                                      ? Colors.white
                                      : (inRange
                                          ? AppColors.primaryPink
                                          : AppColors.getTextPrimaryColor(
                                              context))),
                              fontWeight: (isStart || isEnd || inRange)
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                // ── Apply button ─────────────────────────────────────────
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 54),
                    backgroundColor: AppColors.primaryPink,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20)),
                    elevation: 0,
                  ),
                  onPressed: () {
                    setState(() {
                      _filterStart = tempStart;
                      _filterEnd = tempEnd;
                    });
                    Navigator.pop(context);
                  },
                  child: const Text('Apply Filter',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          );
        });
      },
    );
  }

  String _formatDisplayDateRange() {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    if (_isAllMode) return 'All ${widget.selectedYear}';
    final startStr =
        '${_filterStart.day.toString().padLeft(2, '0')} ${months[_filterStart.month - 1]}';
    final endStr =
        '${_filterEnd.day.toString().padLeft(2, '0')} ${months[_filterEnd.month - 1]}';
    if (_filterStart.day == _filterEnd.day &&
        _filterStart.month == _filterEnd.month) {
      return startStr;
    }
    return '$startStr - $endStr';
  }

  double _toBase(Map<String, dynamic> tx) {
    final raw =
        (double.tryParse(tx['amount']?.toString() ?? '0') ?? 0.0).abs();
    if (widget.selectedCurrency != 'ALL') return raw;
    final cur = tx['currency_code'] ?? widget.baseCurrency;
    if (cur == widget.baseCurrency) return raw;
    final rate = widget.exchangeRates[cur] ?? 1.0;
    return raw / (rate > 0 ? rate : 1.0);
  }

  @override
  Widget build(BuildContext context) {
    // ── Filter by date range ─────────────────────────────────────────────────
    final filteredTransactions = widget.transactions.where((t) {
      final d = DateTime.parse(
              t['created_at']?.toString() ?? DateTime.now().toIso8601String())
          .toLocal();
      return d.isAfter(_filterStart.subtract(const Duration(seconds: 1))) &&
          d.isBefore(_filterEnd.add(const Duration(seconds: 1)));
    }).toList();

    final double filteredTotal =
        filteredTransactions.fold(0.0, (s, t) => s + _toBase(t));

    filteredTransactions.sort((a, b) {
      final da = DateTime.parse(
          a['created_at']?.toString() ?? DateTime.now().toIso8601String());
      final db = DateTime.parse(
          b['created_at']?.toString() ?? DateTime.now().toIso8601String());
      return db.compareTo(da);
    });

    final String displayCurrency = widget.selectedCurrency == 'ALL'
        ? widget.baseCurrency
        : widget.selectedCurrency;

    return Scaffold(
      backgroundColor: AppColors.getBackgroundColor(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(CupertinoIcons.back,
              color: AppColors.getTextPrimaryColor(context)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(widget.categoryName,
            style: TextStyle(
                color: AppColors.getTextPrimaryColor(context),
                fontWeight: FontWeight.w800,
                fontSize: 18)),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // ── Summary bar ──────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            decoration: BoxDecoration(
              color: AppColors.getBackgroundColor(context),
              border: Border(
                  bottom: BorderSide(
                      color:
                          AppColors.getDividerColor(context).withOpacity(0.5))),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // ✅ In All mode: just show a label badge (no calendar tap)
                // In specific month mode: tappable calendar picker
                GestureDetector(
                  onTap: _isAllMode ? null : _showCustomDateRangePicker,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.primaryPink.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: AppColors.primaryPink.withOpacity(0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _isAllMode
                              ? CupertinoIcons.calendar
                              : CupertinoIcons.calendar_today,
                          color: AppColors.primaryPink,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Text(_formatDisplayDateRange(),
                            style: const TextStyle(
                                color: AppColors.primaryPink,
                                fontWeight: FontWeight.w700,
                                fontSize: 13)),
                        if (!_isAllMode) ...[
                          const SizedBox(width: 4),
                          const Icon(CupertinoIcons.chevron_down,
                              color: AppColors.primaryPink, size: 12),
                        ],
                      ],
                    ),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(widget.isMoneyOut ? 'Total Spent' : 'Total Received',
                        style: TextStyle(
                            fontSize: 12,
                            color: AppColors.getTextSecondaryColor(context),
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text('$displayCurrency ${filteredTotal.toStringAsFixed(2)}',
                        style: TextStyle(
                            fontSize: 18,
                            color: AppColors.getTextPrimaryColor(context),
                            fontWeight: FontWeight.w800)),
                  ],
                ),
              ],
            ),
          ),
          // ── Transaction list ─────────────────────────────────────────────
          Expanded(
            child: filteredTransactions.isEmpty
                ? Center(
                    child: Text('No transactions in this date range',
                        style: TextStyle(
                            color: AppColors.getTextSecondaryColor(context),
                            fontWeight: FontWeight.w500)))
                : ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: filteredTransactions.length,
                    separatorBuilder: (context, index) => Divider(
                      color:
                          AppColors.getDividerColor(context).withOpacity(0.5),
                      height: 16,
                      thickness: 0.5,
                      indent: 60,
                    ),
                    itemBuilder: (context, index) {
                      return TransactionItem(
                          transaction: filteredTransactions[index]);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}