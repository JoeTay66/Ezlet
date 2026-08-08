import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:fyptest1/provider/auth_provider.dart';
import 'package:fyptest1/screens/auth/auth_choice_screen.dart';
import 'package:fyptest1/services/biometric_service.dart';
import 'package:fyptest1/services/notification_service.dart';
import 'package:fyptest1/services/secure_storage_service.dart';
import 'package:fyptest1/services/auth_service.dart';
import 'package:fyptest1/services/stripe_payment_service.dart'; // Import the updated service
import 'package:fyptest1/views/widget_tree.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:provider/provider.dart';
import 'package:fyptest1/provider/auth_provider.dart' as app_auth;
import 'package:recaptcha_enterprise_flutter/recaptcha.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  await NotificationService.init();

  // UPDATED: Use the StripePaymentService for proper multi-currency initialization
  try {
    await StripePaymentService.initialize();
    print('✅ Multi-currency Stripe system initialized successfully');
    print(
        '🌍 Supported currencies: MYR, USD, SGD, JPY, HKD, THB, AUD, GBP, CAD');
  } catch (e) {
    print('❌ Stripe initialization failed: $e');
    print('💡 App will continue but payment features may be limited');
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => app_auth.AuthProvider()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: "Ezlet",
        theme: ThemeData(
          primarySwatch: Colors.pink,
          brightness: Brightness.light,
          visualDensity: VisualDensity.adaptivePlatformDensity,
        ),
        darkTheme: ThemeData(
          primarySwatch: Colors.pink,
          brightness: Brightness.dark,
          visualDensity: VisualDensity.adaptivePlatformDensity,
        ),
        themeMode: ThemeMode.system,
        home: const SplashScreen(),
        routes: {
          '/auth-choice': (context) => const AuthChoiceScreen(),
          '/dashboard': (context) => const WidgetTree(),
        },
      ),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  String _statusMessage = "Initializing...";

  @override
  void initState() {
    super.initState();

    // Initialize animations
    _animationController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    ));

    _scaleAnimation = Tween<double>(
      begin: 0.5,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.elasticOut,
    ));

    // Start animation
    _animationController.forward();

    // Check authentication status
    _checkAuthStatus();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _updateStatus(String message) {
    if (mounted) {
      setState(() {
        _statusMessage = message;
      });
    }
  }

  void _checkAuthStatus() async {
    try {
      // Wait for animation to complete
      await Future.delayed(const Duration(seconds: 2));

      if (!mounted) return;

      _updateStatus("Checking authentication...");

      // Use SecureStorageService to check user session
      final isUserLoggedIn = await SecureStorageService.isUserLoggedIn();
      final userSession = await SecureStorageService.getUserSession();

      print('SplashScreen: User logged in: $isUserLoggedIn');
      print('SplashScreen: User session: $userSession');

      await Future.delayed(const Duration(milliseconds: 500));

      if (isUserLoggedIn && userSession != null) {
        // Verify session is still valid
        _updateStatus("Verifying session...");

        final isSessionValid = await AuthService.isSessionValid();

        if (isSessionValid) {
          _updateStatus("Welcome back!");
          await Future.delayed(const Duration(milliseconds: 500));

          final appLaunchEnabled =
              await SecureStorageService.getAppLaunchBiometric() ?? false;
          final bioAvailable = await BiometricService.isAvailable();

          if (appLaunchEnabled && bioAvailable) {
            _updateStatus("Verifying identity...");

            bool verified = false;
            while (!verified) {
              if (!mounted) return;
              final result = await BiometricService.authenticate(
                reason: 'Verify your identity to access Ezlet',
              );
              if (result.success) {
                verified = true;
              } else {
                // 失败给用户一点喘息时间再重试
                _updateStatus("Authentication failed. Try again...");
                await Future.delayed(const Duration(milliseconds: 800));
                _updateStatus("Verifying identity...");
              }
            }
          }
          // ─────────────────────────────────────────────────────────

          _navigateToScreen(const WidgetTree());
        } else {
          // Session invalid, clear and go to login
          print('SplashScreen: Session invalid, clearing data');
          await SecureStorageService.clearUserSession();
          _updateStatus("Session expired");
          await Future.delayed(const Duration(milliseconds: 500));
          _navigateToScreen(const AuthChoiceScreen());
        }
      } else {
        // No login session
        _updateStatus("Please sign in");
        await Future.delayed(const Duration(milliseconds: 500));
        _navigateToScreen(const AuthChoiceScreen());
      }
    } catch (e) {
      print('SplashScreen: Error checking auth status: $e');
      _updateStatus("Error occurred");
      await Future.delayed(const Duration(seconds: 1));
      _navigateToScreen(const AuthChoiceScreen());
    }
  }

  void _navigateToScreen(Widget screen) {
    if (mounted) {
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => screen,
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
          transitionDuration: const Duration(milliseconds: 500),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: AppColors.getBackgroundGradient(context),
        ),
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // App Logo with animation
                AnimatedBuilder(
                  animation: _animationController,
                  builder: (context, child) {
                    return FadeTransition(
                      opacity: _fadeAnimation,
                      child: ScaleTransition(
                        scale: _scaleAnimation,
                        child: Container(
                          height: 150,
                          width: 150,
                          padding: const EdgeInsets.all(25),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [
                                AppColors.lightPink.withOpacity(0.3),
                                AppColors.primaryPink.withOpacity(0.1),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.getShadowColor(context),
                                blurRadius: 20,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Icon(
                            CupertinoIcons.money_dollar_circle,
                            size: 80,
                            color: AppColors.primaryPink,
                          ),
                        ),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 40),

                // App Title with fade animation
                FadeTransition(
                  opacity: _fadeAnimation,
                  child: Column(
                    children: [
                      Text(
                        "Ezlet",
                        style: TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.bold,
                          color: AppColors.getTextPrimaryColor(context),
                          letterSpacing: 2.0,
                        ),
                      ),
                      const SizedBox(height: 10),

                      Text(
                        "Multi-Currency Digital Wallet",
                        style: TextStyle(
                          fontSize: 16,
                          color: AppColors.getTextSecondaryColor(context),
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.5,
                        ),
                      ),

                      // NEW: Show supported currencies
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.primaryPink.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: AppColors.primaryPink.withOpacity(0.3),
                          ),
                        ),
                        child: Text(
                          "MYR • USD • SGD • JPY • HKD • THB • AUD • GBP • CAD",
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryPink,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 60),

                // Loading indicator with animation
                FadeTransition(
                  opacity: _fadeAnimation,
                  child: Column(
                    children: [
                      SizedBox(
                        width: 40,
                        height: 40,
                        child: CircularProgressIndicator(
                          color: AppColors.primaryPink,
                          strokeWidth: 3,
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Dynamic status message
                      Text(
                        _statusMessage,
                        style: TextStyle(
                          fontSize: 14,
                          color: AppColors.getTextSecondaryColor(context),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 80),

                // Version info with multi-currency indicator
                FadeTransition(
                  opacity: _fadeAnimation,
                  child: Column(
                    children: [
                      Text(
                        "Version 1.0.0 - Multi-Currency Edition",
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.getTextSecondaryColor(context)
                              .withOpacity(0.6),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "Powered by real-time exchange rates",
                        style: TextStyle(
                          fontSize: 10,
                          color: AppColors.getTextSecondaryColor(context)
                              .withOpacity(0.5),
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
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

class ErrorScreen extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const ErrorScreen({
    super.key,
    required this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: AppColors.getBackgroundGradient(context),
        ),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(30),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    CupertinoIcons.exclamationmark_triangle_fill,
                    size: 80,
                    color: Colors.red,
                  ),
                  const SizedBox(height: 30),
                  Text(
                    "Something went wrong",
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: AppColors.getTextPrimaryColor(context),
                    ),
                  ),
                  const SizedBox(height: 15),
                  Text(
                    message,
                    style: TextStyle(
                      fontSize: 16,
                      color: AppColors.getTextSecondaryColor(context),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 40),
                  if (onRetry != null)
                    Container(
                      width: double.infinity,
                      height: 55,
                      decoration: BoxDecoration(
                        gradient: AppColors.primaryPinkGradient,
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(30),
                          onTap: onRetry,
                          child: const Center(
                            child: Text(
                              "Try Again",
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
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
        ),
      ),
    );
  }
}

class NetworkUtils {
  static Future<bool> hasNetworkConnection() async {
    try {
      // Use connectivity_plus package if needed
      return true; // Temporary return true
    } catch (e) {
      return false;
    }
  }
}
