// lib/services/api_service.dart
import 'dart:convert';
import 'dart:io';
import 'package:fyptest1/config/api_constants.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import '../models/user_models.dart';

class ApiService {
  static const String baseUrl = ApiConstants.baseUrl;
  static const Map<String, String> headers = ApiConstants.defaultHeaders;

  // ── Health check ───────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> healthCheck() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/health'), headers: headers)
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) return json.decode(response.body);
      throw Exception('Health check failed: ${response.statusCode}');
    } catch (e) {
      throw Exception('Network error: $e');
    }
  }

  // ── Gmail login ────────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> loginWithEmail({
    required String email,
    required String password,
  }) async {
    try {
    
      final response = await http
          .post(
            Uri.parse('$baseUrl/login-email'),
            headers: headers,
            body: json.encode({
              'email': email.toLowerCase().trim(),
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 15));
      final responseBody = json.decode(response.body);
      if (response.statusCode == 200) return responseBody;
      if (response.statusCode == 401)
        throw Exception('Invalid email or password');
      if (response.statusCode == 404)
        throw Exception('No account found with this Gmail address');
      if (response.statusCode == 400)
        throw Exception(responseBody['error'] ?? 'Invalid request');
      throw Exception(responseBody['error'] ?? 'Login failed');
    } catch (e) {
      if (e.toString().contains('TimeoutException')) {
        throw Exception('Network timeout - please check your connection');
      } else if (e.toString().contains('SocketException')) {
        throw Exception('Cannot connect to server - please check your network');
      }
      rethrow;
    }
  }

  // ── Send verification email ────────────────────────────────────────────────
  static Future<Map<String, dynamic>> sendVerificationEmail({
    required String email,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/send-verification-email'),
        headers: headers,
        body: json.encode({'email': email}),
      );
      final responseBody = json.decode(response.body);
      if (response.statusCode == 200) return responseBody;
      throw Exception(
          responseBody['error'] ?? 'Failed to send verification email');
    } catch (e) {
      throw Exception('Network error: $e');
    }
  }

  // ── Check verification status ──────────────────────────────────────────────
  static Future<Map<String, dynamic>> checkVerificationStatus({
    required String email,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/check-verification-status'),
        headers: headers,
        body: json.encode({'email': email}),
      );
      final responseBody = json.decode(response.body);
      if (response.statusCode == 200) return responseBody;
      throw Exception(
          responseBody['error'] ?? 'Failed to check verification status');
    } catch (e) {
      throw Exception('Network error: $e');
    }
  }

  // ── Check phone availability ───────────────────────────────────────────────
  static Future<Map<String, dynamic>> checkPhoneAvailability({
    required String phoneNumber,
    required String email,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/check-phone-availability'),
        headers: headers,
        body: json.encode({'phone_number': phoneNumber, 'email': email}),
      );
      final responseBody = json.decode(response.body);
      if (response.statusCode == 200) {
        return {
          'available': responseBody['available'],
          'message': responseBody['message']
        };
      } else if (response.statusCode == 409) {
        return {
          'available': false,
          'message': responseBody['message'],
          'connected_email': responseBody['connected_email'],
          'conflict_type': 'phone_exists',
        };
      }
      throw Exception(
          responseBody['error'] ?? 'Failed to check phone availability');
    } catch (e) {
      throw Exception('Network error: $e');
    }
  }

  // ── Check user data availability ───────────────────────────────────────────
  static Future<Map<String, dynamic>> checkUserDataAvailability({
    String? email,
    String? phoneNumber,
    String? username,
  }) async {
    try {
      final Map<String, String> requestBody = {};
      if (email != null) requestBody['email'] = email;
      if (phoneNumber != null) requestBody['phone_number'] = phoneNumber;
      if (username != null) requestBody['username'] = username;

      final response = await http.post(
        Uri.parse('$baseUrl/check-user-data-availability'),
        headers: headers,
        body: json.encode(requestBody),
      );
      final responseBody = json.decode(response.body);
      if (response.statusCode == 200) return responseBody;
      throw Exception(
          responseBody['error'] ?? 'Failed to check user data availability');
    } catch (e) {
      throw Exception('Network error: $e');
    }
  }

  // ── Create user ────────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> createUser({
    required String username,
    required String email,
    required String phoneNumber,
    required String country,
    required String password,
    String? pin,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/users'),
        headers: headers,
        body: json.encode({
          'username': username,
          'email': email,
          'phone_number': phoneNumber,
          'country': country,
          'password': password,
          if (pin != null) 'pin': pin,
        }),
      );
      final responseBody = json.decode(response.body);
      if (response.statusCode == 201) return responseBody;
      throw Exception(responseBody['error'] ?? 'Failed to create user');
    } catch (e) {
      throw Exception('Network error: $e');
    }
  }

  // ── Username login ─────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> login({
    required String username,
    required String password,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/login'),
        headers: headers,
        body: json.encode({'username': username, 'password': password}),
      );
      final responseBody = json.decode(response.body);
      if (response.statusCode == 200) return responseBody;
      throw Exception(responseBody['error'] ?? 'Login failed');
    } catch (e) {
      throw Exception('Network error: $e');
    }
  }

  // ── Get all users ──────────────────────────────────────────────────────────
  static Future<List<User>> getUsers() async {
    try {
      final response =
          await http.get(Uri.parse('$baseUrl/users'), headers: headers);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final List<dynamic> usersJson = data['users'];
        return usersJson.map((j) => User.fromJson(j)).toList();
      }
      throw Exception('Failed to load users: ${response.statusCode}');
    } catch (e) {
      throw Exception('Network error: $e');
    }
  }

  // ── Get single user ────────────────────────────────────────────────────────
  static Future<User> getUser(int userId) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/users/$userId'),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return User.fromJson(data['user']);
      }
      throw Exception('Failed to load user: ${response.statusCode}');
    } catch (e) {
      throw Exception('Network error: $e');
    }
  }

  // ── Update user ────────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> updateUser({
    required int userId,
    String? username,
    String? email,
    String? phoneNumber,
    String? country,
    String? password,
  }) async {
    try {
      final Map<String, dynamic> updateData = {};
      if (username != null) updateData['username'] = username;
      if (email != null) updateData['email'] = email;
      if (phoneNumber != null) updateData['phone_number'] = phoneNumber;
      if (country != null) updateData['country'] = country;
      if (password != null) updateData['password'] = password;

      final response = await http.put(
        Uri.parse('$baseUrl/users/$userId'),
        headers: headers,
        body: json.encode(updateData),
      );
      final responseBody = json.decode(response.body);
      if (response.statusCode == 200) return responseBody;
      throw Exception(responseBody['error'] ?? 'Failed to update user');
    } catch (e) {
      throw Exception('Network error: $e');
    }
  }

  // ── Delete user ────────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> deleteUser(int userId) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/users/$userId'),
        headers: headers,
      );
      final responseBody = json.decode(response.body);
      if (response.statusCode == 200) return responseBody;
      throw Exception(responseBody['error'] ?? 'Failed to delete user');
    } catch (e) {
      throw Exception('Network error: $e');
    }
  }

  // ── Search users ───────────────────────────────────────────────────────────
  static Future<List<Map<String, dynamic>>> searchUsers(String query) async {
    try {
      final uri = Uri.parse('$baseUrl/search/users')
          .replace(queryParameters: {'q': query});
      final response = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final List<dynamic> users = data['data']['users'] ?? [];
        return users
            .map<Map<String, dynamic>>((u) => {
                  'id': u['id'],
                  'username': u['username'] ?? '',
                  'email': u['email'] ?? '',
                  'phone_number': u['phone_number'] ?? '',
                  'country': u['country'] ?? '',
                })
            .toList();
      } else {
        final err = json.decode(response.body);
        throw Exception(err['error'] ?? 'Search failed');
      }
    } catch (e) {
      throw Exception('Network error: $e');
    }
  }

  // ── Send money ─────────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> sendMoney({
    required int fromUserId,
    required int toUserId,
    required String sendCurrency,
    required String receiveCurrency,
    required double sendAmount,
    required double receiveAmount,
    required double exchangeRate,
    double feeAmount = 0,
    String? description, // custom note from user
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/transfers'),
            headers: headers,
            body: json.encode({
              'from_user_id': fromUserId,
              'to_user_id': toUserId,
              'send_currency': sendCurrency,
              'receive_currency': receiveCurrency,
              'send_amount': sendAmount,
              'receive_amount': receiveAmount,
              'exchange_rate': exchangeRate,
              'fee_amount': feeAmount,
              if (description != null && description.isNotEmpty)
                'description': description,
            }),
          )
          .timeout(const Duration(seconds: 15));
      final responseBody = json.decode(response.body);
      if (response.statusCode == 200) return responseBody;
      throw Exception(responseBody['error'] ?? 'Transfer failed');
    } catch (e) {
      throw Exception('Network error: $e');
    }
  }

  // ── Get user transactions ──────────────────────────────────────────────────
  static Future<List<Map<String, dynamic>>> getUserTransactions(
    int userId, {
    int limit = 100,
    int offset = 0,
    String? currencyCode,
  }) async {
    try {
      String url =
          '$baseUrl/users/$userId/transactions?limit=$limit&offset=$offset';
      if (currencyCode != null) url += '&currency_code=$currencyCode';
      final response = await http
          .get(Uri.parse(url), headers: headers)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final List<dynamic> txList = data['data']['transactions'] ?? [];
        return txList
            .map<Map<String, dynamic>>((tx) => {
                  'id': tx['id'],
                  'currency_code': tx['currency_code'],
                  'transaction_type': tx['transaction_type'],
                  'amount': (tx['amount'] as num).toDouble(),
                  'balance_before': (tx['balance_before'] as num).toDouble(),
                  'balance_after': (tx['balance_after'] as num).toDouble(),
                  'description': tx['description'] ?? '',
                  'created_at': tx['created_at'],
                  'fee_amount': tx['fee_amount'] != null
                      ? (tx['fee_amount'] as num).toDouble()
                      : null,
                  'reference_id': tx['reference_id'] ?? '',
                  'transfer_send_amount': tx['transfer_send_amount'] != null
                      ? (tx['transfer_send_amount'] as num).toDouble()
                      : null,
                  'exchange_rate': tx['exchange_rate'] != null
                      ? (tx['exchange_rate'] as num).toDouble()
                      : null,
                  'converted_amount': tx['converted_amount'] != null
                      ? (tx['converted_amount'] as num).toDouble()
                      : null,
                  'converted_currency': tx['converted_currency'],
                  'send_currency': tx['send_currency'],
                  'transfer_fee': tx['transfer_fee'] != null
                      ? (tx['transfer_fee'] as num).toDouble()
                      : null,
                })
            .toList();
      } else {
        throw Exception('Failed to load transactions: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Network error: $e');
    }
  }

  // ── Get user currency accounts ─────────────────────────────────────────────
  // Returns active wallets with balance > 0.
  // Response format: { success: true, data: { accounts: [...] } }
  static Future<List<Map<String, dynamic>>> getUserCurrencies(
      int userId) async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/users/$userId/currencies'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final body = json.decode(response.body);
        // Format: { success: true, data: { accounts: [...] } }
        final List<dynamic> list = body['data']?['accounts'] as List? ?? [];
        return list
            .map<Map<String, dynamic>>((e) => {
                  'currency_code': e['currency_code'],
                  'balance': (e['balance'] as num).toDouble(),
                  'is_active': e['is_active'],
                  'is_default': e['is_default'],
                })
            .toList();
      }
      throw Exception('Failed to load currencies: ${response.statusCode}');
    } catch (e) {
      throw Exception('Network error: $e');
    }
  }

  // ── SHARED WALLETS ─────────────────────────────────────────────────────────

  static Future<List<Map<String, dynamic>>> getSharedWallets(int userId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/shared-wallets/user/$userId'),
      headers: headers,
    );
    if (response.statusCode == 200) {
      return List<Map<String, dynamic>>.from(json.decode(response.body));
    }
    throw Exception('Failed to get shared wallets');
  }

  static Future<List<Map<String, dynamic>>> getSharedWalletInvitations(
      int userId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/shared-wallets/invitations/$userId'),
      headers: headers,
    );
    if (response.statusCode == 200) {
      return List<Map<String, dynamic>>.from(json.decode(response.body));
    }
    throw Exception('Failed to get invitations');
  }

  static Future<Map<String, dynamic>> getSharedWalletDetail(
      String walletId, int userId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/shared-wallets/$walletId?userId=$userId'),
      headers: headers,
    );
    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(json.decode(response.body));
    }
    throw Exception('Failed to get wallet detail');
  }

  static Future<void> createSharedWallet({
    required int userId,
    required String name,
    required String currencyCode,
    required List<int> invitedUserIds,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/shared-wallets'),
      headers: headers,
      body: json.encode({
        'userId': userId,
        'name': name,
        'currencyCode': currencyCode,
        'invitedUserIds': invitedUserIds,
      }),
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to create shared wallet');
    }
  }

  static Future<void> respondSharedWalletInvitation({
    required String walletId,
    required int userId,
    required String action,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/shared-wallets/$walletId/respond'),
      headers: headers,
      body: json.encode({'userId': userId, 'action': action}),
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to respond to invitation');
    }
  }

  static Future<void> topUpSharedWallet({
    required String walletId,
    required int userId,
    required double amount,
    required String source,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/shared-wallets/$walletId/topup'),
      headers: headers,
      body: json.encode({'userId': userId, 'amount': amount, 'source': source}),
    );
    if (response.statusCode != 200) {
      final body = json.decode(response.body);
      throw Exception(body['error'] ?? 'Top-up failed');
    }
  }

  static Future<void> addSharedWalletExpense({
    required String walletId,
    required int userId,
    required double amount,
    required String description,
    required String splitType,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/shared-wallets/$walletId/expense'),
      headers: headers,
      body: json.encode({
        'userId': userId,
        'amount': amount,
        'description': description,
        'splitType': splitType,
      }),
    );
    if (response.statusCode != 200) {
      final body = json.decode(response.body);
      throw Exception(body['error'] ?? 'Failed to record expense');
    }
  }

  static Future<void> inviteToSharedWallet({
    required String walletId,
    required int userId,
    required int invitedUserId,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/shared-wallets/$walletId/invite'),
      headers: headers,
      body: json.encode({'userId': userId, 'invitedUserId': invitedUserId}),
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to invite member');
    }
  }

  // ── CLOSE WALLET ───────────────────────────────────────────────────────────

  static Future<void> initiateWalletClose({
    required String walletId,
    required int userId,
    required String distributionMode,
    required Map<int, double> distribution,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/shared-wallets/$walletId/close-request'),
      headers: headers,
      body: json.encode({
        'userId': userId,
        'distributionMode': distributionMode,
        'distribution': distribution.map((k, v) => MapEntry(k.toString(), v)),
      }),
    );
    if (response.statusCode != 200) {
      final body = json.decode(response.body);
      throw Exception(body['error'] ?? 'Failed to initiate close');
    }
  }

  static Future<Map<String, dynamic>> getCloseRequest(
      String walletId, int userId) async {
    final response = await http.get(
      Uri.parse(
          '$baseUrl/shared-wallets/$walletId/close-request?userId=$userId'),
      headers: headers,
    );
    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(json.decode(response.body));
    }
    throw Exception('Failed to get close request');
  }

  static Future<Map<String, dynamic>> voteWalletClose({
    required String walletId,
    required int userId,
    required bool approve,
    String? rejectReason,
    String? rejectMode,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/shared-wallets/$walletId/close-vote'),
      headers: headers,
      body: json.encode({
        'userId': userId,
        'approve': approve,
        if (rejectReason != null && rejectReason.isNotEmpty)
          'rejectReason': rejectReason,
        if (rejectMode != null) 'rejectMode': rejectMode,
      }),
    );
    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(json.decode(response.body));
    }
    final body = json.decode(response.body);
    throw Exception(body['error'] ?? 'Failed to vote');
  }

  static Future<List<Map<String, dynamic>>> getRecentlyClosedWallets(
      int userId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/shared-wallets/user/$userId/recently-closed'),
      headers: headers,
    );
    if (response.statusCode == 200) {
      return List<Map<String, dynamic>>.from(json.decode(response.body));
    }
    throw Exception('Failed to get recently closed wallets');
  }

  static Future<List<Map<String, dynamic>>> getSmartRefundPreview({
    required String walletId,
    required int userId,
  }) async {
    final response = await http.get(
      Uri.parse(
          '$baseUrl/shared-wallets/$walletId/smart-refund?userId=$userId'),
      headers: headers,
    );
    if (response.statusCode == 200) {
      return List<Map<String, dynamic>>.from(json.decode(response.body));
    }
    throw Exception('Failed to get smart refund preview');
  }

  static Future<void> cancelWalletClose({
    required String walletId,
    required int userId,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/shared-wallets/$walletId/close-cancel'),
      headers: headers,
      body: json.encode({'userId': userId}),
    );
    if (response.statusCode != 200) {
      final body = json.decode(response.body);
      throw Exception(body['error'] ?? 'Failed to cancel close request');
    }
  }

  // ── SPLIT BILLS ────────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> scanReceipt(File imageFile) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/split-bills/scan-receipt'),
    );
    request.files.add(await http.MultipartFile.fromPath(
      'receipt',
      imageFile.path,
      contentType: MediaType('image', 'jpeg'),
    ));
    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);
    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(json.decode(response.body));
    }
    final body = json.decode(response.body);
    throw Exception(body['error'] ?? 'Failed to scan receipt');
  }

  static Future<Map<String, dynamic>> createSplitBill({
    required int userId,
    required String title,
    required String currencyCode,
    required List<Map<String, dynamic>> items,
    double serviceChargePct = 0,
    double taxPct = 0,
    List<int> invitedUserIds = const [],
    String? receiptImageUrl,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/split-bills'),
      headers: headers,
      body: json.encode({
        'userId': userId,
        'title': title,
        'currencyCode': currencyCode,
        'items': items,
        'serviceChargePct': serviceChargePct,
        'taxPct': taxPct,
        'invitedUserIds': invitedUserIds,
        if (receiptImageUrl != null) 'receiptImageUrl': receiptImageUrl,
      }),
    );
    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(json.decode(response.body));
    }
    final body = json.decode(response.body);
    throw Exception(body['error'] ?? 'Failed to create bill');
  }

  static Future<List<Map<String, dynamic>>> getSplitBills(int userId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/split-bills/user/$userId'),
      headers: headers,
    );
    if (response.statusCode == 200) {
      return List<Map<String, dynamic>>.from(json.decode(response.body));
    }
    throw Exception('Failed to get bills');
  }

  static Future<Map<String, dynamic>> getSplitBillDetail(
      String billId, int userId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/split-bills/$billId?userId=$userId'),
      headers: headers,
    );
    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(json.decode(response.body));
    }
    throw Exception('Failed to get bill detail');
  }

  static Future<Map<String, dynamic>> selectBillItems({
    required String billId,
    required int userId,
    required List<Map<String, dynamic>> selections,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/split-bills/$billId/select-items'),
      headers: headers,
      body: json.encode({'userId': userId, 'selections': selections}),
    );
    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(json.decode(response.body));
    }
    final body = json.decode(response.body);
    throw Exception(body['error'] ?? 'Failed to save selections');
  }

  static Future<Map<String, dynamic>> paySplitBill({
    required String billId,
    required int userId,
    String source = 'personal',
    String? walletId,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/split-bills/$billId/pay'),
      headers: headers,
      body: json.encode({
        'userId': userId,
        'source': source,
        if (walletId != null) 'walletId': walletId,
      }),
    );
    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(json.decode(response.body));
    }
    final body = json.decode(response.body);
    throw Exception(body['error'] ?? 'Failed to pay bill');
  }

  static Future<Map<String, dynamic>> getSplitBillPaymentOptions({
    required String billId,
    required int userId,
  }) async {
    final response = await http.get(
      Uri.parse('$baseUrl/split-bills/$billId/payment-options/$userId'),
      headers: headers,
    );
    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(json.decode(response.body));
    }
    throw Exception('Failed to get payment options');
  }

  static Future<void> inviteToSplitBill({
    required String billId,
    required int userId,
    required int invitedUserId,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/split-bills/$billId/invite'),
      headers: headers,
      body: json.encode({'userId': userId, 'invitedUserId': invitedUserId}),
    );
    if (response.statusCode != 200) {
      final body = json.decode(response.body);
      throw Exception(body['error'] ?? 'Failed to invite user');
    }
  }

  static Future<Map<String, dynamic>> cancelSplitBill({
    required String billId,
    required int userId,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/split-bills/$billId/cancel'),
      headers: headers,
      body: json.encode({'userId': userId}),
    );
    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(json.decode(response.body));
    }
    final body = json.decode(response.body);
    throw Exception(body['error'] ?? 'Failed to cancel bill');
  }

  // ── Convert currency ───────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> convertCurrency({
    required int userId,
    required String fromCurrency,
    required String toCurrency,
    required double fromAmount,
    required double toAmount,
    required double feeAmount,
    required double exchangeRate,
    required double feeRate,
  }) async {
    final uri = Uri.parse('$baseUrl/conversions');
    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'from_user_id': userId,
        'from_currency': fromCurrency,
        'to_currency': toCurrency,
        'from_amount': fromAmount,
        'to_amount': toAmount,
        'fee_amount': feeAmount,
        'exchange_rate': exchangeRate,
        'fee_rate': feeRate,
      }),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return data as Map<String, dynamic>;
    } else {
      throw Exception(data['error'] ?? 'Conversion failed');
    }
  }

  // ── QR Code ────────────────────────────────────────────────────────────────

  /// Generate a short-lived pay token (30s TTL).
  static Future<String> generatePayToken({required int userId}) async {
    final response = await http.post(
      Uri.parse('$baseUrl/qr/pay-token'),
      headers: headers,
      body: json.encode({'userId': userId}),
    );
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return data['token'] as String;
    }
    throw Exception('Failed to generate pay token');
  }

  /// Validate a pay token scanned from someone's Pay QR.
  static Future<int> validatePayToken({required String token}) async {
    final response = await http.post(
      Uri.parse('$baseUrl/qr/validate-token'),
      headers: headers,
      body: json.encode({'token': token}),
    );
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      if (data['valid'] == true) return data['userId'] as int;
      throw Exception(data['error'] ?? 'Invalid token');
    }
    throw Exception('Failed to validate token');
  }

  // ── Shared Wallet Payment Limits ───────────────────────────────────────────

  static Future<Map<String, dynamic>> getSharedWalletLimits(
      String walletId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/shared-wallets/$walletId/limits'),
      headers: headers,
    );
    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(json.decode(response.body));
    }
    final body = json.decode(response.body);
    throw Exception(body['error'] ?? 'Failed to get wallet limits');
  }

  static Future<void> updateSharedWalletLimits({
    required String walletId,
    required int userId,
    required double perPaymentLimit,
    required double dailyPaymentLimit,
  }) async {
    final response = await http.put(
      Uri.parse('$baseUrl/shared-wallets/$walletId/limits'),
      headers: headers,
      body: json.encode({
        'userId': userId,
        'per_payment_limit': perPaymentLimit,
        'daily_payment_limit': dailyPaymentLimit,
      }),
    );
    if (response.statusCode != 200) {
      final body = json.decode(response.body);
      throw Exception(body['error'] ?? 'Failed to update wallet limits');
    }
  }

  static Future<List<Map<String, dynamic>>> getSharedWalletAllTransactions(
      String walletId, int userId) async {
    final response = await http.get(
      Uri.parse(
          '$baseUrl/shared-wallets/$walletId/all-transactions?userId=$userId'),
      headers: headers,
    );
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return List<Map<String, dynamic>>.from(data['transactions'] ?? []);
    }
    throw Exception('Failed to get transactions');
  }

