import 'package:flutter/material.dart';
import 'dart:html' as html;
import 'processor_auth_screen.dart';
import 'auth_check_screen.dart';

/// Route handler that determines which authentication flow to use
/// based on the current URL path
/// 
/// CRITICAL: This prevents customer auth from interfering with processor auth
class RouteHandlerScreen extends StatefulWidget {
  const RouteHandlerScreen({Key? key}) : super(key: key);

  @override
  State<RouteHandlerScreen> createState() => _RouteHandlerScreenState();
}

class _RouteHandlerScreenState extends State<RouteHandlerScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _handleRoute();
    });
  }

  void _handleRoute() {
    if (!mounted) return;
    
    // Get current URL hash/path
    final currentHash = html.window.location.hash ?? '';
    final currentPath = html.window.location.pathname ?? '';
    
    print('🔍 RouteHandler - Hash: "$currentHash", Path: "$currentPath"');
    
    // Check if user is trying to access processor routes
    // This must check BEFORE any customer auth
    if (currentHash.contains('processor') || currentPath.contains('processor')) {
      print('🔒 PROCESSOR ROUTE DETECTED - Bypassing customer auth');
      print('   Redirecting to processor auth screen');
      
      // Go directly to processor auth - DO NOT check Firebase Auth
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const ProcessorAuthScreen(),
          settings: const RouteSettings(name: '/processor-auth'),
        ),
      );
    } else {
      print('🟢 CUSTOMER ROUTE - Using standard Firebase auth check');
      
      // Use normal customer authentication flow
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const AuthCheckScreen(),
          settings: const RouteSettings(name: '/auth-check'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Show loading while determining route
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Loading...', style: TextStyle(color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}
