import 'package:http/http.dart' as http;
import 'dart:convert';

class RemoteLogger {
  static const String _logUrl = '/api/log-frontend';
  
  static Future<void> log(String message, {String level = 'INFO'}) async {
    try {
      // Also print to console
      print(message);
      
      // Send to backend
      await http.post(
        Uri.parse(_logUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'message': message,
          'level': level,
        }),
      ).timeout(const Duration(seconds: 1));
    } catch (e) {
      // Silently fail - don't block app
      print('Remote logging failed: $e');
    }
  }
  
  static Future<void> info(String message) => log(message, level: 'INFO');
  static Future<void> error(String message) => log(message, level: 'ERROR');
  static Future<void> debug(String message) => log(message, level: 'DEBUG');
}
