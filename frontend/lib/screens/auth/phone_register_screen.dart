import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:country_picker/country_picker.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/models/user_registration_data.dart';
import 'package:fyptest1/provider/auth_provider.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:fyptest1/screens/auth/phone_adyuse_screen.dart';

class PhoneRegisterScreen extends StatefulWidget {
  final UserRegistrationData registrationData;
  const PhoneRegisterScreen({super.key, required this.registrationData});

  @override
  State<PhoneRegisterScreen> createState() => _PhoneRegisterScreenState();
}

const _kCountries = [
  {'name': 'Malaysia', 'code': '+60', 'flag': 'assets/imagesF/MsiaFlag.jpg'},
  {'name': 'United States', 'code': '+1', 'flag': 'assets/imagesF/UsFlag.png'},
  {'name': 'Singapore', 'code': '+65', 'flag': 'assets/imagesF/SgFlag.jpg'},
  {'name': 'Japan', 'code': '+81', 'flag': 'assets/imagesF/JapanFlag.jpg'},
  {'name': 'Hong Kong', 'code': '+852', 'flag': 'assets/imagesF/HKFlag.jpg'},
  {'name': 'Thailand', 'code': '+66', 'flag': 'assets/imagesF/ThdFlag.webp'},
  {
    'name': 'Australia',
    'code': '+61',
    'flag': 'assets/imagesF/AustraliaFlag.jpg'
  },
  {
    'name': 'United Kingdom',
    'code': '+44',
    'flag': 'assets/imagesF/UKFlag.jpg'
  },
  {'name': 'Canada', 'code': '+1', 'flag': 'assets/imagesF/CanadaFlag.jpg'},
];

