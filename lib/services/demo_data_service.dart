import '../models/itv_data.dart';

/// Service to generate demo ITV data for testing
/// This simulates what would be extracted from the 8 sample PDFs
class DemoDataService {
  /// Get demo ITV data matching the 8 sample PDF files
  static List<ITVData> getDemoData() {
    final now = DateTime.now();
    
    return [
      // 1. ELIGIBLE - Heavy truck
      ITVData(
        matricula: '7854 KLM',
        bastidor: 'WDB9634321L234567',
        fechaInspeccion: now.subtract(const Duration(days: 45)),
        proximaITV: now.add(const Duration(days: 320)),
        resultado: 'FAVORABLE',
        mma: 25000,
        tipoVehiculo: 'CAMIÓN',
        esServicioPublico: false,
        nombreArchivo: 'itv_camion_eligible_1.pdf',
      ),
      
      // 2. ELIGIBLE - Tractor unit
      ITVData(
        matricula: '3421 FGH',
        bastidor: 'XLRTE47MS0E234890',
        fechaInspeccion: now.subtract(const Duration(days: 120)),
        proximaITV: now.add(const Duration(days: 245)),
        resultado: 'FAVORABLE',
        mma: 18500,
        tipoVehiculo: 'TRACTORA',
        esServicioPublico: false,
        nombreArchivo: 'itv_tractora_eligible_2.pdf',
      ),
      
      // 3. ELIGIBLE - Bus
      ITVData(
        matricula: '9012 BJK',
        bastidor: 'VSA1234567890ABCD',
        fechaInspeccion: now.subtract(const Duration(days: 90)),
        proximaITV: now.add(const Duration(days: 275)),
        resultado: 'FAVORABLE',
        mma: 18000,
        tipoVehiculo: 'AUTOBÚS',
        esServicioPublico: false,
        nombreArchivo: 'itv_autobus_eligible_3.pdf',
      ),
      
      // 4. ELIGIBLE - Heavy trailer
      ITVData(
        matricula: 'R-5678-BBB',
        bastidor: 'TRL123456789XYZ12',
        fechaInspeccion: now.subtract(const Duration(days: 30)),
        proximaITV: now.add(const Duration(days: 335)),
        resultado: 'FAVORABLE',
        mma: 24000,
        tipoVehiculo: 'REMOLQUE',
        esServicioPublico: false,
        nombreArchivo: 'itv_remolque_eligible_4.pdf',
      ),
      
      // 5. ELIGIBLE - Taxi (special case: ≤3500 kg but servicio público)
      ITVData(
        matricula: '4567 MNP',
        bastidor: 'VF1RY1B0H62345678',
        fechaInspeccion: now.subtract(const Duration(days: 60)),
        proximaITV: now.add(const Duration(days: 305)),
        resultado: 'FAVORABLE',
        mma: 1800,
        tipoVehiculo: 'TAXI',
        esServicioPublico: true,
        nombreArchivo: 'itv_taxi_eligible_5.pdf',
      ),
      
      // 6. NOT ELIGIBLE - Unfavorable result
      ITVData(
        matricula: '6789 XYZ',
        bastidor: 'WDB9634321L987654',
        fechaInspeccion: now.subtract(const Duration(days: 25)),
        proximaITV: now.add(const Duration(days: 60)),
        resultado: 'DESFAVORABLE',
        mma: 26000,
        tipoVehiculo: 'CAMIÓN',
        esServicioPublico: false,
        nombreArchivo: 'itv_camion_no_eligible_1.pdf',
      ),
      
      // 7. NOT ELIGIBLE - ITV too old (15 months)
      ITVData(
        matricula: '2345 ABC',
        bastidor: 'WJME2NTZ40C123456',
        fechaInspeccion: now.subtract(const Duration(days: 450)),
        proximaITV: now.subtract(const Duration(days: 85)),
        resultado: 'FAVORABLE',
        mma: 19000,
        tipoVehiculo: 'TRACTORA',
        esServicioPublico: false,
        nombreArchivo: 'itv_camion_no_eligible_2.pdf',
      ),
      
      // 8. NOT ELIGIBLE - Light vehicle, not taxi
      ITVData(
        matricula: '8901 DEF',
        bastidor: 'WF0NXXGBFN9W12345',
        fechaInspeccion: now.subtract(const Duration(days: 75)),
        proximaITV: now.add(const Duration(days: 655)),
        resultado: 'FAVORABLE',
        mma: 3200,
        tipoVehiculo: 'FURGONETA',
        esServicioPublico: false,
        nombreArchivo: 'itv_furgoneta_no_eligible_3.pdf',
      ),
    ];
  }
}
