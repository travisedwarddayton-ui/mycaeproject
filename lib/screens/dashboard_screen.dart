import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:html' as html;
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'vehicle_detail_screen.dart';
import '../services/itv_processor_service.dart';

/// Dashboard showing user's vehicle fleet with CAE values
class DashboardScreen extends StatefulWidget {
  final String userEmail;
  
  const DashboardScreen({
    Key? key,
    required this.userEmail,
  }) : super(key: key);

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  List<Map<String, dynamic>> _userLeads = [];
  bool _isLoading = true;
  bool _isUploading = false;  // 🆕 PHASE 1: Upload state guard
  String? _error;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  
  @override
  void initState() {
    super.initState();
    
    // 🛡️ CRITICAL FIX: Clear stale localStorage data on dashboard init
    // Prevents app from trying to process incomplete/stale pending auth data
    final storage = html.window.localStorage;
    if (storage.containsKey('pending_google_auth_cae_results')) {
      final caeResultsJson = storage['pending_google_auth_cae_results'];
      if (caeResultsJson != null) {
        try {
          final caeResults = json.decode(caeResultsJson) as Map<String, dynamic>;
          if (caeResults.isEmpty) {
            if (kDebugMode) {
              debugPrint('🧹 Clearing stale localStorage data (empty caeResults)');
            }
            storage.remove('pending_google_auth_vehicle_data');
            storage.remove('pending_google_auth_cae_results');
            storage.remove('pending_google_auth_gdpr_consent');
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('⚠️ Error checking caeResults, clearing anyway: $e');
          }
          storage.remove('pending_google_auth_vehicle_data');
          storage.remove('pending_google_auth_cae_results');
          storage.remove('pending_google_auth_gdpr_consent');
        }
      }
    }
    
    _loadUserLeads();
    
    // 🚨 SAFETY: Force stop loading after 15 seconds max (prevent infinite loading)
    Future.delayed(const Duration(seconds: 15), () {
      if (mounted && _isLoading) {
        if (kDebugMode) {
          debugPrint('⚠️ SAFETY TIMEOUT: Forcing _isLoading = false after 15 seconds');
        }
        setState(() {
          _isLoading = false;
          if (_error == null) {
            _error = 'Timeout loading vehicles. Please try logging out and back in.';
          }
        });
      }
    });
  }
  
