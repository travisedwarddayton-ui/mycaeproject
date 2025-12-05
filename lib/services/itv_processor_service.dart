import 'dart:typed_data';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:intl/intl.dart';
import '../models/itv_record.dart';

/// Complete ITV PDF processor implementing exact 6-step TRA020 validation
class ITVProcessorService {
  final List<ClientInfo> clients;
  
  ITVProcessorService({required this.clients});
  
  /// Process a single ITV PDF file through all 6 validation steps
  Future<ITVRecord?> processPDF(Uint8List pdfBytes, String filename) async {
    try {
      // Extract text from PDF
      final PdfDocument document = PdfDocument(inputBytes: pdfBytes);
      final StringBuffer textBuffer = StringBuffer();
      
      for (int i = 0; i < document.pages.count; i++) {
        final PdfTextExtractor extractor = PdfTextExtractor(document);
        textBuffer.write(extractor.extractText(startPageIndex: i, endPageIndex: i));
        textBuffer.write('\n');
      }
      
      document.dispose();
      final String fullText = textBuffer.toString();
      
      if (fullText.isEmpty) {
        return null;
      }
      
      // Extract all fields
      final extractedData = _extractAllFields(fullText);
      
      if (extractedData['matricula'] == null) {
        return null;
      }
      
      // Apply 6-step validation logic
      return _apply6StepValidation(extractedData);
      
    } catch (e) {
      return null;
    }
  }
  
  /// Extract all fields from PDF text
  Map<String, dynamic> _extractAllFields(String text) {
    final result = <String, dynamic>{};
    
    // Matricula
    final matriculaMatch = RegExp(r'Matrícula:?\s*([A-Z0-9]{4,8})', caseSensitive: false).firstMatch(text);
    result['matricula'] = matriculaMatch?.group(1)?.toUpperCase();
    
    // Bastidor/VIN
    final bastidorMatch = RegExp(r'Bastidor:?\s*([A-Z0-9]{17})', caseSensitive: false).firstMatch(text);
    result['bastidor'] = bastidorMatch?.group(1)?.toUpperCase();
    
    // Marca y Modelo
    final marcaMatch = RegExp(r'Marca:?\s*([A-ZÁÉÍÓÚÑ\s\-]+)', caseSensitive: false).firstMatch(text);
    result['marca'] = marcaMatch?.group(1)?.trim();
    
    final modeloMatch = RegExp(r'Modelo:?\s*([A-Z0-9\s\-/]+)', caseSensitive: false).firstMatch(text);
    result['modelo'] = modeloMatch?.group(1)?.trim();
    
    // Titular y CIF
    // Extract titular - stop at Cotitulares, CIF, NIF, or newline to avoid capturing extra text
    final titularMatch = RegExp(r'(?:Filiación|Titular):?\s*([A-ZÁÉÍÓÚÑ\s]+?(?:S\.?L\.?U?\.?|S\.?A\.?)?)\s*(?:Cotitulares|CIF|NIF|\n|Domicilio)', caseSensitive: false).firstMatch(text);
    result['titular'] = titularMatch?.group(1)?.trim();
    
    final cifMatch = RegExp(r'(?:CIF|NIF):?\s*([A-Z][0-9]{8})', caseSensitive: false).firstMatch(text);
    result['cif'] = cifMatch?.group(1)?.toUpperCase();
    
    // Renting
    final rentingMatch = RegExp(r'Renting:?\s*(Sí|No)', caseSensitive: false).firstMatch(text);
    result['renting'] = rentingMatch?.group(1);
    
    if (result['renting']?.toLowerCase() == 'sí') {
      final arrendatarioMatch = RegExp(r'Arrendatario:?\s*([A-ZÁÉÍÓÚÑ\s]+(?:S\.?L\.?|S\.?A\.?|S\.?L\.?U\.?)?)', caseSensitive: false).firstMatch(text);
      result['arrendatario'] = arrendatarioMatch?.group(1)?.trim();
      
      final periodoMatch = RegExp(r'Periodo(?:\s+de)?\s+arrendamiento:?\s*([^\n]+)', caseSensitive: false).firstMatch(text);
      result['periodoArrendamiento'] = periodoMatch?.group(1)?.trim();
    }
    
    // Historial de titulares
    result['historialTitulares'] = _extractHistorialTitulares(text);
    
    // Bajas
    result['bajas'] = _extractBajas(text);
    
    // Inspecciones (extract all ITV records)
    result['inspecciones'] = _extractInspecciones(text);
    
    // Tipo vehículo
    final tipoMatch = RegExp(r'Tipo(?:\s+de)?\s+vehículo:?\s*([A-ZÁÉÍÓÚÑ\s]+)', caseSensitive: false).firstMatch(text);
    result['tipoVehiculo'] = tipoMatch?.group(1)?.trim();
    
    // MMA
    final mmaMatch = RegExp(r'(?:MMA|Masa\s+Máxima\s+Autorizada)[:\s]*(\d{4,6})\s*kg', caseSensitive: false).firstMatch(text);
    if (mmaMatch != null) {
      result['mma'] = int.tryParse(mmaMatch.group(1)!);
    }
    
    return result;
  }
  
