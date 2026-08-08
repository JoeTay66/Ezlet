import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:fyptest1/data/currency.dart';
import 'package:fyptest1/screens/auth/pin_setup_screen.dart';
import 'package:fyptest1/services/auth_service.dart';
import 'package:fyptest1/services/currency_service.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/views/pages/Profile/account_verification_page.dart';
import 'package:fyptest1/views/widgets/currencyAccDetails.dart';
import 'package:fyptest1/utils/auth_verifier.dart';
import 'package:fyptest1/services/secure_storage_service.dart';


class CurrencyAcc extends StatefulWidget {
  final List<Map<String, dynamic>> currencies;
  final Function(String, String) onCurrencyAdded;
  final Function(String) onCurrencyRemoved;
  final Function(String, String)? onCurrencyBalanceUpdated;
  final Function(String, String)? onCurrencyConvertedToMain;
  final VoidCallback? onRefreshNeeded;

  const CurrencyAcc({
    super.key,
    required this.currencies,
    required this.onCurrencyAdded,
    required this.onCurrencyRemoved,
    this.onCurrencyBalanceUpdated,
    this.onCurrencyConvertedToMain,
    this.onRefreshNeeded,
  });

  @override
  State<CurrencyAcc> createState() => _CurrencyAccState();
}

class _CurrencyAccState extends State<CurrencyAcc> {
  final ScrollController _scrollController = ScrollController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _addCurrency(String currencyCode) {
    widget.onCurrencyAdded(currencyCode, '0.00');
  }

  void _removeCurrency(String currencyCode) {
    widget.onCurrencyRemoved(currencyCode);
  }

