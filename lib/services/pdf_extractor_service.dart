import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'package:syncfusion_flutter_pdf/pdf.dart';
import '../models/itv_data.dart';

/// Service for extracting ITV data from PDF files using Syncfusion PDF
class PDFExtractorService {
  /// Extract ITV data from PDF bytes
  Future<ITVData?> extractFromPDF(Uint8List pdfBytes, String filename) async {
    // Always print to console (not just debug mode)
    print('🔍 Starting PDF extraction for: $filename');
    print('   PDF size: ${pdfBytes.length} bytes');
    
    try {
      // Load PDF document using Syncfusion
      print('📄 Loading PDF with Syncfusion...');
      final PdfDocument document = PdfDocument(inputBytes: pdfBytes);
      print('📖 PDF loaded successfully, pages: ${document.pages.count}');
      
      // Extract text from all pages
      final StringBuffer fullText = StringBuffer();
      
      // Use PdfTextExtractor to extract text from the document
      final PdfTextExtractor extractor = PdfTextExtractor(document);
      
      for (int i = 0; i < document.pages.count; i++) {
        // Extract text from each page
        final String pageText = extractor.extractText(startPageIndex: i, endPageIndex: i);
        fullText.write(pageText);
        fullText.write('\n');
      }
      
      // Dispose document
      document.dispose();
      
      final text = fullText.toString();
      
      print('📄 Extracted ${text.length} characters from $filename');
      if (text.length > 0) {
        // Show more text to find MMA location
        final previewLength = text.length > 2000 ? 2000 : text.length;
        print('   First $previewLength chars: ${text.substring(0, previewLength)}');
        print('   Looking for MMA in full text...');
        
        // Search for common section headers
        if (text.toUpperCase().contains('DATOS TÉCNICOS') || 
            text.toUpperCase().contains('DATOS TECNICOS') ||
            text.toUpperCase().contains('CARACTERÍSTICAS')) {
          print('   ✓ Found technical data section');
        }
      }
      
      // Extract fields using regex patterns
      final matricula = _extractMatricula(text);
      final bastidor = _extractBastidor(text);
      final fechaInspeccion = _extractFechaInspeccion(text);
      final proximaITV = _extractProximaITV(text);
      final resultado = _extractResultado(text);
      final mma = _extractMMA(text);
      final tipoVehiculo = _extractTipoVehiculo(text);
      final esServicioPublico = _detectServicioPublico(text, tipoVehiculo);
      
      // Validate required fields
      print('🔍 Validating extracted fields:');
      print('   Matricula: "$matricula" (${matricula.isEmpty ? "EMPTY" : "OK"})');
      print('   Bastidor: "$bastidor" (${bastidor.isEmpty ? "EMPTY" : "OK"})');
      print('   Resultado: "$resultado" (${resultado.isEmpty ? "EMPTY" : "OK"})');
      print('   MMA: $mma kg (${mma == 0 ? "MISSING" : "OK"})');
      
      if (matricula.isEmpty || bastidor.isEmpty || resultado.isEmpty || mma == 0) {
        print('❌ Failed to extract required fields from $filename');
        
        // If MMA is missing, show more context to help debug
        if (mma == 0 && text.length > 0) {
          print('📋 FULL TEXT FOR DEBUGGING (first 3000 chars):');
          print(text.substring(0, text.length > 3000 ? 3000 : text.length));
        }
        
        return null;
      }
      
      print('✅ Successfully extracted ITV data from $filename');
      
      return ITVData(
        matricula: matricula,
        bastidor: bastidor,
        fechaInspeccion: fechaInspeccion,
        proximaITV: proximaITV,
        resultado: resultado,
        mma: mma,
        tipoVehiculo: tipoVehiculo,
        esServicioPublico: esServicioPublico,
        nombreArchivo: filename,
      );
    } catch (e, stackTrace) {
      print('❌ ERROR extracting PDF data from $filename');
      print('   Error: $e');
      print('   Stack trace: $stackTrace');
      return null;
    }
  }

