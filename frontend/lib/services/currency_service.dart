// lib/services/currency_service.dart - Complete version for 9 currencies
import 'dart:convert';
import 'package:fyptest1/config/api_constants.dart';
import 'package:http/http.dart' as http;
import 'package:fyptest1/data/currency.dart';

class CurrencyService {
  static const String baseUrl = ApiConstants.baseUrl;
  static const Map<String, String> headers = ApiConstants.defaultHeaders;
  // 9 supported currencies only
  static const List<String> _supportedCurrencies = [
    'MYR',
    'USD',
    'SGD',
    'JPY',
    'HKD',
    'THB',
    'AUD',
    'GBP',
    'CAD'
  ];

  // Get default currency for country - 9 currencies only
  static Future<String> getDefaultCurrencyForCountry(String country) async {
    try {
      print('🌍 Getting default currency for country: $country');

      final response = await http
          .get(
            Uri.parse(
                '$baseUrl/country/${Uri.encodeComponent(country)}/currency'),
            headers: headers,
          )
          .timeout(Duration(seconds: 10));

      print('🌍 Country currency response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success']) {
          final currency = data['default_currency'];

          // Validate that the returned currency is in our supported list
          if (_supportedCurrencies.contains(currency)) {
            print('✅ Default currency for $country: $currency');
            return currency;
          } else {
            print(
                '⚠️ Currency $currency not in supported list, falling back to local mapping');
            throw Exception('Currency not supported');
          }
        } else {
          throw Exception('Country currency API error: ${data['error']}');
        }
      } else {
        throw Exception('Country currency API failed: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Error getting country currency: $e');
      // Fallback to local mapping
      return CurrencyData.getDefaultCurrencyForCountry(country);
    }
  }

  static Future<List<Map<String, dynamic>>> getExchangeHistory(
      String from, String to) async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/history/$from/$to'))
          .timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return List<Map<String, dynamic>>.from(data['history']);
        }
      }
    } catch (e) {
      print("History Fetch Error: $e");
    }
    return []; // 无论如何都返回空列表而不是报错
  } // Calculate exchange amount between currencies - 9 currencies validation

  static Future<double> calculateExchangeAmount(
      double amount, String fromCurrency, String toCurrency) async {
    if (fromCurrency == toCurrency) return amount;

    // Validate currencies are supported
    if (!_supportedCurrencies.contains(fromCurrency.toUpperCase())) {
      throw Exception(
          'Unsupported from currency: $fromCurrency. Supported: ${_supportedCurrencies.join(', ')}');
    }

    if (!_supportedCurrencies.contains(toCurrency.toUpperCase())) {
      throw Exception(
          'Unsupported to currency: $toCurrency. Supported: ${_supportedCurrencies.join(', ')}');
    }

    try {
      print('💱 Converting $amount $fromCurrency to $toCurrency');

      final response = await http
          .post(
            Uri.parse('$baseUrl/convert'),
            headers: headers,
            body: json.encode({
              'amount': amount,
              'from_currency': fromCurrency,
              'to_currency': toCurrency,
            }),
          )
          .timeout(Duration(seconds: 15));

      print('💱 Conversion response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success']) {
          final result = data['converted_amount'].toDouble();
          print('✅ Conversion: $amount $fromCurrency = $result $toCurrency');
          return result;
        } else {
          throw Exception('Conversion API error: ${data['error']}');
        }
      } else {
        throw Exception('Conversion API failed: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Currency conversion failed: $e');
      throw Exception('Currency conversion failed: $e');
    }
  }

  // Get exchange rates for a base currency - 9 currencies only
  static Future<Map<String, double>> getExchangeRates(
      String baseCurrency) async {
    // Validate base currency is supported
    if (!_supportedCurrencies.contains(baseCurrency.toUpperCase())) {
      throw Exception(
          'Unsupported base currency: $baseCurrency. Supported: ${_supportedCurrencies.join(', ')}');
    }

    try {
      print('📊 Getting exchange rates for $baseCurrency');

      final response = await http
          .get(
            Uri.parse('$baseUrl/rates/$baseCurrency'),
            headers: headers,
          )
          .timeout(Duration(seconds: 15));

      print('📊 Exchange rates response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success']) {
          final rates = Map<String, double>.from(data['rates']
              .map((key, value) => MapEntry(key, value.toDouble())));
          print(
              '✅ Got ${rates.length} exchange rates for supported currencies');
          return rates;
        } else {
          throw Exception('Exchange rates API error: ${data['error']}');
        }
      } else {
        throw Exception('Exchange rates API failed: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Exchange rates failed: $e');
      throw Exception('Failed to get exchange rates: $e');
    }
  }

  // Calculate total balance in main currency - 9 currencies validation
  static Future<double> calculateTotalBalance({
    required List<Map<String, dynamic>> currencyAccounts,
    required String mainCurrency,
  }) async {
    // Validate main currency is supported
    if (!_supportedCurrencies.contains(mainCurrency.toUpperCase())) {
      throw Exception(
          'Unsupported main currency: $mainCurrency. Supported: ${_supportedCurrencies.join(', ')}');
    }

    try {
      print('💰 Calculating total balance in $mainCurrency');

      // Filter accounts to only include supported currencies
      final supportedAccounts = currencyAccounts.where((acc) {
        final currencyCode = acc['code'] ?? acc['currency_code'] ?? '';
        return _supportedCurrencies.contains(currencyCode.toUpperCase());
      }).toList();

      print(
          '💰 Processing ${supportedAccounts.length}/${currencyAccounts.length} supported currency accounts');

      // Convert currencyAccounts to the format expected by backend
      final accounts = supportedAccounts
          .map((acc) => {
                'currency_code': acc['code'] ?? acc['currency_code'],
                'balance':
                    double.tryParse(acc['amount']?.toString() ?? '0') ?? 0.0,
              })
          .toList();

      final response = await http
          .post(
            Uri.parse('$baseUrl/calculate-total-balance'),
            headers: headers,
            body: json.encode({
              'currency_accounts': accounts,
              'main_currency': mainCurrency,
            }),
          )
          .timeout(Duration(seconds: 20));

      print('💰 Total balance response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success']) {
          final total = data['total_balance'].toDouble();
          print('✅ Total balance: $total $mainCurrency');
          return total;
        } else {
          throw Exception('Total balance API error: ${data['error']}');
        }
      } else {
        throw Exception('Total balance API failed: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Total balance calculation failed: $e');
      throw Exception('Failed to calculate total balance: $e');
    }
  }

  // Get supported currencies from local data - 9 currencies only
  static Future<List<CurrencyInfo>> getSupportedCurrencies() async {
    try {
      print('💰 Getting 9 supported currencies from local data...');

      final currencies = CurrencyData.currencyData.entries.map((entry) {
        return CurrencyInfo(
          code: entry.key,
          name: entry.value['name']!,
          flagPath: entry.value['flag']!,
          exchangeRate: 1.0,
        );
      }).toList();

      print('✅ Got ${currencies.length} supported currencies');
      return currencies;
    } catch (e) {
      print('❌ Error getting supported currencies: $e');
      return [
        CurrencyInfo(
          code: 'USD',
          name: 'US Dollar',
          flagPath: 'assets/imagesF/UsFlag.png',
          exchangeRate: 1.0,
        ),
      ];
    }
  }

  // Helper methods
  static String getCurrencyDisplayName(String currencyCode) {
    return CurrencyData.getCurrencyName(currencyCode);
  }

  static String getCurrencyFlag(String currencyCode) {
    return CurrencyData.getCurrencyFlag(currencyCode);
  }

  static bool isCurrencySupported(String currencyCode) {
    return _supportedCurrencies.contains(currencyCode.toUpperCase());
  }

  // Get list of supported currency codes
  static List<String> getSupportedCurrencyCodes() {
    return List.from(_supportedCurrencies);
  }

  // Format currency with symbol - 9 currencies only
  static String formatCurrencyWithSymbol(double amount, String currencyCode) {
    final symbols = {
      'USD': '\$',
      'GBP': '£',
      'JPY': '¥',
      'MYR': 'RM',
      'SGD': 'S\$',
      'HKD': 'HK\$',
      'AUD': 'A\$',
      'CAD': 'C\$',
      'THB': '฿',
    };

    final symbol = symbols[currencyCode.toUpperCase()] ?? currencyCode;

    // Adjust decimal places based on currency
    int decimals = 2;
    if (['JPY'].contains(currencyCode.toUpperCase())) {
      decimals = 0;
    }

    return '$symbol${amount.toStringAsFixed(decimals)}';
  }
}

// Currency info class
class CurrencyInfo {
  final String code;
  final String name;
  final String flagPath;
  final double exchangeRate;

  CurrencyInfo({
    required this.code,
    required this.name,
    required this.flagPath,
    required this.exchangeRate,
  });
}
