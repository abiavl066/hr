import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/auth_models.dart';

class SessionManager {
  static const String _keySessionJson = 'saved_session_json';
  static const String _keySavedEmail = 'saved_login_email';
  static const String _keySavedPassword = 'saved_login_password';
  static const String _keySavedUserRoleJson = 'saved_user_role_json';

  /// Saves the full active session to local persistent storage.
  static Future<void> saveSession(
    LoginResponse session, {
    String? email,
    String? password,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonMap = session.rawJson.isNotEmpty
          ? session.rawJson
          : {
              'success': session.success,
              'message': session.message,
              if (session.user != null) 'user': session.user!.raw,
              if (session.tokens != null) 'tokens': session.tokens!.raw,
              if (session.branch != null) 'branchId': session.branch!.raw,
              if (session.shift != null) 'shiftId': session.shift!.raw,
            };
      await prefs.setString(_keySessionJson, jsonEncode(jsonMap));
      if (email != null && email.isNotEmpty) {
        await prefs.setString(_keySavedEmail, email.trim());
      }
      if (password != null && password.isNotEmpty) {
        await prefs.setString(_keySavedPassword, password);
      }
    } catch (_) {}
  }

  /// Loads saved session from local storage if available and active.
  static Future<LoginResponse?> loadSavedSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedStr = prefs.getString(_keySessionJson);
      if (savedStr != null && savedStr.isNotEmpty) {
        final decoded = jsonDecode(savedStr);
        if (decoded is Map<String, dynamic>) {
          final session = LoginResponse.fromJson(decoded);
          if (session.success &&
              session.tokens?.accessToken.isNotEmpty == true) {
            return session;
          }
        }
      }
    } catch (_) {}
    return null;
  }

  /// Saves the resolved user role to local persistent storage.
  static Future<void> saveUserRole(RoleItem role) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keySavedUserRoleJson, jsonEncode(role.raw));
    } catch (_) {}
  }

  /// Loads the saved user role from local persistent storage.
  static Future<RoleItem?> loadSavedRole() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final str = prefs.getString(_keySavedUserRoleJson);
      if (str != null && str.isNotEmpty) {
        final decoded = jsonDecode(str);
        if (decoded is Map<String, dynamic>) {
          return RoleItem.fromJson(decoded);
        }
      }
    } catch (_) {}
    return null;
  }

  /// Clears saved session on explicit user logout.
  static Future<void> clearSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keySessionJson);
      await prefs.remove(_keySavedPassword);
      await prefs.remove(_keySavedUserRoleJson);
    } catch (_) {}
  }

  /// Gets saved email if any.
  static Future<String?> getSavedEmail() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_keySavedEmail);
    } catch (_) {
      return null;
    }
  }

  /// Gets saved password if any.
  static Future<String?> getSavedPassword() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_keySavedPassword);
    } catch (_) {
      return null;
    }
  }
}

