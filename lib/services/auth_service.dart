// lib/services/auth_service.dart
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum UserRole { superAdmin, masjidAdmin, qariah }

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  UserModel? _currentUser;
  UserModel? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  bool get isAdmin => _currentUser?.role == UserRole.masjidAdmin || 
                       _currentUser?.role == UserRole.superAdmin;

  // Get current user data from storage
  Future<UserModel?> getCurrentUserData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userData = prefs.getString('current_user');
      
      if (userData != null && userData.isNotEmpty) {
        // Parse stored user data
        final parts = userData.split('|');
        if (parts.length >= 4) {
          _currentUser = UserModel(
            uid: parts[0],
            email: parts[1],
            name: parts[2],
            phoneNumber: parts[3],
            role: parts.length > 4 && parts[4] == 'admin' 
                ? UserRole.masjidAdmin 
                : UserRole.qariah,
            masjidId: parts.length > 5 ? parts[5] : null,
            createdAt: DateTime.now(),
          );
          return _currentUser;
        }
      }
      return null;
    } catch (e) {
      debugPrint('Get current user error: $e');
      return null;
    }
  }

  Future<UserModel?> registerMasjidAdmin({
    required String email,
    required String password,
    required String name,
    required String phoneNumber,
    required String masjidId,
  }) async {
    try {
      _currentUser = UserModel(
        uid: DateTime.now().millisecondsSinceEpoch.toString(),
        email: email,
        name: name,
        phoneNumber: phoneNumber,
        role: UserRole.masjidAdmin,
        masjidId: masjidId,
        createdAt: DateTime.now(),
      );
      
      await _saveUserLocally(_currentUser!);
      return _currentUser;
    } catch (e) {
      debugPrint('Registration error: $e');
      return null;
    }
  }

  Future<UserModel?> registerQariah({
    required String email,
    required String password,
    required String name,
    required String phoneNumber,
    required String masjidCode,
  }) async {
    try {
      _currentUser = UserModel(
        uid: DateTime.now().millisecondsSinceEpoch.toString(),
        email: email,
        name: name,
        phoneNumber: phoneNumber,
        role: UserRole.qariah,
        masjidId: masjidCode,
        createdAt: DateTime.now(),
      );
      
      await _saveUserLocally(_currentUser!);
      return _currentUser;
    } catch (e) {
      debugPrint('Registration error: $e');
      return null;
    }
  }

  Future<UserModel?> login(String email, String password) async {
    try {
      _currentUser = UserModel(
        uid: DateTime.now().millisecondsSinceEpoch.toString(),
        email: email,
        name: 'User',
        phoneNumber: '',
        role: UserRole.qariah,
        createdAt: DateTime.now(),
      );
      
      await _saveUserLocally(_currentUser!);
      return _currentUser;
    } catch (e) {
      debugPrint('Login error: $e');
      return null;
    }
  }

  Future<void> logout() async {
    _currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('current_user');
  }

  Future<void> _saveUserLocally(UserModel user) async {
    final prefs = await SharedPreferences.getInstance();
    final userData = '${user.uid}|${user.email}|${user.name}|${user.phoneNumber}|'
        '${user.role == UserRole.masjidAdmin ? 'admin' : 'qariah'}|${user.masjidId ?? ''}';
    await prefs.setString('current_user', userData);
  }
}

class UserModel {
  final String uid;
  final String email;
  final String name;
  final String phoneNumber;
  final UserRole role;
  final String? masjidId;
  final DateTime createdAt;
  final bool isActive;

  UserModel({
    required this.uid,
    required this.email,
    required this.name,
    required this.phoneNumber,
    required this.role,
    this.masjidId,
    required this.createdAt,
    this.isActive = true,
  });

  bool get isAdmin => role == UserRole.masjidAdmin || role == UserRole.superAdmin;
  bool get canEditMasjid => isAdmin && masjidId != null;

  Map<String, dynamic> toJson() => {
    'uid': uid,
    'email': email,
    'name': name,
    'phoneNumber': phoneNumber,
    'role': role.toString().split('.').last,
    'masjidId': masjidId,
    'createdAt': createdAt.toIso8601String(),
    'isActive': isActive,
  };

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      uid: json['uid'],
      email: json['email'],
      name: json['name'],
      phoneNumber: json['phoneNumber'],
      role: UserRole.values.firstWhere(
        (r) => r.toString().split('.').last == json['role'],
        orElse: () => UserRole.qariah,
      ),
      masjidId: json['masjidId'],
      createdAt: DateTime.parse(json['createdAt']),
      isActive: json['isActive'] ?? true,
    );
  }
}