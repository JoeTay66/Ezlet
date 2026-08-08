import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/services/notification_service.dart';
import 'package:intl/intl.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/data/currency.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/services/auth_service.dart';
import 'package:fyptest1/services/currency_service.dart';
import 'package:fyptest1/services/secure_storage_service.dart';
import 'package:fyptest1/services/user_currency_service.dart';
import 'package:fyptest1/utils/auth_verifier.dart';
import 'package:fyptest1/screens/auth/pin_setup_screen.dart';
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

const _kPinkDark = Color(0xFFE8527A);
const _kPinkMid = Color(0xFFF472A0);
const _kPinkLight = Color(0xFFF9A8C9);
const _kPinkBg = Color(0xFFFFF0F5);
const _kPinkBorder = Color(0xFFFCD4E3);
const _kPinkCard = Color(0xFFFCE7EF);

const _supportedCurrencies = [
  'MYR',
  'USD',
  'SGD',
  'JPY',
  'HKD',
  'THB',
  'AUD',
  'GBP',
  'CAD'
];

class TransferMoneyPage extends StatefulWidget {
  final int fromUserId;
  final int toUserId;
  final String toName;
  final String? prefilledCurrency;
  final double? prefilledAmount;
  final String? lockedSendCurrency;
  final String? lockedReceiveCurrency;
  final double? lockedSendAmount;
  final double? lockedReceiveAmount;
  final double? exchangeRate;
  final double? feeAmount;
  final double? feeRate;
  final bool isVerified;

  const TransferMoneyPage({
    super.key,
    required this.fromUserId,
    required this.toUserId,
    required this.toName,
    this.lockedSendCurrency,
    this.lockedReceiveCurrency,
    this.lockedSendAmount,
    this.lockedReceiveAmount,
    this.exchangeRate,
    this.feeAmount,
    this.feeRate,
    this.isVerified = false,
    this.prefilledCurrency,
    this.prefilledAmount,
  });

  @override
  State<TransferMoneyPage> createState() => _TransferMoneyPageState();
}

class _TransferMoneyPageState extends State<TransferMoneyPage> {
  final _amountCtrl = TextEditingController();
  final _detailsCtrl = TextEditingController();
  final ScreenshotController _screenshotController = ScreenshotController();

  List<Map<String, dynamic>> _wallets = [];
  String? _selectedCurrency;
  bool _loading = true;
  bool _sending = false;
  bool _topUpLoading = false;

  bool get _isLockedMode => widget.lockedSendCurrency != null;

  bool get _isPrefilledMode =>
      widget.prefilledCurrency != null &&
      widget.prefilledAmount != null &&
      widget.prefilledAmount! > 0;

  @override
  void initState() {
    super.initState();
    _detailsCtrl.text = 'Fund Transfer';
    _loadWallets();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _detailsCtrl.dispose();
    super.dispose();
  }

