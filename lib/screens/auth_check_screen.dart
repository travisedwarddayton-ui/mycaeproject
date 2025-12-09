import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'dart:convert';
import 'dart:html' as html;
import '../services/user_session_service.dart';
import '../services/google_auth_web_bridge.dart';
import '../services/firebase_service.dart';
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
          final userName = redirectResult['name'] ?? 'Usuario Google';
          final googleUid = redirectResult['uid'] ?? '';
          final googleProfile = redirectResult['google_profile'] as Map<String, dynamic>?;
          
          if (kDebugMode) {
            debugPrint('✅ Found redirect result!');
            debugPrint('   Email: $userEmail');
            debugPrint('   Name: $userName');
            debugPrint('   Has google_profile: ${googleProfile != null}');
          }
          
          // ✅ CRITICAL FIX: Retrieve vehicle data from sessionStorage
          // This data was saved BEFORE redirect by AuthScreen
          final stateData = redirectResult['state'];
          
          Map<String, dynamic>? vehicleData;
          Map<String, dynamic>? caeResults;
          
          if (stateData != null && stateData.isNotEmpty) {
            if (kDebugMode) {
              debugPrint('✅ OAuth state found! Extracting vehicle data...');
            }
            
            try {
              final stateJson = jsonDecode(stateData);
              vehicleData = stateJson['vehicle_data'] as Map<String, dynamic>?;
              caeResults = stateJson['cae_results'] as Map<String, dynamic>?;
              
              if (kDebugMode) {
                debugPrint('   vehicle_data: ${vehicleData != null ? "✅ Found (${vehicleData['matricula']})" : "❌ Missing"}');
                debugPrint('   cae_results: ${caeResults != null ? "✅ Found (${caeResults.keys.length} measures)" : "❌ Missing"}');
              }
            } catch (e) {
              if (kDebugMode) {
                debugPrint('⚠️ Error parsing state data: $e');
              }
            }
          } else {
            if (kDebugMode) {
              debugPrint('⚠️ No OAuth state found - checking sessionStorage backup...');
            }
            
            // Fallback: Check sessionStorage directly
            try {
              final storage = html.window.sessionStorage;
              final oauthStateBackup = storage['oauth_state_backup'];
              
              if (oauthStateBackup != null) {
                if (kDebugMode) {
                  debugPrint('✅ Found sessionStorage backup!');
                }
                
                final stateJson = jsonDecode(oauthStateBackup);
                vehicleData = stateJson['vehicle_data'] as Map<String, dynamic>?;
                caeResults = stateJson['cae_results'] as Map<String, dynamic>?;
                
                // Clean up
                storage.remove('oauth_state_backup');
              }
            } catch (e) {
              if (kDebugMode) {
                debugPrint('⚠️ Error reading sessionStorage: $e');
              }
            }
          }
          
          // ✅ CRITICAL FIX: Save user session FIRST (ensure login persists)
          try {
            await UserSessionService.saveUserSession(
              uid: googleUid,
              email: userEmail,
              name: userName,
              googleProfile: googleProfile,
            );
            
            if (kDebugMode) {
              debugPrint('   ✅ User session saved!');
            }
          } catch (sessionError) {
            if (kDebugMode) {
              debugPrint('   ❌ Error saving session: $sessionError');
            }
          }
          
          // ✅ CRITICAL FIX: If we have vehicle data, SAVE IT NOW!
          if (vehicleData != null && caeResults != null) {
            if (kDebugMode) {
              debugPrint('\n💾 Saving document to MongoDB after redirect...');
            }
            
            try {
              final leadData = <String, dynamic>{
                'name': userName,
                'email': userEmail,
                'phone': '',
                'company': '',
                'auth_method': 'google',
                'google_uid': googleUid,
                'google_profile': googleProfile ?? <String, dynamic>{},
                'vehicle_data': vehicleData,
                'cae_results': caeResults,
                'created_at': DateTime.now().toUtc().toIso8601String(),
                'gdpr_consent': true,
                'gdpr_consent_date': DateTime.now().toUtc().toIso8601String(),
              };
              
              await FirebaseService.saveLead(leadData);
              
              if (kDebugMode) {
                debugPrint('   ✅ Document saved successfully!');
              }
            } catch (saveError) {
              if (kDebugMode) {
                debugPrint('   ❌ Error saving document: $saveError');
                debugPrint('   ⚠️ User session saved, document save failed');
                debugPrint('   ℹ️ User can still access Dashboard and retry upload');
              }
              // Don't rethrow - allow navigation to Dashboard
            }
          } else {
            if (kDebugMode) {
              debugPrint('\n⚠️ No vehicle data found after redirect');
              debugPrint('   User may have signed in from Dashboard, not PDF upload flow');
            }
          }
          
          if (kDebugMode) {
            debugPrint('   🚀 Navigating to DashboardScreen...');
          }
          
          if (!mounted) return;
          
          // Navigate to Dashboard - CRITICAL: Must succeed even if save fails!
          try {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => DashboardScreen(userEmail: userEmail),
              ),
            );
          } catch (navError) {
            if (kDebugMode) {
              debugPrint('❌ Navigation error: $navError');
            }
            // Retry navigation with basic route
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(
                builder: (context) => DashboardScreen(userEmail: userEmail),
              ),
              (route) => false,
            );
          }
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
