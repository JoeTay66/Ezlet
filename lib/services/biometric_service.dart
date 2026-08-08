import 'package:local_auth/local_auth.dart';
import 'package:flutter/services.dart';

class BiometricService {
  static final LocalAuthentication _auth = LocalAuthentication();

  static Future<bool> isAvailable() async {
    try {
      final canCheck = await _auth.canCheckBiometrics;
      final isSupported = await _auth.isDeviceSupported();
      return canCheck && isSupported;
    } catch (_) {
      return false;
    }
  }

  static Future<List<BiometricType>> getAvailableBiometrics() async {
    try {
      return await _auth.getAvailableBiometrics();
    } catch (_) {
      return [];
    }
  }

  static Future<bool> isFaceIdAvailable() async {
    final types = await getAvailableBiometrics();
    return types.contains(BiometricType.face);
  }

  static Future<BiometricResult> authenticate({
    String reason = 'Authenticate to continue',
  }) async {
    try {
      final available = await isAvailable();
      if (!available) {
        return BiometricResult(
          success: false,
          message: 'Biometric authentication is not available on this device.',
        );
      }

      // ✅ v3.0.0+ — just localizedReason, no options
      final authenticated = await _auth.authenticate(
        localizedReason: reason,
      );

      return BiometricResult(
        success: authenticated,
        message: authenticated ? 'Authenticated' : 'Authentication failed',
      );
    } on PlatformException catch (e) {
      String message;
      switch (e.code) {
        case 'NotAvailable':
          message = 'Biometrics not available.';
          break;
        case 'NotEnrolled':
          message = 'No biometrics enrolled. Please set up Face ID in Settings.';
          break;
        case 'LockedOut':
        case 'PermanentlyLockedOut':
          message = 'Too many attempts. Please use your PIN.';
          break;
        case 'UserFallback':
          message = 'Face ID cancelled.';
          break;
        default:
          message = e.message ?? 'Authentication error (${e.code})';
      }
      return BiometricResult(success: false, message: message);
    }
  }
}

class BiometricResult {
  final bool success;
  final String message;
  const BiometricResult({required this.success, required this.message});
}