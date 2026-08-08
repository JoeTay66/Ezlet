import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/data/currency.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/services/auth_service.dart';
import 'package:fyptest1/services/currency_service.dart';
import 'package:fyptest1/services/notification_service.dart';
import 'package:fyptest1/services/user_currency_service.dart';
import 'package:fyptest1/services/secure_storage_service.dart';
import 'package:fyptest1/services/stripe_payment_service.dart';
import 'package:fyptest1/views/widgets/addMoney/paymentMethod_picker.dart';
import 'package:fyptest1/utils/auth_verifier.dart';
import 'package:fyptest1/screens/auth/pin_setup_screen.dart';
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'dart:async';

const _pink = AppColors.primaryPink;
const _darkPink = AppColors.darkPink;

class TopupSharedWalletPage extends StatefulWidget {
  final String walletId;
  final int userId;
  final String currencyCode;
  final String walletName;

  const TopupSharedWalletPage({
    super.key,
    required this.walletId,
    required this.userId,
    required this.currencyCode,
    required this.walletName,
  });

  @override
  State<TopupSharedWalletPage> createState() => _TopupSharedWalletPageState();
}

class _TopupSharedWalletPageState extends State<TopupSharedWalletPage>
    with SingleTickerProviderStateMixin {
  String _source = 'personal';
  final _amountCtrl = TextEditingController();
  final ScreenshotController _screenshotController = ScreenshotController();
  double _personalBalance = 0.0;
  bool _loadingBalance = true;
  bool _processing = false;
  bool _topUpLoading = false;

  String _selectedPaymentMethod = 'Add New Card';
  Map<String, dynamic>? _selectedPM;
  List<Map<String, dynamic>> _allWallets = [];

  late AnimationController _pulseCtrl;
  late Animation<double> _pulseAnim;

  static const _supported = [
    'MYR',
    'USD',
    'SGD',
    'JPY',
    'HKD',
    'THB',
    'AUD',
    'GBP',
    'CAD'
  ];

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1800))
      ..repeat(reverse: true);
    _pulseAnim = Tween(begin: 1.0, end: 1.035)
        .animate(CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut));
    _loadData();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final session = await SecureStorageService.getUserSession();
      if (session == null) return;
      final accounts =
          await UserCurrencyService.getUserCurrencies(session['userId']);
      final converted = UserCurrencyService.convertToUIFormat(accounts);
      final acc =
          converted.where((c) => c['code'] == widget.currencyCode).toList();
      if (mounted) {
        setState(() {
          _allWallets = converted
              .where((c) => _supported.contains(c['code']))
              .map((c) => {
                    'code': c['code'] as String,
                    'balance': double.tryParse(c['amount'].toString()) ?? 0.0,
                  })
              .toList();
          _personalBalance = acc.isNotEmpty
              ? double.tryParse(acc.first['amount'].toString()) ?? 0.0
              : 0.0;
          _loadingBalance = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingBalance = false);
    }
  }

  double get _amount => double.tryParse(_amountCtrl.text) ?? 0.0;
  bool get _isInsufficient =>
      _source == 'personal' && _amount > 0 && _amount > _personalBalance;
  bool get _canProceed {
    if (_amount <= 0) return false;
    if (_source == 'card') return _selectedPM != null;
    return true;
  }

  // ── Viable conversion sources ──────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> _getViableSources(double shortfall) async {
    final viable = <Map<String, dynamic>>[];
    for (final w in _allWallets) {
      final code = w['code'] as String;
      if (code == widget.currencyCode) continue;
      final bal = w['balance'] as double;
      if (bal <= 0) continue;
      try {
        final gross = shortfall / (1 - 0.025);
        final rSrcPerTgt = await CurrencyService.calculateExchangeAmount(
            1.0, widget.currencyCode, code);
        final cost = gross * rSrcPerTgt;
        if (bal >= cost) {
          final rTgtPerSrc = await CurrencyService.calculateExchangeAmount(
              1.0, code, widget.currencyCode);
          viable.add({
            'code': code,
            'balance': bal,
            'cost_in_source': cost,
            'rate_target_per_source': rTgtPerSrc,
          });
        }
      } catch (_) {}
    }
    return viable;
  }

  Future<void> _onConvertAndTopUp() async {
    final shortfall = _amount - _personalBalance;
    setState(() => _topUpLoading = true);
    final viable = await _getViableSources(shortfall);
    setState(() => _topUpLoading = false);
    if (!mounted) return;
    if (viable.isEmpty) {
      _showNoFundsDialog();
      return;
    }
    _showConversionSheet(shortfall, viable);
  }

  void _showNoFundsDialog() {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppColors.getSurfaceColor(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1), shape: BoxShape.circle),
              child: const Icon(CupertinoIcons.exclamationmark_circle_fill,
                  color: Colors.red, size: 32),
            ),
            const SizedBox(height: 18),
            Text('Insufficient Funds',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.getTextPrimaryColor(context))),
            const SizedBox(height: 10),
            Text(
              'None of your other wallets have enough balance after the 2.5% conversion fee.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 13,
                  color: AppColors.getTextSecondaryColor(context),
                  height: 1.5),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                    backgroundColor: _pink,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    elevation: 0),
                child: const Text('Got it',
                    style: TextStyle(
                        fontWeight: FontWeight.w700, color: Colors.white)),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  void _showConversionSheet(
      double shortfall, List<Map<String, dynamic>> viable) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _ConversionSheet(
        shortfall: shortfall,
        targetCurrency: widget.currencyCode,
        viableSources: viable,
        onConfirm: (code, cost) async {
          Navigator.pop(context);
          await _executeConversionAndTopUp(
              sourceCode: code, costInSource: cost, shortfall: shortfall);
        },
      ),
    );
  }

