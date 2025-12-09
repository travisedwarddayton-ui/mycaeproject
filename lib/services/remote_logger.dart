import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;

/// Simple console logger - no remote POST requests
class RemoteLogger {
  static Future<void> log(String message, {String level = 'INFO'}) async {
    if (kDebugMode) {
      debugPrint('[$level] $message');
    }
  }
  
  static Future<void> info(String message) => log(message, level: 'INFO');
  static Future<void> error(String message) => log(message, level: 'ERROR');
  static Future<void> debug(String message) => log(message, level: 'DEBUG');
}
