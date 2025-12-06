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
    print('\n╔════════════════════════════════════════════════════════════════════╗');
    print('║              FIREBASE SERVICE: saveLead() CALLED                   ║');
    print('╚════════════════════════════════════════════════════════════════════╝');
    
    print('\n📥 INPUT leadData received:');
    print('   Total keys: ${leadData.keys.length}');
    for (var key in leadData.keys) {
      print('   [$key]: ${leadData[key].toString().substring(0, leadData[key].toString().length < 100 ? leadData[key].toString().length : 100)}');
    }
    
    // Try Firebase first
    try {
      // Check if Firebase is initialized
      print('\n🔍 Checking Firebase initialization...');
      print('   Firebase.apps.isEmpty: ${Firebase.apps.isEmpty}');
      print('   Firebase.apps.length: ${Firebase.apps.length}');
      
      if (Firebase.apps.isEmpty) {
        print('⚠️ Firebase NOT initialized! Using MongoDB backend fallback...');
        return await _saveViaMongoBackend(leadData);
      }
      
      print('✅ Firebase IS initialized!');
      print('   Firebase app name: ${Firebase.app().name}');
      print('   Firebase app options: ${Firebase.app().options}');
      
      final firestore = FirebaseFirestore.instance;
      print('✅ Firestore instance obtained');
      
      // Ensure timestamp is set
      print('\n🔧 Adding metadata fields...');
      leadData['timestamp'] = FieldValue.serverTimestamp();
      leadData['status'] = leadData['status'] ?? 'new';
      leadData['source'] = leadData['source'] ?? 'web_app';
      print('   timestamp: FieldValue.serverTimestamp()');
      print('   status: ${leadData['status']}');
      print('   source: ${leadData['source']}');
      
      // Normalize email if present
      if (leadData['email'] != null) {
        final originalEmail = leadData['email'];
        leadData['email'] = (leadData['email'] as String).toLowerCase();
        print('   email normalized: $originalEmail → ${leadData['email']}');
      }
      
      // CRITICAL: Log data being sent (debugging)
      print('\n📤 FINAL leadData to be saved:');
      print('   Email: ${leadData['email']}');
      print('   Name: ${leadData['name']}');
      print('   Auth Method: ${leadData['auth_method']}');
      print('   Google UID: ${leadData['google_uid']}');
      print('   GDPR Consent: ${leadData['gdpr_consent']}');
      print('   Created At: ${leadData['created_at']}');
      print('   Document keys: ${leadData.keys.toList()}');
      
      // Add document to 'leads' collection
      print('\n🔥 Calling firestore.collection("leads").add()...');
      final docRef = await firestore.collection('leads').add(leadData);
      
      print('\n✅ ✅ ✅ FIREBASE: LEAD SAVED SUCCESSFULLY! ✅ ✅ ✅');
      print('   Document ID: ${docRef.id}');
      print('   Collection: leads');
      print('   Email: ${leadData['email']}');
      print('╚════════════════════════════════════════════════════════════════════╝\n');
      
      return docRef.id;
    } catch (e, stackTrace) {
      print('\n❌ ❌ ❌ FIREBASE ERROR! ❌ ❌ ❌');
      print('   Exception: $e');
      print('   Exception Type: ${e.runtimeType}');
      print('   Stack trace:');
      print('   $stackTrace');
      print('\n⚠️ Attempting MongoDB backend fallback...');
      
      // Fallback to MongoDB backend
      try {
        return await _saveViaMongoBackend(leadData);
      } catch (backendError) {
        print('❌ MongoDB Backend ALSO failed: $backendError');
        print('╚════════════════════════════════════════════════════════════════════╝\n');
        throw Exception('Error al guardar lead: Firebase falló y backend también');
      }
    }
  }
  
  /// Fallback method to save lead via MongoDB backend API
  static Future<String> _saveViaMongoBackend(Map<String, dynamic> leadData) async {
    print('\n╔════════════════════════════════════════════════════════════════════╗');
    print('║           MONGODB BACKEND FALLBACK: _saveViaMongoBackend          ║');
    print('╚════════════════════════════════════════════════════════════════════╝');
    
    try {
      print('\n📡 Preparing payload for MongoDB backend API...');
      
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
      
      print('\n📦 Payload structure:');
      print('   Total keys: ${payload.keys.length}');
      print('   Keys: ${payload.keys.toList()}');
      print('   Email: ${payload['email']}');
      print('   Name: ${payload['name']}');
      print('   Auth Method: ${payload['auth_method']}');
      print('   Google UID: ${payload['google_uid']}');
      print('   GDPR Consent: ${payload['gdpr_consent']}');
      
      // Send to MongoDB backend API
      print('\n🌐 Sending HTTP POST to /api/save-lead...');
      final response = await http.post(
        Uri.parse('/api/save-lead'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(payload),
      );
      
      print('\n📬 HTTP Response received:');
      print('   Status Code: ${response.statusCode}');
      print('   Headers: ${response.headers}');
      print('   Body: ${response.body}');
      
      if (response.statusCode == 200 || response.statusCode == 201) {
        final responseData = json.decode(response.body);
        final docId = responseData['lead_id'] ?? responseData['id'] ?? 'unknown';
        
        print('\n✅ ✅ ✅ MONGODB BACKEND: LEAD SAVED! ✅ ✅ ✅');
        print('   Document ID: $docId');
        print('   Email: ${payload['email']}');
        print('╚════════════════════════════════════════════════════════════════════╝\n');
        
        return docId;
      } else {
        print('\n❌ ❌ ❌ MONGODB BACKEND HTTP ERROR! ❌ ❌ ❌');
        print('   Status Code: ${response.statusCode}');
        print('   Response Body: ${response.body}');
        print('╚════════════════════════════════════════════════════════════════════╝\n');
        
        throw Exception('Backend API error: ${response.statusCode}');
      }
    } catch (e, stackTrace) {
      print('\n❌ ❌ ❌ MONGODB BACKEND EXCEPTION! ❌ ❌ ❌');
      print('   Exception: $e');
      print('   Exception Type: ${e.runtimeType}');
      print('   Stack trace:');
      print('   $stackTrace');
      print('╚════════════════════════════════════════════════════════════════════╝\n');
      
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
