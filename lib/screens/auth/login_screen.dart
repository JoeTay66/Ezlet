import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/screens/auth/email_register_screen.dart';
import 'package:fyptest1/screens/reset_password_screen.dart';
import 'package:fyptest1/services/auth_service.dart';
import 'package:fyptest1/views/widget_tree.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final FocusNode emailFocusNode = FocusNode();
  final FocusNode passwordFocusNode = FocusNode();

  bool isPasswordVisible = false;
  bool isLoading = false;
  bool isEmailValid = false;
  bool isPasswordValid = false;

  // Animation Controllers
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late AnimationController _logoController;
  late AnimationController _buttonController;
  late AnimationController _fieldController;
  late AnimationController _neonController;

  // Animations
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideUpAnimation;
  late Animation<Offset> _slideDownAnimation;
  late Animation<double> _logoScaleAnimation;
  late Animation<double> _logoRotateAnimation;
  late Animation<double> _buttonScaleAnimation;
  late Animation<double> _neonAnimation;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _startAnimations();
    _setupListeners();
  }

  void _initAnimations() {
    _neonController = AnimationController(
      duration: const Duration(milliseconds: 2500),
      vsync: this,
    );

    _neonAnimation = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(parent: _neonController, curve: Curves.easeInOut),
    );

    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );

    // 滑入动画
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    // Logo动画
    _logoController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    // 按钮动画
    _buttonController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    // 输入框动画
    _fieldController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeOutCubic),
    );

    _slideUpAnimation =
        Tween<Offset>(begin: const Offset(0, 0.5), end: Offset.zero).animate(
          CurvedAnimation(parent: _slideController, curve: Curves.easeOutCubic),
        );

    _slideDownAnimation =
        Tween<Offset>(begin: const Offset(0, -0.3), end: Offset.zero).animate(
          CurvedAnimation(parent: _slideController, curve: Curves.easeOutCubic),
        );

    _logoScaleAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _logoController, curve: Curves.elasticOut),
    );

    _logoRotateAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _logoController, curve: Curves.easeOutCubic),
    );

    _buttonScaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _buttonController, curve: Curves.easeInOut),
    );
  }

  void _startAnimations() {
    _neonController.repeat(reverse: true);

    _fadeController.forward();

    Future.delayed(const Duration(milliseconds: 200), () {
      _slideController.forward();
    });

    Future.delayed(const Duration(milliseconds: 400), () {
      _logoController.forward();
    });
  }

  void _setupListeners() {
    emailController.addListener(_validateForm);
    passwordController.addListener(_validateForm);

    emailFocusNode.addListener(() {
      if (emailFocusNode.hasFocus) {
        HapticFeedback.lightImpact();
      }
    });

    passwordFocusNode.addListener(() {
      if (passwordFocusNode.hasFocus) {
        HapticFeedback.lightImpact();
      }
    });
  }

  void _validateForm() {
    final emailValid = _isValidEmail(emailController.text);
    final passwordValid = passwordController.text.length >= 6;

    setState(() {
      isEmailValid = emailValid;
      isPasswordValid = passwordValid;
    });

    if (emailValid && passwordValid) {
      _fieldController.forward();
    } else {
      _fieldController.reverse();
    }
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
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 10),
                        _buildLogo(),
                        const SizedBox(height: 30),
                        _buildWelcomeSection(),
                        const SizedBox(height: 35),
                        _buildEmailField(),
                        const SizedBox(height: 25),
                        _buildPasswordField(),
                        const SizedBox(height: 10),
                        _buildForgotPassword(),
                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                ),
                _buildLoginButton(),
                const SizedBox(height: 25),
                _buildRegisterSection(),
              ],
            ),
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
    );
  }

  Widget _buildLogo() {
  return FadeTransition(
    opacity: _fadeAnimation,
    child: SlideTransition(
      position: _slideDownAnimation,
      child: AnimatedBuilder(
        animation: _logoController,
        builder: (context, child) {
          return Transform.scale(
            scale: _logoScaleAnimation.value,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildAnimatedLetter('E', 0),
                _buildAnimatedLetter('Z', 1),
                _buildAnimatedLetter('L', 2),
                _buildAnimatedLetter('E', 3),
                _buildAnimatedLetter('T', 4),
              ],
            ),
          );
        },
      ),
    ),
  );
}

