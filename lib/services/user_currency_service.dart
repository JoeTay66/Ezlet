// lib/services/user_currency_service.dart - FIXED VERSION
import 'dart:convert';
import 'package:fyptest1/config/api_constants.dart';
import 'package:http/http.dart' as http;
import 'package:fyptest1/data/currency.dart';

class UserCurrencyAccount {
  final String currencyCode;
  final double balance;
  final bool isDefault;
  final DateTime createdAt;
  final DateTime updatedAt;

  UserCurrencyAccount({
    required this.currencyCode,
    required this.balance,
    required this.isDefault,
    required this.createdAt,
    required this.updatedAt,
  });

  factory UserCurrencyAccount.fromJson(Map<String, dynamic> json) {
    return UserCurrencyAccount(
      currencyCode: json['currency_code'],
      balance: json['balance'].toDouble(),
      isDefault: json['is_default'] is bool
          ? json['is_default']
          : (json['is_default'] == 1 || json['is_default'] == true),
      createdAt: DateTime.parse(json['created_at']),
      updatedAt: DateTime.parse(json['updated_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'currency_code': currencyCode,
      'balance': balance,
      'is_default': isDefault,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}

class UserTransaction {
  final int id;
  final String currencyCode;
  final String transactionType;
  final double amount;
  final double balanceBefore;
  final double balanceAfter;
  final String? description;
  final DateTime createdAt;

  UserTransaction({
    required this.id,
    required this.currencyCode,
    required this.transactionType,
    required this.amount,
    required this.balanceBefore,
    required this.balanceAfter,
    this.description,
    required this.createdAt,
  });

  factory UserTransaction.fromJson(Map<String, dynamic> json) {
    return UserTransaction(
      id: json['id'],
      currencyCode: json['currency_code'],
      transactionType: json['transaction_type'],
      amount: json['amount'].toDouble(),
      balanceBefore: json['balance_before'].toDouble(),
      balanceAfter: json['balance_after'].toDouble(),
      description: json['description'],
      createdAt: DateTime.parse(json['created_at']),
    );
  }
}

class UserCurrencyService {
  static const String baseUrl = ApiConstants.baseUrl;
  static const Map<String, String> headers = ApiConstants.defaultHeaders;

  // Get all currency accounts for a user
  static Future<List<UserCurrencyAccount>> getUserCurrencies(int userId) async {
    try {
      print('🌐 API Call: GET /users/$userId/currencies');

      final response = await http.get(
        Uri.parse('$baseUrl/users/$userId/currencies'),
        headers: {'Content-Type': 'application/json'},
      );

      print('🌐 API Response Status: ${response.statusCode}');
      print('🌐 API Response Body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success']) {
          final accounts = data['data']['accounts'] as List;
          print('📊 Raw accounts from API: ${accounts.length}');

          final parsedAccounts = accounts.map((account) {
            print('📊 Parsing account: $account');
            return UserCurrencyAccount.fromJson(account);
          }).toList();

          print('📊 Parsed accounts: ${parsedAccounts.length}');
          for (var account in parsedAccounts) {
            print(
              '  📊 ${account.currencyCode}: ${account.balance} (default: ${account.isDefault})',
            );
          }

          return parsedAccounts;
        } else {
          throw Exception(data['error']);
        }
      } else {
        throw Exception(
          'Failed to get user currencies: ${response.statusCode}',
        );
      }
    } catch (e) {
      print('❌ Error getting user currencies: $e');
      throw Exception('Failed to get user currencies: $e');
    }
  }

  // 🔧 NEW: Check if user has a specific currency account
  static Future<bool> hasUserCurrency(int userId, String currencyCode) async {
    try {
      final accounts = await getUserCurrencies(userId);
      return accounts.any((account) => account.currencyCode == currencyCode);
    } catch (e) {
      print('❌ Error checking if user has currency: $e');
      return false;
    }
  }

  static Future<void> createCurrencyAccount({
    required int userId,
    required String currencyCode,
    double initialBalance = 0.0,
    bool isDefault = false,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/users/$userId/currencies'),
      headers: headers,
      body: json.encode({
        'currency_code': currencyCode,
        'initial_balance': initialBalance,
        'is_default': isDefault,
      }),
    );

    // 🌟 核心：必须包含 200，因为你的后端 Reactivation 返回的是 200
    if (response.statusCode == 200 || response.statusCode == 201) {
      return;
    } else {
      final errorData = json.decode(response.body);
      throw Exception(errorData['error'] ?? 'Failed to create account');
    }
  }

  // Update currency account balance
  static Future<UserCurrencyAccount> updateCurrencyAccount({
    required int userId,
    required String currencyCode,
    double? balance,
    bool? isDefault,
  }) async {
    try {
      final Map<String, dynamic> updateData = {};
      if (balance != null) updateData['balance'] = balance;
      if (isDefault != null) updateData['is_default'] = isDefault;

      print('🌐 API Call: PUT /users/$userId/currencies/$currencyCode');
      print('🌐 Request body: $updateData');

      final response = await http.put(
        Uri.parse('$baseUrl/users/$userId/currencies/$currencyCode'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(updateData),
      );

      print('🌐 API Response Status: ${response.statusCode}');
      print('🌐 API Response Body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success']) {
          return UserCurrencyAccount(
            currencyCode: data['data']['currency_code'],
            balance: data['data']['balance'].toDouble(),
            isDefault: data['data']['is_default'] is bool
                ? data['data']['is_default']
                : (data['data']['is_default'] == 1 ||
                    data['data']['is_default'] == true),
            createdAt: DateTime.now(),
            updatedAt: DateTime.parse(data['data']['updated_at']),
          );
        } else {
          throw Exception(data['error']);
        }
      } else {
        final errorData = json.decode(response.body);
        throw Exception(
          errorData['error'] ?? 'Failed to update currency account',
        );
      }
    } catch (e) {
      print('❌ Error updating currency account: $e');
      throw Exception('Failed to update currency account: $e');
    }
  }

  static Future<Map<String, dynamic>> addMoney({
    required int userId,
    required String currencyCode,
    required double amount,
    String transactionType = 'deposit',
    String? description,
  }) async {
    try {
      print('🌐 API Call: POST /users/$userId/currencies/$currencyCode/add');
      print(
          '🌐 Request body: {amount: $amount, transaction_type: $transactionType, description: $description}');

      // 🔧 IMPORTANT: Don't check if account exists here anymore
      // Let the backend handle account creation in the API route

      final response = await http.post(
        Uri.parse('$baseUrl/users/$userId/currencies/$currencyCode/add'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'amount': amount,
          'transaction_type': transactionType,
          'description': description,
        }),
      );

      print('🌐 API Response Status: ${response.statusCode}');
      print('🌐 API Response Body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success']) {
          return {
            'user_id': data['data']['user_id'] ?? 0,
            'currency_code': data['data']['currency_code'] ?? '',
            'amount_added': (data['data']['amount_added'] ?? 0).toDouble(),
            'balance_before': (data['data']['balance_before'] ?? 0).toDouble(),
            'balance_after': (data['data']['balance_after'] ?? 0).toDouble(),
            'transaction_type': data['data']['transaction_type'] ?? 'unknown',
            'account_created': data['data']['account_created'] ?? false,
          };
        } else {
          throw Exception(data['error']);
        }
      } else {
        final errorData = json.decode(response.body);
        throw Exception(errorData['error'] ?? 'Failed to add money');
      }
    } catch (e) {
      print('❌ Error adding money: $e');
      throw Exception('Failed to add money: $e');
    }
  }

  // Close/Delete currency account
  static Future<void> closeCurrencyAccount({
    required int userId,
    required String currencyCode,
  }) async {
    try {
      print('🌐 API Call: DELETE /users/$userId/currencies/$currencyCode');

      final response = await http.delete(
        Uri.parse('$baseUrl/users/$userId/currencies/$currencyCode'),
        headers: {'Content-Type': 'application/json'},
      );

      print('🌐 API Response Status: ${response.statusCode}');
      print('🌐 API Response Body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (!data['success']) {
          throw Exception(data['error']);
        }
      } else {
        final errorData = json.decode(response.body);
        throw Exception(
          errorData['error'] ?? 'Failed to close currency account',
        );
      }
    } catch (e) {
      print('❌ Error closing currency account: $e');
      throw Exception('Failed to close currency account: $e');
    }
  }

  // Get user transaction history
  static Future<List<UserTransaction>> getUserTransactions({
    required int userId,
    String? currencyCode,
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final queryParams = <String, String>{
        'limit': limit.toString(),
        'offset': offset.toString(),
      };
      if (currencyCode != null) {
        queryParams['currency_code'] = currencyCode;
      }

      final uri = Uri.parse(
        '$baseUrl/users/$userId/transactions',
      ).replace(queryParameters: queryParams);
      final response = await http.get(
        uri,
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success']) {
          final transactions = data['data']['transactions'] as List;
          return transactions
              .map((tx) => UserTransaction.fromJson(tx))
              .toList();
        } else {
          throw Exception(data['error']);
        }
      } else {
        throw Exception('Failed to get transactions: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Error getting transactions: $e');
      throw Exception('Failed to get transactions: $e');
    }
  }

  // Get user's total balance summary
  static Future<Map<String, dynamic>> getTotalBalance(int userId) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/users/$userId/total-balance'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success']) {
          return {
            'user_id': data['data']['user_id'],
            'base_currency': data['data']['base_currency'],
            'currency_balances': data['data']['currency_balances'],
            'total_accounts': data['data']['total_accounts'],
          };
        } else {
          throw Exception(data['error']);
        }
      } else {
        throw Exception('Failed to get total balance: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Error getting total balance: $e');
      throw Exception('Failed to get total balance: $e');
    }
  }

  // Convert currency accounts to the format used by your existing UI
  static List<Map<String, dynamic>> convertToUIFormat(
    List<UserCurrencyAccount> accounts,
  ) {
    final result = accounts.map((account) {
      final uiFormat = {
        'code': account.currencyCode,
        'amount': account.balance.toStringAsFixed(2),
        'flag': CurrencyData.getCurrencyFlag(account.currencyCode),
        'name': CurrencyData.getCurrencyName(account.currencyCode),
      };
      print(
        '🎨 Converting account to UI: ${account.currencyCode} -> $uiFormat',
      );
      return uiFormat;
    }).toList();

    print('🎨 Final UI format: ${result.length} items');
    return result;
  }

  // Helper method to get a specific user currency account
  static Future<UserCurrencyAccount?> getUserCurrency(
    int userId,
    String currencyCode,
  ) async {
    try {
      final accounts = await getUserCurrencies(userId);
      return accounts.firstWhere(
        (account) => account.currencyCode == currencyCode,
        orElse: () => throw Exception('Currency account not found'),
      );
    } catch (e) {
      print('❌ Error getting user currency $currencyCode: $e');
      return null;
    }
  }

  // Helper method to get user's default currency
  static Future<UserCurrencyAccount?> getUserDefaultCurrency(int userId) async {
    try {
      final accounts = await getUserCurrencies(userId);
      try {
        return accounts.firstWhere((account) => account.isDefault);
      } catch (e) {
        // If no default currency found, return the first account if any exists
        return accounts.isNotEmpty ? accounts.first : null;
      }
    } catch (e) {
      print('❌ Error getting user default currency: $e');
      return null;
    }
  }
}
