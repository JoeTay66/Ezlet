// lib/services/registration_service.dart - 新的注册服务
import 'dart:math';
import 'api_service.dart';
import 'secure_storage_service.dart';
import '../models/user_models.dart';
import '../models/user_registration_data.dart';

class RegistrationService {
  // 完成用户注册并设置正确的会话
  static Future<RegistrationResult> completeRegistration({
    required UserRegistrationData registrationData,
  }) async {
    try {
      print('RegistrationService: Starting user registration...');

      // 验证注册数据完整性
      if (!registrationData.isComplete) {
        return RegistrationResult(
          success: false,
          message: 'Registration data is incomplete',
        );
      }

      // 清除任何现有的会话以避免冲突
      await SecureStorageService.clearUserSession();
      await SecureStorageService.clearRegistrationInfo();

      print('RegistrationService: Creating user via API...');
      // 在 ApiService.createUser 调用之前加这行
      print(
          'RegistrationService: Phone number being sent: ${registrationData.phoneNumber}');
      print('RegistrationService: Full data: ${registrationData.toString()}');
      // 调用 API 创建用户
      final response = await ApiService.createUser(
        username: registrationData.username!,
        email: registrationData.email!,
        phoneNumber: registrationData.phoneNumber!,
        country: registrationData.country!,
        password: registrationData.password!,
        pin: registrationData.pin,
      );

      print('RegistrationService: API response: $response');

      if (response['user'] != null) {
        final userData = response['user'];
        final user = User.fromJson(userData);

        print(
            'RegistrationService: User created successfully - ID: ${user.id}, Email: ${user.email}');

        // 标记注册完成
        await SecureStorageService.markRegistrationComplete(
          userId: user.id,
          email: user.email,
        );

        // 生成安全令牌
        String securityToken = _generateSecurityToken();

        // 立即为新注册的用户创建会话
        await SecureStorageService.storeUserSession(
          userId: user.id,
          username: user.username,
          email: user.email,
          securityToken: securityToken,
        );

        // 如果有PIN，存储PIN
        if (registrationData.pin != null) {
          await SecureStorageService.storePIN(registrationData.pin!);
        }

        // 验证会话是否正确设置
        final sessionCheck =
            await SecureStorageService.isCurrentSessionMatchingRegistration();
        print('RegistrationService: Session verification: $sessionCheck');

        if (!sessionCheck) {
          print('RegistrationService: Warning - Session mismatch detected!');
          await SecureStorageService.debugPrintAllData();
        }

        return RegistrationResult(
          success: true,
          user: user,
          message: 'Registration completed successfully',
        );
      }

      return RegistrationResult(
        success: false,
        message: response['message'] ?? 'Registration failed: Invalid response',
      );
    } catch (e) {
      print('RegistrationService: Registration error: $e');

      // 注册失败时清理数据
      await SecureStorageService.clearUserSession();
      await SecureStorageService.clearRegistrationInfo();

      String errorMessage;
      if (e.toString().contains('Network timeout')) {
        errorMessage =
            'Network timeout. Please check your internet connection.';
      } else if (e.toString().contains('Cannot connect to server')) {
        errorMessage = 'Cannot connect to server. Please check your network.';
      } else if (e.toString().contains('Email already exists') ||
          e.toString().contains('Phone number already exists')) {
        errorMessage =
            'An account with this email or phone number already exists.';
      } else {
        errorMessage = 'Registration failed: ${e.toString()}';
      }

      return RegistrationResult(
        success: false,
        message: errorMessage,
      );
    }
  }

  // 检查注册前的数据可用性
  static Future<DataAvailabilityResult> checkDataAvailability({
    String? email,
    String? phoneNumber,
    String? username,
  }) async {
    try {
      final response = await ApiService.checkUserDataAvailability(
        email: email,
        phoneNumber: phoneNumber,
        username: username,
      );

      return DataAvailabilityResult(
        success: true,
        emailAvailable: response['email_available'] ?? true,
        phoneAvailable: response['phone_available'] ?? true,
        usernameAvailable: response['username_available'] ?? true,
        message: response['message'] ?? 'Data availability checked',
      );
    } catch (e) {
      return DataAvailabilityResult(
        success: false,
        message: 'Failed to check data availability: $e',
      );
    }
  }

