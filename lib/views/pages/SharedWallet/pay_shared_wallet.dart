import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:fyptest1/services/notification_service.dart';
import 'dart:convert';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path_provider/path_provider.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/services/auth_service.dart';
import 'package:fyptest1/utils/auth_verifier.dart';
import 'package:fyptest1/screens/auth/pin_setup_screen.dart';
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

class PaySharedWalletPage extends StatefulWidget {
  final String walletId;
  final int userId;
  final String currencyCode;
  final double currentBalance;
  final String walletName;

  const PaySharedWalletPage({
    super.key,
    required this.walletId,
    required this.userId,
    required this.currencyCode,
    required this.currentBalance,
    required this.walletName,
  });

  @override
  State<PaySharedWalletPage> createState() => _PaySharedWalletPageState();
}

class _PaySharedWalletPageState extends State<PaySharedWalletPage>
    with SingleTickerProviderStateMixin {
  bool _scanned = false;
  Map<String, dynamic>? _merchantData;
  bool _loading = false;
  bool _torchEnabled = false;

  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  final ScreenshotController _screenshotController = ScreenshotController();

  bool _processing = false;

  MobileScannerController? _liveScannerController;
  late AnimationController _scanAnim;
  late Animation<double> _scanLine;

  @override
  void initState() {
    super.initState();
    _liveScannerController = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
      torchEnabled: false,
    );
    _scanAnim = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _scanLine = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _scanAnim, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    _liveScannerController?.dispose();
    _scanAnim.dispose();
    super.dispose();
  }

  void _onQRScanned(String raw) {
    _liveScannerController?.stop();
    Map<String, dynamic> merchant;
    try {
      final data = json.decode(raw);
      if (data['type'] == 'merchant_payment') {
        merchant = {
          'merchantName': data['merchantName'] ?? 'Merchant',
          'category': data['category'] ?? 'Payment',
          'raw': raw,
        };
      } else {
        merchant = {
          'merchantName': data['name'] ??
              data['merchantName'] ??
              data['title'] ??
              'Merchant',
          'category': data['category'] ?? data['type'] ?? 'Payment',
          'raw': raw,
        };
      }
    } catch (_) {
      String displayName = raw;
      if (raw.startsWith('http')) {
        try {
          final uri = Uri.parse(raw);
          displayName =
              uri.host.replaceAll('www.', '').split('.').first.toUpperCase();
        } catch (_) {
          displayName = 'Merchant';
        }
      } else if (raw.length > 30) {
        displayName = '${raw.substring(0, 20)}...';
      }
      merchant = {
        'merchantName': displayName,
        'category': 'QR Payment',
        'raw': raw,
      };
    }
    setState(() {
      _scanned = true;
      _merchantData = merchant;
    });
  }

  Future<void> _pickFromGallery() async {
    final picker = ImagePicker();
    final picked =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 100);
    if (picked == null) return;
    setState(() => _loading = true);
    try {
      final tempDir = await getTemporaryDirectory();
      final tempFile = File(
          '${tempDir.path}/qr_${DateTime.now().millisecondsSinceEpoch}.jpg');
      await tempFile.writeAsBytes(await picked.readAsBytes());
      final controller = MobileScannerController();
      final result = await controller.analyzeImage(tempFile.path);
      await controller.dispose();
      await tempFile.delete();
      if (result == null || result.barcodes.isEmpty) {
        _showSnack('No QR code found in image', isError: true);
        return;
      }
      final raw = result.barcodes.first.rawValue;
      if (raw == null || raw.isEmpty) {
        _showSnack('QR code is empty', isError: true);
        return;
      }
      _onQRScanned(raw);
    } catch (e) {
      _showSnack('Failed to scan: $e', isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _initiatePay() async {
    final amount = double.tryParse(_amountController.text) ?? 0;
    if (amount <= 0) return;
    if (amount > widget.currentBalance) {
      _showSnack('Insufficient wallet balance', isError: true);
      return;
    }
    try {
      final limits = await ApiService.getSharedWalletLimits(widget.walletId);
      final perLimit = (limits['per_payment_limit'] as num).toDouble();
      final remaining = (limits['remaining_today'] as num).toDouble();
      final currency = limits['currency_code'] as String;
      if (amount > perLimit) {
        await _showLimitFailPage(
          title: 'Per-Payment Limit Exceeded',
          message:
              'This payment exceeds your per-transaction limit of $currency ${perLimit.toStringAsFixed(2)}.',
          detail:
              'Requested: $currency ${amount.toStringAsFixed(2)}\nLimit: $currency ${perLimit.toStringAsFixed(2)}',
        );
        return;
      }
      if (amount > remaining) {
        await _showLimitFailPage(
          title: 'Daily Limit Reached',
          message:
              'You have reached your daily spending limit for this wallet.',
          detail:
              'Remaining today: $currency ${remaining.toStringAsFixed(2)}\nRequested: $currency ${amount.toStringAsFixed(2)}',
        );
        return;
      }
    } catch (_) {}

    // ── Go straight to PIN — no confirm dialog ──────────────────────────────
    await _verifyPinAndExecutePay(amount);
  }

  Future<void> _verifyPinAndExecutePay(double amount) async {
    final hasPIN = await AuthService.hasPINSetup();
    if (!hasPIN) {
      final shouldSetup = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Security Verification'),
          content:
              const Text('Please set up your payment PIN before proceeding.'),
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
      if (shouldSetup == true && mounted) {
        final ok = await Navigator.push<bool>(
            context, MaterialPageRoute(builder: (_) => const PINSetupScreen()));
        if (ok == true) return _verifyPinAndExecutePay(amount);
      }
      return;
    }
    final verified = await verifyIdentity(
      context,
      reason: 'Confirm cancel close request',
    );
    if (!verified) return;
    await _executePay(amount);
  }

  Future<void> _executePay(double amount) async {
    setState(() => _processing = true);
    try {
      final note = _noteController.text.isEmpty
          ? _merchantData!['category']
          : _noteController.text;
      await ApiService.addSharedWalletExpense(
        walletId: widget.walletId,
        userId: widget.userId,
        amount: amount,
        description: '${_merchantData!['merchantName']} · $note',
        splitType: 'none',
      );
      // ── Notify all other members ──────────────────────
      await ApiService.notifyWalletMembers(
        walletId: widget.walletId,
        senderUserId: widget.userId.toString(),
        type: 'expense',
        amount: amount,
        currency: widget.currencyCode,
        walletName: widget.walletName,
        merchantName: _merchantData!['merchantName'] as String, 
      );
      if (mounted) {
        setState(() => _processing = false);
        await NotificationService.showPaymentNotification(
          isSuccess: true,
          currency: widget.currencyCode,
          amount: amount.toStringAsFixed(2),
          merchantName: _merchantData!['merchantName'] as String,
        );
        await _showSuccessPage(amount);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _processing = false);
        await NotificationService.showPaymentNotification(
          isSuccess: false,
          currency: widget.currencyCode,
          amount: amount.toStringAsFixed(2),
          merchantName: _merchantData!['merchantName'] as String,
        );
        _showSnack(e.toString().replaceAll('Exception: ', ''), isError: true);
      }
    }
  }

  Future<void> _showSuccessPage(double amount) async {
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
                  child: Column(
                    children: [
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
                      Text(
                          '${amount.toStringAsFixed(2)} ${widget.currencyCode}',
                          style: const TextStyle(
                              fontSize: 42,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: -1)),
                      const SizedBox(height: 8),
                      Text(_merchantData!['merchantName'],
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
                              final image =
                                  await _screenshotController.capture();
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
                                    color: const Color(0xFFA8FF60)
                                        .withOpacity(0.5),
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
                                        borderRadius:
                                            BorderRadius.circular(30)),
                                    elevation: 0),
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  Navigator.pop(context);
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

  Future<void> _showLimitFailPage({
    required String title,
    required String message,
    required String detail,
  }) async {
    await showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black,
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (ctx, _, __) {
        const mainColor = Color(0xFFFF6B6B);
        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF4A0A0A),
                  Color(0xFF6D1F1F),
                  Color(0xFF2A0505),
                ],
              ),
            ),
            child: SafeArea(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Flexible(child: SizedBox(height: 16)),
                    TweenAnimationBuilder<double>(
                      duration: const Duration(milliseconds: 800),
                      curve: Curves.elasticOut,
                      tween: Tween(begin: 0.0, end: 1.0),
                      builder: (_, v, __) => Transform.scale(
                        scale: v,
                        child: Image.asset('assets/exclamationMark.png',
                            width: 140, height: 140, fit: BoxFit.contain),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(title.toUpperCase(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: mainColor,
                            letterSpacing: 2)),
                    const SizedBox(height: 16),
                    Text(message,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 15,
                            color: Colors.white.withOpacity(0.85),
                            height: 1.5,
                            fontWeight: FontWeight.w500)),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: mainColor.withOpacity(0.3)),
                      ),
                      child: Text(detail,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 14,
                              color: Colors.white.withOpacity(0.7),
                              height: 1.6)),
                    ),
                    const Flexible(child: SizedBox(height: 16)),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                            backgroundColor: mainColor,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(30)),
                            elevation: 0),
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('OK',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1)),
                      ),
                    ),
                  ],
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
      backgroundColor:
          _scanned ? AppColors.getBackgroundColor(context) : Colors.black,
      appBar: AppBar(
        backgroundColor: _scanned ? Colors.transparent : Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color:
                    _scanned ? AppColors.getCardColor(context) : Colors.white12,
                shape: BoxShape.circle),
            child: Icon(CupertinoIcons.back,
                color: _scanned
                    ? AppColors.getTextPrimaryColor(context)
                    : Colors.white,
                size: 18),
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Pay',
            style: TextStyle(
                color: _scanned
                    ? AppColors.getTextPrimaryColor(context)
                    : Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 18)),
        centerTitle: true,
      ),
      body: _scanned ? _buildPaymentForm() : _buildScanner(),
    );
  }

  Widget _buildScanner() {
    return Stack(children: [
      MobileScanner(
        controller: _liveScannerController,
        onDetect: (capture) {
          if (_scanned) return;
          final raw = capture.barcodes.first.rawValue;
          if (raw != null && raw.isNotEmpty) _onQRScanned(raw);
        },
      ),
      ColorFiltered(
        colorFilter:
            ColorFilter.mode(Colors.black.withOpacity(0.5), BlendMode.srcOut),
        child: Stack(children: [
          Container(
              decoration: const BoxDecoration(
                  color: Colors.black, backgroundBlendMode: BlendMode.dstOut)),
          Center(
              child: Container(
                  width: 250,
                  height: 250,
                  decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(16)))),
        ]),
      ),
      Center(
          child: SizedBox(
              width: 250,
              height: 250,
              child: CustomPaint(painter: _CornerPainter()))),
      Center(
        child: SizedBox(
          width: 250,
          height: 250,
          child: AnimatedBuilder(
            animation: _scanLine,
            builder: (_, __) => Stack(clipBehavior: Clip.hardEdge, children: [
              Positioned(
                top: _scanLine.value * 230,
                left: 10,
                right: 10,
                child: Container(
                    height: 2.5,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [
                        Colors.transparent,
                        AppColors.primaryPink.withOpacity(0.9),
                        AppColors.primaryPink,
                        AppColors.primaryPink.withOpacity(0.9),
                        Colors.transparent,
                      ]),
                      borderRadius: BorderRadius.circular(2),
                      boxShadow: [
                        BoxShadow(
                            color: AppColors.primaryPink.withOpacity(0.6),
                            blurRadius: 6,
                            spreadRadius: 1)
                      ],
                    )),
              ),
            ]),
          ),
        ),
      ),
      Positioned(
        top: 30,
        left: 0,
        right: 0,
        child: Column(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: AppColors.primaryPink, width: 2),
              boxShadow: [
                BoxShadow(
                    color: AppColors.primaryPink.withOpacity(0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 4))
              ],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(CupertinoIcons.creditcard,
                  color: AppColors.primaryPink, size: 20),
              const SizedBox(width: 8),
              Text(
                  'Balance: ${widget.currentBalance.toStringAsFixed(2)} ${widget.currencyCode}',
                  style: const TextStyle(
                      color: AppColors.primaryPink,
                      fontWeight: FontWeight.w800,
                      fontSize: 14)),
            ]),
          ),
          const SizedBox(height: 30),
          const Text('Scan QR Code',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text('Align the QR code within the frame',
              style: TextStyle(
                  color: Colors.white.withOpacity(0.7), fontSize: 13)),
        ]),
      ),
      Positioned(
        bottom: 40,
        left: 0,
        right: 0,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          GestureDetector(
            onTap: _loading ? null : _pickFromGallery,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.55),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: Colors.white24)),
              child: Row(children: [
                _loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                    : const Icon(CupertinoIcons.photo,
                        color: Colors.white, size: 18),
                const SizedBox(width: 8),
                const Text('Gallery',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
          const SizedBox(width: 16),
          GestureDetector(
            onTap: () {
              setState(() => _torchEnabled = !_torchEnabled);
              _liveScannerController?.toggleTorch();
            },
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.55),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white24)),
              child: Icon(
                  _torchEnabled
                      ? CupertinoIcons.bolt_fill
                      : CupertinoIcons.bolt_slash_fill,
                  color: _torchEnabled ? Colors.yellow : Colors.white,
                  size: 20),
            ),
          ),
        ]),
      ),
    ]);
  }

  Widget _buildPaymentForm() {
    final name = _merchantData!['merchantName'] as String;
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // ── Merchant card ───────────────────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.primaryPink.withOpacity(0.07),
              borderRadius: BorderRadius.circular(20),
              border:
                  Border.all(color: AppColors.primaryPink.withOpacity(0.25)),
            ),
            child: Row(children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                    color: AppColors.primaryPink.withOpacity(0.15),
                    shape: BoxShape.circle),
                child: Center(
                  child: Text(initial,
                      style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryPink)),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(name,
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.getTextPrimaryColor(context))),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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

          const SizedBox(height: 28),

          // ── Amount ──────────────────────────────────────────────────────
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
              border: Border.all(color: AppColors.getDividerColor(context)),
            ),
            child: Row(children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                decoration: BoxDecoration(
                    border: Border(
                        right: BorderSide(
                            color: AppColors.getDividerColor(context)))),
                child: Text(widget.currencyCode,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: AppColors.primaryPink)),
              ),
              Expanded(
                child: TextField(
                  controller: _amountController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  autofocus: true,
                  style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: AppColors.getTextPrimaryColor(context)),
                  decoration: InputDecoration(
                    hintText: '0.00',
                    hintStyle: TextStyle(
                        color: AppColors.getTextSecondaryColor(context)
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
                  size: 13, color: AppColors.getTextSecondaryColor(context)),
              const SizedBox(width: 5),
              Text(
                  'Available: ${widget.currentBalance.toStringAsFixed(2)} ${widget.currencyCode}',
                  style: TextStyle(
                      fontSize: 12,
                      color: AppColors.getTextSecondaryColor(context))),
            ]),
          ),

          const SizedBox(height: 20),

          // ── Note ────────────────────────────────────────────────────────
          Container(
            decoration: BoxDecoration(
              color: AppColors.getCardColor(context),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.getDividerColor(context)),
            ),
            child: TextField(
              controller: _noteController,
              style: TextStyle(
                  fontSize: 14, color: AppColors.getTextPrimaryColor(context)),
              decoration: InputDecoration(
                hintText: 'Payment Details (optional)',
                hintStyle: TextStyle(
                    color: AppColors.getTextSecondaryColor(context)
                        .withOpacity(0.4),
                    fontSize: 14),
                border: InputBorder.none,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                prefixIcon: Icon(CupertinoIcons.doc_text,
                    size: 18, color: AppColors.getTextSecondaryColor(context)),
              ),
            ),
          ),

          const SizedBox(height: 36),

          // ── Pay button ──────────────────────────────────────────────────
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: _processing ? null : _initiatePay,
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryPink,
                  disabledBackgroundColor:
                      AppColors.primaryPink.withOpacity(0.3),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28)),
                  elevation: 0),
              child: _processing
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2))
                  : const Text('Pay Now',
                      style:
                          TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ),
          ),

          const SizedBox(height: 12),

          // ── Scan again ──────────────────────────────────────────────────
          SizedBox(
            width: double.infinity,
            height: 48,
            child: TextButton(
              onPressed: () {
                _liveScannerController?.start();
                setState(() {
                  _scanned = false;
                  _merchantData = null;
                  _amountController.clear();
                  _noteController.clear();
                });
              },
              style: TextButton.styleFrom(
                  foregroundColor: AppColors.getTextSecondaryColor(context),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28))),
              child:
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(CupertinoIcons.qrcode_viewfinder,
                    size: 16, color: AppColors.getTextSecondaryColor(context)),
                const SizedBox(width: 6),
                const Text('Scan Again',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

class _CornerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.primaryPink
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const len = 30.0;
    final w = size.width;
    final h = size.height;
    canvas.drawPath(
        Path()
          ..moveTo(0, len)
          ..lineTo(0, 0)
          ..lineTo(len, 0),
        paint);
    canvas.drawPath(
        Path()
          ..moveTo(w - len, 0)
          ..lineTo(w, 0)
          ..lineTo(w, len),
        paint);
    canvas.drawPath(
        Path()
          ..moveTo(0, h - len)
          ..lineTo(0, h)
          ..lineTo(len, h),
        paint);
    canvas.drawPath(
        Path()
          ..moveTo(w - len, h)
          ..lineTo(w, h)
          ..lineTo(w, h - len),
        paint);
  }

  @override
  bool shouldRepaint(_) => false;
}
