import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/data/currency.dart';
import 'package:fyptest1/services/currency_service.dart';
import 'package:fyptest1/services/secure_storage_service.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/views/pages/Send/recipient_page.dart';

class SendMoneyPage extends StatefulWidget {
  final List<Map<String, dynamic>> userCurrencies;
  final String? lockedSendCurrency;

  const SendMoneyPage({
    super.key,
    required this.userCurrencies,
    this.lockedSendCurrency,
  });

  @override
  State<SendMoneyPage> createState() => _SendMoneyPageState();
}

class _SendMoneyPageState extends State<SendMoneyPage> {
  String _sendCurrency = '';
  String _receiveCurrency = '';

  final TextEditingController _sendCtrl = TextEditingController();
  final TextEditingController _receiveCtrl = TextEditingController();

  double _exchangeRate = 0.0;
  bool _loadingRate = false;
  bool _isCalculatingFromSend = true;
  bool _isTopUpLoading = false;

  double _feeRate = 0.0;
  double _feeAmount = 0.0;

  static const _supportedCurrencies = [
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

  List<Map<String, dynamic>> _allCurrencies = [];

  @override
  void initState() {
    super.initState();
    _initCurrencies();
  }

  @override
  void dispose() {
    _sendCtrl.dispose();
    _receiveCtrl.dispose();
    super.dispose();
  }

  void _initCurrencies() {
    if (widget.lockedSendCurrency != null) {
      _sendCurrency = widget.lockedSendCurrency!;
    } else if (widget.userCurrencies.isNotEmpty) {
      _sendCurrency = widget.userCurrencies.first['code'];
    }

    _allCurrencies = _supportedCurrencies
        .map((code) => {
              'code': code,
              'name': CurrencyData.getCurrencyName(code),
              'flag': CurrencyData.getCurrencyFlag(code),
            })
        .toList();

    _receiveCurrency = _sendCurrency;
    _fetchRate();
  }

  double _calculateFeeRate(String from, String to) {
    if (from == to) return 0.0;
    return 0.025;
  }

  Future<void> _fetchRate() async {
    if (_sendCurrency.isEmpty || _receiveCurrency.isEmpty) return;
    setState(() => _loadingRate = true);
    try {
      double rate = 1.0;
      if (_sendCurrency != _receiveCurrency) {
        rate = await CurrencyService.calculateExchangeAmount(
            1.0, _sendCurrency, _receiveCurrency);
      }
      if (mounted) {
        setState(() {
          _exchangeRate = rate;
          _feeRate = _calculateFeeRate(_sendCurrency, _receiveCurrency);
          _loadingRate = false;
        });
        _recalculate();
      }
    } catch (e) {
      if (mounted) setState(() => _loadingRate = false);
    }
  }

  void _recalculate() {
    if (_exchangeRate <= 0) return;

    if (_isCalculatingFromSend) {
      final sendAmt = double.tryParse(_sendCtrl.text) ?? 0.0;
      if (sendAmt <= 0) {
        setState(() {
          _receiveCtrl.text = '';
          _feeAmount = 0.0;
        });
        return;
      }
      final grossReceive = sendAmt * _exchangeRate;
      double actualFee = grossReceive * _feeRate;
      double netReceive = grossReceive - actualFee;
      if (netReceive < 0) netReceive = 0;
      setState(() {
        _feeAmount = actualFee;
        _receiveCtrl.text = netReceive.toStringAsFixed(2);
      });
    } else {
      final netReceiveAmt = double.tryParse(_receiveCtrl.text) ?? 0.0;
      if (netReceiveAmt <= 0) {
        setState(() {
          _sendCtrl.text = '';
          _feeAmount = 0.0;
        });
        return;
      }
      if (_sendCurrency == _receiveCurrency) {
        setState(() {
          _sendCtrl.text = netReceiveAmt.toStringAsFixed(2);
          _feeAmount = 0.0;
        });
        return;
      }
      double grossReceive = netReceiveAmt / (1 - _feeRate);
      double actualFee = grossReceive * _feeRate;
      setState(() {
        _feeAmount = actualFee;
        double sendAmt = grossReceive / _exchangeRate;
        _sendCtrl.text = sendAmt.toStringAsFixed(2);
      });
    }
  }

  double get _sendBalance {
    final acc =
        widget.userCurrencies.where((c) => c['code'] == _sendCurrency).toList();
    if (acc.isEmpty) return 0.0;
    return double.tryParse(acc.first['amount'] ?? '0') ?? 0.0;
  }

  double get _sendAmount => double.tryParse(_sendCtrl.text) ?? 0.0;

  bool get _canContinue =>
      _sendAmount > 0 &&
      _sendAmount <= _sendBalance &&
      _receiveCurrency.isNotEmpty;

  bool get _isInsufficient => _sendAmount > 0 && _sendAmount > _sendBalance;

  bool get _shouldSwitchToReceiveCurrency {
    if (!_isInsufficient) return false;
    if (_sendCurrency == _receiveCurrency) return false;
    // Check if user owns receiveCurrency with enough balance
    final receiveAcc = widget.userCurrencies
        .where((c) => c['code'] == _receiveCurrency)
        .toList();
    if (receiveAcc.isEmpty) return false;
    final receiveBal =
        double.tryParse(receiveAcc.first['amount']?.toString() ?? '0') ?? 0.0;
    // If recipient currency balance > 0, direct transfer makes more sense
    return receiveBal > 0;
  }

  /// True when top-up conversion makes sense:
  /// - send currency == receive currency (same-currency topup), OR
  /// - cross-currency but user does NOT own receive currency directly
  bool get _shouldShowTopUp {
    if (!_isInsufficient) return false;
    return !_shouldSwitchToReceiveCurrency;
  }

  // ── Scan other wallets to find ones that can cover the shortfall ──────────
  Future<List<Map<String, dynamic>>> _getViableFundingSources(
      double shortfall) async {
    final List<Map<String, dynamic>> viable = [];

    // Account for transfer fee: total sendCurrency needed includes fee
    double feeInSendCurrency = 0.0;
    if (_sendCurrency != _receiveCurrency && _exchangeRate > 0) {
      feeInSendCurrency = _feeAmount / _exchangeRate;
    }
    final totalRequired = _sendAmount + feeInSendCurrency;
    final actualShortfall = totalRequired - _sendBalance;
    final effectiveShortfall =
        actualShortfall > 0 ? actualShortfall : shortfall;

    for (final acc in widget.userCurrencies) {
      final code = acc['code'] as String;
      if (code == _sendCurrency) continue;
      if (!_supportedCurrencies.contains(code)) continue;

      final balance = double.tryParse(acc['amount']?.toString() ?? '0') ?? 0.0;
      if (balance <= 0) continue;

      try {
        // grossNeeded in sendCurrency (after 2.5% conversion fee)
        final grossNeeded = effectiveShortfall / (1 - 0.025);

        // Rate: how much source currency = 1 sendCurrency
        final rateSourcePerSend = await CurrencyService.calculateExchangeAmount(
            1.0, _sendCurrency, code);

        final costInSource = grossNeeded * rateSourcePerSend;

        if (balance >= costInSource) {
          final rateSendPerSource =
              await CurrencyService.calculateExchangeAmount(
                  1.0, code, _sendCurrency);

          viable.add({
            'code': code,
            'balance': balance,
            'cost_in_source': costInSource,
            'rate_send_per_source': rateSendPerSource,
            'gross_needed': grossNeeded,
          });
        }
      } catch (_) {}
    }
    return viable;
  }

  // ── Tap "Top up & Send" ───────────────────────────────────────────────────
  Future<void> _onTopUpAndSendPressed() async {
    final shortfall = _sendAmount - _sendBalance;
    setState(() => _isTopUpLoading = true);
    final viable = await _getViableFundingSources(shortfall);
    setState(() => _isTopUpLoading = false);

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
        backgroundColor: AppColors.getSurfaceColor(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(CupertinoIcons.exclamationmark_circle_fill,
                    color: Colors.red, size: 36),
              ),
              const SizedBox(height: 20),
              Text('Insufficient Funds',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.getTextPrimaryColor(context))),
              const SizedBox(height: 12),
              Text(
                'None of your other wallets have enough balance to cover this transfer amount.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 14,
                    color: AppColors.getTextSecondaryColor(context),
                    height: 1.5),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryPink,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      elevation: 0),
                  child: const Text('OK',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showTopUpSheet(
      double shortfall, List<Map<String, dynamic>> viableSources) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _TopUpSheet(
        shortfall: shortfall,
        sendCurrency: _sendCurrency,
        viableSources: viableSources,
        onConfirm: (selectedCode, costInSource) async {
          Navigator.pop(ctx);
          await _executeTopUpAndNavigate(
            sourceCode: selectedCode,
            costInSource: costInSource,
            shortfall: shortfall,
          );
        },
      ),
    );
  }

  // ── Execute conversion then go to RecipientPage ───────────────────────────
  Future<void> _executeTopUpAndNavigate({
    required String sourceCode,
    required double costInSource,
    required double shortfall,
  }) async {
    setState(() => _isTopUpLoading = true);

    try {
      final session = await SecureStorageService.getUserSession();
      if (session == null) throw Exception('Not logged in');
      final userId = session['userId'] as int;

      // ── How much sendCurrency do we actually need? ────────────────────────
      // If same currency transfer (no transfer fee), shortfall is exact.
      // If cross-currency transfer, there's a 2.5% transfer fee on top.
      // We need: sendAmount + transferFee = sendAmount / (1 - feeRate)
      // But we already have sendBalance, so we only need to top up the gap.
      //
      // Total needed in sendCurrency = sendAmount + transferFee (if cross-currency)
      // transferFee = sendAmount * exchangeRate * feeRate (in receiveCurrency)
      // BUT the backend deducts fee from sender's balance too? No — looking at
      // transfer-routes.js: totalDeduction = sendAmt + transferFee (in sendCurrency)
      // where transferFee comes from the body's fee_amount field.
      //
      // _feeAmount is in receiveCurrency. For same-currency it's 0.
      // The backend transfer deducts: senderBalanceBefore -= (sendAmt + transferFee)
      // where transferFee = widget.feeAmount (passed from RecipientPage).
      //
      // So total sendCurrency needed = sendAmount + feeAmountInSendCurrency
      // feeAmountInSendCurrency = feeAmount / exchangeRate (convert back)

      double feeInSendCurrency = 0.0;
      if (_sendCurrency != _receiveCurrency && _exchangeRate > 0) {
        // feeAmount is in receiveCurrency, convert back to sendCurrency
        feeInSendCurrency = _feeAmount / _exchangeRate;
      }

      // Total sendCurrency required = sendAmount + feeInSendCurrency
      // We already have sendBalance, so we need to top up:
      // topUpNeeded = totalRequired - sendBalance
      final totalRequired = _sendAmount + feeInSendCurrency;
      final topUpNeeded = totalRequired - _sendBalance;

      // Now apply conversion fee (2.5%) to get how much gross we need to convert
      double trunc4(double v) => (v * 10000).floorToDouble() / 10000;
      final grossNeeded = topUpNeeded > 0 ? topUpNeeded / (1 - 0.025) : 0.0;
      final convFee = trunc4(grossNeeded * 0.025);
      final netConverted = trunc4(grossNeeded - convFee);

      // Rate: 1 sourceCode = X sendCurrency
      final rate = await CurrencyService.calculateExchangeAmount(
          1.0, sourceCode, _sendCurrency);

      await ApiService.convertCurrency(
        userId: userId,
        fromCurrency: sourceCode,
        toCurrency: _sendCurrency,
        fromAmount: costInSource,
        toAmount: netConverted,
        feeAmount: convFee,
        exchangeRate: rate,
        feeRate: 0.025,
      );

      if (!mounted) return;
      setState(() => _isTopUpLoading = false);

      // Navigate to RecipientPage — balance is now topped up
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => RecipientPage(
            sendCurrency: _sendCurrency,
            receiveCurrency: _receiveCurrency,
            sendAmount: _sendAmount,
            receiveAmount: double.tryParse(_receiveCtrl.text) ?? 0.0,
            exchangeRate: _exchangeRate,
            feeAmount: _feeAmount,
            feeRate: _feeRate,
            userCurrencies: widget.userCurrencies,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isTopUpLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
            'Top-up failed: ${e.toString().replaceAll('Exception: ', '')}'),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ));
    }
  }

  void _showCurrencyPicker({required bool isSend}) {
    final list = isSend
        ? widget.userCurrencies
            .where((c) => _supportedCurrencies.contains(c['code']))
            .toList()
        : _allCurrencies;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.getSurfaceColor(context),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      isScrollControlled: true,
      builder: (ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          maxChildSize: 0.9,
          builder: (_, scrollCtrl) => Column(
            children: [
              const SizedBox(height: 12),
              Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: AppColors.getDividerColor(context),
                      borderRadius: BorderRadius.circular(2))),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text(isSend ? 'You send from' : 'Recipient gets',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.getTextPrimaryColor(context))),
              ),
              Expanded(
                child: ListView.builder(
                  controller: scrollCtrl,
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final item = list[i];
                    final code = item['code'] as String;
                    final flag = item['flag'] as String? ??
                        CurrencyData.getCurrencyFlag(code);
                    final name = item['name'] as String? ??
                        CurrencyData.getCurrencyName(code);
                    final isSelected = isSend
                        ? code == _sendCurrency
                        : code == _receiveCurrency;

                    return ListTile(
                      leading: ClipOval(
                          child: Image.asset(flag,
                              width: 36,
                              height: 36,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                  width: 36,
                                  height: 36,
                                  color: AppColors.primaryPink.withOpacity(0.1),
                                  child: const Icon(CupertinoIcons.flag,
                                      color: AppColors.primaryPink,
                                      size: 18)))),
                      title: Text(code,
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.getTextPrimaryColor(context))),
                      subtitle: Text(name,
                          style: TextStyle(
                              fontSize: 12,
                              color: AppColors.getTextSecondaryColor(context))),
                      trailing: isSelected
                          ? const Icon(CupertinoIcons.checkmark_circle_fill,
                              color: AppColors.primaryPink)
                          : null,
                      onTap: () {
                        setState(() {
                          if (isSend) {
                            _sendCurrency = code;
                          } else {
                            _receiveCurrency = code;
                          }
                          _sendCtrl.clear();
                          _receiveCtrl.clear();
                          _feeAmount = 0.0;
                        });
                        Navigator.pop(ctx);
                        _fetchRate();
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasAccount =
        widget.userCurrencies.any((c) => c['code'] == _sendCurrency);

    // Build button state
    String buttonLabel;
    VoidCallback? buttonAction;

    if (_isTopUpLoading) {
      buttonLabel = 'Processing...';
      buttonAction = null;
    } else if (_canContinue) {
      buttonLabel = 'Add recipient';
      buttonAction = () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => RecipientPage(
              sendCurrency: _sendCurrency,
              receiveCurrency: _receiveCurrency,
              sendAmount: _sendAmount,
              receiveAmount: double.tryParse(_receiveCtrl.text) ?? 0.0,
              exchangeRate: _exchangeRate,
              feeAmount: _feeAmount,
              feeRate: _feeRate,
              userCurrencies: widget.userCurrencies,
            ),
          ),
        );
      };
    } else if (_isInsufficient && _shouldSwitchToReceiveCurrency) {
      // Suggest switching currencies — disable top up button
      buttonLabel = 'Switch to $_receiveCurrency to send';
      buttonAction = null; // greyed out — user must manually switch
    } else if (_isInsufficient && _shouldShowTopUp) {
      buttonLabel = 'Top up & Send';
      buttonAction = _onTopUpAndSendPressed;
    } else {
      buttonLabel = 'Add recipient';
      buttonAction = null;
    }

    return Scaffold(
      backgroundColor: AppColors.getBackgroundColor(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
            icon: Icon(CupertinoIcons.xmark,
                color: AppColors.getTextPrimaryColor(context)),
            onPressed: () => Navigator.pop(context)),
        title: _loadingRate
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: AppColors.primaryPink))
            : (_exchangeRate > 0 && _sendCurrency != _receiveCurrency)
                ? Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF2A2A2A)
                            : const Color(0xFFF0F0F0),
                        borderRadius: BorderRadius.circular(20)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(CupertinoIcons.lock_fill,
                            size: 14,
                            color: AppColors.getTextSecondaryColor(context)),
                        const SizedBox(width: 6),
                        Text(
                            '1 $_sendCurrency = ${_exchangeRate.toStringAsFixed(4)} $_receiveCurrency',
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.getTextPrimaryColor(context))),
                      ],
                    ),
                  )
                : null,
        centerTitle: true,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('You send exactly',
                      style: TextStyle(
                          fontSize: 14,
                          color: AppColors.getTextSecondaryColor(context),
                          fontWeight: FontWeight.w500)),
                  const SizedBox(height: 12),
                  _buildAmountRow(
                    currencyCode: _sendCurrency,
                    controller: _sendCtrl,
                    onCurrencyTap: widget.lockedSendCurrency != null
                        ? () {}
                        : () => _showCurrencyPicker(isSend: true),
                    isLocked: widget.lockedSendCurrency != null,
                    isCalculatedField:
                        !_isCalculatingFromSend && _sendCtrl.text.isNotEmpty,
                    onChanged: (v) {
                      setState(() => _isCalculatingFromSend = true);
                      _recalculate();
                    },
                  ),
                  const SizedBox(height: 24),
                  Divider(
                      color: AppColors.getDividerColor(context), thickness: 1),
                  const SizedBox(height: 24),
                  Text('Recipient gets',
                      style: TextStyle(
                          fontSize: 14,
                          color: AppColors.getTextSecondaryColor(context),
                          fontWeight: FontWeight.w500)),
                  const SizedBox(height: 12),
                  _buildAmountRow(
                    currencyCode: _receiveCurrency,
                    controller: _receiveCtrl,
                    onCurrencyTap: () => _showCurrencyPicker(isSend: false),
                    isCalculatedField:
                        _isCalculatingFromSend && _receiveCtrl.text.isNotEmpty,
                    onChanged: (v) {
                      setState(() => _isCalculatingFromSend = false);
                      _recalculate();
                    },
                  ),
                  const SizedBox(height: 32),
                  Divider(
                      color: AppColors.getDividerColor(context), thickness: 1),
                  const SizedBox(height: 24),

                  // ── Paying with row ──────────────────────────────────
                  Row(
                    children: [
                      Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                              color: AppColors.primaryPink.withOpacity(0.1),
                              shape: BoxShape.circle),
                          child: const Icon(CupertinoIcons.creditcard_fill,
                              color: AppColors.primaryPink, size: 22)),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Paying with',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.getTextSecondaryColor(
                                        context))),
                            const SizedBox(height: 2),
                            Text(
                                hasAccount
                                    ? '$_sendCurrency balance · ${_sendBalance.toStringAsFixed(2)} $_sendCurrency'
                                    : 'No $_sendCurrency account',
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.getTextPrimaryColor(
                                        context))),
                          ],
                        ),
                      ),
                      if (_isInsufficient)
                        Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                                color: Colors.orange.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12)),
                            child: Text(
                                'Short ${(_sendAmount - _sendBalance).toStringAsFixed(2)}',
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.orange))),
                    ],
                  ),

                  // ── Top-up hint banner ───────────────────────────────
                  if (_isInsufficient) ...[
                    const SizedBox(height: 16),
                    if (_shouldSwitchToReceiveCurrency)
                      // Cross-currency: user has receive currency → suggest direct transfer
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(14),
                          border:
                              Border.all(color: Colors.orange.withOpacity(0.2)),
                        ),
                        child: Row(children: [
                          const Icon(CupertinoIcons.lightbulb_fill,
                              color: Colors.orange, size: 18),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'You already have $_receiveCurrency. Switch "You send" to $_receiveCurrency to transfer directly — no conversion fee needed.',
                              style: const TextStyle(
                                  fontSize: 13,
                                  color: Colors.orange,
                                  height: 1.4),
                            ),
                          ),
                        ]),
                      )
                    else
                      // Same-currency short, or cross-currency without receive wallet → show top up
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.primaryPink.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: AppColors.primaryPink.withOpacity(0.2)),
                        ),
                        child: Row(children: [
                          const Icon(CupertinoIcons.arrow_2_circlepath,
                              color: AppColors.primaryPink, size: 18),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'You need ${(_sendAmount - _sendBalance).toStringAsFixed(2)} more $_sendCurrency. Tap "Top up & Send" to convert from another wallet.',
                              style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.primaryPink,
                                  height: 1.4),
                            ),
                          ),
                        ]),
                      ),
                  ],

                  const SizedBox(height: 24),
                  Divider(
                      color: AppColors.getDividerColor(context), thickness: 1),
                  const SizedBox(height: 24),

                  // ── Fee row ──────────────────────────────────────────
                  Row(
                    children: [
                      Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                              color: AppColors.primaryPink.withOpacity(0.1),
                              shape: BoxShape.circle),
                          child: const Icon(CupertinoIcons.doc_text_fill,
                              color: AppColors.primaryPink, size: 22)),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Transfer fees (2.5%)',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.getTextSecondaryColor(
                                        context))),
                            const SizedBox(height: 2),
                            Text(
                              _sendCurrency == _receiveCurrency
                                  ? 'Free'
                                  : _feeAmount > 0
                                      ? '${_feeAmount.toStringAsFixed(2)} $_receiveCurrency'
                                      : '0.00 $_receiveCurrency',
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: _sendCurrency == _receiveCurrency
                                      ? Colors.green
                                      : AppColors.getTextPrimaryColor(context)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // ── Bottom button ────────────────────────────────────────────
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: buttonAction,
                  style: ElevatedButton.styleFrom(
                      backgroundColor: _isInsufficient
                          ? AppColors.primaryPink
                          : AppColors.primaryPink,
                      disabledBackgroundColor:
                          AppColors.primaryPink.withOpacity(0.3),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28)),
                      elevation: 0),
                  child: _isTopUpLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.5, color: Colors.white))
                      : Text(buttonLabel,
                          style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: Colors.white)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAmountRow({
    required String currencyCode,
    required TextEditingController controller,
    required VoidCallback onCurrencyTap,
    required Function(String) onChanged,
    bool isLocked = false,
    bool isCalculatedField = false,
  }) {
    final flag = CurrencyData.getCurrencyFlag(currencyCode);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        GestureDetector(
          onTap: onCurrencyTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
                color: AppColors.getCardColor(context),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                    color: AppColors.getDividerColor(context), width: 1)),
            child: Row(
              children: [
                ClipOval(
                    child: Image.asset(flag,
                        width: 28,
                        height: 28,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                            width: 28,
                            height: 28,
                            color: AppColors.primaryPink.withOpacity(0.1),
                            child: const Icon(CupertinoIcons.flag,
                                color: AppColors.primaryPink, size: 14)))),
                const SizedBox(width: 8),
                Text(currencyCode,
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.getTextPrimaryColor(context))),
                const SizedBox(width: 4),
                isLocked
                    ? Icon(CupertinoIcons.lock,
                        size: 16,
                        color: AppColors.getTextSecondaryColor(context))
                    : Icon(CupertinoIcons.chevron_down,
                        size: 20,
                        color: AppColors.getTextSecondaryColor(context)),
              ],
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: TextField(
            controller: controller,
            onChanged: onChanged,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textAlign: TextAlign.right,
            style: TextStyle(
                fontSize: 36,
                fontWeight: FontWeight.w800,
                color: isCalculatedField
                    ? AppColors.primaryPink
                    : AppColors.getTextPrimaryColor(context)),
            decoration: InputDecoration(
                hintText: '0.00',
                hintStyle: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.w800,
                    color: AppColors.getTextSecondaryColor(context)
                        .withOpacity(0.4)),
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _TopUpSheet widget
// ─────────────────────────────────────────────────────────────────────────────

class _TopUpSheet extends StatefulWidget {
  final double shortfall;
  final String sendCurrency;
  final List<Map<String, dynamic>> viableSources;
  final Function(String code, double costInSource) onConfirm;

  const _TopUpSheet({
    required this.shortfall,
    required this.sendCurrency,
    required this.viableSources,
    required this.onConfirm,
  });

  @override
  State<_TopUpSheet> createState() => _TopUpSheetState();
}

class _TopUpSheetState extends State<_TopUpSheet> {
  String? _selectedCode;

  Map<String, dynamic>? get _selected => _selectedCode == null
      ? null
      : widget.viableSources.firstWhere((v) => v['code'] == _selectedCode);

  @override
  Widget build(BuildContext context) {
    final grossNeeded = widget.shortfall / (1 - 0.025);
    final feeInSend = grossNeeded * 0.025;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.getSurfaceColor(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 28,
        top: 20,
        left: 24,
        right: 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: AppColors.getDividerColor(context).withOpacity(0.5),
                    borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 20),

            // Header
            Row(children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: AppColors.primaryPink.withOpacity(0.1),
                    shape: BoxShape.circle),
                child: const Icon(CupertinoIcons.arrow_2_circlepath,
                    color: AppColors.primaryPink, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Top Up & Send',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.getTextPrimaryColor(context))),
                      const SizedBox(height: 2),
                      Text(
                          'Short ${widget.shortfall.toStringAsFixed(2)} ${widget.sendCurrency} — pick a wallet to convert from',
                          style: TextStyle(
                              fontSize: 12,
                              color: AppColors.getTextSecondaryColor(context))),
                    ]),
              ),
            ]),

            const SizedBox(height: 22),

            Text('Select wallet to convert from:',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.getTextSecondaryColor(context))),
            const SizedBox(height: 12),

            // Wallet options
            ...widget.viableSources.map((src) {
              final code = src['code'] as String;
              final balance = src['balance'] as double;
              final cost = src['cost_in_source'] as double;
              final rateSendPerSource = src['rate_send_per_source'] as double;
              final isSelected = _selectedCode == code;

              return GestureDetector(
                onTap: () => setState(() => _selectedCode = code),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.primaryPink.withOpacity(0.06)
                        : AppColors.getCardColor(context),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primaryPink
                          : AppColors.getDividerColor(context),
                      width: isSelected ? 2 : 1,
                    ),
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
                                color: AppColors.primaryPink.withOpacity(0.1),
                                child: const Icon(CupertinoIcons.flag,
                                    color: AppColors.primaryPink, size: 18)))),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Text(code,
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.getTextPrimaryColor(
                                          context))),
                              const SizedBox(width: 8),
                              Text('(${balance.toStringAsFixed(2)} available)',
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.getTextSecondaryColor(
                                          context))),
                            ]),
                            const SizedBox(height: 3),
                            Text(
                              'Deduct ${cost.toStringAsFixed(2)} $code  ·  1 $code = ${rateSendPerSource.toStringAsFixed(4)} ${widget.sendCurrency}',
                              style: TextStyle(
                                  fontSize: 12,
                                  color:
                                      AppColors.getTextSecondaryColor(context)),
                            ),
                          ]),
                    ),
                    const SizedBox(width: 8),
                    if (isSelected)
                      const Icon(CupertinoIcons.checkmark_circle_fill,
                          color: AppColors.primaryPink, size: 22)
                    else
                      Icon(CupertinoIcons.circle,
                          color: AppColors.getDividerColor(context), size: 22),
                  ]),
                ),
              );
            }),

            // Breakdown card — shown when a currency is selected
            if (_selected != null) ...[
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: AppColors.primaryPink.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: AppColors.primaryPink.withOpacity(0.2))),
                child: Column(children: [
                  _breakdownRow(
                    context,
                    'You deduct',
                    '${(_selected!['cost_in_source'] as double).toStringAsFixed(2)} $_selectedCode',
                  ),
                  const SizedBox(height: 8),
                  _breakdownRow(
                    context,
                    'Gross converted',
                    '${grossNeeded.toStringAsFixed(2)} ${widget.sendCurrency}',
                  ),
                  const SizedBox(height: 8),
                  _breakdownRow(
                    context,
                    'Conversion fee (2.5%)',
                    '- ${feeInSend.toStringAsFixed(2)} ${widget.sendCurrency}',
                    valueColor: Colors.red.shade400,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Divider(
                        color:
                            AppColors.getDividerColor(context).withOpacity(0.5),
                        height: 1),
                  ),
                  _breakdownRow(
                    context,
                    'Added to ${widget.sendCurrency} wallet',
                    '+${widget.shortfall.toStringAsFixed(2)} ${widget.sendCurrency}',
                    valueColor: AppColors.primaryPink,
                    bold: true,
                  ),
                ]),
              ),
            ],

            const SizedBox(height: 24),

            // Confirm button
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _selected == null
                    ? null
                    : () => widget.onConfirm(
                          _selectedCode!,
                          _selected!['cost_in_source'] as double,
                        ),
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryPink,
                    disabledBackgroundColor:
                        AppColors.primaryPink.withOpacity(0.3),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28)),
                    elevation: 0),
                child: Text(
                  _selected == null
                      ? 'Select a wallet first'
                      : 'Convert & Continue',
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _breakdownRow(
    BuildContext context,
    String label,
    String value, {
    Color? valueColor,
    bool bold = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: TextStyle(
                fontSize: 12, color: AppColors.getTextSecondaryColor(context))),
        Text(value,
            style: TextStyle(
                fontSize: 12,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                color: valueColor ?? AppColors.getTextPrimaryColor(context))),
      ],
    );
  }
}