// Replace _executeConversionAndTopUp in topup_shared_wallet_page.dart

  Future<void> _executeConversionAndTopUp({
    required String sourceCode,
    required double costInSource,
    required double shortfall,
  }) async {
    if (!await _checkAndVerifyPin()) return;
    setState(() => _processing = true);
    try {
      // Truncate to 4dp without rounding — same as ConvertCurrencyPage
      double trunc4(double v) => (v * 10000).floorToDouble() / 10000;

      final rate = await CurrencyService.calculateExchangeAmount(
          1.0, sourceCode, widget.currencyCode);

      final grossRaw = costInSource * rate;
      final feeRaw = grossRaw * 0.025;
      final gross = trunc4(grossRaw);
      final fee = trunc4(feeRaw);
      final net = trunc4(gross - fee);

      // ── Step 1: Convert (happens first, gets earlier timestamp) ───────────
      await ApiService.convertCurrency(
        userId: widget.userId,
        fromCurrency: sourceCode,
        toCurrency: widget.currencyCode,
        fromAmount: costInSource,
        toAmount: net,
        feeAmount: fee,
        exchangeRate: rate,
        feeRate: 0.025,
      );

      // ── Small delay so topup record always has a later timestamp ──────────
      await Future.delayed(const Duration(seconds: 2));

      // ── Step 2: Top up shared wallet ───────────────────────────────────────
      await ApiService.topUpSharedWallet(
        walletId: widget.walletId,
        userId: widget.userId,
        amount: _amount,
        source: 'personal',
      );

      await ApiService.notifyWalletMembers(
        walletId: widget.walletId,
        senderUserId: widget.userId.toString(),
        type: 'topup',
        amount: _amount,
        currency: widget.currencyCode,
        walletName: widget.walletName,
      );

      if (mounted) {
        setState(() => _processing = false);
        if (_source == 'personal') {
          await NotificationService.showPersonalWalletDeductedNotification(
            currency: widget.currencyCode,
            amount: _amount.toStringAsFixed(2),
            walletName: widget.walletName,
          );
        }

        await NotificationService.showTopUpNotification(
          isSuccess: true,
          currency: widget.currencyCode,
          amount: _amount.toStringAsFixed(2),
          walletName: widget.walletName,
        );

        _navigateToSuccess();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _processing = false);
        await NotificationService.showTopUpNotification(
          isSuccess: false,
          currency: widget.currencyCode,
          amount: _amount.toStringAsFixed(2),
          walletName: widget.walletName,
        );

        _showSnack(e.toString().replaceAll('Exception: ', ''), isError: true);
      }
    }
  }

  Future<void> _initiateTopUp() async {
    HapticFeedback.lightImpact();
    final confirmed = await _showConfirmSheet();
    if (!confirmed) return;
    if (!await _checkAndVerifyPin()) return;
    await _executeTopUp();
  }

  Future<bool> _checkAndVerifyPin() async {
    final hasPIN = await AuthService.hasPINSetup();
    if (!hasPIN) {
      final setup = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.getSurfaceColor(context),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text('Security Required',
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.getTextPrimaryColor(context))),
          content: Text('Please set up your payment PIN before proceeding.',
              style:
                  TextStyle(color: AppColors.getTextSecondaryColor(context))),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text('Cancel',
                    style: TextStyle(
                        color: AppColors.getTextSecondaryColor(context)))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: _pink,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10))),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Set Up PIN',
                  style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
      if (setup == true && mounted) {
        final ok = await Navigator.push<bool>(
            context, MaterialPageRoute(builder: (_) => const PINSetupScreen()));
        if (ok == true) return await _checkAndVerifyPin();
      }
      return false;
    }
    return await verifyIdentity(
      context,
      reason: 'Confirm wallet top up',
    );
  }

  Future<void> _executeTopUp() async {
    setState(() => _processing = true);
    try {
      if (_source == 'card') {
        final result = await StripePaymentService.processPayment(
          context: context,
          amount: _amount,
          currency: widget.currencyCode,
          paymentMethodId: _selectedPM!['id'],
          metadata: {
            'wallet_id': widget.walletId,
            'wallet_name': widget.walletName,
            'top_up_type': 'shared_wallet',
          },
        );
        if (!result['success'])
          throw Exception(result['error'] ?? 'Card payment failed');
      }
      await ApiService.topUpSharedWallet(
        walletId: widget.walletId,
        userId: widget.userId,
        amount: _amount,
        source: _source,
      );

      await ApiService.notifyWalletMembers(
        walletId: widget.walletId,
        senderUserId: widget.userId.toString(),
        type: 'topup',
        amount: _amount,
        currency: widget.currencyCode,
        walletName: widget.walletName,
      );

      if (mounted) {
        setState(() => _processing = false);
        if (_source == 'personal') {
          await NotificationService.showPersonalWalletDeductedNotification(
            currency: widget.currencyCode,
            amount: _amount.toStringAsFixed(2),
            walletName: widget.walletName,
          );
        }

        await NotificationService.showTopUpNotification(
          isSuccess: true,
          currency: widget.currencyCode,
          amount: _amount.toStringAsFixed(2),
          walletName: widget.walletName,
        );
        _navigateToSuccess();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _processing = false);
        await NotificationService.showTopUpNotification(
          isSuccess: false,
          currency: widget.currencyCode,
          amount: _amount.toStringAsFixed(2),
          walletName: widget.walletName,
        );
        _showSnack(e.toString().replaceAll('Exception: ', ''), isError: true);
      }
    }
  }

  void _navigateToSuccess() {
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (_, a1, __) => _TopupSuccessPage(
          amount: _amount,
          currency: widget.currencyCode,
          walletName: widget.walletName,
        ),
        transitionsBuilder: (_, a1, __, child) =>
            FadeTransition(opacity: a1, child: child),
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  Future<bool> _showConfirmSheet() async {
    return await showModalBottomSheet<bool>(
          context: context,
          backgroundColor: Colors.transparent,
          isScrollControlled: true,
          builder: (_) => _ConfirmSheet(
            amount: _amount,
            currency: widget.currencyCode,
            walletName: widget.walletName,
            sourceLabel: _source == 'personal'
                ? 'Personal ${widget.currencyCode} Wallet'
                : StripePaymentService.formatPaymentMethodForDisplay(
                    _selectedPM!),
            sourceIcon: _source == 'personal'
                ? CupertinoIcons.money_dollar_circle_fill
                : CupertinoIcons.creditcard_fill,
          ),
        ) ??
        false;
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? Colors.red : Colors.green.shade600,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ));
  }

  // ──────────────────────────────────────────────────────────────────────────
  // BUILD
  // ──────────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final isBusy = _processing || _topUpLoading;
    final showConvert = _isInsufficient && _source == 'personal';

    return Scaffold(
      backgroundColor: AppColors.getBackgroundColor(context),
      body: Column(children: [
        _buildHeader(),
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 28),
                _buildAmountHero(),
                const SizedBox(height: 28),
                _sectionLabel('Payment Source'),
                const SizedBox(height: 12),
                _buildSourceOption(
                  value: 'personal',
                  icon: CupertinoIcons.money_dollar_circle_fill,
                  title: 'Personal ${widget.currencyCode} Wallet',
                  subtitle: _loadingBalance
                      ? 'Loading balance...'
                      : '${_personalBalance.toStringAsFixed(2)} ${widget.currencyCode} available',
                  badge: _loadingBalance
                      ? null
                      : _personalBalance > 0
                          ? _pill(
                              _personalBalance.toStringAsFixed(2), Colors.green)
                          : _pill('Empty', Colors.orange),
                ),
                const SizedBox(height: 10),
                _buildCardOption(),
                if (_isInsufficient) ...[
                  const SizedBox(height: 16),
                  _buildInsufficientBanner(),
                ],
              ],
            ),
          ),
        ),
        _buildBottomArea(isBusy, showConvert),
      ]),
    );
  }

  // ── Gradient header ────────────────────────────────────────────────────────
  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
            colors: [_pink, _darkPink],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
          child: Column(children: [
            Row(children: [
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      shape: BoxShape.circle),
                  child: const Icon(CupertinoIcons.back,
                      color: Colors.white, size: 20),
                ),
              ),
              const Expanded(
                child: Text('Top Up Wallet',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 38),
            ]),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.18),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white.withOpacity(0.3)),
              ),
              child: Row(children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      shape: BoxShape.circle),
                  child: ClipOval(
                    child: Image.asset(
                        CurrencyData.getCurrencyFlag(widget.currencyCode),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(
                            CupertinoIcons.creditcard,
                            color: Colors.white,
                            size: 20)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.walletName,
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 15)),
                        Text(widget.currencyCode,
                            style: TextStyle(
                                color: Colors.white.withOpacity(0.7),
                                fontSize: 12)),
                      ]),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text('Shared',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700)),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  // ── Hero amount input ──────────────────────────────────────────────────────
  Widget _buildAmountHero() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
      decoration: BoxDecoration(
        color: AppColors.getCardColor(context),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
              color: _pink.withOpacity(0.07),
              blurRadius: 20,
              offset: const Offset(0, 8))
        ],
      ),
      child: Column(children: [
        Text('Enter Amount',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.getTextSecondaryColor(context),
                letterSpacing: 0.5)),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(widget.currencyCode,
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w800, color: _pink)),
            const SizedBox(width: 8),
            Flexible(
              child: IntrinsicWidth(
                child: TextField(
                  controller: _amountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 52,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -2,
                    color: _amount > 0
                        ? AppColors.getTextPrimaryColor(context)
                        : AppColors.getTextSecondaryColor(context)
                            .withOpacity(0.25),
                  ),
                  decoration: InputDecoration(
                    hintText: '0.00',
                    hintStyle: TextStyle(
                        fontSize: 52,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -2,
                        color: AppColors.getTextSecondaryColor(context)
                            .withOpacity(0.2)),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ),
          ],
        ),
        if (_source == 'personal' && !_loadingBalance) ...[
          const SizedBox(height: 14),
          Container(
              height: 1,
              color: AppColors.getDividerColor(context).withOpacity(0.35)),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.wallet_outlined,
                size: 13,
                color: _isInsufficient
                    ? AppColors.warningRed
                    : AppColors.getTextSecondaryColor(context)),
            const SizedBox(width: 5),
            Text(
              'Balance: ${_personalBalance.toStringAsFixed(2)} ${widget.currencyCode}',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _isInsufficient
                      ? AppColors.warningRed
                      : AppColors.getTextSecondaryColor(context)),
            ),
          ]),
        ],
      ]),
    );
  }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.only(left: 2),
        child: Text(text.toUpperCase(),
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.getTextSecondaryColor(context),
                letterSpacing: 0.8)),
      );

  Widget _pill(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.25)),
        ),
        child: Text(text,
            style: TextStyle(
                fontSize: 11, fontWeight: FontWeight.w700, color: color)),
      );

  Widget _buildSourceOption({
    required String value,
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? badge,
  }) {
    final sel = _source == value;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _source = value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color:
              sel ? _pink.withOpacity(0.06) : AppColors.getCardColor(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: sel ? _pink : AppColors.getDividerColor(context),
              width: sel ? 1.6 : 1),
          boxShadow: sel
              ? [
                  BoxShadow(
                      color: _pink.withOpacity(0.1),
                      blurRadius: 12,
                      offset: const Offset(0, 4))
                ]
              : [],
        ),
        child: Row(children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
                gradient: sel
                    ? const LinearGradient(
                        colors: [_pink, _darkPink],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight)
                    : null,
                color: sel ? null : AppColors.getBackgroundColor(context),
                borderRadius: BorderRadius.circular(13)),
            child: Icon(icon,
                color: sel
                    ? Colors.white
                    : AppColors.getTextSecondaryColor(context),
                size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: AppColors.getTextPrimaryColor(context))),
              const SizedBox(height: 3),
              Text(subtitle,
                  style: TextStyle(
                      fontSize: 12,
                      color: AppColors.getTextSecondaryColor(context))),
            ]),
          ),
          if (badge != null) ...[const SizedBox(width: 8), badge],
          const SizedBox(width: 8),
          if (sel)
            const Icon(CupertinoIcons.checkmark_circle_fill,
                color: _pink, size: 20)
          else
            Icon(CupertinoIcons.circle,
                color: AppColors.getDividerColor(context), size: 20),
        ]),
      ),
    );
  }

  Widget _buildCardOption() {
    final sel = _source == 'card';
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _source = 'card');
        _showPMPicker();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color:
              sel ? _pink.withOpacity(0.06) : AppColors.getCardColor(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: sel ? _pink : AppColors.getDividerColor(context),
              width: sel ? 1.6 : 1),
          boxShadow: sel
              ? [
                  BoxShadow(
                      color: _pink.withOpacity(0.1),
                      blurRadius: 12,
                      offset: const Offset(0, 4))
                ]
              : [],
        ),
        child: Row(children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
                gradient: sel
                    ? const LinearGradient(
                        colors: [_pink, _darkPink],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight)
                    : null,
                color: sel ? null : AppColors.getBackgroundColor(context),
                borderRadius: BorderRadius.circular(13)),
            child: _selectedPM != null
                ? Icon(
                    StripePaymentService.getCardIcon(
                        _selectedPM!['card']?['brand']?.toLowerCase() ?? ''),
                    color: sel
                        ? Colors.white
                        : StripePaymentService.getCardColor(
                            _selectedPM!['card']?['brand']?.toLowerCase() ??
                                ''),
                    size: 22)
                : Icon(CupertinoIcons.creditcard,
                    color: sel
                        ? Colors.white
                        : AppColors.getTextSecondaryColor(context),
                    size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Credit / Debit Card',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: AppColors.getTextPrimaryColor(context))),
              const SizedBox(height: 3),
              Text(
                  _selectedPM != null
                      ? StripePaymentService.formatPaymentMethodForDisplay(
                          _selectedPM!)
                      : 'Tap to select card',
                  style: TextStyle(
                      fontSize: 12,
                      color: AppColors.getTextSecondaryColor(context))),
            ]),
          ),
          if (sel && _selectedPM != null)
            const Icon(CupertinoIcons.checkmark_circle_fill,
                color: _pink, size: 20)
          else
            Icon(CupertinoIcons.chevron_right,
                color:
                    AppColors.getTextSecondaryColor(context).withOpacity(0.4),
                size: 16),
        ]),
      ),
    );
  }

  Widget _buildInsufficientBanner() {
    final need = (_amount - _personalBalance).toStringAsFixed(2);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _pink.withOpacity(0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _pink.withOpacity(0.25)),
      ),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
              color: _pink.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10)),
          child: const Icon(CupertinoIcons.arrow_2_circlepath,
              color: _pink, size: 15),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            'Need $need more ${widget.currencyCode}. Tap "Convert & Top Up" to auto-convert from another wallet (2.5% fee).',
            style: const TextStyle(fontSize: 12.5, color: _pink, height: 1.45),
          ),
        ),
      ]),
    );
  }

  Widget _buildBottomArea(bool isBusy, bool showConvert) {
    final canAct = !isBusy && _canProceed;
    final label = isBusy
        ? (_topUpLoading ? 'Checking wallets...' : 'Processing...')
        : showConvert
            ? 'Convert & Top Up'
            : _amount > 0
                ? 'Top Up ${_amount.toStringAsFixed(2)} ${widget.currencyCode}'
                : 'Enter an amount';

    return Container(
      padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 14,
          bottom: MediaQuery.of(context).padding.bottom + 16),
      decoration: BoxDecoration(
        color: AppColors.getSurfaceColor(context),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 16,
              offset: const Offset(0, -4))
        ],
      ),
      child: AnimatedBuilder(
        animation: _pulseAnim,
        builder: (_, child) => Transform.scale(
          scale: canAct ? _pulseAnim.value : 1.0,
          child: child,
        ),
        child: AnimatedOpacity(
          opacity: canAct ? 1.0 : 0.4,
          duration: const Duration(milliseconds: 250),
          child: GestureDetector(
            onTap: canAct
                ? () => showConvert ? _onConvertAndTopUp() : _initiateTopUp()
                : null,
            child: Container(
              height: 56,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [_pink, _darkPink],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight),
                borderRadius: BorderRadius.circular(18),
                boxShadow: canAct
                    ? [
                        BoxShadow(
                            color: _pink.withOpacity(0.4),
                            blurRadius: 16,
                            offset: const Offset(0, 6))
                      ]
                    : [],
              ),
              alignment: Alignment.center,
              child: isBusy
                  ? Row(mainAxisSize: MainAxisSize.min, children: [
                      const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2.5)),
                      const SizedBox(width: 10),
                      Text(label,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w600)),
                    ])
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(
                          showConvert
                              ? CupertinoIcons.arrow_2_circlepath
                              : CupertinoIcons.arrow_up_circle_fill,
                          color: Colors.white,
                          size: 20),
                      const SizedBox(width: 8),
                      Text(label,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.2)),
                    ]),
            ),
          ),
        ),
      ),
    );
  }

  void _showPMPicker() {
    PaymentMethodPicker.show(context,
        currency: widget.currencyCode,
        selectedMethod: _selectedPaymentMethod, onMethodSelected:
            (String method, {Map<String, dynamic>? paymentMethodData}) {
      setState(() {
        _selectedPaymentMethod = method;
        _selectedPM = paymentMethodData;
      });
    });
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// CONFIRM BOTTOM SHEET  —  beautiful replacement for AlertDialog
// ═══════════════════════════════════════════════════════════════════════════════

class _ConfirmSheet extends StatelessWidget {
  final double amount;
  final String currency;
  final String walletName;
  final String sourceLabel;
  final IconData sourceIcon;

  const _ConfirmSheet({
    required this.amount,
    required this.currency,
    required this.walletName,
    required this.sourceLabel,
    required this.sourceIcon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.getSurfaceColor(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      ),
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom +
              MediaQuery.of(context).padding.bottom +
              24,
          top: 12,
          left: 24,
          right: 24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
              color: AppColors.getDividerColor(context),
              borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(height: 24),

        // Gradient icon
        Container(
          width: 70,
          height: 70,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
                colors: [_pink, _darkPink],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                  color: _pink.withOpacity(0.35),
                  blurRadius: 18,
                  offset: const Offset(0, 6))
            ],
          ),
          child: const Icon(CupertinoIcons.arrow_up_circle_fill,
              color: Colors.white, size: 32),
        ),
        const SizedBox(height: 16),

        Text('Confirm Top Up',
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: AppColors.getTextPrimaryColor(context))),
        const SizedBox(height: 4),
        Text('Review the details below',
            style: TextStyle(
                fontSize: 13, color: AppColors.getTextSecondaryColor(context))),
        const SizedBox(height: 22),

        // Big amount display
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 22),
          decoration: BoxDecoration(
            gradient: LinearGradient(
                colors: [_pink.withOpacity(0.08), _darkPink.withOpacity(0.04)]),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _pink.withOpacity(0.2)),
          ),
          child: Column(children: [
            Text(currency,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.getTextSecondaryColor(context),
                    letterSpacing: 1)),
            const SizedBox(height: 4),
            Text(amount.toStringAsFixed(2),
                style: const TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.w900,
                    color: _pink,
                    letterSpacing: -2)),
          ]),
        ),
        const SizedBox(height: 14),

        // Detail rows card
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.getCardColor(context),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: AppColors.getDividerColor(context).withOpacity(0.5)),
          ),
          child: Column(children: [
            _detailRow(context,
                icon: CupertinoIcons.creditcard_fill,
                label: 'Wallet',
                value: walletName),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Divider(
                  height: 0,
                  color: AppColors.getDividerColor(context).withOpacity(0.5)),
            ),
            _detailRow(context,
                icon: sourceIcon, label: 'From', value: sourceLabel),
          ]),
        ),
        const SizedBox(height: 22),

        // Buttons
        Row(children: [
          Expanded(
            child: GestureDetector(
              onTap: () => Navigator.pop(context, false),
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  color: AppColors.getDividerColor(context).withOpacity(0.4),
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: Text('Cancel',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.getTextSecondaryColor(context))),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: GestureDetector(
              onTap: () => Navigator.pop(context, true),
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [_pink, _darkPink],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                        color: _pink.withOpacity(0.4),
                        blurRadius: 12,
                        offset: const Offset(0, 5))
                  ],
                ),
                alignment: Alignment.center,
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(CupertinoIcons.checkmark, color: Colors.white, size: 16),
                  SizedBox(width: 6),
                  Text('Confirm',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Colors.white)),
                ]),
              ),
            ),
          ),
        ]),
      ]),
    );
  }

  Widget _detailRow(BuildContext context,
      {required IconData icon, required String label, required String value}) {
    return Row(children: [
      Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
            color: _pink.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: _pink, size: 17),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label,
              style: TextStyle(
                  fontSize: 11,
                  color: AppColors.getTextSecondaryColor(context),
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(value,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.getTextPrimaryColor(context))),
        ]),
      ),
    ]);
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// CONVERSION SHEET
// ═══════════════════════════════════════════════════════════════════════════════

