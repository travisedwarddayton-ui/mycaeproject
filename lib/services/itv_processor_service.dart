import 'dart:typed_data';
import 'package:intl/intl.dart';
import '../models/itv_record.dart';
import 'gemini_pdf_service.dart';

/// Complete ITV PDF processor implementing exact 6-step TRA020 validation
/// Now using Gemini LLM for intelligent PDF extraction
class ITVProcessorService {
  final List<ClientInfo> clients;
  final GeminiPDFService geminiService;
  
  ITVProcessorService({
    required this.clients,
    GeminiPDFService? geminiService,
  }) : geminiService = geminiService ?? GeminiPDFService(
    // Use same-origin API endpoint (served via proxy or deployed backend)
    baseUrl: ''  // Empty string = relative URL (same origin)
  );
  
  /// Process a single ITV PDF file through all 6 validation steps
  Future<ITVRecord?> processPDF(Uint8List pdfBytes, String filename) async {
    try {
      // Use Gemini LLM for PDF extraction
      final extractedData = await geminiService.extractPDFData(pdfBytes, filename);
      
      if (extractedData == null) {
        print('❌ Gemini extraction failed for $filename');
        return null;
      }
      
      // NEW SCHEMA: matricula is nested in vehiculo
      final vehiculo = extractedData['vehiculo'] as Map<String, dynamic>?;
      if (vehiculo == null || vehiculo['matricula'] == null) {
        print('❌ No matrícula found in $filename');
        return null;
      }
      
      // Convert Gemini response to internal data structure
      final convertedData = _convertGeminiResponse(extractedData);
      
      // Store the original extracted data for database storage
      convertedData['__extracted_data__'] = extractedData;
      
      // Apply 6-step validation logic
      return _apply6StepValidation(convertedData);
      
    } catch (e) {
      print('❌ Error processing $filename: $e');
      return null;
    }
  }
  
  /// Note: PDF extraction is now handled by Gemini LLM service
  /// Old regex-based extraction methods have been removed
  