  /// Extract historial de titulares
  List<Map<String, dynamic>> _extractHistorialTitulares(String text) {
    final List<Map<String, dynamic>> historial = [];
    final historialSection = RegExp(r'HISTORIAL\s+DE\s+TITULARES(.+?)(?=HISTORIAL|INSPECCIONES|$)', caseSensitive: false, dotAll: true).firstMatch(text);
    
    if (historialSection != null) {
      final section = historialSection.group(1)!;
      final entries = RegExp(r'(\d{2}/\d{2}/\d{4}):?\s*([^\n]+)', caseSensitive: false).allMatches(section);
      
      for (final entry in entries) {
        historial.add({
          'fecha': _parseDate(entry.group(1)!),
          'titular': entry.group(2)!.trim(),
        });
      }
    }
    
    return historial;
  }
  
  /// Extract bajas (deregistrations)
  List<Map<String, dynamic>> _extractBajas(String text) {
    final List<Map<String, dynamic>> bajas = [];
    final bajaMatches = RegExp(r'Baja\s+desde:?\s*(\d{2}/\d{2}/\d{4})\s+hasta:?\s*(\d{2}/\d{2}/\d{4})', caseSensitive: false).allMatches(text);
    
    for (final match in bajaMatches) {
      bajas.add({
        'desde': _parseDate(match.group(1)!),
        'hasta': _parseDate(match.group(2)!),
      });
    }
    
    return bajas;
  }
  
  /// Extract all ITV inspections
  List<InspeccionITV> _extractInspecciones(String text) {
    final List<InspeccionITV> inspecciones = [];
    
    // Find inspection table section
    final inspSection = RegExp(r'HISTORIAL\s+DE\s+INSPECCIONES(.+?)(?=CARACTERÍSTICAS|$)', caseSensitive: false, dotAll: true).firstMatch(text);
    
    if (inspSection != null) {
      final section = inspSection.group(1)!;
      
      // Match each inspection row: Date, km, Result, Station
      final rows = RegExp(r'(\d{2}/\d{2}/\d{4})\s+(\d[\d\.\s]*\d)\s+(FAVORABLE|DESFAVORABLE|NEGATIVA)\s+([^\n]+)', caseSensitive: false).allMatches(section);
      
      for (final row in rows) {
        final fecha = _parseDate(row.group(1)!);
        final kmStr = row.group(2)!.replaceAll(RegExp(r'[^\d]'), '');
        final km = int.tryParse(kmStr) ?? 0;
        final resultado = row.group(3)!.toUpperCase();
        final estacion = row.group(4)!.trim();
        
        if (fecha != null && km > 0) {
          inspecciones.add(InspeccionITV(
            fecha: fecha,
            km: km,
            resultado: resultado,
            estacion: estacion,
          ));
        }
      }
    }
    
    // Sort by date descending (newest first)
    inspecciones.sort((a, b) => b.fecha.compareTo(a.fecha));
    
    return inspecciones;
  }
  