  // ── Result screen ─────────────────────────────────────────────────────────
  void _showCoolResult({
    required bool isSuccess,
    required String title,
    required String message,
    String? receiverName,
    String? remark,
  }) {
    HapticFeedback.heavyImpact();
    final formattedDate =
        DateFormat('dd/MM/yyyy HH:mm:ss').format(DateTime.now());

    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black,
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (context, _, __) {
        final mainColor =
            isSuccess ? const Color(0xFFF472A0) : const Color(0xFFFF4D4D);
        final bgColors = isSuccess
            ? [
                const Color(0xFF6B1A36),
                const Color(0xFF9E2D52),
                const Color(0xFF3A0D1E)
              ]
            : [
                const Color(0xFF6D1F2C),
                const Color(0xFF4A1625),
                const Color(0xFF2A0A10)
              ];
        final btnColor = isSuccess ? _kPinkDark : const Color(0xFFE50914);

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Screenshot(
            controller: _screenshotController,
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: bgColors),
              ),
              child: SafeArea(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Spacer(),
                      TweenAnimationBuilder<double>(
                        duration: const Duration(milliseconds: 800),
                        curve: Curves.elasticOut,
                        tween: Tween(begin: 0, end: 1),
                        builder: (_, v, __) => Transform.scale(
                          scale: v,
                          child: Image.asset(
                            isSuccess
                                ? 'assets/correct.png'
                                : 'assets/exclamationMark.png',
                            width: isSuccess ? 180 : 220,
                            height: isSuccess ? 180 : 220,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(title.toUpperCase(),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              color: mainColor,
                              letterSpacing: 2)),
                      const SizedBox(height: 12),
                      Text(message.replaceAll('Exception: ', ''),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: isSuccess ? 42 : 18,
                              color: Colors.white,
                              fontWeight: isSuccess
                                  ? FontWeight.w900
                                  : FontWeight.w500)),
                      if (isSuccess) ...[
                        const SizedBox(height: 32),
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.3),
                            borderRadius: BorderRadius.circular(20),
                            border:
                                Border.all(color: mainColor.withOpacity(0.3)),
                          ),
                          child: Column(children: [
                            _rRow(
                                'Receiver', receiverName?.toUpperCase() ?? '-'),
                            const SizedBox(height: 16),
                            _rRow('Remark', remark ?? 'Fund Transfer'),
                            const SizedBox(height: 16),
                            _rRow('Date & Time', formattedDate),
                          ]),
                        ),
                      ],
                      const Spacer(),
                      Row(
                        children: [
                          if (isSuccess)
                            GestureDetector(
                              onTap: () async {
                                final image =
                                    await _screenshotController.capture();
                                if (image == null) return;
                                final dir = await getTemporaryDirectory();
                                final file = File('${dir.path}/receipt.png');
                                await file.writeAsBytes(image);
                                await Share.shareXFiles([XFile(file.path)],
                                    subject: 'Transfer Receipt');
                              },
                              child: Container(
                                width: 60,
                                height: 60,
                                margin: const EdgeInsets.only(right: 12),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.15),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: btnColor.withOpacity(0.5),
                                      width: 1.5),
                                ),
                                child: Icon(CupertinoIcons.share,
                                    color: btnColor, size: 26),
                              ),
                            ),
                          Expanded(
                            child: SizedBox(
                              height: 60,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                    backgroundColor: btnColor,
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(30)),
                                    elevation: 0),
                                onPressed: () {
                                  Navigator.pop(context);
                                  if (isSuccess)
                                    Navigator.of(context).pop(true);
                                },
                                child: const Text('CONTINUE',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 1)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _rRow(String label, String value) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 14, color: Colors.white70)),
          Expanded(
            child: Text(value,
                textAlign: TextAlign.right,
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.white),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          ),
        ],
      );

  // ── Data ──────────────────────────────────────────────────────────────────
  Future<void> _loadWallets() async {
    try {
      final accounts =
          await UserCurrencyService.getUserCurrencies(widget.fromUserId);
      final active = accounts
          .where((a) => _supportedCurrencies.contains(a.currencyCode))
          .map((a) => {'currency_code': a.currencyCode, 'balance': a.balance})
          .toList();
      setState(() {
        _wallets = active;
        if (_isLockedMode) {
          // Locked mode (from send_money_page top-up flow)
          _selectedCurrency = widget.lockedSendCurrency;
          _amountCtrl.text = widget.lockedSendAmount?.toStringAsFixed(2) ?? '';
        } else if (widget.prefilledCurrency != null) {
          // Pre-filled from fixed QR scan — select that currency and amount
          final hasPrefilled =
              active.any((w) => w['currency_code'] == widget.prefilledCurrency);
          _selectedCurrency = hasPrefilled
              ? widget.prefilledCurrency
              : (active.isNotEmpty
                  ? active.first['currency_code'] as String
                  : null);
          if (widget.prefilledAmount != null && widget.prefilledAmount! > 0) {
            _amountCtrl.text = widget.prefilledAmount!.toStringAsFixed(2);
          }
        } else {
          _selectedCurrency = active.isNotEmpty
              ? active.first['currency_code'] as String
              : null;
        }
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  double get _selectedBalance {
    if (_selectedCurrency == null) return 0;
    final idx =
        _wallets.indexWhere((w) => w['currency_code'] == _selectedCurrency);
    return idx == -1 ? 0 : (_wallets[idx]['balance'] as num).toDouble();
  }

  double get _amount => double.tryParse(_amountCtrl.text) ?? 0;
  bool get _isInsufficient =>
      _amount > 0 && _selectedCurrency != null && _amount > _selectedBalance;
  bool get _canSend =>
      !_sending &&
      _selectedCurrency != null &&
      _amount > 0 &&
      _amount <= _selectedBalance;

  // ── Top-up logic ──────────────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> _getViableSources(
      double shortfall, String sendCur) async {
    final viable = <Map<String, dynamic>>[];
    for (final w in _wallets) {
      final code = w['currency_code'] as String;
      if (code == sendCur) continue;
      final balance = (w['balance'] as num).toDouble();
      if (balance <= 0) continue;
      try {
        final grossNeeded = shortfall / (1 - 0.025);
        final rateSourcePerSend =
            await CurrencyService.calculateExchangeAmount(1.0, sendCur, code);
        final costInSource = grossNeeded * rateSourcePerSend;
        if (balance >= costInSource) {
          final rateSendPerSource =
              await CurrencyService.calculateExchangeAmount(1.0, code, sendCur);
          viable.add({
            'code': code,
            'balance': balance,
            'cost_in_source': costInSource,
            'rate_send_per_source': rateSendPerSource,
            'gross_needed': grossNeeded
          });
        }
      } catch (_) {}
    }
    return viable;
  }

  Future<void> _onTopUpPressed() async {
    if (_selectedCurrency == null) return;
    final shortfall = _amount - _selectedBalance;
    setState(() => _topUpLoading = true);
    final viable = await _getViableSources(shortfall, _selectedCurrency!);
    setState(() => _topUpLoading = false);
    if (!mounted) return;
    if (viable.isEmpty) {
      _showNoFundsDialog();
      return;
    }
    _showTopUpSheet(shortfall, viable);
  }

  void _showNoFundsDialog() {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.1),
                      shape: BoxShape.circle),
                  child: const Icon(CupertinoIcons.exclamationmark_circle_fill,
                      color: Colors.red, size: 36)),
              const SizedBox(height: 20),
              const Text('Insufficient Funds',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1A1A2E))),
              const SizedBox(height: 12),
              const Text(
                  'None of your other wallets have enough balance to cover this transfer.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 14, color: Color(0xFF6B7280), height: 1.5)),
              const SizedBox(height: 24),
              SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: _kPinkDark,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        elevation: 0),
                    child: const Text('OK',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, color: Colors.white)),
                  )),
            ])),
      ),
    );
  }

  void _showTopUpSheet(double shortfall, List<Map<String, dynamic>> viable) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _TopUpSheet(
        shortfall: shortfall,
        sendCurrency: _selectedCurrency!,
        viableSources: viable,
        onConfirm: (src, cost) async {
          Navigator.pop(ctx);
          await _executeTopUpAndSend(
              sourceCode: src, costInSource: cost, shortfall: shortfall);
        },
      ),
    );
  }

  Future<void> _executeTopUpAndSend(
      {required String sourceCode,
      required double costInSource,
      required double shortfall}) async {
    final hasPIN = await AuthService.hasPINSetup();
    if (!hasPIN) {
      _showPinSetupDialog();
      return;
    }
    final ok = await verifyIdentity(
      context,
      reason:
          'Confirm conversion and payment of ${_amount.toStringAsFixed(2)} ${_selectedCurrency ?? ''}',
    );
    if (!ok || !mounted) return;
    setState(() => _sending = true);
    try {
      final grossNeeded = shortfall / (1 - 0.025);
      final feeAmount = grossNeeded * 0.025;
      final netConverted = grossNeeded - feeAmount;
      final rate = await CurrencyService.calculateExchangeAmount(
          1.0, sourceCode, _selectedCurrency!);
      await ApiService.convertCurrency(
        userId: widget.fromUserId,
        fromCurrency: sourceCode,
        toCurrency: _selectedCurrency!,
        fromAmount: costInSource,
        toAmount: netConverted,
        feeAmount: feeAmount,
        exchangeRate: rate,
        feeRate: 0.025,
      );
      final remark = _detailsCtrl.text.trim().isEmpty
          ? 'Fund Transfer'
          : _detailsCtrl.text.trim();
      await _doSend(remark);
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        _showCoolResult(
            isSuccess: false,
            title: 'Transfer Failed',
            message: e.toString().replaceAll('Exception: ', ''));
      }
    }
  }

  Future<void> _onSendTapped() async {
    final method =
        await SecureStorageService.getPaymentAuthMethod() ?? 'biometric';

    if (method == 'pin') {
      final hasPIN = await AuthService.hasPINSetup();
      if (!hasPIN) {
        _showPinSetupDialog();
        return;
      }
    }

    final ok = await verifyIdentity(
      context,
      reason: 'Confirm fund transfer',
    );

    if (ok) {
      await _doSend(_detailsCtrl.text.trim().isEmpty
          ? 'Fund Transfer'
          : _detailsCtrl.text.trim());
    }
  }

  void _showPinSetupDialog() {
    showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              title: const Text('Security Required'),
              content: const Text(
                  'Please set up your payment PIN before transferring money.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancel')),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: _kPinkDark),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    final ok = await Navigator.push(
                        ctx,
                        MaterialPageRoute(
                            builder: (_) => const PINSetupScreen()));
                    if (ok == true) _onSendTapped();
                  },
                  child: const Text('Set Up',
                      style: TextStyle(color: Colors.white)),
                ),
              ],
            ));
  }

  // ── UPDATED _doSend: 发送前检查接收者是否有对应货币钱包 ──────────────────
  Future<void> _doSend(String remark) async {
    setState(() => _sending = true);

    final sendCur =
        _isLockedMode ? widget.lockedSendCurrency! : _selectedCurrency!;
    final receiveCur = _isLockedMode
        ? (widget.lockedReceiveCurrency ?? _selectedCurrency!)
        : _selectedCurrency!;
    final sendAmt = _amount;
    final receiveAmt =
        _isLockedMode ? (widget.lockedReceiveAmount ?? sendAmt) : sendAmt;
    final exRate = _isLockedMode ? (widget.exchangeRate ?? 1.0) : 1.0;

    // ── 检查接收者是否有 receiveCur 钱包 ─────────────────────────────────────
    try {
      final toUserCurrencies =
          await ApiService.getUserCurrencies(widget.toUserId);
      final hasReceiveCurrency = toUserCurrencies.any(
        (c) => c['currency_code'] == receiveCur,
      );
      if (!hasReceiveCurrency) {
        if (mounted) {
          setState(() => _sending = false);
          _showCoolResult(
            isSuccess: false,
            title: 'Cannot Send',
            message: 'Recipient doesn\'t have a $receiveCur wallet. '
                'Ask them to add one first.',
          );
        }
        return;
      }
    } catch (_) {
      // 如果检查失败，让后端来拦截
    }
    // ─────────────────────────────────────────────────────────────────────────

    try {
      await ApiService.sendMoney(
        fromUserId: widget.fromUserId,
        toUserId: widget.toUserId,
        sendCurrency: sendCur,
        receiveCurrency: receiveCur,
        sendAmount: sendAmt,
        receiveAmount: receiveAmt,
        exchangeRate: exRate,
        description: remark,
        feeAmount: widget.feeAmount ?? 0,
      );
      if (mounted) {
        setState(() => _sending = false);
        await NotificationService.showTransferNotification(
          isSuccess: true,
          currency: sendCur,
          amount: sendAmt.toStringAsFixed(2),
          recipientName: widget.toName,
        );

        _showCoolResult(
            isSuccess: true,
            title: 'Transfer Success',
            message: '$sendCur ${sendAmt.toStringAsFixed(2)}',
            receiverName: widget.toName,
            remark: remark);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        await NotificationService.showTransferNotification(
          isSuccess: false,
          currency: sendCur,
          amount: sendAmt.toStringAsFixed(2),
          recipientName: widget.toName,
        );
        _showCoolResult(
            isSuccess: false, title: 'Transfer Failed', message: e.toString());
      }
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kPinkBg,
      body: Column(children: [
        _buildHeader(),
        Expanded(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: _kPinkDark))
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(children: [
                    _buildAmountCard(),
                    const SizedBox(height: 14),
                    if (_isInsufficient) ...[
                      _buildInsufficientBanner(),
                      const SizedBox(height: 14)
                    ],
                    _buildRemarkCard(),
                    const SizedBox(height: 24),
                    _buildSendButton(),
                    const SizedBox(height: 16),
                  ]),
                ),
        ),
      ]),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
            colors: [_kPinkDark, _kPinkMid, _kPinkLight],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight),
      ),
      child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            child: Column(children: [
              Row(children: [
                _CircleIconButton(
                    onTap: () => Navigator.pop(context),
                    child: const Icon(CupertinoIcons.back,
                        color: Colors.white, size: 20)),
                const Expanded(
                    child: Text('Pay',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700))),
                const SizedBox(width: 40),
              ]),
              const SizedBox(height: 20),
              _ReceiverCard(name: widget.toName, isVerified: widget.isVerified),
            ]),
          )),
    );
  }

  Widget _buildAmountCard() {
    return _SectionCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const _SectionLabel(text: 'Currency & Amount'),
      if (_isLockedMode)
        _CurrencyChip(
            label: _selectedCurrency ?? '', selected: true, onTap: () {})
      else if (_wallets.isEmpty)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.orange.withOpacity(0.3))),
          child: const Row(children: [
            Icon(CupertinoIcons.exclamationmark_circle,
                color: Colors.orange, size: 16),
            SizedBox(width: 8),
            Text('No funded wallets found',
                style: TextStyle(fontSize: 13, color: Colors.orange)),
          ]),
        )
      else
        Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _wallets.map((w) {
              final code = w['currency_code'] as String;
              return _CurrencyChip(
                  label: code,
                  selected: _selectedCurrency == code,
                  onTap: _isPrefilledMode
                      ? () {}
                      : () => setState(() {
                            _selectedCurrency = code;
                            _amountCtrl.clear();
                          }));
            }).toList()),
      const SizedBox(height: 20),
      Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(_selectedCurrency != null ? '$_selectedCurrency ' : '',
                style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: _kPinkDark)),
            Expanded(
                child: TextField(
              controller: _amountCtrl,
              readOnly: _isLockedMode || _isPrefilledMode,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                  color: _isLockedMode ? _kPinkDark : const Color(0xFF1A1A2E)),
              decoration: const InputDecoration(
                  hintText: '0.00',
                  hintStyle: TextStyle(
                      fontSize: 42,
                      color: Color(0xFFEEC4D3),
                      fontWeight: FontWeight.w800),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero),
              onChanged: _isLockedMode ? null : (_) => setState(() {}),
            )),
          ]),
      if (_isLockedMode && widget.lockedReceiveCurrency != null) ...[
        const SizedBox(height: 10),
        Container(height: 0.5, color: _kPinkCard),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('Recipient gets',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
          Text(
              '${widget.lockedReceiveAmount?.toStringAsFixed(2) ?? '0.00'} ${widget.lockedReceiveCurrency}',
              style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: _kPinkDark)),
        ]),
        if ((widget.feeAmount ?? 0) > 0) ...[
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Fee (${((widget.feeRate ?? 0) * 100).toStringAsFixed(1)}%)',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
            Text(
                '${widget.feeAmount?.toStringAsFixed(4)} ${widget.lockedReceiveCurrency}',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.red.shade400)),
          ]),
        ],
      ],
      if (!_isLockedMode) ...[
        const SizedBox(height: 10),
        Container(height: 0.5, color: _kPinkCard),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('Available balance',
              style: TextStyle(fontSize: 12, color: Color(0xFF9CA3AF))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: _isInsufficient
                  ? Colors.red.withOpacity(0.08)
                  : const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(100),
              border: Border.all(
                  color: _isInsufficient
                      ? Colors.red.withOpacity(0.3)
                      : const Color(0xFFBBF7D0)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                      color: _isInsufficient
                          ? Colors.red
                          : const Color(0xFF22C55E),
                      shape: BoxShape.circle)),
              const SizedBox(width: 5),
              Text(
                _selectedCurrency != null
                    ? '$_selectedCurrency ${_selectedBalance.toStringAsFixed(2)}'
                    : 'Select a currency',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color:
                        _isInsufficient ? Colors.red : const Color(0xFF4B5563)),
              ),
            ]),
          ),
        ]),
      ],
    ]));
  }

  Widget _buildInsufficientBanner() {
    final shortfall = _amount - _selectedBalance;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: _kPinkDark.withOpacity(0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _kPinkDark.withOpacity(0.2))),
      child: Row(children: [
        const Icon(CupertinoIcons.arrow_2_circlepath,
            color: _kPinkDark, size: 18),
        const SizedBox(width: 10),
        Expanded(
            child: Text(
          'You need ${shortfall.toStringAsFixed(2)} more $_selectedCurrency. Tap "Top up & Send" to convert from another wallet.',
          style: const TextStyle(fontSize: 13, color: _kPinkDark, height: 1.4),
        )),
      ]),
    );
  }

  Widget _buildRemarkCard() {
    return _SectionCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const _SectionLabel(text: 'Payment Details'),
      TextField(
          controller: _detailsCtrl,
          style: const TextStyle(fontSize: 15, color: Color(0xFF374151)),
          decoration: const InputDecoration(
              hintText: 'Add a note...',
              hintStyle: TextStyle(fontSize: 15, color: Color(0xFFF4B8CF)),
              border: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.zero)),
    ]));
  }

  Widget _buildSendButton() {
    final isBusy = _sending || _topUpLoading;
    final active = !isBusy && _amount > 0 && _selectedCurrency != null;
    final label = isBusy
        ? (_topUpLoading ? 'Checking wallets...' : 'Sending...')
        : (_isInsufficient ? 'Top up & Send' : 'Send Money');

    return Container(
      width: double.infinity,
      height: 56,
      decoration: BoxDecoration(
        gradient: active
            ? const LinearGradient(
                colors: [_kPinkDark, _kPinkMid],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight)
            : null,
        color: active ? null : Colors.grey.shade300,
        borderRadius: BorderRadius.circular(16),
        boxShadow: active
            ? [
                BoxShadow(
                    color: _kPinkDark.withOpacity(0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 6))
              ]
            : null,
      ),
      child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: !active
                ? null
                : (_isInsufficient ? _onTopUpPressed : _onSendTapped),
            borderRadius: BorderRadius.circular(16),
            child: Center(
                child: isBusy
                    ? Row(mainAxisSize: MainAxisSize.min, children: [
                        const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2.5)),
                        const SizedBox(width: 10),
                        Text(label,
                            style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: Colors.white)),
                      ])
                    : Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(
                            _isInsufficient
                                ? CupertinoIcons.arrow_2_circlepath
                                : CupertinoIcons.paperplane_fill,
                            color: active ? Colors.white : Colors.grey,
                            size: 18),
                        const SizedBox(width: 10),
                        Text(label,
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: active ? Colors.white : Colors.grey,
                                letterSpacing: 0.3)),
                      ])),
          )),
    );
  }
}