// ── Shared Wallet Notifications ────────────────────────────────────────────

  static Future<void> notifyWalletMembers({
    required String walletId,
    required String senderUserId,
    required String type,
    required double amount,
    required String currency,
    required String walletName,
    String? merchantName,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/shared-wallets/$walletId/notify-members'),
        headers: headers,
        body: json.encode({
          'senderUserId': senderUserId,
          'type': type,
          'amount': amount,
          'currency': currency,
          'walletName': walletName,
          if (merchantName != null) 'merchantName': merchantName,
        }),
      );
      // Non-critical — log but don't throw
      if (response.statusCode != 200) {
        // ignore: avoid_print
        print('notifyWalletMembers failed: ${response.body}');
      }
    } catch (e) {
      // ignore: avoid_print
      print('notifyWalletMembers error: $e');
    }
  }

  static Future<List<Map<String, dynamic>>> getWalletNotifications(
      String userId) async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/shared-wallets/notifications/$userId'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(json.decode(response.body));
      }
      return [];
    } catch (e) {
      return []; // Non-critical, return empty on failure
    }
  }

  static Future<void> markWalletNotificationsRead({
    required String userId,
    String? walletId,
  }) async {
    try {
      await http.put(
        Uri.parse('$baseUrl/shared-wallets/notifications/$userId/read'),
        headers: headers,
        body: json.encode({
          if (walletId != null) 'walletId': walletId,
        }),
      );
    } catch (_) {} // Non-critical, silently ignore
  }

