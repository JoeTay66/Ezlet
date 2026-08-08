// lib/services/contacts_service.dart
import 'dart:convert';
import 'package:fyptest1/config/api_constants.dart';
import 'package:http/http.dart' as http;
import 'package:fyptest1/services/secure_storage_service.dart';

/// Thin wrapper around the /api/contacts endpoints.
class ContactsService {
  static const String _base = ApiConstants.baseUrl;
  static const Map<String, String> _headers = ApiConstants.defaultHeaders;

  // ── helpers ──────────────────────────────────────────────────────────────

  static Future<int?> _myId() async {
    final s = await SecureStorageService.getUserSession();
    return s?['userId'] as int?;
  }

  // ── read ─────────────────────────────────────────────────────────────────

  /// Returns all contacts sorted A-Z.
  static Future<List<Map<String, dynamic>>> getContacts() async {
    final uid = await _myId();
    if (uid == null) return [];
    final res = await http
        .get(Uri.parse('$_base/contacts/$uid'), headers: _headers)
        .timeout(const Duration(seconds: 10));
    if (res.statusCode == 200) {
      final data = json.decode(res.body);
      return List<Map<String, dynamic>>.from(data['contacts'] ?? []);
    }
    throw Exception('Failed to load contacts');
  }

  /// Returns recent transfer recipients (most recent first).
  static Future<List<Map<String, dynamic>>> getRecentRecipients({
    int limit = 8,
  }) async {
    final uid = await _myId();
    if (uid == null) return [];
    final res = await http
        .get(
          Uri.parse('$_base/contacts/$uid/recent?limit=$limit'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 10));
    if (res.statusCode == 200) {
      final data = json.decode(res.body);
      return List<Map<String, dynamic>>.from(data['recent'] ?? []);
    }
    return [];
  }

  // ── write ────────────────────────────────────────────────────────────────

  static Future<void> addContact(int contactId, {String? nickname}) async {
    final uid = await _myId();
    if (uid == null) throw Exception('Not logged in');
    final res = await http.post(
      Uri.parse('$_base/contacts/$uid/add'),
      headers: _headers,
      body: json.encode({
        'contactId': contactId,
        if (nickname != null && nickname.isNotEmpty) 'nickname': nickname,
      }),
    );
    if (res.statusCode != 200) {
      final body = json.decode(res.body);
      throw Exception(body['error'] ?? 'Failed to add contact');
    }
  }

  static Future<void> removeContact(int contactId) async {
    final uid = await _myId();
    if (uid == null) throw Exception('Not logged in');
    final res = await http.delete(
      Uri.parse('$_base/contacts/$uid/remove/$contactId'),
      headers: _headers,
    );
    if (res.statusCode != 200) {
      throw Exception('Failed to remove contact');
    }
  }

  static Future<void> updateNickname(int contactId, String nickname) async {
    final uid = await _myId();
    if (uid == null) throw Exception('Not logged in');
    await http.patch(
      Uri.parse('$_base/contacts/$uid/nickname/$contactId'),
      headers: _headers,
      body: json.encode({'nickname': nickname}),
    );
  }

  /// Returns {isContact, nickname} for a specific user.
  static Future<Map<String, dynamic>> checkIsContact(int contactId) async {
    final uid = await _myId();
    if (uid == null) return {'isContact': false, 'nickname': null};
    final res = await http.get(
      Uri.parse('$_base/contacts/$uid/check/$contactId'),
      headers: _headers,
    );
    if (res.statusCode == 200) return json.decode(res.body);
    return {'isContact': false, 'nickname': null};
  }

  // ── local helpers ─────────────────────────────────────────────────────────

  /// Given a list of all contacts and a query string, returns matches
  /// where username / nickname / phone / email starts-with or contains [q].
  static List<Map<String, dynamic>> filterContacts(
    List<Map<String, dynamic>> contacts,
    String q,
  ) {
    final query = q.trim().toLowerCase();
    if (query.isEmpty) return contacts;
    return contacts.where((c) {
      final username = (c['username'] as String? ?? '').toLowerCase();
      final nickname = (c['nickname'] as String? ?? '').toLowerCase();
      final email    = (c['email']    as String? ?? '').toLowerCase();
      final phone    = (c['phone_number'] as String? ?? '').toLowerCase();
      return username.contains(query) ||
          nickname.contains(query) ||
          email.contains(query) ||
          phone.contains(query);
    }).toList();
  }

  /// Group contacts by their first letter (for A-Z section list).
  static Map<String, List<Map<String, dynamic>>> groupAlphabetically(
    List<Map<String, dynamic>> contacts,
  ) {
    final Map<String, List<Map<String, dynamic>>> groups = {};
    for (final c in contacts) {
      final name = ((c['nickname'] as String?)?.isNotEmpty == true
              ? c['nickname']
              : c['username']) as String? ??
          '?';
      final letter = name[0].toUpperCase();
      final key = RegExp(r'[A-Z]').hasMatch(letter) ? letter : '#';
      groups.putIfAbsent(key, () => []).add(c);
    }
    final sorted = Map.fromEntries(
      groups.entries.toList()
        ..sort((a, b) {
          if (a.key == '#') return 1;
          if (b.key == '#') return -1;
          return a.key.compareTo(b.key);
        }),
    );
    return sorted;
  }
}