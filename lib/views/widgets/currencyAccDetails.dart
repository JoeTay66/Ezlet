import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/data/currency.dart';
import 'package:fyptest1/screens/auth/pin_setup_screen.dart';
import 'package:fyptest1/services/auth_service.dart';
import 'package:fyptest1/services/currency_service.dart';
import 'package:fyptest1/services/user_currency_service.dart';
import 'package:fyptest1/views/pages/AddMoney/addMoney.dart';
import 'package:fyptest1/services/secure_storage_service.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/utils/auth_verifier.dart';
import 'package:fyptest1/views/widgets/transaction_item.dart';
import 'package:fyptest1/views/pages/Send/send_money_page.dart';
import 'package:fyptest1/views/pages/Convert/convert_currency_page.dart';

class CurrencyDetailsPage extends StatefulWidget {
  final String currencyCode;
  final String flag;
  final String initialAmount;
  final VoidCallback? onRemove;
  final List<Map<String, dynamic>> userCurrencies;
  final Function(String, String)? onConvertToMainCurrency;

  const CurrencyDetailsPage({
    super.key,
    required this.currencyCode,
    required this.flag,
    required this.initialAmount,
    this.onRemove,
    required this.userCurrencies,
    this.onConvertToMainCurrency,
  });

  @override
  State<CurrencyDetailsPage> createState() => _CurrencyDetailsPageState();
}

class _CurrencyDetailsPageState extends State<CurrencyDetailsPage> {
  late String currentAmount;
  String userDefaultCurrency = 'USD';
  String? userCountry;
  bool isLoading = true;

  List<Map<String, dynamic>> _transactions = [];
  bool _txLoading = true;

  @override
  void initState() {
    super.initState();
    currentAmount = widget.initialAmount;
    _initializeUserData();
  }

  Future<void> _initializeUserData() async {
    try {
      final sessionData = await SecureStorageService.getUserSession();
      if (sessionData != null) {
        final userId = sessionData['userId'] as int;
        final user = await ApiService.getUser(userId);

        if (user != null) {
          userCountry = user.country;
          try {
            userDefaultCurrency =
                await CurrencyService.getDefaultCurrencyForCountry(
                    user.country);
          } catch (e) {
            userDefaultCurrency =
                CurrencyData.getDefaultCurrencyForCountry(user.country);
          }
        }

        if (mounted) setState(() => isLoading = false);
      } else {
        if (mounted) {
          setState(() {
            userDefaultCurrency = 'USD';
            isLoading = false;
          });
        }
      }
    } catch (e) {
      debugPrint('❌ Error initializing user data: $e');
      if (mounted) {
        setState(() {
          userDefaultCurrency = 'USD';
          isLoading = false;
        });
      }
    }

    await _loadTransactions();
  }

  // ── 安全验证 + 执行关闭账户（含 conversion + 关闭） ────────────────────────
  Future<void> _handleDeleteWithSecurity(
      double grossAmount, double netConverted, double feeAmount, double rate) async {
    try {
      final hasPIN = await AuthService.hasPINSetup();

      if (!hasPIN) {
        if (!mounted) return;
        final shouldSetup = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20)),
            title: const Text('Security Setup'),
            content: const Text(
                'Please set up a payment PIN before closing accounts or converting balances.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text('Cancel',
                    style: TextStyle(
                        color: AppColors.getTextSecondaryColor(context))),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryPink,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Set Up',
                    style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        );

