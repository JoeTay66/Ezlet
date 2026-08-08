import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:fyptest1/config/api_constants.dart';
import 'package:http/http.dart' as http;
import 'package:fyptest1/services/secure_storage_service.dart';

class StripePaymentService {
  static const String baseUrl = '${ApiConstants.baseUrl}/stripe';
  static const Map<String, String> headers = ApiConstants.defaultHeaders;

  static const Map<String, String> publishableKeys = {
    'MYR':
        "pk_test_51S4mlTHjJEAKRI1DNMdy8c8wzmGo42A8RjMJQehLSAx1VnSL1Fw6W16K4knWCHd6uWFS0wJUIkGO3hf163O2pXci00bUewWQ8P",
    'USD':
        "pk_test_51S5OD3LSd6rLuG0EUcEjspwBTf3Ds4Vpt3Pt0EGRnv2TnEiXhihZnhcWrjbJEThd13daY31kaFWSl2nwSi4e1unF00QpCN0RsR",
    'SGD':
        "pk_test_51S5ODqL5YeES6KeGnbDqdMv0WX4Bhg5CkPbKGhJ82lHvXLxR8ZyAKJxWhFesdjxT47VSGhekBuNE81x6vCl0Hv7q0070F3iBuq",
    'JPY':
        "pk_test_51S5OF98TAK6abgES0E9FLTzK9kVjDPWhyT6lOb81Y819X2yjvoIg7Hke1XCrhTnQXTsE45e6cEsMOtU8AJM2xDqb00cHtq2CEu",
    'HKD':
        "pk_test_51S5OGeEXeO2fo6oxZZYrplMwhwM8oAxFWLlAPqgJcDV5H3XvykSBg98OQiQ8xhz9phPuaHW5EfVSbIVZD2dUf6x500uwpwSDq8",
    'THB':
        "pk_test_51S5OJNPMRnSJnqOjKT2ik79jeQeYSwt6JDOsJ1nOwqGaFAhvgkWVQnmv0xkRIFpJtKcbsMIOdNV7JjIxsqNA91VX00FB2ByHAb",
    'AUD':
        "pk_test_51S5OI5LIT0vSeVBtqR4nRLJfwVTCh2rMvl5ll0IBNql8arBGoPr1KTNPMcKQdMW77umqVwdUFoLIw1EhcsDT6WsD00I0D0VYrI",
    'GBP':
        "pk_test_51S5OLICkxVU7hlwSDV1bvOF52noxMODMGSdwsfYcpx8LPU5NZL2lZ2EKJxVUeP9adZvUGpzpAn5bky4zf2vcrtsq00eJuEtm53",
    'CAD':
        "pk_test_51S5OM9EVdN4cIbFQdftLFIevuzQNaYOmu6BejTOCC8TsuWGrSVOhPiknAx2yx1lZDacOYYFm6pEjW820MVotiFhk00Yo3L3szg"
  };

  static Future<void> initialize() async {
    Stripe.publishableKey = publishableKeys['USD']!;
    await Stripe.instance.applySettings();
    print('✅ Stripe initialized successfully with multi-account support');
    print('🌍 Supported currencies: MYR, USD');
  }

  static Future<void> switchCurrency(String currency) async {
    final normalizedCurrency = currency.toUpperCase();
    if (!publishableKeys.containsKey(normalizedCurrency)) {
      throw Exception('Unsupported currency: $currency. Supported: MYR, USD');
    }
    Stripe.publishableKey = publishableKeys[normalizedCurrency]!;
    await Stripe.instance.applySettings();
    print('✅ Switched Stripe to $normalizedCurrency account');
  }

