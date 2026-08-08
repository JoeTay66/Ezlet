// lib/views/widgets/addMoney/paymentMethod_picker.dart
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/stripe_payment_service.dart';

class PaymentMethodPicker extends StatefulWidget {
  final String currency;
  final String selectedMethod;
  final Function(String, {Map<String, dynamic>? paymentMethodData})
      onMethodSelected;

  const PaymentMethodPicker({
    super.key,
    required this.currency,
    required this.selectedMethod,
    required this.onMethodSelected,
  });

  static void show(
    BuildContext context, {
    required String currency,
    required String selectedMethod,
    required Function(String, {Map<String, dynamic>? paymentMethodData})
        onMethodSelected,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.getSurfaceColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      isScrollControlled: true,
      builder: (context) => PaymentMethodPicker(
        currency: currency,
        selectedMethod: selectedMethod,
        onMethodSelected: onMethodSelected,
      ),
    );
  }

  @override
  State<PaymentMethodPicker> createState() => _PaymentMethodPickerState();
}

class _PaymentMethodPickerState extends State<PaymentMethodPicker> {
  List<Map<String, dynamic>> _savedMethods = [];
  bool _isLoading = false;
  bool _showCardForm = false;
  bool _isSaving = false;
  String? _error;
  CardFieldInputDetails? _cardDetails;

  @override
  void initState() {
    super.initState();
    _loadSavedMethods();
  }


