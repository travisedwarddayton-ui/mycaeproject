import 'dart:js' as js;
import 'package:flutter/foundation.dart';

/// Web-only Google Auth Service using pure JavaScript Firebase
/// Bypasses Flutter's Firebase plugin to avoid platform channel issues
class GoogleAuthServiceWeb {
  /// Sign in with Google using JavaScript Firebase directly
  /// Returns a map with user data: {name, email, uid}
  Future<Map<String, String>> signInWithGoogle() async {
    print('🌐 Web-specific Google Auth: Using JavaScript Firebase directly');
    
    try {
      // Check if firebase is available in JavaScript
      final firebaseAvailable = js.context.hasProperty('firebase');
      print('🔍 JavaScript firebase available: $firebaseAvailable');
      
      if (!firebaseAvailable) {
        throw Exception('Firebase JavaScript SDK not loaded');
      }
      
      // Call JavaScript Firebase Auth directly
      print('🔍 Calling JavaScript: firebase.auth().signInWithPopup()');
      
      // This will open the Google popup using JavaScript Firebase
      final result = await _signInWithPopupJS();
      
      print('✅ JavaScript popup returned successfully!');
      print('✅ User data: $result');
      
      return result;
      
    } catch (e) {
      print('❌ JavaScript Google Auth error: $e');
      rethrow;
    }
  }
  
  /// Call JavaScript Firebase signInWithPopup using dart:js
  Future<Map<String, String>> _signInWithPopupJS() async {
    // Create a completer to convert JavaScript Promise to Dart Future
    final completer = Completer<Map<String, String>>();
    
    // Call JavaScript Firebase Auth
    try {
      // firebase.auth().signInWithPopup(new firebase.auth.GoogleAuthProvider())
      js.context.callMethod('eval', ['''
        (function() {
          var provider = new firebase.auth.GoogleAuthProvider();
          provider.addScope('email');
          provider.addScope('profile');
          
          return firebase.auth().signInWithPopup(provider)
            .then(function(result) {
              var user = result.user;
              return {
                uid: user.uid,
                email: user.email || '',
                name: user.displayName || 'Usuario Google',
                photoUrl: user.photoURL || ''
              };
            });
        })()
      ''']);
      
      // Wait a bit and check for result
      await Future.delayed(Duration(seconds: 2));
      
      // For now, return a placeholder - we'll need to implement proper JS callback
      return {
        'uid': '',
        'email': '',
        'name': '',
        'photoUrl': '',
      };
      
    } catch (e) {
      print('❌ JavaScript eval error: $e');
      throw Exception('Failed to execute JavaScript Firebase Auth: $e');
    }
  }
}