// ── TopUpSheet ────────────────────────────────────────────────────────────────
class _TopUpSheet extends StatefulWidget {
  final double shortfall;
  final String sendCurrency;
  final List<Map<String, dynamic>> viableSources;
  final Function(String, double) onConfirm;
  const _TopUpSheet(
      {required this.shortfall,
      required this.sendCurrency,
      required this.viableSources,
      required this.onConfirm});
  @override
  State<_TopUpSheet> createState() => _TopUpSheetState();
}

class _TopUpSheetState extends State<_TopUpSheet> {
  String? _sel;
  Map<String, dynamic>? get _selected => _sel == null
      ? null
      : widget.viableSources.firstWhere((v) => v['code'] == _sel);

  @override
  Widget build(BuildContext context) {
    final gross = widget.shortfall / (1 - 0.025);
    final fee = gross * 0.025;
    return Container(
      decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom + 28,
          top: 20,
          left: 24,
          right: 24),
      child: SingleChildScrollView(
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
            Center(
                child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 20),
            Row(children: [
              Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: _kPinkDark.withOpacity(0.1),
                      shape: BoxShape.circle),
                  child: const Icon(CupertinoIcons.arrow_2_circlepath,
                      color: _kPinkDark, size: 22)),
              const SizedBox(width: 14),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    const Text('Top Up & Send',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1A1A2E))),
                    const SizedBox(height: 2),
                    Text(
                        'Short ${widget.shortfall.toStringAsFixed(2)} ${widget.sendCurrency} — pick a wallet',
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFF6B7280))),
                  ])),
            ]),
            const SizedBox(height: 22),
            const Text('Select wallet to convert from:',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF6B7280))),
            const SizedBox(height: 12),
            ...widget.viableSources.map((src) {
              final code = src['code'] as String;
              final bal = src['balance'] as double;
              final cost = src['cost_in_source'] as double;
              final rate = src['rate_send_per_source'] as double;
              final isSel = _sel == code;
              return GestureDetector(
                onTap: () => setState(() => _sel = code),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isSel ? _kPinkDark.withOpacity(0.06) : _kPinkBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: isSel ? _kPinkDark : _kPinkBorder,
                        width: isSel ? 2 : 1),
                  ),
                  child: Row(children: [
                    ClipOval(
                        child: Image.asset(CurrencyData.getCurrencyFlag(code),
                            width: 38,
                            height: 38,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                                width: 38,
                                height: 38,
                                color: _kPinkDark.withOpacity(0.1),
                                child: const Icon(CupertinoIcons.flag,
                                    color: _kPinkDark, size: 18)))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Row(children: [
                            Text(code,
                                style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF1A1A2E))),
                            const SizedBox(width: 8),
                            Text('(${bal.toStringAsFixed(2)} available)',
                                style: const TextStyle(
                                    fontSize: 11, color: Color(0xFF9CA3AF))),
                          ]),
                          const SizedBox(height: 3),
                          Text(
                              'Deduct ${cost.toStringAsFixed(2)} $code  ·  1 $code = ${rate.toStringAsFixed(4)} ${widget.sendCurrency}',
                              style: const TextStyle(
                                  fontSize: 12, color: Color(0xFF6B7280))),
                        ])),
                    const SizedBox(width: 8),
                    isSel
                        ? const Icon(CupertinoIcons.checkmark_circle_fill,
                            color: _kPinkDark, size: 22)
                        : Icon(CupertinoIcons.circle,
                            color: Colors.grey.shade300, size: 22),
                  ]),
                ),
              );
            }),
            if (_selected != null) ...[
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: _kPinkBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _kPinkBorder)),
                child: Column(children: [
                  _bRow('You deduct',
                      '${(_selected!['cost_in_source'] as double).toStringAsFixed(2)} $_sel'),
                  const SizedBox(height: 8),
                  _bRow('Gross converted',
                      '${gross.toStringAsFixed(2)} ${widget.sendCurrency}'),
                  const SizedBox(height: 8),
                  _bRow('Conversion fee (2.5%)',
                      '- ${fee.toStringAsFixed(2)} ${widget.sendCurrency}',
                      valueColor: Colors.red.shade400),
                  Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Divider(color: _kPinkBorder, height: 1)),
                  _bRow('Added to ${widget.sendCurrency} wallet',
                      '+${widget.shortfall.toStringAsFixed(2)} ${widget.sendCurrency}',
                      valueColor: _kPinkDark, bold: true),
                ]),
              ),
            ],
            const SizedBox(height: 24),
            Container(
              width: double.infinity,
              height: 56,
              decoration: BoxDecoration(
                gradient: _selected != null
                    ? const LinearGradient(
                        colors: [_kPinkDark, _kPinkMid],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight)
                    : null,
                color: _selected == null ? Colors.grey.shade300 : null,
                borderRadius: BorderRadius.circular(16),
                boxShadow: _selected != null
                    ? [
                        BoxShadow(
                            color: _kPinkDark.withOpacity(0.35),
                            blurRadius: 16,
                            offset: const Offset(0, 6))
                      ]
                    : null,
              ),
              child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _selected == null
                        ? null
                        : () => widget.onConfirm(
                            _sel!, _selected!['cost_in_source'] as double),
                    borderRadius: BorderRadius.circular(16),
                    child: Center(
                        child: Text(
                      _selected == null
                          ? 'Select a wallet first'
                          : 'Convert & Send',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: _selected != null ? Colors.white : Colors.grey,
                          letterSpacing: 0.3),
                    )),
                  )),
            ),
          ])),
    );
  }

  Widget _bRow(String l, String v, {Color? valueColor, bool bold = false}) =>
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(l,
              style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
          Text(v,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                  color: valueColor ?? const Color(0xFF1A1A2E))),
        ],
      );
}

