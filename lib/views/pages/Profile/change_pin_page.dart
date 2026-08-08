import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/secure_storage_service.dart';

class ChangePinPage extends StatefulWidget {
  const ChangePinPage({super.key});

  @override
  State<ChangePinPage> createState() => _ChangePinPageState();
}

class _ChangePinPageState extends State<ChangePinPage>
    with TickerProviderStateMixin {
  // 0 = verify current PIN, 1 = set new PIN
  int _step = 0;

  final TextEditingController _currentPinCtrl = TextEditingController();
  final TextEditingController _newPinCtrl = TextEditingController();
  final TextEditingController _confirmPinCtrl = TextEditingController();

  bool _isLoading = false;
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  String? _currentPinError;

  late AnimationController _slideController;
  late Animation<Offset> _slideAnimation;
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _slideController = AnimationController(
        duration: const Duration(milliseconds: 400), vsync: this);
    _slideAnimation = Tween<Offset>(
            begin: const Offset(1, 0), end: Offset.zero)
        .animate(
            CurvedAnimation(parent: _slideController, curve: Curves.easeOutCubic));
    _fadeController = AnimationController(
        duration: const Duration(milliseconds: 500), vsync: this);
    _fadeAnimation =
        CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _fadeController.forward();
  }

  Future<void> _verifyCurrentPin() async {
    if (_currentPinCtrl.text.length != 6) {
      setState(() => _currentPinError = 'PIN must be 6 digits.');
      return;
    }
    setState(() {
      _isLoading = true;
      _currentPinError = null;
    });
    final isValid =
        await SecureStorageService.verifyPIN(_currentPinCtrl.text.trim());
    setState(() => _isLoading = false);

    if (isValid) {
      setState(() => _step = 1);
      _slideController.forward(from: 0);
    } else {
      setState(() => _currentPinError = 'Incorrect PIN. Please try again.');
      HapticFeedback.heavyImpact();
    }
  }

  Future<void> _saveNewPin() async {
    if (_newPinCtrl.text.length != 6) {
      _showResult(false, 'Invalid PIN', 'PIN must be exactly 6 digits.');
      return;
    }
    if (_newPinCtrl.text != _confirmPinCtrl.text) {
      _showResult(false, 'Mismatch', 'PINs do not match.');
      return;
    }
    setState(() => _isLoading = true);
    try {
      await SecureStorageService.storePIN(_newPinCtrl.text.trim());
      _showResult(true, 'PIN Updated', 'Your app PIN has been updated successfully.');
    } catch (e) {
      _showResult(false, 'Error', 'Failed to update PIN. Please try again.');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _forgotPin() {
    // Navigate to forgot PIN flow
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ForgotPinPage()),
    );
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
    _slideController.dispose();
    _fadeController.dispose();
    _currentPinCtrl.dispose();
    _newPinCtrl.dispose();
    _confirmPinCtrl.dispose();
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
          onPressed: () {
            if (_step == 1) {
              setState(() {
                _step = 0;
                _newPinCtrl.clear();
                _confirmPinCtrl.clear();
              });
            } else {
              Navigator.pop(context);
            }
          },
        ),
        title: Text(
          'Change App PIN',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 18,
            color: AppColors.getTextPrimaryColor(context),
          ),
        ),
      ),
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: _step == 0 ? _buildVerifyStep() : _buildNewPinStep(),
      ),
    );
  }

  Widget _buildVerifyStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF5E5CE6), Color(0xFF3634A3)],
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
                  child: const Icon(CupertinoIcons.padlock_solid,
                      color: Colors.white, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Verify Current PIN',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900)),
                      const SizedBox(height: 4),
                      Text(
                        'Enter your existing 6-digit PIN to continue.',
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

          // Step indicator
          _buildStepIndicator(currentStep: 0),

          const SizedBox(height: 32),

          Text('Current PIN',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.getTextSecondaryColor(context),
                  letterSpacing: 0.5)),
          const SizedBox(height: 10),
          _buildPinField(
            controller: _currentPinCtrl,
            hint: '● ● ● ● ● ●',
            isObscure: _obscureCurrent,
            onToggle: () =>
                setState(() => _obscureCurrent = !_obscureCurrent),
            hasError: _currentPinError != null,
          ),
          if (_currentPinError != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(CupertinoIcons.exclamationmark_circle_fill,
                    color: Color(0xFFFF453A), size: 14),
                const SizedBox(width: 6),
                Text(_currentPinError!,
                    style: const TextStyle(
                        color: Color(0xFFFF453A),
                        fontSize: 13,
                        fontWeight: FontWeight.w500)),
              ],
            ),
          ],

          const SizedBox(height: 40),

          SizedBox(
            width: double.infinity,
            height: 58,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _verifyCurrentPin,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF5E5CE6),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18)),
                elevation: 0,
              ),
              child: _isLoading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text('Continue',
                      style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNewPinStep() {
    return SlideTransition(
      position: _slideAnimation,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF5E5CE6), Color(0xFF3634A3)],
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
                    child: const Icon(CupertinoIcons.checkmark_shield_fill,
                        color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Set New PIN',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w900)),
                        const SizedBox(height: 4),
                        Text(
                          'Choose a new 6-digit security PIN.',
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

            _buildStepIndicator(currentStep: 1),

            const SizedBox(height: 32),

            Text('New PIN',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.getTextSecondaryColor(context),
                    letterSpacing: 0.5)),
            const SizedBox(height: 10),
            _buildPinField(
              controller: _newPinCtrl,
              hint: '● ● ● ● ● ●',
              isObscure: _obscureNew,
              onToggle: () => setState(() => _obscureNew = !_obscureNew),
            ),

            const SizedBox(height: 24),

            Text('Confirm New PIN',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.getTextSecondaryColor(context),
                    letterSpacing: 0.5)),
            const SizedBox(height: 10),
            _buildPinField(
              controller: _confirmPinCtrl,
              hint: '● ● ● ● ● ●',
              isObscure: _obscureConfirm,
              onToggle: () =>
                  setState(() => _obscureConfirm = !_obscureConfirm),
            ),

            const SizedBox(height: 40),

            SizedBox(
              width: double.infinity,
              height: 58,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _saveNewPin,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF5E5CE6),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                  elevation: 0,
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Save New PIN',
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepIndicator({required int currentStep}) {
    return Row(
      children: List.generate(2, (i) {
        final isActive = i <= currentStep;
        return Expanded(
          child: Row(
            children: [
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  height: 4,
                  decoration: BoxDecoration(
                    color: isActive
                        ? const Color(0xFF5E5CE6)
                        : Colors.grey.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              if (i < 1) const SizedBox(width: 8),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildPinField({
    required TextEditingController controller,
    required String hint,
    required bool isObscure,
    required VoidCallback onToggle,
    bool hasError = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.getCardColor(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasError
              ? const Color(0xFFFF453A)
              : AppColors.getDividerColor(context).withOpacity(0.6),
          width: 1.5,
        ),
      ),
      child: TextField(
        controller: controller,
        obscureText: isObscure,
        keyboardType: TextInputType.number,
        maxLength: 6,
        textAlign: TextAlign.center,
        style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.getTextPrimaryColor(context),
            letterSpacing: isObscure ? 12 : 8),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
              color: AppColors.getTextSecondaryColor(context).withOpacity(0.4),
              letterSpacing: 8,
              fontSize: 16),
          border: InputBorder.none,
          counterText: '',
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

// ─── Forgot PIN Page ────────────────────────────────────────────────────────
class ForgotPinPage extends StatefulWidget {
  const ForgotPinPage({super.key});

  @override
  State<ForgotPinPage> createState() => _ForgotPinPageState();
}

class _ForgotPinPageState extends State<ForgotPinPage> {
  final TextEditingController _newPinCtrl = TextEditingController();
  final TextEditingController _confirmPinCtrl = TextEditingController();
  bool _isLoading = false;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  Future<void> _resetPin() async {
    if (_newPinCtrl.text.length != 6) {
      _showResult(false, 'Invalid PIN', 'PIN must be exactly 6 digits.');
      return;
    }
    if (_newPinCtrl.text != _confirmPinCtrl.text) {
      _showResult(false, 'Mismatch', 'PINs do not match. Please try again.');
      return;
    }
    setState(() => _isLoading = true);
    try {
      await SecureStorageService.storePIN(_newPinCtrl.text.trim());
      _showResult(true, 'PIN Reset', 'Your app PIN has been reset successfully.');
    } catch (e) {
      _showResult(false, 'Error', 'Failed to reset PIN. Please try again.');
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
          if (isSuccess) {
            Navigator.pop(context); // pop ForgotPinPage
            Navigator.pop(context); // pop ChangePinPage
          }
        },
      ),
    );
  }

  @override
  void dispose() {
    _newPinCtrl.dispose();
    _confirmPinCtrl.dispose();
    super.dispose();
  }

  Widget _buildPinField({
    required TextEditingController controller,
    required String hint,
    required bool isObscure,
    required VoidCallback onToggle,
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
        keyboardType: TextInputType.number,
        maxLength: 6,
        textAlign: TextAlign.center,
        style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.getTextPrimaryColor(context),
            letterSpacing: isObscure ? 12 : 8),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
              color:
                  AppColors.getTextSecondaryColor(context).withOpacity(0.4),
              letterSpacing: 8,
              fontSize: 16),
          border: InputBorder.none,
          counterText: '',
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
          'Reset PIN',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 18,
            color: AppColors.getTextPrimaryColor(context),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFFFF9F0A).withOpacity(0.12),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                    color: const Color(0xFFFF9F0A).withOpacity(0.3),
                    width: 1.5),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF9F0A).withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(CupertinoIcons.exclamationmark_triangle_fill,
                        color: Color(0xFFFF9F0A), size: 26),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Reset Without Verification',
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFFFF9F0A))),
                        const SizedBox(height: 4),
                        Text(
                          'You are resetting the PIN without verification. Make sure you remember your account credentials.',
                          style: TextStyle(
                              fontSize: 12,
                              color: AppColors.getTextSecondaryColor(context),
                              height: 1.4),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 32),

            Text('New PIN',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.getTextSecondaryColor(context),
                    letterSpacing: 0.5)),
            const SizedBox(height: 10),
            _buildPinField(
              controller: _newPinCtrl,
              hint: '● ● ● ● ● ●',
              isObscure: _obscureNew,
              onToggle: () => setState(() => _obscureNew = !_obscureNew),
            ),

            const SizedBox(height: 24),

            Text('Confirm New PIN',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.getTextSecondaryColor(context),
                    letterSpacing: 0.5)),
            const SizedBox(height: 10),
            _buildPinField(
              controller: _confirmPinCtrl,
              hint: '● ● ● ● ● ●',
              isObscure: _obscureConfirm,
              onToggle: () =>
                  setState(() => _obscureConfirm = !_obscureConfirm),
            ),

            const SizedBox(height: 40),

            SizedBox(
              width: double.infinity,
              height: 58,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _resetPin,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF5E5CE6),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                  elevation: 0,
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Reset PIN',
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Colors.white)),
              ),
            ),
          ],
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