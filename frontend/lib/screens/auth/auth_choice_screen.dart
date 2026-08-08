import 'package:flutter/material.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/screens/auth/email_register_screen.dart';
import 'package:fyptest1/screens/auth/login_screen.dart';

class AuthChoiceScreen extends StatefulWidget {
  const AuthChoiceScreen({super.key});

  @override
  State<AuthChoiceScreen> createState() => _AuthChoiceScreenState();
}

class _AuthChoiceScreenState extends State<AuthChoiceScreen>
    with TickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
    ));

    _scaleAnimation = Tween<double>(
      begin: 0.8,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: const Interval(0.2, 0.8, curve: Curves.elasticOut),
    ));

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.5),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: const Interval(0.4, 1.0, curve: Curves.easeOutCubic),
    ));

    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: AppColors.getBackgroundGradient(context),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              children: [
                const Spacer(flex: 2),

                FadeTransition(
                  opacity: _fadeAnimation,
                  child: ScaleTransition(
                    scale: _scaleAnimation,
                    child: _build3DWalletIllustration(),
                  ),
                ),
                
                const SizedBox(height: 60),

                FadeTransition(
                  opacity: _fadeAnimation,
                  child: _buildTitleSection(),
                ),

                const Spacer(flex: 3),

                SlideTransition(
                  position: _slideAnimation,
                  child: _buildButtonSection(),
                ),

                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _build3DWalletIllustration() {
    return Container(
      width: 380,
      height: 380,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 300,
            height: 300,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  AppColors.primaryPink.withOpacity(0.15),
                  AppColors.lightPink.withOpacity(0.05),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.7, 1.0],
              ),
            ),
          ),
          
          Container(
            width: 400,
            height: 400,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
            ),
            child: ClipOval(
              child: Stack(
                children: [
                  Container(
                    width: 400,
                    height: 400,
                    child: Image.asset(
                      'assets/123.png',
                      width: 400,
                      height: 400,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 30,
                    left: 30,
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),


        ],
      ),
    );
  }

  Widget _buildTitleSection() {
    return Column(
      children: [
        Text(
          "ONE ACCOUNT FOR",
          style: TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w900,
            color: AppColors.getTextPrimaryColor(context),
            letterSpacing: 1.2,
          ),
          textAlign: TextAlign.center,
        ),
        Text(
          "ALL THE MONEY IN",
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: AppColors.getTextPrimaryColor(context),
            letterSpacing: 1.2,
          ),
          textAlign: TextAlign.center,
        ),
        Text(
          "THE WORLD",
          style: TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.w900,
            color: AppColors.primaryPink,
            letterSpacing: 1.2,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildButtonSection() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildStyledButton(
                text: "Log in",
                isPrimary: true,
                onTap: () => _navigateToScreen(LoginScreen()),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildStyledButton(
                text: "Register",
                isPrimary: true,
                onTap: () => _navigateToScreen(EmailRegisterScreen()),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStyledButton({
    required String text,
    required bool isPrimary,
    required VoidCallback onTap,
  }) {
    return Container(
      height: 56,
      decoration: BoxDecoration(
        gradient: isPrimary
            ? LinearGradient(
                colors: [AppColors.lightPink, AppColors.primaryPink],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        color: isPrimary ? null : AppColors.getSurfaceColor(context),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: isPrimary 
                ? AppColors.primaryPink.withOpacity(0.3)
                : AppColors.getShadowColor(context).withOpacity(0.1),
            blurRadius: isPrimary ? 15 : 8,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: onTap,
          child: Center(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: isPrimary 
                    ? Colors.white 
                    : AppColors.getTextPrimaryColor(context),
              ),
            ),
          ),
        ),
      ),
    );
  }


  void _navigateToScreen(Widget screen) {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => screen,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(1.0, 0.0),
              end: Offset.zero,
            ).animate(CurvedAnimation(
              parent: animation,
              curve: Curves.easeInOutCubic,
            )),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }
}