  Future<void> _loadSavedMethods() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final methods =
          await StripePaymentService.getSavedPaymentMethods(widget.currency);
      if (mounted) {
        setState(() {
          _savedMethods = methods;
          _isLoading = false;
        });

        if (widget.selectedMethod.isNotEmpty) {
          final matched = _savedMethods.firstWhere(
            (m) => 'stripe_${m['id']}' == widget.selectedMethod,
            orElse: () => {},
          );
          if (matched.isNotEmpty) {
            widget.onMethodSelected(widget.selectedMethod,
                paymentMethodData: matched);
          }
        }
      }
    } catch (e) {
      if (mounted)
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
    }
  }

  Future<void> _saveCard() async {
    if (_cardDetails == null || !(_cardDetails!.complete)) {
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
      if (paymentMethod != null) {
        final methodId = 'stripe_${paymentMethod['id']}';
        widget.onMethodSelected(methodId, paymentMethodData: paymentMethod);
        if (mounted) Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Row(children: [
            const Icon(CupertinoIcons.checkmark_circle_fill,
                color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Text('Card added for ${widget.currency}!',
                style: const TextStyle(color: Colors.white)),
          ]),
          backgroundColor: AppColors.primaryPink,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          duration: const Duration(seconds: 3),
        ));
      }
    } catch (e) {
      if (mounted)
        setState(() {
          _isSaving = false;
          _error = _parseError(e.toString());
        });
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
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHeader(),
            Flexible(
              child: SingleChildScrollView(
                child: _showCardForm ? _buildCardForm() : _buildMethodList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Row(
        children: [
          if (_showCardForm) ...[
            GestureDetector(
              onTap: () => setState(() {
                _showCardForm = false;
                _error = null;
              }),
              child: const Icon(CupertinoIcons.back,
                  size: 18, color: AppColors.primaryPink),
            ),
            const SizedBox(width: 8),
          ],
          Text(
            _showCardForm ? 'Enter Card Details' : 'Select Payment Method',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.getTextPrimaryColor(context),
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.primaryPink.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.primaryPink.withOpacity(0.3)),
            ),
            child: Text(
              '${widget.currency} Account',
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryPink),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMethodList() {
    return Column(
      children: [
        const SizedBox(height: 16),
        if (_error != null) _buildErrorBanner(),
        if (_isLoading)
          const Padding(
            padding: EdgeInsets.all(20),
            child: CircularProgressIndicator(color: AppColors.primaryPink),
          )
        else ...[
          if (_savedMethods.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Saved Cards for ${widget.currency} (${_savedMethods.length})',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.getTextSecondaryColor(context)),
                ),
              ),
            ),
            const SizedBox(height: 8),
            ..._savedMethods.map((method) {
              final methodId = 'stripe_${method['id']}';
              final isSelected = widget.selectedMethod == methodId;
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: ListTile(
                  leading: _cardIcon(method['card']?['brand']),
                  title: Text(
                    '**** **** **** ${method['card']?['last4'] ?? '****'}',
                    style: TextStyle(
                      color: AppColors.getTextPrimaryColor(context),
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                  subtitle: Text(
                    '${method['card']?['brand']?.toString().toUpperCase() ?? 'Card'} • Expires ${method['card']?['exp_month']?.toString().padLeft(2, '0')}/${method['card']?['exp_year']?.toString().substring(2)} • ${widget.currency}',
                    style: TextStyle(
                        color: AppColors.getTextSecondaryColor(context),
                        fontSize: 12),
                  ),
                  trailing: isSelected
                      ? const Icon(CupertinoIcons.checkmark_circle_fill,
                          color: AppColors.primaryPink)
                      : null,
                  onTap: () {
                    widget.onMethodSelected(methodId,
                        paymentMethodData: method);
                    Navigator.pop(context);
                  },
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  tileColor: isSelected
                      ? AppColors.primaryPink.withOpacity(0.08)
                      : null,
                ),
              );
            }),
            const SizedBox(height: 12),
          ],
          // Add New Card
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: ListTile(
              leading: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.primaryPink.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(CupertinoIcons.creditcard,
                    color: AppColors.primaryPink, size: 20),
              ),
              title: const Text('Add New Card',
                  style: TextStyle(
                      color: AppColors.primaryPink,
                      fontWeight: FontWeight.w600)),
              subtitle: Text('Credit or Debit Card for ${widget.currency}',
                  style: TextStyle(
                      color: AppColors.getTextSecondaryColor(context),
                      fontSize: 12)),
              onTap: () => setState(() {
                _showCardForm = true;
                _error = null;
              }),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
        const SizedBox(height: 30),
      ],
    );
  }

  Widget _buildCardForm() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          if (_error != null) ...[
            _buildErrorBanner(),
            const SizedBox(height: 16)
          ],
          Text('Enter your card details',
              style: TextStyle(
                  fontSize: 13,
                  color: AppColors.getTextSecondaryColor(context))),
          const SizedBox(height: 16),

          // ── CardField (iOS 26 compatible) ─────────────────────────────────
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.primaryPink.withOpacity(0.4)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: CardField(
              onCardChanged: (details) =>
                  setState(() => _cardDetails = details),
              decoration: const InputDecoration(
                border: InputBorder.none,
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              style: TextStyle(
                  color: AppColors.getTextPrimaryColor(context), fontSize: 16),
            ),
          ),

          const SizedBox(height: 24),

          // Save button
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: (_isSaving ||
                      _cardDetails == null ||
                      !(_cardDetails!.complete))
                  ? null
                  : _saveCard,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryPink,
                foregroundColor: Colors.white,
                disabledBackgroundColor: AppColors.primaryPink.withOpacity(0.4),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
              child: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2))
                  : const Text('Save Card',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
          ),

          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(CupertinoIcons.lock,
                  size: 12, color: AppColors.getTextSecondaryColor(context)),
              const SizedBox(width: 4),
              Text('Secured by Stripe',
                  style: TextStyle(
                      fontSize: 11,
                      color: AppColors.getTextSecondaryColor(context))),
            ],
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildErrorBanner() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.red.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.red.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Colors.red, size: 16),
          const SizedBox(width: 8),
          Expanded(
              child: Text(_error!,
                  style: const TextStyle(color: Colors.red, fontSize: 12))),
          GestureDetector(
            onTap: () => setState(() => _error = null),
            child:
                const Icon(CupertinoIcons.xmark, color: Colors.red, size: 16),
          ),
        ],
      ),
    );
  }

  Widget _cardIcon(String? brand) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: StripePaymentService.getCardColor(brand).withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Icon(StripePaymentService.getCardIcon(brand),
          color: StripePaymentService.getCardColor(brand), size: 20),
    );
  }
}
