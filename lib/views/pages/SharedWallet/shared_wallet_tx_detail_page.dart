// lib/views/pages/SharedWallet/shared_wallet_tx_detail_page.dart
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/data/app_colors.dart';

class SharedWalletTxDetailPage extends StatelessWidget {
  final Map<String, dynamic> tx;
  final String currency;

  const SharedWalletTxDetailPage({
    super.key,
    required this.tx,
    required this.currency,
  });

  bool get _isTopup => (tx['type'] ?? '') == 'topup';
  double get _amount => double.tryParse(tx['amount'].toString()) ?? 0.0;

  @override
  Widget build(BuildContext context) {
    final type = tx['type'] ?? '';
    final description = tx['description'] ?? (type == 'topup' ? 'Top-up' : 'Expense');
    final username = tx['username'] ?? '';
    final createdAt = tx['created_at'];
    final referenceId = tx['reference_id'] as String?;
    final id = tx['id'];
    final splitType = tx['split_type'] as String?;

    final amountColor = _isTopup ? Colors.green.shade600 : AppColors.warningRed;
    final amountSign = _isTopup ? '+' : '-';

    final typeLabel = _isTopup ? 'Top-up' : 'Expense';

    return Scaffold(
      backgroundColor: AppColors.getBackgroundColor(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: AppColors.getCardColor(context),
                shape: BoxShape.circle),
            child: Icon(CupertinoIcons.back,
                color: AppColors.getTextPrimaryColor(context)),
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Transaction Details',
          style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.getTextPrimaryColor(context)),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // ── Amount hero ──────────────────────────────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
              decoration: BoxDecoration(
                color: amountColor.withOpacity(0.07),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: amountColor.withOpacity(0.2)),
              ),
              child: Column(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: amountColor.withOpacity(0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _isTopup
                          ? CupertinoIcons.arrow_down_circle_fill
                          : CupertinoIcons.arrow_up_circle_fill,
                      color: amountColor,
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '$amountSign${_amount.toStringAsFixed(2)} $currency',
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: amountColor,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.getTextPrimaryColor(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    typeLabel,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.getTextSecondaryColor(context),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── Detail rows ──────────────────────────────────────
            Container(
              decoration: BoxDecoration(
                color: AppColors.getCardColor(context),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.getDividerColor(context)),
              ),
              child: Column(
                children: [
                  _row(context, label: 'Type', value: typeLabel),
                  _divider(context),
                  _row(context, label: 'Description', value: description),
                  _divider(context),
                  _row(context, label: 'By', value: username.isNotEmpty ? username : '-'),
                  _divider(context),
                  _row(context, label: 'Date & Time', value: _formatDateTime(createdAt)),
                  _divider(context),
                  _row(context, label: 'Currency', value: currency),
                  if (splitType != null && splitType.isNotEmpty && splitType != 'none') ...[
                    _divider(context),
                    _row(context, label: 'Split', value: splitType == 'equal' ? 'Split equally' : splitType),
                  ],
                  if (referenceId != null && referenceId.isNotEmpty) ...[
                    _divider(context),
                    _row(context, label: 'Reference ID', value: referenceId, canCopy: true),
                  ],
                  if (id != null) ...[
                    _divider(context),
                    _row(context, label: 'Transaction ID', value: '#$id', canCopy: true),
                  ],
                ],
              ),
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
    bool canCopy = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.getTextSecondaryColor(context),
              ),
            ),
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    value,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.getTextPrimaryColor(context),
                    ),
                  ),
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
                    child: Icon(
                      CupertinoIcons.doc_on_doc,
                      size: 14,
                      color: AppColors.getTextSecondaryColor(context),
                    ),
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

  String _formatDateTime(dynamic createdAt) {
    try {
      final dt = createdAt is DateTime
          ? createdAt.toLocal()
          : DateTime.parse(createdAt.toString()).toLocal();
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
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