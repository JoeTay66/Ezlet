// lib/views/widgets/addMoney/add_card_sheet.dart
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/stripe_payment_service.dart';

class AddCardSheet extends StatefulWidget {
  final String currency;
  final Future<void> Function(Map<String, dynamic> paymentMethod) onCardSaved;

  const AddCardSheet({
    super.key,
    required this.currency,
    required this.onCardSaved,
  });

  /// Convenience method to show the sheet
  static Future<void> show(
    BuildContext context, {
    required String currency,
    required Future<void> Function(Map<String, dynamic> paymentMethod)
        onCardSaved,
  }) {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      isScrollControlled: true,
      builder: (ctx) => AddCardSheet(
        currency: currency,
        onCardSaved: onCardSaved,
      ),
    );
  }

  @override
  State<AddCardSheet> createState() => _AddCardSheetState();
}

class _AddCardSheetState extends State<AddCardSheet> {
  CardFieldInputDetails? _cardDetails;
  bool _isSaving = false;
  String? _error;

  Future<void> _saveCard() async {
    if (_cardDetails == null || !_cardDetails!.complete) {
      setState(() => _error = 'Please enter complete card details');
      return;
    }
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      final paymentMethod =
          await StripePaymentService.addPaymentMethodWithCardField(
        context,
        widget.currency,
        _cardDetails!,
      );
      if (paymentMethod != null && mounted) {
        Navigator.pop(context);
        await widget.onCardSaved(paymentMethod);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _error = _parseError(e.toString());
        });
      }
    }
  }

  String _parseError(String error) {
    if (error.contains('canceled') || error.contains('cancelled'))
      return 'Cancelled';
    if (error.contains('network') || error.contains('connection'))
      return 'Network error. Check your connection.';
    if (error.contains('declined')) return 'Card declined. Try another card.';
    if (error.contains('invalid')) return 'Invalid card details.';
    return error.length > 100 ? '${error.substring(0, 100)}...' : error;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Header
            Row(
              children: [
                const Text(
                  'Add Card',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Colors.black,
                  ),
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primaryPink.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: AppColors.primaryPink.withOpacity(0.3)),
                  ),
                  child: Text(
                    widget.currency,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryPink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Card will be saved to your ${widget.currency} wallet',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
            ),
            const SizedBox(height: 24),

            // Error banner
            if (_error != null) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.red.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline,
                        color: Colors.red, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(_error!,
                          style: const TextStyle(
                              color: Colors.red, fontSize: 12)),
                    ),
                    GestureDetector(
                      onTap: () => setState(() => _error = null),
                      child: const Icon(CupertinoIcons.xmark,
                          color: Colors.red, size: 14),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Card field label
            Text(
              'Card details',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 8),

            // Stripe CardField
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF9F9F9),
                border: Border.all(
                  color: _error != null
                      ? Colors.red.withOpacity(0.5)
                      : AppColors.primaryPink.withOpacity(0.3),
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: CardField(
                onCardChanged: (details) =>
                    setState(() => _cardDetails = details),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                ),
                style: const TextStyle(color: Colors.black, fontSize: 16),
              ),
            ),
            const SizedBox(height: 28),

            // Save button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: (_isSaving ||
                        _cardDetails == null ||
                        !(_cardDetails!.complete))
                    ? null
                    : _saveCard,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryPink,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor:
                      AppColors.primaryPink.withOpacity(0.35),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2.5),
                      )
                    : const Text(
                        'Save Card',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800),
                      ),
              ),
            ),
            const SizedBox(height: 14),

            // Stripe badge
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(CupertinoIcons.lock_fill,
                      size: 11, color: Colors.grey.shade400),
                  const SizedBox(width: 4),
                  Text(
                    'Secured by Stripe',
                    style: TextStyle(
                        fontSize: 11, color: Colors.grey.shade400),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}