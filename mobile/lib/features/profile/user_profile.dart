class UserProfile {
  UserProfile({
    required this.id,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.city,
    required this.phone,
    required this.identityStatus,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        id: json['id'] as String,
        email: json['email'] as String,
        firstName: json['first_name'] as String,
        lastName: json['last_name'] as String,
        city: json['city'] as String,
        phone: json['phone'] as String?,
        identityStatus: json['identity_status'] as String,
      );

  final String id;
  final String email;
  final String firstName;
  final String lastName;
  final String city;
  final String? phone;

  /// Une des valeurs backend : not_started | pending | verified | rejected.
  final String identityStatus;
}
