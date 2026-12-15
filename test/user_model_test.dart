import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lendy/models/user_model.dart';

void main() {
  test('loads profile photo and account details from Firestore data', () {
    final photoBytes = [1, 2, 3, 4];
    final user = UserModel.fromMap(
      id: 'user-1',
      data: {
        'name': 'Test User',
        'firstName': 'Test',
        'middleName': '',
        'lastName': 'User',
        'email': 'test@example.com',
        'role': 'student',
        'idNumber': '123',
        'gender': 'Female',
        'college': 'BSIT',
        'yearLevel': '3rd Year',
        'block': '7',
        'profileImage': 'data:image/jpeg;base64,${base64Encode(photoBytes)}',
      },
    );

    expect(user.fullName, 'Test User');
    expect(user.firstName, 'Test');
    expect(user.middleName, '');
    expect(user.lastName, 'User');
    expect(user.email, 'test@example.com');
    expect(user.gender, 'Female');
    expect(user.college, 'BSIT');
    expect(user.yearLevel, '3rd Year');
    expect(user.block, '7');
    expect(user.profileImageBytes, photoBytes);
  });

  test('splits legacy full names when saved name parts are missing', () {
    final user = UserModel.fromMap(
      id: 'legacy-user',
      data: {
        'name': 'Juan Maria Santos Cruz',
        'email': 'juan@example.com',
        'role': 'student',
        'idNumber': '456',
      },
    );

    expect(user.firstName, 'Juan');
    expect(user.middleName, 'Maria Santos');
    expect(user.lastName, 'Cruz');
  });
}
