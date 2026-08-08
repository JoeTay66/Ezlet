import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/data/app_colors.dart';

class TransactionDetailPage extends StatelessWidget {
  final Map<String, dynamic> transaction;

  const TransactionDetailPage({super.key, required this.transaction});

  String get _type => transaction['transaction_type'] as String;
  String get _desc => (transaction['description'] ?? '').toString();
  String get _currency => transaction['currency_code'] as String;
  double get _amount => (transaction['amount'] as num).toDouble();

  double get _feeAmount {
    final v = transaction['fee_amount'];
    if (v == null) return 0.0;
    return double.tryParse(v.toString()) ?? 0.0;
  }

  double get _transferSendAmount =>
      double.tryParse(transaction['transfer_send_amount']?.toString() ?? '0') ??
      0.0;

  double get _convertedAmount =>
      double.tryParse(transaction['converted_amount']?.toString() ?? '0') ??
      0.0;

  String get _convertedCurrency =>
      (transaction['converted_currency'] ?? '').toString();

  String get _sendCurrency => (transaction['send_currency'] ?? '').toString();

  double? get _exchangeRate {
    final v = transaction['exchange_rate'];
    if (v == null) return null;
    return double.tryParse(v.toString());
  }

  bool get _isCrossCurrencyTransfer {
    if (_type == 'transfer_out') {
      return _convertedCurrency.isNotEmpty && _convertedCurrency != _currency;
    }
    if (_type == 'transfer_in') {
      return _sendCurrency.isNotEmpty && _sendCurrency != _currency;
    }
    return false;
  }

  String get _transferRateDisplay {
    final rate = _exchangeRate;
    if (rate == null || rate <= 0) return '';
    if (_type == 'transfer_out') {
      return '1 $_currency = ${rate.toStringAsFixed(4)} $_convertedCurrency';
    }
    if (_type == 'transfer_in') {
      return '1 $_sendCurrency = ${rate.toStringAsFixed(4)} $_currency';
    }
    return '';
  }

  bool get _isReload =>
      _desc.startsWith('Stripe top-up:') ||
      _desc.startsWith('Add Money via') ||
      _desc.startsWith('Manual balance') ||
      _desc.toLowerCase().contains('reload') ||
      _desc.toLowerCase().contains('top-up') ||
      _desc.toLowerCase().contains('topup') ||
      _desc.startsWith('Top up') ||
      _desc.startsWith('Top-up');

  bool get _isQrPayment =>
      _type == 'withdrawal' &&
      !_desc.toLowerCase().startsWith('sent to') &&
      !_desc.toLowerCase().startsWith('transfer to');
  String _extractName(String fallback) {
    for (final prefix in [
      'Transfer to ',
      'Sent to ',
      'Received from ',
      'Transfer received from ',
      'Split bill payment from ',
      'Refund received from ',
    ]) {
      if (_desc.toLowerCase().startsWith(prefix.toLowerCase())) {
        final remainder = _desc.substring(prefix.length).trim();
        String name = remainder.contains(' | ')
            ? remainder.split(' | ').first.trim()
            : remainder;
        if (name.contains(' · ')) {
          name = name.split(' · ').first.trim();
        }
        return name;
      }
    }
    return fallback;
  }

  String _extractUserNote() {
    if (_desc.contains(' | ')) return _desc.split(' | ').last.trim();
    if (_desc.contains(' · ')) return _desc.split(' · ').last.trim();
    return 'Fund Transfer';
  }

  bool get _isConversionOut => _type == 'conversion' && _desc.contains('| To:');
  bool get _isConversionIn =>
      _type == 'conversion' && _desc.contains('| From:');
  bool get _isConversionType => _type == 'conversion';

  String get _conversionFromCurrency {
    if (_isConversionOut) return _currency;
    if (_isConversionIn) {
      final m = RegExp(r'\| From: (\w+)').firstMatch(_desc);
      return m?.group(1) ?? '';
    }
    return '';
  }