  static Future<List<Map<String, dynamic>>> getSavedPaymentMethods(
      String currency) async {
    try {
      print('🔍 Getting saved payment methods for $currency...');
      final userSession = await SecureStorageService.getUserSession();
      if (userSession == null) throw Exception('User not logged in');
      final userId = userSession['userId'];
      if (userId == null) throw Exception('User ID not found in session');

      final response = await http
          .get(
            Uri.parse('$baseUrl/payment-methods/$userId/$currency'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 15));

      print('💳 Payment methods response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success']) {
          final paymentMethods =
              List<Map<String, dynamic>>.from(data['payment_methods']);
          print(
              '💳 Found ${paymentMethods.length} payment methods for $currency');
          return paymentMethods;
        } else {
          throw Exception(data['error']);
        }
      } else {
        throw Exception(
            'Failed to load payment methods: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Error getting saved payment methods: $e');
      return [];
    }
  }

  // ── NEW: Add payment method using CardField (iOS 26 compatible) ────────────
  static Future<Map<String, dynamic>?> addPaymentMethodWithCardField(
    BuildContext context,
    String currency,
    CardFieldInputDetails cardDetails,
  ) async {
    try {
      print('💳 Adding payment method via CardField for $currency');

      await switchCurrency(currency);

      final userSession = await SecureStorageService.getUserSession();
      if (userSession == null) throw Exception('User not logged in');
      final userId = userSession['userId'];
      if (userId == null) throw Exception('User ID not found');

      print('🔄 Creating setup intent for $currency...');
      final setupIntentResponse = await http
          .post(
            Uri.parse('$baseUrl/create-setup-intent'),
            headers: headers,
            body: json.encode({'user_id': userId, 'currency': currency}),
          )
          .timeout(const Duration(seconds: 15));

      print('📡 Setup intent response: ${setupIntentResponse.statusCode}');

      if (setupIntentResponse.statusCode != 200) {
        final errorData = json.decode(setupIntentResponse.body);
        throw Exception(errorData['error'] ?? 'Failed to create setup intent');
      }

      final setupIntentData = json.decode(setupIntentResponse.body);
      if (!setupIntentData['success']) {
        throw Exception(
            setupIntentData['error'] ?? 'Setup intent creation failed');
      }

      final clientSecret = setupIntentData['client_secret'];
      print('✅ Setup intent created: ${setupIntentData['setup_intent_id']}');

      // Confirm setup intent with card details from CardField
      print('🔄 Confirming setup intent with card...');
      final setupIntent = await Stripe.instance.confirmSetupIntent(
        paymentIntentClientSecret: clientSecret,
        params: const PaymentMethodParams.card(
          paymentMethodData: PaymentMethodData(),
        ),
      );

      print('✅ Setup intent confirmed: ${setupIntent.status}');

      // Save to backend
      print('🔄 Saving payment method to backend...');
      final confirmResponse = await http
          .post(
            Uri.parse('$baseUrl/confirm-setup-intent'),
            headers: headers,
            body: json.encode({
              'setup_intent_id': setupIntentData['setup_intent_id'],
              'user_id': userId,
              'currency': currency,
            }),
          )
          .timeout(const Duration(seconds: 15));

      print('📡 Confirm response: ${confirmResponse.statusCode}');

      if (confirmResponse.statusCode == 200) {
        final confirmData = json.decode(confirmResponse.body);
        if (confirmData['success']) {
          print('✅ Payment method saved for $currency');
          return confirmData['payment_method'];
        } else {
          throw Exception(confirmData['error']);
        }
      } else {
        final errorData = json.decode(confirmResponse.body);
        throw Exception(errorData['error'] ?? 'Failed to save payment method');
      }
    } catch (e) {
      if (e is StripeException) {
        print('🔴 Stripe error: ${e.error.localizedMessage}');
        if (e.error.code == FailureCode.Canceled) return null;
        throw Exception('Payment setup failed: ${e.error.localizedMessage}');
      }
      print('❌ Error: $e');
      rethrow;
    }
  }

