import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:fyptest1/views/pages/CashFlow/cash_flow_page.dart';
import 'package:fyptest1/views/pages/Send/send_money_page.dart';
import 'package:fyptest1/views/widgets/transferCalculator.dart';
import 'package:fyptest1/views/widgets/currencyAcc.dart';
import 'package:fyptest1/views/pages/AddMoney/addMoney.dart';
import 'package:fyptest1/data/currency.dart';
import 'package:fyptest1/services/currency_service.dart';
import 'package:fyptest1/services/user_currency_service.dart';
import 'package:fyptest1/services/secure_storage_service.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/models/user_models.dart';
import 'package:fyptest1/views/pages/Transactions/transactions_page.dart';
import 'package:fyptest1/views/widgets/transaction_item.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  // Public state class so GlobalKey<HomePageState> works from widget_tree.dart
  HomePageState createState() => HomePageState();
}

class HomePageState extends State<HomePage> {
  // User data
  User? currentUser;
  String? userCountry;
  String userDefaultCurrency = 'USD';
  bool isLoading = true;
  bool _walletCloseChecked = false;

  // Database-backed currency accounts
  List<UserCurrencyAccount> userAccounts = [];
  List<Map<String, dynamic>> currencies = [];
  List<Map<String, dynamic>> recentTransactions = [];

  // Cache the total balance future so it doesn't rebuild on every setState
  Future<String>? _totalBalanceFuture;

  @override
  void initState() {
    super.initState();
    _initializeUserData();
  }

  // ── Public refresh — called by WidgetTree via GlobalKey after QR transfer ──
  void refresh() {
    debugPrint('🔄 HomePage.refresh() called from outside');
    _forceRefreshAccountsFromDatabase();
    _loadRecentTransactions();
  }

