import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

/// Firebase service for storing lead data
/// Stores account information and CAE evaluation results in a single document
class FirebaseService {
  static final FirebaseService _instance = FirebaseService._internal();
  factory FirebaseService() => _instance;
  FirebaseService._internal();
  
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Static method to save lead data (convenience method)
  /// Uses Firebase if available, falls back to MongoDB backend API
  static Future<String> saveLead(Map<String, dynamic> leadData) async {
    // Try Firebase first
    try {
      // Check if Firebase is initialized
      if (Firebase.apps.isEmpty) {
        print('⚠️ Firebase not initialized, using MongoDB backend fallback...');
        return await _saveViaMongoBackend(leadData);
      }
      
      final firestore = FirebaseFirestore.instance;
      
      // Ensure timestamp is set
      leadData['timestamp'] = FieldValue.serverTimestamp();
      leadData['status'] = leadData['status'] ?? 'new';
      leadData['source'] = leadData['source'] ?? 'web_app';
      
      // Normalize email if present
      if (leadData['email'] != null) {
        leadData['email'] = (leadData['email'] as String).toLowerCase();
      }
      
      // CRITICAL: Log data being sent (debugging)
      print('🔥 Firebase: Attempting to save lead...');
      print('🔥 Firebase: Email = ${leadData['email']}');
      print('🔥 Firebase: GDPR Consent = ${leadData['gdpr_consent']}');
      print('🔥 Firebase: Document keys = ${leadData.keys.toList()}');
      
      // Add document to 'leads' collection
      final docRef = await firestore.collection('leads').add(leadData);
      
      print('✅ Firebase: Lead saved successfully! Doc ID = ${docRef.id}');
      return docRef.id;
    } catch (e) {
      print('❌ Firebase Error: $e');
      print('❌ Error Type: ${e.runtimeType}');
      print('⚠️ Falling back to MongoDB backend API...');
      
      // Fallback to MongoDB backend
      try {
        return await _saveViaMongoBackend(leadData);
      } catch (backendError) {
        print('❌ MongoDB Backend Error: $backendError');
        throw Exception('Error al guardar lead: Firebase falló y backend también');
      }
    }
  }
  