// ── User (transfer) Notifications ─────────────────────────────────────────

  static Future<List<Map<String, dynamic>>> getUserNotifications(
      String userId) async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/users/$userId/notifications'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return List<Map<String, dynamic>>.from(data['notifications'] ?? []);
      }
      return [];
    } catch (e) {
      return []; // Non-critical
    }
  }

  static Future<void> markUserNotificationsRead(String userId) async {
    try {
      await http.put(
        Uri.parse('$baseUrl/users/$userId/notifications/read'),
        headers: headers,
      );
    } catch (_) {} // Non-critical
  }

  // ── Transfer & Payment Limits ──────────────────────────────────────────────
  static Future<List<Map<String, dynamic>>> getTransferLimits(
      int userId) async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/users/$userId/limits'), headers: headers)
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
        throw Exception(data['error'] ?? 'Failed to get limits');
      }
      throw Exception('Server error: ${response.statusCode}');
    } catch (e) {
      throw Exception('Network error: $e');
    }
  }

  static Future<void> updateTransferLimits({
    required int userId,
    required String currency,
    required double perPaymentLimit,
    required double dailyPaymentLimit,
    required double perTransferLimit,
    required double dailyTransferLimit,
  }) async {
    try {
      final response = await http
          .put(
            Uri.parse('$baseUrl/users/$userId/limits/$currency'),
            headers: headers,
            body: json.encode({
              'per_payment_limit': perPaymentLimit,
              'daily_payment_limit': dailyPaymentLimit,
              'per_transfer_limit': perTransferLimit,
              'daily_transfer_limit': dailyTransferLimit,
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] != true) {
          throw Exception(data['error'] ?? 'Failed to update limits');
        }
        return;
      }
      throw Exception('Server error: ${response.statusCode}');
    } catch (e) {
      throw Exception('Network error: $e');
    }
  }

  static Future<void> recordPersonalExpense({
    required int userId,
    required String currencyCode,
    required double amount,
    required String description,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/users/$userId/expense'),
            headers: headers,
            body: json.encode({
              'currency_code': currencyCode,
              'amount': amount,
              'description': description,
            }),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        final body = json.decode(response.body);
        throw Exception(body['error'] ?? 'Payment failed');
      }
    } catch (e) {
      throw Exception('Network error: $e');
    }
  }
}
