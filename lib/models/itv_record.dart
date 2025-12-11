import '../services/itv_processor_service.dart';

/// ITVRecord - Exact model matching TRA020 Excel table columns
class ITVRecord {
  // Column 1: Matrícula
  final String matricula;
  
  // Column 2: Fecha penúltima
  final DateTime? fechaPenultima;
  
  // Column 3: Lectura km penúltima
  final int? kmPenultima;
  
  // Column 4: Fecha última
  final DateTime? fechaUltima;
  
  // Column 5: Lectura km última
  final int? kmUltima;
  
  // Column 6: Días entre
  final int? diasEntre;
  
  // Column 7: km ITV
  final int? kmItv;
  
  // Column 8: km 1 año
  final int? km1Anio;
  
  // Column 9: km int (international - user editable)
  int kmInt;
  
  // Column 10: km nac (calculated: km1Anio - kmInt)
  int get kmNac => (km1Anio ?? 0) - kmInt;
  
  // Column 11: Comentarios
  final String comentarios;
  
  // Column 12: Estado (Elegible/No elegible)
  final bool elegible;
  
  // Additional extracted data
  final String? bastidor;
  final String? titular;
  final String? cif;
  final String? marca;
  final String? modelo;
  final String? tipoVehiculo;
  final int? mma;
  final String? servicio;
  final DateTime? fechaMatriculacion;
  final String? renting;
  final String? arrendatario;
  final String? periodoArrendamiento;
  final List<Map<String, dynamic>> historialTitulares;
  final List<Map<String, dynamic>> bajas;
  final List<InspeccionITV> inspecciones;
  
  // CAE calculation fields
  Map<String, dynamic>? _caeCalculation;
  
  // Store the full Gemini extracted data (for database storage)
  final Map<String, dynamic>? extractedData;
  
  // Calculate CAE values based on vehicle data
  Map<String, dynamic> get caeCalculation {
    if (_caeCalculation != null) return _caeCalculation!;
    
    // Only calculate if we have the required data
    if (tipoVehiculo == null || km1Anio == null) {
      return {
        'eligible': false,
        'error': 'Datos insuficientes para cálculo CAE',
      };
    }
    
    try {
      // Import calculator dynamically to avoid circular dependencies
      final calculator = _calculateCae();
      _caeCalculation = calculator;
      return calculator;
    } catch (e) {
      return {
        'eligible': false,
        'error': 'Error en cálculo CAE: $e',
      };
    }
  }
  
  Map<String, dynamic> _calculateCae() {
    // Use the integrated CAECalculator class
    final results = CAECalculator.calculateAll(this);
    
    // Return formatted results - FIXED: Changed 'results' to 'measures' for consistency
    return {
      'categoria': tipoVehiculo ?? 'Desconocido',
      'km_anual': km1Anio ?? 0,
      'eligible': results.isNotEmpty,
      'measures': results,  // Changed from 'results' to 'measures'
    };
  }
  
  ITVRecord({
    required this.matricula,
    this.fechaPenultima,
    this.kmPenultima,
    this.fechaUltima,
    this.kmUltima,
    this.diasEntre,
    this.kmItv,
    this.km1Anio,
    this.kmInt = 0,
    this.comentarios = '',
    this.elegible = false,
    this.bastidor,
    this.titular,
    this.cif,
    this.marca,
    this.modelo,
    this.tipoVehiculo,
    this.mma,
    this.servicio,
    this.fechaMatriculacion,
    this.renting,
    this.arrendatario,
    this.periodoArrendamiento,
    this.historialTitulares = const [],
    this.bajas = const [],
    this.inspecciones = const [],
    this.extractedData,
  });
  
  ITVRecord copyWith({
    String? matricula,
    DateTime? fechaPenultima,
    int? kmPenultima,
    DateTime? fechaUltima,
    int? kmUltima,
    int? diasEntre,
    int? kmItv,
    int? km1Anio,
    int? kmInt,
    String? comentarios,
    bool? elegible,
    String? bastidor,
    String? titular,
    String? cif,
    String? marca,
    String? modelo,
    String? tipoVehiculo,
    int? mma,
    String? servicio,
    DateTime? fechaMatriculacion,
    String? renting,
    String? arrendatario,
    String? periodoArrendamiento,
    List<Map<String, dynamic>>? historialTitulares,
    List<Map<String, dynamic>>? bajas,
    List<InspeccionITV>? inspecciones,
  }) {
    return ITVRecord(
      matricula: matricula ?? this.matricula,
      fechaPenultima: fechaPenultima ?? this.fechaPenultima,
      kmPenultima: kmPenultima ?? this.kmPenultima,
      fechaUltima: fechaUltima ?? this.fechaUltima,
      kmUltima: kmUltima ?? this.kmUltima,
      diasEntre: diasEntre ?? this.diasEntre,
      kmItv: kmItv ?? this.kmItv,
      km1Anio: km1Anio ?? this.km1Anio,
      kmInt: kmInt ?? this.kmInt,
      comentarios: comentarios ?? this.comentarios,
      elegible: elegible ?? this.elegible,
      bastidor: bastidor ?? this.bastidor,
      titular: titular ?? this.titular,
      cif: cif ?? this.cif,
      marca: marca ?? this.marca,
      modelo: modelo ?? this.modelo,
      tipoVehiculo: tipoVehiculo ?? this.tipoVehiculo,
      mma: mma ?? this.mma,
      servicio: servicio ?? this.servicio,
      fechaMatriculacion: fechaMatriculacion ?? this.fechaMatriculacion,
      renting: renting ?? this.renting,
      arrendatario: arrendatario ?? this.arrendatario,
      periodoArrendamiento: periodoArrendamiento ?? this.periodoArrendamiento,
      historialTitulares: historialTitulares ?? this.historialTitulares,
      bajas: bajas ?? this.bajas,
      inspecciones: inspecciones ?? this.inspecciones,
    );
  }
}

/// Single ITV inspection record
class InspeccionITV {
  final DateTime fecha;
  final int km;
  final String resultado; // FAVORABLE, DESFAVORABLE, NEGATIVA
  final String estacion;
  
  InspeccionITV({
    required this.fecha,
    required this.km,
    required this.resultado,
    required this.estacion,
  });
}

/// Client information for matching
class ClientInfo {
  final String name;
  final String cif;
  final List<String> aliases;
  
  ClientInfo({
    required this.name,
    required this.cif,
    required this.aliases,
  });
  
  factory ClientInfo.fromJson(Map<String, dynamic> json) {
    return ClientInfo(
      name: json['name'] as String,
      cif: json['cif'] as String,
      aliases: (json['aliases'] as List<dynamic>?)
          ?.map((e) => e.toString())
          .toList() ?? [],
    );
  }
}
