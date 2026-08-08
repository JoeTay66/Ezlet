import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/data/currency.dart';
import 'package:fyptest1/services/currency_service.dart';
import 'package:fyptest1/services/notification_service.dart';
import 'package:fyptest1/services/secure_storage_service.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/services/auth_service.dart';
import 'package:fyptest1/utils/auth_verifier.dart';
import 'package:fyptest1/screens/auth/pin_setup_screen.dart';
import 'package:fyptest1/views/pages/Profile/account_verification_page.dart';
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

class ConvertCurrencyPage extends StatefulWidget {
  final String fromCurrencyCode;
  final List<Map<String, dynamic>> userCurrencies;
  final VoidCallback? onConversionComplete;

  const ConvertCurrencyPage({
    super.key,
    required this.fromCurrencyCode,
    required this.userCurrencies,
    this.onConversionComplete,
  });

  @override
  State<ConvertCurrencyPage> createState() => _ConvertCurrencyPageState();
}

class _ConvertCurrencyPageState extends State<ConvertCurrencyPage> {
  late String _fromCurrency;
  String _toCurrency = '';

  final TextEditingController _fromCtrl = TextEditingController();
  final TextEditingController _toCtrl = TextEditingController();
  final ScreenshotController _screenshotController = ScreenshotController();

  double _exchangeRate = 0.0;
  static const double _feeRate = 0.025; // 2.5%

  // ── Exact (untruncated) values — always computed from _fromAmount × rate ──
  double _exactGross = 0.0;
  double _exactFee = 0.0;
  double _exactNet = 0.0;

  bool _loadingRate = false;
  bool _isConverting = false;

  static const _supportedCurrencies = [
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
    _fromCurrency = widget.fromCurrencyCode;

    final others = widget.userCurrencies
        .where((c) =>
            c['code'] != _fromCurrency &&
            _supportedCurrencies.contains(c['code']))
        .toList();
    _toCurrency = others.isNotEmpty
        ? others.first['code']
        : (_fromCurrency == 'USD' ? 'MYR' : 'USD');

    _fetchRate();
  }

