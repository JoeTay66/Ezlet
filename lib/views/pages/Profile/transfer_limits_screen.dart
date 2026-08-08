import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/services/secure_storage_service.dart';
import 'package:fyptest1/utils/auth_verifier.dart';
// If you are using the intl package for formatting, uncomment this:
// import 'package:intl/intl.dart';

// ─────────────────────────────────────────────────────────────────────────────
// 1. MAIN MENU SCREEN (Entry point with Security Notice)
// ─────────────────────────────────────────────────────────────────────────────
class TransferLimitsScreen extends StatelessWidget {
  const TransferLimitsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.getBackgroundColor(context),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(CupertinoIcons.back,
              color: AppColors.getTextPrimaryColor(context)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Transaction Limit',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: AppColors.getTextPrimaryColor(context),
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                // --- BEAUTIFIED SECURITY NOTICE AT THE TOP ---
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppColors.primaryPink.withOpacity(0.12),
                        AppColors.primaryPink.withOpacity(0.05),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                        color: AppColors.primaryPink.withOpacity(0.2)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(CupertinoIcons.shield_lefthalf_fill,
                          color: AppColors.primaryPink, size: 24),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Security Protocol',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryPink,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'For security, increased transaction limit will only take effect in 12 hours. You can still transfer within your current limit.',
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.5,
                                color: AppColors.getTextSecondaryColor(context)
                                    .withOpacity(0.8),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 32),

                Text(
                  'Set your transaction limit',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.getTextSecondaryColor(context)
                        .withOpacity(0.6),
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 16),

