// lib/models/user_models.dart

// ── User model ────────────────────────────────────────────────────────────────
class User {
  final int id;
  final String username;
  final String email;
  final String phoneNumber;
  final String country;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool isActive;
  final bool emailVerified;
  final bool isVerified; // ← account face verification status

  User({
    required this.id,
    required this.username,
    required this.email,
    required this.phoneNumber,
    required this.country,
    this.createdAt,
    this.updatedAt,
    required this.isActive,
    required this.emailVerified,
    this.isVerified = false,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'],
      username: json['username'],
      email: json['email'],
      phoneNumber: json['phone_number'],
      country: json['country'],
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'])
          : null,
      isActive: _convertToBool(json['is_active']),
      emailVerified: _convertToBool(json['email_verified']),
      isVerified: _convertToBool(json['is_verified']), // ← from API
    );
  }

  static bool _convertToBool(dynamic value) {
    if (value == null) return false;
    if (value is bool) return value;
    if (value is int) return value != 0;
    if (value is String) {
      return value.toLowerCase() == 'true' || value == '1';
    }
    return false;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'username': username,
      'email': email,
      'phone_number': phoneNumber,
      'country': country,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
      'is_active': isActive,
      'email_verified': emailVerified,
      'is_verified': isVerified,
    };
  }

  @override
  String toString() {
    return 'User{id: $id, username: $username, email: $email, '
        'phoneNumber: $phoneNumber, country: $country, '
        'isActive: $isActive, emailVerified: $emailVerified, '
        'isVerified: $isVerified}';
  }
}

// ── UserSession model ─────────────────────────────────────────────────────────
class UserSession {
  final int userId;
  final String username;
  final String email;
  final String? securityToken;
  final DateTime? lastLogin;

  UserSession({
    required this.userId,
    required this.username,
    required this.email,
    this.securityToken,
    this.lastLogin,
  });

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'username': username,
      'email': email,
      'securityToken': securityToken,
      'lastLogin': lastLogin?.toIso8601String(),
    };
  }

  factory UserSession.fromJson(Map<String, dynamic> json) {
    return UserSession(
      userId: json['userId'],
      username: json['username'],
      email: json['email'],
      securityToken: json['securityToken'],
      lastLogin: json['lastLogin'] != null
          ? DateTime.parse(json['lastLogin'])
          : null,
    );
  }

  @override
  String toString() {
    return 'UserSession(userId: $userId, username: $username, '
        'email: $email, lastLogin: $lastLogin)';
  }
}

// ── LoginResult model ─────────────────────────────────────────────────────────
class LoginResult {
  final bool success;
  final User? user;
  final String message;

  LoginResult({
    required this.success,
    this.user,
    required this.message,
  });

  @override
  String toString() {
    return 'LoginResult{success: $success, user: $user, message: $message}';
  }
}