import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:fyptest1/screens/auth/password_setup_screen.dart';
import 'package:provider/provider.dart';
import 'package:pinput/pinput.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/models/user_registration_data.dart';
import 'package:fyptest1/provider/auth_provider.dart';

class OTPVerificationScreen extends StatefulWidget {
  final UserRegistrationData registrationData;
  final String verificationType; // "phone" or "email"
  final String? verificationId; // Firebase verification ID (for phone)

  const OTPVerificationScreen({
    super.key,
    required this.registrationData,
    required this.verificationType,
    this.verificationId,
  });

  @override
  State<OTPVerificationScreen> createState() => _OTPVerificationScreenState();
}

class _OTPVerificationScreenState extends State<OTPVerificationScreen> {
  String otpCode = "";
  bool isLoading = false;
  final pinController = TextEditingController();
  final focusNode = FocusNode();

  @override
  void dispose() {
    pinController.dispose();
    focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 在build方法中创建Pinput主题
    final defaultPinTheme = PinTheme(
      width: 50,
      height: 60,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: AppColors.getBorderColor(context),
          width: 2,
        ),
        color: AppColors.getSurfaceColor(context),
        boxShadow: [
          BoxShadow(
            color: AppColors.getShadowColor(context),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      textStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.bold,
        color: AppColors.getTextPrimaryColor(context),
      ),
    );

    final focusedPinTheme = PinTheme(
      width: 50,
      height: 60,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: AppColors.primaryPink,
          width: 2.5,
        ),
        color: AppColors.getSurfaceColor(context),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryPink.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      textStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.bold,
        color: AppColors.primaryPink,
      ),
    );

    final submittedPinTheme = PinTheme(
      width: 50,
      height: 60,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: AppColors.success,
          width: 2,
        ),
        color: AppColors.success.withOpacity(0.1),
        boxShadow: [
          BoxShadow(
            color: AppColors.success.withOpacity(0.2),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      textStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.bold,
        color: AppColors.success,
      ),
    );

    final errorPinTheme = PinTheme(
      width: 50,
      height: 60,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: Colors.red,
          width: 2,
        ),
        color: Colors.red.withOpacity(0.1),
      ),
      textStyle: const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.bold,
        color: Colors.red,
      ),
    );

    return WillPopScope(
      onWillPop: () async {
        // 如果正在加载，阻止返回
        return !isLoading;
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            onPressed: isLoading ? null : () => Navigator.pop(context),
            icon: Icon(
              CupertinoIcons.back,
              color: AppColors.getTextPrimaryColor(context),
            ),
          ),
          title: Text(
            "Verification",
            style: TextStyle(
              color: AppColors.getTextPrimaryColor(context),
              fontWeight: FontWeight.w600,
            ),
          ),
          centerTitle: true,
        ),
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
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Success indicator (if verified)
                          if (widget.registrationData.isPhoneVerified &&
                                  widget.verificationType == "phone" ||
                              widget.registrationData.isEmailVerified &&
                                  widget.verificationType == "email")
                            Container(
                              margin: const EdgeInsets.only(bottom: 20),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.green.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                    color: Colors.green.withOpacity(0.3)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(CupertinoIcons.checkmark_circle_fill,
                                      color: Colors.green, size: 20),
                                  const SizedBox(width: 8),
                                  Text(
                                    "Verified successfully",
                                    style: TextStyle(
                                        color: Colors.green,
                                        fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),

                          // Icon
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [
                                  AppColors.primaryPink.withOpacity(0.1),
                                  AppColors.primaryPink.withOpacity(0.05),
                                ],
                              ),
                            ),
                            child: Icon(
                              widget.verificationType == "phone"
                                  ? Icons.phone_outlined
                                  : Icons.email_outlined,
                              size: 60,
                              color: AppColors.primaryPink,
                            ),
                          ),
                          const SizedBox(height: 30),

                          Text(
                            "Verify Your ${widget.verificationType == "phone" ? "Phone" : "Email"}",
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: AppColors.getTextPrimaryColor(context),
                            ),
                          ),
                          const SizedBox(height: 15),

                          Text(
                            "Enter the 6-digit code sent to\n${widget.verificationType == "phone" ? widget.registrationData.phoneNumber : widget.registrationData.email}",
                            style: TextStyle(
                              fontSize: 16,
                              color: AppColors.getTextSecondaryColor(context),
                              height: 1.5,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 40),

                          // Pinput OTP input
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 20),
                            child: Pinput(
                              controller: pinController,
                              focusNode: focusNode,
                              length: 6,
                              showCursor: true,
                              cursor: Container(
                                width: 2,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryPink,
                                  borderRadius: BorderRadius.circular(1),
                                ),
                              ),
                              defaultPinTheme: defaultPinTheme,
                              focusedPinTheme: focusedPinTheme,
                              submittedPinTheme: submittedPinTheme,
                              errorPinTheme: errorPinTheme,
                              pinputAutovalidateMode:
                                  PinputAutovalidateMode.onSubmit,
                              onCompleted: (value) {
                                setState(() {
                                  otpCode = value;
                                });
                                // 延迟一点时间让UI更新
                                Future.delayed(
                                    const Duration(milliseconds: 300), () {
                                  if (mounted) _verifyOTP();
                                });
                              },
                              onChanged: (value) {
                                setState(() {
                                  otpCode = value;
                                });
                              },
                              animationDuration:
                                  const Duration(milliseconds: 300),
                              animationCurve: Curves.easeInOut,
                              hapticFeedbackType:
                                  HapticFeedbackType.lightImpact,
                            ),
                          ),

                          const SizedBox(height: 20),

                          // Resend code
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                "Didn't receive the code? ",
                                style: TextStyle(
                                  color:
                                      AppColors.getTextSecondaryColor(context),
                                  fontSize: 14,
                                ),
                              ),
                              TextButton(
                                onPressed: isLoading ? null : _resendCode,
                                child: Text(
                                  "Resend",
                                  style: TextStyle(
                                    color: AppColors.primaryPink,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          // Clear button
                          if (otpCode.isNotEmpty)
                            TextButton(
                              onPressed: isLoading ? null : _clearOTPFields,
                              child: Text(
                                "Clear All",
                                style: TextStyle(
                                  color:
                                      AppColors.getTextSecondaryColor(context),
                                  fontSize: 14,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                  // Verify button
                  Container(
                    width: double.infinity,
                    height: 55,
                    decoration: BoxDecoration(
                      gradient: otpCode.length == 6
                          ? AppColors.primaryPinkGradient
                          : LinearGradient(
                              colors: [
                                Colors.grey.shade300,
                                Colors.grey.shade400
                              ],
                            ),
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: otpCode.length == 6
                          ? [
                              BoxShadow(
                                color: AppColors.primaryPink.withOpacity(0.4),
                                blurRadius: 15,
                                offset: const Offset(0, 8),
                              ),
                            ]
                          : [],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(30),
                        onTap: (isLoading || otpCode.length != 6)
                            ? null
                            : _verifyOTP,
                        child: Center(
                          child: isLoading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(
                                  "Verify Code",
                                  style: TextStyle(
                                    color: otpCode.length == 6
                                        ? Colors.white
                                        : Colors.grey.shade600,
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

  void _verifyOTP() async {
    if (otpCode.length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter complete OTP")),
      );
      return;
    }

    setState(() => isLoading = true);

    try {
      if (widget.verificationType == "phone") {
        // 手机验证 - 使用Firebase
        await _verifyPhoneOTP(otpCode);
      } else {
        // 邮箱验证 - 使用你的后端API
        await _verifyEmailOTP(otpCode);
      }
    } catch (e) {
      if (mounted) {
        // 显示错误效果
        pinController.clear();
        setState(() {
          otpCode = "";
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Verification failed: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  Future<void> _verifyPhoneOTP(String otp) async {
    final ap = Provider.of<AuthProvider>(context, listen: false);

    if (widget.verificationId == null) {
      throw Exception("Verification ID is missing");
    }

    // 修复：使用正确的回调函数签名
    ap.verifyOtp(
      context: context,
      verificationId: widget.verificationId!,
      userOtp: otp,
      registrationData: widget.registrationData,
      onSuccess: (updatedRegistrationData) {
      if (!mounted) return; // ← 加这个，页面已经跳走就不处理
        _navigateToNextStep(updatedRegistrationData);
      },
    );
  }

  Future<void> _verifyEmailOTP(String otp) async {
    final ap = Provider.of<AuthProvider>(context, listen: false);

    // 使用后端API验证邮箱OTP
    bool isValid = await ap.verifyEmailOtp(
      widget.registrationData.email!,
      otp,
    );

    if (isValid) {
      // 邮箱验证成功，创建更新后的注册数据
      final updatedRegistrationData = widget.registrationData.copyWith(
        isEmailVerified: true,
      );

      // 导航到下一步
      _navigateToNextStep(updatedRegistrationData);
    } else {
      throw Exception("Invalid OTP code");
    }
  }

  void _navigateToNextStep(UserRegistrationData updatedData) {
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => PasswordSetupScreen(
            registrationData: updatedData, // 使用更新后的数据
          ),
        ),
      );
    }
  }

  void _resendCode() async {
    if (isLoading) return;

    setState(() => isLoading = true);

    try {
      if (widget.verificationType == "phone") {
        // 重发手机验证码
        await _resendPhoneCode();
      } else {
        // 重发邮箱验证码
        await _resendEmailCode();
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Verification code resent successfully"),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Failed to resend code: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  Future<void> _resendPhoneCode() async {
    final ap = Provider.of<AuthProvider>(context, listen: false);

    // 重新发送手机验证码
    ap.signInWithPhone(
      context,
      widget.registrationData.phoneNumber!,
      registrationData: widget.registrationData,
    );
  }

  Future<void> _resendEmailCode() async {
    final ap = Provider.of<AuthProvider>(context, listen: false);

    // 重新发送邮箱验证码
    await ap.sendEmailVerification(widget.registrationData.email!);
  }

  // 清空所有OTP输入框
  void _clearOTPFields() {
    pinController.clear();
    setState(() {
      otpCode = "";
    });
    focusNode.requestFocus();
  }
}
