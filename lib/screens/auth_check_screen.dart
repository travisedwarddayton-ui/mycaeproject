import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'dart:convert';
import 'dart:html' as html;
import 'package:http/http.dart' as http;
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
        
        // 🔧 MOBILE FIX: Retry mechanism for mobile browsers
        // Mobile browsers may need extra time for getRedirectResult() to resolve
        Map<String, String>? redirectResult;
        int retries = 0;
        const maxRetries = 3;
        
        while (retries < maxRetries && redirectResult == null) {
          redirectResult = await bridge.checkRedirectResult();
          
          if (redirectResult == null && retries < maxRetries - 1) {
            if (kDebugMode) {
              debugPrint('   ⏳ Redirect result null, waiting 500ms (attempt ${retries + 1}/$maxRetries)...');
            }
            await Future.delayed(const Duration(milliseconds: 500));
            retries++;
          } else {
            break;
          }
        }
        
        if (redirectResult != null && redirectResult['email'] != null) {
          final userEmail = redirectResult['email']!;
          final userName = redirectResult['name'] ?? 'Usuario Google';
          final googleUid = redirectResult['uid'] ?? '';
          
          // 🔍 DEBUG: Check what we actually received
          if (kDebugMode) {
            debugPrint('\n🔍 DEBUG: redirectResult structure:');
            debugPrint('   Keys: ${redirectResult.keys.toList()}');
            debugPrint('   google_profile type: ${redirectResult['google_profile'].runtimeType}');
            debugPrint('   google_profile value: ${redirectResult['google_profile']}');
          }
          
          final googleProfile = redirectResult['google_profile'] as Map<String, dynamic>?;
          
          if (kDebugMode) {
            debugPrint('\n════════════════════════════════════════════════════════════════');
            debugPrint('✅ REDIRECT RESULT FOUND!');
            debugPrint('════════════════════════════════════════════════════════════════');
            debugPrint('   Email: $userEmail');
            debugPrint('   Name: $userName');
            debugPrint('   UID: $googleUid');
            debugPrint('   Has google_profile: ${googleProfile != null}');
            debugPrint('   google_profile fields: ${googleProfile?.keys.toList()}');
            debugPrint('   redirectResult keys: ${redirectResult.keys.toList()}');
          }
          
          // ✅ CRITICAL FIX: Retrieve vehicle data from sessionStorage
          // This data was saved BEFORE redirect by AuthScreen
          final stateData = redirectResult['state'];
          
          Map<String, dynamic>? vehicleData;
          Map<String, dynamic>? caeResults;
          
          if (stateData != null && stateData.isNotEmpty) {
            if (kDebugMode) {
              debugPrint('\n🔍 OAuth State Check:');
              debugPrint('   State data length: ${stateData.length} bytes');
              debugPrint('   State data preview: ${stateData.length > 100 ? stateData.substring(0, 100) + "..." : stateData}');
            }
            
            try {
              final stateJson = jsonDecode(stateData);
              vehicleData = stateJson['vehicle_data'] as Map<String, dynamic>?;
              caeResults = stateJson['cae_results'] as Map<String, dynamic>?;
              
              if (kDebugMode) {
                debugPrint('\n✅ OAuth state PARSED successfully!');
                debugPrint('   vehicle_data: ${vehicleData != null ? "✅ Found (matricula: ${vehicleData['matricula']})" : "❌ Missing or null"}');
                debugPrint('   cae_results: ${caeResults != null ? "✅ Found (${caeResults.keys.length} measures: ${caeResults.keys.toList()})" : "❌ Missing or null"}');
                
                if (vehicleData != null) {
                  debugPrint('   Vehicle details:');
                  debugPrint('      - matricula: ${vehicleData['matricula']}');
                  debugPrint('      - tipo: ${vehicleData['tipo']}');
                  debugPrint('      - fecha_matriculacion: ${vehicleData['fecha_matriculacion']}');
                }
              }
            } catch (e) {
              if (kDebugMode) {
                debugPrint('\n❌ Error parsing state data: $e');
                debugPrint('   State data was: $stateData');
              }
            }
          } else {
            if (kDebugMode) {
              debugPrint('\n⚠️ OAuth state is NULL or EMPTY!');
              debugPrint('   stateData: $stateData');
              debugPrint('   Checking sessionStorage backup...');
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
              debugPrint('\n════════════════════════════════════════════════════════════════');
              debugPrint('💾 SAVING DOCUMENT TO MONGODB');
              debugPrint('════════════════════════════════════════════════════════════════');
              debugPrint('   User: $userName ($userEmail)');
              debugPrint('   Vehicle: ${vehicleData['matricula']} (${vehicleData['tipo']})');
              debugPrint('   CAE Measures: ${caeResults.keys.toList()}');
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
              debugPrint('\n════════════════════════════════════════════════════════════════');
              debugPrint('⚠️ NO VEHICLE DATA TO SAVE');
              debugPrint('════════════════════════════════════════════════════════════════');
              debugPrint('   vehicleData: $vehicleData');
              debugPrint('   caeResults: $caeResults');
              debugPrint('   ');
              debugPrint('   REASON: User signed in WITHOUT uploading PDF first');
              debugPrint('   - Scenario 1: User clicked Google Sign-In from Dashboard');
              debugPrint('   - Scenario 2: User refreshed page during redirect');
              debugPrint('   - Scenario 3: sessionStorage was cleared by browser');
              debugPrint('   ');
              debugPrint('   SOLUTION: User can upload PDF from Dashboard after login');
              debugPrint('════════════════════════════════════════════════════════════════');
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
          debugPrint('   No redirect result found after $maxRetries attempts');
          debugPrint('   Checking if user is already authenticated via Firebase...');
        }
        
        // 🔧 MOBILE FIX: Check Firebase currentUser as fallback
        // On mobile, getRedirectResult() might return null but user IS authenticated
        try {
          final currentUser = await bridge.getCurrentUser();
          if (currentUser != null && currentUser['email'] != null) {
            if (kDebugMode) {
              debugPrint('   ✅ Found currentUser as fallback!');
              debugPrint('   Email: ${currentUser['email']}');
            }
            
            // Save user session
            await UserSessionService.saveUserSession(
              uid: currentUser['uid'] ?? '',
              email: currentUser['email'] ?? '',
              name: currentUser['name'] ?? 'Usuario Google',
              googleProfile: null, // No profile data from currentUser
            );
            
            if (!mounted) return;
            
            // Navigate to Dashboard
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => DashboardScreen(userEmail: currentUser['email']!),
              ),
            );
            return;
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('   ⚠️ Error checking currentUser: $e');
          }
        }
      }
      
      // 🔧 MOBILE CRITICAL: Check Firebase currentUser FIRST before anything else
      // This ensures we catch authenticated users immediately on mobile
      if (kDebugMode) {
        debugPrint('\n🔍 MOBILE PRIORITY CHECK: Checking Firebase currentUser first...');
      }
      
      // Add delay to ensure Firebase auth state is ready
      await Future.delayed(const Duration(milliseconds: 1500));
      
      try {
        final mobileBridge = GoogleAuthWebBridge();
        final currentUser = await mobileBridge.getCurrentUser();
        
        // 🚨 EXTREME DEBUG: Show on-screen message with EXACT credential
        if (mounted && currentUser != null && currentUser['email'] != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '✅ FLUTTER RECEIVED CREDENTIAL!\n\n'
                'Email: ${currentUser['email']}\n'
                'Name: ${currentUser['name'] ?? 'N/A'}\n'
                'UID: ${currentUser['uid'] ?? 'N/A'}\n\n'
                'Will navigate to Dashboard\n'
                'and load documents for:\n'
                '${currentUser['email']}'
              ),
              duration: const Duration(seconds: 5),
              backgroundColor: Colors.green,
            ),
          );
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('❌ MOBILE DEBUG: No user found!\nWill check other methods...'),
              duration: const Duration(seconds: 3),
              backgroundColor: Colors.orange,
            ),
          );
        }
        
        if (currentUser != null && currentUser['email'] != null) {
          if (kDebugMode) {
            debugPrint('   ✅ MOBILE: Firebase currentUser exists!');
            debugPrint('   Email: ${currentUser['email']}');
            debugPrint('   Name: ${currentUser['name']}');
            debugPrint('   Server auth: ${currentUser['server_auth'] ?? false}');
            debugPrint('   🚀 IMMEDIATE navigation to Dashboard...');
          }
          
          // Save session immediately (works for both Firebase and server auth)
          await UserSessionService.saveUserSession(
            uid: currentUser['uid'] ?? '',
            email: currentUser['email'] ?? '',
            name: currentUser['name'] ?? 'Usuario Google',
            googleProfile: null,
          );
          
          // Small delay to ensure snackbar is visible
          await Future.delayed(const Duration(milliseconds: 500));
          
          if (!mounted) return;
          
          // 🚨 MOBILE DEBUG: Show what email we're passing to Dashboard
          final emailForDashboard = currentUser['email']!;
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '🎯 DASHBOARD NAVIGATION\n\n'
                  'Using email credential:\n'
                  '$emailForDashboard\n\n'
                  'Dashboard will call:\n'
                  'GET /api/leads/user/$emailForDashboard\n\n'
                  'To load your documents'
                ),
                duration: const Duration(seconds: 5),
                backgroundColor: Colors.blue,
              ),
            );
          }
          
          // Small delay so user can see the message
          await Future.delayed(const Duration(milliseconds: 1500));
          
          // IMMEDIATE navigation - bypass all other checks
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => DashboardScreen(userEmail: emailForDashboard),
            ),
          );
          return; // EXIT immediately after navigation
        } else {
          if (kDebugMode) {
            debugPrint('   ℹ️ MOBILE: No Firebase currentUser found');
          }
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('   ⚠️ Error checking Firebase currentUser: $e');
        }
      }
      
      // 🔥 NEW: Check for server session token first
      final sessionToken = html.window.localStorage['cae_session_token'];
      
      if (sessionToken != null && sessionToken.isNotEmpty) {
        if (kDebugMode) {
          debugPrint('🔑 Found session token in localStorage');
          debugPrint('   Token: ${sessionToken.substring(0, 10)}...');
          debugPrint('   Validating with server...');
        }
        
        try {
          final response = await http.get(
            Uri.parse('/api/auth/session'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $sessionToken',
            },
          );
          
          if (response.statusCode == 200) {
            final sessionData = jsonDecode(response.body);
            final email = sessionData['email'] as String?;
            
            if (email != null && email.isNotEmpty) {
              if (kDebugMode) {
                debugPrint('✅ Session token valid!');
                debugPrint('   Email from server: $email');
                debugPrint('   🚀 Navigating to Dashboard...');
              }
              
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('✅ SESSION TOKEN VALID!\n\nEmail: $email\nNavigating to Dashboard...'),
                    duration: const Duration(seconds: 3),
                    backgroundColor: Colors.green,
                  ),
                );
                
                await Future.delayed(const Duration(milliseconds: 1000));
              }
              
              if (!mounted) return;
              
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => DashboardScreen(userEmail: email),
                ),
              );
              return;
            }
          } else {
            if (kDebugMode) {
              debugPrint('⚠️ Session token invalid or expired (${response.statusCode})');
            }
            // Clear invalid token
            html.window.localStorage.remove('cae_session_token');
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('❌ Session validation error: $e');
          }
        }
      }
      
      // 🔧 MOBILE FIX: Retry localStorage check (session might be writing)
      // After popup closes, JavaScript needs time to save session to localStorage
      var isLoggedIn = await UserSessionService.isLoggedIn();
      var userSession = await UserSessionService.getUserSession();
      
      // Retry up to 3 times with delays if not logged in
      if (!isLoggedIn) {
        for (int attempt = 1; attempt <= 3; attempt++) {
          if (kDebugMode) {
            debugPrint('⏳ Retry $attempt/3: Waiting for session to be saved...');
          }
          await Future.delayed(Duration(milliseconds: 500 * attempt));
          
          isLoggedIn = await UserSessionService.isLoggedIn();
          userSession = await UserSessionService.getUserSession();
          
          if (isLoggedIn) {
            if (kDebugMode) {
              debugPrint('✅ Session found on retry $attempt!');
            }
            break;
          }
        }
      }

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
      
      // 🚨 EXTREME DEBUG: Show why going to HomeScreen
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('❌ MOBILE DEBUG: User NOT logged in\nGoing to HomeScreen'),
            duration: const Duration(seconds: 3),
            backgroundColor: Colors.red,
          ),
        );
        
        // Delay so user can see the message
        await Future.delayed(const Duration(milliseconds: 1000));
      }

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const HomeScreen(),
        ),
      );
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('═══════════════════════════════════════════════════════════════');
        debugPrint('❌ CRITICAL ERROR in AuthCheckScreen');
        debugPrint('═══════════════════════════════════════════════════════════════');
        debugPrint('Error: $e');
        debugPrint('Stack trace: $stackTrace');
        debugPrint('═══════════════════════════════════════════════════════════════');
      }

      if (!mounted) return;

      // 🔧 MOBILE FIX: Even on error, check if Firebase user exists
      try {
        final bridge = GoogleAuthWebBridge();
        final currentUser = await bridge.getCurrentUser();
        if (currentUser != null && currentUser['email'] != null) {
          if (kDebugMode) {
            debugPrint('✅ ERROR RECOVERY: Found Firebase user despite error!');
            debugPrint('   Navigating to Dashboard: ${currentUser['email']}');
          }
          
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => DashboardScreen(userEmail: currentUser['email']!),
            ),
          );
          return;
        }
      } catch (recoveryError) {
        if (kDebugMode) {
          debugPrint('❌ Error recovery failed: $recoveryError');
        }
      }

      // Last resort: default to HomeScreen
      if (kDebugMode) {
        debugPrint('   Defaulting to HomeScreen...');
      }
      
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
