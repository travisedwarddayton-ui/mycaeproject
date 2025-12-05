import '../models/itv_record.dart';
import 'itv_processor_service.dart';

/// Helper class to calculate CAE for ITVRecords
class CaeCalculatorHelper {
  /// Calculate CAE values for an ITVRecord using integrated calculator
  static Map<String, dynamic> calculateForRecord(ITVRecord record) {
    try {
      // Use the integrated CAE calculator
      final results = CAECalculator.calculateAll(record);
      
      if (results.isEmpty) {
        return {
          'eligible': false,
          'error': 'No hay medidas CAE aplicables para este vehículo',
        };
      }
      
      return {
        'eligible': true,
        'measures': results,
        'total_measures': results.length,
      };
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
    
    final measures = cae['measures'] as Map<String, Map<String, dynamic>>?;
    if (measures == null || measures.isEmpty) {
      return 'No hay medidas CAE aplicables';
    }
    
    final buffer = StringBuffer();
    
    // TRA050 - Renovación eléctrica
    if (measures.containsKey('TRA050')) {
      final tra050 = measures['TRA050']!;
      buffer.writeln('🔋 TRA050 - Renovación Eléctrica:');
      buffer.writeln('   CAE Anual: ${_formatNumber(tra050['cae_anual'])} CAEs/año');
      buffer.writeln('   Valor Anual: €${_formatNumber(tra050['eur_anual_min'])} - €${_formatNumber(tra050['eur_anual_max'])}');
      buffer.writeln('   ${tra050['notas']}');
      buffer.writeln();
    }
    
    // TRA020 - Telemática + Eco-conducción
    if (measures.containsKey('TRA020')) {
      final tra020 = measures['TRA020']!;
      buffer.writeln('📡 TRA020 - Telemática + Eco-conducción:');
      buffer.writeln('   CAE Anual: ${_formatNumber(tra020['cae_anual'])} CAEs/año');
      buffer.writeln('   Valor Anual: €${_formatNumber(tra020['eur_anual_min'])} - €${_formatNumber(tra020['eur_anual_max'])}');
      buffer.writeln('   ${tra020['notas']}');
      buffer.writeln();
    }
    
    // TRA010 - Neumáticos
    if (measures.containsKey('TRA010')) {
      final tra010 = measures['TRA010']!;
      buffer.writeln('🛞 TRA010 - Neumáticos alta eficiencia:');
      buffer.writeln('   CAE Anual: ${_formatNumber(tra010['cae_anual'])} CAEs/año');
      buffer.writeln('   Valor Anual: €${_formatNumber(tra010['eur_anual_min'])} - €${_formatNumber(tra010['eur_anual_max'])}');
      buffer.writeln('   ${tra010['notas']}');
    }
    
    return buffer.toString().trim();
  }
  
  /// Get short formatted value for table display
  static String getTableValue(ITVRecord record) {
    final cae = calculateForRecord(record);
    
    if (cae['eligible'] == false) {
      return 'N/A';
    }
    
    final measures = cae['measures'] as Map<String, Map<String, dynamic>>?;
    if (measures == null || measures.isEmpty) {
      return 'N/A';
    }
    
    // Prefer TRA050 for display
    if (measures.containsKey('TRA050')) {
      final tra050 = measures['TRA050']!;
      final caeAnual = tra050['cae_anual'];
      final euroMin = tra050['eur_anual_min'];
      final euroMax = tra050['eur_anual_max'];
      return '${_formatNumber(caeAnual)} CAEs/año\n(€${_formatNumber(euroMin)}-${_formatNumber(euroMax)})';
    }
    
    // Otherwise show annual from TRA020 or TRA010
    if (measures.containsKey('TRA020')) {
      final tra020 = measures['TRA020']!;
      return '${_formatNumber(tra020['cae_anual'])} CAEs/año';
    }
    
    if (measures.containsKey('TRA010')) {
      final tra010 = measures['TRA010']!;
      return '${_formatNumber(tra010['cae_anual'])} CAEs/año';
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
