import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/views/pages/Transactions/transaction_detail_page.dart';

class TransactionItem extends StatelessWidget {
  final Map<String, dynamic> transaction;

  const TransactionItem({super.key, required this.transaction});

  String get _type => transaction['transaction_type'] as String;
  String get _desc => (transaction['description'] ?? '').toString();
  String get _currency => transaction['currency_code'] as String;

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

  String? get _cardLast4 {
    final m1 = RegExp(r'ending in (\d{4})').firstMatch(_desc);
    if (m1 != null) return m1.group(1);
    final m2 =
        RegExp(r'[*x]{4}(\d{4})', caseSensitive: false).firstMatch(_desc);
    if (m2 != null) return m2.group(1);
    return null;
  }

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
        return remainder.contains(' | ')
            ? remainder.split(' | ').first.trim()
            : remainder;
      }
    }
    return fallback;
  }

  bool get _isConversionOut => _type == 'conversion' && _desc.contains('| To:');
  bool get _isConversionIn =>
      _type == 'conversion' && _desc.contains('| From:');

  String get _conversionToCurrency {
    final m = RegExp(r'\| To: (\w+)').firstMatch(_desc);
    return m?.group(1) ?? '';
  }

  String get _conversionFromCurrency {
    final m = RegExp(r'\| From: (\w+)').firstMatch(_desc);
    return m?.group(1) ?? '';
  }

  bool get _isCredit =>
      _type == 'deposit' ||
      _type == 'transfer_in' ||
      (_type == 'conversion' && _isConversionIn);

  String get _listTitle {
    switch (_type) {
      case 'transfer_out':
        final toName = _extractName('');
        return toName.isNotEmpty ? 'Transfer to $toName' : 'Transfer';

      case 'transfer_in':
        if (_desc.startsWith('Refund')) return 'Refund Received';
        if (_desc.startsWith('Split bill')) {
          final name = _desc.replaceFirst('Split bill payment: ', '').trim();
          return name.isNotEmpty ? name : 'Split Bill Payment';
        }
        final fromName = _extractName('');
        return fromName.isNotEmpty ? 'Receive from $fromName' : 'Received';

      case 'deposit':
        if (_isReload) return 'Reload';
        return _extractName(_desc.isNotEmpty ? _desc : 'Received');

      case 'withdrawal':
        if (_isQrPayment) return _desc.isNotEmpty ? _desc : 'Payment';
        return _extractName(_desc.isNotEmpty ? _desc : 'Sent');

      case 'conversion':
        if (_isConversionOut) {
          final to = _conversionToCurrency;
          return to.isNotEmpty ? 'Convert to $to' : 'Conversion';
        }
        if (_isConversionIn) {
          final from = _conversionFromCurrency;
          return from.isNotEmpty ? 'Convert from $from' : 'Conversion';
        }
        return 'Conversion';

      case 'payment':
        // description: "MerchantName · Note"
        final parts = _desc.split(' · ');
        return parts.isNotEmpty ? parts.first.trim() : 'Payment';

      default:
        return _desc.isNotEmpty ? _desc : 'Transaction';
    }
  }

  String get _listSubLabel {
    switch (_type) {
      case 'transfer_out':
        return 'Transfer';
      case 'transfer_in':
        if (_desc.startsWith('Refund')) return 'Refund';
        if (_desc.startsWith('Split bill')) return 'Split Bill';
        return 'Transfer received';
      case 'deposit':
        if (_isReload) {
          final last4 = _cardLast4;
          return last4 != null ? 'via Debit Card ($last4)' : 'via Debit Card';
        }
        return 'QR Received';
      case 'withdrawal':
        if (_isQrPayment) return 'Payment';
        return 'Transfer';
      case 'conversion':
        if (_isConversionOut) {
          final to = _conversionToCurrency;
          return to.isNotEmpty ? '$_currency → $to' : 'Conversion';
        }
        if (_isConversionIn) {
          final from = _conversionFromCurrency;
          return from.isNotEmpty ? '$from → $_currency' : 'Conversion';
        }
        return 'Conversion';
      case 'payment':
        return 'QR Payment';
      default:
        return _type.replaceAll('_', ' ');
    }
  }

  @override
  Widget build(BuildContext context) {
    final amount = transaction['amount'] as double;
    final createdAt = transaction['created_at'];

    final amountColor = _isCredit
        ? AppColors.primaryPink
        : AppColors.getTextPrimaryColor(context);

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TransactionDetailPage(transaction: transaction),
        ),
      ),
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _buildIcon(context),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _formatDateTime(createdAt),
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.getTextSecondaryColor(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _listTitle,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.getTextPrimaryColor(context),
                      letterSpacing: -0.1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _listSubLabel,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.getTextSecondaryColor(context),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '${_isCredit ? '+' : '-'}${amount.toStringAsFixed(2)} $_currency',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: amountColor,
                letterSpacing: -0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIcon(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    IconData icon;
    switch (_type) {
      case 'deposit':
      case 'transfer_in':
        icon = CupertinoIcons.arrow_down;
        break;
      case 'withdrawal':
      case 'transfer_out':
        icon = CupertinoIcons.arrow_up;
        break;
      case 'conversion':
        icon = _isConversionIn
            ? CupertinoIcons.arrow_down
            : CupertinoIcons.arrow_up;
        break;
      case 'payment':
        icon = CupertinoIcons.creditcard;
        break;
      default:
        icon = CupertinoIcons.doc_text;
    }
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.primaryPink.withOpacity(0.15)
            : AppColors.primaryPink.withOpacity(0.1),
        shape: BoxShape.circle,
        border:
            Border.all(color: AppColors.primaryPink.withOpacity(0.2), width: 1),
      ),
      child: Icon(icon, color: AppColors.primaryPink, size: 20),
    );
  }

  String _formatDateTime(dynamic createdAt) {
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
      return '${dt.day} ${months[dt.month - 1]}, $hour:$minute';
    } catch (_) {
      return '';
    }
  }
}
