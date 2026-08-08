import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:fyptest1/data/notifiers.dart';
import 'package:fyptest1/services/notification_service.dart';
import 'package:fyptest1/views/pages/home_page.dart';
import 'package:fyptest1/views/pages/profile_page.dart';
import 'package:fyptest1/views/pages/SharedWallet/shared_wallet_page.dart';
import 'package:fyptest1/views/pages/SplitBill/split_bill_page.dart';
import 'package:fyptest1/views/pages/Recipients/recipient_page.dart';
import 'package:fyptest1/services/auth_service.dart';
import 'package:fyptest1/services/biometric_service.dart';
import 'package:fyptest1/services/secure_storage_service.dart';
import 'package:fyptest1/models/user_models.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'widgets/navbar.dart';
import 'dart:async';
import 'package:fyptest1/services/api_service.dart';

class WidgetTree extends StatefulWidget {
  const WidgetTree({super.key});

  @override
  State<WidgetTree> createState() => _WidgetTreeState();
}

class _WidgetTreeState extends State<WidgetTree> with WidgetsBindingObserver {
  final _homePageKey = GlobalKey<HomePageState>();
  final _sharedWalletKey = GlobalKey<SharedWalletPageState>();

  late final List<Widget> _pages;
  UserSession? userSession;
  bool isLoading = true;
  Timer? _notifTimer;
  final Set<int> _shownNotifIds = {};
  bool _isLocked = false;
  bool _isAuthenticating = false;
  bool _lockHandled = false;
  DateTime? _backgroundedAt;

  static const int _lockAfterSeconds = 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _pages = [
      HomePage(key: _homePageKey),
      SharedWalletPage(key: _sharedWalletKey),
      const SplitBillPage(),
      const RecipientsTabPage(),
    ];

    _loadUserData();

