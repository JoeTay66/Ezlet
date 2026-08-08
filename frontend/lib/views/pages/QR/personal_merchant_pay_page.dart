import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/data/currency.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/services/auth_service.dart';
import 'package:fyptest1/services/currency_service.dart';
import 'package:fyptest1/services/notification_service.dart';
import 'package:fyptest1/services/user_currency_service.dart';
import 'package:fyptest1/utils/auth_verifier.dart';
import 'package:fyptest1/screens/auth/pin_setup_screen.dart';
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

const _supportedCurrencies = [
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

class PersonalMerchantPayPage extends StatefulWidget {
  final int userId;
  final String merchantName;
  final String category;

  const PersonalMerchantPayPage({
    super.key,
    required this.userId,
    required this.merchantName,
    required this.category,
  });

  @override
  State<PersonalMerchantPayPage> createState() =>
      _PersonalMerchantPayPageState();
}

class _PersonalMerchantPayPageState extends State<PersonalMerchantPayPage> {
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final ScreenshotController _screenshotController = ScreenshotController();

  List<Map<String, dynamic>> _wallets = [];
  String? _selectedCurrency;
  bool _loading = true;
  bool _processing = false;
  bool _topUpLoading = false;

  @override
  void initState() {
    super.initState();
    _loadWallets();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadWallets() async {
    try {
      final accounts =
          await UserCurrencyService.getUserCurrencies(widget.userId);
      final active = accounts
          .where((a) => _supportedCurrencies.contains(a.currencyCode))
          .map((a) => {'currency_code': a.currencyCode, 'balance': a.balance})
          .toList();
      setState(() {
        _wallets = active;
        _selectedCurrency =
            active.isNotEmpty ? active.first['currency_code'] as String : null;
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  double get _selectedBalance {
    if (_selectedCurrency == null) return 0;
    final idx =
        _wallets.indexWhere((w) => w['currency_code'] == _selectedCurrency);
    return idx == -1 ? 0 : (_wallets[idx]['balance'] as num).toDouble();
  }

  double get _amount => double.tryParse(_amountCtrl.text) ?? 0;
  bool get _isInsufficient => _amount > 0 && _amount > _selectedBalance;
  bool get _canPay =>
      !_processing &&
      !_topUpLoading &&
      _selectedCurrency != null &&
      _amount > 0;

  // ── Find wallets that can cover the shortfall via conversion ───────────────
  Future<List<Map<String, dynamic>>> _getViableSources(double shortfall) async {
    final viable = <Map<String, dynamic>>[];
    for (final w in _wallets) {
      final code = w['currency_code'] as String;
      if (code == _selectedCurrency) continue;
      final balance = (w['balance'] as num).toDouble();
      if (balance <= 0) continue;
      try {
        final grossNeeded = shortfall / (1 - 0.025);
        final rateSourcePerPay = await CurrencyService.calculateExchangeAmount(
            1.0, _selectedCurrency!, code);
        final costInSource = grossNeeded * rateSourcePerPay;
        if (balance >= costInSource) {
          final ratePayPerSource =
              await CurrencyService.calculateExchangeAmount(
                  1.0, code, _selectedCurrency!);
          viable.add({
            'code': code,
            'balance': balance,
            'cost_in_source': costInSource,
            'rate_pay_per_source': ratePayPerSource,
            'gross_needed': grossNeeded,
          });
        }
      } catch (_) {}
    }
    return viable;
  }

  Future<void> _onTopUpPressed() async {
    final shortfall = _amount - _selectedBalance;
    setState(() => _topUpLoading = true);
    final viable = await _getViableSources(shortfall);
    setState(() => _topUpLoading = false);
    if (!mounted) return;
    if (viable.isEmpty) {
      _showNoFundsDialog();
      return;
    }
    _showTopUpSheet(shortfall, viable);
  }

  void _showNoFundsDialog() {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppColors.getSurfaceColor(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1), shape: BoxShape.circle),
              child: const Icon(CupertinoIcons.exclamationmark_circle_fill,
                  color: Colors.red, size: 36),
            ),
            const SizedBox(height: 20),
            Text('Insufficient Funds',
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.getTextPrimaryColor(context))),
            const SizedBox(height: 12),
            Text(
                'None of your other wallets have enough balance to cover this payment.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 14,
                    color: AppColors.getTextSecondaryColor(context),
                    height: 1.5)),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryPink,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    elevation: 0),
                child: const Text('OK',
                    style: TextStyle(
                        fontWeight: FontWeight.w700, color: Colors.white)),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  void _showTopUpSheet(double shortfall, List<Map<String, dynamic>> viable) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _TopUpSheet(
        shortfall: shortfall,
        payCurrency: _selectedCurrency!,
        viableSources: viable,
        onConfirm: (sourceCode, costInSource) async {
          Navigator.pop(ctx);
          await _executeConvertAndPay(
            sourceCode: sourceCode,
            costInSource: costInSource,
            shortfall: shortfall,
          );
        },
      ),
    );
  }

  Future<void> _executeConvertAndPay({
    required String sourceCode,
    required double costInSource,
    required double shortfall,
  }) async {
    final hasPIN = await AuthService.hasPINSetup();
    if (!hasPIN) {
      _showPinSetupDialog();
      return;
    }
    final ok = await verifyIdentity(
      context,
      reason:
          'Confirm conversion and payment of ${_amount.toStringAsFixed(2)} ${_selectedCurrency ?? ''}',
    );
    if (!ok || !mounted) return;

    setState(() => _processing = true);
    try {
      double trunc4(double v) => (v * 10000).floorToDouble() / 10000;

      final rate = await CurrencyService.calculateExchangeAmount(
          1.0, sourceCode, _selectedCurrency!);
      final grossRaw = costInSource * rate;
      final feeRaw = grossRaw * 0.025;
      final gross = trunc4(grossRaw);
      final fee = trunc4(feeRaw);
      final net = trunc4(gross - fee);

      // Step 1: Convert
      await ApiService.convertCurrency(
        userId: widget.userId,
        fromCurrency: sourceCode,
        toCurrency: _selectedCurrency!,
        fromAmount: costInSource,
        toAmount: net,
        feeAmount: fee,
        exchangeRate: rate,
        feeRate: 0.025,
      );

      // Step 2: Pay
      await _doExpense();
    } catch (e) {
      if (mounted) {
        setState(() => _processing = false);
        _showSnack(e.toString().replaceAll('Exception: ', ''), isError: true);
      }
    }
  }

  Future<void> _onPayPressed() async {
    if (!_canPay) return;
    if (_isInsufficient) {
      _onTopUpPressed();
      return;
    }
    final hasPIN = await AuthService.hasPINSetup();
    if (!hasPIN) {
      _showPinSetupDialog();
      return;
    }
    final verified = await verifyIdentity(
      context,
      reason:
          'Confirm payment of ${_amount.toStringAsFixed(2)} ${_selectedCurrency ?? ''} to ${widget.merchantName}',
    );
    if (!verified) return;
    setState(() => _processing = true);
    await _doExpense();
  }

  Future<void> _doExpense() async {
    try {
      final note = _noteCtrl.text.trim().isEmpty
          ? widget.category
          : _noteCtrl.text.trim();
      await ApiService.recordPersonalExpense(
        userId: widget.userId,
        currencyCode: _selectedCurrency!,
        amount: _amount,
        description: '${widget.merchantName} · $note',
      );
      if (mounted) {
        setState(() => _processing = false);
        await NotificationService.showPaymentNotification(
          isSuccess: true,
          currency: _selectedCurrency!,
          amount: _amount.toStringAsFixed(2),
          merchantName: widget.merchantName,
        );
        await _showSuccessPage();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _processing = false);
        await NotificationService.showPaymentNotification(
          isSuccess: false,
          currency: _selectedCurrency!,
          amount: _amount.toStringAsFixed(2),
          merchantName: widget.merchantName,
        );
        _showSnack(e.toString().replaceAll('Exception: ', ''), isError: true);
      }
    }
  }

  void _showPinSetupDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Security Required'),
        content: const Text('Please set up your payment PIN before paying.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryPink),
            onPressed: () async {
              Navigator.pop(ctx);
              final ok = await Navigator.push<bool>(context,
                  MaterialPageRoute(builder: (_) => const PINSetupScreen()));
              if (ok == true) _onPayPressed();
            },
            child: const Text('Set Up', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _showSuccessPage() async {
    await showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black,
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (ctx, _, __) {
        const mainColor = Color(0xFFA8FF60);
        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Screenshot(
            controller: _screenshotController,
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF1B4332),
                    Color(0xFF2D5016),
                    Color(0xFF081C15)
                  ],
                ),
              ),
              child: SafeArea(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
                  child: Column(children: [
                    const Spacer(),
                    TweenAnimationBuilder<double>(
                      duration: const Duration(milliseconds: 800),
                      curve: Curves.elasticOut,
                      tween: Tween(begin: 0.0, end: 1.0),
                      builder: (_, v, __) => Transform.scale(
                        scale: v,
                        child: Image.asset('assets/correct.png',
                            width: 200, height: 200, fit: BoxFit.contain),
                      ),
                    ),
                    const SizedBox(height: 28),
                    const Text('PAYMENT SUCCESS',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                            color: mainColor,
                            letterSpacing: 2)),
                    const SizedBox(height: 16),
                    Text('${_amount.toStringAsFixed(2)} $_selectedCurrency',
                        style: const TextStyle(
                            fontSize: 42,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: -1)),
                    const SizedBox(height: 8),
                    Text(widget.merchantName,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 16,
                            color: Colors.white.withOpacity(0.7),
                            fontWeight: FontWeight.w600)),
                    const Spacer(),
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () async {
                            final image = await _screenshotController.capture();
                            if (image == null) return;
                            final dir = await getTemporaryDirectory();
                            final file = File('${dir.path}/receipt.png');
                            await file.writeAsBytes(image);
                            await Share.shareXFiles([XFile(file.path)],
                                subject: 'Payment Receipt');
                          },
                          child: Container(
                            width: 58,
                            height: 58,
                            margin: const EdgeInsets.only(right: 12),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.15),
                              shape: BoxShape.circle,
                              border: Border.all(
                                  color:
                                      const Color(0xFFA8FF60).withOpacity(0.5),
                                  width: 1.5),
                            ),
                            child: const Icon(CupertinoIcons.share,
                                color: Color(0xFFA8FF60), size: 26),
                          ),
                        ),
                        Expanded(
                          child: SizedBox(
                            height: 58,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFA8FF60),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(30)),
                                  elevation: 0),
                              onPressed: () {
                                Navigator.of(ctx).pop();
                                Future.microtask(() {
                                  if (context.mounted)
                                    Navigator.of(context).pop();
                                });
                              },
                              child: const Text('DONE',
                                  style: TextStyle(
                                      color: Color(0xFF081C15),
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ]),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? Colors.red : Colors.green,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.getBackgroundColor(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: AppColors.getCardColor(context), shape: BoxShape.circle),
            child: Icon(CupertinoIcons.back,
                color: AppColors.getTextPrimaryColor(context), size: 18),
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Pay',
            style: TextStyle(
                color: AppColors.getTextPrimaryColor(context),
                fontWeight: FontWeight.w800,
                fontSize: 18)),
        centerTitle: true,
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryPink))
          : SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Merchant card ──────────────────────────────────────────
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppColors.primaryPink.withOpacity(0.07),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: AppColors.primaryPink.withOpacity(0.25)),
                        ),
                        child: Row(children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                                color: AppColors.primaryPink.withOpacity(0.15),
                                shape: BoxShape.circle),
                            child: Center(
                                child: Text(
                                    widget.merchantName.isNotEmpty
                                        ? widget.merchantName[0].toUpperCase()
                                        : '?',
                                    style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.primaryPink))),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(widget.merchantName,
                                    style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.getTextPrimaryColor(
                                            context))),
                                const SizedBox(height: 2),
                                Text(widget.category,
                                    style: TextStyle(
                                        fontSize: 13,
                                        color: AppColors.getTextSecondaryColor(
                                            context))),
                              ])),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                                color: AppColors.primaryPink.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(20)),
                            child: const Text('QR Pay',
                                style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primaryPink)),
                          ),
                        ]),
                      ),

                      const SizedBox(height: 24),

                      // ── Currency selector ──────────────────────────────────────
                      Text('Pay with',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.getTextSecondaryColor(context))),
                      const SizedBox(height: 10),
                      _wallets.isEmpty
                          ? Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                  color: Colors.orange.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                      color: Colors.orange.withOpacity(0.3))),
                              child: const Row(children: [
                                Icon(CupertinoIcons.exclamationmark_circle,
                                    color: Colors.orange, size: 16),
                                SizedBox(width: 8),
                                Text('No wallets found',
                                    style: TextStyle(
                                        fontSize: 13, color: Colors.orange)),
                              ]))
                          : Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _wallets.map((w) {
                                final code = w['currency_code'] as String;
                                final bal = (w['balance'] as num).toDouble();
                                final sel = _selectedCurrency == code;
                                return GestureDetector(
                                  onTap: () => setState(() {
                                    _selectedCurrency = code;
                                    _amountCtrl.clear();
                                  }),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: sel
                                          ? AppColors.primaryPink
                                          : AppColors.getCardColor(context),
                                      borderRadius: BorderRadius.circular(100),
                                      border: Border.all(
                                          color: sel
                                              ? AppColors.primaryPink
                                              : AppColors.getDividerColor(
                                                  context),
                                          width: sel ? 2 : 1),
                                    ),
                                    child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(code,
                                              style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                  color: sel
                                                      ? Colors.white
                                                      : AppColors
                                                          .getTextPrimaryColor(
                                                              context))),
                                          Text(bal.toStringAsFixed(2),
                                              style: TextStyle(
                                                  fontSize: 10,
                                                  color: sel
                                                      ? Colors.white70
                                                      : AppColors
                                                          .getTextSecondaryColor(
                                                              context))),
                                        ]),
                                  ),
                                );
                              }).toList(),
                            ),

                      const SizedBox(height: 20),

                      // ── Amount input ───────────────────────────────────────────
                      Text('Amount',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.getTextSecondaryColor(context))),
                      const SizedBox(height: 10),
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.getCardColor(context),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                              color: _isInsufficient
                                  ? Colors.orange.withOpacity(0.5)
                                  : AppColors.getDividerColor(context)),
                        ),
                        child: Row(children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 18),
                            decoration: BoxDecoration(
                                border: Border(
                                    right: BorderSide(
                                        color: AppColors.getDividerColor(
                                            context)))),
                            child: Text(_selectedCurrency ?? '—',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                    color: AppColors.primaryPink)),
                          ),
                          Expanded(
                            child: TextField(
                              controller: _amountCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              autofocus: true,
                              style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  color:
                                      AppColors.getTextPrimaryColor(context)),
                              decoration: InputDecoration(
                                hintText: '0.00',
                                hintStyle: TextStyle(
                                    color:
                                        AppColors.getTextSecondaryColor(context)
                                            .withOpacity(0.35),
                                    fontSize: 26,
                                    fontWeight: FontWeight.w800),
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 16),
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ]),
                      ),

                      Padding(
                        padding: const EdgeInsets.only(top: 8, left: 4),
                        child: Row(children: [
                          Icon(CupertinoIcons.creditcard,
                              size: 13,
                              color: _isInsufficient
                                  ? Colors.orange
                                  : AppColors.getTextSecondaryColor(context)),
                          const SizedBox(width: 5),
                          Text(
                            'Available: ${_selectedBalance.toStringAsFixed(2)} ${_selectedCurrency ?? ''}',
                            style: TextStyle(
                                fontSize: 12,
                                color: _isInsufficient
                                    ? Colors.orange
                                    : AppColors.getTextSecondaryColor(context),
                                fontWeight: _isInsufficient
                                    ? FontWeight.w600
                                    : FontWeight.normal),
                          ),
                        ]),
                      ),

                      // ── Insufficient banner ────────────────────────────────────
                      if (_isInsufficient) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.primaryPink.withOpacity(0.06),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                                color: AppColors.primaryPink.withOpacity(0.2)),
                          ),
                          child: Row(children: [
                            const Icon(CupertinoIcons.arrow_2_circlepath,
                                color: AppColors.primaryPink, size: 18),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'You need ${(_amount - _selectedBalance).toStringAsFixed(2)} more $_selectedCurrency. Tap "Convert & Pay" to convert from another wallet.',
                                style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.primaryPink,
                                    height: 1.4),
                              ),
                            ),
                          ]),
                        ),
                      ],

                      const SizedBox(height: 20),

                      // ── Note ──────────────────────────────────────────────────
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.getCardColor(context),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                              color: AppColors.getDividerColor(context)),
                        ),
                        child: TextField(
                          controller: _noteCtrl,
                          style: TextStyle(
                              fontSize: 14,
                              color: AppColors.getTextPrimaryColor(context)),
                          decoration: InputDecoration(
                            hintText: 'Payment Details (optional)',
                            hintStyle: TextStyle(
                                color: AppColors.getTextSecondaryColor(context)
                                    .withOpacity(0.4),
                                fontSize: 14),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 14),
                            prefixIcon: Icon(CupertinoIcons.doc_text,
                                size: 18,
                                color:
                                    AppColors.getTextSecondaryColor(context)),
                          ),
                        ),
                      ),

                      const SizedBox(height: 36),

                      // ── Pay button ─────────────────────────────────────────────
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton(
                          onPressed: _canPay ? _onPayPressed : null,
                          style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryPink,
                              disabledBackgroundColor:
                                  AppColors.primaryPink.withOpacity(0.3),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(28)),
                              elevation: 0),
                          child: (_processing || _topUpLoading)
                              ? Row(mainAxisSize: MainAxisSize.min, children: [
                                  const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                          color: Colors.white, strokeWidth: 2)),
                                  const SizedBox(width: 10),
                                  Text(
                                      _topUpLoading
                                          ? 'Checking wallets...'
                                          : 'Processing...',
                                      style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white)),
                                ])
                              : Row(mainAxisSize: MainAxisSize.min, children: [
                                  Icon(
                                      _isInsufficient
                                          ? CupertinoIcons.arrow_2_circlepath
                                          : CupertinoIcons.creditcard_fill,
                                      color: Colors.white,
                                      size: 18),
                                  const SizedBox(width: 8),
                                  Text(
                                      _isInsufficient
                                          ? 'Convert & Pay'
                                          : 'Pay Now',
                                      style: const TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w700)),
                                ]),
                        ),
                      ),
                    ]),
              ),
            ),
    );
  }
}

