import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'dart:convert';

/// Service to extract ITV data using Gemini LLM backend
class GeminiPDFService {
  final String baseUrl;
  
  // Use relative URL - proxy server routes /api/* to backend
  GeminiPDFService({this.baseUrl = ''});
  
  /// Extract ITV data from PDF using Gemini backend with retry logic
  Future<Map<String, dynamic>?> extractPDFData(
    Uint8List pdfBytes,
    String filename,
  ) async {
    const maxRetries = 3;
    const initialDelay = Duration(seconds: 2);
    
    for (int attempt = 1; attempt <= maxRetries; attempt++) {
      try {
        print('🔄 Extraction attempt $attempt/$maxRetries for $filename');
        
        // Create multipart request
        final uri = Uri.parse('$baseUrl/api/extract-pdf');
        final request = http.MultipartRequest('POST', uri);
        
        // Add PDF file
        request.files.add(
          http.MultipartFile.fromBytes(
            'pdf',
            pdfBytes,
            filename: filename,
          ),
        );
        
        // Send request
        final streamedResponse = await request.send();
        final response = await http.Response.fromStream(streamedResponse);
        
        if (response.statusCode == 200) {
          final jsonResponse = json.decode(response.body);
          
          if (jsonResponse['success'] == true) {
            print('✅ Extraction successful on attempt $attempt');
            return jsonResponse['data'] as Map<String, dynamic>;
          } else {
            print('❌ Gemini extraction failed: ${jsonResponse['error']}');
            // Don't retry on extraction logic failures
            return null;
          }
        } else if (response.statusCode >= 500 || response.statusCode == 503) {
          // Network/server errors - retry
          print('⚠️ HTTP ${response.statusCode} on attempt $attempt - will retry');
          if (attempt < maxRetries) {
            final delay = initialDelay * (1 << (attempt - 1)); // Exponential backoff
            print('⏳ Waiting ${delay.inSeconds}s before retry...');
            await Future.delayed(delay);
            continue;
          }
          print('❌ Max retries reached. HTTP error ${response.statusCode}: ${response.body}');
          return null;
        } else {
          print('❌ HTTP error ${response.statusCode}: ${response.body}');
          return null;
        }
        
      } catch (e) {
        print('⚠️ Network error on attempt $attempt: $e');
        if (attempt < maxRetries) {
          final delay = initialDelay * (1 << (attempt - 1)); // Exponential backoff
          print('⏳ Waiting ${delay.inSeconds}s before retry...');
          await Future.delayed(delay);
          continue;
        }
        print('❌ Max retries reached. Final error: $e');
        return null;
      }
    }
    
    return null;
  }
  
  /// Check if Gemini backend is available
  Future<bool> isAvailable() async {
    try {
      final uri = Uri.parse('$baseUrl/health');
      final response = await http.get(uri).timeout(
        const Duration(seconds: 3),
      );
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['status'] == 'healthy' && 
               data['gemini_configured'] == true;
      }
      
      return false;
    } catch (e) {
      return false;
    }
  }
}