  // 验证注册完成后的状态
  static Future<bool> verifyRegistrationComplete() async {
    try {
      final isRegistrationComplete =
          await SecureStorageService.isRegistrationComplete();
      final isSessionMatching =
          await SecureStorageService.isCurrentSessionMatchingRegistration();
      final isUserLoggedIn = await SecureStorageService.isUserLoggedIn();

      print('RegistrationService Verification:');
      print('  - Registration complete: $isRegistrationComplete');
      print('  - Session matching: $isSessionMatching');
      print('  - User logged in: $isUserLoggedIn');

      return isRegistrationComplete && isSessionMatching && isUserLoggedIn;
    } catch (e) {
      print('RegistrationService: Verification error: $e');
      return false;
    }
  }

  // 处理注册完成后的导航
  static Future<NavigationAction> determinePostRegistrationNavigation() async {
    try {
      final registrationInfo = await SecureStorageService.getRegistrationInfo();
      final currentSession = await SecureStorageService.getUserSession();

      if (registrationInfo == null) {
        return NavigationAction(
          action: NavigationType.login,
          message: 'No registration information found',
        );
      }

      if (currentSession == null) {
        return NavigationAction(
          action: NavigationType.login,
          message: 'No active session found',
        );
      }

      // 检查会话是否匹配注册信息
      if (registrationInfo['userId'] == currentSession['userId'] &&
          registrationInfo['email'].toLowerCase() ==
              currentSession['email'].toLowerCase()) {
        return NavigationAction(
          action: NavigationType.home,
          message: 'Session verified, proceed to home',
          userId: currentSession['userId'],
          userEmail: currentSession['email'],
        );
      } else {
        // 会话不匹配，清理并要求重新登录
        await SecureStorageService.clearUserSession();

        return NavigationAction(
          action: NavigationType.login,
          message: 'Session mismatch detected, please login again',
        );
      }
    } catch (e) {
      print('RegistrationService: Navigation determination error: $e');
      return NavigationAction(
        action: NavigationType.login,
        message: 'Error determining navigation, please login',
      );
    }
  }

  // 生成安全令牌
  static String _generateSecurityToken() {
    const chars =
        'AaBbCcDdEeFfGgHhIiJjKkLlMmNnOoPpQqRrSsTtUuVvWwXxYyZz1234567890';
    Random rnd = Random();
    return String.fromCharCodes(Iterable.generate(
        32, (_) => chars.codeUnitAt(rnd.nextInt(chars.length))));
  }

  // 清理注册数据（用于重新开始注册流程）
  static Future<void> resetRegistrationProcess() async {
    await SecureStorageService.resetForNewRegistration();
  }
}

// 注册结果模型
class RegistrationResult {
  final bool success;
  final User? user;
  final String message;

  RegistrationResult({
    required this.success,
    this.user,
    required this.message,
  });

  @override
  String toString() {
    return 'RegistrationResult{success: $success, user: $user, message: $message}';
  }
}

// 数据可用性检查结果
class DataAvailabilityResult {
  final bool success;
  final bool emailAvailable;
  final bool phoneAvailable;
  final bool usernameAvailable;
  final String message;

  DataAvailabilityResult({
    required this.success,
    this.emailAvailable = true,
    this.phoneAvailable = true,
    this.usernameAvailable = true,
    required this.message,
  });

  bool get allAvailable =>
      emailAvailable && phoneAvailable && usernameAvailable;

  @override
  String toString() {
    return 'DataAvailabilityResult{success: $success, emailAvailable: $emailAvailable, phoneAvailable: $phoneAvailable, usernameAvailable: $usernameAvailable, message: $message}';
  }
}

// 导航动作枚举
enum NavigationType {
  home,
  login,
  registration,
}

// 导航动作模型
class NavigationAction {
  final NavigationType action;
  final String message;
  final int? userId;
  final String? userEmail;

  NavigationAction({
    required this.action,
    required this.message,
    this.userId,
    this.userEmail,
  });

  @override
  String toString() {
    return 'NavigationAction{action: $action, message: $message, userId: $userId, userEmail: $userEmail}';
  }
}
