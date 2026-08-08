import 'package:shared_preferences/shared_preferences.dart';

class PhoneCacheHelper {
  static const String _phoneNumberKey = 'cached_phone_number';
  static const String _countryCodeKey = 'cached_country_code';
  static const String _countryNameKey = 'cached_country_name';
  
  static Future<void> cachePhoneData({
    required String phoneNumber,
    required String countryCode,
    required String countryName,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_phoneNumberKey, phoneNumber);
    await prefs.setString(_countryCodeKey, countryCode);
    await prefs.setString(_countryNameKey, countryName);
  }
  
  static Future<String?> getCachedPhoneNumber() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_phoneNumberKey);
  }
  
  static Future<String?> getCachedCountryCode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_countryCodeKey);
  }
  
  static Future<String?> getCachedCountryName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_countryNameKey);
  }
  
  static Future<void> clearCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_phoneNumberKey);
    await prefs.remove(_countryCodeKey);
    await prefs.remove(_countryNameKey);
  }
  
  static Future<bool> hasCachedData() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_phoneNumberKey) != null;
  }
}