// lib/data/currency.dart - Updated with 9 supported currencies only
import 'package:fyptest1/services/currency_service.dart';

class CurrencyData {
  // Combined currency data with both name and flag - 9 currencies only
  static const Map<String, Map<String, String>> currencyData = {
    'MYR': {'name': 'Malaysian Ringgit', 'flag': 'assets/imagesF/MsiaFlag.jpg'},
    'USD': {'name': 'US Dollar', 'flag': 'assets/imagesF/UsFlag.png'},
    'SGD': {'name': 'Singapore Dollar', 'flag': 'assets/imagesF/SgFlag.jpg'},
    'JPY': {'name': 'Japanese Yen', 'flag': 'assets/imagesF/JapanFlag.jpg'},
    'HKD': {'name': 'Hong Kong Dollar', 'flag': 'assets/imagesF/HKFlag.jpg'},
    'THB': {'name': 'Thai Baht', 'flag': 'assets/imagesF/ThdFlag.webp'},
    'AUD': {'name': 'Australian Dollar', 'flag': 'assets/imagesF/AustraliaFlag.jpg'},
    'GBP': {'name': 'British Pound', 'flag': 'assets/imagesF/UKFlag.jpg'},
    'CAD': {'name': 'Canadian Dollar', 'flag': 'assets/imagesF/CanadaFlag.jpg'},
  };

  // Country to currency mapping - 9 currencies only
  static const Map<String, String> countryToCurrency = {
    'Malaysia': 'MYR',
    'United States': 'USD',
    'USA': 'USD',
    'Singapore': 'SGD',
    'Japan': 'JPY',
    'Hong Kong': 'HKD',
    'Thailand': 'THB',
    'Australia': 'AUD',
    'United Kingdom': 'GBP',
    'UK': 'GBP',
    'Canada': 'CAD',
  };

  // Sample historical data for chart (keep for UI demonstration)
  static const List<Map<String, dynamic>> sampleChartData = [
    {'date': 'Jun 12', 'rate': 3850.0},
    {'date': 'Jun 15', 'rate': 3820.0},
    {'date': 'Jun 18', 'rate': 3840.0},
    {'date': 'Jun 21', 'rate': 3870.0},
    {'date': 'Jun 24', 'rate': 3890.0},
    {'date': 'Jun 27', 'rate': 3920.0},
    {'date': 'Jun 30', 'rate': 3880.0},
    {'date': 'Jul 3', 'rate': 3850.0},
    {'date': 'Jul 6', 'rate': 3830.0},
    {'date': 'Jul 9', 'rate': 3810.0},
    {'date': 'Today', 'rate': 3811.88},
  ];

  // Get default currency for a country
  static String getDefaultCurrencyForCountry(String country) {
    // Clean and normalize country name
    final normalizedCountry = country.trim();
    
    // Try exact match first
    if (countryToCurrency.containsKey(normalizedCountry)) {
      return countryToCurrency[normalizedCountry]!;
    }
    
    // Try case-insensitive match
    for (var entry in countryToCurrency.entries) {
      if (entry.key.toLowerCase() == normalizedCountry.toLowerCase()) {
        return entry.value;
      }
    }
    
    // Fallback to USD
    return 'USD';
  }

  // Get all countries that have supported currencies
  static List<String> getSupportedCountries() {
    return countryToCurrency.keys.toList()..sort();
  }

  // Check if country has supported currency
  static bool isCountrySupported(String country) {
    return countryToCurrency.containsKey(country) ||
           countryToCurrency.keys.any((key) => 
               key.toLowerCase() == country.toLowerCase());
  }

  // Helper method to get currency name
  static String getCurrencyName(String currencyCode) {
    return currencyData[currencyCode]?['name'] ?? currencyCode;
  }

  // Helper method to get currency flag
  static String getCurrencyFlag(String currencyCode) {
    // Get from currencyData
    final flagPath = currencyData[currencyCode]?['flag'];
    if (flagPath != null) {
      return flagPath;
    }
    
    // Fallback to default flag
    return 'assets/imagesF/MsiaFlag.jpg'; // Default fallback
  }

  // Use CurrencyService for real-time calculation
  static Future<double> calculateExchangeAmount(double amount, String fromCurrency, String toCurrency) async {
    try {
      // Use API service for real-time calculation
      return await CurrencyService.calculateExchangeAmount(amount, fromCurrency, toCurrency);
    } catch (e) {
      print('Failed to calculate exchange amount via API: $e');
      // Return original amount as fallback
      return amount;
    }
  }

  // Use CurrencyService for real-time rates
  static Future<double> calculateExchangeRate(String fromCurrency, String toCurrency) async {
    if (fromCurrency == toCurrency) return 1.0;
    
    try {
      // Calculate rate using 1 unit of from currency
      return await calculateExchangeAmount(1.0, fromCurrency, toCurrency);
    } catch (e) {
      print('Failed to calculate exchange rate: $e');
      return 1.0; // Fallback
    }
  }

  // Get all supported currency codes - 9 currencies only
  static List<String> getSupportedCurrencies() {
    return currencyData.keys.toList();
  }

  // Get formatted currency display (e.g., "USD - US Dollar")
  static String getFormattedCurrencyDisplay(String currencyCode) {
    String name = getCurrencyName(currencyCode);
    return '$currencyCode - $name';
  }

  // Check if currency is supported - 9 currencies only
  static bool isCurrencySupported(String currencyCode) {
    return currencyData.containsKey(currencyCode);
  }

  // Create currency map helper
  static Map<String, dynamic> createCurrencyMap(String currencyCode, String amount) {
    return {
      'code': currencyCode,
      'amount': amount,
      'flag': getCurrencyFlag(currencyCode),
      'name': getCurrencyName(currencyCode),
    };
  }

  // Create default currency for user based on country
  static Map<String, dynamic> createDefaultCurrencyForCountry(String country) {
    final defaultCurrency = getDefaultCurrencyForCountry(country);
    return createCurrencyMap(defaultCurrency, '0.00');
  }

  // Validate if currency code is in our supported list
  static bool isInSupportedList(String currencyCode) {
    return isCurrencySupported(currencyCode);
  }
}