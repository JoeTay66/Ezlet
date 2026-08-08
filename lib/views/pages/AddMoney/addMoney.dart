import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/data/currency.dart';
import 'package:fyptest1/services/notification_service.dart';
import 'package:fyptest1/services/stripe_payment_service.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/secure_storage_service.dart';
import 'package:fyptest1/views/widgets/addMoney/amount_formatter.dart';
import 'package:fyptest1/views/widgets/addMoney/currency_picker.dart';
import 'package:fyptest1/views/widgets/addMoney/paymentMethod_picker.dart';
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

class AddMoneyPage extends StatefulWidget {
  final List<Map<String, dynamic>> userCurrencies;
  final String? preselectedCurrency;
  final bool isFromCurrencyDetails;

  const AddMoneyPage({
    super.key,
    required this.userCurrencies,
    this.preselectedCurrency,
    this.isFromCurrencyDetails = false,
  });

  @override
  State<AddMoneyPage> createState() => _AddMoneyPageState();
}

class _AddMoneyPageState extends State<AddMoneyPage> {
  final TextEditingController _amountController = TextEditingController();
  late String _selectedCurrency;
  String _selectedPaymentMethod = 'Add New Card';
  Map<String, dynamic>? _selectedPaymentMethodData;
  final ScreenshotController _screenshotController = ScreenshotController();

  bool _isProcessingPayment = false;

  @override
  void initState() {
    super.initState();
    _selectedCurrency =
        widget.preselectedCurrency ?? widget.userCurrencies.first['code'];
    _loadValidPaymentMethodForCurrency(_selectedCurrency);
  }

