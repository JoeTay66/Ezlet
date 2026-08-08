// lib/views/registration_complete_screen.dart - 修复版本
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/secure_storage_service.dart';
import 'package:fyptest1/views/widget_tree.dart';

class RegistrationCompleteScreen extends StatefulWidget {
  final String userEmail; // 添加参数来接收刚注册的用户邮箱
  final int userId; // 添加用户ID参数
  
  const RegistrationCompleteScreen({
    super.key,
    required this.userEmail,
    required this.userId,
  });

  @override
  State<RegistrationCompleteScreen> createState() => _RegistrationCompleteScreenState();
}

class _RegistrationCompleteScreenState extends State<RegistrationCompleteScreen>
    with TickerProviderStateMixin {
  late AnimationController _checkmarkController;
  late AnimationController _fadeController;
  late Animation<double> _checkmarkAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    
    _checkmarkController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    
    _checkmarkAnimation = CurvedAnimation(
      parent: _checkmarkController,
      curve: Curves.elasticOut,
    );
    
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeInOut,
    );
    
    // Start animations
    _checkmarkController.forward();
    Future.delayed(const Duration(milliseconds: 500), () {
      _fadeController.forward();
    });

    // 确保当前会话是新注册的用户
    _ensureCorrectUserSession();
  }

  // 确保当前登录的用户是刚注册的用户
  Future<void> _ensureCorrectUserSession() async {
    try {
      final currentSession = await SecureStorageService.getUserSession();
      
      if (currentSession != null) {
        // 检查当前登录的用户是否与刚注册的用户匹配
        final currentUserId = currentSession['userId'] as int;
        final currentEmail = currentSession['email'] as String;
        
        if (currentUserId != widget.userId || 
            currentEmail.toLowerCase() != widget.userEmail.toLowerCase()) {
          
          print('User mismatch detected. Clearing old session...');
          print('Current session: ID=$currentUserId, Email=$currentEmail');
          print('Expected: ID=${widget.userId}, Email=${widget.userEmail}');
          
          // 清除旧的会话数据
          await SecureStorageService.clearUserSession();
          
          // 这里可以选择自动登录新用户，或者要求用户重新登录
          // 选项1: 自动创建新用户的会话（如果你有用户的完整信息）
          // 选项2: 要求用户重新登录（更安全的做法）
          
          print('Old session cleared. User will need to login again.');
        }
      }
    } catch (e) {
      print('Error ensuring correct user session: $e');
    }
  }

  @override
  void dispose() {
    _checkmarkController.dispose();
    _fadeController.dispose();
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
            padding: const EdgeInsets.all(30),
            child: Column(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Animated checkmark
                      ScaleTransition(
                        scale: _checkmarkAnimation,
                        child: Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [
                                Colors.green.shade400,
                                Colors.green.shade600,
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.green.withOpacity(0.3),
                                blurRadius: 20,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.check,
                            color: Colors.white,
                            size: 60,
                          ),
                        ),
                      ),
                      
                      const SizedBox(height: 40),
                      
                      // Success message with user info
                      FadeTransition(
                        opacity: _fadeAnimation,
                        child: Column(
                          children: [
                            Text(
                              "Welcome to the family! 🎉",
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                color: AppColors.getTextPrimaryColor(context),
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 10),
                            
                            // 显示注册的邮箱以确认
                            Text(
                              widget.userEmail,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primaryPink,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            
                            const SizedBox(height: 20),
                            
                            Text(
                              "Your account has been successfully created!\nYou're all set to start your financial journey.",
                              style: TextStyle(
                                fontSize: 16,
                                color: AppColors.getTextSecondaryColor(context),
                                height: 1.6,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            
                            const SizedBox(height: 40),
                            
                            // Feature highlights
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: AppColors.getSurfaceColor(context),
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.getShadowColor(context),
                                    blurRadius: 10,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                              ),
                              child: Column(
                                children: [
                                  _buildFeatureItem(
                                    Icons.security,
                                    "Secure & Protected",
                                    "Your data is encrypted and safe",
                                  ),
                                  const SizedBox(height: 15),
                                  _buildFeatureItem(
                                    Icons.payment,
                                    "Easy Transactions",
                                    "Send and receive money instantly",
                                  ),
                                  const SizedBox(height: 15),
                                  _buildFeatureItem(
                                    Icons.analytics,
                                    "Track Your Spending",
                                    "Monitor your finances in real-time",
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                
                // Get Started button
                FadeTransition(
                  opacity: _fadeAnimation,
                  child: Container(
                    width: double.infinity,
                    height: 55,
                    decoration: BoxDecoration(
                      gradient: AppColors.primaryPinkGradient,
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primaryPink.withOpacity(0.4),
                          blurRadius: 15,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(30),
                        onTap: _getStarted,
                        child: const Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                "Get Started",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(width: 10),
                              Icon(
                                Icons.arrow_forward,
                                color: Colors.white,
                                size: 20,
                              ),
                            ],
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
    );
  }

  Widget _buildFeatureItem(IconData icon, String title, String description) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.primaryPink.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            icon,
            color: AppColors.primaryPink,
            size: 20,
          ),
        ),
        const SizedBox(width: 15),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.getTextPrimaryColor(context),
                ),
              ),
              Text(
                description,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.getTextSecondaryColor(context),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _getStarted() async {
    try {
      // 在导航前再次确认当前会话
      final currentSession = await SecureStorageService.getUserSession();
      
      if (currentSession == null) {
        // 如果没有会话，跳转到登录页面
        _navigateToLogin();
        return;
      }
      
      final currentUserId = currentSession['userId'] as int;
      final currentEmail = currentSession['email'] as String;
      
      if (currentUserId == widget.userId && 
          currentEmail.toLowerCase() == widget.userEmail.toLowerCase()) {
        // 会话匹配，正常导航到主界面
        _navigateToHome();
      } else {
        // 会话不匹配，要求重新登录
        _showSessionMismatchDialog();
      }
      
    } catch (e) {
      print('Error in _getStarted: $e');
      // 出错时也要求重新登录
      _navigateToLogin();
    }
  }

  void _navigateToHome() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (context) => const WidgetTree(),
      ),
      (route) => false,
    );
  }

  void _navigateToLogin() {
    // 导航到登录页面 - 根据您的路由结构调整
    Navigator.pushNamedAndRemoveUntil(
      context,
      '/login', // 或者您的登录页面路由
      (route) => false,
    );
  }

  void _showSessionMismatchDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Session Mismatch'),
          content: const Text(
            'There seems to be a session mismatch. Please log in again to access your new account.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _navigateToLogin();
              },
              child: const Text('Login Again'),
            ),
          ],
        );
      },
    );
  }
}