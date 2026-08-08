import 'dart:math';
import 'package:fyptest1/services/biometric_service.dart';

import 'api_service.dart';
import 'secure_storage_service.dart';
import '../models/user_models.dart';

class AuthService {
  // 简化的 Gmail 登录
  static Future<LoginResult> login({
    required String usernameOrEmail,
    required String password,
  }) async {
    try {
print("AuthService: Starting login process for: $usernameOrEmail");

      // 调用 API 进行登录验证
      final response = await ApiService.loginWithEmail(
        email: usernameOrEmail.trim().toLowerCase(),
        password: password,
      );

      print("AuthService: API response received: $response");

      if (response['user'] != null) {
        final user = response['user'];

        // 生成安全令牌
        String securityToken = _generateSecurityToken();

        // 存储用户会话
        await SecureStorageService.storeUserSession(
          userId: user['id'],
          username: user['username'],
          email: user['email'],
          securityToken: securityToken,
        );

        final isVerified =
            user['is_verified'] == true || user['is_verified'] == 1;
        if (isVerified) {
          await SecureStorageService.setFaceEnrolled(true);
        } else {
          await SecureStorageService.clearFaceEnrolled();
        }

        print("AuthService: Login successful, user session stored");

        return LoginResult(
          success: true,
          user: User.fromJson(user),
          message: 'Login successful',
        );
      }

      return LoginResult(
        success: false,
        message: response['message'] ?? 'Login failed: Invalid response',
      );
    } catch (e) {
      print("AuthService: Login error: $e");

      // 详细的错误处理
      String errorMessage;
      if (e.toString().contains('Network timeout')) {
        errorMessage =
            'Network timeout. Please check your internet connection.';
      } else if (e.toString().contains('Cannot connect to server')) {
        errorMessage = 'Cannot connect to server. Please check your network.';
      } else if (e.toString().contains('Invalid credentials') ||
          e.toString().contains('Invalid email or password')) {
        errorMessage = 'Invalid email or password. Please try again.';
      } else if (e.toString().contains('User not found') ||
          e.toString().contains('No account found')) {
errorMessage = 'No account found with this email address.';
      }  else {
        errorMessage = 'Login failed: ${e.toString()}';
      }

      return LoginResult(
        success: false,
        message: errorMessage,
      );
    }
  }

  // 验证 Gmail 格式
  static bool _isValidEmail(String email) {
    final emailTrimmed = email.trim().toLowerCase();
    return RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$')
        .hasMatch(emailTrimmed);
  }

  // 登出
  static Future<void> logout() async {
    await SecureStorageService.clearUserSession();
  }

  // 完全登出（清除所有数据）
  static Future<void> completeLogout() async {
    await SecureStorageService.clearAll();
  }

  // 生成随机安全令牌
  static String _generateSecurityToken() {
    const chars =
        'AaBbCcDdEeFfGgHhIiJjKkLlMmNnOoPpQqRrSsTtUuVvWwXxYyZz1234567890';
    Random rnd = Random();
    return String.fromCharCodes(Iterable.generate(
        32, (_) => chars.codeUnitAt(rnd.nextInt(chars.length))));
  }

  // 检查用户会话是否有效
  static Future<bool> isSessionValid() async {
    Map<String, dynamic>? sessionData =
        await SecureStorageService.getUserSession();
    if (sessionData == null) return false;

    // 检查会话是否过期（例如 30 天）
    final lastLogin = sessionData['lastLogin'] as DateTime?;
    if (lastLogin != null) {
      DateTime now = DateTime.now();
      Duration difference = now.difference(lastLogin);

      if (difference.inDays > 30) {
        await logout();
        return false;
      }
    }

    return true;
  }

  // 获取当前用户会话
  static Future<UserSession?> getCurrentSession() async {
    Map<String, dynamic>? sessionData =
        await SecureStorageService.getUserSession();
    if (sessionData == null) return null;

    return UserSession(
      userId: sessionData['userId'],
      username: sessionData['username'],
      email: sessionData['email'],
      securityToken: sessionData['securityToken'],
      lastLogin: sessionData['lastLogin'],
    );
  }

  // PIN 相关方法（用于注册和交易安全）
  static Future<void> setupPIN(String pin) async {
    await SecureStorageService.storePIN(pin);
  }

  static Future<bool> hasPINSetup() async {
    String? pin = await SecureStorageService.getPIN();
    return pin != null && pin.isNotEmpty;
  }

// 在 AuthService 类中修改/添加以下方法

// 核心验证逻辑
  static Future<PinVerifyResult> verifyPINWithLockout(String enteredPin) async {
    // 1. 检查是否处于锁定状态
    DateTime? lockedUntil = await SecureStorageService.getPinLockoutTime();
    if (lockedUntil != null && lockedUntil.isAfter(DateTime.now())) {
      return PinVerifyResult(
        isValid: false,
        isLocked: true,
        lockedUntil: lockedUntil,
      );
    }

    // 2. 调用原有的验证逻辑
    bool isValid = await SecureStorageService.verifyPIN(enteredPin);

    if (isValid) {
      // 验证成功：重置次数和锁定信息
      await SecureStorageService.resetPinAttempts();
      return PinVerifyResult(isValid: true);
    } else {
      // 验证失败：增加计数
      await SecureStorageService.incrementPinAttempts();
      int attempts = await SecureStorageService.getPinAttempts();

      if (attempts >= 5) {
        // 达到 5 次，设置锁定 1 分钟
        DateTime lockoutTime = DateTime.now().add(const Duration(minutes: 1));
        await SecureStorageService.setPinLockout(lockoutTime);
        return PinVerifyResult(
          isValid: false,
          isLocked: true,
          lockedUntil: lockoutTime,
        );
      }

      return PinVerifyResult(
        isValid: false,
        remainingAttempts: 5 - attempts,
      );
    }
  }

// 为保持 API 兼容性，你可以保留原有的 verifyPIN 并调用新逻辑
  static Future<bool> verifyPIN(String pin) async {
    final result = await verifyPINWithLockout(pin);
    return result.isValid;
  }

// 获取当前的锁定状态（用于 UI 初始化检查）
  static Future<DateTime?> getLockoutTime() async {
    return await SecureStorageService.getPinLockoutTime();
  }

  static Future<void> clearLockout() async {
    await SecureStorageService.resetPinAttempts();
  }

  // 测试服务器连接
  static Future<bool> testConnection() async {
    try {
      await ApiService.healthCheck();
      return true;
    } catch (e) {
      print('Connection test failed: $e');
      return false;
    }
  }

  static Future<bool> authenticateWithBiometric() async {
    final result = await BiometricService.authenticate(
      reason: 'Confirm your identity to proceed',
    );
    return result.success;
  }
}

// 定义一个结果类，方便 UI 处理
class PinVerifyResult {
  final bool isValid;
  final bool isLocked;
  final DateTime? lockedUntil;
  final int? remainingAttempts;

  PinVerifyResult({
    required this.isValid,
    this.isLocked = false,
    this.lockedUntil,
    this.remainingAttempts,
  });
}

// 简化的登录结果模型
class LoginResult {
  final bool success;
  final User? user;
  final String message;

  LoginResult({
    required this.success,
    this.user,
    required this.message,
  });

  @override
  String toString() {
    return 'LoginResult{success: $success, user: $user, message: $message}';
  }
}