static Future<Map<String, dynamic>?> addPaymentMethod(
    BuildContext context,
    String currency,
  ) async {
    try {
      print('💳 Starting add payment method process for $currency');
      await switchCurrency(currency);

      final userSession = await SecureStorageService.getUserSession();
      final userId = userSession?['userId'];

      print('🔄 Creating setup intent for $currency...');
      final setupIntentResponse = await http.post(
        Uri.parse('$baseUrl/create-setup-intent'),
        headers: headers,
        body: json.encode({'user_id': userId, 'currency': currency}),
      ).timeout(const Duration(seconds: 15));

      final setupIntentData = json.decode(setupIntentResponse.body);
      
      final clientSecret = setupIntentData['client_secret'];
      final customerId = setupIntentData['customer_id'];
      final ephemeralKey = setupIntentData['ephemeral_key'];
print('🔑 CURRENT STRIPE KEY: ${Stripe.publishableKey}'); // 检查这里是不是 pk_test_51S4ml...
      print('🔄 Initializing payment sheet for customer: $customerId');
      
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          setupIntentClientSecret: clientSecret, // 绑卡专用的 Secret
          customerId: customerId,               // 必须提供，否则不弹
          customerEphemeralKeySecret: ephemeralKey, // 必须提供，增强权限验证
          merchantDisplayName: 'Ezlet Wallet',
          style: ThemeMode.light,
          allowsDelayedPaymentMethods: true,    // 建议开启
        ),
      );
      print('✅ Payment sheet initialized');

      await Future.delayed(const Duration(milliseconds: 500));

      print('🔄 Presenting payment sheet...');
      await Stripe.instance.presentPaymentSheet();
      print('✅ Payment sheet completed');

      final confirmResponse = await http.post(
        Uri.parse('$baseUrl/confirm-setup-intent'),
        headers: headers,
        body: json.encode({
          'setup_intent_id': setupIntentData['setup_intent_id'],
          'user_id': userId,
          'currency': currency,
        }),
      );

      if (confirmResponse.statusCode == 200) {
        final confirmData = json.decode(confirmResponse.body);
        return confirmData['payment_method'];
      }
      return null;
    } catch (e) {
      if (e is StripeException) {
        print('🔴 Stripe present Error: ${e.error.localizedMessage}');
      } else {
        print('❌ General Error: $e');
      }
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> processPayment({
    required BuildContext context,
    required double amount,
    required String currency,
    required String paymentMethodId,
    Map<String, dynamic>? metadata,
  }) async {
    try {
      print('🔄 Starting payment process...');
      print('💰 Amount: $amount $currency');
      print('🆔 Payment Method: $paymentMethodId');

      await switchCurrency(currency);

      final userSession = await SecureStorageService.getUserSession();
      if (userSession == null) throw Exception('User not logged in');
      final userId = userSession['userId'];
      if (userId == null) throw Exception('User ID not found in session');

      final response = await http
          .post(
            Uri.parse('$baseUrl/create-payment-intent'),
            headers: headers,
            body: json.encode({
              'user_id': userId,
              'amount': amount,
              'currency': currency,
              'payment_method_id': paymentMethodId,
              'metadata': metadata ?? {},
            }),
          )
          .timeout(const Duration(seconds: 30));

      print('📡 Payment intent response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success']) {
          print('✅ Payment processed successfully');
          if (data['requires_action'] == true) {
            print('🔒 Payment requires 3D Secure authentication');
            final result =
                await Stripe.instance.handleNextAction(data['client_secret']);
            if (result?.status == PaymentIntentsStatus.Succeeded) {
              print('✅ Payment succeeded after authentication');
              return {
                'success': true,
                'payment_intent_id': result?.id,
                'amount': amount,
                'currency': currency,
              };
            } else {
              throw Exception('Payment authentication failed');
            }
          } else {
            print('✅ Payment completed immediately');
            return {
              'success': true,
              'payment_intent_id': data['payment_intent_id'],
              'amount': amount,
              'currency': currency,
            };
          }
        } else {
          throw Exception(data['error']);
        }
      } else {
        final errorData = json.decode(response.body);
        throw Exception(
            errorData['error'] ?? 'Failed to create payment intent');
      }
    } catch (e) {
      print('❌ Error processing payment: $e');
      throw Exception('Payment processing failed: $e');
    }
  }

  static String formatPaymentMethodForDisplay(
      Map<String, dynamic> paymentMethod) {
    final card = paymentMethod['card'];
    if (card != null) {
      final brand = card['brand']?.toString().toUpperCase() ?? 'CARD';
      final last4 = card['last4'] ?? '****';
      final currency = paymentMethod['currency'] ?? '';
      return '$brand ending in $last4 ($currency)';
    }
    return 'Payment Method';
  }

  static IconData getCardIcon(String? brand) {
    return CupertinoIcons.creditcard;
  }

  static Color getCardColor(String? brand) {
    switch (brand?.toLowerCase()) {
      case 'visa':
        return const Color(0xFF1A1F71);
      case 'mastercard':
        return const Color(0xFFEB001B);
      case 'amex':
        return const Color(0xFF006FCF);
      default:
        return Colors.blue;
    }
  }

  static List<String> getSupportedCurrencies() => publishableKeys.keys.toList();
  static bool isCurrencySupported(String currency) =>
      publishableKeys.containsKey(currency.toUpperCase());
  static String? getPublishableKey(String currency) =>
      publishableKeys[currency.toUpperCase()];

  static bool isValidPaymentMethodData(Map<String, dynamic>? data) {
    if (data == null) return false;
    return data.containsKey('id') &&
        data['id'] != null &&
        data['id'].toString().isNotEmpty;
  }

  static String getCurrencyFromPaymentMethod(Map<String, dynamic> data) {
    return data['currency']?.toString().toUpperCase() ?? 'USD';
  }

  static String formatAmount(double amount, String currency) {
    final symbols = {'MYR': 'RM', 'USD': '\$'};
    return '${symbols[currency.toUpperCase()] ?? currency}${amount.toStringAsFixed(2)}';
  }

  static int convertToCents(double amount) => (amount * 100).round();
  static double convertFromCents(int cents) => cents / 100.0;

  static String getErrorMessage(dynamic error) {
    if (error is StripeException) {
      switch (error.error.code) {
        case FailureCode.Canceled:
          return 'Payment was canceled by user';
        case FailureCode.Failed:
          return 'Payment failed. Please try again';
        case FailureCode.Timeout:
          return 'Payment timed out. Please try again';
        default:
          return error.error.localizedMessage ?? 'Payment failed';
      }
    } else if (error is Exception) {
      return error.toString().replaceFirst('Exception: ', '');
    } else {
      return error.toString();
    }
  }

  static void validateCurrency(String currency) {
    if (!isCurrencySupported(currency)) {
      throw Exception(
          'Unsupported currency: $currency. Supported: ${getSupportedCurrencies().join(', ')}');
    }
  }
}