  /// Apply exact 6-step TRA020 validation logic
  ITVRecord _apply6StepValidation(Map<String, dynamic> data) {
    String comentarios = '';
    bool elegible = false;
    
    final String matricula = data['matricula'] ?? '';
    final List<InspeccionITV> inspecciones = data['inspecciones'] ?? [];
    
    // STEP 1: Titularity check
    final String? titular = data['titular'];
    final String? cif = data['cif'];
    bool isClientOwner = _isClientMatch(titular, cif);
    
    if (isClientOwner) {
      // Client is direct owner - proceed to Step 4
      return _continueToStep4(data, comentarios, inspecciones);
    }
    
    // STEP 2: Renting / Historial de Titulares
    final String? renting = data['renting'];
    
    if (renting?.toLowerCase() == 'sí') {
      // Check arrendatario
      final String? arrendatario = data['arrendatario'];
      final String? periodo = data['periodoArrendamiento'];
      
      if (arrendatario != null && _isClientMatch(arrendatario, null)) {
        // Check if rental >= 14 months (426 days)
        final int? rentalDays = _extractRentalDurationDays(periodo);
        
        if (rentalDays != null && rentalDays >= 426) {
          // Valid rental >= 14 months
          return _continueToStep4(data, comentarios, inspecciones);
        } else {
          comentarios = 'Alquiler <14 meses o sin relación con cliente → No susceptible de CAE';
          elegible = false;
          return _buildRecord(data, comentarios, elegible, null, null);
        }
      } else {
        comentarios = 'Alquiler sin relación con cliente → No susceptible de CAE';
        elegible = false;
        return _buildRecord(data, comentarios, elegible, null, null);
      }
    } else {
      // Check historial de titulares
      final List<Map<String, dynamic>> historial = data['historialTitulares'] ?? [];
      
      if (historial.isNotEmpty) {
        // Check if client was owner for >= 14 months
        DateTime? clientStartDate;
        
        for (final entry in historial) {
          final String titular = entry['titular'] ?? '';
          if (_isClientMatch(titular, null)) {
            clientStartDate = entry['fecha'];
            break;
          }
        }
        
        if (clientStartDate != null) {
          final daysSinceOwnership = DateTime.now().difference(clientStartDate).inDays;
          
          if (daysSinceOwnership >= 426) {
            // Valid ownership >= 14 months
            return _continueToStep4(data, comentarios, inspecciones);
          } else {
            comentarios = 'Titularidad cliente <14 meses → No susceptible de CAE';
            elegible = false;
            return _buildRecord(data, comentarios, elegible, null, null);
          }
        } else {
          comentarios = 'Sin relación con cliente → No susceptible de CAE';
          elegible = false;
          return _buildRecord(data, comentarios, elegible, null, null);
        }
      } else {
        comentarios = 'Sin relación con cliente → No susceptible de CAE';
        elegible = false;
        return _buildRecord(data, comentarios, elegible, null, null);
      }
    }
  }
  
  /// Continue to Step 4 after passing Steps 1-3
  ITVRecord _continueToStep4(Map<String, dynamic> data, String comentarios, List<InspeccionITV> inspecciones) {
    bool elegible = false;
    
    // STEP 3: Check for bajas after 01/01/2023
    final List<Map<String, dynamic>> bajas = data['bajas'] ?? [];
    final DateTime cutoffDate = DateTime(2023, 1, 1);
    
    for (final baja in bajas) {
      final DateTime? desde = baja['desde'];
      if (desde != null && desde.isAfter(cutoffDate)) {
        final String desdeStr = DateFormat('dd/MM/yyyy').format(desde);
        final String hastaStr = baja['hasta'] != null ? DateFormat('dd/MM/yyyy').format(baja['hasta']) : 'actualidad';
        comentarios += (comentarios.isEmpty ? '' : ' | ') + 'Vehículo de baja del $desdeStr hasta el $hastaStr';
      }
    }
    
    // STEP 4: Select two valid ITV registers
    final List<InspeccionITV> validInspections = [];
    
    int? lastKm;
    for (final insp in inspecciones) {
      // Skip DESFAVORABLE or NEGATIVA
      if (insp.resultado == 'DESFAVORABLE' || insp.resultado == 'NEGATIVA') {
        continue;
      }
      
      // Skip if km is lower than previous (rollback)
      if (lastKm != null && insp.km < lastKm) {
        continue;
      }
      
      validInspections.add(insp);
      lastKm = insp.km;
    }
    
    if (validInspections.length < 2) {
      comentarios += (comentarios.isEmpty ? '' : ' | ') + 'Sin dos lecturas ITV favorables crecientes → No susceptible de CAE';
      elegible = false;
      return _buildRecord(data, comentarios, elegible, null, null);
    }
    
    // Take last two valid inspections
    final InspeccionITV ultima = validInspections[0];
    final InspeccionITV penultima = validInspections[1];
    
    // STEP 5: Calculations
    final int diasEntre = ultima.fecha.difference(penultima.fecha).inDays;
    final int kmItv = ultima.km - penultima.km;
    final int km1Anio = (kmItv / diasEntre * 365).round();
    
    // STEP 6: Post-2023 ownership flag
    final List<Map<String, dynamic>> historial = data['historialTitulares'] ?? [];
    if (historial.isNotEmpty) {
      for (final entry in historial) {
        final DateTime? fecha = entry['fecha'];
        final String titular = entry['titular'] ?? '';
        
        if (fecha != null && fecha.isAfter(cutoffDate) && _isClientMatch(titular, null)) {
          final String fechaStr = DateFormat('dd/MM/yyyy').format(fecha);
          comentarios += (comentarios.isEmpty ? '' : ' | ') + 'Titular/arrendatario desde $fechaStr (post-2023) → ahorros parciales';
          break;
        }
      }
    }
    
    // Check renting start date for post-2023
    final String? periodo = data['periodoArrendamiento'];
    if (periodo != null) {
      final DateTime? rentingStart = _extractRentalStartDate(periodo);
      if (rentingStart != null && rentingStart.isAfter(cutoffDate)) {
        final String fechaStr = DateFormat('dd/MM/yyyy').format(rentingStart);
        comentarios += (comentarios.isEmpty ? '' : ' | ') + 'Arrendatario desde $fechaStr (post-2023) → ahorros parciales';
      }
    }
    
    elegible = true;
    
    return _buildRecord(
      data,
      comentarios,
      elegible,
      penultima,
      ultima,
      diasEntre: diasEntre,
      kmItv: kmItv,
      km1Anio: km1Anio,
    );
  }
  