class _PhoneRegisterScreenState extends State<PhoneRegisterScreen>
    with TickerProviderStateMixin {
  final TextEditingController phoneController = TextEditingController();
  final FocusNode phoneFocusNode = FocusNode();
  bool isLoading = false;
  bool isPhoneValid = false;

  Map<String, dynamic> selectedCountry = _kCountries[0];

  // Animation Controllers
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late AnimationController _bounceController;
  late AnimationController _pulseController;
  late AnimationController _floatController;
  late AnimationController _shakeController;

  // Animations
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideUpAnimation;
  late Animation<Offset> _slideDownAnimation;
  late Animation<double> _bounceAnimation;
  late Animation<double> _pulseAnimation;
  late Animation<double> _floatAnimation;
  late Animation<double> _shakeAnimation;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _startAnimations();
    _setupListeners();
  }

  void _initAnimations() {
    // Fade animation
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    // Slide animation
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    // Bounce animation for phone icon
    _bounceController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );

    // Pulse animation for button
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    );

    // Float animation for phone icon
    _floatController = AnimationController(
      duration: const Duration(milliseconds: 3000),
      vsync: this,
    );

    // Shake animation for errors
    _shakeController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    ));

    _slideUpAnimation = Tween<Offset>(
      begin: const Offset(0, 0.5),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _slideController,
      curve: Curves.easeOutCubic,
    ));

    _slideDownAnimation = Tween<Offset>(
      begin: const Offset(0, -0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _slideController,
      curve: Curves.easeOutCubic,
    ));

    _bounceAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _bounceController,
      curve: Curves.elasticOut,
    ));

    _pulseAnimation = Tween<double>(
      begin: 1.0,
      end: 1.05,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    ));

    _floatAnimation = Tween<double>(
      begin: 0.0,
      end: 10.0,
    ).animate(CurvedAnimation(
      parent: _floatController,
      curve: Curves.easeInOut,
    ));

    _shakeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _shakeController,
      curve: Curves.elasticInOut,
    ));
  }

  void _startAnimations() {
    _fadeController.forward();

    Future.delayed(const Duration(milliseconds: 300), () {
      _slideController.forward();
    });

    Future.delayed(const Duration(milliseconds: 600), () {
      _bounceController.forward();
    });

    Future.delayed(const Duration(milliseconds: 1000), () {
      _floatController.repeat(reverse: true);
    });

    Future.delayed(const Duration(milliseconds: 1500), () {
      _pulseController.repeat(reverse: true);
    });
  }

  void _setupListeners() {
    phoneController.addListener(_validatePhone);
    phoneFocusNode.addListener(() {
      if (phoneFocusNode.hasFocus) {
        HapticFeedback.lightImpact();
      }
    });
  }

  void _validatePhone() {
    final phoneValid = phoneController.text.trim().length >= 7;
    setState(() {
      isPhoneValid = phoneValid;
    });
  }

  void _triggerShakeAnimation() {
    _shakeController.forward().then((_) {
      _shakeController.reset();
    });
  }

  // 检查电话号码是否已被使用
  Future<bool> _checkPhoneAvailability(String fullPhoneNumber) async {
    try {
      final response = await http.post(
        Uri.parse(
            'https://64c9-2405-3800-837-99bc-45f2-2c7d-4269-81d2.ngrok-free.app/api/check-phone-availability'),
        headers: {
          'Content-Type': 'application/json',
          'ngrok-skip-browser-warning': '1',
        },
        body: jsonEncode({'phone_number': fullPhoneNumber}),
      );

      if (response.statusCode == 200) {
        return true; // 电话号码可用
      } else if (response.statusCode == 409) {
        // 电话号码已被使用
        final data = jsonDecode(response.body);
        String maskedEmail = data['connected_email'] ?? 'unknown@example.com';

        // 跳转到 PhoneAlreadyInUseScreen
        final result = await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PhoneAlreadyInUseScreen(
              phoneNumber: fullPhoneNumber,
              connectedEmail: maskedEmail,
            ),
          ),
        );

        // 处理用户选择
        if (result == 'recognised') {
          _handleRecognisedEmail();
        } else if (result == 'not_recognised') {
          _handleNotRecognisedEmail();
        }

        return false;
      } else {
        _showErrorSnackBar('Failed to check phone availability');
        return false;
      }
    } catch (e) {
      _showErrorSnackBar('Network error: Please check your connection');
      return false;
    }
  }

  void _handleRecognisedEmail() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.getSurfaceColor(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Account Found',
          style: TextStyle(
            color: AppColors.getTextPrimaryColor(context),
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'It looks like you already have an account. Would you like to sign in instead?',
          style: TextStyle(color: AppColors.getTextSecondaryColor(context)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: TextStyle(color: AppColors.getTextSecondaryColor(context)),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              // Navigator.pushReplacementNamed(context, '/login');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryPink,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text(
              'Sign In',
              style:
                  TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  void _handleNotRecognisedEmail() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.getSurfaceColor(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Need Help?',
          style: TextStyle(
            color: AppColors.getTextPrimaryColor(context),
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'This phone number is associated with another account. If you don\'t recognize the email, please contact our support team.',
          style: TextStyle(color: AppColors.getTextSecondaryColor(context)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'OK',
              style: TextStyle(
                  color: AppColors.primaryPink, fontWeight: FontWeight.bold),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              // 跳转到支持页面
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryPink,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text(
              'Contact Support',
              style:
                  TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    _triggerShakeAnimation();
    HapticFeedback.heavyImpact();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: Colors.white,
              size: 18,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.red.shade500,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _sendVerificationCode() async {
    if (phoneController.text.isEmpty) {
      _showErrorSnackBar("Please enter phone number");
      return;
    }

    if (!isPhoneValid) {
      _showErrorSnackBar("Please enter a valid phone number");
      return;
    }

    setState(() => isLoading = true);
    HapticFeedback.mediumImpact();

    try {
      String phoneNumber = phoneController.text.trim();
      String fullPhoneNumber = "${selectedCountry['code']}$phoneNumber";
      print('📞 Checking phone availability for: $fullPhoneNumber'); // ← 加这个

      bool isAvailable = await _checkPhoneAvailability(fullPhoneNumber);
      print('📞 Phone available: $isAvailable'); // ← 加这个
      if (isAvailable) {
        print('📞 Proceeding to Firebase verification...'); // ← 加这个

        UserRegistrationData updatedRegistrationData =
            widget.registrationData.copyWith(
          phoneNumber: fullPhoneNumber,
        );

        print(
            "🔍 Phone registration data: ${updatedRegistrationData.toString()}");

        final ap = Provider.of<AuthProvider>(context, listen: false);

        try {
          ap.signInWithPhone(
            context,
            fullPhoneNumber,
            registrationData: updatedRegistrationData,
          );
        } catch (phoneAuthError) {
          print("Phone auth error: $phoneAuthError");
          _showErrorSnackBar(
              "Phone verification failed: ${phoneAuthError.toString()}");
        }
      }
    } catch (e) {
      _showErrorSnackBar("Error: $e");
    } finally {
      setState(() => isLoading = false);
    }
  }

  void _showCountryPicker() {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: AppColors.getSurfaceColor(context),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.grey.withOpacity(0.3),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 20),
            Text('Select Country',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: AppColors.getTextPrimaryColor(context),
                )),
            const SizedBox(height: 20),
            ..._kCountries.map((c) {
              final isSelected = c['code'] == selectedCountry['code'] &&
                  c['name'] == selectedCountry['name'];
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: ClipOval(
                  child: Image.asset(c['flag']!,
                      width: 36, height: 36, fit: BoxFit.cover),
                ),
                title: Text(c['name']!,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.getTextPrimaryColor(context),
                    )),
                subtitle: Text(c['code']!,
                    style: TextStyle(
                        color: AppColors.getTextSecondaryColor(context))),
                trailing: isSelected
                    ? Icon(CupertinoIcons.checkmark_circle_fill,
                        color: AppColors.primaryPink)
                    : null,
                onTap: () {
                  setState(
                      () => selectedCountry = Map<String, dynamic>.from(c));
                  HapticFeedback.selectionClick();
                  Navigator.pop(ctx);
                },
              );
            }).toList(),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _buildAnimatedAppBar(),
      body: Container(
        decoration: BoxDecoration(
          gradient: AppColors.getBackgroundGradient(context),
        ),
        child: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: Padding(
              padding: const EdgeInsets.all(30),
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      // ← 加这个

                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(height: 20),
                          _buildAnimatedPhoneIcon(),
                          const SizedBox(height: 20),
                          _buildAnimatedTitle(),
                          const SizedBox(height: 10),
                          _buildAnimatedSubtitle(),
                          const SizedBox(height: 30),
                          _buildAnimatedPhoneInput(),
                        ],
                      ),
                    ),
                  ),
                  _buildAnimatedButton(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  AppBar _buildAnimatedAppBar() {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      leading: Padding(
        padding: const EdgeInsets.all(8),
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.getSurfaceColor(context),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  HapticFeedback.lightImpact();
                  Navigator.pop(context);
                },
                child: Center(
                  child: Icon(
                    CupertinoIcons.back,
                    color: AppColors.primaryPink,
                    size: 20,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedPhoneIcon() {
    return SlideTransition(
      position: _slideDownAnimation,
      child: ScaleTransition(
        scale: _bounceAnimation,
        child: AnimatedBuilder(
          animation: _floatAnimation,
          builder: (context, child) {
            return Transform.translate(
              offset: Offset(0, -_floatAnimation.value),
              child: Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  gradient: AppColors.primaryPinkGradient,
                  borderRadius: BorderRadius.circular(25),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryPink.withOpacity(0.3),
                      blurRadius: 20 + _floatAnimation.value,
                      offset: Offset(0, 10 + _floatAnimation.value / 2),
                      spreadRadius: 0,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.phone_outlined,
                  size: 50,
                  color: Colors.white,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildAnimatedTitle() {
    return SlideTransition(
      position: _slideUpAnimation,
      child: AnimatedBuilder(
        animation: _shakeAnimation,
        builder: (context, child) {
          return Transform.translate(
            offset: Offset(
                _shakeAnimation.value * 10 * (1 - _shakeAnimation.value), 0),
            child: Text(
              "Verify Phone Number",
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w900,
                color: AppColors.getTextPrimaryColor(context),
                letterSpacing: -0.5,
              ),
              textAlign: TextAlign.center,
            ),
          );
        },
      ),
    );
  }

  Widget _buildAnimatedSubtitle() {
    return SlideTransition(
      position: _slideUpAnimation,
      child: Text(
        "We'll send you a verification code via SMS",
        style: TextStyle(
          fontSize: 16,
          color: AppColors.getTextSecondaryColor(context),
          height: 1.5,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildAnimatedPhoneInput() {
    return SlideTransition(
      position: _slideUpAnimation,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: isPhoneValid
                  ? AppColors.primaryPink.withOpacity(0.15)
                  : Colors.black.withOpacity(0.05),
              blurRadius: 20,
              offset: const Offset(0, 8),
              spreadRadius: 0,
            ),
          ],
        ),
        child: TextFormField(
          controller: phoneController,
          focusNode: phoneFocusNode,
          keyboardType: TextInputType.phone,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.getTextPrimaryColor(context),
          ),
          decoration: InputDecoration(
            hintText: "Enter phone number",
            hintStyle: TextStyle(
              color: AppColors.getTextSecondaryColor(context).withOpacity(0.5),
            ),
            prefixIcon: InkWell(
              onTap: _showCountryPicker,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                bottomLeft: Radius.circular(20),
              ),
              child: Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(
                      color: AppColors.getTextSecondaryColor(context)
                          .withOpacity(0.2),
                      width: 1,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipOval(
                      child: Image.asset(
                        selectedCountry['flag']!,
                        width: 24,
                        height: 24,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      selectedCountry['code']!,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryPink,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppColors.primaryPink,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
            suffixIcon: phoneController.text.isNotEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Icon(
                        key: ValueKey(isPhoneValid),
                        isPhoneValid
                            ? CupertinoIcons.checkmark_circle_fill
                            : Icons.error_outline,
                        color: isPhoneValid ? Colors.green : Colors.red,
                        size: 20,
                      ),
                    ),
                  )
                : null,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide(
                color: AppColors.primaryPink,
                width: 2,
              ),
            ),
            filled: true,
            fillColor: AppColors.getSurfaceColor(context),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 20,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedButton() {
    return SlideTransition(
      position: _slideUpAnimation,
      child: AnimatedBuilder(
        animation: _pulseAnimation,
        builder: (context, child) {
          return Transform.scale(
            scale: (isPhoneValid && !isLoading) ? _pulseAnimation.value : 1.0,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: double.infinity,
              height: 55,
              decoration: BoxDecoration(
                gradient: (isPhoneValid && !isLoading)
                    ? AppColors.primaryPinkGradient
                    : LinearGradient(
                        colors: [
                          Colors.grey.shade400,
                          Colors.grey.shade500,
                        ],
                      ),
                borderRadius: BorderRadius.circular(30),
                boxShadow: (isPhoneValid && !isLoading)
                    ? [
                        BoxShadow(
                          color: AppColors.primaryPink.withOpacity(0.4),
                          blurRadius: 15 + (_pulseAnimation.value - 1) * 10,
                          offset: const Offset(0, 8),
                          spreadRadius: (_pulseAnimation.value - 1) * 3,
                        ),
                      ]
                    : [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(30),
                  onTap: (isPhoneValid && !isLoading)
                      ? _sendVerificationCode
                      : null,
                  child: Center(
                    child: isLoading
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        : const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.sms_outlined,
                                color: Colors.white,
                                size: 20,
                              ),
                              SizedBox(width: 12),
                              Text(
                                "Send Verification Code",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    phoneController.dispose();
    phoneFocusNode.dispose();
    _fadeController.dispose();
    _slideController.dispose();
    _bounceController.dispose();
    _pulseController.dispose();
    _floatController.dispose();
    _shakeController.dispose();
    super.dispose();
  }
}
