import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static Future<void> init() async {
    if (_initialized) return;
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(iOS: iosSettings),
    );
    _initialized = true;
  }

  static Future<void> requestPermission() async {
    await init();
    await _plugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  static const _iosDetails = DarwinNotificationDetails(
    presentAlert: true,
    presentBadge: false,
    presentSound: true,
    interruptionLevel: InterruptionLevel.active,
  );

  static const _details = NotificationDetails(iOS: _iosDetails);

  static int get _newId => DateTime.now().millisecondsSinceEpoch % 2147483647;

  // ── Transfer ──────────────────────────────────────────────────────────────
  static Future<void> showTransferNotification({
    required bool isSuccess,
    required String currency,
    required String amount,
    required String recipientName,
  }) async {
    await init();
    await _plugin.show(
      id: _newId,
      title: isSuccess ? 'Transfer Successful' : 'Transfer Failed',
      body: isSuccess
          ? '$currency $amount has been successfully transferred to $recipientName.'
          : 'Could not send $currency $amount to $recipientName',
      notificationDetails: _details,
    );
  }

// ── Shared wallet member activity ─────────────────────────────────────────
  static Future<void> showWalletActivityNotification({
    required String title,
    required String body,
  }) async {
    await init();
    await _plugin.show(
      id: _newId,
      title: title,
      body: body,
      notificationDetails: _details,
    );
  }

// ── Generic notification (title + body already formed) ───────────────────
  static Future<void> showGenericNotification({
    required String title,
    required String body,
  }) async {
    await init();
    await _plugin.show(
      id: _newId,
      title: title,
      body: body,
      notificationDetails: _details,
    );
  }

  static Future<void> showRefundSentNotification({
    required String currency,
    required double amount,
    required String memberName,
  }) async {
    await init();
    await _plugin.show(
      id: _newId,
      title: 'Refund Sent',
      body:
          '$currency ${amount.toStringAsFixed(2)} has been refunded to $memberName.',
      notificationDetails: _details,
    );
  }

  // ── Currency conversion ───────────────────────────────────────────────────
  static Future<void> showConversionNotification({
    required bool isSuccess,
    required String fromCurrency,
    required String toCurrency,
    required String fromAmount,
    required String toAmount,
  }) async {
    await init();
    await _plugin.show(
      id: _newId,
      title: isSuccess ? 'Convert Successful' : 'Conversion Failed',
      body: isSuccess
          ? '$fromCurrency $fromAmount → $toCurrency $toAmount'
          : 'Could not convert $fromCurrency $fromAmount to $toCurrency',
      notificationDetails: _details,
    );
  }

  // ── Merchant / QR payment ─────────────────────────────────────────────────
  static Future<void> showPaymentNotification({
    required bool isSuccess,
    required String currency,
    required String amount,
    required String merchantName,
  }) async {
    await init();
    await _plugin.show(
      id: _newId,
      title: isSuccess ? 'Payment Successful' : 'Payment Failed',
      body: isSuccess
          ? 'You have paid $currency $amount to $merchantName.'
          : 'Could not pay $currency $amount to $merchantName',
      notificationDetails: _details,
    );
  }

  static Future<void> showPersonalWalletDeductedNotification({
    required String currency,
    required String amount,
    required String walletName,
  }) async {
    await init();
    await _plugin.show(
      id: _newId,
      title: 'Transfer Successful',
      body:
          '$currency $amount has been successfully transferred to $walletName.',
      notificationDetails: _details,
    );
  }

  // ── Shared wallet top-up ──────────────────────────────────────────────────
  static Future<void> showTopUpNotification({
    required bool isSuccess,
    required String currency,
    required String amount,
    required String walletName,
  }) async {
    await init();
    await _plugin.show(
      id: _newId,
      title: isSuccess ? 'Reload Successful' : 'Top Up Failed',
      body: isSuccess
          ? 'Your money is in! $currency $amount has been reloaded to your $walletName balance.'
          : 'Could not top up $currency $amount to $walletName',
      notificationDetails: _details,
    );
  }

  // ── Add money (card → personal wallet) ───────────────────────────────────
  static Future<void> showAddMoneyNotification({
    required bool isSuccess,
    required String currency,
    required String amount,
  }) async {
    await init();
    await _plugin.show(
      id: _newId,
      title: isSuccess ? 'Reload Successful' : 'Top Up Failed',
      body: isSuccess
          ? 'Your money is in! $currency $amount has been reloaded to your $currency eWallet balance.'
          : 'Could not add $currency $amount to your wallet',
      notificationDetails: _details,
    );
  }
}