  /// Build final ITVRecord
  ITVRecord _buildRecord(
    Map<String, dynamic> data,
    String comentarios,
    bool elegible,
    InspeccionITV? penultima,
    InspeccionITV? ultima, {
    int? diasEntre,
    int? kmItv,
    int? km1Anio,
  }) {
    return ITVRecord(
      matricula: data['matricula'] ?? '',
      fechaPenultima: penultima?.fecha,
      kmPenultima: penultima?.km,
      fechaUltima: ultima?.fecha,
      kmUltima: ultima?.km,
      diasEntre: diasEntre,
      kmItv: kmItv,
      km1Anio: km1Anio,
      kmInt: 0,
      comentarios: comentarios,
      elegible: elegible,
      bastidor: data['bastidor'],
      titular: data['titular'],
      cif: data['cif'],
      marca: data['marca'],
      modelo: data['modelo'],
      tipoVehiculo: data['tipoVehiculo'],
      mma: data['mma'],
      renting: data['renting'],
      arrendatario: data['arrendatario'],
      periodoArrendamiento: data['periodoArrendamiento'],
      historialTitulares: data['historialTitulares'] ?? [],
      bajas: data['bajas'] ?? [],
      inspecciones: data['inspecciones'] ?? [],
    );
  }
  
  /// Check if name/CIF matches any client (fuzzy matching)
  bool _isClientMatch(String? name, String? cif) {
    if (name == null && cif == null) return false;
    
    final nameUpper = name?.toUpperCase() ?? '';
    final cifUpper = cif?.toUpperCase() ?? '';
    
    for (final client in clients) {
      // Exact CIF match
      if (cifUpper.isNotEmpty && client.cif.toUpperCase() == cifUpper) {
        return true;
      }
      
      // Name matching (including aliases)
      if (nameUpper.isNotEmpty) {
        if (client.name.toUpperCase() == nameUpper) {
          return true;
        }
        
        for (final alias in client.aliases) {
          if (alias.toUpperCase() == nameUpper || nameUpper.contains(alias.toUpperCase())) {
            return true;
          }
        }
      }
    }
    
    return false;
  }
  
  /// Extract rental duration in days from periodo text
  int? _extractRentalDurationDays(String? periodo) {
    if (periodo == null) return null;
    
    // Try to extract months: "28 meses" or "(28 meses)"
    final monthsMatch = RegExp(r'(\d+)\s*mes(?:es)?', caseSensitive: false).firstMatch(periodo);
    if (monthsMatch != null) {
      final months = int.tryParse(monthsMatch.group(1)!);
      if (months != null) {
        return (months * 30.44).round(); // Average days per month
      }
    }
    
    // Try to extract date range: "Desde 01/09/2023 hasta 31/12/2025"
    final dateRangeMatch = RegExp(r'Desde\s+(\d{2}/\d{2}/\d{4})\s+hasta\s+(\d{2}/\d{2}/\d{4})', caseSensitive: false).firstMatch(periodo);
    if (dateRangeMatch != null) {
      final desde = _parseDate(dateRangeMatch.group(1)!);
      final hasta = _parseDate(dateRangeMatch.group(2)!);
      
      if (desde != null && hasta != null) {
        return hasta.difference(desde).inDays;
      }
    }
    
    return null;
  }
  
  /// Extract rental start date from periodo text
  DateTime? _extractRentalStartDate(String? periodo) {
    if (periodo == null) return null;
    
    final dateMatch = RegExp(r'Desde\s+(\d{2}/\d{2}/\d{4})', caseSensitive: false).firstMatch(periodo);
    if (dateMatch != null) {
      return _parseDate(dateMatch.group(1)!);
    }
    
    return null;
  }
  
  /// Parse Spanish date format (dd/mm/yyyy)
  DateTime? _parseDate(String dateStr) {
    try {
      final parts = dateStr.split('/');
      if (parts.length == 3) {
        final day = int.parse(parts[0]);
        final month = int.parse(parts[1]);
        final year = int.parse(parts[2]);
        return DateTime(year, month, day);
      }
    } catch (_) {}
    return null;
  }
}
