import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'dart:convert';

/// Service to extract ITV data using Gemini LLM backend
class GeminiPDFService {
  final String baseUrl;
  
  // Use relative URL to avoid CORS issues (proxy handles backend routing)
  GeminiPDFService({this.baseUrl = ''});
  
  /// Extract ITV data from PDF using Gemini backend
  Future<Map<String, dynamic>?> extractPDFData(
    Uint8List pdfBytes,
    String filename,
  ) async {
    try {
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
          return jsonResponse['data'] as Map<String, dynamic>;
        } else {
          print('❌ Gemini extraction failed: ${jsonResponse['error']}');
          return null;
        }
      } else {
        print('❌ HTTP error ${response.statusCode}: ${response.body}');
        return null;
      }
      
    } catch (e) {
      print('❌ Gemini PDF extraction error: $e');
      return null;
    }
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
