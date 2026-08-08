// lib/views/pages/QR/qr_page.dart
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:image_gallery_saver/image_gallery_saver.dart';

import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/views/pages/QR/transfer_money_page.dart';
import 'package:fyptest1/views/pages/QR/personal_merchant_pay_page.dart';

class QRPage extends StatefulWidget {
  final int userId;
  final String username;
  final String fullName;

  const QRPage({
    super.key,
    required this.userId,
    required this.username,
    this.fullName = '',
  });

  @override
  State<QRPage> createState() => _QRPageState();
}

class _QRPageState extends State<QRPage> {
  int _tab = 0; // 0=Scan, 1=Pay, 2=Receive

  String get _displayName =>
      widget.fullName.isNotEmpty ? widget.fullName : widget.username;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F0F8),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: Colors.grey.shade100, shape: BoxShape.circle),
            child: Icon(CupertinoIcons.back,
                color: AppColors.getTextPrimaryColor(context), size: 18),
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          ['Scan', 'Pay', 'Receive'][_tab],
          style: TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.getTextPrimaryColor(context),
              fontSize: 18),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: [
                _ScanTab(
                  userId: widget.userId,
                  // When transfer succeeds, _ScanTab calls this so QRPage
                  // can pop(true) back to Navbar which then refreshes home.
                  onTransferSuccess: () {
                    if (mounted) Navigator.of(context).pop(true);
                  },
                ),
                _PayTab(userId: widget.userId, displayName: _displayName),
                _ReceiveTab(userId: widget.userId, displayName: _displayName),
              ],
            ),
          ),

          // ── Bottom tab switcher ──────────────────────────────────────
          Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                    color: Colors.black12,
                    blurRadius: 8,
                    offset: Offset(0, -2)),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.primaryPink.withOpacity(0.10),
                borderRadius: BorderRadius.circular(32),
              ),
              child: Row(
                children: [
                  _tabBtn(0, 'Scan', CupertinoIcons.qrcode_viewfinder),
                  _tabBtn(1, 'Pay', CupertinoIcons.arrow_up_circle),
                  _tabBtn(2, 'Receive', CupertinoIcons.arrow_down_circle),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabBtn(int index, String label, IconData icon) {
    final selected = _tab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tab = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.primaryPink : Colors.transparent,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon,
                  size: 14,
                  color: selected ? Colors.white : AppColors.primaryPink),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : AppColors.primaryPink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SCAN TAB
// ─────────────────────────────────────────────────────────────────────────────

class _ScanTab extends StatefulWidget {
  final int userId;
  final VoidCallback onTransferSuccess; // ← new: called after successful send

  const _ScanTab({
    required this.userId,
    required this.onTransferSuccess,
  });

  @override
  State<_ScanTab> createState() => _ScanTabState();
}

class _ScanTabState extends State<_ScanTab>
    with SingleTickerProviderStateMixin {
  MobileScannerController? _ctrl;
  bool _scanned = false;
  bool _torchOn = false;
  bool _loadingGallery = false;

  late AnimationController _scanAnim;
  late Animation<double> _scanLine;

  @override
  void initState() {
    super.initState();
    _ctrl = MobileScannerController(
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
    _scanAnim.dispose();
    _ctrl?.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_scanned) return;
    final raw = capture.barcodes.first.rawValue;
    if (raw == null) return;
    _scanned = true;
    _ctrl?.stop();
    _handleQR(raw);
  }

  Future<void> _handlePayToken(String token) async {
    try {
      // Validate the token with backend to get the recipient's userId
      final toUserId = await ApiService.validatePayToken(token: token);
 
      if (!mounted) return;
 
      // Get recipient info
      bool isVerified = false;
      String toName = 'User';
      try {
        final user = await ApiService.getUser(toUserId);
        isVerified = user.isVerified;
        toName = user.username;
      } catch (_) {}
 
      if (!mounted) return;
 
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TransferMoneyPage(
            fromUserId: widget.userId,
            toUserId: toUserId,
            toName: toName,
            isVerified: isVerified,
          ),
        ),
      ).then((result) {
        if (!mounted) return;
        if (result == true) {
          widget.onTransferSuccess();
        } else {
          setState(() => _scanned = false);
          _ctrl?.start();
        }
      });
    } catch (e) {
      if (!mounted) return;
      _showSnack(e.toString().contains('expired')
          ? 'This Pay QR has expired. Ask them to refresh.'
          : 'Invalid Pay QR code');
      _resetScan();
    }
  }
 
 

  Future<void> _pickFromGallery() async {
    final picker = ImagePicker();
    final picked =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 100);
    if (picked == null) return;

    setState(() => _loadingGallery = true);
    try {
      final controller = MobileScannerController();
      final result = await controller.analyzeImage(picked.path);
      await controller.dispose();

      if (result == null || result.barcodes.isEmpty) {
        _showSnack('No QR code found in image');
        return;
      }
      final raw = result.barcodes.first.rawValue;
      if (raw == null || raw.isEmpty) {
        _showSnack('QR code is empty');
        return;
      }
      _scanned = true;
      _ctrl?.stop();
      _handleQR(raw);
    } catch (e) {
      _showSnack('Failed to scan: $e');
    } finally {
      if (mounted) setState(() => _loadingGallery = false);
    }
  }

  void _handleQR(String raw) {
    try {
      final data = json.decode(raw) as Map<String, dynamic>;
      final type = data['type'] as String?;

      if (type == 'receive_transfer') {
        final toUserId = data['userId'] as int;
        final toName = data['displayName'] as String? ?? 'User';
        _showTransferSheet(toUserId, toName);
      } else if (type == 'receive_transfer_fixed') {
        final expiresAt = data['expiresAt'] as int;
        if (DateTime.now().millisecondsSinceEpoch > expiresAt) {
          _showSnack('This QR code has expired');
          _resetScan();
          return;
        }
        final toUserId = data['userId'] as int;
        final toName = data['displayName'] as String? ?? 'User';
        final currency = data['currency'] as String;
        final amount = (data['amount'] as num).toDouble();
        _showFixedTransferSheet(toUserId, toName, currency, amount);
      } else if (type == 'pay_token') {
        // ── Scan someone's Pay QR → validate token → transfer to them ────────
        final token = data['token'] as String? ?? '';
        if (token.isEmpty) {
          _showSnack('Invalid Pay QR code');
          _resetScan();
          return;
        }
        _handlePayToken(token);
      } else if (type == 'merchant_payment') {
        // ── Merchant QR — pay from personal wallet ───────────────────────────
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PersonalMerchantPayPage(
              userId: widget.userId,
              merchantName: data['merchantName'] as String? ?? 'Merchant',
              category: data['category'] as String? ?? 'Payment',
            ),
          ),
        ).then((_) {
          if (!mounted) return;
          setState(() => _scanned = false);
          _ctrl?.start();
          widget.onTransferSuccess();
        });
      } else {
        _showSnack('Unrecognised QR code');
        _resetScan();
      }
    } catch (_) {
      _showSnack('Cannot read this QR code');
      _resetScan();
    }
  }

  void _showFixedTransferSheet(
      int toUserId, String toName, String currency, double amount) async {
    // 1. 检查 recipient（scanner 自己）有没有这个 currency
    List<Map<String, dynamic>> myWallets = [];
    try {
      myWallets = await ApiService.getUserCurrencies(widget.userId);
    } catch (_) {}

    final hasCurrency = myWallets.any(
      (w) => (w['currency_code'] as String) == currency,
    );

    if (!mounted) return;

    if (!hasCurrency) {
      _showSnack('You don\'t have a $currency wallet to pay from');
      _resetScan();
      return;
    }

    // 2. 正常跳转到 TransferMoneyPage，但预填 currency 和 amount（锁定）
    bool isVerified = false;
    try {
      final user = await ApiService.getUser(toUserId);
      isVerified = user.isVerified;
    } catch (_) {}

    if (!mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TransferMoneyPage(
          fromUserId: widget.userId,
          toUserId: toUserId,
          toName: toName,
          isVerified: isVerified,
          // 传入预填参数——你需要在 TransferMoneyPage 加这两个可选参数
          prefilledCurrency: currency,
          prefilledAmount: amount,
        ),
      ),
    ).then((result) {
      if (!mounted) return;
      if (result == true) {
        widget.onTransferSuccess();
      } else {
        setState(() => _scanned = false);
        _ctrl?.start();
      }
    });
  }

  void _resetScan() {
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => _scanned = false);
        _ctrl?.start();
      }
    });
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: AppColors.primaryPink,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ));
  }

  void _showTransferSheet(int toUserId, String toName) async {
    bool isVerified = false;
    try {
      final user = await ApiService.getUser(toUserId);
      isVerified = user.isVerified;
    } catch (_) {}

    if (!mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TransferMoneyPage(
          fromUserId: widget.userId,
          toUserId: toUserId,
          toName: toName,
          isVerified: isVerified,
        ),
      ),
    ).then((result) {
      if (!mounted) return;
      if (result == true) {
        // Transfer succeeded — bubble up to QRPage → Navbar → Home
        widget.onTransferSuccess();
      } else {
        // Cancelled — resume scanning
        setState(() => _scanned = false);
        _ctrl?.start();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        MobileScanner(controller: _ctrl, onDetect: _onDetect),

        // Semi-transparent overlay with cutout
        ColorFiltered(
          colorFilter:
              ColorFilter.mode(Colors.black.withOpacity(0.5), BlendMode.srcOut),
          child: Stack(children: [
            Container(
                decoration: const BoxDecoration(
                    color: Colors.black,
                    backgroundBlendMode: BlendMode.dstOut)),
            Center(
              child: Container(
                width: 250,
                height: 250,
                decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ]),
        ),

        // Corner brackets
        Center(
          child: SizedBox(
            width: 250,
            height: 250,
            child: CustomPaint(painter: _CornerPainter()),
          ),
        ),

        // Scan line animation
        Center(
          child: SizedBox(
            width: 250,
            height: 250,
            child: AnimatedBuilder(
              animation: _scanLine,
              builder: (context, _) {
                return Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    Positioned(
                      top: _scanLine.value * 230,
                      left: 10,
                      right: 10,
                      child: Container(
                        height: 2.5,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.transparent,
                              AppColors.primaryPink.withOpacity(0.9),
                              AppColors.primaryPink,
                              AppColors.primaryPink.withOpacity(0.9),
                              Colors.transparent,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(2),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primaryPink.withOpacity(0.6),
                              blurRadius: 6,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),

        // Top hint
        Positioned(
          top: 40,
          left: 0,
          right: 0,
          child: Column(children: [
            const Text('Scan QR Code',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text('Align the QR code within the frame',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Colors.white.withOpacity(0.7), fontSize: 13)),
          ]),
        ),

        // Bottom buttons
        Positioned(
          bottom: 24,
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: _loadingGallery ? null : _pickFromGallery,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.55),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Row(children: [
                    _loadingGallery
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
                  setState(() => _torchOn = !_torchOn);
                  _ctrl?.toggleTorch();
                },
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.55),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Icon(
                    _torchOn
                        ? CupertinoIcons.bolt_fill
                        : CupertinoIcons.bolt_slash_fill,
                    color: _torchOn ? Colors.yellow : Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PAY TAB
// ─────────────────────────────────────────────────────────────────────────────

class _PayTab extends StatefulWidget {
  final int userId;
  final String displayName;
  const _PayTab({required this.userId, required this.displayName});

  @override
  State<_PayTab> createState() => _PayTabState();
}

class _PayTabState extends State<_PayTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  String? _token;
  Timer? _timer;
  int _countdown = 30;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    _timer?.cancel();
    final token = await ApiService.generatePayToken(userId: widget.userId);
    if (!mounted) return;
    setState(() {
      _token = token;
      _countdown = 30;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() {
        _countdown--;
        if (_countdown <= 0) {
          t.cancel();
          _refresh();
        }
      });
    });
  }

  String get _qrData => json.encode({
        'type': 'pay_token',
        'token': _token ?? '',
        'userId': widget.userId,
        'displayName': widget.displayName,
      });

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primaryPink.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.primaryPink.withOpacity(0.2)),
            ),
            child: Row(children: [
              const Icon(CupertinoIcons.lock_shield_fill,
                  color: AppColors.primaryPink, size: 16),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'This QR refreshes every 30 seconds for security.',
                  style: TextStyle(fontSize: 12, color: AppColors.primaryPink),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primaryPink.withOpacity(0.1),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              children: [
                Text(widget.displayName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Colors.black)),
                const SizedBox(height: 20),
                if (_token == null)
                  const SizedBox(
                    width: 200,
                    height: 200,
                    child: Center(
                        child: CircularProgressIndicator(
                            color: AppColors.primaryPink)),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: AppColors.primaryPink.withOpacity(0.3),
                          width: 2),
                    ),
                    child: QrImageView(
                      data: _qrData,
                      version: QrVersions.auto,
                      size: 180,
                      eyeStyle: const QrEyeStyle(
                          eyeShape: QrEyeShape.square,
                          color: Color(0xFFE91E8C)),
                      dataModuleStyle: const QrDataModuleStyle(
                          dataModuleShape: QrDataModuleShape.square,
                          color: Color(0xFFE91E8C)),
                    ),
                  ),
                const SizedBox(height: 20),
                Stack(alignment: Alignment.center, children: [
                  SizedBox(
                    width: 52,
                    height: 52,
                    child: CircularProgressIndicator(
                      value: _countdown / 30,
                      strokeWidth: 4,
                      backgroundColor: AppColors.primaryPink.withOpacity(0.15),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        _countdown > 10 ? AppColors.primaryPink : Colors.orange,
                      ),
                    ),
                  ),
                  Text('$_countdown',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: _countdown > 10
                              ? AppColors.primaryPink
                              : Colors.orange)),
                ]),
                const SizedBox(height: 6),
                Text('Refreshes in $_countdown s',
                    style:
                        TextStyle(fontSize: 11, color: Colors.grey.shade400)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TextButton.icon(
            onPressed: _refresh,
            icon: const Icon(CupertinoIcons.refresh,
                color: AppColors.primaryPink, size: 15),
            label: const Text('Refresh now',
                style: TextStyle(color: AppColors.primaryPink)),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// RECEIVE TAB
// ─────────────────────────────────────────────────────────────────────────────

class _ReceiveTab extends StatefulWidget {
  final int userId;
  final String displayName;
  const _ReceiveTab({required this.userId, required this.displayName});

  @override
  State<_ReceiveTab> createState() => _ReceiveTabState();
}

class _ReceiveTabState extends State<_ReceiveTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  String? _fixedCurrency;
  double? _fixedAmount;
  DateTime? _fixedExpiry;
  Timer? _fixedTimer;
  int _fixedSecondsLeft = 0;

  final GlobalKey _cardKey = GlobalKey();
  bool _downloading = false;

  String get _qrData {
    if (_fixedCurrency != null &&
        _fixedAmount != null &&
        _fixedExpiry != null &&
        DateTime.now().isBefore(_fixedExpiry!)) {
      return json.encode({
        'type': 'receive_transfer_fixed',
        'userId': widget.userId,
        'displayName': widget.displayName,
        'currency': _fixedCurrency,
        'amount': _fixedAmount,
        'expiresAt': _fixedExpiry!.millisecondsSinceEpoch,
      });
    }
    return json.encode({
      'type': 'receive_transfer',
      'userId': widget.userId,
      'displayName': widget.displayName,
    });
  }

  bool get _hasFixedAmount =>
      _fixedCurrency != null && _fixedAmount != null && _fixedSecondsLeft > 0;

  @override
  void dispose() {
    _fixedTimer?.cancel();
    super.dispose();
  }

  void _startFixedTimer() {
    _fixedTimer?.cancel();
    _fixedSecondsLeft = 180;
    _fixedTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() {
        _fixedSecondsLeft--;
        if (_fixedSecondsLeft <= 0) {
          t.cancel();
          _fixedCurrency = null;
          _fixedAmount = null;
          _fixedExpiry = null;
          _fixedSecondsLeft = 0;
        }
      });
    });
  }

  void _clearFixed() {
    _fixedTimer?.cancel();
    setState(() {
      _fixedCurrency = null;
      _fixedAmount = null;
      _fixedExpiry = null;
      _fixedSecondsLeft = 0;
    });
  }

  Future<void> _downloadQR() async {
    setState(() => _downloading = true);
    try {
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) throw Exception('Cannot capture QR');
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final bytes = byteData!.buffer.asUint8List();
      final result = await ImageGallerySaver.saveImage(
        Uint8List.fromList(bytes),
        quality: 100,
        name: 'ezlet_qr_${widget.displayName.replaceAll(' ', '_')}',
      );
      if (mounted) {
        final ok = result['isSuccess'] == true;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(ok ? 'QR saved to gallery ✓' : 'Failed to save QR'),
          backgroundColor: ok ? Colors.green : AppColors.warningRed,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error: $e'),
          backgroundColor: AppColors.warningRed,
        ));
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // Show fixed-amount card if active
    if (_hasFixedAmount) {
      return _buildFixedAmountCard();
    }
    return _buildNormalCard();
  }

  // ── Fixed amount card (matches the screenshot style) ─────────────────────
  Widget _buildFixedAmountCard() {
    final mins = _fixedSecondsLeft ~/ 60;
    final secs = _fixedSecondsLeft % 60;
    final timeStr =
        mins > 0 ? '$mins:${secs.toString().padLeft(2, '0')} min' : '$secs sec';
    final isUrgent = _fixedSecondsLeft <= 30;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: RepaintBoundary(
        key: _cardKey,
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
                color: AppColors.primaryPink.withOpacity(0.4), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: AppColors.primaryPink.withOpacity(0.12),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          padding: const EdgeInsets.all(28),
          child: Column(
            children: [
              // Header text
              Text('Scan this QR code to transfer to',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey.shade600)),
              const SizedBox(height: 12),

              // Amount
              RichText(
                textAlign: TextAlign.center,
                text: TextSpan(
                  children: [
                    TextSpan(
                      text:
                          _fixedCurrency == 'MYR' ? 'RM ' : '$_fixedCurrency ',
                      style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          color: Colors.black87),
                    ),
                    TextSpan(
                      text: _fixedAmount!.toStringAsFixed(2),
                      style: const TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w900,
                          color: Colors.black),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // Name
              Text(widget.displayName.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Colors.black87,
                      letterSpacing: 0.5)),
              const SizedBox(height: 20),

              // QR code
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.primaryPink, width: 3),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(17),
                  child: Column(children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: QrImageView(
                        data: _qrData,
                        version: QrVersions.auto,
                        size: 200,
                        eyeStyle: const QrEyeStyle(
                            eyeShape: QrEyeShape.square,
                            color: Color(0xFFE91E8C)),
                        dataModuleStyle: const QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: Color(0xFFE91E8C)),
                      ),
                    ),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      color: AppColors.primaryPink,
                      child: const Text('EZLET QR',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2,
                              color: Colors.white)),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 20),

              // Countdown
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(
                  '$_fixedSecondsLeft',
                  style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: isUrgent ? Colors.orange : AppColors.primaryPink),
                ),
                const SizedBox(width: 6),
                Text('sec',
                    style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade500,
                        fontWeight: FontWeight.w500)),
              ]),
              const SizedBox(height: 20),

              // Enter new amount button
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryPink,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30)),
                      elevation: 0),
                  onPressed: _showAmountSheet,
                  child: const Text('Enter new amount',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(height: 12),

              // Cancel button
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryPink,
                      side: const BorderSide(color: AppColors.primaryPink),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30))),
                  onPressed: _clearFixed,
                  child: const Text('Cancel',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Normal QR card (no fixed amount) ─────────────────────────────────────
  Widget _buildNormalCard() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Column(children: [
        RepaintBoundary(
          key: _cardKey,
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: AppColors.primaryPink.withOpacity(0.5), width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primaryPink.withOpacity(0.12),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 0),
                child: Column(children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                        gradient: AppColors.primaryPinkGradient,
                        shape: BoxShape.circle),
                    child: const Icon(CupertinoIcons.creditcard_fill,
                        color: Colors.white, size: 24),
                  ),
                  const SizedBox(height: 10),
                  const Text('Ezlet',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Colors.black87)),
                  const SizedBox(height: 16),
                  Text(widget.displayName.toUpperCase(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                          color: Colors.black)),
                ]),
              ),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Container(
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border:
                          Border.all(color: AppColors.primaryPink, width: 3)),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(17),
                    child: Column(children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: QrImageView(
                          data: _qrData,
                          version: QrVersions.auto,
                          size: 200,
                          eyeStyle: const QrEyeStyle(
                              eyeShape: QrEyeShape.square,
                              color: Color(0xFFE91E8C)),
                          dataModuleStyle: const QrDataModuleStyle(
                              dataModuleShape: QrDataModuleShape.square,
                              color: Color(0xFFE91E8C)),
                        ),
                      ),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        color: AppColors.primaryPink,
                        child: const Text('EZLET QR',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2,
                                color: Colors.white)),
                      ),
                    ]),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
                child: Text('Scan with Ezlet to transfer money instantly.',
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(fontSize: 13, color: Colors.grey.shade500)),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        // Download button
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryPink,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                elevation: 0),
            onPressed: _downloading ? null : _downloadQR,
            icon: _downloading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2))
                : const Icon(CupertinoIcons.arrow_down_to_line, size: 18),
            label: Text(_downloading ? 'Saving...' : 'Download QR code',
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          ),
        ),
        const SizedBox(height: 12),
        // Enter specific amount button
        SizedBox(
          width: double.infinity,
          height: 52,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryPink,
                side: const BorderSide(color: AppColors.primaryPink),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14))),
            onPressed: _showAmountSheet,
            child: const Text('Enter specific amount',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          ),
        ),
        const SizedBox(height: 32),
      ]),
    );
  }

  // ── Beautified amount sheet ───────────────────────────────────────────────
  void _showAmountSheet() async {
    List<Map<String, dynamic>> currencies = [];
    try {
      currencies = await ApiService.getUserCurrencies(widget.userId);
    } catch (_) {}

    if (!mounted) return;

    if (currencies.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('No currencies found'),
        backgroundColor: AppColors.primaryPink,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
      return;
    }

    String selectedCurrency = currencies.first['currency_code'] as String;
    final amtCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.getSurfaceColor(context),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          child: StatefulBuilder(
            builder: (ctx, setSheetState) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Handle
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

                // Title
                Text('Request Amount',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.getTextPrimaryColor(context))),
                const SizedBox(height: 4),
                Text('QR expires in 3 minutes',
                    style: TextStyle(
                        fontSize: 13,
                        color: AppColors.getTextSecondaryColor(context))),
                const SizedBox(height: 24),

                // Currency chips
                Text('Currency',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.getTextSecondaryColor(context))),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: currencies.map((c) {
                    final code = c['currency_code'] as String;
                    final sel = selectedCurrency == code;
                    return GestureDetector(
                      onTap: () => setSheetState(() => selectedCurrency = code),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: sel
                              ? AppColors.primaryPink
                              : AppColors.getCardColor(context),
                          borderRadius: BorderRadius.circular(100),
                          border: Border.all(
                              color: sel
                                  ? AppColors.primaryPink
                                  : AppColors.getDividerColor(context),
                              width: sel ? 2 : 1),
                        ),
                        child: Text(code,
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: sel
                                    ? Colors.white
                                    : AppColors.getTextPrimaryColor(context))),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),

                // Amount input
                Text('Amount',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.getTextSecondaryColor(context))),
                const SizedBox(height: 10),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.getCardColor(context),
                    borderRadius: BorderRadius.circular(16),
                    border:
                        Border.all(color: AppColors.getDividerColor(context)),
                  ),
                  child: Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 18),
                      decoration: BoxDecoration(
                          border: Border(
                              right: BorderSide(
                                  color: AppColors.getDividerColor(context)))),
                      child: Text(selectedCurrency,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: AppColors.primaryPink)),
                    ),
                    Expanded(
                      child: TextField(
                        controller: amtCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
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
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 28),

                // Generate button
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryPink,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(28)),
                        elevation: 0),
                    onPressed: () {
                      final amt = double.tryParse(amtCtrl.text.trim());
                      if (amt == null || amt <= 0) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: const Text('Please enter a valid amount'),
                          backgroundColor: AppColors.primaryPink,
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ));
                        return;
                      }
                      setState(() {
                        _fixedCurrency = selectedCurrency;
                        _fixedAmount = amt;
                        _fixedExpiry =
                            DateTime.now().add(const Duration(minutes: 3));
                      });
                      _startFixedTimer();
                      Navigator.pop(ctx);
                    },
                    child: const Text('Generate QR',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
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
// Corner painter
// ─────────────────────────────────────────────────────────────────────────────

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
