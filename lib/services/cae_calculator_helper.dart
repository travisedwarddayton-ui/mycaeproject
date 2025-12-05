import '../models/itv_record.dart';
import 'cae_calculator.dart';

/// Helper class to calculate CAE for ITVRecords
class CaeCalculatorHelper {
  /// Calculate CAE values for an ITVRecord
  static Map<String, dynamic> calculateForRecord(ITVRecord record) {
    // Check if we have the required data
    if (record.tipoVehiculo == null || record.km1Anio == null) {
      return {
        'eligible': false,
        'error': 'Datos insuficientes (tipo vehículo o km/año faltantes)',
      };
    }
    
    try {
      // Use the CAE calculator
      final result = CaeCalculator.calculateFromDgt(
        tipoVehiculo: record.tipoVehiculo!,
        servicio: record.servicio,
        masaMaxima: record.mma,
        annualKmActual: record.km1Anio!.toDouble(),
      );
      
      return result;
    } catch (e) {
      return {
        'eligible': false,
        'error': 'Error en cálculo CAE: $e',
      };
    }
  }
  
  /// Get formatted CAE summary for display
  static String getFormattedSummary(ITVRecord record) {
    final cae = calculateForRecord(record);
    
    if (cae['eligible'] == false) {
      return cae['error'] ?? 'No elegible';
    }
    
    final renovacion = cae['renovacion_electrica'];
    final mejoras = cae['solo_mejoras'];
    
    final buffer = StringBuffer();
    
    // Renovación eléctrica (TRA050)
    if (renovacion != null && renovacion['elegible'] == true) {
      buffer.writeln('🔋 Renovación Eléctrica:');
      buffer.writeln('   CAE Total: ${_formatNumber(renovacion['cae_total'])} CAEs');
      buffer.writeln('   Valor: €${_formatNumber(renovacion['euros_min'])} - €${_formatNumber(renovacion['euros_max'])}');
      buffer.writeln('   ${renovacion['ficha']}');
      buffer.writeln();
    }
    
    // Solo mejoras (TRA010 + TRA020)
    if (mejoras != null) {
      buffer.writeln('⚙️ Solo Mejoras (sin achatarrar):');
      buffer.writeln('   CAE Anual: ${_formatNumber(mejoras['cae_anual'])} CAEs/año');
      buffer.writeln('   Valor Anual: €${_formatNumber(mejoras['euros_anual_min'])} - €${_formatNumber(mejoras['euros_anual_max'])}');
      buffer.writeln('   ${mejoras['ficha']}');
    }
    
    return buffer.toString().trim();
  }
  
  /// Get short formatted value for table display
  static String getTableValue(ITVRecord record) {
    final cae = calculateForRecord(record);
    
    if (cae['eligible'] == false) {
      return 'N/A';
    }
    
    final renovacion = cae['renovacion_electrica'];
    if (renovacion != null && renovacion['elegible'] == true) {
      final caeTotal = renovacion['cae_total'];
      final euroMin = renovacion['euros_min'];
      final euroMax = renovacion['euros_max'];
      return '${_formatNumber(caeTotal)} CAEs\n(€${_formatNumber(euroMin)}-${_formatNumber(euroMax)})';
    }
    
    return 'N/A';
  }
  
  static String _formatNumber(dynamic value) {
    if (value == null) return '0';
    if (value is int) return value.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), 
      (Match m) => '${m[1]},'
    );
    if (value is double) return value.round().toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), 
      (Match m) => '${m[1]},'
    );
    return value.toString();
  }
}