  /// Convert Gemini JSON response to internal data structure
  Map<String, dynamic> _convertGeminiResponse(Map<String, dynamic> geminiData) {
    final result = <String, dynamic>{};
    
    // NEW SCHEMA: Extract from nested vehiculo structure
    final vehiculo = geminiData['vehiculo'] as Map<String, dynamic>? ?? {};
    result['matricula'] = vehiculo['matricula'];
    result['bastidor'] = vehiculo['bastidor'];
    result['marca'] = vehiculo['marca'];
    result['modelo'] = vehiculo['modelo'];
    result['tipoVehiculo'] = vehiculo['tipo_vehiculo'];
    result['mma'] = vehiculo['masa_maxima_autorizada_kg'];
    result['fechaMatriculacion'] = vehiculo['fecha_matriculacion'];
    result['servicio'] = vehiculo['servicio'];
    
    // FIXED: Extract nested titular_actual fields
    final titularActual = geminiData['titular_actual'] as Map<String, dynamic>? ?? {};
    result['titular'] = titularActual['nombre'];
    result['cif'] = titularActual['nif_cif'];
    
    // NEW SCHEMA: Extract from renting_arrendamiento
    final rentingData = geminiData['renting_arrendamiento'] as Map<String, dynamic>? ?? {};
    result['renting'] = rentingData['es_renting'];
    result['arrendatario'] = rentingData['arrendatario'];
    result['arrendador'] = rentingData['arrendador'];
    
    // FIXED: Extract nested seguro fields
    final seguroData = geminiData['seguro'] as Map<String, dynamic>? ?? {};
    result['asegurado'] = seguroData['compania'] != null;
    result['aseguradora'] = seguroData['compania'];
    
    // NEW SCHEMA: Extract from historial_arrendatarios
    final historialArrendatarios = rentingData['historial_arrendatarios'] as List?;
    if (historialArrendatarios != null && historialArrendatarios.isNotEmpty) {
      final latest = historialArrendatarios.first as Map<String, dynamic>;
      result['periodoArrendamientoInicio'] = latest['fecha_inicio'];
      result['periodoArrendamientoFin'] = latest['fecha_fin'];
    }
    
    // Parse matriculation date for filtering (from vehiculo)
    final matriculationDateStr = vehiculo['fecha_matriculacion'] as String?;
    DateTime? matriculationDate;
    if (matriculationDateStr != null) {
      try {
        matriculationDate = _parseDate(matriculationDateStr);
      } catch (e) {
        print('⚠️ Could not parse matriculation date: $matriculationDateStr');
      }
    }
    
    // Convert historial de titulares (new schema)
    final historialList = geminiData['historial_titulares'] as List?;
    result['historialTitulares'] = historialList?.map((entry) {
      final fechaInicioStr = entry['fecha_inicio'] as String?;
      final fechaFinStr = entry['fecha_fin'] as String?;
      return {
        'fechaInicio': fechaInicioStr != null ? _parseDate(fechaInicioStr) : null,
        'fechaFin': fechaFinStr != null ? _parseDate(fechaFinStr) : null,
        'tipo': entry['tipo'] as String?,
        'titular': entry['titular'] as String?,
      };
    }).toList() ?? [];
    
    // NEW SCHEMA: Extract from estado_administrativo.bajas
    final estadoAdmin = geminiData['estado_administrativo'] as Map<String, dynamic>? ?? {};
    final bajasList = estadoAdmin['bajas'] as List?;
    result['bajas'] = bajasList?.map((entry) {
      final inicioStr = entry['fecha_inicio'] as String?;
      final finStr = entry['fecha_fin'] as String?;
      return {
        'fechaInicio': inicioStr != null ? _parseDate(inicioStr) : null,
        'fechaFin': finStr != null ? _parseDate(finStr) : null,
      };
    }).toList() ?? [];
    
    // NEW SCHEMA: Extract from itv.historial_inspecciones
    // CRITICAL: Filter out matriculation date entries (not real ITVs)
    final itvData = geminiData['itv'] as Map<String, dynamic>? ?? {};
    final inspeccionesList = itvData['historial_inspecciones'] as List?;
    result['inspecciones'] = inspeccionesList?.map((entry) {
      // FIXED: Backend uses 'fecha', not 'fecha_itv'
      final fechaStr = entry['fecha'] as String?;
      final fecha = fechaStr != null ? _parseDate(fechaStr) : null;
      final km = entry['kilometros'] as int?;
      final resultado = entry['resultado'] as String?;
      final estacion = entry['estacion'] as String? ?? '';
      final fechaCaducidadStr = entry['fecha_limite'] as String?;
      
      if (fecha != null && km != null && resultado != null) {
        // FILTER: Skip if this is the matriculation date (not a real ITV)
        if (matriculationDate != null && 
            fecha.year == matriculationDate.year &&
            fecha.month == matriculationDate.month &&
            fecha.day == matriculationDate.day) {
          print('⚠️ Skipping matriculation date as ITV: ${fechaStr}');
          return null;
        }
        
        return InspeccionITV(
          fecha: fecha,
          km: km,
          resultado: resultado,
          estacion: estacion,
        );
      }
      return null;
    }).where((e) => e != null).cast<InspeccionITV>().toList() ?? [];
    
    // Sort inspecciones by date descending (newest first)
    final inspecciones = result['inspecciones'] as List<InspeccionITV>;
    inspecciones.sort((a, b) => b.fecha.compareTo(a.fecha));
    
    return result;
  }
  
