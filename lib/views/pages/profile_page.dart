import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/views/pages/Profile/edit_profile_screen.dart';
import 'package:fyptest1/views/pages/Profile/saved_cards_screen.dart';
import 'package:fyptest1/views/pages/Profile/security_settings_screen.dart';
import 'package:fyptest1/views/pages/Profile/transfer_limits_screen.dart';
import 'package:provider/provider.dart';
import 'package:fyptest1/provider/auth_provider.dart';
import 'package:fyptest1/services/secure_storage_service.dart';
import 'package:fyptest1/services/auth_service.dart';
import 'package:fyptest1/screens/auth/auth_choice_screen.dart';
import 'package:fyptest1/models/user_models.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/data/notifiers.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage>
    with TickerProviderStateMixin {
  UserSession? userSession;
  bool isLoading = true;

  String _phoneNumber = '';
  DateTime? _accountCreatedAt;
  String _country = 'Malaysia';

  late AnimationController _fadeController;
  late AnimationController _slideController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _loadUserData();
  }

  void _initAnimations() {
    _fadeController = AnimationController(
        duration: const Duration(milliseconds: 800), vsync: this);
    _slideController = AnimationController(
        duration: const Duration(milliseconds: 800), vsync: this);

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(parent: _fadeController, curve: Curves.easeOutCubic));
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.1), end: Offset.zero).animate(
            CurvedAnimation(
                parent: _slideController, curve: Curves.easeOutCubic));
  }

  Future<void> _loadUserData() async {
    try {
      setState(() => isLoading = true);
      final session = await SecureStorageService.getUserSession();

      if (session != null && session['userId'] != null) {
        // 从后端拉取最新、最全的 User 数据
        final userProfile = await ApiService.getUser(session['userId']);

        setState(() {
          // 基础信息用于头部显示
          userSession = UserSession(
            userId: userProfile.id,
            username: userProfile.username,
            email: userProfile.email,
            securityToken: session['securityToken'] ?? '',
            lastLogin: session['lastLogin'] as DateTime?,
          );

          // 🌟 保存额外信息，增强了对 Null 和空字符串的处理
          _phoneNumber = userProfile.phoneNumber ?? '';
          _accountCreatedAt = userProfile.createdAt;
          _country = userProfile.country ?? 'Malaysia';

          isLoading = false;
        });

        _fadeController.forward();
        _slideController.forward();
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      debugPrint('Error loading user data from API: $e');
      try {
        final localSession = await AuthService.getCurrentSession();
        setState(() {
          userSession = localSession;
          isLoading = false;
        });
      } catch (innerE) {
        setState(() => isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.getBackgroundColor(context),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryPink))
          : CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                _buildSliverHeader(),
                SliverToBoxAdapter(
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: SlideTransition(
                      position: _slideAnimation,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24.0, vertical: 32.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildSectionTitle('FINANCE & CARDS'),
                            _buildMenuCardGroup([
                              _buildMenuRow(
                                icon: CupertinoIcons.creditcard_fill,
                                color: const Color(0xFF5E5CE6),
                                title: 'Saved Cards & Banks',
                                onTap: () {
                                  HapticFeedback.lightImpact();
                                  Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (_) =>
                                              const SavedCardsScreen()));
                                },
                              ),
                              _buildMenuRow(
                                icon: CupertinoIcons.slider_horizontal_3,
                                color: const Color(0xFFFF9F0A),
                                title: 'Transfer Limits',
                                onTap: () {
                                  HapticFeedback.lightImpact();
                                  Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (_) =>
                                              const TransferLimitsScreen()));
                                },
                                isLast: true,
                              ),
                            ]),
                            const SizedBox(height: 32),
                            _buildSectionTitle('SECURITY & SETTINGS'),
                            _buildMenuCardGroup([
                              _buildMenuRow(
                                icon: CupertinoIcons.shield_fill,
                                color: AppColors.primaryPink,
                                title: 'Security Settings',
                                onTap: () {
                                  HapticFeedback.lightImpact();
                                  Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                              builder: (_) =>
                                                  const SecuritySettingsScreen()))
                                      .then((saved) {
                                    if (saved == true) _loadUserData();
                                  });
                                },
                              ),
                              _buildMenuRow(
                                icon: CupertinoIcons.info_circle_fill,
                                color: const Color(0xFF8E8E93),
                                title: 'Account Information',
                                onTap: () => _showAccountInfoDialog(),
                                isLast: true,
                              ),
                            ]),
                            const SizedBox(height: 48),
                            _buildGhostLogoutButton(),
                            const SizedBox(height: 40),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildSliverHeader() {
    return SliverAppBar(
      expandedHeight: 240,
      floating: false,
      pinned: true,
      backgroundColor: AppColors.primaryPink,
      elevation: 0,
      stretch: true,
      flexibleSpace: FlexibleSpaceBar(
        stretchModes: const [StretchMode.zoomBackground],
        background: Stack(
          fit: StackFit.expand,
          children: [
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFFFF8E9B),
                    AppColors.primaryPink,
                    Color(0xFFD6336C)
                  ],
                ),
              ),
            ),
            Positioned(
              top: -50,
              right: -50,
              child: Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.1)),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(height: 20),
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 20,
                              offset: const Offset(0, 10))
                        ],
                      ),
                      child: Center(
                        child: Text(
                          userSession?.username != null &&
                                  userSession!.username.isNotEmpty
                              ? userSession!.username[0].toUpperCase()
                              : '?',
                          style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w900,
                              color: AppColors.primaryPink),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      userSession?.username ?? 'Unknown',
                      style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: 0.5),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      userSession?.email ?? 'No email provided',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Colors.white.withOpacity(0.8)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      leading: Padding(
        padding: const EdgeInsets.all(8.0),
        child: IconButton(
          icon: const Icon(CupertinoIcons.back, color: Colors.white, size: 24),
          onPressed: () {
            HapticFeedback.lightImpact();
            selectedPageNotifier.value = 0;
            Navigator.pop(context);
          },
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 16.0, top: 8.0, bottom: 8.0),
          child: TextButton.icon(
            onPressed: () {
              HapticFeedback.lightImpact();
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const EditProfileScreen())).then((saved) {
                if (saved == true) _loadUserData();
              });
            },
            style: TextButton.styleFrom(
              backgroundColor: Colors.white.withOpacity(0.2),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
            ),
            icon: const Icon(CupertinoIcons.pencil,
                color: Colors.white, size: 16),
            label: const Text('Edit',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );
  }

  // ── UI Helpers ────────────────────────────────────────────────────────────
  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: AppColors.getTextSecondaryColor(context).withOpacity(0.6),
          letterSpacing: 1.5,
        ),
      ),
    );
  }

  Widget _buildMenuCardGroup(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.getCardColor(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
            color: AppColors.getDividerColor(context).withOpacity(0.5)),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 15,
              offset: const Offset(0, 5)),
        ],
      ),
      child: Column(children: children),
    );
  }

  Widget _buildMenuRow({
    required IconData icon,
    required Color color,
    required String title,
    required VoidCallback onTap,
    bool isLast = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: isLast
            ? const BorderRadius.vertical(bottom: Radius.circular(24))
            : BorderRadius.zero,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                        color: color.withOpacity(0.1), shape: BoxShape.circle),
                    child: Icon(icon, color: color, size: 20),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.getTextPrimaryColor(context)),
                    ),
                  ),
                  Icon(CupertinoIcons.chevron_right,
                      color: Colors.grey.withOpacity(0.4), size: 18),
                ],
              ),
            ),
            if (!isLast)
              Divider(
                  height: 1,
                  indent: 68,
                  endIndent: 20,
                  color: AppColors.getDividerColor(context).withOpacity(0.5)),
          ],
        ),
      ),
    );
  }

  Widget _buildGhostLogoutButton() {
    return Center(
      child: TextButton(
        onPressed: () {
          HapticFeedback.mediumImpact();
          _showLogoutDialog(context);
        },
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(CupertinoIcons.square_arrow_right,
                color: Colors.redAccent, size: 20),
            SizedBox(width: 8),
            Text('Log Out Securely',
                style: TextStyle(
                    color: Colors.redAccent,
                    fontSize: 16,
                    fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }

  void _showAccountInfoDialog() {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: "Info",
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, _, __) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.getSurfaceColor(context),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(CupertinoIcons.info_circle_fill,
                    color: AppColors.info, size: 48),
                const SizedBox(height: 16),
                const Text("Account Info",
                    style:
                        TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                const SizedBox(height: 24),
                if (userSession != null) ...[
                  _buildInfoRow("Username", userSession!.username),
                  const SizedBox(height: 12),
                  _buildInfoRow("Email", userSession!.email),
                  const SizedBox(height: 12),

                  // 🌟 修复后的 Phone Number 显示
                  _buildInfoRow("Phone",
                      _phoneNumber.isNotEmpty ? _phoneNumber : "Not Set"),
                  const SizedBox(height: 12),

                  // 🌟 修复后的 账号创建日期 显示 (使用漂亮的格式 e.g., 15 Oct 2023)
                  if (_accountCreatedAt != null)
                    _buildInfoRow("Joined Date",
                        DateFormat('dd MMM yyyy').format(_accountCreatedAt!)),

                  // Last Login 保持不变
                  if (userSession!.lastLogin != null) ...[
                    const SizedBox(height: 12),
                    _buildInfoRow(
                        "Last Login", _formatDateTime(userSession!.lastLogin!)),
                  ],
                ],
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryPink,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        padding: const EdgeInsets.symmetric(vertical: 14)),
                    child: const Text("Close",
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: TextStyle(
                color: AppColors.getTextSecondaryColor(context),
                fontWeight: FontWeight.w600)),
        Text(value,
            style: TextStyle(
                color: AppColors.getTextPrimaryColor(context),
                fontWeight: FontWeight.w800)),
      ],
    );
  }

  String _formatDateTime(DateTime dateTime) {
    return DateFormat('dd MMM yyyy, HH:mm').format(dateTime);
  }

  void _showComingSoonDialog(String feature) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
                color: AppColors.getSurfaceColor(context),
                borderRadius: BorderRadius.circular(24)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        color: AppColors.gold.withOpacity(0.1),
                        shape: BoxShape.circle),
                    child: const Icon(Icons.construction,
                        color: AppColors.gold, size: 36)),
                const SizedBox(height: 20),
                Text("Coming Soon",
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: AppColors.getTextPrimaryColor(context))),
                const SizedBox(height: 12),
                Text("$feature will be available in a future update.",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: AppColors.getTextSecondaryColor(context),
                        height: 1.5)),
                const SizedBox(height: 24),
                SizedBox(
                    width: double.infinity,
                    child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        style: TextButton.styleFrom(
                            backgroundColor: Colors.grey.shade100,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16))),
                        child: const Text("Got it",
                            style: TextStyle(
                                color: Colors.black87,
                                fontWeight: FontWeight.bold)))),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
                color: AppColors.getSurfaceColor(context),
                borderRadius: BorderRadius.circular(24)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.1),
                        shape: BoxShape.circle),
                    child: const Icon(CupertinoIcons.square_arrow_right,
                        color: Colors.red, size: 36)),
                const SizedBox(height: 20),
                Text("Log Out",
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: AppColors.getTextPrimaryColor(context))),
                const SizedBox(height: 12),
                Text("Are you sure you want to log out of your account?",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: AppColors.getTextSecondaryColor(context),
                        height: 1.5)),
                const SizedBox(height: 32),
                Row(
                  children: [
                    Expanded(
                        child: TextButton(
                            onPressed: () => Navigator.pop(context),
                            style: TextButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14)),
                            child: Text("Cancel",
                                style: TextStyle(
                                    color: AppColors.getTextSecondaryColor(
                                        context),
                                    fontWeight: FontWeight.bold)))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: ElevatedButton(
                            onPressed: () {
                              Navigator.pop(context);
                              _performLogout(context);
                            },
                            style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16)),
                                elevation: 0),
                            child: const Text("Log Out",
                                style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold)))),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _performLogout(BuildContext context) async {
    try {
      showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => const Center(
              child: CircularProgressIndicator(color: AppColors.primaryPink)));

      await SecureStorageService.clearUserSession();

      try {
        await Provider.of<AuthProvider>(context, listen: false).signOut();
      } catch (e) {
        debugPrint('Firebase logout error: $e');
      }

      if (mounted) Navigator.pop(context);
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const AuthChoiceScreen()),
          (route) => false,
        );
      }
    } catch (e) {
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    super.dispose();
  }
}