  Future<void> _loadValidPaymentMethodForCurrency(String currency) async {
    setState(() {
      _selectedPaymentMethod = 'Add New Card';
      _selectedPaymentMethodData = null;
    });

    try {
      final methods =
          await StripePaymentService.getSavedPaymentMethods(currency);

      if (methods.isNotEmpty && mounted) {
        final lastCardId = await SecureStorageService.getLastPaymentMethodId();
        final cleanLastCardId = lastCardId?.replaceFirst('stripe_', '');

        Map<String, dynamic>? matchedMethod;

        if (cleanLastCardId != null) {
          try {
            matchedMethod =
                methods.firstWhere((m) => m['id'] == cleanLastCardId);
          } catch (e) {
            matchedMethod = null;
          }
        }
        setState(() {
          _selectedPaymentMethodData = matchedMethod ?? methods.first;
          _selectedPaymentMethod =
              'stripe_${_selectedPaymentMethodData!['id']}';
        });
      }
    } catch (e) {
      debugPrint('Error loading methods for $currency: $e');
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  bool get _canContinue {
    final cleanAmount =
        CurrencyAmountFormatter.removeFormatting(_amountController.text);
    return cleanAmount.isNotEmpty &&
        cleanAmount != '0' &&
        !_isProcessingPayment &&
        _selectedPaymentMethodData != null &&
        StripePaymentService.isCurrencySupported(_selectedCurrency);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.getBackgroundColor(context),
      appBar: AppBar(
        backgroundColor: AppColors.getBackgroundColor(context),
        elevation: 0,
        leading: IconButton(
          icon: Icon(CupertinoIcons.xmark,
              color: AppColors.getTextPrimaryColor(context)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.preselectedCurrency != null
              ? 'Add ${widget.preselectedCurrency}'
              : 'Add Money',
          style: TextStyle(
              color: AppColors.getTextPrimaryColor(context),
              fontWeight: FontWeight.w600),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildAmountSection(),
                  const SizedBox(height: 40),
                  Divider(
                      color: AppColors.getDividerColor(context), thickness: 1),
                  const SizedBox(height: 30),
                  _buildPaymentSection(),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
          _buildContinueButton(),
        ],
      ),
    );
  }

  Widget _buildAmountSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Amount to add',
          style: TextStyle(
              fontSize: 16,
              color: AppColors.getTextSecondaryColor(context),
              fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _buildCurrencySelector(),
            const SizedBox(width: 20),
            Expanded(child: _buildAmountInput()),
          ],
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildPaymentSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Payment method',
          style: TextStyle(
              fontSize: 16,
              color: AppColors.getTextSecondaryColor(context),
              fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 20),
        _buildInfoRow(
          icon: _buildPaymentMethodIcon(),
          title: 'Payment method',
          subtitle: _getPaymentMethodDisplayName(),
          showChange: true,
          onChangeTap: _showPaymentMethodPicker,
        ),
      ],
    );
  }

  Widget _buildCurrencySelector() {
    bool isLocked = widget.isFromCurrencyDetails;
    return GestureDetector(
      onTap: isLocked ? null : _showCurrencyPicker,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isLocked
              ? AppColors.primaryPink.withOpacity(0.1)
              : AppColors.getCardColor(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: isLocked
                  ? AppColors.primaryPink.withOpacity(0.5)
                  : AppColors.getLightPinkWithOpacity(0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildCurrencyFlag(_selectedCurrency),
            const SizedBox(width: 8),
            Text(_selectedCurrency,
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.getTextPrimaryColor(context))),
            const SizedBox(width: 4),
            Icon(isLocked ? CupertinoIcons.lock : CupertinoIcons.chevron_down,
                size: 20, color: AppColors.primaryPink),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrencyFlag(String currencyCode) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.asset(CurrencyData.getCurrencyFlag(currencyCode),
          width: 24, height: 24, fit: BoxFit.cover),
    );
  }

  Widget _buildAmountInput() {
    return TextField(
      controller: _amountController,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: CurrencyAmountFormatter.getCurrencyInputFormatters(),
      textAlign: TextAlign.right,
      style: TextStyle(
          fontSize: 48,
          fontWeight: FontWeight.bold,
          color: AppColors.getTextPrimaryColor(context)),
      decoration: InputDecoration(
          border: InputBorder.none,
          hintText: '0.00',
          hintStyle: TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.bold,
              color: AppColors.getTextSecondaryColor(context))),
      onChanged: (_) => setState(() {}),
    );
  }

  Widget _buildPaymentMethodIcon() {
    if (_selectedPaymentMethodData != null) {
      final card = _selectedPaymentMethodData!['card'];
      final brand = card?['brand']?.toLowerCase() ?? 'card';

      return Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: AppColors.primaryPink.withOpacity(0.1),
        ),
        child: Icon(
          StripePaymentService.getCardIcon(brand),
          color: AppColors.primaryPink,
          size: 20,
        ),
      );
    }

    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: AppColors.getLightPinkWithOpacity(0.2)),
      child: Icon(CupertinoIcons.add, color: AppColors.primaryPink, size: 20),
    );
  }

  Widget _buildInfoRow(
      {required Widget icon,
      required String title,
      required String subtitle,
      bool showChange = false,
      VoidCallback? onChangeTap}) {
    return Row(
      children: [
        icon,
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: TextStyle(
                      fontSize: 14,
                      color: AppColors.getTextSecondaryColor(context),
                      fontWeight: FontWeight.w500)),
              const SizedBox(height: 4),
              Text(subtitle,
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.getTextPrimaryColor(context))),
            ],
          ),
        ),
        if (showChange)
          GestureDetector(
            onTap: onChangeTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                  color: AppColors.getLightPinkWithOpacity(0.2),
                  borderRadius: BorderRadius.circular(15)),
              child: Text('Change',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryPink)),
            ),
          ),
      ],
    );
  }

  Widget _buildContinueButton() {
    return Container(
      padding: const EdgeInsets.all(40),
      child: SizedBox(
        width: double.infinity,
        height: 56,
        child: ElevatedButton(
          onPressed: _canContinue ? _handleAddMoney : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: _canContinue
                ? AppColors.primaryPink
                : AppColors.primaryPink.withOpacity(0.5),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
            elevation: 2,
          ),
          child: _isProcessingPayment
              ? const CupertinoActivityIndicator(color: Colors.white)
              : const Text('Add Money',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.white)),
        ),
      ),
    );
  }

  Future<bool> _showPaymentConfirmationDialog(double amount) async {
    HapticFeedback.mediumImpact();
    final confirmed = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: '',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (ctx, anim1, anim2) {
        return Center(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 24),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
                color: AppColors.getSurfaceColor(context),
                borderRadius: BorderRadius.circular(32)),
            child: Material(
              color: Colors.transparent,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 70,
                    height: 70,
                    decoration: BoxDecoration(
                        color: AppColors.primaryPink.withOpacity(0.1),
                        shape: BoxShape.circle),
                    child: const Icon(CupertinoIcons.checkmark_shield_fill,
                        color: AppColors.primaryPink, size: 36),
                  ),
                  const SizedBox(height: 20),
                  const Text('Confirm Payment',
                      style:
                          TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                        color: AppColors.getBackgroundColor(context),
                        borderRadius: BorderRadius.circular(24)),
                    child: Column(
                      children: [
                        _summaryRow('Amount',
                            '${amount.toStringAsFixed(2)} $_selectedCurrency',
                            isBold: true),
                        const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Divider(height: 1)),
                        _summaryRow('Method', _getPaymentMethodDisplayName()),
                        const SizedBox(height: 12),
                        _summaryRow('Gateway', 'Stripe Secure'),
                        const SizedBox(height: 12),
                        _summaryRow('Arrival', 'Instant', color: Colors.green),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: Text('Cancel',
                              style: TextStyle(
                                  color:
                                      AppColors.getTextSecondaryColor(context),
                                  fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryPink,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16)),
                              elevation: 0,
                              padding:
                                  const EdgeInsets.symmetric(vertical: 16)),
                          child: const Text('Confirm Pay',
                              style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
      transitionBuilder: (ctx, a1, a2, child) => ScaleTransition(
          scale: CurvedAnimation(parent: a1, curve: Curves.easeOutBack),
          child: child),
    );
    return confirmed ?? false;
  }

  Widget _summaryRow(String label, String value,
      {bool isBold = false, Color? color}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: TextStyle(
                color: AppColors.getTextSecondaryColor(context),
                fontSize: 13,
                fontWeight: FontWeight.w600)),
        Text(value,
            style: TextStyle(
                color: color ?? AppColors.getTextPrimaryColor(context),
                fontWeight: isBold ? FontWeight.w900 : FontWeight.w700,
                fontSize: isBold ? 17 : 13)),
      ],
    );
  }

  void _showCurrencyPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: CurrencyPickerWidget(
          userCurrencies: widget.userCurrencies,
          title: 'Select Currency',
          lockedCurrency:
              widget.isFromCurrencyDetails ? widget.preselectedCurrency : null,
          onCurrencySelected: (String code) {
            setState(() {
              _selectedCurrency = code;
              _selectedPaymentMethod = 'Add New Card';
              _selectedPaymentMethodData = null;
            });

            _loadValidPaymentMethodForCurrency(code);
          },
        ),
      ),
    );
  }

  void _showPaymentMethodPicker() {
    PaymentMethodPicker.show(context,
        currency: _selectedCurrency,
        selectedMethod: _selectedPaymentMethod, onMethodSelected:
            (String methodId, {Map<String, dynamic>? paymentMethodData}) {
      setState(() {
        _selectedPaymentMethod = methodId;
        _selectedPaymentMethodData = paymentMethodData;
      });
    });
  }

  String _getPaymentMethodDisplayName() {
    if (_selectedPaymentMethodData != null) {
      final card = _selectedPaymentMethodData!['card'];

      if (card != null && card['last4'] != null) {
        String brand = (card['brand'] ?? 'Card').toString();
        String displayBrand = brand.isNotEmpty
            ? '${brand[0].toUpperCase()}${brand.substring(1).toLowerCase()}'
            : 'Card';

        return "$displayBrand ending in ${card['last4']}";
      }
    }

    return "Add New Card";
  }

  void _handleAddMoney() async {
    final cleanAmount =
        CurrencyAmountFormatter.removeFormatting(_amountController.text);
    final amount = double.parse(cleanAmount);

    final confirmed = await _showPaymentConfirmationDialog(amount);
    if (!confirmed) return;

    setState(() => _isProcessingPayment = true);
    bool isSuccess = false;

    try {
      final result = await StripePaymentService.processPayment(
        context: context,
        amount: amount,
        currency: _selectedCurrency,
        paymentMethodId: _selectedPaymentMethodData!['id'],
      );

      if (result['success']) {
        isSuccess = true;
        await NotificationService.showAddMoneyNotification(
          isSuccess: true,
          currency: _selectedCurrency,
          amount: amount.toStringAsFixed(2),
        );

        if (_selectedPaymentMethodData != null) {
          final cardData = _selectedPaymentMethodData!['card'];
          await SecureStorageService.saveLastPaymentMethodDetails(
            methodId: _selectedPaymentMethodData!['id'],
            brand: cardData?['brand'] ?? 'visa',
            last4: cardData?['last4'] ?? '0000',
          );
        }
      } else {
        throw Exception(result['error'] ?? 'Payment failed');
      }
    } catch (e) {
      await NotificationService.showAddMoneyNotification(
        isSuccess: false,
        currency: _selectedCurrency,
        amount: amount.toStringAsFixed(2),
      );

      _showErrorDialog(
          'Payment Failed', e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isProcessingPayment = false);
    }

    // 🌟 关键修改：支付成功后，跳转到一个全屏的 Success 页面
    if (isSuccess && mounted) {
      // 导航到 SuccessPage 并等待它返回数据（点击 Done 的时候）
      final successData = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => AddMoneySuccessPage(
            amount: amount,
            currency: _selectedCurrency,
          ),
        ),
      );

      // 当用户在 SuccessPage 点击 Done 后，带着成功数据关闭 AddMoneyPage，返回 Home
      if (mounted && successData != null) {
        Navigator.of(context).pop(successData);
      }
    }
  }

  void _showErrorDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.getSurfaceColor(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('OK'))
        ],
      ),
    );
  }
}