// ── Small widgets ─────────────────────────────────────────────────────────────
class _CircleIconButton extends StatelessWidget {
  final VoidCallback onTap;
  final Widget child;
  const _CircleIconButton({required this.onTap, required this.child});
  @override
  Widget build(BuildContext context) => GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.2), shape: BoxShape.circle),
        child: Center(child: child),
      ));
}

class _ReceiverCard extends StatelessWidget {
  final String name;
  final bool isVerified;
  const _ReceiverCard({required this.name, this.isVerified = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.18),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.3)),
      ),
      child: Row(children: [
        Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.25), shape: BoxShape.circle),
            child: const Icon(CupertinoIcons.person_fill,
                color: Colors.white, size: 22)),
        const SizedBox(width: 14),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('SENDING TO',
              style: TextStyle(
                  fontSize: 10,
                  color: Colors.white70,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8)),
          const SizedBox(height: 2),
          Text(name.toUpperCase(),
              style: const TextStyle(
                  fontSize: 16,
                  color: Colors.white,
                  fontWeight: FontWeight.w800),
              overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
        ])),
        Icon(
            isVerified
                ? CupertinoIcons.checkmark_shield_fill
                : CupertinoIcons.checkmark_shield_fill,
            color: isVerified ? const Color(0xFFA3F4B0) : Colors.white38,
            size: 25),
      ]),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final Widget child;
  const _SectionCard({required this.child});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _kPinkBorder)),
        child: child,
      );
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel({required this.text});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Text(text.toUpperCase(),
            style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: _kPinkDark,
                letterSpacing: 0.8)),
      );
}

class _CurrencyChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _CurrencyChip(
      {required this.label, required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? _kPinkDark : _kPinkBg,
          borderRadius: BorderRadius.circular(100),
          border: Border.all(
              color: selected ? _kPinkDark : _kPinkBorder, width: 1.5),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : _kPinkDark)),
      ));
}
