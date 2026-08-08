import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/biometric_service.dart';
import 'package:fyptest1/services/secure_storage_service.dart';

class SecurityAuthenticationPage extends StatefulWidget {
  const SecurityAuthenticationPage({super.key});

  @override
  State<SecurityAuthenticationPage> createState() =>
      _SecurityAuthenticationPageState();
}

class _SecurityAuthenticationPageState
    extends State<SecurityAuthenticationPage> with TickerProviderStateMixin {
  String _paymentMethod = 'pin'; // ← changed default from 'biometric' to 'pin'
  bool _appLaunchBiometric = true;
  bool _isBiometricAvailable = false;
  bool _isLoading = true;

  late AnimationController _fadeCtrl;
  late AnimationController _slideCtrl;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _slideCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _slideCtrl, curve: Curves.easeOutCubic));
    _load();
  }

  Future<void> _load() async {
    final available = await BiometricService.isAvailable();
    final payMethod =
        await SecureStorageService.getPaymentAuthMethod() ?? 'pin'; // ← changed fallback from 'biometric' to 'pin'
    final appLaunch =
        await SecureStorageService.getAppLaunchBiometric() ?? true;

    setState(() {
      _isBiometricAvailable = available;
      _paymentMethod = available ? payMethod : 'pin';
      _appLaunchBiometric = available && appLaunch;
      _isLoading = false;
    });
    _fadeCtrl.forward();
    _slideCtrl.forward();
  }

  Future<void> _setPaymentMethod(String method) async {
    if (method == 'biometric' && !_isBiometricAvailable) return;
    HapticFeedback.selectionClick();
    setState(() => _paymentMethod = method);
    await SecureStorageService.setPaymentAuthMethod(method);
  }

  Future<void> _setAppLaunchBiometric(bool value) async {
    if (value && !_isBiometricAvailable) {
      _showUnavailableSnack();
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => _appLaunchBiometric = value);
    await SecureStorageService.setAppLaunchBiometric(value);
  }

  void _showUnavailableSnack() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Face ID is not available on this device.'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.primaryPink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    _slideCtrl.dispose();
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
          'Security Authentication',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 18,
            color: AppColors.getTextPrimaryColor(context),
          ),
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CupertinoActivityIndicator(color: AppColors.primaryPink))
          : FadeTransition(
              opacity: _fadeAnim,
              child: SlideTransition(
                position: _slideAnim,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
                  children: [
                    // ── Hero banner ──────────────────────────────────
                    _buildHeroBanner(),
                    const SizedBox(height: 28),

                    // ── App Launch ───────────────────────────────────
                    _buildSectionLabel('APP LAUNCH'),
                    const SizedBox(height: 10),
                    _buildCard([
                      _buildToggleRow(
                        icon: CupertinoIcons.lock_shield_fill,
                        title: 'Biometric on Launch',
                        subtitle: _appLaunchBiometric
                            ? 'Face ID enabled'
                            : 'Disabled',
                        value: _appLaunchBiometric,
                        onChanged: _setAppLaunchBiometric,
                      ),
                    ]),
                
                    const SizedBox(height: 24),

                    // ── Payments ─────────────────────────────────────
                    _buildSectionLabel('PAYMENTS & TRANSFERS'),
                    const SizedBox(height: 10),
                    _buildCard([
                      _buildChevronRow(
                        icon: CupertinoIcons.creditcard_fill,
                        title: 'Payment Verification',
                        subtitle: _paymentMethod == 'biometric'
                            ? 'Device biometric'
                            : '6-digit PIN',
                        onTap: _showPaymentMethodSheet,
                      ),
                    ]),

                    const SizedBox(height: 28),

                    // ── Info note ────────────────────────────────────
                    _buildInfoNote(),
                  ],
                ),
              ),
            ),
    );
  }

  // ─── Hero Banner ──────────────────────────────────────────────────────────
  Widget _buildHeroBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFF8E9B), AppColors.primaryPink, Color(0xFFD6336C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryPink.withOpacity(0.35),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(CupertinoIcons.lock_shield_fill,
                color: Colors.white, size: 30),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Security Authentication',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Choose how you verify your identity for app access and payments.',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.85),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── Section Label ────────────────────────────────────────────────────────
  Widget _buildSectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: AppColors.primaryPink.withOpacity(0.8),
          letterSpacing: 1.4,
        ),
      ),
    );
  }

  // ─── Card wrapper ─────────────────────────────────────────────────────────
  Widget _buildCard(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.getCardColor(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.primaryPink.withOpacity(0.15),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryPink.withOpacity(0.06),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(children: children),
    );
  }

  // ─── Toggle Row ───────────────────────────────────────────────────────────
  Widget _buildToggleRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primaryPink.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.primaryPink, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.getTextPrimaryColor(context))),
                const SizedBox(height: 2),
                Text(subtitle,
                    style: TextStyle(
                        fontSize: 12,
                        color: AppColors.getTextSecondaryColor(context))),
              ],
            ),
          ),
          CupertinoSwitch(
            value: value,
            onChanged: onChanged,
            activeColor: AppColors.primaryPink,
          ),
        ],
      ),
    );
  }

  // ─── Chevron Row ──────────────────────────────────────────────────────────
  Widget _buildChevronRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primaryPink.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: AppColors.primaryPink, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.getTextPrimaryColor(context))),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: TextStyle(
                            fontSize: 12,
                            color: AppColors.getTextSecondaryColor(context))),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primaryPink.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      subtitle == 'Device biometric' ||
                              subtitle == 'Gmail password'
                          ? subtitle == 'Gmail password'
                              ? 'Gmail'
                              : 'Face ID'
                          : 'PIN',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryPink),
                    ),
                    const SizedBox(width: 4),
                    Icon(CupertinoIcons.chevron_right,
                        size: 11, color: AppColors.primaryPink),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Info Note ────────────────────────────────────────────────────────────
  Widget _buildInfoNote() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primaryPink.withOpacity(0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: AppColors.primaryPink.withOpacity(0.2), width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(CupertinoIcons.info_circle_fill,
              color: AppColors.primaryPink.withOpacity(0.7), size: 16),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Biometric authentication uses your device\'s Face ID or Touch ID. No biometric data is stored by this app.',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.getTextSecondaryColor(context),
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Payment Method Sheet ─────────────────────────────────────────────────
  void _showPaymentMethodSheet() {
    HapticFeedback.selectionClick();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _PaymentMethodSheet(
        selected: _paymentMethod,
        isBiometricAvailable: _isBiometricAvailable,
        onSelect: (method) {
          Navigator.pop(context);
          _setPaymentMethod(method);
        },
      ),
    );
  }
}

