import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/utils/auth_verifier.dart';

class SharedWalletLimitScreen extends StatefulWidget {
  final String walletId;
  final int userId;
  final String walletName;
  final bool isOwner;

  const SharedWalletLimitScreen({
    super.key,
    required this.walletId,
    required this.userId,
    required this.walletName,
    required this.isOwner,
  });

  @override
  State<SharedWalletLimitScreen> createState() =>
      _SharedWalletLimitScreenState();
}

class _SharedWalletLimitScreenState extends State<SharedWalletLimitScreen> {
  bool _isLoading = true;
  bool _isSaving = false;

  String _currency = '';
  double _perPayment = 500;
  double _dailyPayment = 2000;
  double _usedToday = 0;
  double _remainingToday = 0;

  // originals for detecting changes
  double _origPer = 0;
  double _origDaily = 0;

  @override
  void initState() {
    super.initState();
    _fetchLimits();
  }

  Future<void> _fetchLimits() async {
    try {
      final data = await ApiService.getSharedWalletLimits(widget.walletId);
      if (mounted) {
        setState(() {
          _currency = data['currency_code'] ?? '';
          _perPayment = (data['per_payment_limit'] as num).toDouble();
          _dailyPayment = (data['daily_payment_limit'] as num).toDouble();
          _usedToday = (data['used_today'] as num).toDouble();
          _remainingToday = (data['remaining_today'] as num).toDouble();
          _origPer = _perPayment;
          _origDaily = _dailyPayment;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  bool get _hasChanges =>
      _perPayment != _origPer || _dailyPayment != _origDaily;

  Map<String, double> _getBoundary(String type) {
    final isPerTxn = type == 'per';
    switch (_currency.toUpperCase()) {
      case 'MYR':
        return isPerTxn
            ? {'min': 100, 'max': 10000}
            : {'min': 500, 'max': 50000};
      case 'USD':
      case 'GBP':
        return isPerTxn ? {'min': 50, 'max': 2500} : {'min': 100, 'max': 10000};
      case 'SGD':
      case 'AUD':
      case 'CAD':
        return isPerTxn ? {'min': 50, 'max': 3000} : {'min': 100, 'max': 15000};
      case 'HKD':
        return isPerTxn
            ? {'min': 400, 'max': 20000}
            : {'min': 800, 'max': 80000};
      case 'JPY':
        return isPerTxn
            ? {'min': 5000, 'max': 300000}
            : {'min': 10000, 'max': 1000000};
      case 'THB':
        return isPerTxn
            ? {'min': 1000, 'max': 50000}
            : {'min': 2000, 'max': 250000};
      default:
        return isPerTxn ? {'min': 50, 'max': 2000} : {'min': 100, 'max': 10000};
    }
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_hasChanges || !widget.isOwner) return;

    // PIN verify before saving
    final verified = await verifyIdentity(
      context,
      reason: 'Confirm payment limit changes',
    );
    if (!verified) return;

    setState(() => _isSaving = true);
    try {
      await ApiService.updateSharedWalletLimits(
        walletId: widget.walletId,
        userId: widget.userId,
        perPaymentLimit: _perPayment,
        dailyPaymentLimit: _dailyPayment,
      );
      if (mounted) {
        setState(() {
          _origPer = _perPayment;
          _origDaily = _dailyPayment;
          _isSaving = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(children: [
              Icon(CupertinoIcons.checkmark_circle_fill,
                  color: Colors.white, size: 18),
              SizedBox(width: 8),
              Text('Payment limits updated'),
            ]),
            backgroundColor: AppColors.primaryPink,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            margin: const EdgeInsets.all(16),
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: AppColors.getBackgroundColor(context),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: AppColors.getCardColor(context),
                  shape: BoxShape.circle),
              child: Icon(CupertinoIcons.back,
                  color: AppColors.getTextPrimaryColor(context), size: 18),
            ),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            'Payment Limit',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.getTextPrimaryColor(context),
            ),
          ),
          centerTitle: true,
        ),
        body: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primaryPink))
            : Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
                      child: Column(
                        children: [
                          // ── Info banner ────────────────────────────────
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  AppColors.primaryPink.withOpacity(0.12),
                                  AppColors.primaryPink.withOpacity(0.05),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                  color:
                                      AppColors.primaryPink.withOpacity(0.2)),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(CupertinoIcons.shield_lefthalf_fill,
                                    color: AppColors.primaryPink, size: 22),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Wallet Payment Controls',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.primaryPink,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        widget.isOwner
                                            ? 'As the owner, you can set the maximum amount that can be paid per transaction and per day from this shared wallet.'
                                            : 'These limits are set by the wallet owner and apply to all QR payments made from this wallet.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          height: 1.5,
                                          color:
                                              AppColors.getTextSecondaryColor(
                                                      context)
                                                  .withOpacity(0.85),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 20),

                          // ── Today's usage card ─────────────────────────
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: AppColors.getCardColor(context),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                  color: AppColors.getDividerColor(context)
                                      .withOpacity(0.5)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Today's Usage",
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.getTextSecondaryColor(
                                        context),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    _usageStat(
                                        'Used',
                                        '$_currency ${_usedToday.toStringAsFixed(2)}',
                                        AppColors.primaryPink),
                                    _usageDivider(),
                                    _usageStat(
                                        'Remaining',
                                        '$_currency ${_remainingToday.toStringAsFixed(2)}',
                                        Colors.green),
                                    _usageDivider(),
                                    _usageStat(
                                        'Daily Limit',
                                        '$_currency ${_dailyPayment.toStringAsFixed(2)}',
                                        AppColors.getTextSecondaryColor(
                                            context)),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                // Progress bar
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: _dailyPayment > 0
                                        ? (_usedToday / _dailyPayment)
                                            .clamp(0.0, 1.0)
                                        : 0,
                                    minHeight: 8,
                                    backgroundColor:
                                        AppColors.primaryPink.withOpacity(0.1),
                                    valueColor:
                                        const AlwaysStoppedAnimation<Color>(
                                            AppColors.primaryPink),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 24),

                          // ── Per-payment slider ─────────────────────────
                          _LimitSliderCard(
                            title: 'Per Payment Limit',
                            subtitle: 'Max amount per single QR payment',
                            currency: _currency,
                            value: _perPayment,
                            boundary: _getBoundary('per'),
                            enabled: widget.isOwner,
                            onChanged: (v) => setState(() {
                              _perPayment = v;
                              // per must not exceed daily
                              if (_perPayment > _dailyPayment) {
                                _dailyPayment = _perPayment;
                              }
                            }),
                          ),

                          const SizedBox(height: 20),

                          // ── Daily slider ───────────────────────────────
                          _LimitSliderCard(
                            title: 'Daily Payment Limit',
                            subtitle: 'Max total QR payments per day',
                            currency: _currency,
                            value: _dailyPayment,
                            boundary: _getBoundary('daily'),
                            enabled: widget.isOwner,
                            onChanged: (v) => setState(() {
                              _dailyPayment = v;
                              // daily must not be less than per
                              if (_dailyPayment < _perPayment) {
                                _perPayment = _dailyPayment;
                              }
                            }),
                          ),

                          if (!widget.isOwner) ...[
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.orange.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                    color: Colors.orange.withOpacity(0.25)),
                              ),
                              child: Row(
                                children: [
                                  Icon(CupertinoIcons.lock_fill,
                                      size: 14, color: Colors.orange.shade700),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Only the wallet owner can change these limits.',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.orange.shade700,
                                          fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  // ── Save button (owner only) ──────────────────────────
                  if (widget.isOwner)
                    SafeArea(
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                        decoration: BoxDecoration(
                          color: AppColors.getBackgroundColor(context),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.04),
                              blurRadius: 10,
                              offset: const Offset(0, -5),
                            ),
                          ],
                        ),
                        child: SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: ElevatedButton(
                            onPressed:
                                (_hasChanges && !_isSaving) ? _save : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryPink,
                              disabledBackgroundColor:
                                  AppColors.getDividerColor(context)
                                      .withOpacity(0.4),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18)),
                              elevation: _hasChanges ? 6 : 0,
                              shadowColor:
                                  AppColors.primaryPink.withOpacity(0.4),
                            ),
                            child: _isSaving
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2.5, color: Colors.white))
                                : Text(
                                    'Save Changes',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: _hasChanges
                                          ? Colors.white
                                          : Colors.grey,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _usageStat(String label, String value, Color valueColor) {
    return Column(
      children: [
        Text(label,
            style: TextStyle(
                fontSize: 11,
                color: AppColors.getTextSecondaryColor(context),
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(value,
            style: TextStyle(
                fontSize: 13, fontWeight: FontWeight.w800, color: valueColor)),
      ],
    );
  }

  Widget _usageDivider() => Container(
      width: 1, height: 30, color: AppColors.getDividerColor(context));
}

// ── Slider card (same style as personal limits) ──────────────────────────────

class _LimitSliderCard extends StatefulWidget {
  final String title;
  final String subtitle;
  final String currency;
  final double value;
  final Map<String, double> boundary;
  final bool enabled;
  final ValueChanged<double> onChanged;

  const _LimitSliderCard({
    required this.title,
    required this.subtitle,
    required this.currency,
    required this.value,
    required this.boundary,
    required this.enabled,
    required this.onChanged,
  });

  @override
  State<_LimitSliderCard> createState() => _LimitSliderCardState();
}

class _LimitSliderCardState extends State<_LimitSliderCard> {
  late TextEditingController _ctrl;
  late FocusNode _focus;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: _fmt(widget.value));
    _focus = FocusNode();
    _focus.addListener(() {
      if (!_focus.hasFocus)
        _validate();
      else {
        _ctrl.selection =
            TextSelection(baseOffset: 0, extentOffset: _ctrl.text.length);
      }
      setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant _LimitSliderCard old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value && !_focus.hasFocus) {
      _ctrl.text = _fmt(widget.value);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  String _fmt(double v) {
    final s = v.toStringAsFixed(0);
    final reg = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
    return s.replaceAllMapped(reg, (m) => '${m[1]},');
  }

  double _parse(String t) =>
      double.tryParse(t.replaceAll(',', '')) ?? widget.boundary['min']!;

  void _validate() {
    double v = _parse(_ctrl.text);
    v = v.clamp(widget.boundary['min']!, widget.boundary['max']!);
    widget.onChanged(v);
    _ctrl.text = _fmt(v);
  }

  @override
  Widget build(BuildContext context) {
    double safe =
        widget.value.clamp(widget.boundary['min']!, widget.boundary['max']!);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.getCardColor(context),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: _focus.hasFocus
              ? AppColors.primaryPink
              : AppColors.getDividerColor(context).withOpacity(0.7),
        ),
        boxShadow: [
          if (_focus.hasFocus)
            BoxShadow(
                color: AppColors.primaryPink.withOpacity(0.1),
                blurRadius: 16,
                offset: const Offset(0, 6))
          else
            BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 10,
                offset: const Offset(0, 4)),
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
          const SizedBox(height: 2),
          Text(widget.subtitle,
              style: TextStyle(
                  fontSize: 11,
                  color: AppColors.getTextSecondaryColor(context)
                      .withOpacity(0.6))),
          const SizedBox(height: 14),

          // Amount display / input
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(widget.currency,
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: widget.enabled
                          ? AppColors.primaryPink.withOpacity(0.85)
                          : AppColors.getTextSecondaryColor(context))),
              const SizedBox(width: 6),
              if (widget.enabled)
                IntrinsicWidth(
                  child: TextField(
                    controller: _ctrl,
                    focusNode: _focus,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      _NumberFormatter(),
                    ],
                    style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        color: _focus.hasFocus
                            ? AppColors.primaryPink
                            : AppColors.getTextPrimaryColor(context),
                        letterSpacing: -1),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                    onChanged: (t) {
                      final v = _parse(t);
                      if (v >= widget.boundary['min']! &&
                          v <= widget.boundary['max']!) {
                        widget.onChanged(v);
                      }
                    },
                    onSubmitted: (_) => _validate(),
                  ),
                )
              else
                Text(
                  _fmt(widget.value),
                  style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      color: AppColors.getTextPrimaryColor(context),
                      letterSpacing: -1),
                ),
            ],
          ),

          const SizedBox(height: 20),

          // Slider
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: widget.enabled
                  ? AppColors.primaryPink
                  : AppColors.getDividerColor(context),
              inactiveTrackColor: AppColors.primaryPink.withOpacity(0.1),
              thumbColor: widget.enabled ? Colors.white : Colors.grey.shade300,
              trackHeight: 10,
              thumbShape: const RoundSliderThumbShape(
                  enabledThumbRadius: 14, elevation: 4),
              overlayColor: AppColors.primaryPink.withOpacity(0.1),
            ),
            child: Slider(
              value: safe,
              min: widget.boundary['min']!,
              max: widget.boundary['max']!,
              divisions:
                  ((widget.boundary['max']! - widget.boundary['min']!) / 50)
                      .round()
                      .clamp(1, 1000),
              onChanged: widget.enabled
                  ? (v) {
                      HapticFeedback.selectionClick();
                      widget.onChanged(v);
                    }
                  : null,
            ),
          ),

          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Min. ${widget.currency} ${_fmt(widget.boundary['min']!)}',
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.getTextSecondaryColor(context)
                        .withOpacity(0.55)),
              ),
              Text(
                'Max. ${widget.currency} ${_fmt(widget.boundary['max']!)}',
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.getTextSecondaryColor(context)
                        .withOpacity(0.55)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue nv) {
    if (nv.text.isEmpty) return nv.copyWith(text: '');
    final digits = nv.text.replaceAll(',', '');
    final parsed = int.tryParse(digits);
    if (parsed == null) return old;
    final s = parsed.toString();
    String fmt = '';
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && i % 3 == 0) fmt = ',$fmt';
      fmt = s[s.length - 1 - i] + fmt;
    }
    return TextEditingValue(
        text: fmt, selection: TextSelection.collapsed(offset: fmt.length));
  }
}