  /// Fallback method to save lead via MongoDB backend API
  static Future<String> _saveViaMongoBackend(Map<String, dynamic> leadData) async {
    try {
      print('📡 Saving via MongoDB backend API...');
      
      // ✅ Pass ALL fields from leadData to preserve auth_method and gdpr_consent_date
      final payload = Map<String, dynamic>.from(leadData);
      
      // Add/override metadata fields
      payload['status'] = 'new';
      payload['source'] = 'web_app_fallback';
      
      // Ensure required fields have defaults
      payload['company'] = payload['company'] ?? '';
      payload['vehicle_data'] = payload['vehicle_data'] ?? {};
      payload['cae_results'] = payload['cae_results'] ?? {};
      payload['gdpr_consent'] = payload['gdpr_consent'] ?? true;
      payload['created_at'] = payload['created_at'] ?? DateTime.now().toIso8601String();
      
      print('📡 Payload keys: ${payload.keys.toList()}');
      
      // Send to MongoDB backend API
      final response = await http.post(
        Uri.parse('/api/save-lead'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(payload),
      );
      
      if (response.statusCode == 200 || response.statusCode == 201) {
        final responseData = json.decode(response.body);
        final docId = responseData['lead_id'] ?? responseData['id'] ?? 'unknown';
        print('✅ MongoDB Backend: Lead saved! Doc ID = $docId');
        return docId;
      } else {
        print('❌ MongoDB Backend HTTP ${response.statusCode}: ${response.body}');
        throw Exception('Backend API error: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ MongoDB Backend Exception: $e');
      rethrow;
    }
  }

  /// Store a new lead with account info and CAE results in a single document
  /// 
  /// Document structure:
  /// {
  ///   // Account Information
  ///   "name": "Juan García",
  ///   "email": "juan@transport.es",
  ///   "phone": "+34 600 123 456",
  ///   "company": "Transportes García SL",
  ///   
  ///   // Vehicle Information
  ///   "vehicleData": {
  ///     "matricula": "5442MFB",
  ///     "tipo": "FURGONETA",
  ///     "fecha_matriculacion": "23/02/2023"
  ///   },
  ///   
  ///   // CAE Evaluation Results
  ///   "caeResults": {
  ///     "TRA050": {
  ///       "eligible": true,
  ///       "cae_anual": 234,
  ///       "eur_anual_min": 13548,
  ///       "eur_anual_max": 16818,
  ///       "ficha": "TRA050 - Renovación Eléctrica",
  ///       ...
  ///     },
  ///     "TRA020": { ... },
  ///     "TRA010": { ... }
  ///   },
  ///   
  ///   // Metadata
  ///   "timestamp": Timestamp,
  ///   "gdprConsent": true,
  ///   "source": "web_app",
  ///   "ipAddress": "optional"
  /// }
  Future<String> storeLead({
    required String name,
    required String email,
    required String phone,
    String? company,
    Map<String, dynamic>? vehicleData,
    Map<String, Map<String, dynamic>>? caeResults,
    String? ipAddress,
  }) async {
    try {
      // Create a single document with all information
      final leadData = {
        // Account Information
        'name': name,
        'email': email.toLowerCase(), // Normalize email
        'phone': phone,
        'company': company ?? '',
        
        // Vehicle Information (if provided)
        'vehicleData': vehicleData ?? {},
        
        // CAE Evaluation Results (if provided)
        'caeResults': caeResults ?? {},
        
        // Calculate total estimated value from CAE results
        'estimatedValue': _calculateTotalValue(caeResults),
        
        // Metadata
        'timestamp': FieldValue.serverTimestamp(),
        'gdprConsent': true, // User accepted GDPR terms
        'source': 'web_app',
        'ipAddress': ipAddress ?? 'unknown',
        'status': 'new', // Lead status: new, contacted, qualified, converted
      };

      // Add document to 'leads' collection
      final docRef = await _firestore.collection('leads').add(leadData);
      
      return docRef.id; // Return document ID
      
    } catch (e) {
      throw Exception('Error storing lead in Firebase: $e');
    }
  }

  /// Calculate total estimated annual value from CAE results
  Map<String, dynamic> _calculateTotalValue(Map<String, Map<String, dynamic>>? caeResults) {
    if (caeResults == null || caeResults.isEmpty) {
      return {
        'totalCAE': 0,
        'eurMin': 0,
        'eurMax': 0,
      };
    }

    int totalCAE = 0;
    int totalEurMin = 0;
    int totalEurMax = 0;

    for (var measure in caeResults.values) {
      if (measure['eligible'] == true) {
        // Use annual values for TRA020 and TRA010, annual for TRA050
        totalCAE += (measure['cae_anual'] as int?) ?? 0;
        totalEurMin += (measure['eur_anual_min'] as int?) ?? 0;
        totalEurMax += (measure['eur_anual_max'] as int?) ?? 0;
      }
    }

    return {
      'totalCAE': totalCAE,
      'eurMin': totalEurMin,
      'eurMax': totalEurMax,
    };
  }

  /// Check if email already exists (optional - prevent duplicate leads)
  Future<bool> emailExists(String email) async {
    try {
      final querySnapshot = await _firestore
          .collection('leads')
          .where('email', isEqualTo: email.toLowerCase())
          .limit(1)
          .get();
      
      return querySnapshot.docs.isNotEmpty;
    } catch (e) {
      return false; // If error, allow submission
    }
  }

  /// Update lead status (for CRM workflow)
  Future<void> updateLeadStatus(String leadId, String status) async {
    try {
      await _firestore.collection('leads').doc(leadId).update({
        'status': status,
        'lastUpdated': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Error updating lead status: $e');
    }
  }

  /// Get all leads (for admin dashboard)
  Stream<QuerySnapshot> getLeadsStream() {
    return _firestore
        .collection('leads')
        .orderBy('timestamp', descending: true)
        .snapshots();
  }

  /// Search leads by email
  Future<List<Map<String, dynamic>>> searchLeadsByEmail(String email) async {
    try {
      final querySnapshot = await _firestore
          .collection('leads')
          .where('email', isEqualTo: email.toLowerCase())
          .get();
      
      return querySnapshot.docs
          .map((doc) => {...doc.data(), 'id': doc.id})
          .toList();
    } catch (e) {
      return [];
    }
  }
}
