import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/models/user_registration_data.dart';
import 'package:fyptest1/screens/auth/phone_register_screen.dart';

class EmailVerifiedScreen extends StatefulWidget {
  final UserRegistrationData registrationData;

  const EmailVerifiedScreen({
    super.key,
    required this.registrationData,
  });

  @override
  State<EmailVerifiedScreen> createState() => _EmailVerifiedScreenState();
}

class _EmailVerifiedScreenState extends State<EmailVerifiedScreen>
    with TickerProviderStateMixin {
  
  // Animation Controllers
  late AnimationController _scaleController;
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late AnimationController _bounceController;
  late AnimationController _pulseController;
  late AnimationController _glowController;
  
  // Animations
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideUpAnimation;
  late Animation<Offset> _slideDownAnimation;
  late Animation<double> _bounceAnimation;
  late Animation<double> _pulseAnimation;
  late Animation<double> _glowAnimation;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _startAnimationSequence();
  }

  void _initAnimations() {
    // Scale animation for check mark
    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    // Fade animation for overall content
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    // Slide animation for text elements
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    // Bounce animation for success elements
    _bounceController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );

    // Pulse animation for button
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    );

    // Glow animation for the check mark
    _glowController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _scaleController,
      curve: Curves.elasticOut,
    ));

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
      curve: Curves.bounceOut,
    ));

    _pulseAnimation = Tween<double>(
      begin: 1.0,
      end: 1.05,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    ));

    _glowAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _glowController,
      curve: Curves.easeInOut,
    ));
  }

  void _startAnimationSequence() {
    // Start the animation sequence
    _fadeController.forward();
    
    // Delay for check mark scale animation
    Future.delayed(const Duration(milliseconds: 300), () {
      _scaleController.forward();
    });
    
    // Delay for slide animations
    Future.delayed(const Duration(milliseconds: 800), () {
      _slideController.forward();
    });
    
    // Delay for bounce animation
    Future.delayed(const Duration(milliseconds: 1000), () {
      _bounceController.forward();
    });
    
    // Start glow animation
    Future.delayed(const Duration(milliseconds: 500), () {
      _glowController.repeat(reverse: true);
    });
    
    // Start pulse animation for button
    Future.delayed(const Duration(milliseconds: 1500), () {
      _pulseController.repeat(reverse: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF1B4332), // Dark green at top
              Color(0xFF2D5016), // Darker green
              Color(0xFF081C15), // Very dark green at bottom
            ],
          ),
        ),
        child: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: Padding(
              padding: const EdgeInsets.all(40),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  const SizedBox(height: 50),
                  
                  // Animated 3D Check Mark Icon with glow effect
                  _buildAnimatedCheckMark(),

                  const SizedBox(height: 20),
                  
                  // Animated EMAIL CONFIRMED text
                  _buildAnimatedTitle(),
                  
                  const SizedBox(height: 30),
                  
                  // Animated Subtitle
                  _buildAnimatedSubtitle(),
                  
                  const SizedBox(height: 15),
                  
                  // Animated Continue button
                  _buildAnimatedButton(),
                  
                  const Spacer(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedCheckMark() {
    return ScaleTransition(
      scale: _scaleAnimation,
      child: AnimatedBuilder(
        animation: _glowAnimation,
        builder: (context, child) {
          return Container(
            child: Image.asset(
              'assets/correct.png',
              width: 370,
              height: 370,
            ),
          );
        },
      ),
    );
  }

  Widget _buildAnimatedTitle() {
    return SlideTransition(
      position: _slideDownAnimation,
      child: ScaleTransition(
        scale: _bounceAnimation,
        child: AnimatedBuilder(
          animation: _glowAnimation,
          builder: (context, child) {
            return Text(
              "EMAIL CONFIRMED",
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w900,
                color: const Color(0xFFA8FF60),
                letterSpacing: 3,
                shadows: [
                  const Shadow(
                    offset: Offset(2, 2),
                    blurRadius: 4,
                    color: Color(0xFF081C15),
                  ),
                  Shadow(
                    offset: const Offset(0, 0),
                    blurRadius: 10 + (_glowAnimation.value * 5),
                    color: const Color(0xFFA8FF60).withOpacity(_glowAnimation.value * 0.5),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
            );
          },
        ),
      ),
    );
  }

  Widget _buildAnimatedSubtitle() {
    return SlideTransition(
      position: _slideUpAnimation,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: const Text(
          "Now you can continue opening your account.",
          style: TextStyle(
            fontSize: 13,
            color: Colors.white,
            height: 1.5,
            fontWeight: FontWeight.w800,
          ),
          textAlign: TextAlign.center,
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
            scale: _pulseAnimation.value,
            child: Container(
              width: double.infinity,
              height: 60,
              decoration: BoxDecoration(
                color: const Color(0xFFA8FF60),
                borderRadius: BorderRadius.circular(30),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFA8FF60).withOpacity(0.3),
                    blurRadius: 15 + (_pulseAnimation.value - 1) * 20,
                    offset: const Offset(0, 8),
                    spreadRadius: (_pulseAnimation.value - 1) * 5,
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(30),
                  onTap: () => _continueToNextStep(context),
                  child: const Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.arrow_forward_rounded,
                          color: Color(0xFF081C15),
                          size: 24,
                        ),
                        SizedBox(width: 8),
                        Text(
                          "Continue",
                          style: TextStyle(
                            color: Color(0xFF081C15),
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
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

  void _continueToNextStep(BuildContext context) {
    HapticFeedback.mediumImpact();
    
    // Add a nice transition animation
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => PhoneRegisterScreen(
          registrationData: widget.registrationData,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(1.0, 0.0);
          const end = Offset.zero;
          const curve = Curves.easeInOut;

          var tween = Tween(begin: begin, end: end).chain(
            CurveTween(curve: curve),
          );

          return SlideTransition(
            position: animation.drive(tween),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 500),
      ),
    );
  }

  @override
  void dispose() {
    _scaleController.dispose();
    _fadeController.dispose();
    _slideController.dispose();
    _bounceController.dispose();
    _pulseController.dispose();
    _glowController.dispose();
    super.dispose();
  }
}