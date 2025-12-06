import 'dart:html' as html;
import 'dart:js' as js;
import 'dart:async';
import 'package:flutter/foundation.dart';

/// Web-specific Google Auth using JavaScript bridge
/// Bypasses Flutter's Firebase plugin to avoid platform channel issues
class GoogleAuthWebBridge {
  /// Sign in with Google using the JavaScript bridge
  /// Returns a map with user data: {name, email, uid}
  Future<Map<String, String>> signInWithGoogle() async {
    print('🌐 Using Google Auth Bridge (pure JavaScript)');
    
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
      
      print('🔍 Calling bridge.signIn()...');
      print('   This will open Google popup using pure JavaScript');
      
      // Call the signIn method - it returns a JavaScript Promise
      final jsPromise = bridge.callMethod('signIn');
      
      // Convert JavaScript Promise to Dart Future
      final completer = Completer<Map<String, String>>();
      
      // Handle promise resolution
      void successCallback(dynamic result) {
        print('✅ JavaScript bridge returned success!');
        
        try {
          // Convert JavaScript object to Dart map
          final jsObject = result as js.JsObject;
          final userData = {
            'uid': jsObject['uid'].toString(),
            'email': jsObject['email'].toString(),
            'name': jsObject['name'].toString(),
            'photoUrl': jsObject['photoUrl'].toString(),
          };
          
          print('✅ User data from bridge:');
          print('   Name: ${userData['name']}');
          print('   Email: ${userData['email']}');
          print('   UID: ${userData['uid']}');
          
          completer.complete(userData);
        } catch (e) {
          print('❌ Error converting result: $e');
          completer.completeError(e);
        }
      }
      
      // Handle promise rejection
      void errorCallback(dynamic error) {
        print('❌ JavaScript bridge returned error');
        print('❌ Error: $error');
        
        final errorMessage = error.toString();
        
        if (errorMessage.contains('popup-blocked')) {
          completer.completeError(Exception(
            'El navegador bloqueó la ventana emergente. Por favor, permita ventanas emergentes para este sitio.'
          ));
        } else if (errorMessage.contains('cancelled')) {
          completer.completeError(Exception('Inicio de sesión cancelado'));
        } else {
          completer.completeError(Exception('Error de autenticación: $error'));
        }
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
  
  /// Check if bridge is available
  bool isAvailable() {
    return js.context.hasProperty('googleAuthBridge');
  }
}