class _ConversionSheet extends StatefulWidget {
  final double shortfall;
  final String targetCurrency;
  final List<Map<String, dynamic>> viableSources;
  final Function(String code, double costInSource) onConfirm;

  const _ConversionSheet({
    required this.shortfall,
    required this.targetCurrency,
    required this.viableSources,
    required this.onConfirm,
  });

  @override
  State<_ConversionSheet> createState() => _ConversionSheetState();
}

class _ConversionSheetState extends State<_ConversionSheet> {
  String? _sel;
  Map<String, dynamic>? get _selected => _sel == null
      ? null
      : widget.viableSources.firstWhere((v) => v['code'] == _sel);

  @override
  Widget build(BuildContext context) {
    final gross = widget.shortfall / (1 - 0.025);
    final fee = gross * 0.025;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.getSurfaceColor(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom +
            MediaQuery.of(context).padding.bottom +
            24,
        top: 12,
        left: 24,
        right: 24,
      ),
      child: SingleChildScrollView(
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
              const SizedBox(height: 20),
              Row(children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: _pink.withOpacity(0.1), shape: BoxShape.circle),
                  child: const Icon(CupertinoIcons.arrow_2_circlepath,
                      color: _pink, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Convert & Top Up',
                            style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.getTextPrimaryColor(context))),
                        const SizedBox(height: 2),
                        Text(
                            'Short ${widget.shortfall.toStringAsFixed(2)} ${widget.targetCurrency} · 2.5% fee applies',
                            style: TextStyle(
                                fontSize: 12,
                                color:
                                    AppColors.getTextSecondaryColor(context))),
                      ]),
                ),
              ]),
              const SizedBox(height: 18),
              Text('Select wallet to convert from',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.getTextSecondaryColor(context),
                      letterSpacing: 0.5)),
              const SizedBox(height: 10),
              ...widget.viableSources.map((src) {
                final code = src['code'] as String;
                final bal = src['balance'] as double;
                final cost = src['cost_in_source'] as double;
                final rate = src['rate_target_per_source'] as double;
                final isSel = _sel == code;
                return GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _sel = code);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isSel
                          ? _pink.withOpacity(0.06)
                          : AppColors.getCardColor(context),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: isSel
                              ? _pink
                              : AppColors.getDividerColor(context),
                          width: isSel ? 2 : 1),
                    ),
                    child: Row(children: [
                      ClipOval(
                          child: Image.asset(CurrencyData.getCurrencyFlag(code),
                              width: 36,
                              height: 36,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                  width: 36,
                                  height: 36,
                                  color: _pink.withOpacity(0.1),
                                  child: const Icon(CupertinoIcons.flag,
                                      color: _pink, size: 16)))),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Text(code,
                                    style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.getTextPrimaryColor(
                                            context))),
                                const SizedBox(width: 8),
                                Text('${bal.toStringAsFixed(2)} available',
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.getTextSecondaryColor(
                                            context))),
                              ]),
                              const SizedBox(height: 3),
                              Text(
                                'Deduct ${cost.toStringAsFixed(2)} $code  ·  1 $code = ${rate.toStringAsFixed(4)} ${widget.targetCurrency}',
                                style: TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.getTextSecondaryColor(
                                        context)),
                              ),
                            ]),
                      ),
                      const SizedBox(width: 8),
                      isSel
                          ? const Icon(CupertinoIcons.checkmark_circle_fill,
                              color: _pink, size: 22)
                          : Icon(CupertinoIcons.circle,
                              color: AppColors.getDividerColor(context),
                              size: 22),
                    ]),
                  ),
                );
              }),
              if (_selected != null) ...[
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                      color: _pink.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _pink.withOpacity(0.2))),
                  child: Column(children: [
                    _bRow(context, 'You deduct',
                        '${(_selected!['cost_in_source'] as double).toStringAsFixed(4)} $_sel'),
                    const SizedBox(height: 2),
                    _bRow(context, 'Gross converted',
                        '${gross.toStringAsFixed(2)} ${widget.targetCurrency}'),
                    const SizedBox(height: 8),
                    _bRow(context, 'Conversion fee (2.5%)',
                        '− ${fee.toStringAsFixed(2)} ${widget.targetCurrency}',
                        valueColor: AppColors.warningRed),
                    Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child:
                            Divider(height: 0, color: _pink.withOpacity(0.2))),
                    _bRow(context, 'Added to ${widget.targetCurrency} wallet',
                        '+${widget.shortfall.toStringAsFixed(2)} ${widget.targetCurrency}',
                        valueColor: _pink, bold: true),
                  ]),
                ),
              ],
              const SizedBox(height: 18),
              AnimatedOpacity(
                opacity: _selected != null ? 1.0 : 0.4,
                duration: const Duration(milliseconds: 200),
                child: GestureDetector(
                  onTap: _selected == null
                      ? null
                      : () => widget.onConfirm(
                          _sel!, _selected!['cost_in_source'] as double),
                  child: Container(
                    width: double.infinity,
                    height: 54,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [_pink, _darkPink],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: _selected != null
                          ? [
                              BoxShadow(
                                  color: _pink.withOpacity(0.4),
                                  blurRadius: 12,
                                  offset: const Offset(0, 5))
                            ]
                          : [],
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _selected == null
                          ? 'Select a wallet first'
                          : 'Convert & Top Up',
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Colors.white),
                    ),
                  ),
                ),
              ),
            ]),
      ),
    );
  }

  Widget _bRow(BuildContext context, String l, String v,
          {Color? valueColor, bool bold = false}) =>
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(l,
            style: TextStyle(
                fontSize: 12, color: AppColors.getTextSecondaryColor(context))),
        Text(v,
            style: TextStyle(
                fontSize: 12,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                color: valueColor ?? AppColors.getTextPrimaryColor(context))),
      ]);
}

