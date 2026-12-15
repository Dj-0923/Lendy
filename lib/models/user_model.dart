// lib/models/user_model.dart

import 'dart:typed_data';
import 'dart:convert';

/// Role of a user in the system.
/// Only Student and Faculty exist in this mobile app (no Admin role here —
/// account creation and approval decisions happen on a separate admin web
/// system).
enum UserRole { student, faculty }

extension UserRoleX on UserRole {
  String get label => this == UserRole.student ? 'Student' : 'Faculty';
}

/// Represents an approved user account shared by the mobile and admin apps.
class UserModel {
  final String id;
  String fullName; // editable via Account Info
  String firstName;
  String middleName;
  String lastName;
  String email; // editable via Account Info
  final UserRole role;
  final String idNumber;
  final String status;
  bool mustChangePassword;

  // Optional profile fields, editable via Account Info.
  // Shown as "N/A" elsewhere in the app when null.
  String? yearLevel;
  String? college;
  String? block;
  String? gender;
  Uint8List? profileImageBytes;

  UserModel({
    required this.id,
    required this.fullName,
    this.firstName = '',
    this.middleName = '',
    this.lastName = '',
    required this.email,
    required this.role,
    required this.idNumber,
    this.status = 'active',
    this.mustChangePassword = true,
    this.yearLevel,
    this.college,
    this.block,
    this.gender,
    this.profileImageBytes,
  });

  factory UserModel.fromMap({
    required String id,
    required Map<String, dynamic> data,
  }) {
    final fullName = data['name'] as String? ?? '';
    final splitName = _splitFullName(
      fullName,
      firstName: data['firstName'] as String?,
      middleName: data['middleName'] as String?,
      lastName: data['lastName'] as String?,
    );
    return UserModel(
      id: id,
      fullName: fullName,
      firstName: splitName.$1,
      middleName: splitName.$2,
      lastName: splitName.$3,
      email: data['email'] as String? ?? '',
      role: data['role'] == UserRole.faculty.name
          ? UserRole.faculty
          : UserRole.student,
      idNumber: data['idNumber'] as String? ?? '',
      status: data['status'] as String? ?? 'active',
      mustChangePassword: data['mustChangePassword'] as bool? ?? false,
      yearLevel: data['yearLevel'] as String?,
      college: data['college'] as String? ?? data['course'] as String?,
      block: data['block'] as String?,
      gender: data['gender'] as String?,
      profileImageBytes: _decodeProfileImage(data['profileImage']),
    );
  }

  static (String, String, String) _splitFullName(
    String fullName, {
    String? firstName,
    String? middleName,
    String? lastName,
  }) {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (firstName?.trim().isNotEmpty == true ||
        middleName?.trim().isNotEmpty == true ||
        lastName?.trim().isNotEmpty == true) {
      return (
        firstName?.trim() ?? '',
        middleName?.trim() ?? '',
        lastName?.trim() ?? '',
      );
    }
    if (parts.isEmpty) return ('', '', '');
    if (parts.length == 1) return (parts.first, '', '');
    if (parts.length == 2) return (parts.first, '', parts.last);
    return (
      parts.first,
      parts.sublist(1, parts.length - 1).join(' '),
      parts.last,
    );
  }

  static Uint8List? _decodeProfileImage(Object? value) {
    if (value is! String || !value.startsWith('data:image/')) return null;
    final separator = value.indexOf(',');
    if (separator < 0) {
      throw const FormatException('Invalid profile image data URI.');
    }
    return base64Decode(value.substring(separator + 1));
  }
}
