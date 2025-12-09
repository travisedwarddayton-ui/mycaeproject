import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import '../services/user_session_service.dart';
import '../services/google_auth_web_bridge.dart';
import 'home_screen.dart';
import 'dashboard_screen.dart';

/// ✅ CRITICAL FIX: Authentication Check on App Startup
/// 
/// This screen checks if user is already logged in BEFORE showing anything.
/// 
/// FLOW:
/// 1. App starts → AuthCheckScreen (this file)
/// 2. Check localStorage for existing session
/// 3a. If logged in → Navigate to DashboardScreen (vehicle home page)
/// 3b. If not logged in → Navigate to HomeScreen (PDF upload)
/// 
/// This solves the issue: "Why do I have to create an account each time?"
class AuthCheckScreen extends StatefulWidget {
  const AuthCheckScreen({super.key});

  @override
  State<AuthCheckScreen> createState() => _AuthCheckScreenState();
}

class _AuthCheckScreenState extends State<AuthCheckScreen> {
  @override
  void initState() {
    super.initState();
    // Use addPostFrameCallback to ensure widget is fully built before navigation
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAuthenticationStatus();
    });
  }

  /// Check if user is already logged in and route accordingly
  Future<void> _checkAuthenticationStatus() async {
    if (kDebugMode) {
      debugPrint('\n════════════════════════════════════════════════════════════════════');
      debugPrint('🔍 AuthCheckScreen: Checking user authentication status...');
      debugPrint('════════════════════════════════════════════════════════════════════');
    }

    try {
      // CRITICAL: Check for Google redirect result FIRST (from redirect-based auth)
      if (kIsWeb) {
        if (kDebugMode) {
          debugPrint('🌐 Web platform: Checking for Google redirect result...');
        }
        
        final bridge = GoogleAuthWebBridge();
        final redirectResult = await bridge.checkRedirectResult();
        
        if (redirectResult != null && redirectResult['email'] != null) {
          final userEmail = redirectResult['email']!;
          
          if (kDebugMode) {
            debugPrint('✅ Found redirect result!');
            debugPrint('   Email: $userEmail');
            debugPrint('   🚀 Navigating to DashboardScreen after redirect...');
          }
          
          if (!mounted) return;
          
          // Navigate directly to Dashboard after successful redirect
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => DashboardScreen(userEmail: userEmail),
            ),
          );
          return;
        }
        
        if (kDebugMode) {
          debugPrint('   No redirect result found');
        }
      }
      
      // Check localStorage for existing user session
      final isLoggedIn = await UserSessionService.isLoggedIn();
      final userSession = await UserSessionService.getUserSession();

      if (kDebugMode) {
        debugPrint('   isLoggedIn: $isLoggedIn');
        if (userSession != null) {
          debugPrint('   User email: ${userSession['email']}');
          debugPrint('   Has google_profile: ${userSession['google_profile'] != null}');
        } else {
          debugPrint('   userSession: null');
        }
      }

      if (!mounted) return;

      // ✅ SMART ROUTING: If user is logged in, go directly to Dashboard
      if (isLoggedIn && userSession != null) {
        final userEmail = userSession['email'] as String?;
        
        if (userEmail != null && userEmail.isNotEmpty) {
          if (kDebugMode) {
            debugPrint('\n✅ User already logged in!');
            debugPrint('   Email: $userEmail');
            debugPrint('   🚀 Navigating to DashboardScreen (vehicle home page)...');
            debugPrint('════════════════════════════════════════════════════════════════════\n');
          }

          // Navigate to Dashboard (vehicle home page)
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => DashboardScreen(userEmail: userEmail),
            ),
          );
          return;
        }
      }

      // ❌ User NOT logged in → Show HomeScreen (PDF upload flow)
      if (kDebugMode) {
        debugPrint('\n❌ User NOT logged in');
        debugPrint('   🚀 Navigating to HomeScreen (PDF upload)...');
        debugPrint('════════════════════════════════════════════════════════════════════\n');
      }

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const HomeScreen(),
        ),
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('⚠️ Error checking authentication: $e');
        debugPrint('   Defaulting to HomeScreen...');
      }

      if (!mounted) return;

      // On error, default to HomeScreen
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const HomeScreen(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Show loading indicator while checking authentication
    return Scaffold(
      backgroundColor: Colors.blue.shade900,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // App logo/branding
            Icon(
              Icons.directions_car,
              size: 80,
              color: Colors.white.withValues(alpha: 0.9),
            ),
            const SizedBox(height: 32),
            // Loading indicator
            CircularProgressIndicator(
              color: Colors.white.withValues(alpha: 0.9),
              strokeWidth: 3,
            ),
            const SizedBox(height: 24),
            // Loading text
            Text(
              'Comprobando sesión...',
              style: TextStyle(
                fontSize: 16,
                color: Colors.white.withValues(alpha: 0.8),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