  // Helper to safely call setState only when mounted
  void _safeSetState(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  Future<void> _loadRecentTransactions() async {
    try {
      if (currentUser == null) return;
      final all = await ApiService.getUserTransactions(currentUser!.id);
      _safeSetState(() {
        recentTransactions = all
            .where((tx) {
              final type = tx['transaction_type'] as String;
              final desc = (tx['description'] ?? '').toString();

              if (type == 'fee') return false;

              if (type == 'conversion') {
                final dl = desc.toLowerCase();
                if (!desc.startsWith('Conversion |') &&
                    (dl.contains('received from conversion') ||
                        (dl.contains('received from') &&
                            dl.contains('conversion')))) {
                  return false;
                }
              }
              return true;
            })
            .take(3)
            .toList();
      });
    } catch (e) {
      debugPrint('❌ Error loading recent transactions: $e');
    }
  }

  // Refresh the cached balance future
  void _refreshTotalBalance() {
    _safeSetState(() {
      _totalBalanceFuture = _calculateTotalBalance();
    });
  }

  Future<void> _initializeUserData() async {
    try {
      _safeSetState(() => isLoading = true);

      debugPrint('🚀 HomePage: Starting user data initialization...');

      final sessionData = await SecureStorageService.getUserSession();
      if (sessionData != null) {
        final userId = sessionData['userId'] as int;

        debugPrint('👤 HomePage: Found user session for userId: $userId');

        currentUser = await ApiService.getUser(userId);

        if (currentUser != null) {
          userCountry = currentUser!.country;

          try {
            userDefaultCurrency =
                await CurrencyService.getDefaultCurrencyForCountry(
                    userCountry!);
            debugPrint(
                '💰 Got default currency from API: $userDefaultCurrency for country: $userCountry');
          } catch (e) {
            debugPrint('❌ Failed to get default currency from API: $e');
            userDefaultCurrency =
                CurrencyData.getDefaultCurrencyForCountry(userCountry!);
            debugPrint('💰 Using fallback currency: $userDefaultCurrency');
          }

          await _loadUserCurrencyAccounts(userId);
          await _loadRecentTransactions();

          debugPrint('✅ User data loaded successfully');
        } else {
          debugPrint('❌ Failed to load user data from API');
          await _createDefaultAccount();
        }
      } else {
        debugPrint('⚠️ No user session found, using default settings');
        await _createDefaultAccount();
      }
    } catch (e) {
      debugPrint('❌ Error initializing user data: $e');
      await _createDefaultAccount();
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
          _totalBalanceFuture = _calculateTotalBalance();
        });
      }
      if (!_walletCloseChecked) {
        _walletCloseChecked = true;
        await _checkAndShowWalletCloseSuccess();
      }
      debugPrint('✅ Initialization complete');
      debugPrint(
          '📊 Final state: ${currencies.length} currencies, default: $userDefaultCurrency');
    }
  }

  String _formatCloseDateTime() {
    final now = DateTime.now();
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
    final h = now.hour.toString().padLeft(2, '0');
    final m = now.minute.toString().padLeft(2, '0');
    return now.day.toString() +
        ' ' +
        months[now.month - 1] +
        ' ' +
        now.year.toString() +
        '  ' +
        h +
        ':' +
        m;
  }

  Future<void> _checkAndShowWalletCloseSuccess() async {
    if (currentUser == null || !mounted) return;
    try {
      final wallets =
          await ApiService.getRecentlyClosedWallets(currentUser!.id);
      final prefs = await SharedPreferences.getInstance();

      for (final wallet in wallets) {
        final walletId = wallet['wallet_id'] as String? ?? '';
        if (walletId.isEmpty) continue;

        final shownKey = 'wallet_close_shown_${currentUser!.id}_$walletId';
        final alreadyShown = prefs.getBool(shownKey) ?? false;
        if (alreadyShown) continue;

        // Mark shown immediately so re-login won't trigger again
        await prefs.setBool(shownKey, true);

        // Find how much this user received from close wallet transaction
        double myReceived = 0.0;
        String closedAt = '';
        try {
          final txList = await ApiService.getUserTransactions(currentUser!.id);
          final walletName = wallet['name'] as String? ?? '';
          final closeTx = txList
              .where((tx) =>
                  tx['transaction_type'] == 'transfer_in' &&
                  (tx['description'] ?? '')
                      .toString()
                      .contains('| Close Wallet') &&
                  (tx['description'] ?? '').toString().contains(walletName))
              .toList();
          if (closeTx.isNotEmpty) {
            myReceived = (closeTx.first['amount'] as num).toDouble();
            // Format the actual transaction time
            final raw = closeTx.first['created_at'];
            try {
              final dt = raw is DateTime
                  ? raw.toLocal()
                  : DateTime.parse(raw.toString()).toLocal();
              const m = [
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
              final hh = dt.hour.toString().padLeft(2, '0');
              final mm = dt.minute.toString().padLeft(2, '0');
              closedAt = dt.day.toString() +
                  ' ' +
                  m[dt.month - 1] +
                  ' ' +
                  dt.year.toString() +
                  '  ' +
                  hh +
                  ':' +
                  mm;
            } catch (_) {}
          }
        } catch (_) {}

        if (!mounted) return;
        await Future.delayed(const Duration(milliseconds: 600));
        if (!mounted) return;

        _showWalletCloseSuccess(
          walletName: wallet['name'] as String? ?? 'Shared Wallet',
          currencyCode: wallet['currency_code'] as String? ?? '',
          myAmount: myReceived,
          closedAt: closedAt,
        );
        return; // One at a time — next login shows the next one if any
      }
    } catch (e) {
      debugPrint('Error checking wallet close: $e');
    }
  }

  void _showWalletCloseSuccess({
    required String walletName,
    required String currencyCode,
    required double myAmount,
    String closedAt = '',
  }) {
    HapticFeedback.heavyImpact();
    final hasReceived = myAmount > 0;
    const mainColor = Color(0xFFA8FF60);
    const bgColors = [
      Color(0xFF1B4332),
      Color(0xFF2D5016),
      Color(0xFF081C15),
    ];

    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black,
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (dialogCtx, _, __) => Scaffold(
        backgroundColor: Colors.transparent,
        body: Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: bgColors,
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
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
                        'assets/correct.png',
                        width: 180,
                        height: 180,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            color: mainColor.withOpacity(0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            CupertinoIcons.checkmark_circle_fill,
                            color: mainColor,
                            size: 60,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'WALLET CLOSED',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: mainColor,
                      letterSpacing: 2,
                      shadows: [
                        Shadow(
                            offset: Offset(1, 2),
                            blurRadius: 4,
                            color: Color(0x80000000)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    walletName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      color: Colors.white70,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 32),
                  // Receipt card — always shown, amount only if received
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: hasReceived
                              ? mainColor.withOpacity(0.3)
                              : Colors.white.withOpacity(0.1)),
                    ),
                    child: Column(children: [
                      if (hasReceived) ...[
                        Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('You received',
                                  style: TextStyle(
                                      fontSize: 14, color: Colors.white70)),
                              Text(
                                '+ ${myAmount.toStringAsFixed(2)} $currencyCode',
                                style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                    color: mainColor),
                              ),
                            ]),
                        const SizedBox(height: 16),
                        Divider(
                            color: Colors.white.withOpacity(0.1), height: 0),
                        const SizedBox(height: 14),
                      ] else ...[
                        Row(children: const [
                          Icon(CupertinoIcons.checkmark_circle,
                              color: Colors.white54, size: 15),
                          SizedBox(width: 8),
                          Text(
                            'Balance distributed to all members',
                            style:
                                TextStyle(fontSize: 12, color: Colors.white54),
                          ),
                        ]),
                        const SizedBox(height: 16),
                        Divider(
                            color: Colors.white.withOpacity(0.1), height: 0),
                        const SizedBox(height: 14),
                      ],
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Date & Time',
                                style: TextStyle(
                                    fontSize: 13, color: Colors.white54)),
                            Text(
                              closedAt.isNotEmpty
                                  ? closedAt
                                  : _formatCloseDateTime(),
                              style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white70),
                            ),
                          ]),
                    ]),
                  ),
                  const Spacer(),
                  Container(
                    width: double.infinity,
                    height: 60,
                    decoration: BoxDecoration(
                      color: mainColor,
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(
                          color: mainColor.withOpacity(0.4),
                          blurRadius: 15,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(30),
                        // Already on home page — just dismiss the dialog
                        onTap: () => Navigator.of(dialogCtx).pop(),
                        child: const Center(
                          child: Text(
                            'CONTINUE',
                            style: TextStyle(
                              color: Color(0xFF081C15),
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _loadUserCurrencyAccounts(int userId) async {
    try {
      userAccounts = await UserCurrencyService.getUserCurrencies(userId);

      if (userAccounts.isEmpty) {
        debugPrint('⚠️ No currency accounts found, creating default account');
        await _createDefaultCurrencyAccount(userId);
      } else {
        currencies = UserCurrencyService.convertToUIFormat(userAccounts);
        debugPrint(
            '✅ Loaded ${userAccounts.length} currency accounts from database');
      }
    } catch (e) {
      debugPrint('❌ Error loading currency accounts: $e');
      await _createDefaultCurrencyAccount(userId);
    }
  }

  Future<void> _createDefaultCurrencyAccount(int userId) async {
    try {
      await UserCurrencyService.createCurrencyAccount(
        userId: userId,
        currencyCode: userDefaultCurrency,
        initialBalance: 0.0,
        isDefault: true,
      );

      debugPrint(
          '✅ Created/Reactivated default currency account: $userDefaultCurrency');

      await _loadUserCurrencyAccounts(userId);
    } catch (e) {
      debugPrint('❌ Error creating default account: $e');
      _safeSetState(() {
        currencies = [
          CurrencyData.createCurrencyMap(userDefaultCurrency, '0.00'),
        ];
      });
    }
  }

  Future<void> _createDefaultAccount() async {
    userDefaultCurrency = 'USD';
    currencies = [
      CurrencyData.createCurrencyMap('USD', '0.00'),
    ];
  }

  Future<void> _forceRefreshAccountsFromDatabase() async {
    if (currentUser != null) {
      try {
        debugPrint('🔄 Force refreshing accounts from database...');
        await _loadUserCurrencyAccounts(currentUser!.id);

        if (mounted) {
          setState(() {
            _totalBalanceFuture = _calculateTotalBalance();
          });
        }

        debugPrint(
            '✅ Accounts refreshed successfully. Count: ${currencies.length}');
      } catch (e) {
        debugPrint('❌ Error refreshing accounts: $e');
      }
    }
  }

  void _addNewCurrency(String currencyCode, String amount) async {
    debugPrint('➕ Adding new currency account: $currencyCode');

    if (currentUser == null) {
      _addNewCurrencyLocal(currencyCode, amount);
      return;
    }

    try {
      // 1. 调用 Service
      // 注意：即使 hasUserCurrency 返回 false，后端也会处理（由于你的逻辑是先查 API）
      await UserCurrencyService.createCurrencyAccount(
        userId: currentUser!.id,
        currencyCode: currencyCode,
        initialBalance: 0.0,
        isDefault: false,
      );

      debugPrint('✅ Server responded success for $currencyCode');

      // 2. 关键：必须强制从数据库重新加载
      await _forceRefreshAccountsFromDatabase();
    } catch (e) {
      debugPrint('❌ Error adding currency: $e');
      // 如果是 409 报错（Account already active），也刷新一下防止 UI 不同步
      await _forceRefreshAccountsFromDatabase();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Note: $e')),
        );
      }
    }
  }

  void _addNewCurrencyLocal(String currencyCode, String amount) {
    final existingIndex =
        currencies.indexWhere((currency) => currency['code'] == currencyCode);
    if (existingIndex == -1) {
      final formattedAmount =
          double.tryParse(amount)?.toStringAsFixed(2) ?? '0.00';
      _safeSetState(() {
        currencies
            .add(CurrencyData.createCurrencyMap(currencyCode, formattedAmount));
      });
    }
  }

  void _updateExistingCurrencyBalance(
      String currencyCode, String addedAmount) async {
    debugPrint(
        '💰 Manual balance update: $currencyCode with amount: $addedAmount');

    if (currentUser == null) {
      _updateCurrencyBalanceLocal(currencyCode, addedAmount);
      return;
    }

    try {
      final additionalAmount = double.tryParse(addedAmount) ?? 0.0;

      if (additionalAmount > 0) {
        await UserCurrencyService.addMoney(
          userId: currentUser!.id,
          currencyCode: currencyCode,
          amount: additionalAmount,
          description: 'Manual balance update',
        );

        await _forceRefreshAccountsFromDatabase();
        await _loadRecentTransactions();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Successfully added $addedAmount $currencyCode'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('❌ Error updating currency balance: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error updating balance: $e')),
        );
      }
    }
  }

  void _updateCurrencyBalanceLocal(String currencyCode, String addedAmount) {
    _safeSetState(() {
      final currencyIndex =
          currencies.indexWhere((currency) => currency['code'] == currencyCode);
      if (currencyIndex != -1) {
        final currentAmount =
            double.tryParse(currencies[currencyIndex]['amount']) ?? 0.0;
        final additionalAmount = double.tryParse(addedAmount) ?? 0.0;
        final newAmount = currentAmount + additionalAmount;
        currencies[currencyIndex]['amount'] = newAmount.toStringAsFixed(2);
      } else {
        _addNewCurrencyLocal(currencyCode, addedAmount);
      }
    });
  }

  void _updateCurrencyBalanceFromAddMoney(
      String currencyCode, String addedAmount) async {
    debugPrint(
        '💳 AddMoney result - Currency: $currencyCode, Amount: $addedAmount');

    if (currentUser == null) {
      _updateCurrencyBalanceLocal(currencyCode, addedAmount);
      return;
    }

    try {
      final additionalAmount = double.tryParse(addedAmount) ?? 0.0;

      if (additionalAmount > 0) {
        debugPrint('💳 Processing AddMoney via UserCurrencyService...');

        final result = await UserCurrencyService.addMoney(
          userId: currentUser!.id,
          currencyCode: currencyCode,
          amount: additionalAmount,
          description: 'Add Money via Stripe',
        );

        debugPrint('✅ AddMoney processed successfully: $result');

        await _forceRefreshAccountsFromDatabase();
        await _loadRecentTransactions();

        Future.delayed(const Duration(seconds: 3), () async {
          if (mounted) {
            await _loadRecentTransactions();
            await _forceRefreshAccountsFromDatabase();
          }
        });

        if (mounted) {
          final wasAccountCreated = result['account_created'] ?? false;
          final message = wasAccountCreated
              ? 'Created $currencyCode account and added $addedAmount'
              : 'Successfully added $addedAmount $currencyCode';

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(message),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('❌ Error processing AddMoney: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error adding money: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _convertCurrencyToMain(
      String fromCurrencyCode, String convertedAmount) async {
    if (currentUser == null) {
      _convertCurrencyToMainLocal(fromCurrencyCode, convertedAmount);
      return;
    }

    try {
      await _forceRefreshAccountsFromDatabase();
      await _loadRecentTransactions();
    } catch (e) {
      debugPrint('❌ Error converting currency: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error converting currency: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _convertCurrencyToMainLocal(
      String fromCurrencyCode, String convertedAmount) {
    _safeSetState(() {
      currencies
          .removeWhere((currency) => currency['code'] == fromCurrencyCode);

      final additionalAmount = double.tryParse(convertedAmount) ?? 0.0;
      if (additionalAmount > 0) {
        final defaultCurrencyIndex = currencies
            .indexWhere((currency) => currency['code'] == userDefaultCurrency);
        if (defaultCurrencyIndex != -1) {
          final currentAmount =
              double.tryParse(currencies[defaultCurrencyIndex]['amount']) ??
                  0.0;
          final newAmount = currentAmount + additionalAmount;
          currencies[defaultCurrencyIndex]['amount'] =
              newAmount.toStringAsFixed(2);
        } else {
          currencies.add(CurrencyData.createCurrencyMap(
              userDefaultCurrency, convertedAmount));
        }
      }
    });
  }

  void _removeCurrency(String currencyCode) async {
    if (currentUser == null) {
      _safeSetState(() {
        currencies.removeWhere((currency) => currency['code'] == currencyCode);
      });
      return;
    }

    try {
      await UserCurrencyService.closeCurrencyAccount(
        userId: currentUser!.id,
        currencyCode: currencyCode,
      );

      await _forceRefreshAccountsFromDatabase();
    } catch (e) {
      debugPrint('❌ Error removing currency: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error removing currency: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<String> _calculateTotalBalance() async {
    try {
      if (currencies.isEmpty) return '0.00';

      final totalBalance = await CurrencyService.calculateTotalBalance(
        currencyAccounts: currencies,
        mainCurrency: userDefaultCurrency,
      );

      return totalBalance.toStringAsFixed(2);
    } catch (e) {
      debugPrint('❌ Error calculating total balance: $e');

      double fallbackTotal = 0.0;
      for (var currency in currencies) {
        if (currency['code'] == userDefaultCurrency) {
          final amount = double.tryParse(currency['amount']) ?? 0.0;
          fallbackTotal += amount;
        }
      }
      return fallbackTotal.toStringAsFixed(2);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Total Balance ────────────────────────────────────────
          Row(
            children: [
              Text(
                'Total balance',
                style: TextStyle(
                  fontSize: 16,
                  color:
                      Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                currentUser?.isVerified == true
                    ? CupertinoIcons.checkmark_shield_fill
                    : CupertinoIcons.checkmark_shield_fill,
                color: currentUser?.isVerified == true
                    ? const Color(0xFF30D158)
                    : Colors.grey.shade400,
                size: 24,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FutureBuilder<String>(
                  future: _totalBalanceFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      );
                    } else if (snapshot.hasError) {
                      return Text(
                        'Error',
                        style: TextStyle(
                          fontSize: 42,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.error,
                        ),
                      );
                    } else {
                      // 🌟 2. 加上 FittedBox，金额过大时自动缩小字号
                      return FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${snapshot.data ?? '0.00'} $userDefaultCurrency',
                          style: const TextStyle(
                            fontSize: 42,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      );
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              GestureDetector(
                onTap: () {
                  if (currentUser != null) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CashFlowPage(
                          userId: currentUser!.id,
                          baseCurrency: userDefaultCurrency,
                          userCreatedAt: currentUser!.createdAt,
                        ),
                      ),
                    );
                  }
                },
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color:
                        Theme.of(context).colorScheme.surfaceContainerHighest,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    CupertinoIcons.chart_bar,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withOpacity(0.6),
                    size: 20,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 30),

          // ── Action Buttons ───────────────────────────────────────
          Row(
            children: [
              _buildActionButton('Send', const Color(0xFFFC8EAC), Colors.black,
                  () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SendMoneyPage(userCurrencies: currencies),
                  ),
                ).then((_) {
                  _forceRefreshAccountsFromDatabase();
                  _loadRecentTransactions();
                });
              }),
              const SizedBox(width: 12),
              _buildActionButton(
                  'Add money', const Color(0xFFFFD1DC), Colors.black, () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AddMoneyPage(
                      userCurrencies: currencies,
                    ),
                  ),
                ).then((result) {
                  if (result != null && result is Map<String, dynamic>) {
                    final String currencyCode = result['currency'];
                    final String addedAmount = result['amount'];
                    _updateCurrencyBalanceFromAddMoney(
                        currencyCode, addedAmount);
                  }
                });
              }),
              const SizedBox(width: 12),
            ],
          ),
          const SizedBox(height: 30),

          // ── Currency Accounts ────────────────────────────────────
          CurrencyAcc(
            currencies: currencies,
            onCurrencyAdded: _addNewCurrency,
            onCurrencyRemoved: _removeCurrency,
            onCurrencyBalanceUpdated: _updateExistingCurrencyBalance,
            onCurrencyConvertedToMain: _convertCurrencyToMain,
            onRefreshNeeded: () async {
              await _forceRefreshAccountsFromDatabase();
              await _loadRecentTransactions();
            },
          ),

          const SizedBox(height: 40),

          // ── Transactions Section ─────────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Text(
                'Transactions',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const TransactionsPage(),
                  ),
                ),
                child: Text(
                  'See all',
                  style: TextStyle(
                    fontSize: 15,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withOpacity(0.5),
                    decoration: TextDecoration.underline,
                    decorationColor: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withOpacity(0.5),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (recentTransactions.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceVariant,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      CupertinoIcons.time,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withOpacity(0.4),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Text(
                    'No transactions yet',
                    style: TextStyle(
                      fontSize: 15,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withOpacity(0.45),
                    ),
                  ),
                ],
              ),
            )
          else
            Column(
              children: [
                Divider(
                  color:
                      Theme.of(context).colorScheme.onSurface.withOpacity(0.08),
                  thickness: 0.8,
                  height: 0,
                ),
                ...List.generate(recentTransactions.length, (i) {
                  return Column(
                    children: [
                      TransactionItem(transaction: recentTransactions[i]),
                      if (i < recentTransactions.length - 1)
                        Divider(
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withOpacity(0.06),
                          thickness: 0.5,
                          height: 0,
                          indent: 60,
                        ),
                    ],
                  );
                }),
                Divider(
                  color:
                      Theme.of(context).colorScheme.onSurface.withOpacity(0.08),
                  thickness: 0.8,
                  height: 0,
                ),
              ],
            ),

          const SizedBox(height: 40),

          // ── Transfer Calculator ──────────────────────────────────
          const Text(
            'Transfer calculator',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),

          const TransferCalculator(),

          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildActionButton(String text, Color backgroundColor, Color textColor,
      VoidCallback onPressed) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(25),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
      ),
    );
  }
}
