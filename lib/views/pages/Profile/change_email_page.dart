import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/services/secure_storage_service.dart';

class ChangeEmailPage extends StatefulWidget {
  const ChangeEmailPage({super.key});

  @override
  State<ChangeEmailPage> createState() => _ChangeEmailPageState();
}

class _ChangeEmailPageState extends State<ChangeEmailPage>
    with TickerProviderStateMixin {
  int? _userId;

  final TextEditingController _emailCtrl = TextEditingController();
  int _step = 1; // 1 = enter email, 2 = awaiting verification
  bool _isLoading = false;

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  late AnimationController _slideController;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
        duration: const Duration(milliseconds: 500), vsync: this);
    _fadeAnimation =
        CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _slideController = AnimationController(
        duration: const Duration(milliseconds: 400), vsync: this);
    _slideAnimation = Tween<Offset>(
            begin: const Offset(1, 0), end: Offset.zero)
        .animate(CurvedAnimation(
            parent: _slideController, curve: Curves.easeOutCubic));
    _fadeController.forward();
    _loadUser();
  }

  Future<void> _loadUser() async {
    final session = await SecureStorageService.getUserSession();
    if (session != null) {
      setState(() => _userId = session['userId']);
    }
  }

  Future<void> _sendVerification() async {
    final email = _emailCtrl.text.trim();
    
    setState(() => _isLoading = true);
    try {
      final check =
          await ApiService.checkUserDataAvailability(email: email);
      if (check['has_conflicts'] == true) {
        _showResult(false, 'Already In Use',
            'This email is already linked to another account.');
        setState(() => _isLoading = false);
        return;
      }
      await ApiService.sendVerificationEmail(email: email);
      setState(() {
        _isLoading = false;
        _step = 2;
      });
      _slideController.forward(from: 0);
    } catch (e) {
      setState(() => _isLoading = false);
      _showResult(false, 'Error', e.toString());
    }
  }

  Future<void> _checkVerified() async {
    setState(() => _isLoading = true);
    try {
      final status = await ApiService.checkVerificationStatus(
          email: _emailCtrl.text.trim());
      if (status['verified'] != true) {
        _showResult(false, 'Not Verified Yet',
            'Please click the link in your email inbox first, then try again.');
        setState(() => _isLoading = false);
        return;
      }
      await ApiService.updateUser(
          userId: _userId!, email: _emailCtrl.text.trim());
      _showResult(true, 'Email Updated',
          'Your email address has been updated successfully.');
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
    _slideController.dispose();
    _emailCtrl.dispose();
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
            if (_step == 2) {
              setState(() {
                _step = 1;
                _slideController.reset();
              });
            } else {
              Navigator.pop(context);
            }
          },
        ),
        title: Text(
          'Change Email',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 18,
            color: AppColors.getTextPrimaryColor(context),
          ),
        ),
      ),
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: _step == 1 ? _buildStep1() : _buildStep2(),
      ),
    );
  }

  Widget _buildStep1() {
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
                colors: [Color(0xFF0A84FF), Color(0xFF0055D4)],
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
                  child: const Icon(CupertinoIcons.mail_solid,
                      color: Colors.white, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Update Email Address',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900)),
                      const SizedBox(height: 4),
                      Text(
                        'A verification link will be sent to your new email.',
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

          // Step progress
          _buildStepProgress(1),

          const SizedBox(height: 32),

          Text('New Gmail Address',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.getTextSecondaryColor(context),
                  letterSpacing: 0.5)),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: AppColors.getCardColor(context),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: AppColors.getDividerColor(context).withOpacity(0.6),
                  width: 1.5),
            ),
            child: TextField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.getTextPrimaryColor(context)),
              decoration: InputDecoration(
                hintText: 'example@gmail.com',
                hintStyle: TextStyle(
                    color: AppColors.getTextSecondaryColor(context)
                        .withOpacity(0.5),
                    fontWeight: FontWeight.normal),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20, vertical: 18),
                prefixIcon: const Padding(
                  padding: EdgeInsets.only(left: 16, right: 10),
                  child: Icon(CupertinoIcons.at,
                      color: Color(0xFF0A84FF), size: 20),
                ),
                prefixIconConstraints:
                    const BoxConstraints(minWidth: 0, minHeight: 0),
              ),
            ),
          ),

          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF0A84FF).withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(CupertinoIcons.info_circle_fill,
                    color: Color(0xFF0A84FF), size: 16),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Only Gmail (@gmail.com) addresses are supported.',
                    style: TextStyle(
                        fontSize: 12,
                        color: AppColors.getTextSecondaryColor(context),
                        height: 1.4),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 40),

          SizedBox(
            width: double.infinity,
            height: 58,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _sendVerification,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0A84FF),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18)),
                elevation: 0,
              ),
              child: _isLoading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(CupertinoIcons.paperplane_fill,
                            color: Colors.white, size: 18),
                        SizedBox(width: 10),
                        Text('Send Verification Link',
                            style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: Colors.white)),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep2() {
    return SlideTransition(
      position: _slideAnimation,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0A84FF), Color(0xFF0055D4)],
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
                    child: const Icon(CupertinoIcons.checkmark_circle_fill,
                        color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 16),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Check Your Inbox',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w900)),
                        SizedBox(height: 4),
                        Text(
                          'Click the link we sent, then come back here.',
                          style: TextStyle(
                              color: Colors.white, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 32),

            _buildStepProgress(2),

            const SizedBox(height: 40),

            // Email display
            Center(
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A84FF).withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(CupertinoIcons.paperplane_fill,
                        color: Color(0xFF0A84FF), size: 40),
                  ),
                  const SizedBox(height: 20),
                  Text('Verification sent to',
                      style: TextStyle(
                          color: AppColors.getTextSecondaryColor(context),
                          fontSize: 14)),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A84FF).withOpacity(0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _emailCtrl.text,
                      style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0A84FF)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('Link expires in 15 minutes',
                      style: TextStyle(
                          color: AppColors.getTextSecondaryColor(context)
                              .withOpacity(0.6),
                          fontSize: 12)),
                ],
              ),
            ),

            const SizedBox(height: 40),

            SizedBox(
              width: double.infinity,
              height: 58,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _checkVerified,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0A84FF),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                  elevation: 0,
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Icon(CupertinoIcons.checkmark_alt,
                              color: Colors.white, size: 20),
                          SizedBox(width: 10),
                          Text("I've Verified My Email",
                              style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white)),
                        ],
                      ),
              ),
            ),

            const SizedBox(height: 16),

            Center(
              child: TextButton(
                onPressed: _isLoading ? null : _sendVerification,
                child: Text(
                  'Resend verification email',
                  style: TextStyle(
                      color: AppColors.getTextSecondaryColor(context),
                      fontSize: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepProgress(int step) {
    return Row(
      children: [
        _stepDot(1, step >= 1, 'Enter Email'),
        Expanded(
          child: Container(
            height: 2,
            color: step >= 2
                ? const Color(0xFF0A84FF)
                : Colors.grey.withOpacity(0.2),
          ),
        ),
        _stepDot(2, step >= 2, 'Verify'),
      ],
    );
  }

  Widget _stepDot(int num, bool active, String label) {
    return Column(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active
                ? const Color(0xFF0A84FF)
                : Colors.grey.withOpacity(0.15),
          ),
          child: Center(
            child: active
                ? const Icon(CupertinoIcons.checkmark, color: Colors.white, size: 14)
                : Text('$num',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppColors.getTextSecondaryColor(context),
                        fontSize: 13)),
          ),
        ),
        const SizedBox(height: 4),
        Text(label,
            style: TextStyle(
                fontSize: 11,
                color: active
                    ? const Color(0xFF0A84FF)
                    : AppColors.getTextSecondaryColor(context),
                fontWeight:
                    active ? FontWeight.bold : FontWeight.normal)),
      ],
    );
  }
}

// ─── Shared Result Screen ────────────────────────────────────────────────────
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
                isSuccess ? 'assets/correct.png' : 'assets/exclamationMark.png',
                width: 240,
                height: 240),
            const SizedBox(height: 20),
            Text(title.toUpperCase(),
                style: TextStyle(
                    fontSize: 26, fontWeight: FontWeight.w900, color: mainColor)),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Text(message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 15)),
            ),
            const SizedBox(height: 60),
            ElevatedButton(
              onPressed: onContinue,
              style: ElevatedButton.styleFrom(
                  backgroundColor: mainColor,
                  padding: const EdgeInsets.symmetric(horizontal: 80, vertical: 15),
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