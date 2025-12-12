import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'dart:html' as html;
import '../models/itv_record.dart';
import '../services/itv_processor_service.dart';
import '../services/cae_calculator_helper.dart';
import '../services/firebase_service.dart';
import '../services/google_auth_web_bridge.dart';
import '../services/user_session_service.dart';
import '../services/remote_logger.dart';
import '../widgets/euro_loading_indicator.dart';
import 'auth_screen.dart';
import 'dashboard_screen.dart';
import 'admin_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _isProcessing = false;
  List<ClientInfo> _clients = [];
  ITVRecord? _currentRecord;

  @override
  void initState() {
    super.initState();
    _loadClients();
    
    // ✅ DISABLED: No longer using redirect-based auth
    // We now use popup-based auth in AuthScreen which returns immediately
    // OLD CODE: Would check for redirect result and save data
    // if (kIsWeb) {
    //   WidgetsBinding.instance.addPostFrameCallback((_) {
    //     _checkGoogleAuthRedirectResult();
    //   });
    // }
  }
  
  /// Check if user just returned from Google Auth redirect
  Future<void> _checkGoogleAuthRedirectResult() async {
    print('\n════════════════════════════════════════════════════════════════════');
    print('🏠 HomeScreen: Checking for Google Auth redirect result...');
    print('════════════════════════════════════════════════════════════════════');
    print('   Current URL: ${html.window.location.href}');
    print('   Current path: ${html.window.location.pathname}');
    print('   Current search: ${html.window.location.search}');
    print('   Current hash: ${html.window.location.hash}');
    
    // Check localStorage FIRST - DUMP EVERYTHING
    final storage = html.window.localStorage;
    print('\n📦 localStorage COMPLETE INSPECTION:');
    print('   Total keys: ${storage.length}');
    print('   All keys: ${storage.keys.toList()}');
    print('   vehicle_data exists: ${storage.containsKey('pending_google_auth_vehicle_data')}');
    print('   cae_results exists: ${storage.containsKey('pending_google_auth_cae_results')}');
    print('   gdpr_consent exists: ${storage.containsKey('pending_google_auth_gdpr_consent')}');
    
    // Dump ALL values
    for (var key in storage.keys) {
      final value = storage[key];
      if (key.contains('google') || key.contains('pending')) {
        print('   [$key] = ${value?.substring(0, 100) ?? 'null'}...');
      }
    }
    
    if (storage.containsKey('pending_google_auth_vehicle_data')) {
      print('\n📋 vehicle_data FULL CONTENT:');
      print('   ${storage['pending_google_auth_vehicle_data']}');
    }
    
    if (storage.containsKey('pending_google_auth_cae_results')) {
      print('\n📋 cae_results FULL CONTENT:');
      print('   ${storage['pending_google_auth_cae_results']}');
    }
    
    try {
      print('\n🔧 Step 1: About to create GoogleAuthWebBridge...');
      
      GoogleAuthWebBridge? bridge;
      try {
        bridge = GoogleAuthWebBridge();
        print('✅ GoogleAuthWebBridge created');
      } catch (bridgeError) {
        print('❌ Failed to create GoogleAuthWebBridge: $bridgeError');
        return;
      }
      
      print('\n🔧 Step 2: About to call checkRedirectResult()...');
      
      // Check redirect result (no timeout to avoid complexity)
      final userData = await bridge.checkRedirectResult();
      
      print('\n📬 Bridge.checkRedirectResult() RETURNED:');
      print('   userData is null: ${userData == null}');
      print('   userData type: ${userData.runtimeType}');
      if (userData != null) {
        print('   userData keys: ${userData.keys}');
        print('   userData values: $userData');
      }
      
      if (userData != null) {
        print('\n✅ ✅ ✅ FOUND REDIRECT RESULT! ✅ ✅ ✅');
        print('   Name: ${userData['name']}');
        print('   Email: ${userData['email']}');
        print('   UID: ${userData['uid']}');
        print('   PhotoURL: ${userData['photoUrl']}');
        
        Map<String, dynamic>? vehicleData;
        Map<String, dynamic>? caeResults;
        bool gdprConsent = false;
        
        // STRATEGY 1: Try OAuth state parameter first (most reliable)
        final oauthState = userData['state'];
        if (oauthState != null && oauthState.isNotEmpty) {
          print('\n📦 ✅ OAUTH STATE FOUND! Decoding...');
          print('   State length: ${oauthState.length} bytes');
          
          try {
            // Decode Base64 URL-safe → UTF-8 → JSON
            final jsonString = utf8.decode(base64Url.decode(oauthState));
            print('   Decoded JSON length: ${jsonString.length} bytes');
            
            final preservedData = jsonDecode(jsonString) as Map<String, dynamic>;
            print('✅ OAuth state decoded successfully!');
            print('   Keys: ${preservedData.keys}');
            
            vehicleData = preservedData['vehicle_data'] as Map<String, dynamic>?;
            caeResults = preservedData['cae_results'] as Map<String, dynamic>?;
            gdprConsent = preservedData['gdpr_consent'] == true;
            
            print('\n✅ Data recovered from OAuth state parameter:');
            print('   vehicleData: ${vehicleData != null ? 'PRESENT' : 'NULL'}');
            print('   caeResults: ${caeResults != null ? 'PRESENT (${caeResults.keys})' : 'NULL'}');
            print('   gdprConsent: $gdprConsent');
            
          } catch (decodeError, decodeStack) {
            print('\n⚠️ Failed to decode OAuth state: $decodeError');
            print('   Stack: $decodeStack');
            print('   Falling back to localStorage...');
          }
        } else {
          print('\nℹ️ No OAuth state parameter found, checking localStorage...');
        }
        
        // STRATEGY 2: Fallback to localStorage if OAuth state failed or not present
        if (vehicleData == null || caeResults == null) {
          print('\n📦 Checking localStorage (fallback)...');
          final vehicleDataJson = storage['pending_google_auth_vehicle_data'];
          final caeResultsJson = storage['pending_google_auth_cae_results'];
          final gdprConsentStr = storage['pending_google_auth_gdpr_consent'];
          
          print('   vehicleDataJson: ${vehicleDataJson != null ? 'EXISTS (${vehicleDataJson.length} chars)' : 'NULL'}');
          print('   caeResultsJson: ${caeResultsJson != null ? 'EXISTS (${caeResultsJson.length} chars)' : 'NULL'}');
          print('   gdprConsent: $gdprConsentStr');
          
          // 🚨 CRITICAL: Only use localStorage data if caeResults is NOT empty
          // Empty caeResults {} means stale data from failed processing
          if (vehicleDataJson != null && caeResultsJson != null && gdprConsentStr == 'true') {
            try {
              vehicleData = jsonDecode(vehicleDataJson) as Map<String, dynamic>;
              caeResults = jsonDecode(caeResultsJson) as Map<String, dynamic>;
              gdprConsent = true;
              
              // 🛡️ SAFETY CHECK: If caeResults is empty, clear stale data
              if (caeResults.isEmpty) {
                print('⚠️ localStorage has STALE data (empty caeResults), clearing...');
                storage.remove('pending_google_auth_vehicle_data');
                storage.remove('pending_google_auth_cae_results');
                storage.remove('pending_google_auth_gdpr_consent');
                vehicleData = null;
                caeResults = null;
                gdprConsent = false;
              } else {
                print('✅ Data recovered from localStorage');
              }
            } catch (parseError) {
              print('❌ Failed to parse localStorage data: $parseError');
            }
          }
        }
        
        // Save lead data if we have all required information
        if (vehicleData != null && caeResults != null && gdprConsent) {
          print('\n✅ All required data present! Starting save...');
          
          try {
            print('\n💾 💾 💾 CALLING _saveGoogleAuthLead() 💾 💾 💾');
            print('   Passing userData: ${userData.keys}');
            print('   Passing vehicleData: ${vehicleData.keys}');
            print('   Passing caeResults: ${caeResults.keys}');
            
            await _saveGoogleAuthLead(userData, vehicleData, caeResults);
            
            print('\n🧹 Clearing localStorage...');
            storage.remove('pending_google_auth_vehicle_data');
            storage.remove('pending_google_auth_cae_results');
            storage.remove('pending_google_auth_gdpr_consent');
            print('✅ localStorage cleared');
            
            print('\n✅ ✅ ✅ GOOGLE AUTH FLOW COMPLETE! ✅ ✅ ✅');
          } catch (saveError, saveStack) {
            print('\n❌ ❌ ❌ SAVE ERROR! ❌ ❌ ❌');
            print('   Error: $saveError');
            print('   Stack: $saveStack');
          }
        } else {
          print('\n⚠️ ⚠️ ⚠️ MISSING DATA - Could not recover from OAuth or localStorage! ⚠️ ⚠️ ⚠️');
          print('   vehicleData: ${vehicleData != null}');
          print('   caeResults: ${caeResults != null}');
          print('   gdprConsent: $gdprConsent');
          print('   >> DATA WAS LOST DURING REDIRECT! <<');
        }
      } else {
        print('\nℹ️ No redirect result found (userData is null)');
        print('   >> This means getRedirectResult() returned null <<');
        print('   >> Possible reasons: result expired, or user not signed in yet <<');
      }
    } catch (e, stackTrace) {
      print('\n❌ ❌ ❌ EXCEPTION IN _checkGoogleAuthRedirectResult! ❌ ❌ ❌');
      print('   Exception: $e');
      print('   Exception Type: ${e.runtimeType}');
      print('   Stack trace:');
      print('   $stackTrace');
    }
    
    print('════════════════════════════════════════════════════════════════════\n');
  }
  
  /// Save lead data after Google Auth redirect
  Future<void> _saveGoogleAuthLead(
    Map<String, String> userData,
    Map<String, dynamic> vehicleData,
    Map<String, dynamic> caeResults,
  ) async {
    print('\n╔════════════════════════════════════════════════════════════════════╗');
    print('║         SAVING GOOGLE AUTH LEAD DATA TO FIREBASE/BACKEND          ║');
    print('╚════════════════════════════════════════════════════════════════════╝');
    
    print('\n📊 INPUT DATA RECEIVED:');
    print('   userData: $userData');
    print('   vehicleData: $vehicleData');
    print('   caeResults keys: ${caeResults.keys}');
    
    setState(() {
      _isProcessing = true;
    });
    
    try {
      print('\n🏗️ Building leadData object...');
      
      final leadData = {
        // Account Information (from REAL Google account)
        'name': userData['name'],
        'email': userData['email'],
        'phone': null,
        'company': null,
        'auth_method': 'google',
        'google_uid': userData['uid'],
        
        // Vehicle Data
        'vehicle_data': vehicleData,
        
        // CAE Evaluation Results
        'cae_results': caeResults,
        
        // Metadata
        'created_at': DateTime.now().toIso8601String(),
        'gdpr_consent': true,
        'gdpr_consent_date': DateTime.now().toIso8601String(),
      };
      
      print('\n📦 leadData COMPLETE STRUCTURE:');
      print('   Keys: ${leadData.keys}');
      print('   name: ${leadData['name']}');
      print('   email: ${leadData['email']}');
      print('   auth_method: ${leadData['auth_method']}');
      print('   google_uid: ${leadData['google_uid']}');
      print('   vehicle_data: ${leadData['vehicle_data']}');
      print('   cae_results keys: ${(leadData['cae_results'] as Map).keys}');
      print('   gdpr_consent: ${leadData['gdpr_consent']}');
      print('   created_at: ${leadData['created_at']}');

      print('\n🔥 Calling FirebaseService.saveLead()...');
      final docId = await FirebaseService.saveLead(leadData);
      
      print('\n✅ ✅ ✅ LEAD DATA SAVED SUCCESSFULLY! ✅ ✅ ✅');
      print('   Document ID: $docId');
      print('   Email saved: ${leadData['email']}');
      print('   Auth method: ${leadData['auth_method']}');

      if (mounted) {
        setState(() {
          _isProcessing = false;
        });

        print('\n✅ Showing success SnackBar to user...');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('¡Autenticación con Google exitosa! Datos guardados.'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 5),
          ),
        );
        print('✅ SnackBar displayed');
      }
    } catch (e, stackTrace) {
      print('\n❌ ❌ ❌ ERROR SAVING GOOGLE AUTH LEAD! ❌ ❌ ❌');
      print('   Exception: $e');
      print('   Exception Type: ${e.runtimeType}');
      print('   Stack trace:');
      print('   $stackTrace');
      
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });

        print('\n⚠️ Showing error SnackBar to user...');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al guardar los datos: $e'),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 6),
          ),
        );
        print('⚠️ Error SnackBar displayed');
      }
    }
    
    print('╚════════════════════════════════════════════════════════════════════╝\n');
  }

  Future<void> _loadClients() async {
    try {
      final jsonString = await rootBundle.loadString('assets/clients.json');
      final jsonData = json.decode(jsonString);
      final clientsList = (jsonData['clients'] as List)
          .map((e) => ClientInfo.fromJson(e))
          .toList();
      setState(() {
        _clients = clientsList;
      });
    } catch (e) {
      // Silent fail for clients - not critical for CAE calculation
    }
  }

  /// Handle direct Google Sign-In from home screen (no PDF upload)
  Future<void> _handleDirectGoogleSignIn() async {
    print('\n🟢 DIRECT GOOGLE SIGN-IN FROM HOME SCREEN');
    print('   User wants to access Dashboard without uploading PDF');
    
    try {
      setState(() {
        _isProcessing = true;
      });
      
      // Check if already logged in
      final isLoggedIn = await UserSessionService.isLoggedIn();
      final userSession = await UserSessionService.getUserSession();
      
      if (isLoggedIn && userSession != null && userSession['email'] != null) {
        print('✅ User already logged in: ${userSession['email']}');
        
        if (mounted) {
          // Navigate directly to Dashboard
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => DashboardScreen(
                userEmail: userSession['email'] as String,
              ),
            ),
          );
        }
        return;
      }
      
      // User not logged in - trigger Google Sign-In
      print('🔐 User not logged in - triggering Google Sign-In...');
      
      if (kIsWeb) {
        final bridge = GoogleAuthWebBridge();
        
        // No vehicle data to pass (user signing in without PDF)
        final stateData = jsonEncode({
          'vehicle_data': null,
          'cae_results': null,
        });
        
        print('🌐 Calling signInWithGoogle (popup-based)...');
        
        try {
          // Call popup authentication
          final userData = await bridge.signInWithGoogle(stateData: stateData);
          
          print('✅ Popup authentication completed!');
          print('   User: ${userData['email']}');
          
          // CRITICAL: Save user session to localStorage
          // JavaScript only saves cae_session_token, but we need is_logged_in + user_session_data
          await UserSessionService.saveUserSession(
            uid: userData['uid'] ?? '',
            email: userData['email'] ?? '',
            name: userData['name'] ?? 'Google User',
          );
          print('✅ User session saved to localStorage');
          
          // Wait for session to be fully written
          await Future.delayed(const Duration(milliseconds: 500));
          
          // Verify session was saved
          final isNowLoggedIn = await UserSessionService.isLoggedIn();
          final newUserSession = await UserSessionService.getUserSession();
          
          if (isNowLoggedIn && newUserSession != null && newUserSession['email'] != null) {
            print('✅ Session verified after popup authentication');
            
            if (mounted) {
              // Navigate to Dashboard
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => DashboardScreen(
                    userEmail: newUserSession['email'] as String,
                  ),
                ),
              );
            }
          } else {
            print('⚠️ Session not found after popup - retrying...');
            // Retry session check
            await Future.delayed(const Duration(milliseconds: 1500));
            
            final retryLoggedIn = await UserSessionService.isLoggedIn();
            final retrySession = await UserSessionService.getUserSession();
            
            if (retryLoggedIn && retrySession != null && retrySession['email'] != null) {
              print('✅ Session found on retry');
              
              if (mounted) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => DashboardScreen(
                      userEmail: retrySession['email'] as String,
                    ),
                  ),
                );
              }
            } else {
              print('❌ Session still not found - showing error');
              if (mounted) {
                setState(() {
                  _isProcessing = false;
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Error: Session not created. Please try again.'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            }
          }
        } catch (authError) {
          print('❌ Popup authentication error: $authError');
          if (mounted) {
            setState(() {
              _isProcessing = false;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Authentication failed: $authError'),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
        
      } else {
        // Fallback for non-web platforms
        print('⚠️ Direct Google Sign-In only supported on web');
        if (mounted) {
          setState(() {
            _isProcessing = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Google Sign-In solo disponible en web'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
      
    } catch (e) {
      print('❌ Error in direct Google Sign-In: $e');
      
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al iniciar sesión: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _pickAndProcessPDF() async {
    try {
      await RemoteLogger.info('\n🔵 STEP 1: File picker opened');
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        allowMultiple: false,
      );

      if (result == null || result.files.isEmpty) {
        await RemoteLogger.info('❌ STEP 1: User cancelled file selection');
        return;
      }

      await RemoteLogger.info('✅ STEP 2: File selected - ${result.files.first.name}');
      setState(() => _isProcessing = true);

      final processor = ITVProcessorService(clients: _clients);
      final file = result.files.first;

      if (file.bytes != null) {
        await RemoteLogger.info('🔵 STEP 3: Processing PDF with ${file.bytes!.length} bytes');
        final record = await processor.processPDF(file.bytes!, file.name);
        if (record != null) {
          await RemoteLogger.info('✅ STEP 4: PDF processed successfully');
          await RemoteLogger.info('   Matricula: ${record.matricula}');
          await RemoteLogger.info('   CAE calculation available: ${record.caeCalculation != null}');
          setState(() {
            _currentRecord = record;
            _isProcessing = false;
          });
          await RemoteLogger.info('✅ STEP 5: UI updated with results - NOW showing RECLAMAR button');
          return;
        } else {
          await RemoteLogger.error('❌ STEP 4: PDF processing returned null');
        }
      } else {
        await RemoteLogger.error('❌ STEP 3: File bytes are null');
      }

      setState(() => _isProcessing = false);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ No se pudo procesar el PDF'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      setState(() => _isProcessing = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('CAE Checker'),
        backgroundColor: Colors.blue.shade700,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      drawer: _buildNavigationDrawer(),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.blue.shade50,
              Colors.green.shade50,
              Colors.blue.shade50,
            ],
          ),
        ),
        child: SafeArea(
          child: _currentRecord == null
              ? _buildUploadScreen()
              : _buildResultsScreen(_currentRecord!),
        ),
      ),
    );
  }
  
  /// Build navigation drawer with links to dashboard and admin panel
  Widget _buildNavigationDrawer() {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.blue.shade700, Colors.blue.shade900],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                const Icon(
                  Icons.euro_symbol,
                  size: 48,
                  color: Colors.white,
                ),
                const SizedBox(height: 12),
                const Text(
                  'CAE Monetizer',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                Text(
                  'Gestión de Certificados',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white.withOpacity(0.8),
                  ),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.home),
            title: const Text('Inicio'),
            onTap: () {
              Navigator.pop(context);
            },
          ),
          ListTile(
            leading: const Icon(Icons.dashboard),
            title: const Text('Mi Flota'),
            subtitle: const Text('Ver mis vehículos'),
            onTap: () {
              Navigator.pop(context);
              // Navigate to dashboard - requires user email
              _showEmailInputDialog(context, isDashboard: true);
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.admin_panel_settings),
            title: const Text('Panel de Admin'),
            subtitle: const Text('Gestionar leads'),
            onTap: () {
              Navigator.pop(context);
              _navigateToAdmin(context);
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Acerca de'),
            onTap: () {
              Navigator.pop(context);
              _showAboutDialog(context);
            },
          ),
        ],
      ),
    );
  }
  
  /// Show email input dialog for dashboard access
  void _showEmailInputDialog(BuildContext context, {required bool isDashboard}) {
    final emailController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Acceder a Mi Flota'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Introduce tu email para ver tus vehículos:'),
            const SizedBox(height: 16),
            TextField(
              controller: emailController,
              decoration: const InputDecoration(
                labelText: 'Email',
                hintText: 'tu@email.com',
                prefixIcon: Icon(Icons.email),
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.emailAddress,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              final email = emailController.text.trim();
              if (email.isNotEmpty && email.contains('@')) {
                Navigator.pop(context);
                _navigateToDashboard(context, email);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Por favor, introduce un email válido'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
  }
  
  /// Navigate to user dashboard
  void _navigateToDashboard(BuildContext context, String email) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DashboardScreen(userEmail: email),
      ),
    );
  }
  
  /// Navigate to admin panel
  void _navigateToAdmin(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const AdminScreen(),
      ),
    );
  }
  
  /// Show about dialog
  void _showAboutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('CAE Monetizer'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Versión 1.0.0',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 16),
            Text('Sistema de gestión de Certificados de Ahorro Energético (CAE) para el sector transporte.'),
            SizedBox(height: 12),
            Text('Basado en BOE-A-2024-23732'),
            SizedBox(height: 12),
            Text('© 2025 CAE Checker'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  Widget _buildUploadScreen() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Logo/Icon
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.blue.withOpacity(0.2),
                    blurRadius: 20,
                    spreadRadius: 5,
                  ),
                ],
              ),
              child: Icon(
                Icons.euro_symbol,
                size: 60,
                color: Colors.green.shade600,
              ),
            ),
            const SizedBox(height: 32),

            // Title
            Text(
              'Monetiza tu Informe DGT',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: Colors.blue.shade900,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),

            // Subtitle
            Text(
              'Convierte tus vehículos en\nCertificados de Ahorro Energético',
              style: TextStyle(
                fontSize: 18,
                color: Colors.grey.shade700,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 48),

            // Benefits Cards
            _buildBenefitCard(
              icon: Icons.flash_on,
              title: 'Proceso Instantáneo',
              subtitle: 'Análisis en segundos',
              color: Colors.orange,
            ),
            const SizedBox(height: 16),
            _buildBenefitCard(
              icon: Icons.verified,
              title: 'BOE Oficial',
              subtitle: 'Datos BOE-A-2024-23732',
              color: Colors.blue,
            ),
            const SizedBox(height: 16),
            _buildBenefitCard(
              icon: Icons.account_balance_wallet,
              title: 'Hasta €8M',
              subtitle: 'Por vehículo elegible',
              color: Colors.green,
            ),
            const SizedBox(height: 48),

            // Upload Button
            _isProcessing
                ? Column(
                    children: [
                      EuroLoadingIndicatorLarge(
                        color: Colors.green.shade600,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Analizando tu informe...',
                        style: TextStyle(
                          color: Colors.blue.shade700,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  )
                : ElevatedButton(
                    onPressed: _pickAndProcessPDF,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue.shade600,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 48,
                        vertical: 20,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                      elevation: 8,
                      shadowColor: Colors.blue.withOpacity(0.5),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(Icons.upload_file, size: 28),
                        SizedBox(width: 12),
                        Text(
                          'Subir Informe DGT',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
            const SizedBox(height: 24),

            // Google Sign-In button
            OutlinedButton.icon(
              onPressed: _handleDirectGoogleSignIn,
              icon: Image.network(
                'https://www.gstatic.com/firebasejs/ui/2.0.0/images/auth/google.svg',
                height: 24,
                errorBuilder: (context, error, stackTrace) {
                  return const Icon(Icons.g_mobiledata, size: 24);
                },
              ),
              label: const Text(
                'Iniciar sesión con Google',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.black87,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 18,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
                side: BorderSide(color: Colors.grey.shade300, width: 2),
                backgroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            
            Text(
              'Accede a tu panel de vehículos',
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade500,
                fontStyle: FontStyle.italic,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),

            // Info text
            Text(
              'Formato: PDF del Registro General de Vehículos',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBenefitCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.1),
            blurRadius: 10,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 32),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultsScreen(ITVRecord record) {
    final caeData = CaeCalculatorHelper.calculateForRecord(record);
    final measures = caeData['measures'] as Map<String, Map<String, dynamic>>?;
    final numberFormat = NumberFormat('#,##0', 'es_ES');

    return SingleChildScrollView(
      child: Column(
        children: [
          // Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.blue.shade600, Colors.blue.shade800],
              ),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.check_circle,
                  color: Colors.white,
                  size: 64,
                ),
                const SizedBox(height: 16),
                Text(
                  '¡Análisis Completado!',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  record.matricula,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w500,
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${record.marca ?? ''} ${record.modelo ?? ''}'.trim(),
                  style: const TextStyle(
                    fontSize: 16,
                    color: Colors.white60,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),

          // CAE Cards - Always show all 3 programs
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                // TRA050 Card - Always show
                _buildCaeCard(
                  title: 'TRA050',
                  subtitle: 'Renovación Eléctrica',
                  icon: Icons.electric_car,
                  color: Colors.green,
                  data: measures?['TRA050'] ?? {'eligible': false, 'note': 'Vehículo demasiado nuevo (<1 año)'},
                  numberFormat: numberFormat,
                  isLifetime: false, // Display annual values, not lifetime total
                ),
                
                const SizedBox(height: 16),

                // TRA020 Card - Always show
                _buildCaeCard(
                  title: 'TRA020',
                  subtitle: 'Telemática + Eco-conducción',
                  icon: Icons.speed,
                  color: Colors.blue,
                  data: measures?['TRA020'] ?? {'eligible': false, 'note': 'Sin datos de ITV o kilometraje insuficiente'},
                  numberFormat: numberFormat,
                  isLifetime: false,
                ),
                
                const SizedBox(height: 16),

                // TRA010 Card - Always show
                _buildCaeCard(
                  title: 'TRA010',
                  subtitle: 'Neumáticos Alta Eficiencia',
                  icon: Icons.circle_outlined,
                  color: Colors.purple,
                  data: measures?['TRA010'] ?? {'eligible': false, 'note': 'Vehículo no es diesel'},
                  numberFormat: numberFormat,
                  isLifetime: false,
                ),

                const SizedBox(height: 32),

                // Claim Button
                if (measures != null && measures.isNotEmpty)
                  _buildClaimButton(measures, numberFormat),

                const SizedBox(height: 24),

                // New Analysis Button
                OutlinedButton(
                  onPressed: () {
                    setState(() {
                      _currentRecord = null;
                    });
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.blue.shade700,
                    side: BorderSide(color: Colors.blue.shade300, width: 2),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 16,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25),
                    ),
                  ),
                  child: const Text(
                    'Analizar Otro Vehículo',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCaeCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required Map<String, dynamic> data,
    required NumberFormat numberFormat,
    required bool isLifetime,
  }) {
    final eligible = data['eligible'] != false;
    final caeAmount = isLifetime 
        ? (data['cae_total'] ?? 0)
        : (data['cae_anual'] ?? 0);
    final eurMin = isLifetime
        ? (data['eur_min'] ?? 0)
        : (data['eur_anual_min'] ?? 0);
    final eurMax = isLifetime
        ? (data['eur_max'] ?? 0)
        : (data['eur_anual_max'] ?? 0);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.2),
            blurRadius: 15,
            spreadRadius: 2,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [color.withOpacity(0.8), color.withOpacity(1.0)],
              ),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: Colors.white, size: 32),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
                if (eligible)
                  const Icon(
                    Icons.check_circle,
                    color: Colors.white,
                    size: 32,
                  ),
              ],
            ),
          ),

          // Content
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                // Eligibility Status
                Row(
                  children: [
                    Icon(
                      eligible ? Icons.verified : Icons.cancel,
                      color: eligible ? Colors.green : Colors.red,
                      size: 24,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        eligible ? 'Elegible' : 'No Elegible',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: eligible ? Colors.green.shade700 : Colors.red.shade700,
                        ),
                      ),
                    ),
                  ],
                ),
                
                if (eligible) ...[
                  const SizedBox(height: 24),
                  
                  // CAE Amount
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        Text(
                          isLifetime ? 'Total CAE' : 'CAE Anual',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${numberFormat.format(caeAmount)} CAE${isLifetime ? '' : '/año'}',
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 16),
                  
                  // Euro Value
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.amber.shade50, Colors.amber.shade100],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.amber.shade300,
                        width: 2,
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(Icons.euro, color: Colors.amber, size: 32),
                            SizedBox(width: 8),
                            Text(
                              'Valor Estimado',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '€${numberFormat.format(eurMin)} - €${numberFormat.format(eurMax)}',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: Colors.green.shade700,
                          ),
                        ),
                        if (!isLifetime)
                          Text(
                            'por año',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade600,
                            ),
                          ),
                      ],
                    ),
                  ),
                  
                  // Details
                  if (data['notas'] != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      data['notas'],
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ] else ...[
                  const SizedBox(height: 16),
                  Text(
                    data['note'] ?? 'No cumple los requisitos de elegibilidad',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotEligibleCard(ITVRecord record) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.orange.withOpacity(0.2),
            blurRadius: 15,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(
            Icons.info_outline,
            size: 64,
            color: Colors.orange.shade600,
          ),
          const SizedBox(height: 16),
          Text(
            'Vehículo No Elegible',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade900,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Este vehículo actualmente no es elegible para ningún programa CAE.',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey.shade700,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Posibles razones:',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade900,
                  ),
                ),
                const SizedBox(height: 8),
                _buildReasonItem('Vehículo demasiado nuevo (<1 año)'),
                _buildReasonItem('Sin historial de ITV'),
                _buildReasonItem('Tipo de vehículo no elegible'),
                _buildReasonItem('Kilometraje insuficiente'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReasonItem(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.circle,
            size: 8,
            color: Colors.grey.shade600,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClaimButton(
    Map<String, Map<String, dynamic>> measures,
    NumberFormat numberFormat,
  ) {
    // Calculate total potential value
    int totalMin = 0;
    int totalMax = 0;

    for (var measure in measures.values) {
      if (measure['eligible'] == false) continue;
      
      if (measure.containsKey('eur_min')) {
        totalMin += (measure['eur_min'] as num).toInt();
        totalMax += (measure['eur_max'] as num).toInt();
      }
      if (measure.containsKey('eur_anual_min')) {
        totalMin += (measure['eur_anual_min'] as num).toInt();
        totalMax += (measure['eur_anual_max'] as num).toInt();
      }
    }

    return Column(
      children: [
        // Total Summary
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.green.shade400, Colors.green.shade600],
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              const Text(
                'Valor Total Estimado',
                style: TextStyle(
                  fontSize: 18,
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '€${numberFormat.format(totalMin)} - €${numberFormat.format(totalMax)}',
                style: const TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
        
        const SizedBox(height: 24),

        // Claim Button
        ElevatedButton(
          onPressed: () async {
            // Navigate to authentication screen
            await RemoteLogger.info('\n\n🟢🟢🟢 STEP 6: RECLAMAR BUTTON CLICKED 🟢🟢🟢');
            await RemoteLogger.info('   _currentRecord exists: ${_currentRecord != null}');
            
            final caeCalc = _currentRecord?.caeCalculation;
            await RemoteLogger.info('   caeCalculation keys: ${caeCalc?.keys}');
            
            // FIXED: Changed 'results' to 'measures' - the correct key returned by calculateForRecord()
            final caeResults = caeCalc != null && caeCalc['measures'] != null
                ? caeCalc['measures'] as Map<String, Map<String, dynamic>>
                : null;
            
            await RemoteLogger.info('   caeResults keys: ${caeResults?.keys}');
            
            // ✅ CRITICAL FIX: Always allow saving data, even if CAE calculation failed
            if (caeResults == null) {
              await RemoteLogger.info('   ⚠️  No CAE measures available - will save vehicle data only');
            }
            
            // ✅ SMART FLOW: Check if user is already logged in
            await RemoteLogger.info('\n🔍 STEP 6.5: Checking if user already logged in...');
            final userSession = await UserSessionService.getUserSession();
            final isLoggedIn = await UserSessionService.isLoggedIn();
            
            await RemoteLogger.info('   isLoggedIn: $isLoggedIn');
            if (userSession != null) {
              await RemoteLogger.info('   User email: ${userSession['email']}');
              await RemoteLogger.info('   Has google_profile: ${userSession['google_profile'] != null}');
            }
            
            // If user is already logged in with google_profile, save directly without showing AuthScreen
            if (isLoggedIn && userSession != null && userSession['google_profile'] != null) {
              await RemoteLogger.info('\n✅ User already logged in - saving document automatically...');
              
              final vehicleData = _currentRecord != null
                  ? {
                      'matricula': _currentRecord!.matricula,
                      'tipo': _currentRecord!.tipoVehiculo,
                      'fecha_matriculacion': _currentRecord!.fechaMatriculacion?.toString(),
                    }
                  : null;
              
              // Prepare lead data with cached google_profile
              final leadData = <String, dynamic>{
                'name': userSession['name'],
                'email': userSession['email'],
                'phone': '',
                'company': '',
                'auth_method': 'google',
                'google_uid': userSession['uid'],
                'google_profile': userSession['google_profile'],  // ← Cached profile from session
                'vehicle_data': vehicleData ?? {},
                'cae_results': caeResults ?? {},
                'created_at': DateTime.now().toUtc().toIso8601String(),
                'gdpr_consent': true,
                'gdpr_consent_date': DateTime.now().toUtc().toIso8601String(),
              };
              
              await RemoteLogger.info('   Saving lead with cached google_profile...');
              await FirebaseService.saveLead(leadData);
              await RemoteLogger.info('   ✅ Document saved successfully!');
              
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('✅ ¡Documento guardado con éxito!'),
                    backgroundColor: Colors.green,
                    duration: Duration(seconds: 3),
                  ),
                );
                
                // Navigate directly to Dashboard
                await RemoteLogger.info('   🚀 Navigating to Dashboard...');
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => DashboardScreen(
                      userEmail: userSession['email'] as String,
                    ),
                  ),
                );
              }
              
              return; // Skip AuthScreen - already handled
            }
            
            // User not logged in or missing google_profile - show AuthScreen
            await RemoteLogger.info('\n🔵 STEP 7: Opening AuthScreen (user not logged in)...');    
            final result = await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => AuthScreen(
                  vehicleData: _currentRecord != null
                      ? {
                          'matricula': _currentRecord!.matricula,
                          'tipo': _currentRecord!.tipoVehiculo,
                          'fecha_matriculacion': _currentRecord!.fechaMatriculacion?.toString(),
                        }
                      : null,
                  caeResults: caeResults, // Can be null - AuthScreen handles this
                ),
              ),
            );

            // Navigate to Dashboard screen after successful authentication
            await RemoteLogger.info('\n\n🟢🟢🟢 STEP 8: AUTH SCREEN RETURNED 🟢🟢🟢');
            await RemoteLogger.info('   result: $result');
            await RemoteLogger.info('   result type: ${result.runtimeType}');
            await RemoteLogger.info('   mounted: $mounted');
            
            if (result != null && mounted) {
              // Handle both old (bool) and new (Map) return formats
              String? userEmail;
              
              if (result is Map<String, dynamic> && result['success'] == true) {
                await RemoteLogger.info('   ✅ Got Map result with success=true');
                userEmail = result['email'] as String?;
                await RemoteLogger.info('   userEmail from result: $userEmail');
              } else if (result == true) {
                await RemoteLogger.info('   ✅ Got boolean true result');
                // Fallback: get from session
                final userSession = await UserSessionService.getUserSession();
                userEmail = userSession?['email'];
                await RemoteLogger.info('   userEmail from session: $userEmail');
              } else {
                await RemoteLogger.error('   ❌ Result format not recognized: $result');
              }
              
              if (userEmail != null && userEmail.isNotEmpty) {
                await RemoteLogger.info('   🚀 Navigating to Dashboard with email: $userEmail');
                // Navigate to dashboard/reports screen
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => DashboardScreen(
                      userEmail: userEmail!, // Safe because of null check above
                    ),
                  ),
                );
              } else {
                await RemoteLogger.error('   ❌ userEmail is null or empty, NOT navigating');
              }
            } else {
              await RemoteLogger.error('   ❌ result is null or not mounted');
            }
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green.shade600,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(
              horizontal: 48,
              vertical: 20,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30),
            ),
            elevation: 10,
            shadowColor: Colors.green.withOpacity(0.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(Icons.account_balance_wallet, size: 28),
              SizedBox(width: 12),
              Text(
                'Reclamar Mi Dinero',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Disclaimer
        Text(
          'Fuente: BOE-A-2024-23732 | Precio CAE: €58-€72 (dic 2025)',
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade600,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
