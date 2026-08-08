// lib/models/user_registration_data.dart - Updated for new flow
class UserRegistrationData {
  String? email;
  String? phoneNumber;
  String? password;
  String? pin;
  String? username; // This will be the full name from user details
  String? country;
  DateTime? dateOfBirth;
  bool isEmailVerified;
  bool isPhoneVerified;
  
  UserRegistrationData({
    this.email,
    this.phoneNumber,
    this.password,
    this.pin,
    this.username,
    this.country,
    this.dateOfBirth,
    this.isEmailVerified = false,
    this.isPhoneVerified = false,
  });

  // Convert to JSON for API calls
  Map<String, dynamic> toJson() {
    return {
      'email': email,
      'phone_number': phoneNumber,
      'password': password,
      'pin': pin,
      'username': username, // Full name
      'country': country,
      'date_of_birth': dateOfBirth?.toIso8601String(),
      'email_verified': isEmailVerified,
      'phone_verified': isPhoneVerified,
    };
  }

  // Create from JSON
  factory UserRegistrationData.fromJson(Map<String, dynamic> json) {
    return UserRegistrationData(
      email: json['email'],
      phoneNumber: json['phone_number'],
      password: json['password'],
      pin: json['pin'],
      username: json['username'],
      country: json['country'],
      dateOfBirth: json['date_of_birth'] != null 
          ? DateTime.parse(json['date_of_birth'])
          : null,
      isEmailVerified: json['email_verified'] ?? false,
      isPhoneVerified: json['phone_verified'] ?? false,
    );
  }

  // Create a copy with updated fields
  UserRegistrationData copyWith({
    String? email,
    String? phoneNumber,
    String? password,
    String? pin,
    String? username,
    String? country,
    DateTime? dateOfBirth,
    bool? isEmailVerified,
    bool? isPhoneVerified,
  }) {
    return UserRegistrationData(
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      password: password ?? this.password,
      pin: pin ?? this.pin,
      username: username ?? this.username,
      country: country ?? this.country,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      isEmailVerified: isEmailVerified ?? this.isEmailVerified,
      isPhoneVerified: isPhoneVerified ?? this.isPhoneVerified,
    );
  }

  // Check if all required data is complete for account creation
  bool get isComplete {
    return email != null &&
           phoneNumber != null &&
           password != null &&
           pin != null &&
           username != null &&
           country != null &&
           dateOfBirth != null &&
           isEmailVerified &&
           isPhoneVerified;
  }

  // Check if basic registration data is complete (email + phone verified)
  bool get isBasicDataComplete {
    return email != null && isEmailVerified && phoneNumber != null && isPhoneVerified;
  }

  // Check if verification is complete
  bool get isVerificationComplete {
    return isEmailVerified && isPhoneVerified;
  }

  // Get primary contact method
  String? get primaryContact {
    if (isEmailVerified) return email;
    if (isPhoneVerified) return phoneNumber;
    return email ?? phoneNumber;
  }

  // Get formatted phone number for display
  String get displayPhoneNumber {
    if (phoneNumber == null) return '';
    // Remove the + for display if needed, or format as desired
    return phoneNumber!;
  }

  // Get progress percentage (0-100)
  int get progressPercentage {
    int completed = 0;
    int total = 7; // email, phone, password, pin, username, country, dob
    
    if (email != null && isEmailVerified) completed++;
    if (phoneNumber != null && isPhoneVerified) completed++;
    if (password != null) completed++;
    if (pin != null) completed++;
    if (username != null) completed++;
    if (country != null) completed++;
    if (dateOfBirth != null) completed++;
    
    return ((completed / total) * 100).round();
  }

  @override
  String toString() {
    return 'UserRegistrationData('
           'email: $email, '
           'phoneNumber: $phoneNumber, '
           'username: $username, '
           'country: $country, '
           'dateOfBirth: $dateOfBirth, '
           'isEmailVerified: $isEmailVerified, '
           'isPhoneVerified: $isPhoneVerified, '
           'hasPassword: ${password != null}, '
           'hasPIN: ${pin != null}'
           ')';
  }
}