    selectedPageNotifier.addListener(_onPageChanged);
  }

  void _onPageChanged() {
    if (selectedPageNotifier.value == 1) {
      _sharedWalletKey.currentState?.loadData();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notifTimer?.cancel();
    selectedPageNotifier.removeListener(_onPageChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    if (state == AppLifecycleState.paused) {
      _backgroundedAt = DateTime.now();
      _lockHandled = false;
    }

    if (state == AppLifecycleState.resumed) {
      final bgAt = _backgroundedAt;
      if (bgAt == null || _lockHandled) return;

      final elapsed = DateTime.now().difference(bgAt).inSeconds;
      if (elapsed >= _lockAfterSeconds) {
        _lockHandled = true;
        await _triggerBiometricLock();
      }
    }
  }

  Future<void> _triggerBiometricLock() async {
    final enabled = await SecureStorageService.getAppLaunchBiometric() ?? false;
    final available = await BiometricService.isAvailable();

    if (!enabled || !available) return;
    if (_isLocked || _isAuthenticating) return;

    if (mounted) setState(() => _isLocked = true);
    await _authenticateLoop();
  }

  Future<void> _authenticateLoop() async {
    if (!mounted) return;
    setState(() => _isAuthenticating = true);

    bool verified = false;
    while (!verified && mounted) {
      final result = await BiometricService.authenticate(
        reason: 'Verify your identity to continue using Ezlet',
      );
      if (result.success) {
        verified = true;
      } else {
        await Future.delayed(const Duration(milliseconds: 600));
      }
    }

    if (mounted) {
      setState(() {
        _isLocked = false;
        _isAuthenticating = false;
      });
    }
  }

  Future<void> _loadUserData() async {
    try {
      final session = await AuthService.getCurrentSession();
      if (mounted) {
        setState(() {
          userSession = session;
          isLoading = false;
        });
        if (session != null) {
          await NotificationService.requestPermission();
          _startPolling();
        }
      }
    } catch (e) {
      print('Error loading user data: $e');
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _startPolling() {
    _pollNotifications();
    _notifTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _pollNotifications();
    });
  }

  Future<void> _pollNotifications() async {
    if (userSession == null) return;
    final userId = userSession!.userId.toString();

    // ── Shared wallet notifications (existing) ────────────────────────────
    try {
      final notifications = await ApiService.getWalletNotifications(userId);
      print(
          '🔔 Poll: ${notifications.length} notifications for user ${userSession!.userId}');

      for (final notif in notifications) {
        final id = notif['id'] as int;
        final isRead = notif['is_read'] == 1;
        if (!isRead && !_shownNotifIds.contains(id)) {
          _shownNotifIds.add(id);
          await NotificationService.showWalletActivityNotification(
            title: notif['title'] as String,
            body: notif['body'] as String,
          );
        }
      }
      if (notifications.any((n) => n['is_read'] == 0)) {
        await ApiService.markWalletNotificationsRead(userId: userId);
      }
    } catch (_) {}

    // ── Transfer / user notifications (new) ──────────────────────────────
    try {
      final userNotifs = await ApiService.getUserNotifications(userId);
      for (final notif in userNotifs) {
        final id = notif['id'] as int;
        final isRead = notif['is_read'] == 1 || notif['is_read'] == true;
        if (!isRead && !_shownNotifIds.contains(id)) {
          _shownNotifIds.add(id);
          await NotificationService.showGenericNotification(
            title: notif['title'] as String,
            body: notif['body'] as String,
          );
        }
      }
      if (userNotifs.any((n) => n['is_read'] == 0)) {
        await ApiService.markUserNotificationsRead(userId);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            PageRouteBuilder(
                              pageBuilder:
                                  (context, animation, secondaryAnimation) =>
                                      const ProfilePage(),
                              transitionsBuilder: (context, animation,
                                  secondaryAnimation, child) {
                                return SlideTransition(
                                  position: Tween<Offset>(
                                    begin: const Offset(0.0, -1.0),
                                    end: Offset.zero,
                                  ).animate(CurvedAnimation(
                                    parent: animation,
                                    curve: Curves.easeOutCubic,
                                  )),
                                  child: child,
                                );
                              },
                            ),
                          );
                        },
                        child: Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            gradient: userSession != null
                                ? AppColors.primaryPinkGradient.scale(0.8)
                                : LinearGradient(
                                    colors: [
                                      Theme.of(context)
                                          .colorScheme
                                          .surfaceContainerHighest,
                                      Theme.of(context)
                                          .colorScheme
                                          .surfaceContainerHighest,
                                    ],
                                  ),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: userSession != null
                                  ? AppColors.primaryPink.withOpacity(0.3)
                                  : Colors.transparent,
                              width: 2,
                            ),
                            boxShadow: userSession != null
                                ? [
                                    BoxShadow(
                                      color: AppColors.primaryPink
                                          .withOpacity(0.2),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Center(
                            child: isLoading
                                ? SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        AppColors.primaryPink,
                                      ),
                                    ),
                                  )
                                : Text(
                                    userSession?.username?.isNotEmpty == true
                                        ? userSession!.username[0].toUpperCase()
                                        : '?',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: userSession != null
                                          ? Colors.white
                                          : Theme.of(context)
                                              .textTheme
                                              .bodyLarge
                                              ?.color,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          isDarkModeNotifier.value = !isDarkModeNotifier.value;
                        },
                        icon: ValueListenableBuilder(
                          valueListenable: isDarkModeNotifier,
                          builder: (context, isDarkMode, child) {
                            return Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.getSurfaceColor(context),
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.getShadowColor(context),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Icon(
                                isDarkMode
                                    ? CupertinoIcons.moon_fill
                                    : CupertinoIcons.sun_max_fill,
                                color: AppColors.primaryPink,
                                size: 20,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ValueListenableBuilder(
                    valueListenable: selectedPageNotifier,
                    builder: (context, selectedPage, child) {
                      return _pages.elementAt(selectedPage);
                    },
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: Navbar(
            onQrTransferSuccess: () {
              _homePageKey.currentState?.refresh();
            },
          ),
        ),
        if (_isLocked)
          Positioned.fill(
            child: Container(
              color: Colors.black,
            ),
          ),
      ],
    );
  }
}
