import 'dart:html' as html;
import 'dart:js' as js;
import 'dart:async';
import 'package:flutter/foundation.dart';

/// Web-specific Google Auth using JavaScript bridge
/// Bypasses Flutter's Firebase plugin to avoid platform channel issues
class GoogleAuthWebBridge {
  /// Sign in with Google using REDIRECT flow (more reliable)
  /// This will redirect to Google, then return to this page
  /// [stateData] Optional OAuth state parameter to preserve data during redirect
  Future<Map<String, String>> signInWithGoogle({String? stateData}) async {
    print('🌐 Using Google Auth Bridge with REDIRECT (pure JavaScript)');
    print('   Redirect is more reliable than popup');
    
    if (stateData != null) {
      print('📦 OAuth state parameter provided: ${stateData.length} bytes');
    }
    
    try {
      // Check if bridge is available
      final bridgeAvailable = js.context.hasProperty('googleAuthBridge');
      print('🔍 Google Auth Bridge available: $bridgeAvailable');
      
      if (!bridgeAvailable) {
        throw Exception('Google Auth Bridge not loaded. Please check index.html');
      }
      
      // Get the bridge object
      final bridge = js.context['googleAuthBridge'];
      
      // Check if isAvailable method returns true
      final isAvailable = bridge.callMethod('isAvailable');
      print('🔍 Firebase available in bridge: $isAvailable');
      
      if (!isAvailable) {
        throw Exception('Firebase not available in JavaScript');
      }
      
      print('🔍 Calling bridge.signIn() with redirect...');
      if (stateData != null) {
        print('   Passing OAuth state parameter (${stateData.length} bytes)');
      }
      print('   This will redirect to Google sign-in page');
      
      // Call the signIn method with optional state - it will trigger redirect
      final jsPromise = stateData != null 
          ? bridge.callMethod('signIn', [stateData])
          : bridge.callMethod('signIn');
      
      // Convert JavaScript Promise to Dart Future
      final completer = Completer<Map<String, String>>();
      
      // Handle promise resolution
      void successCallback(dynamic result) {
        print('✅ Redirect initiated!');
        print('   Page will redirect to Google now...');
        
        // For redirect, we get { redirecting: true }
        // The actual user data will be retrieved after redirect returns
        completer.complete({
          'uid': 'redirecting',
          'email': 'redirecting',
          'name': 'Redirecting to Google...',
          'photoUrl': '',
        });
      }
      
      // Handle promise rejection
      void errorCallback(dynamic error) {
        print('❌ JavaScript bridge returned error');
        print('❌ Error: $error');
        
        completer.completeError(Exception('Error al iniciar sesión: $error'));
      }
      
      // Attach callbacks to promise
      final promise = jsPromise as js.JsObject;
      promise.callMethod('then', [js.allowInterop(successCallback)]);
      promise.callMethod('catch', [js.allowInterop(errorCallback)]);
      
      // Wait for the promise to resolve
      return await completer.future;
      
    } catch (e) {
      print('❌ Google Auth Bridge error: $e');
      print('❌ Error type: ${e.runtimeType}');
      rethrow;
    }
  }
  
  /// Check for redirect result (call on app startup)
  Future<Map<String, String>?> checkRedirectResult() async {
    print('🔍 Checking for Google Auth redirect result...');
    
    try {
      if (!isAvailable()) {
        return null;
      }
      
      final bridge = js.context['googleAuthBridge'];
      final jsPromise = bridge.callMethod('getRedirectResult');
      
      final completer = Completer<Map<String, String>?>();
      
      void successCallback(dynamic result) {
        try {
          if (result == null) {
            print('ℹ️ No redirect result');
            completer.complete(null);
            return;
          }
          
          // Safely extract user data from JavaScript object
          final userData = <String, String>{};
          
          try {
            final jsObject = result as js.JsObject;
            
            // Safely extract each field with null checking
            try { userData['uid'] = jsObject['uid']?.toString() ?? ''; } catch (_) {}
            try { userData['email'] = jsObject['email']?.toString() ?? ''; } catch (_) {}
            try { userData['name'] = jsObject['name']?.toString() ?? ''; } catch (_) {}
            try { userData['photoUrl'] = jsObject['photoUrl']?.toString() ?? ''; } catch (_) {}
            
            // CRITICAL: Extract OAuth state if present
            try {
              if (jsObject['state'] != null && jsObject['state'] != js.context['null']) {
                final stateValue = jsObject['state']?.toString();
                if (stateValue != null && stateValue.isNotEmpty && stateValue != 'null') {
                  userData['state'] = stateValue;
                  print('✅ OAuth state extracted!');
                  print('   Length: ${stateValue.length} bytes');
                }
              }
            } catch (stateError) {
              print('⚠️ Could not extract state: $stateError');
            }
            
            print('✅ Redirect result found!');
            print('   Name: ${userData['name']}');
            print('   Email: ${userData['email']}');
            print('   Has state: ${userData.containsKey('state')}');
            
            completer.complete(userData);
          } catch (castError) {
            print('❌ Cast error: $castError');
            completer.complete(null);
          }
        } catch (e, stackTrace) {
          print('❌ Error in successCallback: $e');
          print('   Stack: $stackTrace');
          completer.complete(null);
        }
      }
      
      void errorCallback(dynamic error) {
        print('❌ Redirect result error: $error');
        completer.complete(null);
      }
      
      final promise = jsPromise as js.JsObject;
      promise.callMethod('then', [js.allowInterop(successCallback)]);
      promise.callMethod('catch', [js.allowInterop(errorCallback)]);
      
      return await completer.future;
      
    } catch (e) {
      print('❌ Check redirect result error: $e');
      return null;
    }
  }
  
  /// Get current signed-in user (fallback method)
  Future<Map<String, String>?> getCurrentUser() async {
    print('🔍 Getting current Firebase user...');
    
    try {
      if (!isAvailable()) {
        return null;
      }
      
      final bridge = js.context['googleAuthBridge'];
      final result = bridge.callMethod('getCurrentUser');
      
      if (result == null) {
        print('ℹ️ No current user');
        return null;
      }
      
      try {
        final jsObject = result as js.JsObject;
        final userData = {
          'uid': jsObject['uid'].toString(),
          'email': jsObject['email'].toString(),
          'name': jsObject['name'].toString(),
          'photoUrl': jsObject['photoUrl'].toString(),
        };
        
        print('✅ Current user found!');
        print('   Name: ${userData['name']}');
        print('   Email: ${userData['email']}');
        
        return userData;
      } catch (e) {
        print('❌ Error converting current user: $e');
        return null;
      }
      
    } catch (e) {
      print('❌ Get current user error: $e');
      return null;
    }
  }
  
  /// Check if bridge is available
  bool isAvailable() {
    return js.context.hasProperty('googleAuthBridge');
  }
}
