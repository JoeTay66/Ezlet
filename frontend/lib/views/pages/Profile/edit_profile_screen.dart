import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/services/secure_storage_service.dart';
import 'package:fyptest1/utils/auth_verifier.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  bool _isLoading = true;
  bool _isSaving = false;
  int? _userId;

  // 控制器
  final TextEditingController _usernameCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();

  // 国家选择
  String _selectedCountry = 'Malaysia';
  final List<String> _countries = [
    'Malaysia',
    'Singapore',
    'United States',
    'United Kingdom',
    'Australia',
    'China'
  ];

  // 保存初始数据，用于判断是否有改动
  Map<String, dynamic> _originalData = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _verifySecurity());
  }

  Future<void> _verifySecurity() async {
    final verified = await verifyIdentity(
      context,
      reason: 'Confirm your identity to edit profile',
    );
    if (verified) {
      _loadFullUserProfile();
    } else {
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadFullUserProfile() async {
    try {
      final session = await SecureStorageService.getUserSession();
      if (session == null || session['userId'] == null)
        throw Exception('No session found');

      _userId = session['userId'] as int;

      final userProfile = await ApiService.getUser(_userId!);

      _usernameCtrl.text = userProfile.username;
      _emailCtrl.text = userProfile.email;
      _phoneCtrl.text = userProfile.phoneNumber;

      String country = userProfile.country;
      if (country.isNotEmpty) {
        if (!_countries.contains(country)) {
          _countries.add(country);
        }
        _selectedCountry = country;
      }

      _originalData = {
        'username': _usernameCtrl.text,
        'email': _emailCtrl.text,
        'phone_number': _phoneCtrl.text,
        'country': _selectedCountry,
      };

      if (mounted) {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint('Load profile error: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error loading profile: $e'),
              backgroundColor: AppColors.error),
        );
      }
    }
  }

  // ⚠️ 核心修改：现在只检查 username 和 country 是否有改动
  bool get _hasChanges {
    if (_isLoading) return false;
    return _usernameCtrl.text.trim() != _originalData['username'] ||
        _selectedCountry != _originalData['country'];
  }

  Future<void> _saveProfile() async {
    FocusScope.of(context).unfocus();
    if (!_hasChanges || _userId == null) return;

    setState(() => _isSaving = true);

    try {
      // API调用依然发送完整信息，但只有 username 和 country 是用户真正能改的
      final result = await ApiService.updateUser(
        userId: _userId!,
        username: _usernameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        phoneNumber: _phoneCtrl.text.trim(),
        country: _selectedCountry,
      );

      if (result['user'] != null) {
        final currentSession = await SecureStorageService.getUserSession();
        final currentToken = currentSession?['securityToken'] ?? '';

        await SecureStorageService.storeUserSession(
          userId: _userId!,
          username: _usernameCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          securityToken: currentToken,
        );
      }

      if (mounted) {
        HapticFeedback.lightImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Profile updated successfully!'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(e.toString()), backgroundColor: AppColors.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: AppColors.getBackgroundColor(context),
        body: const Center(
            child: CircularProgressIndicator(color: AppColors.primaryPink)),
      );
    }

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: AppColors.getBackgroundColor(context),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          leading: IconButton(
            icon: Icon(CupertinoIcons.back,
                color: AppColors.getTextPrimaryColor(context)),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            'Edit Profile',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: AppColors.getTextPrimaryColor(context),
            ),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              // --- 头像部分 ---
              Center(
                child: Stack(
                  children: [
                    Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.primaryPink.withOpacity(0.1),
                        border: Border.all(
                            color: AppColors.primaryPink.withOpacity(0.2),
                            width: 2),
                      ),
                      child: Center(
                        child: Text(
                          _usernameCtrl.text.isNotEmpty
                              ? _usernameCtrl.text[0].toUpperCase()
                              : '?',
                          style: const TextStyle(
                              fontSize: 40,
                              fontWeight: FontWeight.w900,
                              color: AppColors.primaryPink),
                        ),
                      ),
                    ),

                  ],
                ),
              ),

              const SizedBox(height: 40),

              // --- 信息卡片 ---
              Container(
                decoration: BoxDecoration(
                  color: AppColors.getCardColor(context),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                      color:
                          AppColors.getDividerColor(context).withOpacity(0.5)),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.02),
                        blurRadius: 20,
                        offset: const Offset(0, 8)),
                  ],
                ),
                child: Column(
                  children: [
                    _buildFieldItem(
                      icon: CupertinoIcons.person_fill,
                      label: 'Username',
                      controller: _usernameCtrl,
                    ),
                    _buildDivider(),

                    // ⚠️ 将 Email 设为锁定状态
                    _buildFieldItem(
                      icon: CupertinoIcons.mail_solid,
                      label: 'Email',
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      isLocked: true,
                    ),
                    _buildDivider(),

                    // ⚠️ 将 Phone 设为锁定状态
                    _buildFieldItem(
                      icon: CupertinoIcons.phone_fill,
                      label: 'Phone Number',
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      isLocked: true,
                    ),
                    _buildDivider(),

                    _buildCountryItem(),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: _buildBottomBar(),
      ),
    );
  }

  // ⚠️ 核心修改：增加了 isLocked 参数
  Widget _buildFieldItem({
    required IconData icon,
    required String label,
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
    bool isLocked = false,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: isLocked
                    ? Colors.grey.withOpacity(0.1)
                    : AppColors.primaryPink.withOpacity(0.08),
                borderRadius: BorderRadius.circular(12)),
            child: Icon(icon,
                color: isLocked ? Colors.grey : AppColors.primaryPink,
                size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.getTextSecondaryColor(context)
                            .withOpacity(0.5))),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: controller,
                        keyboardType: keyboardType,
                        readOnly: isLocked, // 锁定后无法弹出键盘
                        onChanged: isLocked ? null : (_) => setState(() {}),
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            // 锁定后的文字变成灰色
                            color: isLocked
                                ? AppColors.getTextSecondaryColor(context)
                                    .withOpacity(0.6)
                                : AppColors.getTextPrimaryColor(context)),
                        decoration: const InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(vertical: 8),
                        ),
                      ),
                    ),
                    // 如果锁定，显示一个小锁头图标
                    if (isLocked)
                      Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: Icon(CupertinoIcons.lock_fill,
                            color: AppColors.getDividerColor(context),
                            size: 16),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCountryItem() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: AppColors.primaryPink.withOpacity(0.08),
                borderRadius: BorderRadius.circular(12)),
            child: const Icon(CupertinoIcons.globe,
                color: AppColors.primaryPink, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Country',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.getTextSecondaryColor(context)
                            .withOpacity(0.5))),
                DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedCountry,
                    isExpanded: true,
                    icon: Icon(CupertinoIcons.chevron_down,
                        color: AppColors.getTextSecondaryColor(context)
                            .withOpacity(0.3),
                        size: 14),
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.getTextPrimaryColor(context)),
                    items: _countries.map((String value) {
                      return DropdownMenuItem<String>(
                          value: value, child: Text(value));
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedCountry = val);
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Divider(
        height: 1,
        indent: 70,
        endIndent: 20,
        color: AppColors.getDividerColor(context).withOpacity(0.5));
  }

  Widget _buildBottomBar() {
    final active = _hasChanges && !_isSaving;
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 10,
                offset: const Offset(0, -5))
          ],
        ),
        child: SizedBox(
          height: 56,
          width: double.infinity,
          child: ElevatedButton(
            onPressed: active ? _saveProfile : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryPink,
              disabledBackgroundColor:
                  AppColors.getDividerColor(context).withOpacity(0.5),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              elevation: active ? 8 : 0,
              shadowColor: AppColors.primaryPink.withOpacity(0.4),
            ),
            child: _isSaving
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.5, color: Colors.white))
                : Text(
                    'Save',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: active ? Colors.white : Colors.grey),
                  ),
          ),
        ),
      ),
    );
  }
}
