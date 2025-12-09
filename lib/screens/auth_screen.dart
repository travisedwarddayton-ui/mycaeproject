import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'dart:html' as html;
import '../widgets/euro_loading_indicator.dart';
import '../services/firebase_service.dart';
import '../services/google_auth_web_bridge.dart';
import '../services/user_session_service.dart';
import 'dashboard_screen.dart';

/// Authentication screen for user sign-up
/// Appears when user clicks "Reclamar Mi Dinero" button
class AuthScreen extends StatefulWidget {
  final Map<String, dynamic>? vehicleData;
  final Map<String, Map<String, dynamic>>? caeResults;

  const AuthScreen({
    Key? key,
    this.vehicleData,
    this.caeResults,
  }) : super(key: key);

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _companyController = TextEditingController();
  
  bool _isLoading = false;
  bool _agreedToTerms = false;

  @override
  void initState() {
    super.initState();
    // ✅ DISABLED: No longer checking for redirect result
    // We now use popup-based auth which returns immediately
    // OLD CODE: Would cause duplicate save with empty data
    // if (kIsWeb) {
    //   WidgetsBinding.instance.addPostFrameCallback((_) {
    //     _checkGoogleAuthRedirectResult();
    //   });
    // }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _companyController.dispose();
    super.dispose();
  }
  
  /// Check if user just returned from Google Auth redirect
  Future<void> _checkGoogleAuthRedirectResult() async {
    print('🔍 Checking for Google Auth redirect result...');
    
    try {
      final bridge = GoogleAuthWebBridge();
      final userData = await bridge.checkRedirectResult();
      
      if (userData != null) {
        print('✅ Found redirect result!');
        print('   Name: ${userData['name']}');
        print('   Email: ${userData['email']}');
        print('   UID: ${userData['uid']}');
        
        // Retrieve stored vehicle data from localStorage
        final storage = html.window.localStorage;
        final vehicleDataJson = storage['pending_google_auth_vehicle_data'];
        final caeResultsJson = storage['pending_google_auth_cae_results'];
        final gdprConsent = storage['pending_google_auth_gdpr_consent'] == 'true';
        
        if (vehicleDataJson != null && caeResultsJson != null && gdprConsent) {
          print('✅ Found stored vehicle data and GDPR consent');
          
          // Parse stored data
          final vehicleData = jsonDecode(vehicleDataJson) as Map<String, dynamic>;
          final caeResults = jsonDecode(caeResultsJson) as Map<String, dynamic>;
          
          // Save lead data
          await _saveGoogleAuthLead(userData, vehicleData, caeResults);
          
          // Clear stored data
          storage.remove('pending_google_auth_vehicle_data');
          storage.remove('pending_google_auth_cae_results');
          storage.remove('pending_google_auth_gdpr_consent');
        } else {
          print('⚠️ No stored vehicle data found - user may have navigated away');
        }
      } else {
        print('ℹ️ No redirect result (user has not signed in with Google)');
      }
    } catch (e) {
      print('❌ Error checking redirect result: $e');
    }
  }
  
