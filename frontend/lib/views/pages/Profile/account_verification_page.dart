// lib/screens/profile/account_verification_page.dart

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:http/http.dart' as http;

import 'package:fyptest1/config/api_constants.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/secure_storage_service.dart';

enum VerificationStatus {
  unverified,
  cameraReady,
  scanning,
  analyzing,
  verified,
  failed
}

class AccountVerificationPage extends StatefulWidget {
  final bool verifyMode;
  const AccountVerificationPage({super.key, this.verifyMode = false});

  @override
  State<AccountVerificationPage> createState() =>
      _AccountVerificationPageState();
}

class _AccountVerificationPageState extends State<AccountVerificationPage>
    with TickerProviderStateMixin {
  VerificationStatus _status = VerificationStatus.unverified;
  String? _errorMessage;

  // Camera
  CameraController? _cameraController;
  bool _cameraInitialised = false;
  CameraDescription? _selectedCamera;

  // Stream detection guard
  bool _isProcessingFrame = false;

  // ML Kit
  late final FaceDetector _faceDetector;

  // Animations
  late AnimationController _pulseController;
  late AnimationController _scanController;
  late AnimationController _rotateController;
  late Animation<double> _pulseAnimation;
  late Animation<double> _scanAnimation;
  late Animation<double> _rotateAnimation;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _initFaceDetector();
    _checkInitialStatus();
  }

  // ── Check if already verified (local first, then API) ──────────────────────
  Future<void> _checkInitialStatus() async {
    // 1. Check local storage first (fast)
    final isEnrolledLocally = await SecureStorageService.isFaceEnrolled();
    if (isEnrolledLocally) {
      if (mounted) setState(() => _status = VerificationStatus.verified);
      return;
    }

    // 2. Local cleared (e.g. after logout) → check backend
    try {
      final session = await SecureStorageService.getUserSession();
      final userId = session?['userId'];
      if (userId != null) {
        final user = await ApiService.getUser(userId as int);
        if (user.isVerified == true) {
          // Sync back to local so next time is instant
          await SecureStorageService.setFaceEnrolled(true);
          if (mounted) setState(() => _status = VerificationStatus.verified);
          return;
        }
      }
    } catch (e) {
      debugPrint('❌ Check verified from API: $e');
    }

    // 3. Not verified → open camera
    _initCamera();
  }

  // ── Animations ──────────────────────────────────────────────────────────────
  void _initAnimations() {
    _pulseController = AnimationController(
        duration: const Duration(milliseconds: 1500), vsync: this)
      ..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
        CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut));

    _scanController = AnimationController(
        duration: const Duration(milliseconds: 2000), vsync: this)
      ..repeat();
    _scanAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(parent: _scanController, curve: Curves.linear));

    _rotateController =
        AnimationController(duration: const Duration(seconds: 3), vsync: this)
          ..repeat();
    _rotateAnimation =
        Tween<double>(begin: 0, end: 2 * math.pi).animate(_rotateController);
  }

  // ── Face detector ───────────────────────────────────────────────────────────
  void _initFaceDetector() {
    _faceDetector = FaceDetector(
      options: FaceDetectorOptions(
        enableClassification: true,
        enableLandmarks: false,
        enableTracking: false,
        performanceMode: FaceDetectorMode.fast,
        minFaceSize: 0.15,
      ),
    );
  }

  // ── Camera init ─────────────────────────────────────────────────────────────
  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) setState(() {
          _status = VerificationStatus.failed;
          _errorMessage = 'No camera found on this device.';
        });
        return;
      }

      _selectedCamera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      _cameraController = CameraController(
        _selectedCamera!,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.bgra8888,
      );

      await _cameraController!.initialize();

      if (mounted) {
        setState(() {
          _cameraInitialised = true;
          _status = VerificationStatus.cameraReady;
        });
      }
    } catch (e) {
      debugPrint('❌ Camera init error: $e');
      if (mounted) setState(() {
        _status = VerificationStatus.failed;
        _errorMessage = 'Camera error: $e';
      });
    }
  }

  // ── Start scan ──────────────────────────────────────────────────────────────
  Future<void> _startScan() async {
    if (!_cameraInitialised || _cameraController == null) return;

    HapticFeedback.mediumImpact();
    setState(() {
      _status = VerificationStatus.scanning;
      _errorMessage = null;
      _isProcessingFrame = false;
    });

    try {
      await _cameraController!.startImageStream(_onCameraFrame);
    } catch (e) {
      debugPrint('❌ Stream start error: $e');
      setState(() {
        _status = VerificationStatus.failed;
        _errorMessage = 'Could not start camera. Please try again.';
      });
    }
  }

  // ── Process camera frames ───────────────────────────────────────────────────
  Future<void> _onCameraFrame(CameraImage image) async {
    if (_isProcessingFrame) return;
    if (_status != VerificationStatus.scanning) return;

    _isProcessingFrame = true;

    try {
      final inputImage = _buildInputImage(image);
      if (inputImage == null) {
        _isProcessingFrame = false;
        return;
      }

      final faces = await _faceDetector.processImage(inputImage);
      debugPrint('🔍 Stream faces: ${faces.length}');

      if (faces.isEmpty) {
        _isProcessingFrame = false;
        return;
      }

      // Face found → stop stream and process
      await _cameraController!.stopImageStream();

      if (mounted) {
        setState(() => _status = VerificationStatus.analyzing);
        await _processFaces(faces);
      }
    } catch (e) {
      debugPrint('❌ Frame processing error: $e');
      _isProcessingFrame = false;
    }
  }

  // ── Build InputImage with correct rotation ──────────────────────────────────
  InputImage? _buildInputImage(CameraImage image) {
    if (_selectedCamera == null) return null;

    final sensorOrientation = _selectedCamera!.sensorOrientation;
    InputImageRotation rotation;

    if (_selectedCamera!.lensDirection == CameraLensDirection.front) {
      switch (sensorOrientation) {
        case 90:
          rotation = InputImageRotation.rotation270deg;
          break;
        case 270:
          rotation = InputImageRotation.rotation90deg;
          break;
        default:
          rotation = InputImageRotation.rotation0deg;
      }
    } else {
      switch (sensorOrientation) {
        case 90:
          rotation = InputImageRotation.rotation90deg;
          break;
        case 180:
          rotation = InputImageRotation.rotation180deg;
          break;
        case 270:
          rotation = InputImageRotation.rotation270deg;
          break;
        default:
          rotation = InputImageRotation.rotation0deg;
      }
    }

    final WriteBuffer allBytes = WriteBuffer();
    for (final Plane plane in image.planes) {
      allBytes.putUint8List(plane.bytes);
    }
    final bytes = allBytes.done().buffer.asUint8List();

    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (format == null) return null;

    final metadata = InputImageMetadata(
      size: Size(image.width.toDouble(), image.height.toDouble()),
      rotation: rotation,
      format: format,
      bytesPerRow: image.planes[0].bytesPerRow,
    );

    return InputImage.fromBytes(bytes: bytes, metadata: metadata);
  }

  // ── Liveness check: face detected + eyes open ───────────────────────────────
  Future<void> _processFaces(List<Face> faces) async {
    if (faces.length > 1) {
      HapticFeedback.heavyImpact();
      if (mounted) setState(() {
        _status = VerificationStatus.failed;
        _errorMessage =
            'Multiple faces detected. Please ensure only your face is visible.';
      });
      return;
    }

    final face = faces.first;
    final leftEye = face.leftEyeOpenProbability;
    final rightEye = face.rightEyeOpenProbability;

    debugPrint('👁 Left eye: $leftEye  Right eye: $rightEye');

    if (leftEye != null && rightEye != null) {
      if (leftEye < 0.4 || rightEye < 0.4) {
        HapticFeedback.heavyImpact();
        if (mounted) setState(() {
          _status = VerificationStatus.failed;
          _errorMessage = 'Please open your eyes and look at the camera.';
        });
        return;
      }
    }

    // ✅ Passed → mark verified
    await _markVerified();
  }

  // ── Mark verified on backend + sync local ──────────────────────────────────
  Future<void> _markVerified() async {
    try {
      final session = await SecureStorageService.getUserSession();
      final userId = session?['userId'];

      if (userId == null) {
        if (mounted) setState(() {
          _status = VerificationStatus.failed;
          _errorMessage = 'Session not found. Please log in again.';
        });
        return;
      }

      debugPrint('✅ Liveness passed — marking user $userId as verified...');

      final response = await http.post(
        Uri.parse('${ApiConstants.baseUrl}/user/verify'),
        headers: ApiConstants.defaultHeaders,
        body: json.encode({'userId': userId}),
      ).timeout(const Duration(seconds: 15));

      debugPrint('📥 ${response.statusCode} ${response.body}');

      if (response.statusCode == 200) {
        await SecureStorageService.setFaceEnrolled(true);
        HapticFeedback.heavyImpact();
        if (mounted) setState(() => _status = VerificationStatus.verified);
      } else {
        final body = json.decode(response.body);
        if (mounted) setState(() {
          _status = VerificationStatus.failed;
          _errorMessage =
              body['error'] ?? 'Verification failed. Please try again.';
        });
      }
    } catch (e) {
      debugPrint('❌ Mark verified error: $e');
      if (mounted) setState(() {
        _status = VerificationStatus.failed;
        _errorMessage = 'Network error. Please check your connection.';
      });
    }
  }

  // ── Retry ───────────────────────────────────────────────────────────────────
  Future<void> _retry() async {
    try {
      if (_cameraController != null &&
          _cameraController!.value.isStreamingImages) {
        await _cameraController!.stopImageStream();
      }
    } catch (_) {}

    setState(() {
      _status = _cameraInitialised
          ? VerificationStatus.cameraReady
          : VerificationStatus.unverified;
      _errorMessage = null;
      _isProcessingFrame = false;
    });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _scanController.dispose();
    _rotateController.dispose();
    try {
      if (_cameraController != null &&
          _cameraController!.value.isStreamingImages) {
        _cameraController!.stopImageStream();
      }
    } catch (_) {}
    _cameraController?.dispose();
    _faceDetector.close();
    super.dispose();
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // BUILD
  // ═══════════════════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.getBackgroundColor(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(CupertinoIcons.back,
              color: AppColors.getTextPrimaryColor(context)),
          onPressed: () async {
            try {
              if (_cameraController != null &&
                  _cameraController!.value.isStreamingImages) {
                await _cameraController!.stopImageStream();
              }
            } catch (_) {}
            if (mounted) {
              Navigator.pop(
                  context, _status == VerificationStatus.verified ? true : null);
            }
          },
        ),
        title: Text('Account Verification',
            style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 18,
                color: AppColors.getTextPrimaryColor(context))),
        actions: [
          if (_status == VerificationStatus.verified)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF30D158).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(children: [
                    Icon(CupertinoIcons.checkmark_circle_fill,
                        color: Color(0xFF30D158), size: 14),
                    SizedBox(width: 4),
                    Text('Verified',
                        style: TextStyle(
                            color: Color(0xFF30D158),
                            fontSize: 12,
                            fontWeight: FontWeight.bold)),
                  ]),
                ),
              ),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          _buildInfoCard(),
          const SizedBox(height: 32),
          _buildFaceScanner(),
          const SizedBox(height: 28),
          _buildStatusMessage(),
          const SizedBox(height: 28),
          _buildActionButton(),
          const SizedBox(height: 24),
          if (_status == VerificationStatus.unverified ||
              _status == VerificationStatus.cameraReady)
            _buildHowItWorks(),
        ]),
      ),
    );
  }

  // ── Info card ────────────────────────────────────────────────────────────────
  Widget _buildInfoCard() {
    final isVerified = _status == VerificationStatus.verified;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isVerified
              ? [const Color(0xFF30D158), const Color(0xFF1A7F35)]
              : [const Color(0xFFFF9F0A), const Color(0xFFCC6F00)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2), shape: BoxShape.circle),
            child: Icon(
              isVerified
                  ? CupertinoIcons.checkmark_shield_fill
                  : CupertinoIcons.shield_fill,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              isVerified ? 'Account Verified!' : 'Verify Your Identity',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w900),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        ...(isVerified
                ? ['Your account is now fully verified.']
                : [
                    'Higher transaction & transfer limits',
                    'Access to all currencies & features',
                    'Enhanced account security badge',
                  ])
            .map((b) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(children: [
                    const Icon(CupertinoIcons.checkmark_circle_fill,
                        color: Colors.white, size: 16),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(b,
                          style: TextStyle(
                              color: Colors.white.withOpacity(0.9),
                              fontSize: 13)),
                    ),
                  ]),
                )),
      ]),
    );
  }

  // ── Face scanner ─────────────────────────────────────────────────────────────
  Widget _buildFaceScanner() {
    final isVerified = _status == VerificationStatus.verified;
    final isScanning = _status == VerificationStatus.scanning;
    final isAnalyzing = _status == VerificationStatus.analyzing;
    final isActive = isScanning || isAnalyzing;
    final isFailed = _status == VerificationStatus.failed;
    final isCamReady = _status == VerificationStatus.cameraReady;

    if (isVerified) {
      return SizedBox(
        width: 220,
        height: 270,
        child: Stack(alignment: Alignment.center, children: [
          Container(
            width: 220,
            height: 270,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(110),
              border: Border.all(color: const Color(0xFF30D158), width: 2),
            ),
          ),
          Container(
            width: 200,
            height: 250,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(100),
              color: const Color(0xFF30D158).withOpacity(0.1),
              border: Border.all(color: const Color(0xFF30D158), width: 3),
            ),
            child: const Center(
              child: Icon(CupertinoIcons.checkmark_seal_fill,
                  color: Color(0xFF30D158), size: 100),
            ),
          ),
        ]),
      );
    }

    final Color primaryColor = isFailed
        ? const Color(0xFFFF453A)
        : isActive
            ? AppColors.primaryPink
            : isCamReady
                ? AppColors.primaryPink.withOpacity(0.6)
                : Colors.grey.withOpacity(0.4);

    return SizedBox(
      width: 220,
      height: 270,
      child: Stack(alignment: Alignment.center, children: [
        if (isActive)
          AnimatedBuilder(
            animation: _rotateAnimation,
            builder: (_, __) => Transform.rotate(
              angle: _rotateAnimation.value,
              child: Container(
                width: 220,
                height: 270,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(110),
                  border: Border.all(
                      color: AppColors.primaryPink.withOpacity(0.3), width: 2),
                ),
                child: CustomPaint(painter: _DashedBorderPainter()),
              ),
            ),
          ),
        AnimatedBuilder(
          animation: _pulseAnimation,
          builder: (_, child) => Transform.scale(
            scale: isActive ? _pulseAnimation.value : 1.0,
            child: child,
          ),
          child: Container(
            width: 200,
            height: 250,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(100),
              border: Border.all(color: primaryColor, width: 3),
              color: AppColors.getCardColor(context),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(100),
              child: Stack(fit: StackFit.expand, children: [
                if (_cameraInitialised &&
                    _cameraController != null &&
                    isActive)
                  CameraPreview(_cameraController!),
                if (_cameraInitialised &&
                    _cameraController != null &&
                    isCamReady)
                  Opacity(
                      opacity: 0.45,
                      child: CameraPreview(_cameraController!)),
                if (!_cameraInitialised || (!isActive && !isCamReady))
                  Icon(CupertinoIcons.person_fill,
                      size: 90, color: primaryColor.withOpacity(0.25)),
                if (isScanning)
                  AnimatedBuilder(
                    animation: _scanAnimation,
                    builder: (_, __) => Positioned(
                      top: _scanAnimation.value * 250,
                      left: 0,
                      right: 0,
                      child: Container(
                        height: 3,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [
                            Colors.transparent,
                            AppColors.primaryPink.withOpacity(0.9),
                            Colors.transparent,
                          ]),
                        ),
                      ),
                    ),
                  ),
                if (isAnalyzing)
                  Container(
                    color: Colors.black.withOpacity(0.4),
                    child: const Center(
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 3),
                    ),
                  ),
                if (isFailed)
                  Center(
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: const BoxDecoration(
                          color: Color(0xFFFF453A), shape: BoxShape.circle),
                      child: const Icon(CupertinoIcons.xmark,
                          color: Colors.white, size: 30),
                    ),
                  ),
              ]),
            ),
          ),
        ),
        ..._buildCornerBrackets(primaryColor),
      ]),
    );
  }

  List<Widget> _buildCornerBrackets(Color color) => [
        Positioned(
            top: 10,
            left: 10,
            child: _CornerBracket(color: color, rotation: 0)),
        Positioned(
            top: 10,
            right: 10,
            child: _CornerBracket(color: color, rotation: math.pi / 2)),
        Positioned(
            bottom: 10,
            left: 10,
            child: _CornerBracket(color: color, rotation: -math.pi / 2)),
        Positioned(
            bottom: 10,
            right: 10,
            child: _CornerBracket(color: color, rotation: math.pi)),
      ];

  // ── Status message ───────────────────────────────────────────────────────────
  Widget _buildStatusMessage() {
    String title;
    String subtitle;
    IconData icon;
    Color color;

    switch (_status) {
      case VerificationStatus.unverified:
        title = 'Initialising Camera…';
        subtitle = 'Please wait while we set up the camera.';
        icon = CupertinoIcons.camera;
        color = AppColors.getTextSecondaryColor(context);
        break;
      case VerificationStatus.cameraReady:
        title = 'Camera Ready';
        subtitle =
            'Tap the button below, look at the camera, and keep your eyes open.';
        icon = CupertinoIcons.person_crop_circle;
        color = AppColors.getTextSecondaryColor(context);
        break;
      case VerificationStatus.scanning:
        title = 'Looking for your face…';
        subtitle = 'Hold steady in good lighting. Keep your eyes open.';
        icon = CupertinoIcons.viewfinder;
        color = AppColors.primaryPink;
        break;
      case VerificationStatus.analyzing:
        title = 'Got it! Checking…';
        subtitle = 'Almost done, please wait.';
        icon = CupertinoIcons.doc_text_search;
        color = const Color(0xFFFF9F0A);
        break;
      case VerificationStatus.verified:
        title = 'Verified!';
        subtitle =
            'Your account is now verified. You have access to all features.';
        icon = CupertinoIcons.checkmark_shield_fill;
        color = const Color(0xFF30D158);
        break;
      case VerificationStatus.failed:
        title = 'Try Again';
        subtitle = _errorMessage ?? 'Please try again.';
        icon = CupertinoIcons.xmark_shield_fill;
        color = const Color(0xFFFF453A);
        break;
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: Column(
        key: ValueKey(_status),
        children: [
          Icon(icon, color: color, size: 32),
          const SizedBox(height: 12),
          Text(title,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w900, color: color)),
          const SizedBox(height: 8),
          Text(subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 14,
                  color: AppColors.getTextSecondaryColor(context),
                  height: 1.5)),
        ],
      ),
    );
  }

  // ── Action button ─────────────────────────────────────────────────────────────
  Widget _buildActionButton() {
    if (_status == VerificationStatus.verified) {
      return SizedBox(
        width: double.infinity,
        height: 58,
        child: ElevatedButton(
          onPressed: () => Navigator.pop(context, true),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF30D158),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18)),
            elevation: 0,
          ),
          child: const Text('Back to Settings',
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
        ),
      );
    }
    if (_status == VerificationStatus.unverified) {
      return _loadingButton('Initialising…');
    }
    if (_status == VerificationStatus.scanning) {
      return _loadingButton('Scanning… look at the camera',
          color: AppColors.primaryPink);
    }
    if (_status == VerificationStatus.analyzing) {
      return _loadingButton('Checking…', color: const Color(0xFFFF9F0A));
    }
    if (_status == VerificationStatus.failed) {
      return SizedBox(
        width: double.infinity,
        height: 58,
        child: ElevatedButton(
          onPressed: _retry,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFFF453A),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18)),
            elevation: 0,
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(CupertinoIcons.arrow_counterclockwise,
                  color: Colors.white, size: 18),
              SizedBox(width: 10),
              Text('Try Again',
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: Colors.white)),
            ],
          ),
        ),
      );
    }
    // cameraReady
    return SizedBox(
      width: double.infinity,
      height: 58,
      child: ElevatedButton(
        onPressed: _startScan,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryPink,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          elevation: 0,
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(CupertinoIcons.camera_fill, color: Colors.white, size: 18),
            SizedBox(width: 10),
            Text('Start Face Scan',
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: Colors.white)),
          ],
        ),
      ),
    );
  }

  Widget _loadingButton(String label, {Color? color}) {
    return Container(
      width: double.infinity,
      height: 58,
      decoration: BoxDecoration(
        color: AppColors.getCardColor(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: AppColors.getDividerColor(context).withOpacity(0.5)),
      ),
      child: Center(
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
                strokeWidth: 2.5, color: color ?? AppColors.primaryPink),
          ),
          const SizedBox(width: 14),
          Text(label,
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: AppColors.getTextPrimaryColor(context))),
        ]),
      ),
    );
  }

  // ── How it works ──────────────────────────────────────────────────────────────
  Widget _buildHowItWorks() {
    const steps = [
      'Position your face inside the oval.',
      'Make sure you\'re in a bright area.',
      'Keep your eyes open and look straight at the camera.',
      'Tap "Start Face Scan" — detection is automatic.',
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.getCardColor(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: AppColors.getDividerColor(context).withOpacity(0.5)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(CupertinoIcons.info_circle_fill,
              color: AppColors.getTextSecondaryColor(context), size: 16),
          const SizedBox(width: 8),
          Text('How it works',
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.getTextPrimaryColor(context),
                  fontSize: 14)),
        ]),
        const SizedBox(height: 12),
        ...steps.asMap().entries.map((e) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 22,
                  height: 22,
                  margin: const EdgeInsets.only(right: 10),
                  decoration: BoxDecoration(
                      color: AppColors.primaryPink.withOpacity(0.1),
                      shape: BoxShape.circle),
                  child: Center(
                    child: Text('${e.key + 1}',
                        style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaryPink)),
                  ),
                ),
                Expanded(
                  child: Text(e.value,
                      style: TextStyle(
                          fontSize: 13,
                          color: AppColors.getTextSecondaryColor(context),
                          height: 1.4)),
                ),
              ]),
            )),
      ]),
    );
  }
}

// ── Helpers ───────────────────────────────────────────────────────────────────

class _CornerBracket extends StatelessWidget {
  final Color color;
  final double rotation;
  const _CornerBracket({required this.color, required this.rotation});

  @override
  Widget build(BuildContext context) => Transform.rotate(
        angle: rotation,
        child: SizedBox(
          width: 20,
          height: 20,
          child: CustomPaint(painter: _BracketPainter(color: color)),
        ),
      );
}

class _BracketPainter extends CustomPainter {
  final Color color;
  const _BracketPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(0, size.height), const Offset(0, 0), paint);
    canvas.drawLine(const Offset(0, 0), Offset(size.width, 0), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _DashedBorderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.primaryPink.withOpacity(0.4)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    final path =
        Path()..addOval(Rect.fromLTWH(0, 0, size.width, size.height));
    const dashWidth = 8.0;
    const dashSpace = 6.0;
    final metric = path.computeMetrics().first;
    var distance = 0.0;

    while (distance < metric.length) {
      canvas.drawPath(
        metric.extractPath(
            distance, math.min(distance + dashWidth, metric.length)),
        paint,
      );
      distance += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}