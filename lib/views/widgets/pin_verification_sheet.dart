import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/auth_service.dart';
import 'package:fyptest1/services/secure_storage_service.dart';

Future<bool> showPinVerification(BuildContext context) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    isDismissible: false,
    enableDrag: false,
    builder: (_) => const _PinVerificationSheet(),
  );
  return result == true;
}

class _PinVerificationSheet extends StatefulWidget {
  const _PinVerificationSheet();

  @override
  State<_PinVerificationSheet> createState() => _PinVerificationSheetState();
}

class _PinVerificationSheetState extends State<_PinVerificationSheet>
    with SingleTickerProviderStateMixin {
  String _pin = '';
  bool _loading = false;
  bool _shake = false;
  int _attempts = 0;

  // Lockout State
  DateTime? _lockedUntil;
  Timer? _lockTimer;

  late AnimationController _shakeCtrl;
  late Animation<double> _shakeAnim;

  @override
  void initState() {
    super.initState();
    _checkLockStatus();
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _shakeAnim = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _shakeCtrl, curve: Curves.elasticIn),
    );
    _shakeCtrl.addStatusListener((s) {
      if (s == AnimationStatus.completed) {
        _shakeCtrl.reset();
        setState(() => _shake = false);
      }
    });
  }

  @override
  void dispose() {
    _lockTimer?.cancel();
    _shakeCtrl.dispose();
    super.dispose();
  }

  void _checkLockStatus() async {
    final lockedTime = await AuthService.getLockoutTime();
    if (lockedTime != null && lockedTime.isAfter(DateTime.now())) {
      setState(() => _lockedUntil = lockedTime);
      _startLockTimer();
    }
  }

  void _startLockTimer() {
    _lockTimer?.cancel();
    _lockTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_lockedUntil == null || _lockedUntil!.isBefore(DateTime.now())) {
        AuthService.clearLockout();
        setState(() => _lockedUntil = null);
        timer.cancel();
      } else {
        setState(() {}); // Refresh countdown text
      }
    });
  }

  void _onKey(String digit) {
    if (_loading || _pin.length >= 6 || _lockedUntil != null) return;
    setState(() => _pin += digit);
    if (_pin.length == 6) _verify();
  }

  void _onDelete() {
    if (_loading || _pin.isEmpty || _lockedUntil != null) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _verify() async {
    setState(() => _loading = true);
    final ok = await AuthService.verifyPIN(_pin);
    if (!mounted) return;

    if (ok) {
      await AuthService.clearLockout();
      Navigator.of(context).pop(true);
    } else {
      _attempts++;
      setState(() {
        _loading = false;
        _pin = '';
        _shake = true;
      });
      _shakeCtrl.forward();

      if (_attempts >= 5) {
        final lockTime = DateTime.now().add(const Duration(minutes: 1));
        await AuthService.getLockoutTime();
        setState(() {
          _lockedUntil = lockTime;
          _attempts = 0;
        });
        _startLockTimer();
        HapticFeedback.vibrate();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final remaining = 5 - _attempts;
    final isLocked = _lockedUntil != null;
    final secondsLeft = isLocked ? _lockedUntil!.difference(DateTime.now()).inSeconds : 0;

    return Container(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      decoration: BoxDecoration(
        color: AppColors.getSurfaceColor(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 20, 28, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.getDividerColor(context),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              Container(
                width: 56, height: 56,
                decoration: BoxDecoration(
                  color: (isLocked ? AppColors.warningRed : AppColors.primaryPink).withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isLocked ? CupertinoIcons.timer_fill : CupertinoIcons.lock_fill,
                  color: isLocked ? AppColors.warningRed : AppColors.primaryPink,
                  size: 26,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                isLocked ? 'Security Lockout' : 'Enter your PIN',
                style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w700,
                  color: isLocked ? AppColors.warningRed : AppColors.getTextPrimaryColor(context),
                ),
              ),
              
              if (isLocked) ...[
                const SizedBox(height: 8),
                Text(
                  'Too many attempts. Try again in $secondsLeft seconds',
                  style: TextStyle(fontSize: 13, color: AppColors.getTextSecondaryColor(context)),
                ),
              ],

              const SizedBox(height: 28),

              // PIN Dots
              AnimatedBuilder(
                animation: _shakeAnim,
                builder: (_, child) {
                  final offset = _shake ? 12 * (0.5 - (_shakeAnim.value % 0.25) / 0.25).abs() : 0.0;
                  return Transform.translate(offset: Offset(offset, 0), child: child);
                },
                child: Opacity(
                  opacity: isLocked ? 0.3 : 1.0,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(6, (i) {
                      final filled = i < _pin.length;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        margin: const EdgeInsets.symmetric(horizontal: 10),
                        width: 14, height: 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: filled ? AppColors.primaryPink : AppColors.getDividerColor(context),
                        ),
                      );
                    }),
                  ),
                ),
              ),

              // Attempt feedback
              if (!isLocked) ...[
                const SizedBox(height: 12),
                Opacity(
                  opacity: _attempts > 0 ? 1 : 0,
                  child: Text(
                    'Incorrect PIN · $remaining attempts left',
                    style: TextStyle(fontSize: 12, color: AppColors.warningRed, fontWeight: FontWeight.w500),
                  ),
                ),
              ],

              const SizedBox(height: 28),

              // Keypad
              IgnorePointer(
                ignoring: isLocked,
                child: Opacity(
                  opacity: isLocked ? 0.4 : 1.0,
                  child: _buildPad(),
                ),
              ),

              const SizedBox(height: 8),
              TextButton(
                onPressed: _loading ? null : () => Navigator.of(context).pop(false),
                child: Text('Cancel', style: TextStyle(color: AppColors.getTextSecondaryColor(context), fontSize: 14, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPad() {
    return Column(
      children: [
        _row(['1', '2', '3']),
        const SizedBox(height: 14),
        _row(['4', '5', '6']),
        const SizedBox(height: 14),
        _row(['7', '8', '9']),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            const SizedBox(width: 72),
            _numBtn('0'),
            _deleteBtn(),
          ],
        ),
      ],
    );
  }

  Widget _row(List<String> digits) {
    return Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: digits.map(_numBtn).toList());
  }

  Widget _numBtn(String digit) {
    return GestureDetector(
      onTap: () => _onKey(digit),
      child: Container(
        width: 72, height: 72,
        decoration: BoxDecoration(
          color: AppColors.getCardColor(context),
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.getDividerColor(context), width: 0.5),
        ),
        child: Center(
          child: Text(digit, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: AppColors.getTextPrimaryColor(context))),
        ),
      ),
    );
  }

  Widget _deleteBtn() {
    return GestureDetector(
      onTap: _onDelete,
      child: Container(
        width: 72, height: 72,
        decoration: BoxDecoration(
          color: AppColors.getCardColor(context),
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.getDividerColor(context), width: 0.5),
        ),
        child: Center(
          child: Icon(CupertinoIcons.delete_left_fill, size: 22, color: AppColors.getTextPrimaryColor(context)),
        ),
      ),
    );
  }
}