  Future<void> _loadUserLeads() async {
    // 🚨 CRITICAL DEBUG: Log what email we received
    if (kDebugMode) {
      debugPrint('═══════════════════════════════════════════════════════════════');
      debugPrint('🔍 DASHBOARD _loadUserLeads() called');
      debugPrint('   widget.userEmail: "${widget.userEmail}"');
      debugPrint('   widget.userEmail.isEmpty: ${widget.userEmail.isEmpty}');
      debugPrint('═══════════════════════════════════════════════════════════════');
    }
    
    setState(() {
      _isLoading = true;
      _error = null;
    });
    
    // 🔥 NEW: Try to get email from session token if widget.userEmail is empty
    String userEmail = widget.userEmail;
    
    if (userEmail.isEmpty) {
      if (kDebugMode) {
        debugPrint('⚠️ No email provided to Dashboard, checking session token...');
      }
      
      // Try to get email from server session
      final sessionToken = html.window.localStorage['cae_session_token'];
      if (sessionToken != null && sessionToken.isNotEmpty) {
        try {
          final sessionResponse = await http.get(
            Uri.parse('/api/auth/session'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $sessionToken',
            },
          );
          
          if (sessionResponse.statusCode == 200) {
            final sessionData = json.decode(sessionResponse.body);
            userEmail = sessionData['email'] ?? '';
            
            if (kDebugMode) {
              debugPrint('✅ Got email from session token: $userEmail');
            }
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('❌ Session token validation failed: $e');
          }
        }
      }
    }
    
    // 🚨 MOBILE DEBUG: Show what email we're looking up
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('📡 DASHBOARD: Loading documents...\nEmail: $userEmail\nEndpoint: /api/leads/user/${Uri.encodeComponent(userEmail)}'),
          duration: const Duration(seconds: 4),
          backgroundColor: Colors.purple,
        ),
      );
    }
    
    try {
      // Use relative URL - proxy server will forward to port 5061
      final apiUrl = '/api/leads/user/${Uri.encodeComponent(userEmail)}';
      debugPrint('📡 Calling API: $apiUrl');
      
      final response = await http.get(
        Uri.parse(apiUrl),
        headers: {'Content-Type': 'application/json'},
      );
      
      debugPrint('📡 API Response: ${response.statusCode}');
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final leads = (data['leads'] as List)
            .map((lead) => lead as Map<String, dynamic>)
            .toList();
        
        // 🚨 MOBILE DEBUG: Show how many documents found
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ API RESPONSE: ${leads.length} documents found\nFor email: ${widget.userEmail}'),
              duration: const Duration(seconds: 3),
              backgroundColor: leads.isEmpty ? Colors.orange : Colors.green,
            ),
          );
        }
        
        // 🆕 Sort by € value descending (highest potential first)
        leads.sort((a, b) {
          int aValue = 0;
          int bValue = 0;
          
          final aCae = a['cae_results'] as Map<String, dynamic>?;
          final bCae = b['cae_results'] as Map<String, dynamic>?;
          
          // Only process if cae_results contains actual measures (not just error status)
          if (aCae != null && !aCae.containsKey('eligible') && !aCae.containsKey('error')) {
            for (var measure in aCae.values) {
              if (measure is Map && measure['eligible'] != false) {
                aValue += (measure['eur_anual_max'] as num?)?.toInt() ?? 0;
              }
            }
          }
          
          if (bCae != null && !bCae.containsKey('eligible') && !bCae.containsKey('error')) {
            for (var measure in bCae.values) {
              if (measure is Map && measure['eligible'] != false) {
                bValue += (measure['eur_anual_max'] as num?)?.toInt() ?? 0;
              }
            }
          }
          
          return bValue.compareTo(aValue); // Descending
        });
        
        setState(() {
          _userLeads = leads;
          _isLoading = false;
        });
      } else {
        throw Exception('Failed to load leads: ${response.statusCode}');
      }
    } catch (e) {
      setState(() {
        _error = 'Error loading vehicles: $e';
        _isLoading = false;
      });
    } finally {
      // 🚨 SAFETY: Guarantee loading state is always cleared
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
  
  /// Logout user and clear session
  Future<void> _logout() async {
    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2C3E50),
        title: const Text(
          '¿Cerrar sesión?',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          '¿Estás seguro de que quieres cerrar sesión?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    
    if (confirmed != true) return;
    
    try {
      // Clear ALL session data from localStorage
      html.window.localStorage.remove('cae_session_token');
      html.window.localStorage.remove('user_email');
      html.window.localStorage.remove('user_session');
      
      // Clear any cached data
      if (kDebugMode) {
        debugPrint('🚪 Logout: Cleared session data');
      }
      
      // Show logout message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Sesión cerrada correctamente'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }
      
      // Small delay to show the message
      await Future.delayed(const Duration(milliseconds: 500));
      
      // Force navigation to root and clear everything
      if (mounted) {
        // Try multiple navigation strategies to ensure clean logout
        Navigator.of(context).pushNamedAndRemoveUntil(
          '/',
          (route) => false,
        );
        
        // Fallback: reload the page (web-only)
        Future.delayed(const Duration(milliseconds: 100), () {
          html.window.location.reload();
        });
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('❌ Logout error: $e');
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al cerrar sesión: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
  
  /// Upload new PDF from dashboard
  Future<void> _uploadNewPDF() async {
    // 🚨 PHASE 1: Prevent duplicate uploads
    if (_isUploading) {
      if (kDebugMode) {
        debugPrint('⚠️ Upload already in progress, ignoring duplicate request');
      }
      return;
    }
    
    try {
      // Pick PDF file
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        withData: true,
      );
      
      if (result == null || result.files.isEmpty) {
        return; // User cancelled
      }
      
      final file = result.files.first;
      
      // 🌐 WEB FIX: Ensure bytes are loaded
      Uint8List? pdfBytes = file.bytes;
      
      if (pdfBytes == null || pdfBytes.isEmpty) {
        if (kDebugMode) {
          debugPrint('⚠️ file.bytes is null/empty, attempting to read from stream...');
        }
        
        // Try reading from stream (web fallback)
        try {
          if (file.readStream != null) {
            final chunks = <int>[];
            await for (var chunk in file.readStream!) {
              chunks.addAll(chunk);
            }
            pdfBytes = Uint8List.fromList(chunks);
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('❌ Failed to read from stream: $e');
          }
        }
      }
      
      // Final check
      if (pdfBytes == null || pdfBytes.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Error: No se pudo leer el archivo PDF'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }
      
      if (kDebugMode) {
        debugPrint('✅ PDF bytes loaded: ${pdfBytes.length} bytes');
      }
      
      // 🔒 PHASE 1: Lock upload state
      setState(() {
        _isUploading = true;
      });
      
      if (kDebugMode) {
        debugPrint('🚀 Upload started: ${file.name}');
      }
      
      // Show upload dialog
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            backgroundColor: const Color(0xFF2C3E50),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(color: Colors.white),
                const SizedBox(height: 16),
                Text(
                  'Subiendo ${file.name}...',
                  style: const TextStyle(color: Colors.white),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        );
      }
      
      // Use the SAME working processor as HomeScreen
      if (kDebugMode) {
        debugPrint('📄 Processing PDF: ${file.name}');
      }
      
      final processor = ITVProcessorService(clients: const []);
      final record = await processor.processPDF(pdfBytes, file.name);
      
      if (kDebugMode) {
        debugPrint('✅ PDF processing complete: ${record != null ? "SUCCESS" : "FAILED"}');
      }
      
      // Close upload dialog
      if (mounted) {
        Navigator.pop(context);
      }
      
      if (record != null && record.caeCalculation != null) {
        // Success - save to database via /api/save-lead (EXISTING WORKING ENDPOINT)
        final saveResponse = await http.post(
          Uri.parse('/api/save-lead'),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'email': widget.userEmail,
            'name': widget.userEmail.split('@')[0],
            'auth_method': 'google',
            'vehicle_data': {
              'matricula': record.matricula,
              'tipo': record.tipoVehiculo,
              'fecha_matriculacion': record.fechaMatriculacion,
              'bastidor': record.bastidor,
              'marca': record.marca,
              'modelo': record.modelo,
              'titular': record.titular,
              'cif': record.cif,
            },
            'cae_results': record.caeCalculation,
            'extracted_data': record.extractedData, // Save full Gemini extraction
          }),
        );
        
        if (saveResponse.statusCode == 201) {
          if (kDebugMode) {
            debugPrint('✅ Upload complete: Document saved successfully');
          }
          
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('✅ Documento procesado correctamente'),
                backgroundColor: Colors.green,
                duration: Duration(seconds: 2),
              ),
            );
          }
          _loadUserLeads(); // Refresh the list
        } else {
          throw Exception('Save failed: ${saveResponse.statusCode}');
        }
      } else {
        throw Exception('PDF processing failed');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('❌ Upload failed: $e');
      }
      
      // Close dialog if open
      if (mounted && Navigator.canPop(context)) {
        Navigator.pop(context);
      }
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Error al subir: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      // 🔓 PHASE 1: Always unlock upload state (success or failure)
      if (mounted) {
        setState(() {
          _isUploading = false;
        });
      }
      
      if (kDebugMode) {
        debugPrint('🔓 Upload state unlocked, ready for next upload');
      }
    }
  }
  
  /// Calculate fleet totals including carbon savings
  Map<String, dynamic> _calculateFleetTotals() {
    int totalMin = 0;
    int totalMax = 0;
    int eligibleVehicles = 0;
    double totalCarbonKg = 0.0;
    
    for (var lead in _userLeads) {
      final caeResults = lead['cae_results'] as Map<String, dynamic>?;
      final vehicleData = lead['vehicle_data'] as Map<String, dynamic>?;
      final tipo = vehicleData?['tipo'] ?? '';
      
      // Only process if cae_results contains actual measures (not just error status)
      if (caeResults != null && caeResults.isNotEmpty && !caeResults.containsKey('eligible') && !caeResults.containsKey('error')) {
        bool hasEligible = false;
        for (var entry in caeResults.entries) {
          final measure = entry.value;
          if (measure is Map && measure['eligible'] != false) {
            hasEligible = true;
            if (measure.containsKey('eur_anual_min')) {
              totalMin += (measure['eur_anual_min'] as num?)?.toInt() ?? 0;
              totalMax += (measure['eur_anual_max'] as num?)?.toInt() ?? 0;
            }
            
            // Calculate carbon for TRA050, TRA020, and TRA010
            if (entry.key == 'TRA050' && measure['cae_total'] != null) {
              // TRA050: Total carbon over lifetime
              final caeTotal = (measure['cae_total'] as num).toDouble();
              totalCarbonKg += caeTotal * 0.252; // kgCO2e conversion
            } else if (entry.key == 'TRA020') {
              // TRA020: Annual carbon × 7 years lifetime (k=0.075)
              final annualKm = _getStandardKm(tipo);
              final consumptionKwh = _getConsumptionKwh(tipo);
              const k = 0.075;
              final aeeKwhCumac = k * 1 * annualKm * consumptionKwh;
              totalCarbonKg += (aeeKwhCumac / 7) * 0.252 * 7; // Total over lifetime
            } else if (entry.key == 'TRA010') {
              // TRA010: Annual carbon × 7 years lifetime (k=0.045)
              final annualKm = _getStandardKm(tipo);
              final consumptionKwh = _getConsumptionKwh(tipo);
              const k = 0.045; // 4.5% saving for high-efficiency tires
              final aeeKwhCumac = k * 1 * annualKm * consumptionKwh;
              totalCarbonKg += (aeeKwhCumac / 7) * 0.252 * 7; // Total over lifetime
            }
          }
        }
        if (hasEligible) eligibleVehicles++;
      }
    }
    
    return {
      'totalMin': totalMin,
      'totalMax': totalMax,
      'eligibleVehicles': eligibleVehicles,
      'totalVehicles': _userLeads.length,
      'totalCarbonKg': totalCarbonKg,
    };
  }
  
  /// Get standard km/year based on vehicle type (ADEME 2025 standards)
  double _getStandardKm(String? tipo) {
    if (tipo == null) return 53508;
    final tipoLower = tipo.toLowerCase();
    if (tipoLower.contains('furgon')) return 36400;
    if (tipoLower.contains('autobus') || tipoLower.contains('bus')) return 65000;
    if (tipoLower.contains('turismo')) return 13073;
    return 53508; // Default for camion N2/N3
  }
  
  /// Get consumption in kWh/km based on vehicle type
  double _getConsumptionKwh(String? tipo) {
    if (tipo == null) return 3.15;
    final tipoLower = tipo.toLowerCase();
    if (tipoLower.contains('furgon')) return 2.20; // Van N1
    if (tipoLower.contains('turismo')) return 2.60; // Gasoline car M1
    return 3.15; // Default diesel truck N2/N3
  }
  
  /// Get vehicle icon based on tipo
  IconData _getVehicleIcon(String? tipo) {
    if (tipo == null) return Icons.local_shipping;
    
    final tipoLower = tipo.toLowerCase();
    
    // Truck/Camion types
    if (tipoLower.contains('camion') || tipoLower.contains('frigori')) {
      // Orange truck for refrigerated
      if (tipoLower.contains('frigori')) {
        return Icons.local_shipping;
      }
      // White truck for regular
      return Icons.local_shipping_outlined;
    }
    
    // Bus/Autobus
    if (tipoLower.contains('autobus') || tipoLower.contains('bus')) {
      return Icons.directions_bus;
    }
    
    // Van/Furgoneta
    if (tipoLower.contains('furgon')) {
      return Icons.airport_shuttle;
    }
    
    // Default
    return Icons.local_shipping;
  }
  
  /// Get vehicle color based on tipo
  Color _getVehicleColor(String? tipo) {
    if (tipo == null) return Colors.grey;
    
    final tipoLower = tipo.toLowerCase();
    
    // Orange for refrigerated trucks
    if (tipoLower.contains('frigori')) {
      return const Color(0xFFFF9800); // Orange
    }
    
    // White/Light grey for regular trucks and buses
    if (tipoLower.contains('camion') || tipoLower.contains('autobus')) {
      return const Color(0xFFE0E0E0); // Light grey (white-ish)
    }
    
    // Orange for vans
    if (tipoLower.contains('furgon')) {
      return const Color(0xFFFF9800); // Orange
    }
    
    return Colors.grey;
  }
  
  /// Get formatted TRA code (TRA050, TRA020, etc)
  String _getTraCode(Map<String, dynamic> caeResults) {
    if (caeResults.isEmpty || caeResults.containsKey('eligible') || caeResults.containsKey('error')) return '';
    
    // Find first TRA code (only if we have actual measures)
    for (var key in caeResults.keys) {
      if (key.startsWith('TRA')) {
        return key;
      }
    }
    return '';
  }
  
  /// Build insight stat widget
  Widget _buildInsightStat(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, size: 20, color: Colors.white70),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 10,
          ),
        ),
      ],
    );
  }
  
  /// Build drawer stat widget for collapsible info
  Widget _buildDrawerStat(String label, String value, IconData icon) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: Colors.white, size: 24),
        ),
        const SizedBox(width: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ],
    );
  }
  
  /// Build drawer step widget for timeline process
  Widget _buildDrawerStep(String label, IconData icon, bool isActive) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isActive 
            ? Colors.white.withValues(alpha: 0.1)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: isActive ? Colors.white : Colors.white60,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: isActive ? Colors.white : Colors.white70,
                fontSize: 14,
                fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          if (isActive)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                'Activo',
                style: TextStyle(
                  color: Colors.green,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
    );
  }
  
  /// Get status badge for vehicle
  Widget _getStatusBadge(Map<String, dynamic>? caeResults) {
    if (caeResults == null || caeResults.isEmpty || caeResults.containsKey('eligible') || caeResults.containsKey('error')) {
      // No results or error status (contains top-level 'eligible' or 'error' key)
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.orange.withOpacity(0.2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.pending, size: 14, color: Colors.orange),
            SizedBox(width: 4),
            Text(
              'Pendiente',
              style: TextStyle(
                color: Colors.orange,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }
    
    // Check if eligible (only iterate if we have actual measures)
    bool isEligible = false;
    for (var measure in caeResults.values) {
      if (measure is Map && measure['eligible'] == true) {
        isEligible = true;
        break;
      }
    }
    
    if (isEligible) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.green.withOpacity(0.2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.check_circle, size: 14, color: Colors.green),
            SizedBox(width: 4),
            Text(
              'Excelente',
              style: TextStyle(
                color: Colors.green,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.yellow.withOpacity(0.2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: const [
          Icon(Icons.info, size: 14, color: Colors.orange),
          SizedBox(width: 4),
          Text(
            'Excelente',
            style: TextStyle(
              color: Colors.orange,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
  
  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: const Color(0xFF2C3E50),
        appBar: AppBar(
          backgroundColor: const Color(0xFF2C3E50),
          elevation: 0,
          title: const Text('Mi Flota'),
          centerTitle: true,
          actions: [
            IconButton(
              icon: const Icon(Icons.logout, color: Colors.white),
              tooltip: 'Cerrar sesión',
              onPressed: _logout,
            ),
          ],
        ),
        body: const Center(
          child: CircularProgressIndicator(color: Colors.white),
        ),
      );
    }
    
    if (_error != null) {
      return Scaffold(
        backgroundColor: const Color(0xFF2C3E50),
        appBar: AppBar(
          backgroundColor: const Color(0xFF2C3E50),
          elevation: 0,
          title: const Text('Mi Flota'),
          centerTitle: true,
          actions: [
            IconButton(
              icon: const Icon(Icons.logout, color: Colors.white),
              tooltip: 'Cerrar sesión',
              onPressed: _logout,
            ),
          ],
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadUserLeads,
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }
    
    if (_userLeads.isEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFF2C3E50),
        appBar: AppBar(
          backgroundColor: const Color(0xFF2C3E50),
          elevation: 0,
          title: const Text('Mi Flota'),
          centerTitle: true,
          actions: [
            IconButton(
              icon: const Icon(Icons.logout, color: Colors.white),
              tooltip: 'Cerrar sesión',
              onPressed: _logout,
            ),
          ],
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.inbox, size: 64, color: Colors.white54),
              const SizedBox(height: 16),
              const Text(
                'No tienes vehículos registrados',
                style: TextStyle(color: Colors.white, fontSize: 18),
              ),
              const SizedBox(height: 8),
              const Text(
                'Sube tu primer informe DGT para comenzar',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const SizedBox(height: 32),
              ElevatedButton.icon(
                onPressed: _uploadNewPDF,
                icon: const Icon(Icons.upload_file, size: 24),
                label: const Text(
                  'Subir Informe DGT',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF5A8B7F),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 16,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    
    final totals = _calculateFleetTotals();
    final formatter = NumberFormat.currency(locale: 'es_ES', symbol: '€', decimalDigits: 0);
    
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFF2C3E50),
      // 🆕 NATIVE APP: Minimal header - just euro value
      appBar: AppBar(
        backgroundColor: const Color(0xFF2C3E50),
        elevation: 0,
        toolbarHeight: 60,
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.euro, size: 18, color: Colors.amber),
                const SizedBox(width: 6),
                Text(
                  '${formatter.format(totals['totalMin'])} - ${formatter.format(totals['totalMax'])}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            if (totals['totalCarbonKg'] > 0) ...[
              const SizedBox(height: 2),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.eco, size: 12, color: Colors.green),
                  const SizedBox(width: 4),
                  Text(
                    '${NumberFormat('#,###', 'es_ES').format((totals['totalCarbonKg'] as double).toInt())} kg CO₂',
                    style: const TextStyle(
                      color: Colors.green,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
        centerTitle: true,
        actions: [
          // Logout button
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            tooltip: 'Cerrar sesión',
            onPressed: _logout,
          ),
          // Menu button to open drawer
          IconButton(
            icon: const Icon(Icons.menu, color: Colors.white),
            onPressed: () {
              _scaffoldKey.currentState?.openEndDrawer();
            },
          ),
        ],
      ),
      // 🆕 NATIVE APP: Floating Action Button for adding documents
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _isUploading 
            ? Colors.grey  // 🔒 Disabled during upload
            : const Color(0xFF5A8B7F),  // ✅ Enabled when ready
        icon: _isUploading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : const Icon(Icons.upload_file, size: 24),
        label: Text(
          _isUploading ? 'Procesando...' : 'Subir PDF',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        onPressed: _isUploading 
            ? null  // 🚨 Disable button during upload
            : () async {
                // Upload PDF directly from dashboard
                await _uploadNewPDF();
              },
      ),
      // 🆕 NATIVE APP: Collapsible drawer instead of footer
      endDrawer: Drawer(
        backgroundColor: const Color(0xFF2C3E50),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drawer header
              Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF4A5F7F), Color(0xFF5A8B7F)],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Detalles de la Flota',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${totals['totalVehicles']} vehículos • ${totals['eligibleVehicles']} elegibles',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              // Drawer content
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _buildDrawerStat(
                      'Valor Promedio',
                      formatter.format((totals['totalMin']! + totals['totalMax']!) ~/ 2 ~/ (totals['totalVehicles'] ?? 1)),
                      Icons.insights,
                    ),
                    if (totals['totalCarbonKg'] > 0) ...[
                      const SizedBox(height: 16),
                      _buildDrawerStat(
                        'CO₂ Ahorrado Total',
                        '${NumberFormat('#,###', 'es_ES').format((totals['totalCarbonKg'] as double).toInt())} kg',
                        Icons.eco,
                      ),
                    ],
                    const SizedBox(height: 16),
                    const Divider(color: Colors.white24),
                    const SizedBox(height: 16),
                    const Text(
                      'Proceso de Reclamación',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildDrawerStep('1. Reclama hoy', Icons.upload_file, true),
                    _buildDrawerStep('2. Firma documentos', Icons.edit_document, false),
                    _buildDrawerStep('3. Recibe dinero (3-6 meses)', Icons.euro, false),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          // 🆕 NATIVE APP: Maximized document view
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(
              '${_userLeads.length} Documentos',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          
          // 🆕 MOBILE LISTVIEW: More information per vehicle
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: _userLeads.length,
              itemBuilder: (context, index) {
                final lead = _userLeads[index];
                final vehicleData = lead['vehicle_data'] as Map<String, dynamic>?;
                final caeResults = lead['cae_results'] as Map<String, dynamic>?;
                final extractedData = lead['extracted_data'] as Map<String, dynamic>?;
                
                final matricula = vehicleData?['matricula'] ?? 'N/A';
                final tipo = vehicleData?['tipo'] ?? 'VEHÍCULO';
                final traCode = _getTraCode(caeResults ?? {});
                final fecha = vehicleData?['fecha_matriculacion'] ?? '';
                
                // Calculate all KPIs: EUR, CAE, Carbon
                int minValue = 0;
                int maxValue = 0;
                int totalCAE = 0;
                double totalCarbon = 0.0;
                String measureName = '';
                
                // Only process if cae_results contains actual measures
                if (caeResults != null && caeResults.isNotEmpty && !caeResults.containsKey('eligible') && !caeResults.containsKey('error')) {
                  for (var entry in caeResults.entries) {
                    final measure = entry.value;
                    if (measure is Map && measure['eligible'] == true) {
                      minValue += (measure['eur_anual_min'] as num?)?.toInt() ?? 0;
                      maxValue += (measure['eur_anual_max'] as num?)?.toInt() ?? 0;
                      
                      // CAE calculation
                      if (entry.key == 'TRA050' && measure['cae_total'] != null) {
                        totalCAE += (measure['cae_total'] as num).toInt();
                      } else if (entry.key == 'TRA020' && measure['cae_anual'] != null) {
                        totalCAE += (measure['cae_anual'] as num).toInt();
                      } else if (entry.key == 'TRA010' && measure['cae_anual'] != null) {
                        totalCAE += (measure['cae_anual'] as num).toInt();
                      }
                      
                      // Carbon calculation
                      if (entry.key == 'TRA050' && measure['cae_total'] != null) {
                        final caeTotal = (measure['cae_total'] as num).toDouble();
                        totalCarbon += caeTotal * 0.252;
                      } else if (entry.key == 'TRA020') {
                        final annualKm = _getStandardKm(tipo);
                        final consumptionKwh = _getConsumptionKwh(tipo);
                        const k = 0.075;
                        final aeeKwhCumac = k * 1 * annualKm * consumptionKwh;
                        totalCarbon += (aeeKwhCumac / 7) * 0.252;
                      } else if (entry.key == 'TRA010') {
                        final annualKm = _getStandardKm(tipo);
                        final consumptionKwh = _getConsumptionKwh(tipo);
                        const k = 0.045; // 4.5% saving for high-efficiency tires
                        final aeeKwhCumac = k * 1 * annualKm * consumptionKwh;
                        totalCarbon += (aeeKwhCumac / 7) * 0.252;
                      }
                      
                      if (measureName.isEmpty) {
                        measureName = entry.key;
                      }
                    }
                  }
                }
                
                return GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => VehicleDetailScreen(
                          vehicleData: vehicleData ?? {},
                          caeResults: caeResults ?? {},
                          extractedData: extractedData ?? {},
                          matricula: matricula,
                        ),
                      ),
                    );
                  },
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF3D4F66),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        // Vehicle icon section (left side)
                        Container(
                          width: 100,
                          height: 120,
                          decoration: BoxDecoration(
                            color: const Color(0xFF2C3E50),
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(16),
                              bottomLeft: Radius.circular(16),
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                _getVehicleIcon(tipo),
                                size: 48,
                                color: _getVehicleColor(tipo),
                              ),
                              const SizedBox(height: 8),
                              _getStatusBadge(caeResults),
                            ],
                          ),
                        ),
                        
                        // Vehicle details section (right side)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Matricula
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      matricula,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    if (traCode.isNotEmpty)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(0.15),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          traCode,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                
                                // Tipo
                                Text(
                                  tipo,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                
                                // Fecha matriculacion
                                if (fecha.isNotEmpty)
                                  Row(
                                    children: [
                                      const Icon(Icons.calendar_today, size: 12, color: Colors.white54),
                                      const SizedBox(width: 4),
                                      Text(
                                        fecha.split(' ')[0],
                                        style: const TextStyle(
                                          color: Colors.white54,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                const SizedBox(height: 10),
                                
                                // KPI 1: EUR Value (if available)
                                if (minValue > 0 && maxValue > 0) ...[
                                  Row(
                                    children: [
                                      const Icon(Icons.euro, size: 14, color: Colors.amber),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          '${formatter.format(minValue)} - ${formatter.format(maxValue)}',
                                          style: const TextStyle(
                                            color: Colors.amber,
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                ],
                                
                                // KPI 2: CAE Total (show even without EUR)
                                if (totalCAE > 0) ...[
                                  Row(
                                    children: [
                                      const Icon(Icons.bolt, size: 14, color: Colors.orange),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${NumberFormat('#,###', 'es_ES').format(totalCAE)} CAE',
                                        style: const TextStyle(
                                          color: Colors.orange,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                ],
                                
                                // KPI 3: Carbon Savings (show even without EUR)
                                if (totalCarbon > 0) ...[
                                  Row(
                                    children: [
                                      const Icon(Icons.eco, size: 14, color: Colors.green),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${NumberFormat('#,###', 'es_ES').format(totalCarbon.toInt())} kg CO₂',
                                        style: const TextStyle(
                                          color: Colors.green,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                ],
                                
                                // Show "pending" only if no values at all
                                if (minValue == 0 && totalCAE == 0 && totalCarbon == 0)
                                  const Text(
                                    'Valor pendiente de cálculo',
                                    style: TextStyle(
                                      color: Colors.white54,
                                      fontSize: 13,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          
          // 🆕 SMART Bottom Claim Button with value and timeline
          Container(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // Fleet insights card
                Container(
                  padding: const EdgeInsets.all(16),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF3D4F66),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildInsightStat(
                        'Promedio/vehículo',
                        formatter.format((totals['totalMin']! + totals['totalMax']!) ~/ 2 ~/ (totals['totalVehicles'] ?? 1)),
                        Icons.trending_up,
                      ),
                      Container(width: 1, height: 40, color: Colors.white24),
                      _buildInsightStat(
                        'Elegibles',
                        '${((totals['eligibleVehicles']! / totals['totalVehicles']!) * 100).toInt()}%',
                        Icons.check_circle,
                      ),
                      Container(width: 1, height: 40, color: Colors.white24),
                      _buildInsightStat(
                        'Timeline',
                        '3-6 meses',
                        Icons.schedule,
                      ),
                    ],
                  ),
                ),
                
                // Enhanced claim button
                ElevatedButton(
                  onPressed: () {
                    // Claim action
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFA726),
                    minimumSize: const Size(double.infinity, 64),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.card_giftcard, color: Colors.white, size: 24),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Reclamar ${formatter.format(totals['totalMin'])}-${formatter.format(totals['totalMax'])}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '${totals['eligibleVehicles']} vehículos elegibles • 3 clics',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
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
