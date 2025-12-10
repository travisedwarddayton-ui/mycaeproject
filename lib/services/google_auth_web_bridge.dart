import 'dart:html' as html;
import 'dart:js' as js;
import 'dart:async';
import 'package:flutter/foundation.dart';

/// Web-specific Google Auth using JavaScript bridge
/// Uses POPUP-based authentication (no redirect, no page reload)
class GoogleAuthWebBridge {
  /// Sign in with Google using REDIRECT flow
  /// Redirects to Google, page reloads, data preserved in sessionStorage
  /// [stateData] CRITICAL - JSON string with vehicleData and caeResults
  Future<Map<String, String>> signInWithGoogle({String? stateData}) async {
    print('🌐 Using Google Auth Bridge with REDIRECT (pure JavaScript)');
    print('   ✅ Redirect to Google, user signs in, redirect back');
    print('   ✅ Data preserved in sessionStorage during redirect');
    
    if (stateData != null) {
      print('📦 Passing state data to JavaScript bridge');
      print('   Data length: ${stateData.length} bytes');
      print('   This will be saved to sessionStorage BEFORE redirect');
    } else {
      print('⚠️ WARNING: No stateData provided - vehicleData/caeResults will be LOST!');
    }
    
    try {
      // ═══════════════════════════════════════════════════════════════
      // CRITICAL VALIDATION: Check if Google Auth Bridge is loaded
      // ═══════════════════════════════════════════════════════════════
      print('\n🔍 VALIDATING Google Auth Bridge availability...');
      
      // Step 1: Check if window.googleAuthBridge exists
      final bridgeAvailable = js.context.hasProperty('googleAuthBridge');
      print('   Step 1: window.googleAuthBridge exists: $bridgeAvailable');
      
      if (!bridgeAvailable) {
        print('❌ CRITICAL ERROR: Google Auth Bridge NOT loaded!');
        print('   Possible causes:');
        print('   1. google_auth_bridge.js not in web/ folder');
        print('   2. Script not loaded in index.html');
        print('   3. Script loaded but has JavaScript errors');
        print('   4. Script loaded after Flutter tries to use it');
        throw Exception('Google Auth Bridge not loaded. Check console for JavaScript errors.');
      }
      
      // Step 2: Get the bridge object
      final bridge = js.context['googleAuthBridge'];
      print('   Step 2: Retrieved bridge object: ${bridge != null}');
      
      // Step 3: Check if Firebase SDK is available
      final isAvailable = bridge.callMethod('isAvailable');
      print('   Step 3: Firebase SDK available in bridge: $isAvailable');
      
      if (!isAvailable) {
        print('❌ CRITICAL ERROR: Firebase SDK not available!');
        print('   Possible causes:');
        print('   1. Firebase scripts not loaded in index.html');
        print('   2. Firebase loaded after google_auth_bridge.js');
        print('   3. firebase-auth-compat.js missing');
        throw Exception('Firebase not available. Check index.html script loading order.');
      }
      
      print('✅ Validation complete - Bridge and Firebase ready');
      print('═══════════════════════════════════════════════════════════════\n');
      
      print('🔍 Calling bridge.signIn() with data backup...');
      print('   ✅ This will save data to sessionStorage');
      print('   ✅ Then redirect to Google (page will reload)');
      print('   ✅ Data will be recovered after redirect');
      
      // 🔧 CRITICAL FIX: Pass stateData to JavaScript to save BEFORE redirect
      final jsPromise = bridge.callMethod('signIn', [stateData]);
      
      // Convert JavaScript Promise to Dart Future
      final completer = Completer<Map<String, String>>();
      
      // Handle promise resolution
      void successCallback(dynamic result) {
        print('✅ ✅ ✅ POPUP SIGN-IN SUCCESSFUL! ✅ ✅ ✅');
        
        // Extract user data from JavaScript result
        try {
          final jsObject = result as js.JsObject;
          final userData = <String, String>{
            'uid': jsObject['uid']?.toString() ?? '',
            'email': jsObject['email']?.toString() ?? '',
            'name': jsObject['name']?.toString() ?? '',
            'photoUrl': jsObject['photoUrl']?.toString() ?? '',
          };
          
          // CRITICAL: Extract session token if available
          try {
            if (jsObject['sessionToken'] != null) {
              userData['sessionToken'] = jsObject['sessionToken'].toString();
              print('   ✅ Session Token: ${userData['sessionToken']?.substring(0, 20)}...');
            }
          } catch (_) {}
          
          print('   User UID: ${userData['uid']}');
          print('   User Email: ${userData['email']}');
          print('   User Name: ${userData['name']}');
          print('   ✅ Returning to Dart code (widget data still in memory)');
          
          // MOBILE FIX: Add small delay to ensure localStorage is written
          Future.delayed(Duration(milliseconds: 500), () {
            completer.complete(userData);
          });
        } catch (e) {
          print('❌ Error extracting user data: $e');
          completer.completeError(Exception('Failed to extract user data'));
        }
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
