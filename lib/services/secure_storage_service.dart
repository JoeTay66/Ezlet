import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';

class SecureStorageService {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  // Keys for different data types
  static const String _pinKey = 'user_pin';
  static const String _securityTokenKey = 'security_token';
  static const String _userIdKey = 'user_id';
  static const String _usernameKey = 'username';
  static const String _emailKey = 'email';
  static const String _isLoggedInKey = 'is_logged_in';
  static const String _lastLoginKey = 'last_login';
  static const String _registrationStatusKey = 'registration_status';
  static const String _registeredUserIdKey = 'registered_user_id';
  static const String _registeredEmailKey = 'registered_email';
  static const String _faceEnrolledKey = 'face_enrolled';
  static const String _paymentAuthMethodKey = 'payment_auth_method';
  static const String _appLaunchBiometricKey = 'app_launch_biometric';

  // 🌟 支付方式记忆 Keys
  static const String _lastPaymentMethodIdKey = 'last_payment_method_id';
  static const String _lastPaymentMethodNameKey = 'last_payment_method_name';
  static const String _lastPaymentMethodBrandKey = 'last_payment_method_brand';
  static const String _lastPaymentMethodLast4Key = 'last_payment_method_last4';

// 在 SecureStorageService 类中添加以下常量和方法

  static const String _pinAttemptsKey = 'pin_attempts';
  static const String _pinLockedUntilKey = 'pin_locked_until';

// 获取当前失败次数
  static Future<int> getPinAttempts() async {
    String? attempts = await _storage.read(key: _pinAttemptsKey);
    return attempts != null ? int.parse(attempts) : 0;
  }

  static Future<String?> getPaymentAuthMethod() async {
    return await _storage.read(key: _paymentAuthMethodKey);
  }

  static Future<void> setPaymentAuthMethod(String method) async {
    await _storage.write(key: _paymentAuthMethodKey, value: method);
  }

  static Future<bool?> getAppLaunchBiometric() async {
    final val = await _storage.read(key: _appLaunchBiometricKey);
    if (val == null) return null;
    return val == 'true';
  }

  static Future<void> setAppLaunchBiometric(bool value) async {
    await _storage.write(key: _appLaunchBiometricKey, value: value.toString());
  }

// 增加失败次数
  static Future<void> incrementPinAttempts() async {
    int current = await getPinAttempts();
    await _storage.write(key: _pinAttemptsKey, value: (current + 1).toString());
  }

// 重置失败次数
  static Future<void> resetPinAttempts() async {
    await _storage.delete(key: _pinAttemptsKey);
    await _storage.delete(key: _pinLockedUntilKey);
  }

// 设置锁定过期时间
  static Future<void> setPinLockout(DateTime until) async {
    await _storage.write(
        key: _pinLockedUntilKey, value: until.toIso8601String());
  }

// 获取锁定过期时间
  static Future<DateTime?> getPinLockoutTime() async {
    String? time = await _storage.read(key: _pinLockedUntilKey);
    return time != null ? DateTime.parse(time) : null;
  }

  // 🌟 保存卡片的完整显示信息 (ID, 品牌, 尾号)
  static Future<void> saveLastPaymentMethodDetails({
    required String methodId,
    required String brand,
    required String last4,
  }) async {
    await _storage.write(key: _lastPaymentMethodIdKey, value: methodId);
    await _storage.write(key: _lastPaymentMethodBrandKey, value: brand);
    await _storage.write(key: _lastPaymentMethodLast4Key, value: last4);
  }

  // 获取支付信息的方法
  static Future<String?> getLastPaymentMethodId() async =>
      await _storage.read(key: _lastPaymentMethodIdKey);
  static Future<String?> getLastPaymentMethodName() async =>
      await _storage.read(key: _lastPaymentMethodNameKey);
  static Future<String?> getLastPaymentMethodBrand() async =>
      await _storage.read(key: _lastPaymentMethodBrandKey);
  static Future<String?> getLastPaymentMethodLast4() async =>
      await _storage.read(key: _lastPaymentMethodLast4Key);

  // PIN 相关方法（用于交易安全）
  static Future<void> storePIN(String pin) async {
    final hashedPin = _hashPin(pin);
    await _storage.write(key: _pinKey, value: hashedPin);
  }

  static Future<String?> getPIN() async {
    return await _storage.read(key: _pinKey);
  }

  static Future<bool> verifyPIN(String enteredPin) async {
    String? storedHashedPin = await getPIN();
    if (storedHashedPin == null) return false;

    String hashedEnteredPin = _hashPin(enteredPin);
    return storedHashedPin == hashedEnteredPin;
  }

  static String _hashPin(String pin) {
    var bytes = utf8.encode(pin);
    var digest = sha256.convert(bytes);
    return digest.toString();
  }

// Mark that the user has completed face enrolment.
  static Future<void> setFaceEnrolled(bool enrolled) async {
    await _storage.write(
      key: 'face_enrolled',
      value: enrolled.toString(),
    );
  }

  /// Check whether the current user has enrolled their face.
  static Future<bool> isFaceEnrolled() async {
    final val = await _storage.read(key: 'face_enrolled');
    return val == 'true';
  }

  /// Clear face enrolment flag (e.g. on logout or face reset).
  static Future<void> clearFaceEnrolled() async {
    await _storage.delete(key: 'face_enrolled');
  }

  // 注册状态管理
  static Future<void> markRegistrationComplete({
    required int userId,
    required String email,
  }) async {
    await Future.wait([
      _storage.write(key: _registrationStatusKey, value: 'completed'),
      _storage.write(key: _registeredUserIdKey, value: userId.toString()),
      _storage.write(key: _registeredEmailKey, value: email.toLowerCase()),
    ]);
  }