                // Payment Limits Button
                _buildMenuCard(
                  context: context,
                  title: 'Payment',
                  subtitle: 'QR Scan & Merchant transactions',
                  icon: CupertinoIcons.qrcode_viewfinder,
                  onTap: () async {
                    final verified = await verifyIdentity(
                      context,
                      reason: 'Confirm identity to adjust payment limits',
                    );
                    if (verified && context.mounted) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              LimitAdjustmentScreen(isPayment: true),
                        ),
                      );
                    }
                  },
                ),

                const SizedBox(height: 16),

                // Transfer Limits Button
                _buildMenuCard(
                  context: context,
                  title: 'Transfer',
                  subtitle: 'P2P Send Money to others',
                  icon: CupertinoIcons.arrow_right_arrow_left,
                  onTap: () async {
                    final verified = await verifyIdentity(
                      context,
                      reason: 'Confirm identity to adjust transfer limits',
                    );
                    if (verified && context.mounted) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              LimitAdjustmentScreen(isPayment: false),
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.getCardColor(context),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryPink.withOpacity(0.06),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.primaryPink.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: AppColors.primaryPink, size: 28),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.getTextPrimaryColor(context),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.getTextSecondaryColor(context),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  CupertinoIcons.chevron_right,
                  color: AppColors.primaryPink.withOpacity(0.4),
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 2. LIMIT ADJUSTMENT SCREEN (Tab Controller & Save Logic)
// ─────────────────────────────────────────────────────────────────────────────
class LimitAdjustmentScreen extends StatefulWidget {
  final bool isPayment;

  const LimitAdjustmentScreen({super.key, required this.isPayment});

  @override
  State<LimitAdjustmentScreen> createState() => _LimitAdjustmentScreenState();
}

class _LimitAdjustmentScreenState extends State<LimitAdjustmentScreen> {
  bool _isLoading = true;
  bool _isSaving = false;
  int? _userId;

  List<Map<String, dynamic>> _originalLimits = [];
  List<Map<String, dynamic>> _currentLimits = [];

  @override
  void initState() {
    super.initState();
    _fetchLimits();
  }

  Future<void> _fetchLimits() async {
    try {
      final session = await SecureStorageService.getUserSession();
      if (session == null || session['userId'] == null)
        throw Exception('Session error');

      _userId = session['userId'] as int;
      final limitsData = await ApiService.getTransferLimits(_userId!);

      if (mounted) {
        setState(() {
          _originalLimits =
              limitsData.map((e) => Map<String, dynamic>.from(e)).toList();
          _currentLimits =
              limitsData.map((e) => Map<String, dynamic>.from(e)).toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }
    }
  }

  bool get _hasChanges {
    for (int i = 0; i < _originalLimits.length; i++) {
      if (widget.isPayment) {
        if (_originalLimits[i]['per_payment_limit'] !=
            _currentLimits[i]['per_payment_limit']) return true;
        if (_originalLimits[i]['daily_payment_limit'] !=
            _currentLimits[i]['daily_payment_limit']) return true;
      } else {
        if (_originalLimits[i]['per_transfer_limit'] !=
            _currentLimits[i]['per_transfer_limit']) return true;
        if (_originalLimits[i]['daily_transfer_limit'] !=
            _currentLimits[i]['daily_transfer_limit']) return true;
      }
    }
    return false;
  }

  Future<void> _saveAllChanges() async {
    FocusScope.of(context).unfocus();

    if (_userId == null || !_hasChanges) return;
    setState(() => _isSaving = true);

    try {
      for (int i = 0; i < _currentLimits.length; i++) {
        final current = _currentLimits[i];
        final original = _originalLimits[i];
        bool changed = widget.isPayment
            ? (current['per_payment_limit'] != original['per_payment_limit'] ||
                current['daily_payment_limit'] !=
                    original['daily_payment_limit'])
            : (current['per_transfer_limit'] !=
                    original['per_transfer_limit'] ||
                current['daily_transfer_limit'] !=
                    original['daily_transfer_limit']);

        if (changed) {
          await ApiService.updateTransferLimits(
            userId: _userId!,
            currency: current['currency'],
            perPaymentLimit: (current['per_payment_limit'] as num).toDouble(),
            dailyPaymentLimit:
                (current['daily_payment_limit'] as num).toDouble(),
            perTransferLimit: (current['per_transfer_limit'] as num).toDouble(),
            dailyTransferLimit:
                (current['daily_transfer_limit'] as num).toDouble(),
          );
        }
      }
      if (mounted) {
        _originalLimits =
            _currentLimits.map((e) => Map<String, dynamic>.from(e)).toList();
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content:
                  const Text('New limits requested! Expect update in 12h.'),
              backgroundColor: AppColors.primaryPink,
              behavior: SnackBarBehavior.floating),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Map<String, double> _getBoundary(String currency, String type) {
    bool isPerTxn = (type == 'per_txn');

    switch (currency.toUpperCase()) {
      case 'MYR':
        return isPerTxn
            ? {'min': 100.0, 'max': 10000.0} // Per Txn: RM100 - RM10k
            : {'min': 500.0, 'max': 50000.0}; // Daily: RM500 - RM50k

      case 'USD':
      case 'EUR': // Adding EUR just in case
      case 'GBP':
      case 'CHF':
        return isPerTxn
            ? {'min': 50.0, 'max': 2500.0} // Per Txn: $50 - $2.5k
            : {'min': 100.0, 'max': 10000.0}; // Daily: $100 - $10k

      case 'SGD':
      case 'AUD':
      case 'CAD':
        return isPerTxn
            ? {'min': 50.0, 'max': 3000.0} // Per Txn: $50 - $3k
            : {'min': 100.0, 'max': 15000.0}; // Daily: $100 - $15k

      case 'HKD':
        return isPerTxn
            ? {'min': 400.0, 'max': 20000.0} // Per Txn: HK$400 - HK$20k
            : {'min': 800.0, 'max': 80000.0}; // Daily: HK$800 - HK$80k

      case 'JPY':
        return isPerTxn
            ? {'min': 5000.0, 'max': 300000.0} // Per Txn: ¥5k - ¥300k
            : {'min': 10000.0, 'max': 1000000.0}; // Daily: ¥10k - ¥1M

      case 'THB':
        return isPerTxn
            ? {'min': 1000.0, 'max': 50000.0} // Per Txn: ฿1k - ฿50k
            : {'min': 2000.0, 'max': 250000.0}; // Daily: ฿2k - ฿250k

      default:
        // Global Fallback (similar to USD)
        return isPerTxn
            ? {'min': 50.0, 'max': 2000.0}
            : {'min': 100.0, 'max': 10000.0};
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading)
      return const Scaffold(
          body: Center(
              child: CircularProgressIndicator(color: AppColors.primaryPink)));

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: DefaultTabController(
        length: _currentLimits.length,
        child: Scaffold(
          backgroundColor: AppColors.getBackgroundColor(context),
          appBar: AppBar(
            backgroundColor: Colors.white,
            elevation: 0,
            leading: IconButton(
              icon: Icon(CupertinoIcons.back,
                  color: AppColors.getTextPrimaryColor(context)),
              onPressed: () => Navigator.pop(context),
            ),
            title: Text(widget.isPayment ? 'Payment Limit' : 'Transfer Limit',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: AppColors.getTextPrimaryColor(context))),
            bottom: TabBar(
              isScrollable: true,
              labelColor: AppColors.primaryPink,
              indicatorColor: AppColors.primaryPink,
              indicatorWeight: 4,
              indicatorSize: TabBarIndicatorSize.label,
              labelStyle:
                  const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              unselectedLabelStyle:
                  const TextStyle(fontWeight: FontWeight.w500),
              tabs: _currentLimits
                  .map((item) => Tab(text: item['currency']))
                  .toList(),
            ),
          ),
          body: TabBarView(
            children: List.generate(
                _currentLimits.length, (index) => _buildSliderTab(index)),
          ),
          bottomNavigationBar: _buildBottomBar(),
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    final active = _hasChanges && !_isSaving;
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 10,
                offset: const Offset(0, -5))
          ],
        ),
        child: SizedBox(
          height: 58,
          width: double.infinity,
          child: ElevatedButton(
            onPressed: active ? _saveAllChanges : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryPink,
              disabledBackgroundColor:
                  AppColors.getDividerColor(context).withOpacity(0.5),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              elevation: active ? 8 : 0,
              shadowColor: AppColors.primaryPink.withOpacity(0.4),
            ),
            child: _isSaving
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.5, color: Colors.white))
                : Text(
                    'Save',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: active ? Colors.white : Colors.grey),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildSliderTab(int index) {
    final data = _currentLimits[index];
    final String currency = data['currency'];

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Column(
        children: [
          if (widget.isPayment) ...[
            _LimitInputCard(
              title: 'Per Payment Limit',
              currency: currency,
              value: (data['per_payment_limit'] as num).toDouble(),
              boundary: _getBoundary(currency, 'per_txn'),
              onChanged: (val) => setState(() {
                data['per_payment_limit'] = val;
                if (val > (data['daily_payment_limit'] as num).toDouble())
                  data['daily_payment_limit'] = val;
              }),
            ),
            const SizedBox(height: 24),
            _LimitInputCard(
              title: 'Daily Payment Limit',
              currency: currency,
              value: (data['daily_payment_limit'] as num).toDouble(),
              boundary: _getBoundary(currency, 'daily'),
              onChanged: (val) => setState(() {
                data['daily_payment_limit'] = val;
                if (val < (data['per_payment_limit'] as num).toDouble())
                  data['per_payment_limit'] = val;
              }),
            ),
          ] else ...[
            _LimitInputCard(
              title: 'Per Transfer Limit',
              currency: currency,
              value: (data['per_transfer_limit'] as num).toDouble(),
              boundary: _getBoundary(currency, 'per_txn'),
              onChanged: (val) => setState(() {
                data['per_transfer_limit'] = val;
                if (val > (data['daily_transfer_limit'] as num).toDouble())
                  data['daily_transfer_limit'] = val;
              }),
            ),
            const SizedBox(height: 24),
            _LimitInputCard(
              title: 'Daily Transfer Limit',
              currency: currency,
              value: (data['daily_transfer_limit'] as num).toDouble(),
              boundary: _getBoundary(currency, 'daily'),
              onChanged: (val) => setState(() {
                data['daily_transfer_limit'] = val;
                if (val < (data['per_transfer_limit'] as num).toDouble())
                  data['per_transfer_limit'] = val;
              }),
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 3. CUSTOM INLINE EDIT CARD (No Box, No Pencil Icon, Clean Number Formatter)
// ─────────────────────────────────────────────────────────────────────────────
class _LimitInputCard extends StatefulWidget {
  final String title;
  final String currency;
  final double value;
  final Map<String, double> boundary;
  final ValueChanged<double> onChanged;

  const _LimitInputCard({
    required this.title,
    required this.currency,
    required this.value,
    required this.boundary,
    required this.onChanged,
  });

  @override
  State<_LimitInputCard> createState() => _LimitInputCardState();
}

class _LimitInputCardState extends State<_LimitInputCard> {
  late TextEditingController _controller;
  late FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _formatNumber(widget.value));
    _focusNode = FocusNode();

    _focusNode.addListener(() {
      if (!_focusNode.hasFocus) {
        _validateAndFormatInput();
      } else {
        // Automatically select the text when tapped so user can just start typing
        _controller.selection =
            TextSelection(baseOffset: 0, extentOffset: _controller.text.length);
      }
    });
  }

  @override
  void didUpdateWidget(covariant _LimitInputCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // If external slider changes the value, update the text field
    if (oldWidget.value != widget.value && !_focusNode.hasFocus) {
      _controller.text = _formatNumber(widget.value);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  double _parseNumber(String text) {
    return double.tryParse(text.replaceAll(',', '')) ?? widget.boundary['min']!;
  }

  String _formatNumber(double amount) {
    RegExp reg = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
    String mathFunc(Match match) => '${match[1]},';
    return amount.toStringAsFixed(0).replaceAllMapped(reg, mathFunc);
  }

  void _validateAndFormatInput() {
    double value = _parseNumber(_controller.text);
    if (value < widget.boundary['min']!) value = widget.boundary['min']!;
    if (value > widget.boundary['max']!) value = widget.boundary['max']!;

    widget.onChanged(value);
    _controller.text = _formatNumber(value);
  }

  @override
  Widget build(BuildContext context) {
    double safeValue = widget.value;
    if (safeValue < widget.boundary['min']!)
      safeValue = widget.boundary['min']!;
    if (safeValue > widget.boundary['max']!)
      safeValue = widget.boundary['max']!;

    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.getCardColor(context),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(
            color: _focusNode.hasFocus
                ? AppColors.primaryPink
                : AppColors.getDividerColor(context).withOpacity(0.8)),
        boxShadow: [
          if (_focusNode.hasFocus)
            BoxShadow(
                color: AppColors.primaryPink.withOpacity(0.1),
                blurRadius: 20,
                offset: const Offset(0, 8))
          else
            BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 15,
                offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.title,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.getTextSecondaryColor(context))),
          const SizedBox(height: 12),

          // INLINE TEXT FIELD (No border, no icon)
          GestureDetector(
            onTap: () => _focusNode.requestFocus(),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(widget.currency,
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryPink.withOpacity(0.8))),
                const SizedBox(width: 8),
                IntrinsicWidth(
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      // The new, smoother formatter
                      _NumberInputFormatter(),
                    ],
                    style: TextStyle(
                        fontSize: 38,
                        fontWeight: FontWeight.w900,
                        color: _focusNode.hasFocus
                            ? AppColors.primaryPink
                            : AppColors.getTextPrimaryColor(context),
                        letterSpacing: -1),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                    onChanged: (text) {
                      double val = _parseNumber(text);
                      if (val >= widget.boundary['min']! &&
                          val <= widget.boundary['max']!) {
                        widget.onChanged(val);
                      }
                    },
                    onSubmitted: (_) => _validateAndFormatInput(),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // SLIDER
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: AppColors.primaryPink,
              inactiveTrackColor: AppColors.primaryPink.withOpacity(0.1),
              thumbColor: Colors.white,
              trackHeight: 10,
              thumbShape: const RoundSliderThumbShape(
                  enabledThumbRadius: 15, elevation: 4),
              overlayColor: AppColors.primaryPink.withOpacity(0.1),
            ),
            child: Slider(
              value: safeValue,
              min: widget.boundary['min']!,
              max: widget.boundary['max']!,
              divisions:
                  ((widget.boundary['max']! - widget.boundary['min']!) / 50)
                      .round()
                      .clamp(1, 1000),
              onChanged: (v) {
                HapticFeedback.selectionClick();
                widget.onChanged(v);
              },
            ),
          ),

          const SizedBox(height: 8),

          // MIN & MAX AT THE ENDS OF THE SLIDER
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Min. ${widget.currency} ${_formatNumber(widget.boundary['min']!)}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color:
                      AppColors.getTextSecondaryColor(context).withOpacity(0.6),
                ),
              ),
              Text(
                'Max. ${widget.currency} ${_formatNumber(widget.boundary['max']!)}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color:
                      AppColors.getTextSecondaryColor(context).withOpacity(0.6),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Smoother Custom Formatter for Commas (Fixes the 100,0 issue)
// ─────────────────────────────────────────────────────────────────────────────
class _NumberInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    if (newValue.text.isEmpty) {
      return newValue.copyWith(text: '');
    }

    // Strip out any existing commas
    String digitsOnly = newValue.text.replaceAll(',', '');

    // Parse to int to remove leading zeros, then back to string
    int? parsed = int.tryParse(digitsOnly);
    if (parsed == null) return oldValue;

    String cleanString = parsed.toString();

    // Add commas back correctly from right to left
    String formatted = '';
    for (int i = 0; i < cleanString.length; i++) {
      if (i > 0 && i % 3 == 0) {
        formatted = ',$formatted';
      }
      formatted = cleanString[cleanString.length - 1 - i] + formatted;
    }

    return TextEditingValue(
      text: formatted,
      // Keep the cursor at the end of the text
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