// ─── Payment Method Bottom Sheet ─────────────────────────────────────────────
class _PaymentMethodSheet extends StatelessWidget {
  final String selected;
  final bool isBiometricAvailable;
  final ValueChanged<String> onSelect;

  const _PaymentMethodSheet({
    required this.selected,
    required this.isBiometricAvailable,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final cardBg = isDark ? const Color(0xFF2C2C2E) : const Color(0xFFFDF5F7);

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 44),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Handle
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.primaryPink.withOpacity(0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Title row
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primaryPink.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(CupertinoIcons.creditcard_fill,
                    color: AppColors.primaryPink, size: 20),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Payment Verification',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: AppColors.getTextPrimaryColor(context),
                    ),
                  ),
                  Text(
                    'Select how to confirm payments',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.getTextSecondaryColor(context),
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Options
          Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppColors.primaryPink.withOpacity(0.12),
                width: 1.5,
              ),
            ),
            child: Column(
              children: [
                _MethodTile(
                  icon: Icons.face,
                  title: 'Device Biometric',
                  subtitle: 'Use Face ID or Touch ID on this device',
                  badge: isBiometricAvailable ? 'Available' : 'Not set up',
                  badgeColor: isBiometricAvailable
                      ? const Color(0xFF30D158)
                      : Colors.grey,
                  isSelected: selected == 'biometric',
                  isEnabled: isBiometricAvailable,
                  onTap: isBiometricAvailable
                      ? () => onSelect('biometric')
                      : null,
                ),
                Divider(
                  height: 1,
                  indent: 60,
                  endIndent: 20,
                  color: AppColors.primaryPink.withOpacity(0.1),
                ),
                _MethodTile(
                  icon: CupertinoIcons.lock_fill,
                  title: '6-digit PIN',
                  subtitle: 'Enter your secure transaction PIN',
                  badge: null,
                  badgeColor: Colors.transparent,
                  isSelected: selected == 'pin',
                  isEnabled: true,
                  onTap: () => onSelect('pin'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Bottom note
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.primaryPink.withOpacity(0.06),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(CupertinoIcons.shield_lefthalf_fill,
                    color: AppColors.primaryPink.withOpacity(0.6), size: 16),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Both methods are encrypted and secure. Your data never leaves your device.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.getTextSecondaryColor(context),
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Method Tile ──────────────────────────────────────────────────────────────
class _MethodTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? badge;
  final Color badgeColor;
  final bool isSelected;
  final bool isEnabled;
  final VoidCallback? onTap;

  const _MethodTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.badgeColor,
    required this.isSelected,
    required this.isEnabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap != null
            ? () {
                HapticFeedback.selectionClick();
                onTap!();
              }
            : null,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          child: Row(
            children: [
              // Radio
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected
                        ? AppColors.primaryPink
                        : Colors.grey.withOpacity(0.4),
                    width: 2,
                  ),
                  color: isSelected
                      ? AppColors.primaryPink
                      : Colors.transparent,
                ),
                child: isSelected
                    ? const Icon(Icons.check, color: Colors.white, size: 13)
                    : null,
              ),
              const SizedBox(width: 14),

              // Icon
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: isEnabled
                      ? AppColors.primaryPink.withOpacity(0.1)
                      : Colors.grey.withOpacity(0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon,
                    color: isEnabled
                        ? AppColors.primaryPink
                        : Colors.grey.withOpacity(0.4),
                    size: 18),
              ),
              const SizedBox(width: 12),

              // Text
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: isEnabled
                                ? AppColors.getTextPrimaryColor(context)
                                : Colors.grey.withOpacity(0.5),
                          ),
                        ),
                        if (badge != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: badgeColor.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              badge!,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: badgeColor,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: isEnabled
                            ? AppColors.getTextSecondaryColor(context)
                            : Colors.grey.withOpacity(0.4),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}