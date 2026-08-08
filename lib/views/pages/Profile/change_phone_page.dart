import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/services/secure_storage_service.dart';

// Supported countries
const _kCountries = [
  {
    'name': 'Malaysia',
    'code': '+60',
    'flag': 'assets/imagesF/MsiaFlag.jpg',
    'currency': 'MYR'
  },
  {
    'name': 'United States',
    'code': '+1',
    'flag': 'assets/imagesF/UsFlag.png',
    'currency': 'USD'
  },
  {
    'name': 'Singapore',
    'code': '+65',
    'flag': 'assets/imagesF/SgFlag.jpg',
    'currency': 'SGD'
  },
  {
    'name': 'Japan',
    'code': '+81',
    'flag': 'assets/imagesF/JapanFlag.jpg',
    'currency': 'JPY'
  },
  {
    'name': 'Hong Kong',
    'code': '+852',
    'flag': 'assets/imagesF/HKFlag.jpg',
    'currency': 'HKD'
  },
  {
    'name': 'Thailand',
    'code': '+66',
    'flag': 'assets/imagesF/ThdFlag.webp',
    'currency': 'THB'
  },
  {
    'name': 'Australia',
    'code': '+61',
    'flag': 'assets/imagesF/AustraliaFlag.jpg',
    'currency': 'AUD'
  },
  {
    'name': 'United Kingdom',
    'code': '+44',
    'flag': 'assets/imagesF/UKFlag.jpg',
    'currency': 'GBP'
  },
  {
    'name': 'Canada',
    'code': '+1',
    'flag': 'assets/imagesF/CanadaFlag.jpg',
    'currency': 'CAD'
  },
];

class ChangePhonePage extends StatefulWidget {
  const ChangePhonePage({super.key});

  @override
  State<ChangePhonePage> createState() => _ChangePhonePageState();
}

