import 'package:flutter/services.dart';

class CurrencyAmountFormatter {
  /// Formats a number string with thousand separators
  static String formatNumber(String value) {
    if (value.isEmpty) return '';
    
    // Remove any existing commas
    String cleanValue = value.replaceAll(',', '');
    
    // Handle decimal point at the end
    if (cleanValue.endsWith('.')) {
      String integerPart = cleanValue.substring(0, cleanValue.length - 1);
      if (integerPart.isNotEmpty && integerPart != '0') {
        String formatted = '';
        for (int i = 0; i < integerPart.length; i++) {
          if (i > 0 && (integerPart.length - i) % 3 == 0) {
            formatted += ',';
          }
          formatted += integerPart[i];
        }
        return '$formatted.';
      }
      return cleanValue;
    }
    
    // Check if there's a decimal point
    List<String> parts = cleanValue.split('.');
    String integerPart = parts[0];
    String decimalPart = parts.length > 1 ? parts[1] : '';
    
    // Format integer part with commas
    if (integerPart.isNotEmpty && integerPart != '0') {
      String formatted = '';
      for (int i = 0; i < integerPart.length; i++) {
        if (i > 0 && (integerPart.length - i) % 3 == 0) {
          formatted += ',';
        }
        formatted += integerPart[i];
      }
      return decimalPart.isEmpty ? formatted : '$formatted.$decimalPart';
    }
    
    return cleanValue;
  }

  /// Removes formatting for calculations
  static String removeFormatting(String value) {
    return value.replaceAll(',', '');
  }

  /// Formats currency amount to fixed decimal places
  static String formatCurrencyAmount(double amount, {int decimalPlaces = 2}) {
    return amount.toStringAsFixed(decimalPlaces);
  }

  /// Creates a text input formatter for currency amounts
  static List<TextInputFormatter> getCurrencyInputFormatters() {
    return [
      FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]')),
      TextInputFormatter.withFunction((oldValue, newValue) {
        // Remove commas to get raw value
        String rawText = newValue.text.replaceAll(',', '');
        
        // Validate format (numbers with optional decimal)
        if (rawText.isEmpty) {
          return newValue.copyWith(text: '');
        }
        
        // Allow only valid number format
        if (!RegExp(r'^\d*\.?\d{0,2}$').hasMatch(rawText)) {
          return oldValue;
        }
        
        // Format with thousand separators
        String formattedText = formatNumber(rawText);
        
        return newValue.copyWith(
          text: formattedText,
          selection: TextSelection.collapsed(offset: formattedText.length),
        );
      }),
    ];
  }
}