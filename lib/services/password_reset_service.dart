// lib/services/password_reset_service.dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_service.dart';

class PasswordResetService {
  // Request password reset - send email
  static Future<PasswordResetResult> requestPasswordReset({
    required String email,
  }) async {
    try {
      print('PasswordResetService: Requesting password reset for: $email');
      
      // Basic Gmail validation
      
      if (!_isValidGmail(email)) {
        return PasswordResetResult(
          success: false,
          message: 'Please enter a valid Gmail address',
        );
      }
      
      final response = await http.post(
        Uri.parse('${ApiService.baseUrl}/request-password-reset'),
        headers: ApiService.headers,
        body: json.encode({
          'email': email.toLowerCase().trim(),
        }),
      ).timeout(Duration(seconds: 15));

      print('PasswordResetService: Response status: ${response.statusCode}');
      print('PasswordResetService: Response body: ${response.body}');
      
      final responseBody = json.decode(response.body);
      
      if (response.statusCode == 200) {
        return PasswordResetResult(
          success: true,
          message: responseBody['message'] ?? 'Reset link sent successfully',
          email: responseBody['email'],
        );
      } else {
        return PasswordResetResult(
          success: false,
          message: responseBody['error'] ?? 'Failed to send reset email',
        );
      }
      
    } catch (e) {
      print('PasswordResetService: Request error: $e');
      
      String errorMessage;
      if (e.toString().contains('TimeoutException')) {
        errorMessage = 'Network timeout. Please check your internet connection.';
      } else if (e.toString().contains('SocketException')) {
        errorMessage = 'Cannot connect to server. Please check your network.';
      } else {
        errorMessage = 'Failed to send reset email: ${e.toString()}';
      }
      
      return PasswordResetResult(
        success: false,
        message: errorMessage,
      );
    }
  }
  
  // Verify reset token (optional - for additional validation)
  static Future<TokenVerificationResult> verifyResetToken({
    required String token,
  }) async {
    try {
      print('PasswordResetService: Verifying reset token');
      
      final response = await http.get(
        Uri.parse('${ApiService.baseUrl}/verify-reset-token/$token'),
        headers: ApiService.headers,
      ).timeout(Duration(seconds: 10));

      print('PasswordResetService: Token verification status: ${response.statusCode}');
      
      final responseBody = json.decode(response.body);
      
      if (response.statusCode == 200) {
        return TokenVerificationResult(
          valid: true,
          message: responseBody['message'] ?? 'Token is valid',
          email: responseBody['email'],
          username: responseBody['username'],
        );
      } else {
        return TokenVerificationResult(
          valid: false,
          message: responseBody['error'] ?? 'Invalid token',
          expired: responseBody['expired'] ?? false,
        );
      }
      
    } catch (e) {
      print('PasswordResetService: Token verification error: $e');
      return TokenVerificationResult(
        valid: false,
        message: 'Failed to verify token: ${e.toString()}',
      );
    }
  }
  
  // Reset password with token (if implementing in-app reset)
  static Future<PasswordResetResult> resetPasswordWithToken({
    required String token,
    required String newPassword,
    required String confirmPassword,
  }) async {
    try {
      print('PasswordResetService: Resetting password with token');
      
      // Basic validation
      if (newPassword.length < 8) {
        return PasswordResetResult(
          success: false,
          message: 'Password must be at least 8 characters long',
        );
      }
      
      if (newPassword != confirmPassword) {
        return PasswordResetResult(
          success: false,
          message: 'Passwords do not match',
        );
      }
      
      final response = await http.post(
        Uri.parse('${ApiService.baseUrl}/reset-password'),
        headers: ApiService.headers,
        body: json.encode({
          'token': token,
          'newPassword': newPassword,
          'confirmPassword': confirmPassword,
        }),
      ).timeout(Duration(seconds: 15));

      print('PasswordResetService: Reset password status: ${response.statusCode}');
      
      final responseBody = json.decode(response.body);
      
      if (response.statusCode == 200) {
        return PasswordResetResult(
          success: true,
          message: responseBody['message'] ?? 'Password reset successfully',
          user: responseBody['user'],
        );
      } else {
        return PasswordResetResult(
          success: false,
          message: responseBody['error'] ?? 'Failed to reset password',
        );
      }
      
    } catch (e) {
      print('PasswordResetService: Reset password error: $e');
      
      String errorMessage;
      if (e.toString().contains('TimeoutException')) {
        errorMessage = 'Network timeout. Please check your internet connection.';
      } else if (e.toString().contains('SocketException')) {
        errorMessage = 'Cannot connect to server. Please check your network.';
      } else {
        errorMessage = 'Failed to reset password: ${e.toString()}';
      }
      
      return PasswordResetResult(
        success: false,
        message: errorMessage,
      );
    }
  }
  
  // Gmail validation helper
  static bool _isValidGmail(String email) {
    final emailTrimmed = email.trim().toLowerCase();
    return emailTrimmed.endsWith('@gmail.com') && 
           emailTrimmed.contains('@') && 
           emailTrimmed.length > 10 &&
           RegExp(r'^[a-zA-Z0-9._%+-]+@gmail\.com$').hasMatch(emailTrimmed);
  }
  
  // Check if email exists (optional - for better UX)
  static Future<EmailExistsResult> checkEmailExists({
    required String email,
  }) async {
    try {
      // We can use the existing user data availability check
      final response = await http.post(
        Uri.parse('${ApiService.baseUrl}/check-user-data-availability'),
        headers: ApiService.headers,
        body: json.encode({
          'email': email.toLowerCase().trim(),
        }),
      ).timeout(Duration(seconds: 10));

      final responseBody = json.decode(response.body);
      
      if (response.statusCode == 200) {
        final emailData = responseBody['details']['email'];
        return EmailExistsResult(
          exists: !emailData['available'], // If not available, it exists
          message: emailData['message'],
        );
      } else {
        return EmailExistsResult(
          exists: false,
          message: 'Unable to verify email',
        );
      }
      
    } catch (e) {
      print('PasswordResetService: Check email exists error: $e');
      return EmailExistsResult(
        exists: false,
        message: 'Network error',
      );
    }
  }
}

// Result models for password reset operations
class PasswordResetResult {
  final bool success;
  final String message;
  final String? email;
  final Map<String, dynamic>? user;
  
  PasswordResetResult({
    required this.success,
    required this.message,
    this.email,
    this.user,
  });
  
  @override
  String toString() {
    return 'PasswordResetResult{success: $success, message: $message, email: $email}';
  }
}

class TokenVerificationResult {
  final bool valid;
  final String message;
  final String? email;
  final String? username;
  final bool expired;
  
  TokenVerificationResult({
    required this.valid,
    required this.message,
    this.email,
    this.username,
    this.expired = false,
  });
  
  @override
  String toString() {
    return 'TokenVerificationResult{valid: $valid, message: $message, expired: $expired}';
  }
}

class EmailExistsResult {
  final bool exists;
  final String message;
  
  EmailExistsResult({
    required this.exists,
    required this.message,
  });
  
  @override
  String toString() {
    return 'EmailExistsResult{exists: $exists, message: $message}';
  }
}