class _ChangePhonePageState extends State<ChangePhonePage>
    with TickerProviderStateMixin {
  int? _userId;
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _otpCtrl = TextEditingController();

  Map<String, dynamic> _selectedCountry = _kCountries[0];
  int _step = 1;
  bool _isLoading = false;
  String _verificationId = '';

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
    _slideAnimation = Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
        .animate(CurvedAnimation(
            parent: _slideController, curve: Curves.easeOutCubic));
    _fadeController.forward();
    _loadUser();
  }

  String _currentPhone = '';

  Future<void> _loadUser() async {
    final session = await SecureStorageService.getUserSession();
    if (session != null) {
      setState(() => _userId = session['userId']);

      // ← 加这段
      try {
        final user = await ApiService.getUser(session['userId']);
        setState(() => _currentPhone = user.phoneNumber);
      } catch (e) {
        print('Error loading user phone: $e');
      }
    }
  }

  String get _fullPhone =>
      '${_selectedCountry['code']}${_phoneCtrl.text.trim()}';

  Future<void> _sendOtp() async {
    if (_phoneCtrl.text.trim().isEmpty) {
      _showResult(false, 'Invalid', 'Please enter a phone number.');
      return;
    }
    setState(() => _isLoading = true);
    try {
      final check =
          await ApiService.checkUserDataAvailability(phoneNumber: _fullPhone);
      if (check['has_conflicts'] == true) {
        setState(() => _isLoading = false);
        _showResult(false, 'Already Registered',
            'This phone number is already linked to an account.');
        return;
      }
    } catch (e) {
      setState(() => _isLoading = false);
      _showResult(false, 'Error', 'Unable to check phone availability.');
      return;
    }

    try {
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: _fullPhone,
        verificationCompleted: (_) {},
        verificationFailed: (e) {
          setState(() => _isLoading = false);
          _showResult(false, 'Failed to Send OTP',
              e.message ?? 'Please check the number and try again.');
        },
        codeSent: (id, _) {
          setState(() {
            _verificationId = id;
            _isLoading = false;
            _step = 2;
          });
          _slideController.forward(from: 0);
        },
        codeAutoRetrievalTimeout: (_) {},
        timeout: const Duration(seconds: 60),
      );
    } catch (e) {
      setState(() => _isLoading = false);
      _showResult(false, 'Error', 'Failed to send OTP. Please try again.');
    }
  }

  Future<void> _verifyOtp() async {
    if (_otpCtrl.text.trim().length != 6) {
      _showResult(false, 'Invalid OTP', 'Please enter the 6-digit code.');
      return;
    }
    setState(() => _isLoading = true);
    try {
      final cred = PhoneAuthProvider.credential(
          verificationId: _verificationId, smsCode: _otpCtrl.text.trim());
      await FirebaseAuth.instance.signInWithCredential(cred);
      await ApiService.updateUser(userId: _userId!, phoneNumber: _fullPhone);
      _showResult(true, 'Phone Updated',
          'Your phone number has been updated successfully.');
    } on FirebaseAuthException catch (e) {
      _showResult(false, 'Invalid OTP',
          e.message ?? 'The code is incorrect. Please try again.');
    } catch (e) {
      _showResult(false, 'Error', 'Something went wrong. Please try again.');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _showCountryPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => _CountryPickerSheet(
        selected: _selectedCountry,
        onSelect: (country) {
          setState(() => _selectedCountry = country);
          Navigator.pop(context);
        },
      ),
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
    _fadeController.dispose();
    _slideController.dispose();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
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
                _otpCtrl.clear();
                _slideController.reset();
              });
            } else {
              Navigator.pop(context);
            }
          },
        ),
        title: Text(
          'Change Phone Number',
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
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF30D158), Color(0xFF1A7F35)],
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
                  child: const Icon(CupertinoIcons.device_phone_portrait,
                      color: Colors.white, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('New Phone Number',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900)),
                      const SizedBox(height: 4),
                      Text(
                        'An OTP will be sent for verification.',
                        style: TextStyle(
                            color: Colors.white.withOpacity(0.8), fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          if (_currentPhone.isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.getCardColor(context),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: AppColors.getDividerColor(context).withOpacity(0.6),
                    width: 1.5),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF30D158).withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(CupertinoIcons.phone_fill,
                        color: Color(0xFF30D158), size: 16),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Current Phone Number',
                          style: TextStyle(
                              fontSize: 12,
                              color: AppColors.getTextSecondaryColor(context))),
                      const SizedBox(height: 4),
                      Text(_currentPhone,
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.getTextPrimaryColor(context))),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
          _buildStepProgress(1),
          const SizedBox(height: 32),
          Text('Country / Region',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.getTextSecondaryColor(context),
                  letterSpacing: 0.5)),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: _showCountryPicker,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                color: AppColors.getCardColor(context),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: AppColors.getDividerColor(context).withOpacity(0.6),
                    width: 1.5),
              ),
              child: Row(
                children: [
                  ClipOval(
                    child: Image.asset(
                      _selectedCountry['flag']!,
                      width: 32,
                      height: 32,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_selectedCountry['name']!,
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.getTextPrimaryColor(context))),
                        Text(
                            '${_selectedCountry['code']} · ${_selectedCountry['currency']}',
                            style: TextStyle(
                                fontSize: 12,
                                color:
                                    AppColors.getTextSecondaryColor(context))),
                      ],
                    ),
                  ),
                  Icon(CupertinoIcons.chevron_down,
                      color: AppColors.getTextSecondaryColor(context),
                      size: 16),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text('Phone Number',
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
            child: Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                  decoration: BoxDecoration(
                    color: const Color(0xFF30D158).withOpacity(0.08),
                    borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(14),
                        bottomLeft: Radius.circular(14)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClipOval(
                        child: Image.asset(
                          _selectedCountry['flag']!,
                          width: 20,
                          height: 20,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _selectedCountry['code']!,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: Color(0xFF30D158)),
                      ),
                    ],
                  ),
                ),
                Container(
                    width: 1,
                    height: 30,
                    color: AppColors.getDividerColor(context).withOpacity(0.5)),
                Expanded(
                  child: TextField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.getTextPrimaryColor(context)),
                    decoration: InputDecoration(
                      hintText: 'Phone number',
                      hintStyle: TextStyle(
                          color: AppColors.getTextSecondaryColor(context)
                              .withOpacity(0.5),
                          fontWeight: FontWeight.normal),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 18),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF30D158).withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(CupertinoIcons.info_circle_fill,
                    color: Color(0xFF30D158), size: 16),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'The number must not be registered with any existing account.',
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
              onPressed: _isLoading ? null : _sendOtp,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF30D158),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18)),
                elevation: 0,
              ),
              child: _isLoading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(CupertinoIcons.chat_bubble_fill,
                            color: Colors.white, size: 18),
                        SizedBox(width: 10),
                        Text('Send OTP',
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
                  colors: [Color(0xFF30D158), Color(0xFF1A7F35)],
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
                        const Text('Enter OTP Code',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w900)),
                        const SizedBox(height: 4),
                        Text(
                          'Code sent to $_fullPhone',
                          style: TextStyle(
                              color: Colors.white.withOpacity(0.85),
                              fontSize: 13),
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
            Center(
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF30D158).withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(CupertinoIcons.chat_bubble_fill,
                        color: Color(0xFF30D158), size: 40),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'We sent a 6-digit code to',
                    style: TextStyle(
                        color: AppColors.getTextSecondaryColor(context),
                        fontSize: 14),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _fullPhone,
                    style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF30D158)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            Text('Verification Code',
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
                controller: _otpCtrl,
                keyboardType: TextInputType.number,
                maxLength: 6,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: AppColors.getTextPrimaryColor(context),
                    letterSpacing: 16),
                decoration: InputDecoration(
                  hintText: '------',
                  hintStyle: TextStyle(
                      color: AppColors.getTextSecondaryColor(context)
                          .withOpacity(0.3),
                      letterSpacing: 16,
                      fontSize: 24),
                  border: InputBorder.none,
                  counterText: '',
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                ),
              ),
            ),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity,
              height: 58,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _verifyOtp,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF30D158),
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
                          Text('Verify & Update',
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
                onPressed: _isLoading ? null : _sendOtp,
                child: Text(
                  'Resend code',
                  style: TextStyle(
                      color: AppColors.getTextSecondaryColor(context)),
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
        _stepDot(1, step >= 1, 'Enter Number'),
        Expanded(
          child: Container(
            height: 2,
            color: step >= 2
                ? const Color(0xFF30D158)
                : Colors.grey.withOpacity(0.2),
          ),
        ),
        _stepDot(2, step >= 2, 'Verify OTP'),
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
                ? const Color(0xFF30D158)
                : Colors.grey.withOpacity(0.15),
          ),
          child: Center(
            child: active
                ? const Icon(CupertinoIcons.checkmark,
                    color: Colors.white, size: 14)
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
                    ? const Color(0xFF30D158)
                    : AppColors.getTextSecondaryColor(context),
                fontWeight: active ? FontWeight.bold : FontWeight.normal)),
      ],
    );
  }
}

