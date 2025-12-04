import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'package:syncfusion_flutter_pdf/pdf.dart';
import '../models/itv_data.dart';

/// Service for extracting ITV data from PDF files using Syncfusion PDF
class PDFExtractorService {
  /// Extract ITV data from PDF bytes
  Future<ITVData?> extractFromPDF(Uint8List pdfBytes, String filename) async {
    try {
      // Load PDF document using Syncfusion
      final PdfDocument document = PdfDocument(inputBytes: pdfBytes);
      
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
      
      if (kDebugMode) {
        debugPrint('📄 Extracted ${text.length} characters from $filename');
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
      if (matricula.isEmpty || bastidor.isEmpty || resultado.isEmpty || mma == 0) {
        if (kDebugMode) {
          debugPrint('❌ Failed to extract required fields from $filename');
          debugPrint('   Matricula: $matricula');
          debugPrint('   Bastidor: $bastidor');
          debugPrint('   Resultado: $resultado');
          debugPrint('   MMA: $mma');
          debugPrint('   Extracted text preview: ${text.substring(0, text.length > 500 ? 500 : text.length)}');
        }
        return null;
      }
      
      if (kDebugMode) {
        debugPrint('✅ Successfully extracted ITV data from $filename');
        debugPrint('   Matricula: $matricula');
        debugPrint('   MMA: $mma kg');
        debugPrint('   Resultado: $resultado');
      }
      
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
    } catch (e) {
      if (kDebugMode) {
        debugPrint('❌ Error extracting PDF data from $filename: $e');
      }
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
    // Look for MMA in kg
    final patterns = [
      RegExp(r'Masa Máxima Autorizada[:\s\(MMA\)]*[:\s]*(\d{3,6})\s*kg', caseSensitive: false),
      RegExp(r'MMA[:\s]+(\d{3,6})\s*kg', caseSensitive: false),
      RegExp(r'M\.M\.A\.?[:\s]+(\d{3,6})\s*kg', caseSensitive: false),
      RegExp(r'Masa.*?Autorizada.*?[:\s]+(\d{3,6})\s*kg', caseSensitive: false),
      // Sometimes MMA appears without "kg" suffix
      RegExp(r'Masa Máxima Autorizada[:\s\(MMA\)]*[:\s]+(\d{3,6})\s*(?:$|\n|\s[A-Za-z])', caseSensitive: false),
    ];
    
    for (final pattern in patterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        try {
          return int.parse(match.group(1)!);
        } catch (e) {
          continue;
        }
      }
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