  /// Extract license plate (matricula)
  String _extractMatricula(String text) {
    // Spanish license plate patterns:
    // Old: 1234 ABC, 1234-ABC
    // New: 1234 ABC, 1234-ABC
    // Trailer: R-1234-BBB
    final patterns = [
      RegExp(r'Matrícula[:\s]+([A-Z0-9]{1,5}[\s\-][A-Z]{3})', caseSensitive: false),
      RegExp(r'Matrícula[:\s]+(R[\-\s]\d{4}[\-\s][A-Z]{3})', caseSensitive: false),
      RegExp(r'\b(\d{4}\s?[A-Z]{3})\b'),
      RegExp(r'\b(R-\d{4}-[A-Z]{3})\b'),
    ];
    
    for (final pattern in patterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        return match.group(1)?.trim().toUpperCase() ?? '';
      }
    }
    
    return '';
  }

  /// Extract VIN/chassis number (bastidor)
  String _extractBastidor(String text) {
    // VIN is 17 alphanumeric characters
    final patterns = [
      RegExp(r'Bastidor[:\s\(VIN\)]*[:\s]+([A-Z0-9]{17})', caseSensitive: false),
      RegExp(r'VIN[:\s]+([A-Z0-9]{17})', caseSensitive: false),
      RegExp(r'\b([A-Z0-9]{17})\b'),
    ];
    
    for (final pattern in patterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        final vin = match.group(1)?.trim().toUpperCase() ?? '';
        // VIN should not contain I, O, or Q
        if (vin.length == 17 && !vin.contains('I') && !vin.contains('O') && !vin.contains('Q')) {
          return vin;
        }
      }
    }
    
    return '';
  }

  /// Extract inspection date
  DateTime? _extractFechaInspeccion(String text) {
    // Spanish date formats: DD/MM/YYYY, DD-MM-YYYY
    final patterns = [
      RegExp(r'Fecha de inspección[:\s]+(\d{2})[\/\-](\d{2})[\/\-](\d{4})', caseSensitive: false),
      RegExp(r'Fecha inspección[:\s]+(\d{2})[\/\-](\d{2})[\/\-](\d{4})', caseSensitive: false),
      RegExp(r'inspeccion[:\s]+(\d{2})[\/\-](\d{2})[\/\-](\d{4})', caseSensitive: false),
    ];
    
    for (final pattern in patterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        try {
          final day = int.parse(match.group(1)!);
          final month = int.parse(match.group(2)!);
          final year = int.parse(match.group(3)!);
          return DateTime(year, month, day);
        } catch (e) {
          continue;
        }
      }
    }
    
    return null;
  }

  /// Extract next ITV date
  DateTime? _extractProximaITV(String text) {
    final patterns = [
      RegExp(r'Próxima ITV[:\s]+(\d{2})[\/\-](\d{2})[\/\-](\d{4})', caseSensitive: false),
      RegExp(r'Proxima ITV[:\s]+(\d{2})[\/\-](\d{2})[\/\-](\d{4})', caseSensitive: false),
      RegExp(r'Próxima inspección[:\s]+(\d{2})[\/\-](\d{2})[\/\-](\d{4})', caseSensitive: false),
    ];
    
    for (final pattern in patterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        try {
          final day = int.parse(match.group(1)!);
          final month = int.parse(match.group(2)!);
          final year = int.parse(match.group(3)!);
          return DateTime(year, month, day);
        } catch (e) {
          continue;
        }
      }
    }
    
    return null;
  }

  /// Extract inspection result
  String _extractResultado(String text) {
    // Look for FAVORABLE, DESFAVORABLE, or NEGATIVA
    final upperText = text.toUpperCase();
    
    if (upperText.contains('RESULTADO') || upperText.contains('DICTAMEN')) {
      if (upperText.contains('FAVORABLE') && !upperText.contains('DESFAVORABLE')) {
        return 'FAVORABLE';
      } else if (upperText.contains('DESFAVORABLE')) {
        return 'DESFAVORABLE';
      } else if (upperText.contains('NEGATIVA')) {
        return 'NEGATIVA';
      }
    }
    
    // Fallback: search anywhere in text
    if (upperText.contains('FAVORABLE') && !upperText.contains('DESFAVORABLE')) {
      return 'FAVORABLE';
    } else if (upperText.contains('DESFAVORABLE')) {
      return 'DESFAVORABLE';
    } else if (upperText.contains('NEGATIVA')) {
      return 'NEGATIVA';
    }
    
    return '';
  }

  /// Extract MMA (Masa Máxima Autorizada)
  int _extractMMA(String text) {
    print('🔍 Searching for MMA patterns...');
    
    // Look for MMA in kg with many different formats
    final patterns = [
      // Standard formats
      RegExp(r'Masa Máxima Autorizada[:\s\(MMA\)]*[:\s]*(\d{3,6})\s*kg', caseSensitive: false),
      RegExp(r'MMA[:\s]+(\d{3,6})\s*kg', caseSensitive: false),
      RegExp(r'M\.M\.A\.?[:\s]+(\d{3,6})\s*kg', caseSensitive: false),
      
      // With colons, spaces, or line breaks
      RegExp(r'Masa Máxima Autorizada[:\s]+(\d{3,6})', caseSensitive: false),
      RegExp(r'Masa máxima autorizada[:\s]+(\d{3,6})', caseSensitive: false),
      RegExp(r'MASA MÁXIMA AUTORIZADA[:\s]+(\d{3,6})', caseSensitive: false),
      RegExp(r'MASA MAXIMA AUTORIZADA[:\s]+(\d{3,6})', caseSensitive: false),
      
      // Short forms
      RegExp(r'MMA[:\s]*(\d{3,6})\s*(?:kg|KG)?', caseSensitive: false),
      RegExp(r'M\.M\.A[:\s]*(\d{3,6})', caseSensitive: false),
      
      // With "TARA" or "PESO" context (MMA usually near these)
      RegExp(r'TARA.*?(\d{3,6})\s*kg.*?MMA.*?(\d{3,6})', caseSensitive: false),
      RegExp(r'Peso.*?(\d{3,6})', caseSensitive: false),
      
      // Just look for "MMA" followed by a number within 50 chars
      RegExp(r'MMA[^0-9]{0,50}(\d{3,6})', caseSensitive: false),
      
      // Alternative Spanish terms
      RegExp(r'Peso.*?máximo.*?(\d{3,6})', caseSensitive: false),
      RegExp(r'Carga.*?máxima.*?(\d{3,6})', caseSensitive: false),
    ];
    
    for (int i = 0; i < patterns.length; i++) {
      final pattern = patterns[i];
      final match = pattern.firstMatch(text);
      if (match != null) {
        try {
          final value = int.parse(match.group(match.groupCount)!);
          // Sanity check: MMA should be between 500 kg and 100,000 kg
          if (value >= 500 && value <= 100000) {
            print('✅ Found MMA using pattern $i: $value kg');
            return value;
          } else {
            print('⚠️  Pattern $i matched but value $value is out of range');
          }
        } catch (e) {
          print('⚠️  Pattern $i matched but failed to parse: $e');
          continue;
        }
      }
    }
    
    print('❌ No MMA pattern matched');
    
    // Last resort: Look for weight-related keywords followed by numbers
    // Common patterns in Spanish ITV:
    // - "Tara: XXXX" followed by "MMA: YYYY" or "Peso máximo: YYYY"
    // - Numbers in a "PESOS" or "MASAS" section
    final contextPatterns = [
      // Look for "Tara" followed by MMA within next 200 chars
      RegExp(r'Tara[:\s]*(\d{3,5})[^\d]*(?:MMA|Peso.*?máximo|Masa.*?máxima)[:\s]*(\d{3,6})', caseSensitive: false),
      // Look for rows with multiple weights
      RegExp(r'(\d{3,5})[^\d]{1,30}(\d{4,6})[^\d]{1,30}(\d{3,5})', caseSensitive: false),
      // Look near "kg" mentions
      RegExp(r'(\d{4,6})\s*kg', caseSensitive: false),
      // Just find largest 4-5 digit number (likely MMA for vehicles)
      RegExp(r'\b(\d{4,5})\b'),
    ];
    
    // Try each fallback pattern
    for (int i = 0; i < contextPatterns.length; i++) {
      final matches = contextPatterns[i].allMatches(text);
      if (matches.isNotEmpty) {
        print('   Trying fallback pattern $i, found ${matches.length} matches');
        
        // For Tara/MMA pattern, take the second (larger) number
        if (i == 0 && matches.first.groupCount >= 2) {
          try {
            final value = int.parse(matches.first.group(2)!);
            if (value >= 500 && value <= 100000) {
              print('✅ Found MMA using Tara/MMA context: $value kg');
              return value;
            }
          } catch (e) {
            continue;
          }
        }
        
        // For "kg" pattern, take the number before kg
        if (i == 2) {
          for (final match in matches) {
            try {
              final value = int.parse(match.group(1)!);
              if (value >= 3000 && value <= 100000) {
                print('✅ Found MMA near "kg": $value kg');
                return value;
              }
            } catch (e) {
              continue;
            }
          }
        }
      }
    }
    
    // Ultimate fallback: find the largest 4-6 digit number in reasonable range
    final allNumbers = RegExp(r'\b(\d{4,6})\b').allMatches(text);
    print('   Found ${allNumbers.length} potential 4-6 digit numbers');
    
    int maxValue = 0;
    for (final match in allNumbers) {
      try {
        final value = int.parse(match.group(1)!);
        // MMA for buses/trucks is typically 3,000 - 50,000 kg
        if (value >= 3000 && value <= 50000 && value > maxValue) {
          maxValue = value;
        }
      } catch (e) {
        continue;
      }
    }
    
    if (maxValue > 0) {
      print('⚠️  Using largest reasonable number as MMA: $maxValue kg (fallback)');
      return maxValue;
    }
    
    return 0;
  }

  /// Extract vehicle type
  String _extractTipoVehiculo(String text) {
    final upperText = text.toUpperCase();
    
    // Common Spanish vehicle types
    final vehicleTypes = {
      'CAMIÓN': ['CAMIÓN', 'CAMION RIGIDO', 'CAMION RÍGIDO'],
      'TRACTORA': ['TRACTORA', 'CABEZA TRACTORA', 'TRACTOR'],
      'AUTOBÚS': ['AUTOBUS', 'AUTOBÚS', 'BUS'],
      'REMOLQUE': ['REMOLQUE', 'SEMI-REMOLQUE', 'SEMIREMOLQUE'],
      'TAXI': ['TAXI'],
      'FURGONETA': ['FURGONETA', 'FURGÓN'],
      'TURISMO': ['TURISMO', 'VEHICULO TURISMO'],
      'VTC': ['VTC', 'ARRENDAMIENTO CON CONDUCTOR'],
      'AMBULANCIA': ['AMBULANCIA'],
    };
    
    for (final entry in vehicleTypes.entries) {
      for (final keyword in entry.value) {
        if (upperText.contains(keyword)) {
          return entry.key;
        }
      }
    }
    
    return 'DESCONOCIDO';
  }

  /// Detect if vehicle is in special public service category
  bool _detectServicioPublico(String text, String tipoVehiculo) {
    final upperText = text.toUpperCase();
    
    // Check vehicle type
    if (tipoVehiculo == 'TAXI' || tipoVehiculo == 'VTC' || 
        tipoVehiculo == 'AMBULANCIA' || tipoVehiculo == 'AUTOBÚS') {
      return true;
    }
    
    // Check for explicit service público markers
    if (upperText.contains('SERVICIO PÚBLICO') || 
        upperText.contains('SERVICIO PUBLICO') ||
        upperText.contains('TAXI') ||
        upperText.contains('VTC')) {
      return true;
    }
    
    return false;
  }
}
