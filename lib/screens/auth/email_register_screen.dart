import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/models/user_registration_data.dart';
import 'package:fyptest1/screens/auth/email_verify_screen.dart';
import 'package:fyptest1/screens/auth/email_sent_screen.dart'; // 新增导入
import 'dart:async';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/api_service.dart';

class EmailRegisterScreen extends StatefulWidget {
  const EmailRegisterScreen({super.key});

  @override
  State<EmailRegisterScreen> createState() => _EmailRegisterScreenState();
}

class _EmailRegisterScreenState extends State<EmailRegisterScreen>
    with TickerProviderStateMixin {
  final TextEditingController emailController = TextEditingController();
  final FocusNode emailFocusNode = FocusNode();

  bool isLoading = false;
  bool showEmailSentScreen = false;
  bool isEmailValid = false;
  Timer? verificationCheckTimer;

  // Animation Controllers
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late AnimationController _transitionController;

  // Animations
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideUpAnimation;
  late Animation<Offset> _slideDownAnimation;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _startAnimations();
    _setupListeners();
  }

  void _initAnimations() {
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    _slideController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _transitionController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _fadeController, curve: Curves.easeOut));

    _slideUpAnimation =
        Tween<Offset>(begin: const Offset(0, 0.5), end: Offset.zero).animate(
      CurvedAnimation(parent: _slideController, curve: Curves.easeOutCubic),
    );

    _slideDownAnimation =
        Tween<Offset>(begin: const Offset(0, -0.3), end: Offset.zero).animate(
      CurvedAnimation(parent: _slideController, curve: Curves.easeOutCubic),
    );
  }

  void _startAnimations() {
    _fadeController.forward();

    Future.delayed(const Duration(milliseconds: 200), () {
      _slideController.forward();
    });
  }

  void _setupListeners() {
    emailController.addListener(_validateEmail);
    emailFocusNode.addListener(() {
      if (emailFocusNode.hasFocus) {
        HapticFeedback.lightImpact();
      }
    });
  }

  void _validateEmail() {
    final emailValid = _isValidEmail(emailController.text);
    setState(() {
      isEmailValid = emailValid;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: _buildAppBar(),
      body: Container(
        decoration: BoxDecoration(
          gradient: AppColors.getBackgroundGradient(context),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(30),
            child: showEmailSentScreen
                ? EmailSentScreen(
                    email: emailController.text.trim(),
                    onBack: _onBackFromEmailSent,
                    transitionController: _transitionController,
                  )
                : _buildEmailInputScreen(),
          ),
        ),
      ),
    );
  }

  AppBar _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      leading: Padding(
        padding: const EdgeInsets.all(8),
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
                if (showEmailSentScreen) {
                  _onBackFromEmailSent();
                } else {
                  Navigator.pop(context);
                }
              },
              child: Center(
                child: Icon(
                  showEmailSentScreen
                      ? CupertinoIcons.xmark
                      : CupertinoIcons.back,
                  color: AppColors.primaryPink,
                  size: 20,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _onBackFromEmailSent() {
    setState(() {
      showEmailSentScreen = false;
    });
    verificationCheckTimer?.cancel();
  }

  Widget _buildEmailInputScreen() {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                const SizedBox(height: 20),

                // Static Email Image
                FadeTransition(
                  opacity: _fadeAnimation,
                  child: SlideTransition(
                    position: _slideDownAnimation,
                    child: Image.asset(
                      'assets/email.png',
                      width: 220,
                      height: 220,
                    ),
                  ),
                ),

                const SizedBox(height: 30),

                // Title
                FadeTransition(
                  opacity: _fadeAnimation,
                  child: SlideTransition(
                    position: _slideUpAnimation,
                    child: Text(
                      "Enter your email address",
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: AppColors.getTextPrimaryColor(context),
                        letterSpacing: -0.5,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),

                const SizedBox(height: 30),

                // Email input field
                FadeTransition(
                  opacity: _fadeAnimation,
                  child: SlideTransition(
                    position: _slideUpAnimation,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: isEmailValid
                                ? AppColors.primaryPink.withOpacity(0.15)
                                : Colors.black.withOpacity(0.05),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                            spreadRadius: 0,
                          ),
                        ],
                      ),
                      child: TextFormField(
                        controller: emailController,
                        focusNode: emailFocusNode,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _continueWithEmail(),
                        style: TextStyle(
                          fontSize: 16,
                          color: AppColors.getTextPrimaryColor(context),
                          fontWeight: FontWeight.w500,
                        ),
                        decoration: InputDecoration(
                          hintText: "Enter your email address",
                          hintStyle: TextStyle(
                            color: AppColors.getTextSecondaryColor(
                              context,
                            ).withOpacity(0.5),
                          ),
                          prefixIcon: Padding(
                            padding: const EdgeInsets.all(16),
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 200),
                              child: Icon(
                                Icons.email_outlined,
                                key: ValueKey(emailFocusNode.hasFocus),
                                color: emailFocusNode.hasFocus
                                    ? AppColors.primaryPink
                                    : AppColors.getTextSecondaryColor(
                                        context,
                                      ).withOpacity(0.5),
                                size: 20,
                              ),
                            ),
                          ),
                          suffixIcon: emailController.text.isNotEmpty
                              ? Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 200),
                                    child: Icon(
                                      key: ValueKey(isEmailValid),
                                      isEmailValid
                                          ? CupertinoIcons.checkmark_circle_fill
                                          : Icons.error_outline,
                                      color: isEmailValid
                                          ? Colors.green
                                          : Colors.red,
                                      size: 20,
                                    ),
                                  ),
                                )
                              : null,
                          filled: true,
                          fillColor: AppColors.getSurfaceColor(context),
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
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 20,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Continue button
        FadeTransition(
          opacity: _fadeAnimation,
          child: SlideTransition(
            position: _slideUpAnimation,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: double.infinity,
              height: 60,
              decoration: BoxDecoration(
                gradient: (isEmailValid && !isLoading)
                    ? AppColors.primaryPinkGradient
                    : LinearGradient(
                        colors: [
                          Colors.grey.shade400,
                          Colors.grey.shade500,
                        ],
                      ),
                borderRadius: BorderRadius.circular(30),
                boxShadow: (isEmailValid && !isLoading)
                    ? [
                        BoxShadow(
                          color: AppColors.primaryPink.withOpacity(0.4),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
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
                  onTap:
                      (isEmailValid && !isLoading) ? _continueWithEmail : null,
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
                                CupertinoIcons.paperplane,
                                color: Colors.white,
                                size: 20,
                              ),
                              SizedBox(width: 12),
                              Text(
                                "Send Verification",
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
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  void _continueWithEmail() async {
    if (!isEmailValid) {
      HapticFeedback.heavyImpact();
      _showErrorSnackBar("Please enter a valid email address");
      return;
    }

    setState(() => isLoading = true);
    HapticFeedback.mediumImpact();

    emailFocusNode.unfocus();

    try {
      final response = await ApiService.sendVerificationEmail(
        email: emailController.text.trim(),
      );

      if (!mounted) return;

      // Start transition animation
      _transitionController.reset();
      _transitionController.forward();

      setState(() {
        showEmailSentScreen = true;
        isLoading = false;
      });

      _startVerificationCheck();

      _showSuccessSnackBar(
        "Verification email sent to ${emailController.text.trim()}",
      );
    } catch (e) {
      if (!mounted) return;
      _showErrorSnackBar("Error: $e");
      setState(() => isLoading = false);
    }
  }

  void _startVerificationCheck() {
    verificationCheckTimer?.cancel();
    verificationCheckTimer = Timer.periodic(const Duration(seconds: 3), (
      timer,
    ) async {
      try {
        final response = await ApiService.checkVerificationStatus(
          email: emailController.text.trim(),
        );

        if (response['verified'] == true) {
          timer.cancel();
          final UserRegistrationData registrationData = UserRegistrationData(
            email: emailController.text.trim(),
            isEmailVerified: true,
          );

          Navigator.pushReplacement(
            context,
            PageRouteBuilder(
              pageBuilder: (context, animation, secondaryAnimation) =>
                  EmailVerifiedScreen(registrationData: registrationData),
              transitionsBuilder:
                  (context, animation, secondaryAnimation, child) {
                return FadeTransition(opacity: animation, child: child);
              },
            ),
          );
        }
      } catch (e) {
        print("Verification check error: $e");
      }
    });
  }

  bool _isValidEmail(String email) {
    final normalizedEmail = email.toLowerCase().trim();
    final emailRegex = RegExp(
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
    );
    if (!emailRegex.hasMatch(normalizedEmail)) return false;
    if (normalizedEmail.length < 5 || normalizedEmail.length > 320)
      return false;
    return true;
  }

  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(
              CupertinoIcons.checkmark_circle_fill,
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
        backgroundColor: Colors.green.shade500,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showErrorSnackBar(String message) {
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

  @override
  void dispose() {
    emailController.dispose();
    emailFocusNode.dispose();
    verificationCheckTimer?.cancel();
    _fadeController.dispose();
    _slideController.dispose();
    _transitionController.dispose();
    super.dispose();
  }
}
