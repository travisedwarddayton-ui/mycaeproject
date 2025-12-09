import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

/// Service to manage user session persistence
class UserSessionService {
  static const String _keyUserData = 'user_session_data';
  static const String _keyIsLoggedIn = 'is_logged_in';

  /// Save user session after successful login
  /// ✅ CRITICAL FIX: Now includes google_profile for complete user data persistence
  static Future<void> saveUserSession({
    required String uid,
    required String email,
    required String name,
    Map<String, dynamic>? googleProfile,  // ← NEW: Optional google_profile parameter
  }) async {
    final prefs = await SharedPreferences.getInstance();
    
    final userData = {
      'uid': uid,
      'email': email,
      'name': name,
      'login_time': DateTime.now().toIso8601String(),
      'google_profile': googleProfile,  // ← NEW: Store complete profile
    };
    
    await prefs.setString(_keyUserData, jsonEncode(userData));
    await prefs.setBool(_keyIsLoggedIn, true);
    
    print('✅ User session saved: $email');
    if (googleProfile != null) {
      final populatedFields = googleProfile.entries.where((e) => e.value != null).length;
      print('   google_profile stored with $populatedFields populated fields');
    } else {
      print('   ⚠️ google_profile not available');
    }
  }

  /// Get current user session
  /// ✅ CRITICAL FIX: Now returns complete session data including google_profile
  static Future<Map<String, dynamic>?> getUserSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isLoggedIn = prefs.getBool(_keyIsLoggedIn) ?? false;
      
      if (!isLoggedIn) {
        return null;
      }
      
      final userDataString = prefs.getString(_keyUserData);
      if (userDataString == null) {
        return null;
      }
      
      final userData = jsonDecode(userDataString) as Map<String, dynamic>;
      
      // ✅ Return complete session data including google_profile
      return {
        'uid': userData['uid'] as String,
        'email': userData['email'] as String,
        'name': userData['name'] as String,
        'google_profile': userData['google_profile'] as Map<String, dynamic>?,  // ← NEW
        'login_time': userData['login_time'] as String?,
      };
    } catch (e) {
      print('❌ Error getting user session: $e');
      return null;
    }
  }

  /// Check if user is currently logged in
  static Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyIsLoggedIn) ?? false;
  }

  /// Clear user session (logout)
  static Future<void> clearUserSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyUserData);
    await prefs.setBool(_keyIsLoggedIn, false);
    print('✅ User session cleared');
  }

  /// Get user email if logged in
  static Future<String?> getUserEmail() async {
    final userData = await getUserSession();
    return userData?['email'];
  }
}