// ═══════════════════════════════════════════════════════════════════════════════
// SUCCESS PAGE
// ═══════════════════════════════════════════════════════════════════════════════

class _TopupSuccessPage extends StatefulWidget {
  final double amount;
  final String currency;
  final String walletName;

  const _TopupSuccessPage({
    required this.amount,
    required this.currency,
    required this.walletName,
  });

  @override
  State<_TopupSuccessPage> createState() => _TopupSuccessPageState();
}

class _TopupSuccessPageState extends State<_TopupSuccessPage>
    with TickerProviderStateMixin {
  late AnimationController _fadeCtrl;
  late AnimationController _scaleCtrl;
  late AnimationController _slideCtrl;
  final ScreenshotController _screenshotController = ScreenshotController();
  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(
        duration: const Duration(milliseconds: 500), vsync: this)
      ..forward();
    _scaleCtrl = AnimationController(
        duration: const Duration(milliseconds: 700), vsync: this)
      ..forward();
    _slideCtrl = AnimationController(
        duration: const Duration(milliseconds: 650), vsync: this)
      ..forward();
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    _scaleCtrl.dispose();
    _slideCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const mainColor = Color(0xFFFC8EAC);
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: Screenshot(
          controller: _screenshotController,
          child: Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFFDBAFC3),
                  Color(0xFFF9D9E6),
                  Color(0xFFDA8DB0),
                ],
              ),
            ),
            child: SafeArea(
              child: FadeTransition(
                opacity: _fadeCtrl,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 28, vertical: 40),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Spacer(),
                      ScaleTransition(
                        scale: CurvedAnimation(
                            parent: _scaleCtrl, curve: Curves.elasticOut),
                        child: Image.asset('assets/correct.png',
                            width: 210,
                            height: 210,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => const Icon(
                                CupertinoIcons.checkmark_seal_fill,
                                color: mainColor,
                                size: 160)),
                      ),
                      const SizedBox(height: 8),
                      SlideTransition(
                        position: Tween<Offset>(
                                begin: const Offset(0, 0.3), end: Offset.zero)
                            .animate(CurvedAnimation(
                                parent: _slideCtrl,
                                curve: Curves.easeOutCubic)),
                        child: const Text('TOP UP SUCCESSFUL!',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                color: mainColor,
                                letterSpacing: 2)),
                      ),
                      const SizedBox(height: 20),
                      SlideTransition(
                        position: Tween<Offset>(
                                begin: const Offset(0, 0.4), end: Offset.zero)
                            .animate(CurvedAnimation(
                                parent: _slideCtrl,
                                curve: Curves.easeOutCubic)),
                        child: Column(children: [
                          Text(
                            '${widget.amount.toStringAsFixed(2)} ${widget.currency}',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 42,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -1.5),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 18, vertical: 9),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.22),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                  color: Colors.white.withOpacity(0.3)),
                            ),
                            child:
                                Row(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(CupertinoIcons.creditcard_fill,
                                  color: Colors.white, size: 13),
                              const SizedBox(width: 7),
                              Text(widget.walletName,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700)),
                            ]),
                          ),
                        ]),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () async {
                              final image =
                                  await _screenshotController.capture();
                              if (image == null) return;
                              final dir = await getTemporaryDirectory();
                              final file = File('${dir.path}/receipt.png');
                              await file.writeAsBytes(image);
                              await Share.shareXFiles([XFile(file.path)],
                                  subject: 'Top Up Receipt');
                            },
                            child: Container(
                              width: 58,
                              height: 58,
                              margin: const EdgeInsets.only(right: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFC8EAC),
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: const Color(0xFFFC8EAC)
                                        .withOpacity(0.5),
                                    width: 1.5),
                              ),
                              child: const Icon(CupertinoIcons.share,
                                  color: Color.fromARGB(255, 255, 255, 255),
                                  size: 26),
                            ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => Navigator.of(context).pop(true),
                              child: Container(
                                height: 58,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFC8EAC),
                                  borderRadius: BorderRadius.circular(30),
                                  boxShadow: [
                                    BoxShadow(
                                        color: const Color(0xFFFC8EAC)
                                            .withOpacity(0.45),
                                        blurRadius: 18,
                                        offset: const Offset(0, 8))
                                  ],
                                ),
                                alignment: Alignment.center,
                                child: const Text('Done',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.5)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