  void _navigateToCurrencyDetails(Map<String, dynamic> currency) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CurrencyDetailsPage(
          currencyCode: currency['code'],
          flag: currency['flag'],
          initialAmount: currency['amount'],
          userCurrencies: widget.currencies,
          onRemove: () => _removeCurrency(currency['code']),
          onConvertToMainCurrency:
              (String currencyCode, String convertedAmount) {
            if (widget.onCurrencyConvertedToMain != null) {
              widget.onCurrencyConvertedToMain!(currencyCode, convertedAmount);
            }
          },
        ),
      ),
    );

    widget.onRefreshNeeded?.call();

    if (result != null && result is Map<String, dynamic>) {
      final String action = result['action'] ?? '';
      final String currencyCode = result['currency'] ?? '';
      final String amount = result['amount'] ?? '';

      switch (action) {
        case 'add_money':
          if (widget.onCurrencyBalanceUpdated != null &&
              currencyCode.isNotEmpty &&
              amount.isNotEmpty) {
            widget.onCurrencyBalanceUpdated!(currencyCode, amount);
          }
          break;
        case 'convert_currency':
          if (widget.onCurrencyConvertedToMain != null &&
              currencyCode.isNotEmpty &&
              amount.isNotEmpty) {
            widget.onCurrencyConvertedToMain!(currencyCode, amount);
          }
          break;
        case 'remove_currency':
          if (currencyCode.isNotEmpty) {
            _removeCurrency(currencyCode);
          }
          break;
        default:
          if (widget.onCurrencyBalanceUpdated != null &&
              currencyCode.isNotEmpty &&
              amount.isNotEmpty) {
            widget.onCurrencyBalanceUpdated!(currencyCode, amount);
          }
          break;
      }
    }
  }

  // ── 安全验证并添加币种 ──
  Future<void> _handleUpdateWithSecurity(String currencyCode) async {
    try {
      final bool isVerified = await SecureStorageService.isFaceEnrolled();
          print('🔍 isFaceEnrolled: $isVerified'); // ← 加这行

      if (!isVerified) {
        if (!mounted) return;
        
        // 使用 showDialog 弹出自定义美化对话框
        final bool? shouldVerify = await showDialog<bool>(
          context: context,
          barrierDismissible: false, // 强制用户选择
          builder: (context) => Dialog(
            backgroundColor: AppColors.getSurfaceColor(context),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)), // 更圆润的边角
            child: Container(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min, // 自适应高度
                children: [
                  // 1. 顶部 Icon 区域
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF9F0A).withOpacity(0.12), // 橙色背景，低透明度
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: Icon(
                        CupertinoIcons.shield_lefthalf_fill, // 使用更美观的盾牌 Icon
                        color: Color(0xFFFF9F0A), // 醒目的橙色
                        size: 38,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  
                  // 2. 标题文字
                  Text(
                    'Identity Verification',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900, // 极粗字体，更有视觉冲击力
                      color: AppColors.getTextPrimaryColor(context),
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  
                  // 3. 内容文字
                  Text(
                    'To access currency services and add new accounts, you must first complete your identity verification (Face Scan).',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.getTextSecondaryColor(context),
                      height: 1.5, // 增加行高，提升可读性
                    ),
                  ),
                  const SizedBox(height: 32),
                  
                  // 4. 按钮区域 (横向排列)
                  Row(
                    children: [
                      // "Later" 按钮
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Text(
                            'Later',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.getTextSecondaryColor(context),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12), // 按钮间距
                      
                      // "Verify Now" 按钮
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(context, true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryPink, // 使用 App 主色调
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            elevation: 0, // 扁平化设计
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text(
                            'Verify Now',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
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
        );

        if (shouldVerify == true && mounted) {
          // 跳转到人脸验证页面
          final result = await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AccountVerificationPage()),
          );

          // 如果真人验证成功返回，递归调用自己，重新进入后续流程
          if (result == true) {
            _handleUpdateWithSecurity(currencyCode);
          }
        }
        return; // 拦截后续逻辑
      }

      final hasPIN = await AuthService.hasPINSetup();

      if (!hasPIN) {
        if (!mounted) return;

        // 2. 引导用户去设置 PIN
        final shouldSetup = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text('Security Verification'),
            content: const Text(
                'Please set up your payment PIN before adding a new currency account for your security.'),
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
                child:
                    const Text('Set Up', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        );

        if (shouldSetup == true && mounted) {
          // 跳转到你的 PIN 设置页面
          final success = await Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => const PINSetupScreen()), // 确保你有这个页面
          );

          // 如果设置成功，递归调用自己，进入验证环节
          if (success == true) {
            _handleUpdateWithSecurity(currencyCode);
          }
        }
        return;
      }

      // 3. 核心步骤：调用你刚才定义的公有函数 showPinVerification
      // 这个函数会弹出 BottomSheet 并返回 bool 结果
      final bool verified = await verifyIdentity(context);

      if (verified) {
        debugPrint('✅ PIN Verified Successfully');
        // 4. 只有验证通过了，才执行真正的添加逻辑
        widget.onCurrencyAdded(currencyCode, '0.00');
      } else {
        debugPrint('❌ PIN Verification failed or cancelled by user');
      }
    } catch (e) {
      debugPrint('❌ Error during security flow: $e');
    }
  }

  void _showAddCurrencyBottomSheet(BuildContext context) async {
    try {
      final supportedCurrencies =
          await CurrencyService.getSupportedCurrencies();

      final unusedCurrencies = supportedCurrencies
          .where((currencyInfo) => !widget.currencies
              .any((curr) => curr['code'] == currencyInfo.code))
          .toList();

      if (!mounted) return;

      showModalBottomSheet(
        context: context,
        backgroundColor: AppColors.getSurfaceColor(context),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (context) => Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Add Currency',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppColors.getTextPrimaryColor(context),
                ),
              ),
              const SizedBox(height: 20),
              if (unusedCurrencies.isEmpty)
                Text(
                  'All available currencies have been added',
                  style: TextStyle(
                    fontSize: 16,
                    color: AppColors.getTextSecondaryColor(context),
                  ),
                )
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 2.5,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: unusedCurrencies.length,
                  itemBuilder: (context, index) {
                    final currencyInfo = unusedCurrencies[index];
                    final currencyCode = currencyInfo.code;
                    final currencyFlag =
                        CurrencyData.getCurrencyFlag(currencyCode);

                    return InkWell(
                      onTap: () async {
                        // 🌟 确保这里加了 async
                        final selectedCode = currencyCode; // 获取用户点击的币种，如 "JPY"

                        // 1. 先关闭“选择币种”的 BottomSheet
                        Navigator.pop(context);

                        await Future.delayed(const Duration(milliseconds: 300));

                        // 3. 弹出 PIN 验证（验证成功后才会真正执行添加逻辑）
                        _handleUpdateWithSecurity(selectedCode);
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.getCardColor(context),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: ClipOval(
                                  child: Image.asset(
                                    currencyFlag,
                                    width: 32,
                                    height: 32,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      return Container(
                                        width: 32,
                                        height: 32,
                                        color: AppColors.getCardColor(context),
                                        child: Icon(
                                          CupertinoIcons.flag,
                                          size: 16,
                                          color: AppColors.primaryPink,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    currencyCode,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      color: AppColors.getTextPrimaryColor(
                                          context),
                                    ),
                                  ),
                                  Text(
                                    currencyInfo.name,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: AppColors.getTextSecondaryColor(
                                          context),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      );
    } catch (e) {
      print('Error loading supported currencies: $e');
      // Fallback to local currency data
      final unusedCurrencies = CurrencyData.currencyData.entries
          .where((entry) =>
              !widget.currencies.any((curr) => curr['code'] == entry.key))
          .toList();

      if (!mounted) return;

      showModalBottomSheet(
        context: context,
        backgroundColor: AppColors.getSurfaceColor(context),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (context) => Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Add Currency',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppColors.getTextPrimaryColor(context),
                ),
              ),
              const SizedBox(height: 20),
              if (unusedCurrencies.isEmpty)
                Text(
                  'All available currencies have been added',
                  style: TextStyle(
                    fontSize: 16,
                    color: AppColors.getTextSecondaryColor(context),
                  ),
                )
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 2.5,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: unusedCurrencies.length,
                  itemBuilder: (context, index) {
                    final currencyEntry = unusedCurrencies[index];
                    final currencyCode = currencyEntry.key;
                    final currencyFlag = currencyEntry.value['flag']!;

                    return InkWell(
                      onTap: () {
                        _addCurrency(currencyCode);
                        Navigator.pop(context);
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.getCardColor(context),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: ClipOval(
                                  child: Image.asset(
                                    currencyFlag,
                                    width: 32,
                                    height: 32,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      return Container(
                                        width: 32,
                                        height: 32,
                                        color: AppColors.getCardColor(context),
                                        child: Icon(
                                          CupertinoIcons.flag,
                                          size: 16,
                                          color: AppColors.primaryPink,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              currencyCode,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: AppColors.getTextPrimaryColor(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 160,
      child: ListView.builder(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        itemCount: widget.currencies.length + 1, // +1 for the add button
        itemBuilder: (context, index) {
          if (index == widget.currencies.length) {
            // Add currency card
            return _buildAddCurrencyCard(context);
          }

          final currency = widget.currencies[index];
          return _buildCurrencyCard(
            context,
            currency['code'],
            currency['flag'],
            currency['amount'],
            index,
            currency, // Pass the whole currency object
          );
        },
      ),
    );
  }

  Widget _buildCurrencyCard(BuildContext context, String currencyCode,
      String flag, String amount, int index, Map<String, dynamic> currency) {
    final cardKey =
        ValueKey('${currencyCode}_${Theme.of(context).brightness}_${index}');

    // 🌟 格式化金额：确保显示两位小数 (例如 18981.8 -> 18981.80)
    String formattedAmount = amount;
    try {
      double val = double.parse(amount);
      formattedAmount = val.toStringAsFixed(2);
    } catch (_) {}

    return GestureDetector(
      key: cardKey,
      onTap: () => _navigateToCurrencyDetails(currency),
      child: Container(
        width: 160,
        margin: const EdgeInsets.only(right: 12),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: AppColors.getBackgroundGradient(context),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Theme.of(context).shadowColor.withOpacity(0.05), // 稍微减弱阴影
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ClipOval(
                  child: Image.asset(
                    flag,
                    width: 28,
                    height: 28,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Icon(CupertinoIcons.flag,
                        size: 14, color: AppColors.primaryPink),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  currencyCode,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: AppColors.getTextPrimaryColor(context),
                  ),
                ),
              ],
            ),
            const Spacer(),
            Text(
              'Balance',
              style: TextStyle(
                fontSize: 11, // 稍微缩小字号
                color: AppColors.getTextSecondaryColor(context),
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 2),
            // 🌟 核心修复：使用 FittedBox 防止溢出
            SizedBox(
              width: double.infinity,
              height: 35, // 给定一个自适应高度区间
              child: FittedBox(
                alignment: Alignment.centerLeft,
                fit: BoxFit.scaleDown, // 如果文字太长，自动缩小
                child: Text(
                  formattedAmount,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: AppColors.getTextPrimaryColor(context),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddCurrencyCard(BuildContext context) {
    // Add a key that changes with theme to force rebuild
    final addCardKey = ValueKey('add_currency_${Theme.of(context).brightness}');

    return GestureDetector(
      key: addCardKey,
      onTap: () => _showAddCurrencyBottomSheet(context),
      child: Container(
        width: 160,
        margin: const EdgeInsets.only(right: 12),
        padding: const EdgeInsets.all(20),
        decoration: AppColors.getCardDecoration(context),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.getLightPinkWithOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(
                CupertinoIcons.add,
                color: AppColors.primaryPink,
                size: 24,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Add another currency',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.getTextSecondaryColor(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