// ============================================================================
// 🌟 带有酷炫动画的全屏成功页面 (AddMoneySuccessPage)
// ============================================================================
class AddMoneySuccessPage extends StatefulWidget {
  final double amount;
  final String currency;

  const AddMoneySuccessPage({
    super.key,
    required this.amount,
    required this.currency,
  });

  @override
  State<AddMoneySuccessPage> createState() => _AddMoneySuccessPageState();
}

class _AddMoneySuccessPageState extends State<AddMoneySuccessPage>
    with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _scaleController;
  late AnimationController _slideController;
  final ScreenshotController _screenshotController = ScreenshotController();

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
        duration: const Duration(milliseconds: 600), vsync: this)
      ..forward();
    _scaleController = AnimationController(
        duration: const Duration(milliseconds: 600), vsync: this)
      ..forward();
    _slideController = AnimationController(
        duration: const Duration(milliseconds: 600), vsync: this)
      ..forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _scaleController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color mainColor = const Color(0xFFFC8EAC);

    final List<Color> bgColors = [
      const Color.fromARGB(255, 219, 170, 191),
      const Color.fromARGB(255, 249, 217, 230),
      const Color.fromARGB(255, 218, 141, 176)
    ];

    return PopScope(
      canPop: false,
      child: Scaffold(
        body: Screenshot(
          controller: _screenshotController,
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: bgColors)),
            child: SafeArea(
              child: FadeTransition(
                opacity: _fadeController,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Spacer(),

                      ScaleTransition(
                        scale: CurvedAnimation(
                            parent: _scaleController, curve: Curves.elasticOut),
                        child: Image.asset(
                          'assets/correct.png', // 使用你项目的成功图片
                          width: 250, // 你可以根据需要调整大小
                          height: 250,
                          fit: BoxFit.contain,
                          // 如果没放图片，这行会给个备用 Icon 防崩溃
                          errorBuilder: (context, error, stackTrace) => Icon(
                              CupertinoIcons.checkmark_seal_fill,
                              color: mainColor,
                              size: 180),
                        ),
                      ),

                      // 🌟 动画 2：标题滑入
                      SlideTransition(
                        position: Tween<Offset>(
                                begin: const Offset(0, 0.3), end: Offset.zero)
                            .animate(CurvedAnimation(
                                parent: _slideController,
                                curve: Curves.easeOutCubic)),
                        child: Text(
                          'TOP UP SUCCESSFUL!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            color: mainColor,
                            letterSpacing: 2,
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      // 🌟 动画 3：金额数据滑入
                      SlideTransition(
                        position: Tween<Offset>(
                                begin: const Offset(0, 0.4), end: Offset.zero)
                            .animate(CurvedAnimation(
                                parent: _slideController,
                                curve: Curves.easeOutCubic)),
                        child: Column(
                          children: [
                            Text(
                              '${widget.amount.toStringAsFixed(2)} ${widget.currency}',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 38,
                                  fontWeight: FontWeight.w900),
                            ),
                          ],
                        ),
                      ),

                      const Spacer(),

                      // 🌟 动画 4：按钮滑入（带粉色荧光发光效果）
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () async {
                              final image =
                                  await _screenshotController.capture();
                              if (image == null) return;
                              final dir = await getTemporaryDirectory();
                              final file = File('${dir.path}/receipt.png');
                              await file.writeAsBytes(image);
                              await Share.shareXFiles([XFile(file.path)],
                                  subject: 'Top Up Receipt');
                            },
                            child: Container(
                              width: 60,
                              height: 60,
                              margin: const EdgeInsets.only(right: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFC8EAC),
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: const Color(0xFFFC8EAC)
                                        .withOpacity(0.5),
                                    width: 1.5),
                              ),
                              child: const Icon(CupertinoIcons.share,
                                  color: Color.fromARGB(255, 255, 255, 255),
                                  size: 26),
                            ),
                          ),
                          Expanded(
                            child: Container(
                              height: 60,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFC8EAC),
                                borderRadius: BorderRadius.circular(30),
                                boxShadow: [
                                  BoxShadow(
                                      color: const Color(0xFFFC8EAC)
                                          .withOpacity(0.4),
                                      blurRadius: 15,
                                      offset: const Offset(0, 8))
                                ],
                              ),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(30),
                                  onTap: () {
                                    Navigator.pop(context, {
                                      'currency': widget.currency,
                                      'amount': widget.amount.toString(),
                                      'action': 'add_money'
                                    });
                                  },
                                  child: const Center(
                                    child: Text('Done',
                                        style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 1)),
                                  ),
                                ),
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
        ),
      ),
    );
  }
}
