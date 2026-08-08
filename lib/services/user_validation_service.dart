// lib/services/secure_storage_service.dart
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';

// 移除这里的 UserSession 类定义，使用 auth_service.dart 中的定义

class SecureStorageService {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  
  // Keys for different data types
  static const String _pinKey = 'user_pin';
  static const String _securityTokenKey = 'security_token';
  static const String _deviceIdKey = 'device_id';
  static const String _userIdKey = 'user_id';
  static const String _usernameKey = 'username';
  static const String _emailKey = 'email';
  static const String _isLoggedInKey = 'is_logged_in';
  static const String _rememberMeKey = 'remember_me';
  static const String _lastLoginKey = 'last_login';
  
  // PIN related methods
  static Future<void> storePIN(String pin) async {
    // Hash the PIN before storing for security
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
  
  // User session methods - 返回 Map 而不是 UserSession 对象
  static Future<void> storeUserSession({
    required int userId,
    required String username,
    required String email,
    required String securityToken,
    bool rememberMe = false,
  }) async {
    await Future.wait([
      _storage.write(key: _userIdKey, value: userId.toString()),
      _storage.write(key: _usernameKey, value: username),
      _storage.write(key: _emailKey, value: email),
      _storage.write(key: _securityTokenKey, value: securityToken),
      _storage.write(key: _isLoggedInKey, value: 'true'),
      _storage.write(key: _rememberMeKey, value: rememberMe.toString()),
      _storage.write(key: _lastLoginKey, value: DateTime.now().toIso8601String()),
    ]);
  }
  
  // 返回 Map<String, dynamic> 而不是 UserSession 对象
  static Future<Map<String, dynamic>?> getUserSessionData() async {
    final isLoggedIn = await _storage.read(key: _isLoggedInKey);
    if (isLoggedIn != 'true') return null;
    
    final userId = await _storage.read(key: _userIdKey);
    final username = await _storage.read(key: _usernameKey);
    final email = await _storage.read(key: _emailKey);
    final securityToken = await _storage.read(key: _securityTokenKey);
    final rememberMe = await _storage.read(key: _rememberMeKey);
    final lastLogin = await _storage.read(key: _lastLoginKey);
    
    if (userId == null || username == null || email == null) {
      return null;
    }
    
    return {
      'userId': int.parse(userId),
      'username': username,
      'email': email,
      'securityToken': securityToken,
      'rememberMe': rememberMe == 'true',
      'lastLogin': lastLogin != null ? DateTime.parse(lastLogin) : null,
    };
  }
  
  static Future<bool> isUserLoggedIn() async {
    final isLoggedIn = await _storage.read(key: _isLoggedInKey);
    return isLoggedIn == 'true';
  }
  
  // Device management
  static Future<void> storeDeviceId(String deviceId) async {
    await _storage.write(key: _deviceIdKey, value: deviceId);
  }
  
  static Future<String?> getDeviceId() async {
    return await _storage.read(key: _deviceIdKey);
  }
  
  // Security token methods
  static Future<void> storeSecurityToken(String token) async {
    await _storage.write(key: _securityTokenKey, value: token);
  }
  
  static Future<String?> getSecurityToken() async {
    return await _storage.read(key: _securityTokenKey);
  }
  
  // Clear methods
  static Future<void> clearAll() async {
    await _storage.deleteAll();
  }
  
  static Future<void> clearUserSession() async {
    await Future.wait([
      _storage.delete(key: _userIdKey),
      _storage.delete(key: _usernameKey),
      _storage.delete(key: _emailKey),
      _storage.delete(key: _isLoggedInKey),
      _storage.delete(key: _rememberMeKey),
      _storage.delete(key: _lastLoginKey),
    ]);
  }
  
  static Future<void> clearSensitiveData() async {
    await Future.wait([
      _storage.delete(key: _securityTokenKey),
    ]);
  }
  
  // Remember me functionality
  static Future<Map<String, String>?> getRememberedCredentials() async {
    final rememberMe = await _storage.read(key: _rememberMeKey);
    if (rememberMe != 'true') return null;
    
    final username = await _storage.read(key: _usernameKey);
    final email = await _storage.read(key: _emailKey);
    
    if (username != null) {
      return {
        'username': username,
        'email': email ?? '',
      };
    }
    
    return null;
  }
}