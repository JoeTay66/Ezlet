import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/secure_storage_service.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/views/widgets/transaction_item.dart';

class TransactionsPage extends StatefulWidget {
  const TransactionsPage({super.key});

  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  List<Map<String, dynamic>> _all = [];
  bool _isLoading = true;

  String _selectedDateFilter = 'Last 30 Days';
  DateTime? _customStart;
  DateTime? _customEnd;

  Set<String> _selectedTypeFilter = {}; // empty = All
  Set<String> _selectedCurrencyFilter = {}; // empty = All
  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();

  static const _typeOptions = ['Received', 'Sent', 'Converted'];
  static const _datePresets = [
    'Today',
    'Yesterday',
    'Last 7 Days',
    'Last 30 Days',
    'Last 90 Days',
    'Last 1 Year',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final session = await SecureStorageService.getUserSession();
      if (session == null) return;
      final userId = session['userId'] as int;
      final result = await ApiService.getUserTransactions(userId);
      setState(() {
        _all = result.where((tx) {
          final type = tx['transaction_type'] as String;
          final desc = (tx['description'] ?? '').toString();

          if (type == 'fee') return false;

          if (type == 'conversion') {
            final dl = desc.toLowerCase();
            if (!desc.startsWith('Conversion |') &&
                (dl.contains('received from conversion') ||
                    (dl.contains('received from') &&
                        dl.contains('conversion')))) {
              return false;
            }
          }
          return true;
        }).toList();
      });
    } catch (e) {
      debugPrint('Error: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  (DateTime, DateTime) _rangeForPreset(String preset,
      {DateTime? customS, DateTime? customE}) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);
    switch (preset) {
      case 'Today':
        return (todayStart, todayEnd);
      case 'Yesterday':
        final y = todayStart.subtract(const Duration(days: 1));
        return (y, DateTime(y.year, y.month, y.day, 23, 59, 59));
      case 'Last 7 Days':
        return (todayStart.subtract(const Duration(days: 6)), todayEnd);
      case 'Last 30 Days':
        return (todayStart.subtract(const Duration(days: 29)), todayEnd);
      case 'Last 90 Days':
        return (todayStart.subtract(const Duration(days: 89)), todayEnd);
      case 'Last 1 Year':
        return (todayStart.subtract(const Duration(days: 364)), todayEnd);
      case 'Custom':
        if (customS != null && customE != null) {
          return (
            DateTime(customS.year, customS.month, customS.day),
            DateTime(customE.year, customE.month, customE.day, 23, 59, 59),
          );
        }
        return (todayStart.subtract(const Duration(days: 29)), todayEnd);
      default:
        return (todayStart.subtract(const Duration(days: 29)), todayEnd);
    }
  }

  (DateTime, DateTime) get _dateRange => _rangeForPreset(_selectedDateFilter,
      customS: _customStart, customE: _customEnd);

  List<Map<String, dynamic>> get _filtered {
    var list = _all;
    final (start, end) = _dateRange;
    list = list.where((tx) {
      try {
        final dt = tx['created_at'] is DateTime
            ? (tx['created_at'] as DateTime).toLocal()
            : DateTime.parse(tx['created_at'].toString()).toLocal();
        return !dt.isBefore(start) && !dt.isAfter(end);
      } catch (_) {
        return false;
      }
    }).toList();

    if (_selectedTypeFilter.isNotEmpty) {
      const typeMap = {
        'Received': ['deposit', 'transfer_in', 'conversion_in'],
        'Sent': ['withdrawal', 'transfer_out', 'conversion_out'],
        'Converted': ['conversion', 'conversion_out', 'conversion_in'],
      };
      final allowed = <String>{};
      for (final sel in _selectedTypeFilter) {
        allowed.addAll(typeMap[sel] ?? []);
      }
      list =
          list.where((tx) => allowed.contains(tx['transaction_type'])).toList();
    }

    if (_selectedCurrencyFilter.isNotEmpty) {
      list = list.where((tx) {
        final code = (tx['currency_code'] ?? '').toString().toUpperCase();
        return _selectedCurrencyFilter.contains(code);
      }).toList();
    }
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      list = list.where((tx) {
        final desc = (tx['description'] ?? '').toString().toLowerCase();
        final code = (tx['currency_code'] ?? '').toString().toLowerCase();
        return desc.contains(q) || code.contains(q);
      }).toList();
    }
    return list;
  }

  Map<String, List<Map<String, dynamic>>> _groupByDate(
      List<Map<String, dynamic>> txs) {
    final grouped = <String, List<Map<String, dynamic>>>{};
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    for (final tx in txs) {
      try {
        final dt = tx['created_at'] is DateTime
            ? (tx['created_at'] as DateTime).toLocal()
            : DateTime.parse(tx['created_at'].toString()).toLocal();
        final d = DateTime(dt.year, dt.month, dt.day);
        String label;
        if (d == today)
          label = 'Today';
        else if (d == yesterday)
          label = 'Yesterday';
        else
          label = _shortDate(dt);
        grouped.putIfAbsent(label, () => []).add(tx);
      } catch (_) {
        grouped.putIfAbsent('Other', () => []).add(tx);
      }
    }
    return grouped;
  }

  String _shortDate(DateTime dt) {
    const m = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return '${dt.day} ${m[dt.month - 1]} ${dt.year}';
  }

  String _compactDate(DateTime dt) {
    const m = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return '${dt.day} ${m[dt.month - 1]} ${dt.year.toString().substring(2)}';
  }

  String get _dateButtonLabel {
    final (s, e) = _dateRange;
    return '${_compactDate(s)} – ${_compactDate(e)}';
  }

  Widget _buildActiveFilterChips() {
    final chips = <Widget>[];

    for (final type in _selectedTypeFilter) {
      chips.add(_filterChip(
        label: type,
        onRemove: () => setState(() => _selectedTypeFilter.remove(type)),
      ));
    }

    for (final cur in _selectedCurrencyFilter) {
      chips.add(_filterChip(
        label: cur,
        icon: CupertinoIcons.money_dollar_circle_fill,
        onRemove: () => setState(() => _selectedCurrencyFilter.remove(cur)),
      ));
    }

    if (chips.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            ...chips,
            const SizedBox(width: 4),
            GestureDetector(
              onTap: () => setState(() {
                _selectedTypeFilter.clear();
                _selectedCurrencyFilter.clear();
              }),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppColors.getTextSecondaryColor(context)
                        .withOpacity(0.3),
                  ),
                ),
                child: Text(
                  'Clear all',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.getTextSecondaryColor(context),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip({
    required String label,
    IconData? icon,
    required VoidCallback onRemove,
  }) {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.primaryPink,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: Colors.white),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: onRemove,
            child:
                const Icon(CupertinoIcons.xmark, size: 11, color: Colors.white),
          ),
        ],
      ),
    );
  }

  void _showDateSheet() {
    String sheetPreset = _selectedDateFilter;
    final (initS, initE) = _rangeForPreset(_selectedDateFilter,
        customS: _customStart, customE: _customEnd);
    DateTime sheetStart = _customStart ?? initS;
    DateTime sheetEnd = _customEnd ?? initE;
    DateTime? calPickStart;
    DateTime? calPickEnd;
    if (_selectedDateFilter == 'Custom') {
      calPickStart = _customStart;
      calPickEnd = _customEnd;
    }
    DateTime calMonth = sheetStart;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          void applyPreset(String p) {
            final (s, e) = _rangeForPreset(p);
            setS(() {
              sheetPreset = p;
              sheetStart = s;
              sheetEnd = e;
              calPickStart = null;
              calPickEnd = null;
              calMonth = s;
            });
            setState(() {
              _selectedDateFilter = p;
              _customStart = null;
              _customEnd = null;
            });
          }

          return Padding(
            padding:
                EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: Container(
              height: MediaQuery.of(ctx).size.height * 0.82,
              decoration: BoxDecoration(
                color: AppColors.getSurfaceColor(context),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                    child: Column(
                      children: [
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: AppColors.getDividerColor(context),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Date Range',
                                style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.getTextPrimaryColor(
                                        context))),
                            GestureDetector(
                              onTap: () => Navigator.pop(ctx),
                              child: Icon(CupertinoIcons.xmark_circle_fill,
                                  color:
                                      AppColors.getTextSecondaryColor(context),
                                  size: 24),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          GridView.count(
                            crossAxisCount: 3,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            childAspectRatio: 3.2,
                            children: _datePresets.map((p) {
                              final sel = sheetPreset == p;
                              return GestureDetector(
                                onTap: () => applyPreset(p),
                                child: Container(
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: sel
                                        ? AppColors.primaryPink
                                            .withOpacity(0.12)
                                        : AppColors.getCardColor(context),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: sel
                                          ? AppColors.primaryPink
                                          : AppColors.getDividerColor(context),
                                      width: sel ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Text(p,
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: sel
                                              ? AppColors.primaryPink
                                              : AppColors.getTextSecondaryColor(
                                                  context))),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 20),
                          Divider(
                              color: AppColors.getDividerColor(context),
                              height: 0),
                          const SizedBox(height: 16),
                          Text('Custom date range',
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color:
                                      AppColors.getTextPrimaryColor(context))),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 11),
                                  decoration: BoxDecoration(
                                    color: (calPickStart != null ||
                                            sheetPreset == 'Custom')
                                        ? AppColors.primaryPink
                                            .withOpacity(0.10)
                                        : AppColors.getCardColor(context),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: (calPickStart != null ||
                                              sheetPreset == 'Custom')
                                          ? AppColors.primaryPink
                                              .withOpacity(0.5)
                                          : AppColors.getDividerColor(context),
                                    ),
                                  ),
                                  child: Text(
                                    _compactDate(calPickStart ?? sheetStart),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.primaryPink),
                                  ),
                                ),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                child: Text('–',
                                    style: TextStyle(
                                        color: AppColors.getTextSecondaryColor(
                                            context),
                                        fontSize: 16)),
                              ),
                              Expanded(
                                child: Container(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 11),
                                  decoration: BoxDecoration(
                                    color: calPickEnd != null
                                        ? AppColors.primaryPink
                                            .withOpacity(0.10)
                                        : AppColors.getCardColor(context),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: calPickEnd != null
                                          ? AppColors.primaryPink
                                              .withOpacity(0.5)
                                          : AppColors.getDividerColor(context),
                                    ),
                                  ),
                                  child: Text(
                                    calPickEnd != null
                                        ? _compactDate(calPickEnd!)
                                        : _compactDate(sheetEnd),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: calPickEnd != null
                                            ? AppColors.primaryPink
                                            : AppColors.getTextSecondaryColor(
                                                context)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          _buildInlineCalendar(
                            calMonth: calMonth,
                            rangeStart: calPickStart ?? sheetStart,
                            rangeEnd: calPickEnd ?? sheetEnd,
                            isCustomActive: sheetPreset == 'Custom',
                            onMonthChanged: (m) => setS(() => calMonth = m),
                            onDayTapped: (day) {
                              setS(() {
                                sheetPreset = 'Custom';
                                if (calPickStart == null ||
                                    (calPickStart != null &&
                                        calPickEnd != null)) {
                                  calPickStart = day;
                                  calPickEnd = null;
                                } else {
                                  if (day.isBefore(calPickStart!)) {
                                    calPickEnd = calPickStart;
                                    calPickStart = day;
                                  } else {
                                    calPickEnd = day;
                                  }
                                  if (calPickEnd != null) {
                                    sheetStart = calPickStart!;
                                    sheetEnd = calPickEnd!;
                                    setState(() {
                                      _selectedDateFilter = 'Custom';
                                      _customStart = calPickStart;
                                      _customEnd = calPickEnd;
                                    });
                                  }
                                }
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildInlineCalendar({
    required DateTime calMonth,
    required DateTime rangeStart,
    required DateTime? rangeEnd,
    required bool isCustomActive,
    required ValueChanged<DateTime> onMonthChanged,
    required ValueChanged<DateTime> onDayTapped,
  }) {
    final now = DateTime.now();
    final daysInMonth = DateTime(calMonth.year, calMonth.month + 1, 0).day;
    final startWeekday = DateTime(calMonth.year, calMonth.month, 1).weekday % 7;

    const weekdays = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];

    final cells = <Widget>[];
    for (int i = 0; i < startWeekday; i++) cells.add(const SizedBox());

    for (int d = 1; d <= daysInMonth; d++) {
      final day = DateTime(calMonth.year, calMonth.month, d);
      final isFuture = day.isAfter(DateTime(now.year, now.month, now.day));
      final isToday =
          day.year == now.year && day.month == now.month && day.day == now.day;
      final isStart = day.year == rangeStart.year &&
          day.month == rangeStart.month &&
          day.day == rangeStart.day;
      final isEnd = rangeEnd != null &&
          day.year == rangeEnd.year &&
          day.month == rangeEnd.month &&
          day.day == rangeEnd.day;
      final inRange =
          rangeEnd != null && day.isAfter(rangeStart) && day.isBefore(rangeEnd);

      Color bg = Colors.transparent;
      Color fg = isFuture
          ? AppColors.getTextSecondaryColor(context).withOpacity(0.25)
          : AppColors.getTextPrimaryColor(context);
      FontWeight fw = FontWeight.normal;

      if (isStart || isEnd) {
        bg = AppColors.primaryPink;
        fg = Colors.white;
        fw = FontWeight.w700;
      } else if (inRange) {
        bg = AppColors.primaryPink.withOpacity(0.12);
        fg = AppColors.primaryPink;
      } else if (isToday) {
        fg = AppColors.primaryPink;
        fw = FontWeight.w700;
      }

      cells.add(GestureDetector(
        onTap: isFuture ? null : () => onDayTapped(day),
        child: Container(
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
          child: Center(
              child: Text('$d',
                  style: TextStyle(fontSize: 13, fontWeight: fw, color: fg))),
        ),
      ));
    }

    final canGoNext =
        !(calMonth.year == now.year && calMonth.month == now.month);

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: Icon(CupertinoIcons.chevron_left,
                  size: 16, color: AppColors.getTextSecondaryColor(context)),
              onPressed: () =>
                  onMonthChanged(DateTime(calMonth.year, calMonth.month - 1)),
            ),
            Text('${months[calMonth.month - 1]} ${calMonth.year}',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.getTextPrimaryColor(context))),
            IconButton(
              icon: Icon(CupertinoIcons.chevron_right,
                  size: 16,
                  color: canGoNext
                      ? AppColors.getTextSecondaryColor(context)
                      : AppColors.getTextSecondaryColor(context)
                          .withOpacity(0.25)),
              onPressed: canGoNext
                  ? () => onMonthChanged(
                      DateTime(calMonth.year, calMonth.month + 1))
                  : null,
            ),
          ],
        ),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1,
          children: weekdays
              .map((w) => Center(
                    child: Text(w,
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.getTextSecondaryColor(context))),
                  ))
              .toList(),
        ),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1,
          children: cells,
        ),
      ],
    );
  }

  void _showTypeSheet() {
    Set<String> sheetTypeFilter = Set.from(_selectedTypeFilter);
    Set<String> sheetCurrencyFilter = Set.from(_selectedCurrencyFilter);

    // Collect unique currencies
    final currencies = _all
        .map((tx) => (tx['currency_code'] ?? '').toString().toUpperCase())
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Container(
          decoration: BoxDecoration(
            color: AppColors.getSurfaceColor(context),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 14,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 32,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: AppColors.getDividerColor(context),
                      borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Filters',
                      style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.getTextPrimaryColor(context))),
                  Row(children: [
                    if (sheetTypeFilter.isNotEmpty ||
                        sheetCurrencyFilter.isNotEmpty)
                      GestureDetector(
                        onTap: () {
                          setS(() {
                            sheetTypeFilter = {};
                            sheetCurrencyFilter = {};
                          });
                          setState(() {
                            _selectedTypeFilter = {};
                            _selectedCurrencyFilter = {};
                          });
                        },
                        child: Text('Clear all',
                            style: TextStyle(
                                fontSize: 13,
                                color: AppColors.primaryPink,
                                fontWeight: FontWeight.w600)),
                      ),
                    const SizedBox(width: 12),
                    GestureDetector(
                      onTap: () => Navigator.pop(ctx),
                      child: Icon(CupertinoIcons.xmark_circle_fill,
                          color: AppColors.getTextSecondaryColor(context),
                          size: 24),
                    ),
                  ]),
                ],
              ),
              const SizedBox(height: 20),

              // ── Transaction Type ───────────────────────────────────────
              Text('Transaction Type',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.getTextSecondaryColor(context))),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: _typeOptions.map((f) {
                  final sel = sheetTypeFilter.contains(f);
                  return GestureDetector(
                    onTap: () {
                      setS(() {
                        if (sel)
                          sheetTypeFilter.remove(f);
                        else
                          sheetTypeFilter.add(f);
                      });
                      setState(() {
                        if (_selectedTypeFilter.contains(f)) {
                          _selectedTypeFilter.remove(f);
                        } else {
                          _selectedTypeFilter.add(f);
                        }
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 9),
                      decoration: BoxDecoration(
                        color: sel ? AppColors.primaryPink : Colors.transparent,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: sel
                              ? AppColors.primaryPink
                              : AppColors.getTextSecondaryColor(context)
                                  .withOpacity(0.4),
                          width: 1.2,
                        ),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (sel) ...[
                          const Icon(CupertinoIcons.checkmark_alt,
                              size: 13, color: Colors.white),
                          const SizedBox(width: 5),
                        ],
                        Text(f,
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: sel
                                    ? Colors.white
                                    : AppColors.getTextSecondaryColor(
                                        context))),
                      ]),
                    ),
                  );
                }).toList(),
              ),

              if (currencies.length > 1) ...[
                const SizedBox(height: 20),
                Divider(color: AppColors.getDividerColor(context), height: 0),
                const SizedBox(height: 16),

                // ── Currency Filter ────────────────────────────────────────
                Text('Currency',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.getTextSecondaryColor(context))),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: currencies.map((cur) {
                    final sel = sheetCurrencyFilter.contains(cur);
                    return GestureDetector(
                      onTap: () {
                        setS(() {
                          if (sel)
                            sheetCurrencyFilter.remove(cur);
                          else
                            sheetCurrencyFilter.add(cur);
                        });
                        setState(() {
                          if (_selectedCurrencyFilter.contains(cur)) {
                            _selectedCurrencyFilter.remove(cur);
                          } else {
                            _selectedCurrencyFilter.add(cur);
                          }
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 9),
                        decoration: BoxDecoration(
                          color:
                              sel ? AppColors.primaryPink : Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: sel
                                ? AppColors.primaryPink
                                : AppColors.getTextSecondaryColor(context)
                                    .withOpacity(0.4),
                            width: 1.2,
                          ),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          if (sel) ...[
                            const Icon(CupertinoIcons.checkmark_alt,
                                size: 13, color: Colors.white),
                            const SizedBox(width: 5),
                          ],
                          Text(cur,
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: sel
                                      ? Colors.white
                                      : AppColors.getTextSecondaryColor(
                                          context))),
                        ]),
                      ),
                    );
                  }).toList(),
                ),
              ],

              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final filtered = _filtered;
    final hasTypeFilter =
        _selectedTypeFilter.isNotEmpty || _selectedCurrencyFilter.isNotEmpty;
    return Scaffold(
      backgroundColor: AppColors.getBackgroundColor(context),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      icon: Icon(CupertinoIcons.back,
                          color: AppColors.getTextPrimaryColor(context)),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  Text('Transactions',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.getTextPrimaryColor(context))),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Container(
                height: 42,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF2A2A2A)
                      : const Color(0xFFF0F0F0),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  style: TextStyle(
                      color: AppColors.getTextPrimaryColor(context),
                      fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'Search transactions...',
                    hintStyle: TextStyle(
                        color: AppColors.getTextSecondaryColor(context),
                        fontSize: 14),
                    prefixIcon: Icon(CupertinoIcons.search,
                        color: AppColors.getTextSecondaryColor(context),
                        size: 18),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    isDense: true,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: _showDateSheet,
                    behavior: HitTestBehavior.opaque,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(CupertinoIcons.calendar,
                            size: 15, color: AppColors.primaryPink),
                        const SizedBox(width: 6),
                        Text(
                          _dateButtonLabel,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.getTextPrimaryColor(context)),
                        ),
                        const SizedBox(width: 4),
                        Icon(CupertinoIcons.chevron_down,
                            size: 11,
                            color: AppColors.getTextSecondaryColor(context)),
                      ],
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: _showTypeSheet,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: hasTypeFilter
                                ? AppColors.primaryPink.withOpacity(0.12)
                                : AppColors.getCardColor(context),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: hasTypeFilter
                                  ? AppColors.primaryPink.withOpacity(0.4)
                                  : AppColors.getDividerColor(context),
                            ),
                          ),
                          child: Icon(
                            CupertinoIcons.slider_horizontal_3,
                            size: 18,
                            color: hasTypeFilter
                                ? AppColors.primaryPink
                                : AppColors.getTextSecondaryColor(context),
                          ),
                        ),
                        if (hasTypeFilter)
                          Positioned(
                            top: -1,
                            right: -1,
                            child: Container(
                              width: 10,
                              height: 10,
                              decoration: const BoxDecoration(
                                  color: AppColors.primaryPink,
                                  shape: BoxShape.circle),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            _buildActiveFilterChips(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Text(
                '${filtered.length} transaction${filtered.length == 1 ? '' : 's'}',
                style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.getTextSecondaryColor(context)),
              ),
            ),
            Expanded(
              child: _isLoading
                  ? Center(
                      child: CircularProgressIndicator(
                          color: AppColors.primaryPink))
                  : filtered.isEmpty
                      ? _emptyState(context)
                      : RefreshIndicator(
                          color: AppColors.primaryPink,
                          onRefresh: _load,
                          child: _buildList(context, filtered),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildList(BuildContext context, List<Map<String, dynamic>> filtered) {
    final grouped = _groupByDate(filtered);
    final keys = grouped.keys.toList();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      itemCount: keys.length,
      itemBuilder: (context, i) {
        final label = keys[i];
        final txs = grouped[label]!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 20, bottom: 4),
              child: Row(children: [
                Text(label,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.getTextSecondaryColor(context))),
                const SizedBox(width: 10),
                Expanded(
                    child: Divider(
                        color: AppColors.getDividerColor(context),
                        thickness: 0.8)),
              ]),
            ),
            ...List.generate(
                txs.length,
                (j) => Column(children: [
                      TransactionItem(transaction: txs[j]),
                      if (j < txs.length - 1)
                        Divider(
                            color: AppColors.getDividerColor(context)
                                .withOpacity(0.5),
                            thickness: 0.5,
                            height: 0),
                    ])),
          ],
        );
      },
    );
  }

  Widget _emptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
                color: AppColors.primaryPink.withOpacity(0.1),
                shape: BoxShape.circle),
            child: Icon(CupertinoIcons.doc_text,
                size: 36, color: AppColors.primaryPink.withOpacity(0.6)),
          ),
          const SizedBox(height: 20),
          Text('No transactions',
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: AppColors.getTextPrimaryColor(context))),
          const SizedBox(height: 6),
          Text('No activity for $_dateButtonLabel',
              style: TextStyle(
                  fontSize: 14,
                  color: AppColors.getTextSecondaryColor(context))),
        ],
      ),
    );
  }
}
