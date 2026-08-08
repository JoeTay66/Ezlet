// lib/views/pages/Profile/security_settings_screen.dart
//
// This screen is now a hub that navigates to individual pages for each
// security/contact action. All bottom-sheet flows have been replaced with
// standalone pages.

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/services/biometric_service.dart';
import 'package:fyptest1/services/secure_storage_service.dart';
import 'package:fyptest1/views/pages/Profile/security_authentication_page.dart';
import 'package:fyptest1/utils/auth_verifier.dart';

// Import the new standalone pages
import 'change_password_page.dart';
import 'change_pin_page.dart';
import 'change_email_page.dart';
import 'change_phone_page.dart';
import 'account_verification_page.dart';

class SecuritySettingsScreen extends StatefulWidget {
  const SecuritySettingsScreen({super.key});

  @override
  State<SecuritySettingsScreen> createState() => _SecuritySettingsScreenState();
}

class _SecuritySettingsScreenState extends State<SecuritySettingsScreen>
    with TickerProviderStateMixin {
  String _currentEmail = '';
  String _currentPhone = '';
  bool _isVerified = false; // TODO: load from backend/storage

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
        duration: const Duration(milliseconds: 500), vsync: this);
    _fadeAnimation =
        CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _fadeController.forward();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    try {
      final session = await SecureStorageService.getUserSession();
      final isFaceEnrolled = await SecureStorageService.isFaceEnrolled();
      if (session != null) {
        setState(() {
          _currentEmail = session['email'] ?? '';
          _isVerified = isFaceEnrolled;
        });

        try {
          final user = await ApiService.getUser(session['userId']);
          setState(() {
            _currentPhone = user.phoneNumber;
            _currentEmail = user.email; // ✅ 加这行，从后端拿最新 email
          });
        } catch (e) {
          debugPrint('Failed to load phone: $e');
        }
      }
    } catch (e) {
      debugPrint('Failed to load user data: $e');
    }
  }

  Future<void> _secureNavigate(Widget page) async {
    HapticFeedback.selectionClick();

    final isVerified = await verifyIdentity(
      context,
      reason: 'Confirm your identity to access security settings',
    );

    if (isVerified && mounted) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => page))
          .then((_) => _loadUserData());
    }
  }

  void _navigate(Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page))
        .then((_) => _loadUserData());
  }

  @override
  void dispose() {
    _fadeController.dispose();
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
          'Security',
          style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 18,
              color: AppColors.getTextPrimaryColor(context)),
        ),
      ),
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            // ── Account Verification ─────────────────────────────────────
            _buildSectionLabel('ACCOUNT VERIFICATION'),
            const SizedBox(height: 12),
            _buildVerificationCard(),

            const SizedBox(height: 32),

            // ── App Security ─────────────────────────────────────────────
            _buildSectionLabel('APP SECURITY'),
            const SizedBox(height: 12),
            _buildCard([
              _buildRow(
                icon: CupertinoIcons.lock_fill,
                iconColor: AppColors.primaryPink,
                title: 'Change Password',
                subtitle: 'Update your account login password',
                onTap: () => _secureNavigate(const ChangePasswordPage()),
              ),
              _buildDivider(),
              _buildRow(
                icon: CupertinoIcons.padlock_solid,
                iconColor: const Color(0xFF5E5CE6),
                title: 'Change App PIN',
                subtitle: 'Update 6-digit transaction PIN',
                onTap: () => _navigate(const ChangePinPage()),
              ),
              _buildDivider(),
              _buildRow(
                icon: CupertinoIcons.lock_shield_fill,
                iconColor: const Color(0xFF0A84FF),
                title: 'Security Authentication',
                subtitle: 'Face ID or PIN',
                onTap: () => _navigate(const SecurityAuthenticationPage()),
              ),
            ]),

            const SizedBox(height: 32),

            // ── Contact Information ──────────────────────────────────────
            _buildSectionLabel('CONTACT INFORMATION'),
            const SizedBox(height: 12),
            _buildCard([
              _buildRow(
                icon: CupertinoIcons.mail_solid,
                iconColor: const Color(0xFF0A84FF),
                title: 'Update Email',
                subtitle: _currentEmail.isNotEmpty
                    ? _maskEmail(_currentEmail)
                    : 'No email set',
                onTap: () => _secureNavigate(const ChangeEmailPage()),
              ),
              _buildDivider(),
              _buildRow(
                icon: CupertinoIcons.device_phone_portrait,
                iconColor: const Color(0xFF30D158),
                title: 'Update Phone Number',
                subtitle: _currentPhone.isNotEmpty
                    ? _currentPhone
                    : 'No phone number set',
                onTap: () => _secureNavigate(const ChangePhonePage()),
              ),
            ]),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  // ─── Verification Card ───────────────────────────────────────────────────
  Widget _buildVerificationCard() {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        _navigate(const AccountVerificationPage());
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: _isVerified
              ? const LinearGradient(
                  colors: [Color(0xFF30D158), Color(0xFF1A7F35)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight)
              : LinearGradient(colors: [
                  const Color(0xFFFF9F0A).withOpacity(0.15),
                  const Color(0xFFCC6F00).withOpacity(0.08),
                ], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: _isVerified
                ? Colors.transparent
                : const Color(0xFFFF9F0A).withOpacity(0.4),
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _isVerified
                    ? Colors.white.withOpacity(0.2)
                    : const Color(0xFFFF9F0A).withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(
                _isVerified
                    ? CupertinoIcons.checkmark_shield_fill
                    : CupertinoIcons.person_crop_circle_badge_checkmark,
                color: _isVerified ? Colors.white : const Color(0xFFFF9F0A),
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isVerified ? 'Account Verified' : 'Verify Your Account',
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: _isVerified
                            ? Colors.white
                            : AppColors.getTextPrimaryColor(context)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _isVerified
                        ? 'Your identity has been confirmed via Face ID.'
                        : 'Scan your face to unlock higher limits & premium features.',
                    style: TextStyle(
                        fontSize: 13,
                        color: _isVerified
                            ? Colors.white.withOpacity(0.85)
                            : AppColors.getTextSecondaryColor(context),
                        height: 1.4),
                  ),
                  if (!_isVerified) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF9F0A),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Verify Now',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              CupertinoIcons.chevron_right,
              color: _isVerified
                  ? Colors.white.withOpacity(0.7)
                  : Colors.grey.withOpacity(0.4),
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────────
  Widget _buildSectionLabel(String label) {
    return Text(
      label,
      style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: AppColors.getTextSecondaryColor(context).withOpacity(0.6),
          letterSpacing: 1.2),
    );
  }

  Widget _buildCard(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.getCardColor(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
            color: AppColors.getDividerColor(context).withOpacity(0.5)),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildDivider() => Divider(
        height: 1,
        indent: 72,
        endIndent: 20,
        color: AppColors.getDividerColor(context).withOpacity(0.5),
      );

  Widget _buildRow({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: iconColor.withOpacity(0.1), shape: BoxShape.circle),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.getTextPrimaryColor(context))),
                    const SizedBox(height: 3),
                    Text(subtitle,
                        style: TextStyle(
                            fontSize: 13,
                            color: AppColors.getTextSecondaryColor(context))),
                  ],
                ),
              ),
              Icon(CupertinoIcons.chevron_right,
                  color: Colors.grey.withOpacity(0.4), size: 18),
            ],
          ),
        ),
      ),
    );
  }

  String _maskEmail(String email) {
    if (!email.contains('@')) return email;
    final parts = email.split('@');
    final name = parts[0];
    final masked = name.length <= 3
        ? '${name[0]}***'
        : '${name.substring(0, 2)}***${name[name.length - 1]}';
    return '$masked@${parts[1]}';
  }
}
