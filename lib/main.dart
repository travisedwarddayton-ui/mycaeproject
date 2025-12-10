import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'screens/auth_check_screen.dart';
import 'screens/home_screen.dart';
import 'screens/processor_dashboard_screen.dart';
import 'screens/processor_auth_screen.dart';
import 'screens/route_handler_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize Firebase
  try {
    print('🔥 Initializing Flutter Firebase...');
    
    if (kIsWeb) {
      // WEB: Check if Firebase is already initialized
      print('🌐 Web platform detected');
      
      if (Firebase.apps.isEmpty) {
        print('🔧 No Firebase apps found, initializing...');
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
        print('✅ Firebase initialized from Flutter');
      } else {
        print('✅ Firebase already initialized (from HTML)');
        print('✅ Using existing Firebase app: ${Firebase.apps.first.name}');
      }
    } else {
      // MOBILE: Always initialize
      print('📱 Mobile platform: Initializing Firebase...');
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      print('✅ Firebase initialized natively');
    }
    
    print('✅ Firebase ready! Apps: ${Firebase.apps.length}');
  } catch (e) {
    // Firebase initialization failed - try to continue anyway
    print('⚠️ Firebase initialization encountered issue: $e');
    print('⚠️ Error type: ${e.runtimeType}');
    
    // On Web, if we get channel-error, Firebase might still work via HTML
    if (kIsWeb && e.toString().contains('channel-error')) {
      print('🌐 Web platform: Continuing with HTML Firebase initialization');
      print('ℹ️ Flutter Firebase channel had error, but Google Auth should still work');
    } else {
      print('❌ CRITICAL: Firebase initialization failed!');
      if (kDebugMode) {
        debugPrint('Firebase initialization error: $e');
      }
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
      home: const RouteHandlerScreen(),
      // 🆕 Named routes for navigation
      routes: {
        '/home': (context) => const HomeScreen(),
        '/processor': (context) => const ProcessorDashboardScreen(),
        '/processor-auth': (context) => const ProcessorAuthScreen(),
      },
      // Handle unknown routes
      onUnknownRoute: (settings) {
        // Check if the path is /processor or /processor-auth
        if (settings.name == '/processor' || settings.name == '/#/processor') {
          return MaterialPageRoute(
            builder: (context) => const ProcessorDashboardScreen(),
          );
        }
        if (settings.name == '/processor-auth' || settings.name == '/#/processor-auth') {
          return MaterialPageRoute(
            builder: (context) => const ProcessorAuthScreen(),
          );
        }
        return MaterialPageRoute(
          builder: (context) => const AuthCheckScreen(),
        );
      },
    );
  }
}