  /// Apply exact 6-step TRA020 validation logic
  /// CRITICAL: ALWAYS calculate TRA020 fields (last 2 ITVs) regardless of client matching
  ITVRecord _apply6StepValidation(Map<String, dynamic> data) {
    String comentarios = '';
    bool elegible = false;
    
    final String matricula = data['matricula'] ?? '';
    final List<InspeccionITV> inspecciones = data['inspecciones'] ?? [];
    
    // FIRST: Always calculate TRA020 fields (Step 4) - these are factual data
    final resultado = _calculateTRA020Fields(data, inspecciones);
    final InspeccionITV? penultima = resultado['penultima'];
    final InspeccionITV? ultima = resultado['ultima'];
    final int? diasEntre = resultado['diasEntre'];
    final int? kmItv = resultado['kmItv'];
    final int? km1Anio = resultado['km1Anio'];
    
    // If we don't have 2 valid ITVs, mark as not eligible but still show the data we have
    if (penultima == null || ultima == null) {
      comentarios = resultado['comentarios'] ?? 'Sin dos lecturas ITV favorables crecientes → No susceptible de CAE';
      return _buildRecord(data, comentarios, false, penultima, ultima,
          diasEntre: diasEntre, kmItv: kmItv, km1Anio: km1Anio);
    }
    
    // THEN: Check client eligibility (Steps 1-3, 6)
    // 
    // ⚠️ NOTE: CLIENT RELATIONSHIP VALIDATION COMMENTED OUT FOR CALCULATOR MODE
    // 
    // This app is a CAE CALCULATOR/ESTIMATOR tool, not an official CAE submission system.
    // Transport companies use this to estimate their potential CAE value BEFORE hiring
    // a "sujeto delegado" (accredited CAE consultant) to submit official requests.
    // 
    // The client validation logic below was designed for a B2B consulting model where
    // the app acts as a "sujeto delegado" and can only process vehicles for registered
    // clients. However, for a calculator tool, we should allow ANY vehicle to be analyzed
    // as long as it meets the technical requirements (2+ valid ITV inspections).
    // 
    // REGULATORY CONTEXT (Real Decreto 36/2023):
    // - Article 8.1: Only "sujetos obligados" or "sujetos delegados" can SUBMIT CAE requests
    // - This restriction applies to OFFICIAL CAE REQUEST SUBMISSION, not calculations
    // - Calculator tools can estimate CAE value without being a sujeto delegado
    // 
    // TO RE-ENABLE CLIENT VALIDATION (for B2B consulting model):
    // 1. Uncomment the code block below
    // 2. Populate clients list in dashboard_screen.dart:380
    // 3. Get official "sujeto delegado" accreditation from Spanish authorities
    // 4. Sign "Convenio CAE" agreements with transport company clients
    // 
    // DISABLED CODE - START
    /*
    // STEP 1: Titularity check
    final String? titular = data['titular'];
    final String? cif = data['cif'];
    bool isClientOwner = _isClientMatch(titular, cif);
    
    if (isClientOwner) {
      // Client is direct owner - check for eligibility
      return _checkEligibilityAndBuildRecord(data, comentarios, penultima, ultima, diasEntre, kmItv, km1Anio);
    }
    
    // STEP 2: Renting / Historial de Titulares
    final dynamic rentingValue = data['renting'];
    final bool isRenting = rentingValue == true || rentingValue == 'true' || rentingValue?.toString().toLowerCase() == 'sí';
    
    if (isRenting) {
      // Check arrendatario
      final String? arrendatario = data['arrendatario'];
      final String? periodoInicio = data['periodoArrendamientoInicio'];
      final String? periodoFin = data['periodoArrendamientoFin'];
      
      if (arrendatario != null && _isClientMatch(arrendatario, null)) {
        // Check if rental >= 14 months (426 days)
        final int? rentalDays = _extractRentalDurationDays(periodoInicio, periodoFin);
        
        if (rentalDays != null && rentalDays >= 426) {
          // Valid rental >= 14 months
          return _checkEligibilityAndBuildRecord(data, comentarios, penultima, ultima, diasEntre, kmItv, km1Anio);
        } else {
          comentarios = 'Alquiler <14 meses o sin relación con cliente → No susceptible de CAE';
          return _buildRecord(data, comentarios, false, penultima, ultima,
              diasEntre: diasEntre, kmItv: kmItv, km1Anio: km1Anio);
        }
      } else {
        comentarios = 'Alquiler sin relación con cliente → No susceptible de CAE';
        return _buildRecord(data, comentarios, false, penultima, ultima,
            diasEntre: diasEntre, kmItv: kmItv, km1Anio: km1Anio);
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
            return _checkEligibilityAndBuildRecord(data, comentarios, penultima, ultima, diasEntre, kmItv, km1Anio);
          } else {
            comentarios = 'Titularidad cliente <14 meses → No susceptible de CAE';
            return _buildRecord(data, comentarios, false, penultima, ultima,
                diasEntre: diasEntre, kmItv: kmItv, km1Anio: km1Anio);
          }
        } else {
          comentarios = 'Sin relación con cliente → No susceptible de CAE';
          return _buildRecord(data, comentarios, false, penultima, ultima,
              diasEntre: diasEntre, kmItv: kmItv, km1Anio: km1Anio);
        }
      } else {
        comentarios = 'Sin relación con cliente → No susceptible de CAE';
        return _buildRecord(data, comentarios, false, penultima, ultima,
            diasEntre: diasEntre, kmItv: kmItv, km1Anio: km1Anio);
      }
    }
    */
    // DISABLED CODE - END
    
    // CALCULATOR MODE: Skip client validation, proceed directly to eligibility checks
    // If vehicle has valid ITV data (2+ inspections), calculate CAE
    return _checkEligibilityAndBuildRecord(data, comentarios, penultima, ultima, diasEntre, kmItv, km1Anio);
  }
  
