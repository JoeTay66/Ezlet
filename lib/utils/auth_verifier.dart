import 'package:flutter/material.dart';
import 'package:fyptest1/services/biometric_service.dart';
import 'package:fyptest1/services/secure_storage_service.dart';
import 'package:fyptest1/views/widgets/pin_verification_sheet.dart';

Future<bool> verifyIdentity(
  BuildContext context, {
  String reason = 'Confirm your identity to proceed',
}) async {
  final method =
      await SecureStorageService.getPaymentAuthMethod() ?? 'biometric';

  if (method == 'biometric') {
    final available = await BiometricService.isAvailable();
    if (available) {
      final result = await BiometricService.authenticate(reason: reason);
      if (result.success) return true;
      return false;
    } else {
      return await showPinVerification(context);
    }
  } else {
    return await showPinVerification(context);
  }
}