  String get _conversionToCurrency {
    if (_isConversionIn) return _currency;
    if (_isConversionOut) {
      final m = RegExp(r'\| To: (\w+)').firstMatch(_desc);
      return m?.group(1) ?? '';
    }
    return '';
  }

  String get _conversionRate {
    final m = RegExp(r'\| Rate: ([^|]+)').firstMatch(_desc);
    return m?.group(1)?.trim() ?? '';
  }

  double get _conversionFeeValue {
    if (_isConversionOut) {
      final m = RegExp(r'\| Fee: ([\d.]+)').firstMatch(_desc);
      if (m != null) return double.tryParse(m.group(1)!) ?? 0.0;
      return 0.0;
    }
    if (_isConversionIn) return _feeAmount;
    return 0.0;
  }

  double get _conversionNetValue => _isConversionIn ? _amount : 0.0;
  double get _conversionGrossValue =>
      _isConversionIn ? (_amount + _feeAmount) : 0.0;

  String get _conversionFeeDisplay {
    final fee = _conversionFeeValue;
    if (fee <= 0) return '';
    final feeCurrency =
        _conversionToCurrency.isNotEmpty ? _conversionToCurrency : _currency;
    return '${fee.toStringAsFixed(2)} $feeCurrency';
  }

  String get _conversionGrossDisplay {
    if (!_isConversionIn) return '';
    final gross = _conversionGrossValue;
    if (gross <= 0) return '';
    return '${gross.toStringAsFixed(2)} $_currency';
  }

  bool get _isCredit =>
      _type == 'deposit' ||
      _type == 'transfer_in' ||
      (_type == 'conversion' && _isConversionIn);

  // payment = merchant QR — debit, NOT credit

  String get _detailTypeLabel {
    switch (_type) {
      case 'transfer_out':
        return 'Transfer sent';
      case 'transfer_in':
        if (_desc.startsWith('Refund')) return 'Refund';
        if (_desc.startsWith('Split bill')) return 'Split Bill';
        return 'Transfer received';
      case 'deposit':
        if (_isReload) return 'Reload';
        return 'QR Received';
      case 'withdrawal':
        if (_isQrPayment) return 'Payment';
        return 'Transfer sent';
      case 'conversion':
        return 'Conversion';
      case 'payment':
        return 'Merchant Payment';
      case 'fee':
        return 'Service Fee';
      default:
        return _type.replaceAll('_', ' ');
    }
  }