  @override
  void dispose() {
    _fromCtrl.dispose();
    _toCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchRate() async {
    if (_fromCurrency.isEmpty ||
        _toCurrency.isEmpty ||
        _fromCurrency == _toCurrency) return;
    setState(() => _loadingRate = true);
    try {
      final rate = await CurrencyService.calculateExchangeAmount(
          1.0, _fromCurrency, _toCurrency);
      if (!mounted) return;
      setState(() {
        _exchangeRate = rate;
        _loadingRate = false;
      });
      _recalculate();
    } catch (e) {
      if (mounted) setState(() => _loadingRate = false);
    }
  }

  /// Always recomputes gross/fee/net from the raw input × rate.
  /// No intermediate toStringAsFixed — only display methods round.
  void _recalculate() {
    final fromAmt = double.tryParse(_fromCtrl.text) ?? 0.0;
    if (fromAmt <= 0 || _exchangeRate <= 0) {
      setState(() {
        _exactGross = 0.0;
        _exactFee = 0.0;
        _exactNet = 0.0;
        _toCtrl.text = '';
      });
      return;
    }

    // Truncate to 4dp without rounding — matches backend truncate() exactly
    double trunc4(double v) => (v * 10000).floorToDouble() / 10000;

    final grossRaw = fromAmt * _exchangeRate;
    final feeRaw = grossRaw * _feeRate;

    final gross = trunc4(grossRaw);
    final fee = trunc4(feeRaw);
    final net = trunc4(gross - fee); // trunc again after subtraction

    setState(() {
      _exactGross = gross;
      _exactFee = fee;
      _exactNet = net;
      _toCtrl.text = net.toStringAsFixed(2); // show 4dp to user
    });
  }

  double get _fromBalance {
    final acc =
        widget.userCurrencies.where((c) => c['code'] == _fromCurrency).toList();
    if (acc.isEmpty) return 0.0;
    return double.tryParse(acc.first['amount'].toString()) ?? 0.0;
  }

  double get _fromAmount => double.tryParse(_fromCtrl.text) ?? 0.0;

  bool get _canConvert =>
      _fromAmount > 0 &&
      _fromAmount <= _fromBalance &&
      _toCurrency.isNotEmpty &&
      _fromCurrency != _toCurrency &&
      _exchangeRate > 0;

  void _showToCurrencyPicker() {
    final allCurrencies = _supportedCurrencies
        .where((code) => code != _fromCurrency)
        .map((code) => {
              'code': code,
              'name': CurrencyData.getCurrencyName(code),
              'flag': CurrencyData.getCurrencyFlag(code),
            })
        .toList();

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.getSurfaceColor(context),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (_, scrollCtrl) => Column(
          children: [
            const SizedBox(height: 12),
            Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: AppColors.getDividerColor(context),
                    borderRadius: BorderRadius.circular(2))),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Convert to',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.getTextPrimaryColor(context))),
            ),
            Expanded(
              child: ListView.builder(
                controller: scrollCtrl,
                itemCount: allCurrencies.length,
                itemBuilder: (_, i) {
                  final item = allCurrencies[i];
                  final code = item['code'] as String;
                  final flag = item['flag'] as String;
                  final name = item['name'] as String;
                  final isSelected = code == _toCurrency;
                  final isOwned =
                      widget.userCurrencies.any((c) => c['code'] == code);

                  return ListTile(
                    leading: ClipOval(
                        child: Image.asset(flag,
                            width: 36,
                            height: 36,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                                width: 36,
                                height: 36,
                                color: AppColors.primaryPink.withOpacity(0.1),
                                child: const Icon(CupertinoIcons.flag,
                                    color: AppColors.primaryPink, size: 18)))),
                    title: Row(children: [
                      Text(code,
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.getTextPrimaryColor(context))),
                      if (isOwned) ...[
                        const SizedBox(width: 8),
                        Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                                color: AppColors.primaryPink.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8)),
                            child: const Text('Owned',
                                style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primaryPink))),
                      ],
                    ]),
                    subtitle: Text(name,
                        style: TextStyle(
                            fontSize: 12,
                            color: AppColors.getTextSecondaryColor(context))),
                    trailing: isSelected
                        ? const Icon(CupertinoIcons.checkmark_circle_fill,
                            color: AppColors.primaryPink)
                        : null,
                    onTap: () {
                      setState(() {
                        _toCurrency = code;
                        _exactGross = 0.0;
                        _exactFee = 0.0;
                        _exactNet = 0.0;
                        _fromCtrl.clear();
                        _toCtrl.clear();
                      });
                      Navigator.pop(ctx);
                      _fetchRate();
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showVerificationRequired() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.getSurfaceColor(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(CupertinoIcons.shield_fill,
                color: const Color(0xFFFF9F0A), size: 24),
            const SizedBox(width: 10),
            const Text('Verification Required',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: Text(
          'You need to verify your account before converting currencies.\n\nGo to Profile → Account Verification to complete the process.',
          style: TextStyle(
            color: AppColors.getTextSecondaryColor(context),
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Later',
                style:
                    TextStyle(color: AppColors.getTextSecondaryColor(context))),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const AccountVerificationPage(),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF9F0A),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              elevation: 0,
            ),
            child: const Text('Verify Now',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Future<void> _onConvertConfirmed() async {
    final session = await SecureStorageService.getUserSession();
    final userId = session?['userId'];
    if (userId != null) {
      final user = await ApiService.getUser(userId as int);
      if (user.isVerified != true) {
        if (!mounted) return;
        _showVerificationRequired();
        return;
      }
    }
    final hasPIN = await AuthService.hasPINSetup();
    if (!hasPIN) {
      final shouldSetup = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Security Verification'),
          content: const Text(
              'For your security, please set up your payment PIN on this device before converting money.'),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text('Cancel',
                    style: TextStyle(
                        color: AppColors.getTextSecondaryColor(context)))),
            ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryPink,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8))),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Set Up PIN',
                    style: TextStyle(color: Colors.white))),
          ],
        ),
      );
      if (shouldSetup == true) {
        if (!mounted) return;
        final ok = await Navigator.push<bool>(
            context, MaterialPageRoute(builder: (_) => const PINSetupScreen()));
        if (ok == true) return _onConvertConfirmed();
      }
      return;
    }

    final verified = await verifyIdentity(
      context,
      reason: 'Confirm currency conversion',
    );
    if (!verified) return;
    await _executeConvert();
  }

  Future<void> _confirmConvert() async {
    if (!_canConvert) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
              color: AppColors.getSurfaceColor(context),
              borderRadius: BorderRadius.circular(24)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                      color: AppColors.primaryPink.withOpacity(0.1),
                      shape: BoxShape.circle),
                  child: const Icon(CupertinoIcons.arrow_2_circlepath,
                      color: AppColors.primaryPink, size: 36)),
              const SizedBox(height: 20),
              Text('Confirm Conversion',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.getTextPrimaryColor(context))),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: AppColors.getCardColor(context),
                    borderRadius: BorderRadius.circular(16)),
                child: Column(children: [
                  _summaryRow('You convert',
                      '${_fromAmount.toStringAsFixed(2)} $_fromCurrency'),
                  const SizedBox(height: 10),
                  _summaryRow('Exchange rate',
                      '1 $_fromCurrency = ${_exchangeRate.toStringAsFixed(4)} $_toCurrency'),
                  const SizedBox(height: 10),
                  // Use exact values — no toStringAsFixed(2) on intermediate numbers
                  _summaryRow('Gross amount',
                      '${_exactGross.toStringAsFixed(2)} $_toCurrency'),
                  const SizedBox(height: 10),
                  _summaryRow('Fee (2.5%)',
                      '-${_exactFee.toStringAsFixed(2)} $_toCurrency',
                      valueColor: Colors.red.shade400),
                  Divider(
                      color: AppColors.getDividerColor(context), height: 20),
                  _summaryRow(
                      'You get', '${_exactNet.toStringAsFixed(2)} $_toCurrency',
                      isBold: true, valueColor: AppColors.primaryPink),
                ]),
              ),
              const SizedBox(height: 24),
              Row(children: [
                Expanded(
                    child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: OutlinedButton.styleFrom(
                            side: BorderSide(
                                color: AppColors.getDividerColor(context)),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24)),
                            padding: const EdgeInsets.symmetric(vertical: 14)),
                        child: Text('Cancel',
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.getTextSecondaryColor(
                                    context))))),
                const SizedBox(width: 12),
                Expanded(
                    child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _onConvertConfirmed();
                        },
                        style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryPink,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24)),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            elevation: 0),
                        child: const Text('Convert',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: Colors.white)))),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _executeConvert() async {
    setState(() => _isConverting = true);
    try {
      final session = await SecureStorageService.getUserSession();
      if (session == null) throw Exception('Not logged in');
      final userId = session['userId'] as int;

      // Pass exact untruncated values — backend will recompute from rate anyway,
      // but toAmount must be precise so balance credit matches what user sees.
      await ApiService.convertCurrency(
        userId: userId,
        fromCurrency: _fromCurrency,
        toCurrency: _toCurrency,
        fromAmount: _fromAmount,
        toAmount: _exactNet, // exact net, not toStringAsFixed(2)
        feeAmount: _exactFee, // exact fee
        exchangeRate: _exchangeRate,
        feeRate: _feeRate,
      );

      if (mounted) {
        setState(() => _isConverting = false);
        await NotificationService.showConversionNotification(
          isSuccess: true,
          fromCurrency: _fromCurrency,
          toCurrency: _toCurrency,
          fromAmount: _fromAmount.toStringAsFixed(2),
          toAmount: _exactNet.toStringAsFixed(2),
        );
        _showSuccessResult(
          isSuccess: true,
          title: 'Conversion Success',
          message: '${_exactNet.toStringAsFixed(2)} $_toCurrency',
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isConverting = false);
      await NotificationService.showConversionNotification(
        isSuccess: false,
        fromCurrency: _fromCurrency,
        toCurrency: _toCurrency,
        fromAmount: _fromAmount.toStringAsFixed(2),
        toAmount: '0.00',
      );
      _showSuccessResult(
        isSuccess: false,
        title: 'Conversion Failed',
        message: e.toString().replaceAll('Exception: ', ''),
      );
    }
  }

  void _showSuccessResult({
    required bool isSuccess,
    required String title,
    required String message,
  }) {
    HapticFeedback.heavyImpact();

    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black,
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (context, animation, secondaryAnimation) {
        final Color mainColor =
            isSuccess ? const Color(0xFFA8FF60) : const Color(0xFFFF4D4D);
        final List<Color> bgColors = isSuccess
            ? [
                const Color(0xFF1B4332),
                const Color(0xFF2D5016),
                const Color(0xFF081C15)
              ]
            : [
                const Color.fromARGB(255, 240, 21, 54),
                const Color(0xFF6D1F2C),
                const Color(0xFF4A1625)
              ];
        final Color buttonColor =
            isSuccess ? mainColor : const Color(0xFFE50914);
        final Color buttonTextColor =
            isSuccess ? const Color(0xFF081C15) : Colors.white;

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Screenshot(
            controller: _screenshotController,
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: bgColors)),
              child: SafeArea(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Spacer(),
                      TweenAnimationBuilder(
                        duration: const Duration(milliseconds: 800),
                        curve: Curves.elasticOut,
                        tween: Tween<double>(begin: 0, end: 1),
                        builder: (context, double value, child) =>
                            Transform.scale(
                          scale: value,
                          child: Image.asset(
                            isSuccess
                                ? 'assets/correct.png'
                                : 'assets/exclamationMark.png',
                            width: 280,
                            height: 280,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                      const SizedBox(height: 40),
                      Text(title.toUpperCase(),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              color: mainColor,
                              letterSpacing: 2,
                              shadows: [
                                Shadow(
                                    offset: const Offset(1, 2),
                                    blurRadius: 4,
                                    color: Colors.black.withOpacity(0.5))
                              ])),
                      const SizedBox(height: 20),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Text(message,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: isSuccess ? 42 : 16,
                                color: Colors.white,
                                height: 1.2,
                                fontWeight: isSuccess
                                    ? FontWeight.w900
                                    : FontWeight.w500,
                                letterSpacing: isSuccess ? -1.0 : 0)),
                      ),
                      if (isSuccess) ...[
                        const SizedBox(height: 8),
                        Text('Added to your $_toCurrency balance',
                            style: TextStyle(
                                color: Colors.white.withOpacity(0.6),
                                fontSize: 14)),
                      ],
                      const Spacer(),
                      Row(
                        children: [
                          if (isSuccess)
                            GestureDetector(
                              onTap: () async {
                                final image =
                                    await _screenshotController.capture();
                                if (image == null) return;
                                final dir = await getTemporaryDirectory();
                                final file = File('${dir.path}/receipt.png');
                                await file.writeAsBytes(image);
                                await Share.shareXFiles([XFile(file.path)],
                                    subject: 'Conversion Receipt');
                              },
                              child: Container(
                                width: 60,
                                height: 60,
                                margin: const EdgeInsets.only(right: 12),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.15),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: buttonColor.withOpacity(0.5),
                                      width: 1.5),
                                ),
                                child: Icon(CupertinoIcons.share,
                                    color: buttonColor, size: 26),
                              ),
                            ),
                          Expanded(
                            child: Container(
                              height: 60,
                              decoration: BoxDecoration(
                                color: buttonColor,
                                borderRadius: BorderRadius.circular(30),
                                boxShadow: [
                                  BoxShadow(
                                      color: buttonColor.withOpacity(0.4),
                                      blurRadius: 15,
                                      offset: const Offset(0, 8))
                                ],
                              ),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(30),
                                  onTap: () {
                                    Navigator.pop(context);
                                    if (isSuccess) {
                                      widget.onConversionComplete?.call();
                                      Navigator.pop(
                                          context, {'action': 'converted'});
                                    }
                                  },
                                  child: Center(
                                    child: Text(isSuccess ? 'DONE' : 'RETRY',
                                        style: TextStyle(
                                            color: buttonTextColor,
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: 1)),
                                  ),
                                ),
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
        );
      },
    );
  }

  Widget _summaryRow(String label, String value,
      {bool isBold = false, Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Flexible(
            child: Text(label,
                style: TextStyle(
                    fontSize: 13,
                    color: AppColors.getTextSecondaryColor(context)))),
        const SizedBox(width: 12),
        Flexible(
            child: Text(value,
                textAlign: TextAlign.right,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
                    color:
                        valueColor ?? AppColors.getTextPrimaryColor(context)))),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final fromFlag = CurrencyData.getCurrencyFlag(_fromCurrency);
    final toFlag =
        _toCurrency.isNotEmpty ? CurrencyData.getCurrencyFlag(_toCurrency) : '';

    return Scaffold(
      backgroundColor: AppColors.getBackgroundColor(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
            icon: Icon(CupertinoIcons.xmark,
                color: AppColors.getTextPrimaryColor(context)),
            onPressed: () => Navigator.pop(context)),
        title: _loadingRate
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: AppColors.primaryPink))
            : _exchangeRate > 0
                ? Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? const Color(0xFF2A2A2A)
                            : const Color(0xFFF0F0F0),
                        borderRadius: BorderRadius.circular(20)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(CupertinoIcons.lock,
                          size: 14,
                          color: AppColors.getTextSecondaryColor(context)),
                      const SizedBox(width: 6),
                      Text(
                          '1 $_fromCurrency = ${_exchangeRate.toStringAsFixed(4)} $_toCurrency',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.getTextPrimaryColor(context))),
                    ]))
                : null,
        centerTitle: true,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('You convert',
                      style: TextStyle(
                          fontSize: 14,
                          color: AppColors.getTextSecondaryColor(context),
                          fontWeight: FontWeight.w500)),
                  const SizedBox(height: 12),
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                          color: AppColors.getCardColor(context),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                              color: AppColors.getDividerColor(context),
                              width: 1)),
                      child: Row(children: [
                        ClipOval(
                            child: Image.asset(fromFlag,
                                width: 28,
                                height: 28,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                    width: 28,
                                    height: 28,
                                    color:
                                        AppColors.primaryPink.withOpacity(0.1),
                                    child: const Icon(CupertinoIcons.flag,
                                        color: AppColors.primaryPink,
                                        size: 14)))),
                        const SizedBox(width: 8),
                        Text(_fromCurrency,
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.getTextPrimaryColor(context))),
                        const SizedBox(width: 6),
                        Icon(CupertinoIcons.lock,
                            size: 14,
                            color: AppColors.getTextSecondaryColor(context)),
                      ]),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: TextField(
                        controller: _fromCtrl,
                        onChanged: (v) {
                          setState(() {});
                          _recalculate();
                        },
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        textAlign: TextAlign.right,
                        style: TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w800,
                            color: AppColors.getTextPrimaryColor(context)),
                        decoration: InputDecoration(
                            hintText: '0.00',
                            hintStyle: TextStyle(
                                fontSize: 36,
                                fontWeight: FontWeight.w800,
                                color: AppColors.getTextSecondaryColor(context)
                                    .withOpacity(0.4)),
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.zero),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                          'Available: ${_fromBalance.toStringAsFixed(2)} $_fromCurrency',
                          style: TextStyle(
                              fontSize: 13,
                              color: _fromAmount > _fromBalance &&
                                      _fromAmount > 0
                                  ? Colors.red
                                  : AppColors.getTextSecondaryColor(context))),
                      if (_fromAmount > _fromBalance && _fromAmount > 0)
                        const Text('Insufficient balance',
                            style: TextStyle(
                                fontSize: 13,
                                color: Colors.red,
                                fontWeight: FontWeight.w600)),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Center(
                      child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                              color: AppColors.primaryPink.withOpacity(0.1),
                              shape: BoxShape.circle),
                          child: const Icon(CupertinoIcons.arrow_up_arrow_down,
                              color: AppColors.primaryPink, size: 24))),
                  const SizedBox(height: 24),
                  Text('You get',
                      style: TextStyle(
                          fontSize: 14,
                          color: AppColors.getTextSecondaryColor(context),
                          fontWeight: FontWeight.w500)),
                  const SizedBox(height: 12),
                  Row(children: [
                    GestureDetector(
                      onTap: _showToCurrencyPicker,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                            color: AppColors.getCardColor(context),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                                color: AppColors.getDividerColor(context),
                                width: 1)),
                        child: Row(children: [
                          if (toFlag.isNotEmpty)
                            ClipOval(
                                child: Image.asset(toFlag,
                                    width: 28,
                                    height: 28,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                        width: 28,
                                        height: 28,
                                        color: AppColors.primaryPink
                                            .withOpacity(0.1),
                                        child: const Icon(CupertinoIcons.flag,
                                            color: AppColors.primaryPink,
                                            size: 14)))),
                          const SizedBox(width: 8),
                          Text(_toCurrency.isEmpty ? 'Select' : _toCurrency,
                              style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color:
                                      AppColors.getTextPrimaryColor(context))),
                          const SizedBox(width: 4),
                          Icon(CupertinoIcons.chevron_down,
                              size: 20,
                              color: AppColors.getTextSecondaryColor(context)),
                        ]),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: TextField(
                        controller: _toCtrl,
                        readOnly: true,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryPink),
                        decoration: InputDecoration(
                            hintText: '0.00',
                            hintStyle: TextStyle(
                                fontSize: 36,
                                fontWeight: FontWeight.w800,
                                color: AppColors.getTextSecondaryColor(context)
                                    .withOpacity(0.4)),
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.zero),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 32),
                  Divider(
                      color: AppColors.getDividerColor(context), thickness: 1),
                  const SizedBox(height: 20),

                  // ── Breakdown ────────────────────────────────────────
                  if (_fromAmount > 0 && _exchangeRate > 0) ...[
                    Text('Breakdown',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.getTextPrimaryColor(context))),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                          color: AppColors.getCardColor(context),
                          borderRadius: BorderRadius.circular(16)),
                      child: Column(children: [
                        _summaryRow('Gross amount',
                            '${_exactGross.toStringAsFixed(2)} $_toCurrency'),
                        const SizedBox(height: 10),
                        _summaryRow('Fee (2.5%)',
                            '-${_exactFee.toStringAsFixed(2)} $_toCurrency',
                            valueColor: Colors.red.shade400),
                        Divider(
                            color: AppColors.getDividerColor(context),
                            height: 20),
                        _summaryRow('You get',
                            '${_exactNet.toStringAsFixed(2)} $_toCurrency',
                            isBold: true, valueColor: AppColors.primaryPink),
                      ]),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                          color: AppColors.primaryPink.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(12)),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(CupertinoIcons.info_circle,
                              size: 16, color: AppColors.primaryPink),
                          const SizedBox(width: 8),
                          const Expanded(
                              child: Text(
                                  'Standard 2.5% conversion fee applied.',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.primaryPink))),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // ── Convert button ───────────────────────────────────────────
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed:
                      _canConvert && !_isConverting ? _confirmConvert : null,
                  style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryPink,
                      disabledBackgroundColor:
                          AppColors.primaryPink.withOpacity(0.3),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28)),
                      elevation: 0),
                  child: _isConverting
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : Text(
                          _fromAmount > _fromBalance && _fromAmount > 0
                              ? 'Insufficient balance'
                              : 'Convert',
                          style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: Colors.white)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
