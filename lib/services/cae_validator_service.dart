import '../models/itv_data.dart';
import '../models/cae_result.dart';

/// Service for validating CAE eligibility according to 2025-2026 regulations
class CAEValidatorService {
  /// CAE value estimates for 2025 (in euros)
  static const double caeValorBase = 220.0; // Average value
  static const double caeValorPesado = 280.0; // For vehicles > 12,000 kg
  static const double caeValorMedio = 180.0; // For vehicles 3,501-7,500 kg
  
  /// Payout percentage to carrier (90%)
  static const double porcentajePago = 0.90;
  
  /// Maximum age of ITV inspection in days (13 months = ~395 days)
  static const int maxDiasITV = 395;

  /// Validate if a vehicle is eligible for CAE generation
  CAEResult validateEligibility(ITVData itvData) {
    // RULE 1: Check if resultado is FAVORABLE
    if (itvData.resultado != 'FAVORABLE') {
      return _createIneligibleResult(
        itvData,
        'ITV con resultado ${itvData.resultado} (se requiere FAVORABLE)',
      );
    }

    // RULE 2: Check inspection date is within last 13 months
    if (itvData.fechaInspeccion != null) {
      final daysSinceInspection = DateTime.now().difference(itvData.fechaInspeccion!).inDays;
      if (daysSinceInspection > maxDiasITV) {
        return _createIneligibleResult(
          itvData,
          'ITV con más de 13 meses de antigüedad (${(daysSinceInspection / 30).round()} meses)',
        );
      }
    } else {
      // If no inspection date, can't validate this rule - assume OK but warn
      // In production, you might want to reject this
    }

    // RULE 3: Check MMA requirements
    if (itvData.mma > 3500) {
      // Heavy vehicle: eligible if MMA > 3,500 kg
      return _createEligibleResult(itvData);
    } else {
      // Light vehicle (≤ 3,500 kg): only eligible if special service
      if (itvData.esServicioPublico) {
        // Taxi, VTC, ambulance, school bus, etc.
        return _createEligibleResult(itvData);
      } else {
        return _createIneligibleResult(
          itvData,
          'MMA ≤ 3.500 kg y no es taxi/VTC ni servicio público',
        );
      }
    }
  }

  /// Validate multiple vehicles and check for duplicates
  List<CAEResult> validateBatch(List<ITVData> vehicles) {
    final results = <CAEResult>[];
    final seenMatriculas = <String, int>{};
    
    for (final vehicle in vehicles) {
      final result = validateEligibility(vehicle);
      
      // Check for duplicate matricula in same batch (same calendar year assumption)
      if (result.esElegible && seenMatriculas.containsKey(vehicle.matricula)) {
        // Mark as duplicate
        final duplicateResult = CAEResult(
          itvData: vehicle,
          esElegible: false,
          razonNoElegible: 'CAE duplicado: ya existe un certificado para esta matrícula en el año actual',
          valorCAEEstimado: 0.0,
          pagoTransportista: 0.0,
        );
        results.add(duplicateResult);
      } else {
        results.add(result);
        if (result.esElegible) {
          seenMatriculas[vehicle.matricula] = results.length - 1;
        }
      }
    }
    
    return results;
  }

  /// Calculate total estimated CAE value for a fleet
  double calculateTotalCAE(List<CAEResult> results) {
    return results
        .where((r) => r.esElegible)
        .fold(0.0, (sum, r) => sum + r.valorCAEEstimado);
  }

  /// Calculate total payout to carrier
  double calculateTotalPayout(List<CAEResult> results) {
    return results
        .where((r) => r.esElegible)
        .fold(0.0, (sum, r) => sum + r.pagoTransportista);
  }

  /// Count eligible vehicles
  int countEligible(List<CAEResult> results) {
    return results.where((r) => r.esElegible).length;
  }

  /// Create eligible result with calculated values
  CAEResult _createEligibleResult(ITVData itvData) {
    final valorCAE = _calculateCAEValue(itvData.mma);
    return CAEResult(
      itvData: itvData,
      esElegible: true,
      razonNoElegible: '',
      valorCAEEstimado: valorCAE,
      pagoTransportista: valorCAE * porcentajePago,
    );
  }

  /// Create ineligible result
  CAEResult _createIneligibleResult(ITVData itvData, String razon) {
    return CAEResult(
      itvData: itvData,
      esElegible: false,
      razonNoElegible: razon,
      valorCAEEstimado: 0.0,
      pagoTransportista: 0.0,
    );
  }

  /// Calculate CAE value based on MMA
  double _calculateCAEValue(int mma) {
    if (mma > 12000) {
      return caeValorPesado; // €280 for heavy vehicles
    } else if (mma >= 3501 && mma <= 7500) {
      return caeValorMedio; // €180 for medium vehicles
    } else {
      return caeValorBase; // €220 base value (for taxis, etc.)
    }
  }

  /// Get explanation text for CAE eligibility rules
  static String getEligibilityRulesExplanation() {
    return '''
Un vehículo genera un CAE (Certificado de Ahorro Energético) por año natural si se cumplen TODAS estas condiciones:

✓ RESULTADO FAVORABLE
  La ITV debe tener dictamen "FAVORABLE". Resultados "DESFAVORABLE" o "NEGATIVA" no son elegibles.

✓ MMA > 3.500 KG O SERVICIO PÚBLICO
  • Vehículos con MMA (Masa Máxima Autorizada) superior a 3.500 kg son elegibles
  • Vehículos ≤ 3.500 kg SOLO son elegibles si son:
    - Taxi
    - VTC (vehículo de transporte con conductor)
    - Ambulancia
    - Autobús escolar
    - Vehículo con régimen especial de servicio público

✓ ITV RECIENTE (últimos 13 meses)
  La fecha de inspección debe estar dentro de los últimos 13 meses desde hoy.
  Diciembre 2025 → válidas ITVs desde noviembre 2024 en adelante

✓ SIN DUPLICADOS EN EL AÑO
  No se puede generar más de un CAE por vehículo en el mismo año natural.

VALORES CAE 2025 ESTIMADOS:
• MMA 3.501 - 7.500 kg: ~€180
• MMA 7.501 - 12.000 kg: ~€220
• MMA > 12.000 kg: ~€280
• Taxis/VTC/Servicio público: ~€220

PAGO AL TRANSPORTISTA:
90% del valor del CAE (10% comisión de gestión)
''';
  }
}