  /// Calculate TRA020 fields from ITV inspections (Step 4)
  /// Get industry standard annual kilometers by vehicle type
  int _getStandardAnnualKm(String? tipo) {
    if (tipo == null) return 30000; // Conservative default
    
    final tipoLower = tipo.toLowerCase();
    
    // Commercial vehicles - higher annual usage
    if (tipoLower.contains('furgoneta')) return 35000;
    if (tipoLower.contains('camión') || tipoLower.contains('camion')) return 50000;
    if (tipoLower.contains('tractora')) return 80000;
    if (tipoLower.contains('rigido') || tipoLower.contains('rígido')) return 60000;
    
    // Buses - high usage
    if (tipoLower.contains('autobús') || tipoLower.contains('autobus')) return 45000;
    
    // Passenger vehicles - moderate usage
    if (tipoLower.contains('turismo')) return 20000;
    if (tipoLower.contains('taxi')) return 40000;
    if (tipoLower.contains('vtc')) return 45000;
    
    // Default: moderate commercial usage
    return 30000;
  }
  
  /// Returns: penultima, ultima, diasEntre, kmItv, km1Anio
  Map<String, dynamic> _calculateTRA020Fields(Map<String, dynamic> data, List<InspeccionITV> inspecciones) {
    // Sort inspections by date (oldest first) for chronological processing
    final sortedInspecciones = List<InspeccionITV>.from(inspecciones)
      ..sort((a, b) => a.fecha.compareTo(b.fecha));
    
    print('🔍 DEBUG: Total inspections: ${inspecciones.length}');
    print('🔍 DEBUG: Sorted inspections: ${sortedInspecciones.length}');
    
    final List<InspeccionITV> validInspections = [];
    
    int? lastKm;
    for (final insp in sortedInspecciones) {
      print('🔍 DEBUG: Checking inspection - Fecha: ${DateFormat('dd/MM/yyyy').format(insp.fecha)}, km: ${insp.km}, resultado: "${insp.resultado}"');
      
      // Skip DESFAVORABLE or NEGATIVA
      if (insp.resultado == 'DESFAVORABLE' || insp.resultado == 'NEGATIVA') {
        print('   ❌ Skipped: resultado is ${insp.resultado}');
        continue;
      }
      
      // Skip if km is lower than previous (rollback)
      if (lastKm != null && insp.km < lastKm) {
        print('   ❌ Skipped: km rollback (${insp.km} < $lastKm)');
        continue;
      }
      
      print('   ✅ Added to valid inspections');
      validInspections.add(insp);
      lastKm = insp.km;
    }
    
    print('🔍 DEBUG: Valid inspections found: ${validInspections.length}');
    
    // CUSTOMER-FACING FALLBACK: Use intelligent estimation for single inspection
    if (validInspections.length < 2) {
      print('⚠️ DEBUG: Only ${validInspections.length} inspection(s) - using intelligent estimation');
      
      if (validInspections.length == 1) {
        // Use vehicle registration date + current inspection to estimate annual km
        final ultima = validInspections[0];
        final fechaMatriculacion = data['fecha_matriculacion'] as DateTime?;
        
        if (fechaMatriculacion != null && ultima.km > 0) {
          // Calculate days since registration
          final daysSinceRegistration = ultima.fecha.difference(fechaMatriculacion).inDays;
          
          if (daysSinceRegistration > 0) {
            // Estimate annual km based on total km / years since registration
            final km1Anio = ((ultima.km / daysSinceRegistration) * 365).round();
            
            print('✅ DEBUG: Estimated km1Anio using registration date: $km1Anio km/year');
            print('   Total km: ${ultima.km}, Days since registration: $daysSinceRegistration');
            
            return {
              'penultima': null,
              'ultima': ultima,
              'diasEntre': daysSinceRegistration,
              'kmItv': ultima.km,
              'km1Anio': km1Anio,
              'comentarios': 'Estimación basada en fecha de matriculación',
            };
          }
        }
        
        // Fallback: Use industry standard annual km for vehicle type
        final tipoVehiculo = data['tipo'] as String?;
        final standardKm = _getStandardAnnualKm(tipoVehiculo);
        
        print('⚠️ DEBUG: Using industry standard annual km: $standardKm for tipo: $tipoVehiculo');
        
        return {
          'penultima': null,
          'ultima': ultima,
          'diasEntre': 365,
          'kmItv': standardKm,
          'km1Anio': standardKm,
          'comentarios': 'Estimación basada en uso estándar del sector',
        };
      }
      
      // No inspections at all - return null
      print('❌ DEBUG: No valid inspections found');
      return {
        'penultima': null,
        'ultima': null,
        'diasEntre': null,
        'kmItv': null,
        'km1Anio': null,
        'comentarios': 'Sin lecturas ITV',
      };
    }
    
    print('✅ DEBUG: Using last 2 valid inspections for TRA020');
    
    // Take last two valid inspections (now in chronological order, so take from end)
    final penultima = validInspections[validInspections.length - 2];
    final ultima = validInspections[validInspections.length - 1];
    
    // Calculate TRA020 fields
    final diasEntre = ultima.fecha.difference(penultima.fecha).inDays;
    final kmItv = ultima.km - penultima.km;
    final km1Anio = (kmItv / diasEntre * 365).round();
    
    print('✅ DEBUG: TRA020 calculated - Días: $diasEntre, km ITV: $kmItv, km 1 año: $km1Anio');
    
    return {
      'penultima': penultima,
      'ultima': ultima,
      'diasEntre': diasEntre,
      'kmItv': kmItv,
      'km1Anio': km1Anio,
    };
  }
  
