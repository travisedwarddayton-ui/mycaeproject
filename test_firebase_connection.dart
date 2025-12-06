import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';

/// Test Firebase connection and permissions
Future<void> main() async {
  print('🔥 Testing Firebase Connection...\n');
  
  try {
    // Initialize Firebase
    print('📡 Initializing Firebase...');
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.web,
    );
    print('✅ Firebase initialized successfully!\n');
    
    // Check if Firebase apps are initialized
    if (Firebase.apps.isEmpty) {
      print('❌ No Firebase apps found!');
      return;
    }
    
    print('📱 Firebase Apps: ${Firebase.apps.length}');
    print('📱 Default App: ${Firebase.apps.first.name}\n');
    
    // Test Firestore connection
    print('🗄️  Testing Firestore connection...');
    final firestore = FirebaseFirestore.instance;
    print('✅ Firestore instance created\n');
    
    // Try to write a test lead
    print('📝 Attempting to create test lead document...');
    final testLead = {
      'name': 'Test User',
      'email': 'test@example.com',
      'phone': '+34 600 000 000',
      'company': 'Test Company',
      'auth_method': 'test',
      'vehicle_data': {
        'matricula': 'TEST123',
        'tipo_vehiculo': 'TURISMO',
      },
      'cae_results': {
        'TRA050': {
          'eligible': true,
          'cae_anual': 100,
        }
      },
      'created_at': DateTime.now().toIso8601String(),
      'gdpr_consent': true,
      'timestamp': FieldValue.serverTimestamp(),
      'status': 'test',
    };
    
    print('📤 Sending test document to Firestore...');
    final docRef = await firestore.collection('leads').add(testLead);
    print('✅ SUCCESS! Test lead created with ID: ${docRef.id}\n');
    
    print('🎉 Firebase connection test PASSED!');
    print('✅ Your app can now save user registrations!\n');
    
    // Try to read the document back
    print('📥 Reading document back...');
    final doc = await docRef.get();
    if (doc.exists) {
      print('✅ Document retrieved successfully!');
      print('📄 Data: ${doc.data()}\n');
    }
    
  } catch (e) {
    print('❌ ERROR: $e\n');
    
    if (e.toString().contains('PERMISSION_DENIED')) {
      print('🔒 PERMISSION DENIED ERROR DETECTED!');
      print('');
      print('This means Firestore security rules are blocking the write.');
      print('');
      print('📋 SOLUTION:');
      print('1. Go to Firebase Console: https://console.firebase.google.com/project/cae-express-tra020/firestore/rules');
      print('2. Replace the rules with:');
      print('');
      print('rules_version = \\'2\\';');
      print('service cloud.firestore {');
      print('  match /databases/{database}/documents {');
      print('    match /leads/{leadId} {');
      print('      allow create: if request.resource.data.gdpr_consent == true;');
      print('      allow read, update, delete: if false;');
      print('    }');
      print('  }');
      print('}');
      print('');
      print('3. Click "Publish" button');
      print('4. Run this test again');
    } else if (e.toString().contains('No Firebase App')) {
      print('🔥 Firebase not initialized properly!');
      print('Check firebase_options.dart credentials.');
    } else {
      print('⚠️  Unknown error occurred.');
      print('Error details: $e');
    }
  }
}
