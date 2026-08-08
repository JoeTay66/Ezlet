import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:fyptest1/screens/auth/otp_verification_screen.dart';
import 'package:fyptest1/models/user_registration_data.dart';
import 'package:fyptest1/utils/utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthProvider extends ChangeNotifier {
  bool _isSignedIn = false;
  bool get isSignedIn => _isSignedIn;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _uid;
  String get uid => _uid!;
  bool _isVerified = false; // ← 加这一行

  User? _user;
  User get user => _user!;

  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;

  AuthProvider() {
    checkSignIn();
  }

  void checkSignIn() async {
    final SharedPreferences s = await SharedPreferences.getInstance();
    _isSignedIn = s.getBool("is_signedin") ?? false;

    User? currentUser = _firebaseAuth.currentUser;
    if (currentUser != null) {
      _uid = currentUser.uid;
      _user = currentUser;
      _isSignedIn = true;
    }

    notifyListeners();
  }

  // 手机号验证 - 修复版本
  void signInWithPhone(BuildContext context, String phoneNumber,
      {UserRegistrationData? registrationData}) async {
    _isLoading = true;
    _isVerified = false; // ← 每次发送新验证码时重置

    notifyListeners();

    print('🔥 Firebase: Sending OTP to $phoneNumber');

    try {
      await _firebaseAuth.setSettings(
        forceRecaptchaFlow: true, // ← 改成 true
      );

      await _firebaseAuth.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        verificationCompleted: (PhoneAuthCredential credential) async {
          print('✅ Auto verification completed');
          await _handleAutoVerification(context, credential, registrationData);
        },
        verificationFailed: (FirebaseAuthException error) {
          print('❌ Verification failed: ${error.code}');
          print('❌ Message: ${error.message}');
          _isLoading = false;
          notifyListeners();
          if (!_isVerified) {
            showSnackBar(context, error.message ?? "Verification failed");
          }
        },
        codeSent: (verificationId, forceResendingToken) {
          print('📱 Code sent! verificationId: $verificationId');
          _isLoading = false;
          notifyListeners();
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => OTPVerificationScreen(
                registrationData: registrationData?.copyWith(
                      phoneNumber: phoneNumber,
                    ) ??
                    UserRegistrationData(phoneNumber: phoneNumber),
                verificationType: "phone",
                verificationId: verificationId,
              ),
            ),
          );
        },
        codeAutoRetrievalTimeout: (verificationId) {
          print('⏰ Auto retrieval timeout');
        },
        timeout: const Duration(seconds: 60),
      );
    } on FirebaseAuthException catch (e) {
      print('❌ FirebaseAuthException: ${e.code} - ${e.message}');
      _isLoading = false;
      notifyListeners();
      showSnackBar(context, e.message.toString());
    }
  }

  Future<void> _handleAutoVerification(
      BuildContext context,
      PhoneAuthCredential credential,
      UserRegistrationData? registrationData) async {
    try {
      User? user = (await _firebaseAuth.signInWithCredential(credential)).user;

      if (user != null) {
        _uid = user.uid;
        _user = user;
        await _saveSignInStatus();

        if (registrationData != null) {
          // 注册流程 - 更新手机验证状态
          final updatedData = registrationData.copyWith(
            isPhoneVerified: true,
            phoneNumber: user.phoneNumber,
          );

          // 这里你可以导航到下一步或者调用成功回调
          _handleRegistrationSuccess(context, updatedData);
        } else {
          // 登录流程 - 导航到主页面
          _handleLoginSuccess(context);
        }
      }
    } catch (e) {
      showSnackBar(context, "Auto verification failed: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // 验证OTP - 改进版本
  void verifyOtp({
    required BuildContext context,
    required String verificationId,
    required String userOtp,
    required UserRegistrationData registrationData,
    required Function(UserRegistrationData) onSuccess,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      PhoneAuthCredential creds = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: userOtp,
      );

      User? user = (await _firebaseAuth.signInWithCredential(creds)).user;

      if (user != null) {
        _uid = user.uid;
        _user = user;
        _isVerified = true; // ← 加这个标志
        await _saveSignInStatus();

final updatedRegistrationData = registrationData.copyWith(
  isPhoneVerified: true,
  phoneNumber: user.phoneNumber ?? registrationData.phoneNumber,
);

print('🔍 Firebase user.phoneNumber: ${user.phoneNumber}');
print('🔍 registrationData.phoneNumber: ${registrationData.phoneNumber}');
print('🔍 updatedRegistrationData.phoneNumber: ${updatedRegistrationData.phoneNumber}');

        _isLoading = false;
        notifyListeners();
        onSuccess(updatedRegistrationData);
      }
    } on FirebaseAuthException catch (e) {
      _isLoading = false;
      notifyListeners();
      if (context.mounted && !_isVerified) {
        // ← 只有未验证成功才显示错误
        showSnackBar(context, e.message.toString());
      }
    }
  } // 处理注册成功

  void _handleRegistrationSuccess(
      BuildContext context, UserRegistrationData registrationData) {
    // 这里你可以导航到下一个注册步骤
    // 例如：设置密码、用户名等
    print("Registration step completed: ${registrationData.toString()}");
  }

  // 处理登录成功
  void _handleLoginSuccess(BuildContext context) {
    // 导航到主页面
    print("Login successful");
  }

  // 邮箱验证
  Future<void> sendEmailVerification(String email) async {
    _isLoading = true;
    notifyListeners();

    try {
      // 调用你的后端API发送验证邮件
      await Future.delayed(const Duration(seconds: 1)); // 模拟API调用
    } catch (e) {
      throw Exception("Failed to send email verification: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // 验证邮箱OTP
  Future<bool> verifyEmailOtp(String email, String otp) async {
    _isLoading = true;
    notifyListeners();

    try {
      // 调用你的后端API验证邮箱OTP
      await Future.delayed(const Duration(seconds: 1)); // 模拟API调用
      return true; // 模拟验证成功
    } catch (e) {
      throw Exception("Failed to verify email OTP: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // 重新发送手机验证码
  Future<void> resendPhoneOtp(BuildContext context, String phoneNumber,
      {UserRegistrationData? registrationData}) async {
    // 重新调用signInWithPhone方法
    signInWithPhone(context, phoneNumber, registrationData: registrationData);
  }

  // 保存登录状态
  Future<void> _saveSignInStatus() async {
    final SharedPreferences s = await SharedPreferences.getInstance();
    await s.setBool("is_signedin", true);
    _isSignedIn = true;
  }

  // 登出
  Future<void> signOut() async {
    await _firebaseAuth.signOut();
    _isSignedIn = false;
    _uid = null;
    _user = null;

    final SharedPreferences s = await SharedPreferences.getInstance();
    await s.setBool("is_signedin", false);

    notifyListeners();
  }

  // 检查用户是否存在
  Future<bool> checkUserExists() async {
    return _user != null;
  }

  // 获取当前用户信息
  Map<String, dynamic>? getCurrentUserInfo() {
    if (_user != null) {
      return {
        'uid': _user!.uid,
        'phoneNumber': _user!.phoneNumber,
        'email': _user!.email,
        'displayName': _user!.displayName,
      };
    }
    return null;
  }

  // 清理资源
  @override
  void dispose() {
    super.dispose();
  }
}
