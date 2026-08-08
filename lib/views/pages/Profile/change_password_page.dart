import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/services/secure_storage_service.dart';
import 'package:fyptest1/services/password_reset_service.dart';

class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage>
    with TickerProviderStateMixin {
  int? _userId;
  String _userEmail = '';

  final TextEditingController _newPassCtrl = TextEditingController();
  final TextEditingController _confirmPassCtrl = TextEditingController();

  bool _isLoading = false;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  double _passwordStrength = 0;
  Color _strengthColor = Colors.grey;
  String _strengthText = '';

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
        duration: const Duration(milliseconds: 500), vsync: this);
    _fadeAnimation = CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _fadeController.forward();
    _loadUser();
  }

  Future<void> _loadUser() async {
    final session = await SecureStorageService.getUserSession();
    if (session != null) {
      setState(() {
        _userId = session['userId'];
        _userEmail = session['email'] ?? '';
      });
    }
  }

  void _evaluatePassword(String pass) {
    setState(() {
      if (pass.isEmpty) {
        _passwordStrength = 0;
        _strengthText = '';
      } else if (pass.length < 6) {
        _passwordStrength = 0.2;
        _strengthColor = const Color(0xFFFF453A);
        _strengthText = 'Weak';
      } else if (pass.length < 8) {
        _passwordStrength = 0.45;
        _strengthColor = const Color(0xFFFF9F0A);
        _strengthText = 'Fair';
      } else {
        int complexity = (pass.contains(RegExp(r'[A-Z]')) ? 1 : 0) +
            (pass.contains(RegExp(r'[0-9]')) ? 1 : 0) +
            (pass.contains(RegExp(r'[!@#$%^&*()]')) ? 1 : 0);
        if (complexity >= 2) {
          _passwordStrength = 1.0;
          _strengthColor = const Color(0xFF30D158);
          _strengthText = 'Strong';
        } else {
          _passwordStrength = 0.7;
          _strengthColor = const Color(0xFF34C759);
          _strengthText = 'Good';
        }
      }
    });
  }

  Future<void> _submit() async {
    if (_newPassCtrl.text.length < 8) {
      _showResult(false, 'Too Short', 'Password must be at least 8 characters.');
      return;
    }
    if (_newPassCtrl.text != _confirmPassCtrl.text) {
      _showResult(false, 'Mismatch', 'Passwords do not match.');
      return;
    }
    setState(() => _isLoading = true);
    try {
      await ApiService.updateUser(userId: _userId!, password: _newPassCtrl.text);
      _showResult(true, 'Password Updated', 'Your password has been changed successfully.');
    } catch (e) {
      _showResult(false, 'Error', e.toString());
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _showResult(bool isSuccess, String title, String message) {
    HapticFeedback.heavyImpact();
    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black87,
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (context, _, __) => _ResultScreen(
        isSuccess: isSuccess,
        title: title,
        message: message,
        onContinue: () {
          Navigator.pop(context);
          if (isSuccess) Navigator.pop(context);
        },
      ),
    );
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _newPassCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.getBackgroundColor(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(CupertinoIcons.back,
              color: AppColors.getTextPrimaryColor(context)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Change Password',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 18,
            color: AppColors.getTextPrimaryColor(context),
          ),
        ),
      ),
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.primaryPink, Color(0xFFD6336C)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(CupertinoIcons.lock_fill,
                          color: Colors.white, size: 28),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Set New Password',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900)),
                          const SizedBox(height: 4),
                          Text(
                            'Create a strong, unique password.',
                            style: TextStyle(
                                color: Colors.white.withOpacity(0.8),
                                fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              // New Password
              Text('New Password',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.getTextSecondaryColor(context),
                      letterSpacing: 0.5)),
              const SizedBox(height: 10),
              _buildPasswordField(
                controller: _newPassCtrl,
                hint: 'Enter new password',
                isObscure: _obscureNew,
                onToggle: () => setState(() => _obscureNew = !_obscureNew),
                onChanged: _evaluatePassword,
              ),

              // Strength bar
              if (_newPassCtrl.text.isNotEmpty) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: _passwordStrength,
                          backgroundColor: Colors.grey.withOpacity(0.15),
                          color: _strengthColor,
                          minHeight: 6,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(_strengthText,
                        style: TextStyle(
                            color: _strengthColor,
                            fontSize: 12,
                            fontWeight: FontWeight.bold)),
                  ],
                ),
              ],

              const SizedBox(height: 24),

              // Confirm Password
              Text('Confirm Password',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.getTextSecondaryColor(context),
                      letterSpacing: 0.5)),
              const SizedBox(height: 10),
              _buildPasswordField(
                controller: _confirmPassCtrl,
                hint: 'Re-enter new password',
                isObscure: _obscureConfirm,
                onToggle: () =>
                    setState(() => _obscureConfirm = !_obscureConfirm),
              ),

              const SizedBox(height: 40),

              // Submit
              SizedBox(
                width: double.infinity,
                height: 58,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryPink,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18)),
                    elevation: 0,
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('Update Password',
                          style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: Colors.white)),
                ),
              ),

              const SizedBox(height: 20),
            
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required String hint,
    required bool isObscure,
    required VoidCallback onToggle,
    ValueChanged<String>? onChanged,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.getCardColor(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: AppColors.getDividerColor(context).withOpacity(0.6),
            width: 1.5),
      ),
      child: TextField(
        controller: controller,
        obscureText: isObscure,
        onChanged: onChanged,
        style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.getTextPrimaryColor(context),
            letterSpacing: isObscure ? 4 : 0),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
              color: AppColors.getTextSecondaryColor(context).withOpacity(0.5),
              fontWeight: FontWeight.normal,
              letterSpacing: 0),
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          suffixIcon: IconButton(
            icon: Icon(
              isObscure
                  ? CupertinoIcons.eye_slash_fill
                  : CupertinoIcons.eye_solid,
              color: AppColors.getTextSecondaryColor(context),
              size: 20,
            ),
            onPressed: onToggle,
          ),
        ),
      ),
    );
  }
}

// ─── Shared Result Screen ───────────────────────────────────────────────────
class _ResultScreen extends StatelessWidget {
  final bool isSuccess;
  final String title;
  final String message;
  final VoidCallback onContinue;

  const _ResultScreen({
    required this.isSuccess,
    required this.title,
    required this.message,
    required this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    final mainColor =
        isSuccess ? const Color(0xFFA8FF60) : const Color(0xFFFF4D4D);
    final bgColors = isSuccess
        ? [const Color(0xFF1B4332), const Color(0xFF081C15)]
        : [const Color(0xFF6D1F2C), const Color(0xFF4A1625)];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        width: double.infinity,
        decoration: BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: bgColors)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
                isSuccess
                    ? 'assets/correct.png'
                    : 'assets/exclamationMark.png',
                width: 240,
                height: 240),
            const SizedBox(height: 20),
            Text(title.toUpperCase(),
                style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: mainColor)),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Text(message,
                  textAlign: TextAlign.center,
                  style:
                      const TextStyle(color: Colors.white, fontSize: 15)),
            ),
            const SizedBox(height: 60),
            ElevatedButton(
              onPressed: onContinue,
              style: ElevatedButton.styleFrom(
                  backgroundColor: mainColor,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 80, vertical: 15),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30))),
              child: const Text('CONTINUE',
                  style: TextStyle(
                      color: Colors.black, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}