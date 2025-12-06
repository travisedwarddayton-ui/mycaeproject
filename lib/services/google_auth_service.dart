import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/foundation.dart';
import 'google_auth_web_bridge.dart';

/// Service for handling Google Sign-In authentication
/// Uses Firebase Auth + Google Sign-In plugin for secure OAuth 2.0 flow
/// 
/// IMPORTANT: On Web, uses JavaScript bridge to avoid platform channel issues
class GoogleAuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: ['email', 'profile'],
  );

  /// Sign in with Google account
  /// Returns a map with user data: {name, email, uid}
  /// Throws exceptions if sign-in fails
  Future<Map<String, String>> signInWithGoogle() async {
    print('🔵 ====================================');
    print('🔵 GoogleAuthService.signInWithGoogle() CALLED');
    print('🔵 ====================================');
    
    try {
      print('🔍 Platform check: kIsWeb = $kIsWeb');

      // WEB PLATFORM: Use JavaScript bridge (bypasses Flutter Firebase plugin)
      if (kIsWeb) {
        print('🌐 WEB PLATFORM DETECTED');
        print('🔍 Using Google Auth JavaScript Bridge');
        print('   This bypasses Flutter Firebase plugin to avoid platform channel issues');
        
        final bridge = GoogleAuthWebBridge();
        
        if (!bridge.isAvailable()) {
          throw Exception('Google Auth Bridge not available. Check index.html');
        }
        
        print('✅ Bridge is available');
        print('🔍 Calling bridge.signInWithGoogle()...');
        print('   THIS SHOULD OPEN GOOGLE POPUP WINDOW');
        
        final userData = await bridge.signInWithGoogle();
        
        print('✅ Bridge returned successfully!');
        print('   Name: ${userData['name']}');
        print('   Email: ${userData['email']}');
        print('   UID: ${userData['uid']}');
        
        return userData;
      }
      
      // MOBILE PLATFORM: Use google_sign_in package (native flow)
      if (kDebugMode) {
        debugPrint('📱 Mobile platform detected - using google_sign_in package');
      }

      // Trigger Google Sign-In flow
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      
      if (googleUser == null) {
        // User cancelled the sign-in
        throw Exception('Google sign-in was cancelled by user');
      }

      if (kDebugMode) {
        debugPrint('✅ Google Auth: User selected: ${googleUser.email}');
      }

      // Obtain Google Sign-In authentication details
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;

      if (kDebugMode) {
        debugPrint('🔑 Google Auth: Got authentication tokens');
      }

      // Create Firebase credential from Google tokens
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      if (kDebugMode) {
        debugPrint('🔥 Google Auth: Signing in to Firebase...');
      }

      // Sign in to Firebase with Google credentials
      final UserCredential userCredential = await _auth.signInWithCredential(credential);
      final User? user = userCredential.user;

      if (user == null) {
        throw Exception('Failed to get user data from Firebase');
      }

      if (kDebugMode) {
        debugPrint('✅ Google Auth: Firebase sign-in successful!');
        debugPrint('   User ID: ${user.uid}');
        debugPrint('   Email: ${user.email}');
        debugPrint('   Name: ${user.displayName}');
      }

      // Return user data
      return {
        'uid': user.uid,
        'email': user.email ?? '',
        'name': user.displayName ?? 'Usuario Google',
        'photoUrl': user.photoURL ?? '',
      };

    } on FirebaseAuthException catch (e) {
      print('❌ ====================================');
      print('❌ FirebaseAuthException CAUGHT');
      print('❌ ====================================');
      print('❌ Error code: ${e.code}');
      print('❌ Error message: ${e.message}');
      print('❌ Error plugin: ${e.plugin}');
      print('❌ Error stackTrace: ${e.stackTrace}');
      
      // Handle specific Firebase Auth errors
      switch (e.code) {
        case 'account-exists-with-different-credential':
          throw Exception('Ya existe una cuenta con este email usando otro método de inicio de sesión');
        case 'invalid-credential':
          throw Exception('Las credenciales de Google son inválidas');
        case 'operation-not-allowed':
          throw Exception('El inicio de sesión con Google no está habilitado en Firebase');
        case 'user-disabled':
          throw Exception('Esta cuenta ha sido deshabilitada');
        case 'user-not-found':
          throw Exception('No se encontró ninguna cuenta con este email');
        case 'wrong-password':
          throw Exception('Contraseña incorrecta');
        default:
          throw Exception('Error de autenticación: ${e.message}');
      }
    } catch (e) {
      print('❌ ====================================');
      print('❌ GENERAL EXCEPTION CAUGHT');
      print('❌ ====================================');
      print('❌ Error type: ${e.runtimeType}');
      print('❌ Error: $e');
      print('❌ Error toString: ${e.toString()}');
      
      if (e.toString().contains('network')) {
        print('🔍 Network error detected');
        throw Exception('Error de conexión. Por favor verifica tu conexión a internet');
      }
      
      print('🔍 Rethrowing error...');
      rethrow;
    }
  }

  /// Sign out from Google and Firebase
  Future<void> signOut() async {
    try {
      if (kDebugMode) {
        debugPrint('🔐 Google Auth: Signing out...');
      }
      
      await Future.wait([
        _googleSignIn.signOut(),
        _auth.signOut(),
      ]);
      
      if (kDebugMode) {
        debugPrint('✅ Google Auth: Sign out successful');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('❌ Google Auth: Sign out error: $e');
      }
      rethrow;
    }
  }

  /// Get current signed-in user
  User? getCurrentUser() {
    return _auth.currentUser;
  }

  /// Check if user is signed in
  bool isSignedIn() {
    return _auth.currentUser != null;
  }

  /// Stream of authentication state changes
  Stream<User?> get authStateChanges => _auth.authStateChanges();
}
