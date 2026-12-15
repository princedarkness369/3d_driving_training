typedef Json = Map<String, dynamic>;

class UserModel {
  const UserModel({required this.userId, required this.fullName, required this.email, required this.role});

  UserModel.fromJson(Json json)
      : userId = json['user_id'] as int,
        fullName = json['full_name'] as String,
        email = json['email'] as String,
        role = json['role'] as String;

  final int userId;
  final String fullName;
  final String email;
  final String role;

  bool get isInstructor => role == 'Instructor';

  Json toJson() => {'user_id': userId, 'full_name': fullName, 'email': email, 'role': role};
}

class RegistrationModel {
  const RegistrationModel({
    required this.fullName,
    required this.email,
    required this.password,
    required this.role,
    this.phone,
    this.licenseType,
    this.nationalId,
    this.licenseNumber,
    this.experienceYears,
    this.vehiclePlate,
    this.inviteCode,
  });

  final String fullName;
  final String email;
  final String password;
  final String role;
  final String? phone;
  final String? licenseType;
  final String? nationalId;
  final String? licenseNumber;
  final int? experienceYears;
  final String? vehiclePlate;
  final String? inviteCode;

  Json toJson() {
    final trainee = role == 'Trainee';
    return {
      'full_name': fullName,
      'email': email,
      'password': password,
      'role': role,
      'phone': ?phone,
      if (trainee) 'license_type': licenseType,
      if (trainee) 'national_id': ?nationalId,
      if (!trainee) 'license_number': licenseNumber,
      if (!trainee) 'experience_years': experienceYears ?? 0,
      if (!trainee) 'vehicle_plate': ?vehiclePlate,
      if (!trainee) 'invite_code': ?inviteCode,
    };
  }
}

class InstructorModel {
  InstructorModel.fromJson(Json json)
      : instructorId = json['instructor_id'] as int,
        fullName = json['full_name'] as String,
        experienceYears = json['experience_years'] as int?,
        vehiclePlate = json['vehicle_plate'] as String?;

  final int instructorId;
  final String fullName;
  final int? experienceYears;
  final String? vehiclePlate;
}