        if (shouldSetup == true && mounted) {
          final success = await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const PINSetupScreen()),
          );
          if (success == true)
            _handleDeleteWithSecurity(grossAmount, netConverted, feeAmount, rate);
        }
        return;
      }

      final bool verified = await verifyIdentity(context);
      if (!verified) return;

      // PIN 验证通过 → 执行 conversion + 关闭账户
      await _executeCloseWithConversion(
          grossAmount: grossAmount,
          netConverted: netConverted,
          feeAmount: feeAmount,
          rate: rate);
    } catch (e) {
      debugPrint('❌ Error in delete flow: $e');
    }
  }

  // ── 真正执行：调用 API conversion 然后关闭账户 ───────────────────────────
  Future<void> _executeCloseWithConversion({
    required double grossAmount,
    required double netConverted,
    required double feeAmount,
    required double rate,
  }) async {
    try {
      final sessionData = await SecureStorageService.getUserSession();
      if (sessionData == null) throw Exception('Not logged in');
      final userId = sessionData['userId'] as int;

      final currentBalance = double.tryParse(currentAmount) ?? 0.0;

      if (currentBalance > 0) {
        // 有余额 → 先 convert 去 main currency（带 2.5% fee）
        await ApiService.convertCurrency(
          userId: userId,
          fromCurrency: widget.currencyCode,
          toCurrency: userDefaultCurrency,
          fromAmount: currentBalance,
          toAmount: netConverted,
          feeAmount: feeAmount,
          exchangeRate: rate,
          feeRate: 0.025,
        );
      }

      // Convert 成功（或余额为 0）→ 关闭账户
      await UserCurrencyService.closeCurrencyAccount(
        userId: userId,
        currencyCode: widget.currencyCode,
      );

      if (!mounted) return;

      // 显示成功结果
      _showCloseResult(
        isSuccess: true,
        netConverted: netConverted,
        hasBalance: currentBalance > 0,
      );
    } catch (e) {
      if (!mounted) return;
      _showCloseResult(
        isSuccess: false,
        errorMessage: e.toString().replaceAll('Exception: ', ''),
      );
    }
  }

  // ── 关闭账户结果页（仿 transfer 风格） ──────────────────────────────────
  void _showCloseResult({
    required bool isSuccess,
    double netConverted = 0,
    bool hasBalance = false,
    String? errorMessage,
  }) {
    HapticFeedback.heavyImpact();

    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black,
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (context, _, __) {
        final mainColor =
            isSuccess ? const Color(0xFFA8FF60) : const Color(0xFFFF4D4D);
        final bgColors = isSuccess
            ? [
                const Color(0xFF1B4332),
                const Color(0xFF2D5016),
                const Color(0xFF081C15),
              ]
            : [
                const Color(0xFF6D1F2C),
                const Color(0xFF4A1625),
                const Color(0xFF2A0A10),
              ];
        final btnColor = isSuccess ? mainColor : const Color(0xFFE50914);
        final btnTextColor =
            isSuccess ? const Color(0xFF081C15) : Colors.white;

        String title = isSuccess ? 'Account Closed' : 'Failed';
        String message = isSuccess
            ? (hasBalance
                ? '${netConverted.toStringAsFixed(2)} $userDefaultCurrency added to your wallet'
                : '${widget.currencyCode} account removed')
            : (errorMessage ?? 'Something went wrong');

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: bgColors,
              ),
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
                          width: 200,
                          height: 200,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      title.toUpperCase(),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: mainColor,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Text(
                        message,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: isSuccess ? 20 : 16,
                          color: Colors.white,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Spacer(),
                    SizedBox(
                      width: double.infinity,
                      height: 60,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: btnColor,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30)),
                          elevation: 0,
                        ),
                        onPressed: () {
                          Navigator.pop(context); // 关闭结果页
                          if (isSuccess) {
                            // 通知父页面刷新，并退出详情页
                            widget.onConvertToMainCurrency?.call(
                              widget.currencyCode,
                              netConverted.toStringAsFixed(2),
                            );
                            Navigator.pop(context);
                          }
                        },
                        child: Text(
                          isSuccess ? 'DONE' : 'TRY AGAIN',
                          style: TextStyle(
                            color: btnTextColor,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _refreshBalance() async {
    try {
      final session = await SecureStorageService.getUserSession();
      if (session == null || !mounted) return;
      final userId = session['userId'] as int;

      final accounts = await UserCurrencyService.getUserCurrencies(userId);
      if (!mounted) return;

      final converted = UserCurrencyService.convertToUIFormat(accounts);
      final acc =
          converted.where((c) => c['code'] == widget.currencyCode).toList();

      if (acc.isNotEmpty) {
        setState(() {
          currentAmount =
              double.parse(acc.first['amount'].toString()).toStringAsFixed(2);
        });
      }
    } catch (e) {
      debugPrint('❌ Error refreshing balance: $e');
    }
  }

  Future<void> _loadTransactions() async {
    try {
      final session = await SecureStorageService.getUserSession();
      if (session == null) return;
      final userId = session['userId'] as int;
      final all = await ApiService.getUserTransactions(
        userId,
        currencyCode: widget.currencyCode,
      );
      if (mounted) setState(() => _transactions = all);
    } catch (e) {
      debugPrint('❌ Error loading transactions: $e');
    } finally {
      if (mounted) setState(() => _txLoading = false);
    }
  }

  // ── 显示关闭确认 dialog ──────────────────────────────────────────────────
  void _showRemoveConfirmation(BuildContext context) {
    final currentBalance = double.tryParse(currentAmount) ?? 0.0;

    if (currentBalance > 0) {
      _calculateConversionWithFee(currentBalance).then((result) {
        final rate = result['rate'] ?? 0.0;
        final gross = result['gross'] ?? 0.0;
        final fee = result['fee'] ?? 0.0;
        final net = result['net'] ?? 0.0;

        _showConfirmationDialog(
          context,
          rate: rate,
          gross: gross,
          fee: fee,
          net: net,
          currentBalance: currentBalance,
        );
      }).catchError((_) {
        _showConfirmationDialog(
          context,
          rate: 0,
          gross: 0,
          fee: 0,
          net: 0,
          currentBalance: currentBalance,
        );
      });
    } else {
      // 没余额 → 直接关（不需要 conversion）
      _showConfirmationDialog(
        context,
        rate: 0,
        gross: 0,
        fee: 0,
        net: 0,
        currentBalance: 0,
      );
    }
  }

  Future<Map<String, double>> _calculateConversionWithFee(
      double amount) async {
    const feeRate = 0.025;
    try {
      final rate = await CurrencyService.calculateExchangeAmount(
          1.0, widget.currencyCode, userDefaultCurrency);
      final gross = amount * rate;
      final fee = gross * feeRate;
      final net = gross - fee;
      return {'rate': rate, 'gross': gross, 'fee': fee, 'net': net};
    } catch (_) {
      return {'rate': 0.0, 'gross': 0.0, 'fee': 0.0, 'net': 0.0};
    }
  }

  void _showConfirmationDialog(
    BuildContext context, {
    required double rate,
    required double gross,
    required double fee,
    required double net,
    required double currentBalance,
  }) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return Dialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          backgroundColor: AppColors.getSurfaceColor(context),
          child: Container(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 顶部图标
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.warningRed.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    currentBalance > 0
                        ? CupertinoIcons.arrow_right_arrow_left
                        : CupertinoIcons.trash,
                    color: AppColors.warningRed,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  currentBalance > 0 ? 'Convert & Close' : 'Close Account',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.getTextPrimaryColor(context),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  currentBalance > 0
                      ? 'Your ${widget.currencyCode} balance will be converted to $userDefaultCurrency with a 2.5% fee, then the account will be closed.'
                      : 'This ${widget.currencyCode} account has no balance and will be removed.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.getTextSecondaryColor(context),
                    height: 1.5,
                  ),
                ),

                // 余额转换明细卡片
                if (currentBalance > 0 && rate > 0) ...[
                  const SizedBox(height: 20),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.getCardColor(context),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: AppColors.getDividerColor(context)
                              .withOpacity(0.5)),
                    ),
                    child: Column(
                      children: [
                        _detailRow(
                            context,
                            'Your balance',
                            '${currentBalance.toStringAsFixed(2)} ${widget.currencyCode}'),
                        const SizedBox(height: 8),
                        _detailRow(
                            context,
                            'Rate',
                            '1 ${widget.currencyCode} = ${rate.toStringAsFixed(4)} $userDefaultCurrency'),
                        const SizedBox(height: 8),
                        _detailRow(
                            context,
                            'Gross',
                            '${gross.toStringAsFixed(4)} $userDefaultCurrency'),
                        const SizedBox(height: 8),
                        _detailRow(
                          context,
                          'Fee (2.5%)',
                          '- ${fee.toStringAsFixed(4)} $userDefaultCurrency',
                          valueColor: Colors.red.shade400,
                        ),
                        Divider(
                            color: AppColors.getDividerColor(context),
                            height: 16),
                        _detailRow(
                          context,
                          'You receive',
                          '${net.toStringAsFixed(4)} $userDefaultCurrency',
                          valueColor: AppColors.primaryPink,
                          bold: true,
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text('Cancel',
                            style: TextStyle(
                                color:
                                    AppColors.getTextSecondaryColor(context))),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.warningRed,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () {
                          Navigator.pop(context);
                          _handleDeleteWithSecurity(gross, net, fee, rate);
                        },
                        child: const Text('Confirm',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _detailRow(BuildContext context, String label, String value,
      {Color? valueColor, bool bold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: TextStyle(
                fontSize: 13,
                color: AppColors.getTextSecondaryColor(context))),
        Text(value,
            style: TextStyle(
                fontSize: 13,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                color: valueColor ?? AppColors.getTextPrimaryColor(context))),
      ],
    );
  }

  void _navigateToAddMoney(BuildContext context) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddMoneyPage(
          userCurrencies: widget.userCurrencies,
          preselectedCurrency: widget.currencyCode,
          isFromCurrencyDetails: true,
        ),
      ),
    );

    if (result != null && result is Map<String, dynamic>) {
      final String addedAmount = result['amount'];

      setState(() {
        final currentAmountDouble = double.tryParse(currentAmount) ?? 0.0;
        final addedAmountDouble = double.tryParse(addedAmount) ?? 0.0;
        currentAmount =
            (currentAmountDouble + addedAmountDouble).toStringAsFixed(2);
      });

      await _loadTransactions();

      if (mounted) {
        Navigator.pop(context, {
          'currency': widget.currencyCode,
          'amount': addedAmount,
          'action': 'add_money',
        });
      }
    }
  }

  Future<double> _getConvertedAmount() async {
    final currentAmountDouble = double.tryParse(currentAmount) ?? 0.0;
    if (currentAmountDouble <= 0) return 0.0;

    try {
      return await CurrencyService.calculateExchangeAmount(
          currentAmountDouble, widget.currencyCode, userDefaultCurrency);
    } catch (e) {
      return await CurrencyData.calculateExchangeAmount(
          currentAmountDouble, widget.currencyCode, userDefaultCurrency);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    if (isLoading) {
      return Scaffold(
        backgroundColor: AppColors.getBackgroundColor(context),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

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
              shape: BoxShape.circle,
            ),
            child: Icon(CupertinoIcons.back,
                color: AppColors.getTextPrimaryColor(context)),
          ),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (widget.currencyCode != userDefaultCurrency)
            IconButton(
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.getCardColor(context),
                  shape: BoxShape.circle,
                ),
                child: const Icon(CupertinoIcons.delete,
                    color: AppColors.warningRed),
              ),
              onPressed: () => _showRemoveConfirmation(context),
            ),
        ],
      ),
      body: Column(
        children: [
          // ── Header ───────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const SizedBox(height: 40),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration:
                          const BoxDecoration(shape: BoxShape.circle),
                      child: ClipOval(
                        child: Image.asset(widget.flag,
                            width: 40, height: 40, fit: BoxFit.cover),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      children: [
                        Text(
                          '${widget.currencyCode} balance',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.getTextSecondaryColor(context),
                          ),
                        ),
                        if (widget.currencyCode == userDefaultCurrency)
                          Container(
                            margin: const EdgeInsets.only(top: 4),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.primaryPink.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'Main Currency',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primaryPink,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                SizedBox(
                  height: 60,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.center,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          currentAmount,
                          style: TextStyle(
                            fontSize: 56,
                            fontWeight: FontWeight.w800,
                            color: AppColors.getTextPrimaryColor(context),
                            letterSpacing: -1.0,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          widget.currencyCode,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: AppColors.getTextSecondaryColor(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Converted amount
                if (widget.currencyCode != userDefaultCurrency) ...[
                  const SizedBox(height: 12),
                  FutureBuilder<double>(
                    future: _getConvertedAmount(),
                    builder: (context, snapshot) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppColors.getCardColor(context),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: snapshot.connectionState ==
                                ConnectionState.waiting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2),
                              )
                            : Text(
                                snapshot.hasError
                                    ? 'Rate unavailable'
                                    : '≈ ${snapshot.data?.toStringAsFixed(2) ?? '0.00'} $userDefaultCurrency',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color:
                                      AppColors.getTextSecondaryColor(context),
                                ),
                              ),
                      );
                    },
                  ),
                ],

                const SizedBox(height: 24),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // ── Action buttons ────────────────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildActionButton(
                context: context,
                icon: CupertinoIcons.add,
                label: 'Add',
                color: AppColors.primaryPink,
                onTap: () => _navigateToAddMoney(context),
              ),
              _buildActionButton(
                context: context,
                icon: CupertinoIcons.arrow_2_circlepath,
                label: 'Convert',
                color: AppColors.darkPink,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ConvertCurrencyPage(
                        fromCurrencyCode: widget.currencyCode,
                        userCurrencies: widget.userCurrencies,
                        onConversionComplete: () {},
                      ),
                    ),
                  ).then((_) async {
                    await _refreshBalance();
                    await _loadTransactions();
                  });
                },
              ),
              _buildActionButton(
                context: context,
                icon: CupertinoIcons.arrow_up,
                label: 'Send',
                color: AppColors.darkPink,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SendMoneyPage(
                        userCurrencies: widget.userCurrencies,
                        lockedSendCurrency: widget.currencyCode,
                      ),
                    ),
                  ).then((_) async {
                    await _refreshBalance();
                    await _loadTransactions();
                  });
                },
              ),
            ],
          ),

          const SizedBox(height: 20),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Divider(
              color: AppColors.getDividerColor(context).withOpacity(0.4),
              thickness: 2,
            ),
          ),
          const SizedBox(height: 5),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Transactions',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.getTextPrimaryColor(context),
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      width: 24,
                      height: 3,
                      decoration: BoxDecoration(
                        color: AppColors.primaryPink,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ── Transaction list ──────────────────────────────────────
          Expanded(
            child: _txLoading
                ? Center(
                    child: CircularProgressIndicator(
                        color: AppColors.primaryPink),
                  )
                : _transactions.isEmpty
                    ? _buildEmptyTransactions(isDarkMode)
                    : RefreshIndicator(
                        color: AppColors.primaryPink,
                        onRefresh: _loadTransactions,
                        child: ListView.separated(
                          padding:
                              const EdgeInsets.fromLTRB(16, 8, 16, 32),
                          itemCount: _transactions.length,
                          separatorBuilder: (_, __) => Divider(
                            color: AppColors.getDividerColor(context)
                                .withOpacity(0.5),
                            thickness: 0.5,
                            height: 0,
                          ),
                          itemBuilder: (context, i) =>
                              TransactionItem(transaction: _transactions[i]),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyTransactions(bool isDarkMode) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 200,
          height: 200,
          decoration: BoxDecoration(
            gradient: AppColors.getBackgroundGradient(context),
            borderRadius: BorderRadius.circular(100),
            border: Border.all(
              color: AppColors.getBorderColor(context),
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.getPinkWithOpacity(isDarkMode ? 0.1 : 0.15),
                blurRadius: 20,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Center(
            child: Stack(
              children: [
                Positioned(
                  top: 60,
                  left: 70,
                  child: Transform.rotate(
                    angle: -0.2,
                    child: Container(
                      width: 60,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: AppColors.primaryPinkGradient,
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.getPinkWithOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(2, 2),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          widget.currencyCode,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 80,
                  right: 60,
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      gradient: AppColors.goldGradient,
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: Icon(CupertinoIcons.money_dollar,
                          color: Colors.white, size: 16),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 70,
                  left: 50,
                  child: Container(
                    width: 25,
                    height: 25,
                    decoration: BoxDecoration(
                      gradient: AppColors.goldGradient,
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: Icon(CupertinoIcons.money_dollar,
                          color: Colors.white, size: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'No transactions yet',
          style: TextStyle(
            fontSize: 16,
            color: AppColors.getTextSecondaryColor(context),
          ),
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required BuildContext context,
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 24),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.getTextPrimaryColor(context),
            ),
          ),
        ],
      ),
    );
  }
}