class _CountryPickerSheet extends StatelessWidget {
  final Map<String, dynamic> selected;
  final ValueChanged<Map<String, dynamic>> onSelect;

  const _CountryPickerSheet({required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.getBackgroundColor(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 5,
            decoration: BoxDecoration(
                color: Colors.grey.withOpacity(0.3),
                borderRadius: BorderRadius.circular(10)),
          ),
          const SizedBox(height: 20),
          Text('Select Country / Region',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: AppColors.getTextPrimaryColor(context))),
          const SizedBox(height: 20),
          ..._kCountries.map((c) {
            final isSelected =
                c['code'] == selected['code'] && c['name'] == selected['name'];
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 0),
              leading: ClipOval(
                child: Image.asset(
                  c['flag']!,
                  width: 36,
                  height: 36,
                  fit: BoxFit.cover,
                ),
              ),
              title: Text(c['name']!,
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.getTextPrimaryColor(context))),
              subtitle: Text('${c['code']} · ${c['currency']}',
                  style: TextStyle(
                      color: AppColors.getTextSecondaryColor(context),
                      fontSize: 12)),
              trailing: isSelected
                  ? const Icon(CupertinoIcons.checkmark_circle_fill,
                      color: Color(0xFF30D158))
                  : null,
              onTap: () => onSelect(Map<String, dynamic>.from(c)),
            );
          }).toList(),
        ],
      ),
    );
  }
}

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
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: mainColor)),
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 80, vertical: 15),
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
