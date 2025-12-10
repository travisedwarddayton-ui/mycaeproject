import 'package:flutter/material.dart';
import '../services/google_auth_service.dart';
import 'dart:html' as html;

class ProcessorAuthScreen extends StatefulWidget {
  const ProcessorAuthScreen({Key? key}) : super(key: key);

  @override
  State<ProcessorAuthScreen> createState() => _ProcessorAuthScreenState();
}

class _ProcessorAuthScreenState extends State<ProcessorAuthScreen> {
  final GoogleAuthService _authService = GoogleAuthService();
  bool _isLoading = false;
  String? _error;

  // Test account credentials
  final String _testEmail = 'test@test.com';
  final String _testPassword = 'test123';
  
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _showTestLogin = false;

  Future<void> _signInWithGoogle() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final userData = await _authService.signInWithGoogle();
      final email = userData['email'] ?? '';

      // Check if email ends with test.com
      if (!email.endsWith('test.com')) {
        await _authService.signOut();
        setState(() {
          _error = 'Access denied. Only test.com users can access the Processor Dashboard.';
          _isLoading = false;
        });
        return;
      }

      // Store in session
      html.window.localStorage['processor_user'] = email;
      html.window.localStorage['processor_uid'] = userData['uid'] ?? '';

      // Navigate to processor dashboard
      if (mounted) {
        Navigator.pushReplacementNamed(context, '/processor');
      }
    } catch (e) {
      setState(() {
        _error = 'Sign in failed: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _signInWithTestAccount() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email != _testEmail || password != _testPassword) {
      setState(() {
        _error = 'Invalid credentials. Use test@test.com / test123';
      });
      return;
    }

    // Store in session
    html.window.localStorage['processor_user'] = _testEmail;
    html.window.localStorage['processor_uid'] = 'test-user-uid';

    // Navigate to processor dashboard
    if (mounted) {
      Navigator.pushReplacementNamed(context, '/processor');
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1976D2),
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          padding: const EdgeInsets.all(32),
          child: Card(
            elevation: 8,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Logo/Icon
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1976D2).withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.business,
                      size: 48,
                      color: Color(0xFF1976D2),
                    ),
                  ),
                  const SizedBox(height: 24),
                  
                  // Title
                  const Text(
                    'Grecert Processor',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1976D2),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Dashboard Access',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Error message
                  if (_error != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error, color: Colors.red, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _error!,
                              style: const TextStyle(color: Colors.red, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Google Sign In Button
                  if (!_showTestLogin)
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: _isLoading ? null : _signInWithGoogle,
                        icon: _isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Image.network(
                                'https://www.gstatic.com/firebasejs/ui/2.0.0/images/auth/google.svg',
                                height: 24,
                                errorBuilder: (context, error, stackTrace) => const Icon(Icons.login),
                              ),
                        label: const Text(
                          'Sign in with Google',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.black87,
                          elevation: 2,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: BorderSide(color: Colors.grey.shade300),
                          ),
                        ),
                      ),
                    ),

                  // Test Account Login Form
                  if (_showTestLogin) ...[
                    TextField(
                      controller: _emailController,
                      decoration: InputDecoration(
                        labelText: 'Email',
                        hintText: 'test@test.com',
                        prefixIcon: const Icon(Icons.email),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _passwordController,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: 'Password',
                        hintText: 'test123',
                        prefixIcon: const Icon(Icons.lock),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _signInWithTestAccount,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1976D2),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          'Sign In',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),
                  
                  // Toggle button
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _showTestLogin = !_showTestLogin;
                        _error = null;
                      });
                    },
                    child: Text(
                      _showTestLogin
                          ? 'Use Google Sign In'
                          : 'Use Test Account (test@test.com)',
                      style: const TextStyle(
                        color: Color(0xFF1976D2),
                        fontSize: 12,
                      ),
                    ),
                  ),
                  
                  const SizedBox(height: 16),
                  
                  // Access info
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info, color: Colors.blue, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Only users with @test.com email can access this dashboard',
                            style: TextStyle(
                              color: Colors.blue.shade900,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