Widget _buildAnimatedLetter(String letter, int index) {
  final delay = index * 0.1;
  final animationValue = _logoController.value;
  
  final letterProgress = ((animationValue - delay) / (1.0 - delay)).clamp(0.0, 1.0);
  
  return AnimatedBuilder(
    animation: _neonController,
    builder: (context, child) {
      final floatOffset = math.sin((_neonController.value + delay) * 2 * math.pi) * 5;
      
      return Transform.translate(
        offset: Offset(0, floatOffset),
        child: Transform.scale(
          scale: letterProgress,
          child: Transform.rotate(
            angle: (1 - letterProgress) * 0.5,
            child: Opacity(
              opacity: letterProgress,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                child: Text(
                  letter,
                  style: TextStyle(
                    fontSize: 70,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primaryPink,
                    letterSpacing: -1.0,
                    shadows: [
                      Shadow(
                        color: AppColors.primaryPink.withOpacity(
                          _neonAnimation.value * 0.3,
                        ),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
  Widget _buildWelcomeSection() {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideUpAnimation,
        child: Column(
          children: [
            Text(
              "Welcome Back",
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w900,
                color: AppColors.getTextPrimaryColor(context),
                letterSpacing: -1.0,
              ),
            ),
            const SizedBox(height: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.getSurfaceColor(context).withOpacity(0.8),
                borderRadius: BorderRadius.circular(25),
                border: Border.all(
                  color: AppColors.primaryPink.withOpacity(
                    _neonAnimation.value * 0.4,
                  ),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryPink.withOpacity(
                      _neonAnimation.value * 0.2,
                    ),
                    blurRadius: 15,
                  ),
                ],
              ),
              child: Text(
                'Smart • Secure • Simple',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryPink,
                  letterSpacing: 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmailField() {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideUpAnimation,
        child: Container(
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
            textInputAction: TextInputAction.next,
            onFieldSubmitted: (_) => passwordFocusNode.requestFocus(),
            style: TextStyle(
              fontSize: 16,
              color: AppColors.getTextPrimaryColor(context),
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              labelText: "Email Address",
              hintText: "Enter your email",
              hintStyle: TextStyle(
                color: AppColors.getTextSecondaryColor(
                  context,
                ).withOpacity(0.5),
              ),
              prefixIcon: Padding(
                padding: const EdgeInsets.all(16),
                child: Icon(
                  Icons.email_outlined,
                  color: emailFocusNode.hasFocus
                      ? AppColors.primaryPink
                      : AppColors.getTextSecondaryColor(
                          context,
                        ).withOpacity(0.5),
                  size: 20,
                ),
              ),
              suffixIcon: emailController.text.isNotEmpty
                  ? Icon(
                      isEmailValid ? CupertinoIcons.checkmark_circle_fill : Icons.error_outline,
                      color: isEmailValid ? Colors.green : Colors.red,
                      size: 20,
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
                borderSide: BorderSide(color: AppColors.primaryPink, width: 2),
              ),
              labelStyle: TextStyle(
                color: emailFocusNode.hasFocus
                    ? AppColors.primaryPink
                    : AppColors.getTextSecondaryColor(context),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 20,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPasswordField() {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideUpAnimation,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: isPasswordValid
                    ? AppColors.primaryPink.withOpacity(0.15)
                    : Colors.black.withOpacity(0.05),
                blurRadius: 20,
                offset: const Offset(0, 8),
                spreadRadius: 0,
              ),
            ],
          ),
          child: TextFormField(
            controller: passwordController,
            focusNode: passwordFocusNode,
            obscureText: !isPasswordVisible,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _login(),
            style: TextStyle(
              fontSize: 16,
              color: AppColors.getTextPrimaryColor(context),
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              labelText: "Password",
              hintText: "Enter your password",
              hintStyle: TextStyle(
                color: AppColors.getTextSecondaryColor(
                  context,
                ).withOpacity(0.5),
              ),
              prefixIcon: Padding(
                padding: const EdgeInsets.all(16),
                child: Icon(
                  CupertinoIcons.lock,
                  color: passwordFocusNode.hasFocus
                      ? AppColors.primaryPink
                      : AppColors.getTextSecondaryColor(
                          context,
                        ).withOpacity(0.5),
                  size: 20,
                ),
              ),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (passwordController.text.isNotEmpty)
                    Icon(
                      isPasswordValid
                          ? CupertinoIcons.checkmark_circle_fill
                          : Icons.error_outline,
                      color: isPasswordValid ? Colors.green : Colors.red,
                      size: 20,
                    ),
                  IconButton(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      setState(() {
                        isPasswordVisible = !isPasswordVisible;
                      });
                    },
                    icon: Icon(
                      isPasswordVisible
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                      color: AppColors.getTextSecondaryColor(context),
                      size: 20,
                    ),
                  ),
                ],
              ),
              filled: true,
              fillColor: AppColors.getSurfaceColor(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide(color: AppColors.primaryPink, width: 2),
              ),
              labelStyle: TextStyle(
                color: passwordFocusNode.hasFocus
                    ? AppColors.primaryPink
                    : AppColors.getTextSecondaryColor(context),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 20,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForgotPassword() {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideUpAnimation,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: () {
                HapticFeedback.lightImpact();
                _showForgotPasswordDialog();
              },
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                "Forgot Password?",
                style: TextStyle(
                  color: AppColors.primaryPink,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoginButton() {
    final canLogin = isEmailValid && isPasswordValid && !isLoading;

    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideUpAnimation,
        child: AnimatedBuilder(
          animation: Listenable.merge([_buttonController, _fieldController]),
          builder: (context, child) {
            return Transform.scale(
              scale: _buttonScaleAnimation.value,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: double.infinity,
                height: 60,
                decoration: BoxDecoration(
                  gradient: canLogin
                      ? AppColors.primaryPinkGradient
                      : LinearGradient(
                          colors: [Colors.grey.shade400, Colors.grey.shade500],
                        ),
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: canLogin
                      ? [
                          BoxShadow(
                            color: AppColors.primaryPink.withOpacity(0.4),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                          BoxShadow(
                            color: AppColors.primaryPink.withOpacity(0.2),
                            blurRadius: 40,
                            offset: const Offset(0, 16),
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
                    onTap: canLogin
                        ? () {
                            _buttonController.forward().then((_) {
                              _buttonController.reverse();
                            });
                            _login();
                          }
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
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.login_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                const Text(
                                  "Sign in to EZlet",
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
      ),
    );
  }

  Widget _buildRegisterSection() {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideUpAnimation,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              "Don't have an account? ",
              style: TextStyle(
                color: AppColors.getTextSecondaryColor(context),
                fontSize: 15,
              ),
            ),
            GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                Navigator.pushReplacement(
                  context,
                  PageRouteBuilder(
                    pageBuilder: (context, animation, secondaryAnimation) =>
                        const EmailRegisterScreen(),
                    transitionsBuilder:
                        (context, animation, secondaryAnimation, child) {
                          return SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(1.0, 0.0),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          );
                        },
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  "Sign Up",
                  style: TextStyle(
                    color: AppColors.primaryPink,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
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

  void _login() async {
    if (!isEmailValid || !isPasswordValid) {
      HapticFeedback.heavyImpact();
      _showError("Please fill in all fields correctly");
      return;
    }

    setState(() => isLoading = true);
    HapticFeedback.mediumImpact();

    // 取消焦点
    emailFocusNode.unfocus();
    passwordFocusNode.unfocus();

    try {
      print("Attempting login with email: ${emailController.text.trim()}");

      final result = await AuthService.login(
        usernameOrEmail: emailController.text.trim(),
        password: passwordController.text,
      );

      print("Login result: ${result.success}, Message: ${result.message}");

      if (result.success && result.user != null) {
        HapticFeedback.heavyImpact();
        _showSuccess("Login successful! Welcome ${result.user!.username}");

        await Future.delayed(const Duration(seconds: 1));
        Navigator.pushAndRemoveUntil(
          context,
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) =>
                const WidgetTree(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return FadeTransition(opacity: animation, child: child);
                },
          ),
          (route) => false,
        );
      } else {
        HapticFeedback.heavyImpact();
        _showError(result.message);
      }
    } catch (e) {
      print("Login error: $e");
      HapticFeedback.heavyImpact();
      _showError("Login failed: $e");
    } finally {
      setState(() => isLoading = false);
    }
  }

  void _showError(String message) {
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

  void _showSuccess(String message) {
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

  void _showForgotPasswordDialog() {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            const ResetPasswordScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.0, 1.0),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    emailFocusNode.dispose();
    passwordFocusNode.dispose();
    _fadeController.dispose();
    _slideController.dispose();
    _logoController.dispose();
    _buttonController.dispose();
    _neonController.dispose();
    _fieldController.dispose();
    super.dispose();
  }
}