  /// Save lead data after Google Auth redirect
  Future<void> _saveGoogleAuthLead(
    Map<String, String> userData,
    Map<String, dynamic> vehicleData,
    Map<String, dynamic> caeResults,
  ) async {
    print('💾 Saving Google Auth lead data...');
    
    setState(() {
      _isLoading = true;
    });
    
    try {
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

      await FirebaseService.saveLead(leadData);

      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('¡Autenticación con Google exitosa!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );

        Navigator.pop(context, true);
      }
    } catch (e) {
      print('❌ Error saving Google Auth lead: $e');
      
      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al guardar los datos: $e'),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 6),
          ),
        );
      }
    }
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (!_agreedToTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Debe aceptar los términos y condiciones'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Save lead data to Firebase Firestore
      final leadData = {
        // Account Information
        'name': _nameController.text,
        'email': _emailController.text,
        'phone': _phoneController.text,
        'company': _companyController.text.isEmpty ? null : _companyController.text,
        'auth_method': 'email',
        
        // Vehicle Data
        'vehicle_data': widget.vehicleData ?? {},
        
        // CAE Evaluation Results (TRA050, TRA020, TRA010)
        'cae_results': widget.caeResults ?? {},
        
        // Metadata
        'created_at': DateTime.now().toIso8601String(),
        'gdpr_consent': true,
        'gdpr_consent_date': DateTime.now().toIso8601String(),
      };

      await FirebaseService.saveLead(leadData);

      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('¡Registro exitoso! Nos pondremos en contacto pronto.'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );

        // Return to previous screen
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        // Extract user-friendly error message
        String errorMessage = 'Error al guardar los datos';
        if (e.toString().contains('Firebase no está configurado')) {
          errorMessage = 'Sistema temporalmente no disponible. Por favor, inténtelo más tarde o contacte con nosotros directamente.';
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 6),
            action: SnackBarAction(
              label: 'Cerrar',
              textColor: Colors.white,
              onPressed: () {},
            ),
          ),
        );
      }
    }
  }

  Future<void> _signInWithGoogle() async {
    print('🟢 ====================================');
    print('🟢 GOOGLE SIGN-IN BUTTON CLICKED');
    print('🟢 ====================================');
    
    // GDPR Compliance: Require consent before Google sign-in
    print('🔍 Step 1: Checking GDPR consent...');
    print('   GDPR agreed: $_agreedToTerms');
    
    if (!_agreedToTerms) {
      print('❌ GDPR not accepted - showing error');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Debe aceptar el procesamiento de datos (RGPD) antes de continuar'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 3),
        ),
      );
      return;
    }
    
    print('✅ GDPR accepted - proceeding');

    // ✅ POPUP-BASED AUTH: No need for OAuth state or localStorage
    // Data stays in memory (widget.vehicleData and widget.caeResults)
    print('\n🔍 Step 2: Using POPUP-based authentication');
    print('   vehicleData available: ${widget.vehicleData != null}');
    print('   caeResults available: ${widget.caeResults != null}');
    if (widget.caeResults != null) {
      print('   caeResults keys: ${widget.caeResults!.keys}');
    }

    try {
      print('\n🔍 Step 3: Creating GoogleAuthWebBridge instance...');
      final bridge = GoogleAuthWebBridge();
      print('✅ GoogleAuthWebBridge created');
      
      // 🔧 CRITICAL FIX: Serialize vehicleData and caeResults before redirect
      // This data will be saved to sessionStorage BEFORE Google redirect
      final stateData = jsonEncode({
        'vehicle_data': widget.vehicleData,
        'cae_results': widget.caeResults,
      });
      
      print('\n📦 Step 3.5: Preparing data for sessionStorage backup...');
      print('   vehicle_data: ${widget.vehicleData != null ? "✅ Present (${widget.vehicleData!['matricula']})" : "❌ Missing"}');
      print('   cae_results: ${widget.caeResults != null ? "✅ Present (${widget.caeResults!.keys.length} measures)" : "❌ Missing"}');
      print('   stateData length: ${stateData.length} bytes');
      print('   This data will survive the Google redirect!');
      
      print('\n🔍 Step 4: Opening Google Sign-In with data backup...');
      print('   This will redirect to Google (page will reload)');
      print('   Data backed up to sessionStorage before redirect');
      
      final userData = await bridge.signInWithGoogle(stateData: stateData);
      
      print('✅ Step 5: Got user data from Google!');
      print('   Name: ${userData['name']}');
      print('   Email: ${userData['email']}');
      print('   UID: ${userData['uid']}');
      
      if (kDebugMode) {
        debugPrint('✅ Auth Screen: Got user data from Google:');
        debugPrint('   Name: ${userData['name']}');
        debugPrint('   Email: ${userData['email']}');
        debugPrint('   UID: ${userData['uid']}');
      }
      
      // Extract real Google user data
      final googleUserName = userData['name'] ?? 'Usuario Google';
      final googleUserEmail = userData['email'] ?? '';
      final googleUserId = userData['uid'] ?? '';
      
      // ✅ CRITICAL FIX: Extract google_profile if available from JavaScript bridge
      final googleProfile = userData['google_profile'] as Map<String, dynamic>?;
      
      print('\n🔍 Google Profile Data Check:');
      print('   google_profile available: ${googleProfile != null}');
      if (googleProfile != null) {
        final populatedFields = googleProfile.entries.where((e) => e.value != null).length;
        print('   google_profile populated fields: $populatedFields/${googleProfile.length}');
        print('   Sample fields:');
        print('     - sub: ${googleProfile['sub']}');
        print('     - given_name: ${googleProfile['given_name']}');
        print('     - family_name: ${googleProfile['family_name']}');
        print('     - email_verified: ${googleProfile['email_verified']}');
        print('     - locale: ${googleProfile['locale']}');
      }

      // Save lead data to Firebase Firestore
      final leadData = <String, dynamic>{
        // Account Information (from REAL Google account)
        'name': googleUserName,
        'email': googleUserEmail,
        'phone': '', // Empty string instead of null
        'company': '',
        'auth_method': 'google',
        'google_uid': googleUserId, // Store Google UID for tracking
        
        // ✅ CRITICAL FIX: Include complete google_profile from OpenID Connect token
        'google_profile': googleProfile ?? <String, dynamic>{},
        
        // Vehicle Data - ensure simple Map<String, dynamic>
        'vehicle_data': widget.vehicleData != null 
            ? Map<String, dynamic>.from(widget.vehicleData!)
            : <String, dynamic>{},
        
        // CAE Evaluation Results (TRA050, TRA020, TRA010)
        // ✅ CRITICAL: Deep clone to ensure JSON-serializable
        'cae_results': widget.caeResults != null && widget.caeResults!.isNotEmpty
            ? Map<String, dynamic>.from(
                widget.caeResults!.map((key, value) => 
                  MapEntry(key, Map<String, dynamic>.from(value))
                )
              )
            : <String, dynamic>{},
        
        // Metadata - use UTC timestamps as ISO strings
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'gdpr_consent': true,
        'gdpr_consent_date': DateTime.now().toUtc().toIso8601String(),
      };
      
      print('\n🧪 🧪 🧪 BEFORE FirebaseService.saveLead():');
      print('   leadData type: ${leadData.runtimeType}');
      print('   vehicle_data type: ${leadData['vehicle_data'].runtimeType}');
      print('   cae_results type: ${leadData['cae_results'].runtimeType}');
      print('   cae_results isEmpty: ${(leadData['cae_results'] as Map).isEmpty}');
      if ((leadData['cae_results'] as Map).isNotEmpty) {
        print('   cae_results keys: ${(leadData['cae_results'] as Map).keys.toList()}');
      }

      await FirebaseService.saveLead(leadData);

      // ✅ Save user session for persistent login (with google_profile)
      await UserSessionService.saveUserSession(
        uid: googleUserId,
        email: googleUserEmail,
        name: googleUserName,
        googleProfile: googleProfile,  // ← NEW: Persist google_profile in session
      );
      print('✅ User session saved - user is now logged in (with google_profile)');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('✅ ¡Documento guardado con éxito!'),
                const SizedBox(height: 4),
                Text(
                  'Haz clic en "Mis Informes" para ver todos tus documentos',
                  style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.9)),
                ),
              ],
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: 'VER INFORMES',
              textColor: Colors.white,
              onPressed: () {
                // User can click this to go to reports
              },
            ),
          ),
        );

        // Return success to HomeScreen so it can navigate to Dashboard
        final returnData = {
          'success': true,
          'email': googleUserEmail,
          'name': googleUserName,
          'uid': googleUserId,
          'google_profile': googleProfile,  // ← NEW: Include google_profile in return
        };
        print('\n🎯 AUTH SUCCESS - Returning to HomeScreen:');
        print('   returnData keys: ${returnData.keys.toList()}');
        print('   google_profile included: ${returnData['google_profile'] != null}');
        Navigator.pop(context, returnData);
      }
    } catch (e) {
      print('❌ ====================================');
      print('❌ GOOGLE SIGN-IN ERROR CAUGHT');
      print('❌ ====================================');
      print('❌ Error type: ${e.runtimeType}');
      print('❌ Error message: $e');
      print('❌ Error toString: ${e.toString()}');
      
      if (mounted) {
        // No need to set _isLoading = false since we never set it to true for redirects

        // Extract user-friendly error message
        String errorMessage = e.toString();
        
        print('🔍 Processing error message: $errorMessage');
        
        // Handle specific error messages from GoogleAuthService
        if (errorMessage.contains('cancelled by user')) {
          errorMessage = 'Inicio de sesión cancelado';
        } else if (errorMessage.contains('cuenta con este email')) {
          errorMessage = 'Ya existe una cuenta con este email';
        } else if (errorMessage.contains('no está habilitado')) {
          errorMessage = 'Google Sign-In no está habilitado. Contacte al administrador';
        } else if (errorMessage.contains('conexión')) {
          errorMessage = 'Error de conexión. Verifica tu internet';
        } else {
          errorMessage = 'Error al autenticar con Google';
        }
        if (e.toString().contains('Firebase no está configurado')) {
          errorMessage = 'Sistema temporalmente no disponible. Por favor, inténtelo más tarde o contacte con nosotros directamente.';
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 6),
            action: SnackBarAction(
              label: 'Cerrar',
              textColor: Colors.white,
              onPressed: () {},
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              const Icon(
                Icons.account_circle,
                size: 80,
                color: Colors.green,
              ),
              const SizedBox(height: 20),
              const Text(
                'Crear Cuenta',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              const Text(
                'Regístrese para reclamar su CAE y comenzar a monetizar',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.black54,
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),

              // GDPR Compliance - Must accept FIRST before any sign-up method
              _buildGdprConsentBox(),

              const SizedBox(height: 32),

              // Google Sign-In Button
              _buildGoogleSignInButton(),
              
              const SizedBox(height: 24),
              
              // Divider
              Row(
                children: [
                  Expanded(child: Divider(color: Colors.grey[400])),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'O registrarse con email',
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 14,
                      ),
                    ),
                  ),
                  Expanded(child: Divider(color: Colors.grey[400])),
                ],
              ),
              
              const SizedBox(height: 24),

              // Email Form
              Form(
                key: _formKey,
                child: Column(
                  children: [
                    _buildTextField(
                      controller: _nameController,
                      label: 'Nombre Completo',
                      icon: Icons.person,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Por favor ingrese su nombre';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      controller: _emailController,
                      label: 'Email',
                      icon: Icons.email,
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Por favor ingrese su email';
                        }
                        if (!value.contains('@')) {
                          return 'Email inválido';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      controller: _phoneController,
                      label: 'Teléfono',
                      icon: Icons.phone,
                      keyboardType: TextInputType.phone,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Por favor ingrese su teléfono';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      controller: _companyController,
                      label: 'Empresa (Opcional)',
                      icon: Icons.business,
                      required: false,
                    ),
                  ],
                ),
              ),


              // Submit Button
              ElevatedButton(
                onPressed: _isLoading ? null : _submitForm,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                child: _isLoading
                    ? const EuroLoadingIndicatorSmall(
                        color: Colors.white,
                      )
                    : const Text(
                        'Crear Cuenta',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),

              const SizedBox(height: 16),

              // Enhanced Privacy Notice (GDPR Compliant)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.green[200]!),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.lock_outline, color: Colors.green[700], size: 22),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Protección de Datos RGPD',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Colors.green[900],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildPrivacyPoint('Sus datos están cifrados y almacenados de forma segura'),
                    _buildPrivacyPoint('Solo se utilizarán para procesar su solicitud de CAE'),
                    _buildPrivacyPoint('No compartimos sus datos con terceros sin consentimiento'),
                    _buildPrivacyPoint('Puede solicitar la eliminación de sus datos en cualquier momento'),
                    const SizedBox(height: 8),
                    Text(
                      'Base legal: Consentimiento explícito (Art. 6.1.a RGPD)',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey[700],
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGoogleSignInButton() {
    return OutlinedButton.icon(
      onPressed: _signInWithGoogle,  // Always enabled - checks GDPR inside
      icon: Image.network(
        'https://www.gstatic.com/firebasejs/ui/2.0.0/images/auth/google.svg',
        height: 24,
        errorBuilder: (context, error, stackTrace) {
          return const Icon(Icons.g_mobiledata, size: 24);
        },
      ),
      label: const Text(
        'Continuar con Google',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.black87,
        padding: const EdgeInsets.symmetric(vertical: 18),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        side: BorderSide(color: Colors.grey[300]!),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    bool required = true,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: required ? validator : null,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: Colors.green),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey[300]!),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey[300]!),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.green, width: 2),
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),
      ),
    );
  }

  Widget _buildGdprRight(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(Icons.check_circle, size: 14, color: Colors.green[600]),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey[800],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrivacyPoint(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.check_circle, size: 16, color: Colors.green[600]),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey[800],
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGdprConsentBox() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: _agreedToTerms,
                onChanged: (value) {
                  setState(() {
                    _agreedToTerms = value ?? false;
                  });
                },
                activeColor: Colors.green,
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      _agreedToTerms = !_agreedToTerms;
                    });
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: RichText(
                      text: TextSpan(
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.black87,
                          height: 1.5,
                        ),
                        children: [
                          const TextSpan(
                            text: 'Acepto el procesamiento de mis datos personales de acuerdo con el ',
                          ),
                          TextSpan(
                            text: 'RGPD (Reglamento General de Protección de Datos)',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.blue[900],
                            ),
                          ),
                          const TextSpan(
                            text: ' y los ',
                          ),
                          TextSpan(
                            text: 'términos y condiciones',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              decoration: TextDecoration.underline,
                              color: Colors.blue[900],
                            ),
                          ),
                          const TextSpan(
                            text: '.',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // GDPR Rights Information
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.shield_outlined, size: 18, color: Colors.blue[700]),
                    const SizedBox(width: 8),
                    Text(
                      'Sus derechos RGPD:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: Colors.blue[900],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildGdprRight('Acceso a sus datos personales'),
                _buildGdprRight('Rectificación de datos incorrectos'),
                _buildGdprRight('Supresión ("derecho al olvido")'),
                _buildGdprRight('Portabilidad de datos'),
                _buildGdprRight('Oposición al procesamiento'),
                const SizedBox(height: 8),
                Text(
                  'Puede ejercer estos derechos contactando: privacy@cae-express.es',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey[700],
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