  String? get _paymentDetails {
    switch (_type) {
      case 'transfer_out':
        return _extractUserNote();
      case 'transfer_in':
        if (_desc.startsWith('Refund')) return null;
        if (_desc.startsWith('Split bill')) return null;
        return _extractUserNote();
      case 'deposit':
        if (_isReload) return 'Credit / Debit Card';
        return null;
      case 'withdrawal':
        if (_isQrPayment) return 'Payment - $_desc';
        return _extractUserNote();
      case 'payment':
        return _desc.contains(' · ') ? _desc.split(' · ').last.trim() : null;
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final createdAt = transaction['created_at'];
    final balanceBefore = transaction['balance_before'] as double?;
    final balanceAfter = transaction['balance_after'] as double?;
    final referenceId = transaction['reference_id'] as String?;
    final id = transaction['id'];

    final amountColor =
        _isCredit ? AppColors.primaryPink : AppColors.warningRed;
    final amountSign = _isCredit ? '+' : '-';
    final paymentDetails = _paymentDetails;

    final convFromCur = _conversionFromCurrency;
    final convToCur = _conversionToCurrency;
    final convRate = _conversionRate;
    final convFeeDisplay = _conversionFeeDisplay;
    final convGrossDisplay = _conversionGrossDisplay;
    final transferRate = _transferRateDisplay;
    final rate = _exchangeRate ?? 0.0;

    final outGross =
        (_isCrossCurrencyTransfer && _type == 'transfer_out' && rate > 0)
            ? _amount * rate
            : 0.0;
    final outFee = outGross > 0 ? outGross - _convertedAmount : 0.0;
    final outHasFee = outFee > 0.001 && outGross > 0;

    final inGross = (_isCrossCurrencyTransfer &&
            _type == 'transfer_in' &&
            rate > 0 &&
            _transferSendAmount > 0)
        ? _transferSendAmount * rate
        : 0.0;
    final inFee = inGross > 0 ? inGross - _amount : 0.0;
    final inHasFee = inFee > 0.001 && inGross > 0;

    String conversionHeroSubtitle = _detailTypeLabel;
    if (_isConversionType) {
      if (convFromCur.isNotEmpty && convToCur.isNotEmpty) {
        conversionHeroSubtitle = '$convFromCur → $convToCur';
      }
    } else if (_isCrossCurrencyTransfer) {
      if (_type == 'transfer_out') {
        conversionHeroSubtitle = '$_currency → $_convertedCurrency';
      } else if (_type == 'transfer_in') {
        conversionHeroSubtitle = '$_sendCurrency → $_currency';
      }
    }

    // For payment type hero subtitle
    final merchantName = (_type == 'payment' && _desc.contains(' · '))
        ? _desc.split(' · ').first.trim()
        : (_type == 'payment' ? _desc : conversionHeroSubtitle);

    return Scaffold(
      backgroundColor: AppColors.getBackgroundColor(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: AppColors.getCardColor(context), shape: BoxShape.circle),
            child: Icon(CupertinoIcons.back,
                color: AppColors.getTextPrimaryColor(context)),
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Transaction Details',
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.getTextPrimaryColor(context))),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // ── Amount hero ──────────────────────────────────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
              decoration: BoxDecoration(
                color: amountColor.withOpacity(0.07),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: amountColor.withOpacity(0.2)),
              ),
              child: Column(children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                      color: amountColor.withOpacity(0.12),
                      shape: BoxShape.circle),
                  child: Icon(
                      _type == 'payment'
                          ? CupertinoIcons.creditcard
                          : (_isCredit
                              ? CupertinoIcons.arrow_down_circle_fill
                              : CupertinoIcons.arrow_up_circle_fill),
                      color: amountColor,
                      size: 28),
                ),
                const SizedBox(height: 14),
                Text(
                  '$amountSign${_amount.toStringAsFixed(2)} $_currency',
                  style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: amountColor,
                      letterSpacing: -0.5),
                ),
                const SizedBox(height: 6),
                Text(
                  _type == 'payment' ? merchantName : conversionHeroSubtitle,
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.getTextPrimaryColor(context)),
                ),
              ]),
            ),

            const SizedBox(height: 20),

            // ── Detail card ──────────────────────────────────────────
            Container(
              decoration: BoxDecoration(
                color: AppColors.getCardColor(context),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.getDividerColor(context)),
              ),
              child: Column(children: [
                _row(context,
                    label: 'Transaction Type', value: _detailTypeLabel),

                // ── Payment (merchant QR) ────────────────────────────
                if (_type == 'payment') ...[
                  _divider(context),
                  _row(context,
                      label: 'Merchant',
                      value: _desc.contains(' · ')
                          ? _desc.split(' · ').first.trim()
                          : _desc),
                  _divider(context),
                  _row(context,
                      label: 'Note',
                      value: _desc.contains(' · ')
                          ? _desc.split(' · ').last.trim()
                          : '—'),
                  _divider(context),
                  _row(context,
                      label: 'Amount Paid',
                      value: '${_amount.toStringAsFixed(2)} $_currency',
                      valueColor: AppColors.warningRed),
                ],

                // ── Transfer out ─────────────────────────────────────
                if (_type == 'transfer_out') ...[
                  _divider(context),
                  _row(context,
                      label: 'Transfer To', value: _extractName('Recipient')),
                  if (paymentDetails != null) ...[
                    _divider(context),
                    _row(context,
                        label: 'Payment Details', value: paymentDetails),
                  ],
                  _divider(context),
                  _row(context,
                      label: 'You Sent',
                      value: '${_amount.toStringAsFixed(2)} $_currency'),
                  if (!_isCrossCurrencyTransfer) ...[
                    _divider(context),
                    _row(context,
                        label: 'Recipient Gets',
                        value: '${_amount.toStringAsFixed(2)} $_currency',
                        valueColor: AppColors.primaryPink),
                  ],
                  if (_isCrossCurrencyTransfer) ...[
                    if (transferRate.isNotEmpty) ...[
                      _divider(context),
                      _row(context,
                          label: 'Exchange Rate', value: transferRate),
                    ],
                    if (outHasFee) ...[
                      _divider(context),
                      _row(context,
                          label: 'Gross Amount',
                          value:
                              '${outGross.toStringAsFixed(2)} $_convertedCurrency'),
                      _divider(context),
                      _row(context,
                          label: 'Transfer Fee',
                          value:
                              '- ${outFee.toStringAsFixed(2)} $_convertedCurrency',
                          valueColor: Colors.red.shade400),
                    ],
                    _divider(context),
                    _row(context,
                        label: 'Recipient Gets',
                        value:
                            '${_convertedAmount.toStringAsFixed(2)} $_convertedCurrency',
                        valueColor: AppColors.primaryPink),
                  ],
                ],

                // ── Transfer in ──────────────────────────────────────
                if (_type == 'transfer_in' &&
                    !_desc.startsWith('Refund') &&
                    !_desc.startsWith('Split bill')) ...[
                  _divider(context),
                  _row(context,
                      label: 'Received From', value: _extractName('Sender')),
                  if (paymentDetails != null) ...[
                    _divider(context),
                    _row(context,
                        label: 'Payment Details', value: paymentDetails),
                  ],
                  if (_isCrossCurrencyTransfer) ...[
                    _divider(context),
                    _row(context,
                        label: 'Sender Sent',
                        value:
                            '${_transferSendAmount.toStringAsFixed(2)} $_sendCurrency'),
                    if (transferRate.isNotEmpty) ...[
                      _divider(context),
                      _row(context,
                          label: 'Exchange Rate', value: transferRate),
                    ],
                    if (inHasFee) ...[
                      _divider(context),
                      _row(context,
                          label: 'Gross Amount',
                          value: '${inGross.toStringAsFixed(2)} $_currency'),
                      _divider(context),
                      _row(context,
                          label: 'Transfer Fee',
                          value: '- ${inFee.toStringAsFixed(2)} $_currency',
                          valueColor: Colors.red.shade400),
                    ],
                  ],
                  _divider(context),
                  _row(context,
                      label: 'You Received',
                      value: '${_amount.toStringAsFixed(2)} $_currency',
                      valueColor: AppColors.primaryPink),
                ],

                // ── Transfer in (Refund / Split bill) ────────────────
                if (_type == 'transfer_in' &&
                    (_desc.startsWith('Refund') ||
                        _desc.startsWith('Split bill'))) ...[
                  _divider(context),
                  _row(context,
                      label: 'Received From', value: _extractName('Sender')),
                  _divider(context),
                  _row(context,
                      label: 'You Received',
                      value: '${_amount.toStringAsFixed(2)} $_currency',
                      valueColor: AppColors.primaryPink),
                ],

                // ── Other paymentDetails (deposit / withdrawal) ───────
                if (_type != 'transfer_out' &&
                    _type != 'transfer_in' &&
                    _type != 'payment' &&
                    paymentDetails != null) ...[
                  _divider(context),
                  _row(context,
                      label: 'Payment Details', value: paymentDetails),
                ],

                // ── Conversion rows ──────────────────────────────────
                if (_isConversionType) ...[
                  if (_isConversionOut) ...[
                    _divider(context),
                    _row(context,
                        label: 'From',
                        value:
                            convFromCur.isNotEmpty ? convFromCur : _currency),
                    _divider(context),
                    _row(context,
                        label: 'To',
                        value: convToCur.isNotEmpty ? convToCur : '—'),
                    if (convRate.isNotEmpty) ...[
                      _divider(context),
                      _row(context, label: 'Exchange Rate', value: convRate),
                    ],
                    _divider(context),
                    _row(context,
                        label: 'You Sent',
                        value: '${_amount.toStringAsFixed(2)} $_currency'),
                    if (convFeeDisplay.isNotEmpty) ...[
                      _divider(context),
                      _row(context,
                          label: 'Conversion Fee (2.5%)',
                          value: '- $convFeeDisplay',
                          valueColor: Colors.red.shade400),
                    ],
                  ],
                  if (_isConversionIn) ...[
                    _divider(context),
                    _row(context,
                        label: 'From',
                        value: convFromCur.isNotEmpty ? convFromCur : '—'),
                    _divider(context),
                    _row(context,
                        label: 'To',
                        value: convToCur.isNotEmpty ? convToCur : _currency),
                    if (convRate.isNotEmpty) ...[
                      _divider(context),
                      _row(context, label: 'Exchange Rate', value: convRate),
                    ],
                    if (convGrossDisplay.isNotEmpty) ...[
                      _divider(context),
                      _row(context,
                          label: 'Gross Amount', value: convGrossDisplay),
                    ],
                    if (convFeeDisplay.isNotEmpty) ...[
                      _divider(context),
                      _row(context,
                          label: 'Conversion Fee (2.5%)',
                          value: '- $convFeeDisplay',
                          valueColor: Colors.red.shade400),
                    ],
                    _divider(context),
                    _row(context,
                        label: 'Net Received',
                        value:
                            '${_conversionNetValue.toStringAsFixed(2)} $_currency',
                        valueColor: AppColors.primaryPink,
                        isBold: true),
                  ],
                ],

                // ── Common rows ──────────────────────────────────────
                _divider(context),
                _row(context,
                    label: 'Date & Time',
                    value: _formatFullDateTime(createdAt)),
                _divider(context),
                _row(context, label: 'Currency', value: _currency),

                if (balanceBefore != null) ...[
                  _divider(context),
                  _row(context,
                      label: 'Balance Before',
                      value: '${balanceBefore.toStringAsFixed(2)} $_currency'),
                ],
                if (balanceAfter != null) ...[
                  _divider(context),
                  _row(context,
                      label: 'Balance After',
                      value: '${balanceAfter.toStringAsFixed(2)} $_currency',
                      isBold: true),
                ],
                if (referenceId != null && referenceId.isNotEmpty) ...[
                  _divider(context),
                  _row(context,
                      label: 'Reference ID', value: referenceId, canCopy: true),
                ],
                if (id != null) ...[
                  _divider(context),
                  _row(context,
                      label: 'Transaction ID', value: '#$id', canCopy: true),
                ],
              ]),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _row(
    BuildContext context, {
    required String label,
    required String value,
    bool isBold = false,
    bool canCopy = false,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(label,
                style: TextStyle(
                    fontSize: 13,
                    color: AppColors.getTextSecondaryColor(context))),
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(value,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight:
                              isBold ? FontWeight.w700 : FontWeight.w600,
                          color: valueColor ??
                              AppColors.getTextPrimaryColor(context))),
                ),
                if (canCopy) ...[
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: value));
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text('$label copied'),
                        backgroundColor: AppColors.primaryPink,
                        behavior: SnackBarBehavior.floating,
                        duration: const Duration(seconds: 2),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ));
                    },
                    child: Icon(CupertinoIcons.doc_on_doc,
                        size: 14,
                        color: AppColors.getTextSecondaryColor(context)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider(BuildContext context) => Divider(
        height: 0,
        thickness: 0.5,
        color: AppColors.getDividerColor(context),
        indent: 16,
        endIndent: 16,
      );

  String _formatFullDateTime(dynamic createdAt) {
    try {
      final dt = createdAt is DateTime
          ? createdAt.toLocal()
          : DateTime.parse(createdAt.toString()).toLocal();
      const months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec'
      ];
      final hour = dt.hour.toString().padLeft(2, '0');
      final minute = dt.minute.toString().padLeft(2, '0');
      final second = dt.second.toString().padLeft(2, '0');
      return '${dt.day} ${months[dt.month - 1]} ${dt.year}  $hour:$minute:$second';
    } catch (_) {
      return createdAt.toString();
    }
  }
}
