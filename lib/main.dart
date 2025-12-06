import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'screens/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize Firebase
  // CRITICAL: Flutter's Firebase plugin MUST be initialized even on Web
  // The HTML initialization is separate - this connects Flutter to it
  try {
    print('🔥 Initializing Flutter Firebase...');
    
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    
    print('✅ Firebase initialized successfully!');
    print('✅ Firebase apps: ${Firebase.apps.length}');
    
    if (kIsWeb) {
      print('🌐 Web platform: Firebase connected to JavaScript SDK');
    } else {
      print('📱 Mobile platform: Firebase initialized natively');
    }
  } catch (e) {
    // Firebase initialization failed - app will still work but lead storage won't
    print('❌ CRITICAL: Firebase initialization failed!');
    print('❌ Error: $e');
    print('❌ Error type: ${e.runtimeType}');
    if (kDebugMode) {
      debugPrint('Firebase initialization error: $e');
      debugPrint('Please update firebase_options.dart with your Firebase project credentials');
    }
  }
  
  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CAE Express TRA020',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue.shade900,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}