  static Future<bool> isRegistrationComplete() async {
    final status = await _storage.read(key: _registrationStatusKey);
    return status == 'completed';
  }

  static Future<Map<String, dynamic>?> getRegistrationInfo() async {
    final status = await _storage.read(key: _registrationStatusKey);
    if (status != 'completed') return null;

    final userId = await _storage.read(key: _registeredUserIdKey);
    final email = await _storage.read(key: _registeredEmailKey);

    if (userId == null || email == null) return null;

    return {
      'userId': int.parse(userId),
      'email': email,
    };
  }

  static Future<void> clearRegistrationInfo() async {
    await Future.wait([
      _storage.delete(key: _registrationStatusKey),
      _storage.delete(key: _registeredUserIdKey),
      _storage.delete(key: _registeredEmailKey),
    ]);
  }

  // 用户会话方法
  static Future<void> storeUserSession({
    required int userId,
    required String username,
    required String email,
    required String securityToken,
  }) async {
    await Future.wait([
      _storage.write(key: _userIdKey, value: userId.toString()),
      _storage.write(key: _usernameKey, value: username),
      _storage.write(key: _emailKey, value: email.toLowerCase()),
      _storage.write(key: _securityTokenKey, value: securityToken),
      _storage.write(key: _isLoggedInKey, value: 'true'),
      _storage.write(
          key: _lastLoginKey, value: DateTime.now().toIso8601String()),
    ]);
  }

  // 获取用户会话数据
  static Future<Map<String, dynamic>?> getUserSession() async {
    final isLoggedIn = await _storage.read(key: _isLoggedInKey);
    if (isLoggedIn != 'true') return null;

    final userId = await _storage.read(key: _userIdKey);
    final username = await _storage.read(key: _usernameKey);
    final email = await _storage.read(key: _emailKey);
    final securityToken = await _storage.read(key: _securityTokenKey);
    final lastLogin = await _storage.read(key: _lastLoginKey);

    if (userId == null || username == null || email == null) {
      return null;
    }

    return {
      'userId': int.parse(userId),
      'username': username,
      'email': email,
      'securityToken': securityToken,
      'lastLogin': lastLogin != null ? DateTime.parse(lastLogin) : null,
    };
  }

  // 检查会话与注册信息是否匹配
  static Future<bool> isCurrentSessionMatchingRegistration() async {
    final registrationInfo = await getRegistrationInfo();
    final currentSession = await getUserSession();

    if (registrationInfo == null || currentSession == null) {
      return false;
    }

    return registrationInfo['userId'] == currentSession['userId'] &&
        registrationInfo['email'].toLowerCase() ==
            currentSession['email'].toLowerCase();
  }

  // 检查用户是否已登录
  static Future<bool> isUserLoggedIn() async {
    final isLoggedIn = await _storage.read(key: _isLoggedInKey);
    return isLoggedIn == 'true';
  }

  // 存储安全令牌
  static Future<void> storeSecurityToken(String token) async {
    await _storage.write(key: _securityTokenKey, value: token);
  }

  // 获取安全令牌
  static Future<String?> getSecurityToken() async {
    return await _storage.read(key: _securityTokenKey);
  }

  // 清除所有数据
  static Future<void> clearAll() async {
    await _storage.deleteAll();
  }

  // 清除用户会话
  static Future<void> clearUserSession() async {
    await Future.wait([
      _storage.delete(key: _userIdKey),
      _storage.delete(key: _usernameKey),
      _storage.delete(key: _emailKey),
      _storage.delete(key: _isLoggedInKey),
      _storage.delete(key: _lastLoginKey),
      _storage.delete(key: _securityTokenKey),
    ]);
  }

  // 清除敏感数据（包括PIN和卡片记忆）
  static Future<void> clearSensitiveData() async {
    await Future.wait([
      _storage.delete(key: _securityTokenKey),
      _storage.delete(key: _lastPaymentMethodIdKey),
      _storage.delete(key: _lastPaymentMethodBrandKey),
      _storage.delete(key: _lastPaymentMethodLast4Key),
      _storage.delete(key: _faceEnrolledKey),
    ]);
  }

  // 完全重置（用于新注册）
  static Future<void> resetForNewRegistration() async {
    await clearAll();
  }

  // 调试方法：打印当前存储的所有数据
  static Future<void> debugPrintAllData() async {
    print('=== SecureStorage Debug Info ===');

    final isLoggedIn = await _storage.read(key: _isLoggedInKey);
    final userId = await _storage.read(key: _userIdKey);
    final username = await _storage.read(key: _usernameKey);
    final email = await _storage.read(key: _emailKey);
    final registrationStatus = await _storage.read(key: _registrationStatusKey);
    final registeredUserId = await _storage.read(key: _registeredUserIdKey);
    final registeredEmail = await _storage.read(key: _registeredEmailKey);
    final lastCard = await _storage.read(key: _lastPaymentMethodIdKey);
    final lastCardBrand = await _storage.read(key: _lastPaymentMethodBrandKey);
    final lastCardLast4 = await _storage.read(key: _lastPaymentMethodLast4Key);

    print('Current Session:');
    print('  - isLoggedIn: $isLoggedIn');
    print('  - userId: $userId');
    print('  - username: $username');
    print('  - email: $email');
    print('  - Last Card ID: $lastCard');
    print('  - Last Card Brand: $lastCardBrand');
    print('  - Last Card Last4: $lastCardLast4');

    print('Registration Info:');
    print('  - status: $registrationStatus');
    print('  - registeredUserId: $registeredUserId');
    print('  - registeredEmail: $registeredEmail');

    print(
        'Session matches registration: ${await isCurrentSessionMatchingRegistration()}');
    print('================================');
  }
}