// ── Top-up sheet ───────────────────────────────────────────────────────────────
class _TopUpSheet extends StatefulWidget {
  final double shortfall;
  final String payCurrency;
  final List<Map<String, dynamic>> viableSources;
  final Function(String sourceCode, double costInSource) onConfirm;

  const _TopUpSheet({
    required this.shortfall,
    required this.payCurrency,
    required this.viableSources,
    required this.onConfirm,
  });

  @override
  State<_TopUpSheet> createState() => _TopUpSheetState();
}

class _TopUpSheetState extends State<_TopUpSheet> {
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
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom + 28,
          top: 20,
          left: 24,
          right: 24),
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
                          borderRadius: BorderRadius.circular(2)))),
              const SizedBox(height: 20),
              Row(children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: AppColors.primaryPink.withOpacity(0.1),
                      shape: BoxShape.circle),
                  child: const Icon(CupertinoIcons.arrow_2_circlepath,
                      color: AppColors.primaryPink, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('Convert & Pay',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.getTextPrimaryColor(context))),
                      const SizedBox(height: 2),
                      Text(
                          'Short ${widget.shortfall.toStringAsFixed(2)} ${widget.payCurrency} — pick a wallet to convert from',
                          style: TextStyle(
                              fontSize: 12,
                              color: AppColors.getTextSecondaryColor(context))),
                    ])),
              ]),
              const SizedBox(height: 22),
              Text('Select wallet to convert from:',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.getTextSecondaryColor(context))),
              const SizedBox(height: 12),
              ...widget.viableSources.map((src) {
                final code = src['code'] as String;
                final bal = src['balance'] as double;
                final cost = src['cost_in_source'] as double;
                final rate = src['rate_pay_per_source'] as double;
                final isSel = _sel == code;
                return GestureDetector(
                  onTap: () => setState(() => _sel = code),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isSel
                          ? AppColors.primaryPink.withOpacity(0.06)
                          : AppColors.getCardColor(context),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: isSel
                              ? AppColors.primaryPink
                              : AppColors.getDividerColor(context),
                          width: isSel ? 2 : 1),
                    ),
                    child: Row(children: [
                      ClipOval(
                          child: Image.asset(CurrencyData.getCurrencyFlag(code),
                              width: 38,
                              height: 38,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                  width: 38,
                                  height: 38,
                                  color: AppColors.primaryPink.withOpacity(0.1),
                                  child: const Icon(CupertinoIcons.flag,
                                      color: AppColors.primaryPink,
                                      size: 18)))),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Row(children: [
                              Text(code,
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.getTextPrimaryColor(
                                          context))),
                              const SizedBox(width: 8),
                              Text('(${bal.toStringAsFixed(2)} available)',
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.getTextSecondaryColor(
                                          context))),
                            ]),
                            const SizedBox(height: 3),
                            Text(
                                'Deduct ${cost.toStringAsFixed(2)} $code  ·  1 $code = ${rate.toStringAsFixed(4)} ${widget.payCurrency}',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.getTextSecondaryColor(
                                        context))),
                          ])),
                      const SizedBox(width: 8),
                      isSel
                          ? const Icon(CupertinoIcons.checkmark_circle_fill,
                              color: AppColors.primaryPink, size: 22)
                          : Icon(CupertinoIcons.circle,
                              color: AppColors.getDividerColor(context),
                              size: 22),
                    ]),
                  ),
                );
              }),
              if (_selected != null) ...[
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                      color: AppColors.primaryPink.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: AppColors.primaryPink.withOpacity(0.2))),
                  child: Column(children: [
                    _bRow(context, 'You deduct',
                        '${(_selected!['cost_in_source'] as double).toStringAsFixed(2)} $_sel'),
                    const SizedBox(height: 8),
                    _bRow(context, 'Gross converted',
                        '${gross.toStringAsFixed(2)} ${widget.payCurrency}'),
                    const SizedBox(height: 8),
                    _bRow(context, 'Conversion fee (2.5%)',
                        '- ${fee.toStringAsFixed(2)} ${widget.payCurrency}',
                        valueColor: Colors.red.shade400),
                    Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Divider(
                            color: AppColors.getDividerColor(context)
                                .withOpacity(0.5),
                            height: 1)),
                    _bRow(context, 'Added to ${widget.payCurrency} wallet',
                        '+${widget.shortfall.toStringAsFixed(2)} ${widget.payCurrency}',
                        valueColor: AppColors.primaryPink, bold: true),
                  ]),
                ),
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _selected == null
                      ? null
                      : () => widget.onConfirm(
                          _sel!, _selected!['cost_in_source'] as double),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryPink,
                      disabledBackgroundColor:
                          AppColors.primaryPink.withOpacity(0.3),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28)),
                      elevation: 0),
                  child: Text(
                    _selected == null
                        ? 'Select a wallet first'
                        : 'Convert & Pay',
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white),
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