  /// Check additional eligibility criteria and build final record (Steps 3, 6)
  ITVRecord _checkEligibilityAndBuildRecord(
    Map<String, dynamic> data,
    String comentarios,
    InspeccionITV penultima,
    InspeccionITV ultima,
    int? diasEntre,
    int? kmItv,
    int? km1Anio,
  ) {
    bool elegible = true;
    final DateTime cutoffDate = DateTime(2023, 1, 1);
    
    // STEP 3: Check for bajas after 01/01/2023
    final List<Map<String, dynamic>> bajas = data['bajas'] ?? [];
    for (final baja in bajas) {
      final DateTime? desde = baja['desde'];
      if (desde != null && desde.isAfter(cutoffDate)) {
        final String desdeStr = DateFormat('dd/MM/yyyy').format(desde);
        final String hastaStr = baja['hasta'] != null ? DateFormat('dd/MM/yyyy').format(baja['hasta']) : 'actualidad';
        comentarios += (comentarios.isEmpty ? '' : ' | ') + 'Vehículo de baja del $desdeStr hasta el $hastaStr';
      }
    }
    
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
    final String? periodoInicio = data['periodoArrendamientoInicio'];
    if (periodoInicio != null) {
      final DateTime? rentingStart = _extractRentalStartDate(periodoInicio, null);
      if (rentingStart != null && rentingStart.isAfter(cutoffDate)) {
        final String fechaStr = DateFormat('dd/MM/yyyy').format(rentingStart);
        comentarios += (comentarios.isEmpty ? '' : ' | ') + 'Arrendatario desde $fechaStr (post-2023) → ahorros parciales';
      }
    }
    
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
  
  /// Continue to Step 4 after passing Steps 1-3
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
    // Convert renting boolean to string for display
    final rentingValue = data['renting'];
    String? rentingStr;
    if (rentingValue is bool) {
      rentingStr = rentingValue ? 'Sí' : 'No';
    } else if (rentingValue != null) {
      rentingStr = rentingValue.toString();
    }
    
    // Combine rental period dates for display
    final periodoInicio = data['periodoArrendamientoInicio'];
    final periodoFin = data['periodoArrendamientoFin'];
    String? periodoStr;
    if (periodoInicio != null && periodoFin != null) {
      periodoStr = 'Desde $periodoInicio hasta $periodoFin';
    } else if (periodoInicio != null) {
      periodoStr = 'Desde $periodoInicio';
    } else if (periodoFin != null) {
      periodoStr = 'Hasta $periodoFin';
    }
    
    // Parse fechaMatriculacion if available
    DateTime? fechaMatriculacion;
    final fechaMatStr = data['fechaMatriculacion'] as String?;
    if (fechaMatStr != null) {
      fechaMatriculacion = _parseDate(fechaMatStr);
    }
    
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
      servicio: data['servicio'],
      fechaMatriculacion: fechaMatriculacion,
      renting: rentingStr,
      arrendatario: data['arrendatario'],
      periodoArrendamiento: periodoStr,
      historialTitulares: data['historialTitulares'] ?? [],
      bajas: data['bajas'] ?? [],
      inspecciones: data['inspecciones'] ?? [],
      extractedData: data['__extracted_data__'],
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
  int? _extractRentalDurationDays(String? periodoInicio, String? periodoFin) {
    // New schema: separate inicio and fin dates
    if (periodoInicio != null && periodoFin != null) {
      final desde = _parseDate(periodoInicio);
      final hasta = _parseDate(periodoFin);
      
      if (desde != null && hasta != null) {
        return hasta.difference(desde).inDays;
      }
    }
    
    // Fallback: old format support for single string with range
    final periodo = periodoInicio ?? periodoFin;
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
  DateTime? _extractRentalStartDate(String? periodoInicio, String? periodo) {
    // New schema: direct date
    if (periodoInicio != null) {
      return _parseDate(periodoInicio);
    }
    
    // Fallback: old format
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

/// Integrated CAE Calculator for all TRA measures
class CAECalculator {
  /// Calculate all applicable CAE measures for a vehicle record
  static Map<String, Map<String, dynamic>> calculateAll(ITVRecord record) {
    final results = <String, Map<String, dynamic>>{};

    // 1. TRA050 – Renovación (always calculate if >1 year old)
    final tra050 = _calcTRA050(record);
    if (tra050['eligible'] == true) {
      results['TRA050'] = tra050;
    }

    // 2. TRA020 – Telemática + Eco-conducción
    if (record.elegible == true && record.km1Anio != null && record.km1Anio! > 10000) {
      final kmYear = record.km1Anio!;
      final saving = kmYear * 0.075 * 10.5 / 1000; // 7.5% fuel saving
      results['TRA020'] = {
        'ficha': 'TRA020 - Telemática + Eco-conducción',
        'cae_anual': saving.round(),
        'eur_anual_min': (saving * 58).round(),
        'eur_anual_max': (saving * 72).round(),
        'notas': 'Ahorro anual del 7.5% en consumo de combustible',
      };
    }

    // 3. TRA010 – Neumáticos alta eficiencia (diesel only)
    final tipoLower = record.tipoVehiculo?.toLowerCase() ?? '';
    if (tipoLower.contains('diesel') || tipoLower.contains('camión') || 
        tipoLower.contains('autobús') || tipoLower.contains('furgoneta')) {
      final kmYear = record.km1Anio ?? 30000;
      final saving = kmYear * 0.045 * 10.5 / 1000; // 4.5% rolling resistance reduction
      results['TRA010'] = {
        'ficha': 'TRA010 - Neumáticos alta eficiencia',
        'cae_anual': saving.round(),
        'eur_anual_min': (saving * 58).round(),
        'eur_anual_max': (saving * 72).round(),
        'notas': 'Ahorro anual del 4.5% por menor resistencia a la rodadura',
      };
    }

    return results;
  }

  /// Calculate TRA050 (Electric vehicle renovation)
  /// Formula: Annual CAE = (CVA - CVN) × L / 100
  /// Total CAE = Annual CAE × lifetime × additionality × permanence
  static Map<String, dynamic> _calcTRA050(ITVRecord record) {
    // BOE-A-2024-23732 Anexo III - Standard km/year by vehicle type
    final standardKm = {
      'autobús': 46607,
      'camión': 53508,
      'tractora': 110000,
      'furgoneta': 15815,
      'turismo': 13073,
    };

    // Lifetime by vehicle type (years)
    final lifetimes = {
      'autobús': 12,
      'camión': 7,
      'tractora': 7,
      'furgoneta': 6,
      'turismo': 8,
    };

    // CVA (diesel consumption L/100km) by vehicle type
    final cvaValues = {
      'autobús': 22.54,
      'camión': 25.59,
      'tractora': 32.0,
      'furgoneta': 6.515,
      'turismo': 5.5,
    };

    // CVN (electric consumption kWh/100km) by vehicle type
    final cvnValues = {
      'autobús': 116.0,
      'camión': 150.0,
      'tractora': 180.0,
      'furgoneta': 20.84,
      'turismo': 18.0,
    };

    // Detect vehicle category
    final tipoLower = record.tipoVehiculo?.toLowerCase() ?? 'turismo';
    int kmYear = 13073;
    int lifetime = 8;
    double cva = 5.5;
    double cvn = 18.0;

    if (tipoLower.contains('autobús') || tipoLower.contains('autobus')) {
      kmYear = 46607;
      lifetime = 12;
      cva = 22.54;
      cvn = 116.0;
    } else if (tipoLower.contains('tractora')) {
      kmYear = 110000;
      lifetime = 7;
      cva = 32.0;
      cvn = 180.0;
    } else if (tipoLower.contains('camión') || tipoLower.contains('camion')) {
      kmYear = 53508;
      lifetime = 7;
      cva = 25.59;
      cvn = 150.0;
    } else if (tipoLower.contains('furgoneta')) {
      kmYear = 15815;
      lifetime = 6;
      cva = 6.515;
      cvn = 20.84;
    }

    // Check if vehicle is >1 year old
    final eligible = record.fechaMatriculacion != null &&
        DateTime.now().difference(record.fechaMatriculacion!).inDays > 365;

    if (!eligible) {
      return {
        'eligible': false,
        'note': 'Vehículo demasiado nuevo (<1 año)',
      };
    }

    // BOE-A-2024-23732 Formula:
    // Annual Energy Saved (kWh) = (CVA × f - CVN) × L / 100
    // Annual CAE = Energy Saved / 30  (1 CAE = ~30 kWh per BOE methodology)
    // where f = 10 kWh/L (diesel energy conversion factor)
    const f = 10.0; // kWh/L
    const kWhPerCAE = 30.0; // 1 CAE represents ~30 kWh saved
    const additionality = 0.95; // 95% additionality factor
    const permanence = 1.1; // 10% permanence bonus

    // Calculate annual energy savings (kWh/year)
    final annualEnergySaved = ((cva * f) - cvn) * kmYear / 100.0;
    
    // Convert to CAE units (1 CAE = 30 kWh)
    final annualCAE = annualEnergySaved / kWhPerCAE;
    
    // Total lifetime CAE with factors
    final totalCAE = annualCAE * lifetime * additionality * permanence;

    return {
      'eligible': true,
      'ficha': 'TRA050 - Renovación con vehículo eléctrico puro',
      'standard_km_year': kmYear,
      'lifetime': lifetime,
      'cae_anual': annualCAE.round(),
      'cae_total': totalCAE.round(),
      'eur_anual_min': (annualCAE * 58).round(),
      'eur_anual_max': (annualCAE * 72).round(),
      'eur_min': (totalCAE * 58).round(),
      'eur_max': (totalCAE * 72).round(),
      'notas': 'Km estándar: $kmYear km/año | Vida útil: $lifetime años | CVA: $cva L/100km | CVN: $cvn kWh/100km',
    };
  }
}
