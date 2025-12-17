import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Vehicle detail screen showing all CAE measures and vehicle information
class VehicleDetailScreen extends StatelessWidget {
  final Map<String, dynamic> vehicleData;
  final Map<String, dynamic> caeResults;
  final Map<String, dynamic> extractedData;
  final String matricula;

  const VehicleDetailScreen({
    Key? key,
    required this.vehicleData,
    required this.caeResults,
    required this.extractedData,
    required this.matricula,
  }) : super(key: key);

  /// Get vehicle icon based on tipo
  IconData _getVehicleIcon(String? tipo) {
    if (tipo == null) return Icons.local_shipping;
    
    final tipoLower = tipo.toLowerCase();
    
    if (tipoLower.contains('camion') || tipoLower.contains('frigori')) {
      return Icons.local_shipping;
    }
    if (tipoLower.contains('autobus') || tipoLower.contains('bus')) {
      return Icons.directions_bus;
    }
    if (tipoLower.contains('furgon')) {
      return Icons.airport_shuttle;
    }
    
    return Icons.local_shipping;
  }

  /// Format date from various formats
  String _formatDate(dynamic dateValue) {
    if (dateValue == null) return 'N/A';
    
    try {
      if (dateValue is String) {
        // Try parsing different date formats
        DateTime? date;
        
        // Format: "2023-02-09 00:00:00.000"
        if (dateValue.contains(' ')) {
          date = DateTime.parse(dateValue.split(' ')[0]);
        } else if (dateValue.contains('-')) {
          date = DateTime.parse(dateValue);
        } else if (dateValue.contains('/')) {
          // Format: "09/02/2023"
          final parts = dateValue.split('/');
          if (parts.length == 3) {
            date = DateTime(
              int.parse(parts[2]),
              int.parse(parts[1]),
              int.parse(parts[0]),
            );
          }
        }
        
        if (date != null) {
          return DateFormat('dd/MM/yyyy').format(date);
        }
      }
    } catch (e) {
      // Return as-is if parsing fails
    }
    
    return dateValue.toString();
  }

  /// Format number with thousands separator
  String _formatNumber(dynamic value) {
    if (value == null) return 'N/A';
    
    try {
      final number = value is num ? value : num.parse(value.toString());
      return NumberFormat('#,###', 'es_ES').format(number);
    } catch (e) {
      return value.toString();
    }
  }

  /// Format currency
  String _formatCurrency(dynamic value) {
    if (value == null) return 'N/A';
    
    try {
      final number = value is num ? value : num.parse(value.toString());
      return NumberFormat.currency(locale: 'es_ES', symbol: '€', decimalDigits: 0).format(number);
    } catch (e) {
      return value.toString();
    }
  }
  
  /// Calculate carbon savings for TRA050
  /// Official Formula: AE_TOTAL = L × f × (CVA - CVN) × V × a × p
  double _calculateTRA050Carbon(Map<String, dynamic> tra050) {
    if (tra050['cae_total'] != null) {
      // Carbon in kgCO2e = CAE_total (kWh) × 0.252 (kgCO2e/kWh diesel factor)
      final caeTotal = (tra050['cae_total'] as num).toDouble();
      return caeTotal * 0.252;
    }
    return 0.0;
  }
  
  /// Calculate carbon savings for TRA020 (French FRA020 formula)
  /// AEE (kWh cumac) = k × Nb_véh × D × C
  /// k = 0.075 (7.5% fuel saving), D = annual km, C = consumption kWh/km
  double _calculateTRA020Carbon(Map<String, dynamic> tra020, String? tipo) {
    // Get annual km from CAE calculation or use standard
    double annualKm = 53508; // Default for trucks
    if (tipo != null) {
      final tipoLower = tipo.toLowerCase();
      if (tipoLower.contains('furgon')) {
        annualKm = 36400;
      } else if (tipoLower.contains('autobus') || tipoLower.contains('bus')) {
        annualKm = 65000;
      } else if (tipoLower.contains('turismo')) {
        annualKm = 13073;
      }
    }
    
    // Get consumption in kWh/km (diesel truck default: 3.15)
    double consumptionKwh = 3.15;
    if (tipo != null) {
      final tipoLower = tipo.toLowerCase();
      if (tipoLower.contains('furgon')) {
        consumptionKwh = 2.20; // Van N1
      } else if (tipoLower.contains('turismo')) {
        consumptionKwh = 2.60; // Gasoline car M1
      }
    }
    
    // FRA020 formula: k × Nb_véh × D × C
    const k = 0.075; // 7.5% efficiency coefficient
    final aeeKwhCumac = k * 1 * annualKm * consumptionKwh;
    
    // Convert to annual kgCO2e (cumac = 7 years for trucks, so divide by 7)
    final lifetime = 7.0;
    final annualKwh = aeeKwhCumac / lifetime;
    final annualCarbonKg = annualKwh * 0.252; // 0.252 kgCO2e/kWh for diesel
    
    return annualCarbonKg;
  }
  
  /// Calculate carbon savings for TRA010 (High-Efficiency Tires)
  /// Similar to TRA020 but with k=0.045 (4.5% saving)
  double _calculateTRA010Carbon(Map<String, dynamic> tra010, String? tipo) {
    double annualKm = 53508; // Default for trucks
    if (tipo != null) {
      final tipoLower = tipo.toLowerCase();
      if (tipoLower.contains('furgon')) {
        annualKm = 36400;
      } else if (tipoLower.contains('autobus') || tipoLower.contains('bus')) {
        annualKm = 65000;
      } else if (tipoLower.contains('turismo')) {
        annualKm = 13073;
      }
    }
    
    double consumptionKwh = 3.15;
    if (tipo != null) {
      final tipoLower = tipo.toLowerCase();
      if (tipoLower.contains('furgon')) {
        consumptionKwh = 2.20;
      } else if (tipoLower.contains('turismo')) {
        consumptionKwh = 2.60;
      }
    }
    
    const k = 0.045; // 4.5% efficiency coefficient for tires
    final aeeKwhCumac = k * 1 * annualKm * consumptionKwh;
    final lifetime = 7.0;
    final annualKwh = aeeKwhCumac / lifetime;
    final annualCarbonKg = annualKwh * 0.252;
    
    return annualCarbonKg;
  }
  
  /// Get KPI description
  String _getKpiDescription(String code) {
    switch (code) {
      case 'TRA050':
        return 'Renovación completa (scrap + EV)';
      case 'TRA020':
        return 'Telemática + Eco-conducción';
      case 'TRA010':
        return 'Neumáticos Alta Eficiencia';
      default:
        return code;
    }
  }
  
  /// Get when KPI applies
  String _getKpiWhenApplies(String code) {
    switch (code) {
      case 'TRA050':
        return 'Always if vehicle > 1 year old';
      case 'TRA020':
        return 'Only if ≥2 favorable ITVs with increasing km';
      case 'TRA010':
        return 'Diesel vehicles only';
      default:
        return 'See ficha for details';
    }
  }
  
  /// Get official formula (2025)
  String _getKpiFormula(String code) {
    switch (code) {
      case 'TRA050':
        return 'AE_TOTAL = L × f × (CVA − CVN) × V × 0.95 × 1.1';
      case 'TRA020':
        return 'AE_ANUAL = (real_km_year × 0.075 × 10.5) / 1000';
      case 'TRA010':
        return 'AE_ANUAL = (real_km_year × 0.045 × 10.5) / 1000';
      default:
        return 'See ficha';
    }
  }
  
  /// Get EUR range per vehicle (Dec 2025 market €58–€72/CAE)
  String _getKpiEuroRange(String code) {
    switch (code) {
      case 'TRA050':
        return '€27,800 – €520,000';
      case 'TRA020':
        return '€815 – €15,000 / year';
      case 'TRA010':
        return '€490 – €9,000 / year';
      default:
        return 'N/A';
    }
  }

  @override
  Widget build(BuildContext context) {
    // Handle both old flat structure and new nested structure
    final vehiculoData = vehicleData['vehiculo'] as Map<String, dynamic>?;
    final rentingArrendamientoData = vehicleData['renting_arrendamiento'] as Map<String, dynamic>? 
        ?? extractedData['renting_arrendamiento'] as Map<String, dynamic>?;
    final kilometrajeData = vehicleData['kilometraje'] as Map<String, dynamic>?
        ?? extractedData['kilometraje'] as Map<String, dynamic>?;
    
    final tipo = vehicleData['tipo'] 
        ?? vehiculoData?['tipo_vehiculo']
        ?? vehicleData['tipo_vehiculo'] 
        ?? extractedData['vehiculo']?['tipo_vehiculo']
        ?? 'VEHÍCULO';
    
    final fechaMatriculacion = vehiculoData?['fecha_matriculacion'] 
        ?? vehicleData['fecha_matriculacion'] 
        ?? extractedData['vehiculo']?['fecha_matriculacion']
        ?? 'N/A';
    
    // Extract vehicle identification fields from vehicleData with fallback to extractedData
    final String bastidor = vehiculoData?['bastidor'] 
        ?? vehicleData['bastidor'] 
        ?? 'N/A';
    final String marca = vehiculoData?['marca'] 
        ?? vehicleData['marca'] 
        ?? 'N/A';
    final String modelo = vehiculoData?['modelo'] 
        ?? vehicleData['modelo'] 
        ?? 'N/A';
    final String titular = vehicleData['titular'] 
        ?? vehicleData['titular_actual']?['nombre']
        ?? extractedData['titular_actual']?['nombre'] 
        ?? 'N/A';
    final String cif = vehicleData['cif'] 
        ?? vehicleData['titular_actual']?['nif_cif']
        ?? extractedData['titular_actual']?['nif_cif'] 
        ?? 'N/A';
    
    // Get renting info - handle both old and new schema
    final bool esRenting = rentingArrendamientoData?['es_renting'] ?? false;
    final String? arrendatarioValue = rentingArrendamientoData?['arrendatario'];
    final String arrendatarioDesde = esRenting 
        ? (arrendatarioValue ?? 'N/A')
        : (fechaMatriculacion != 'N/A' ? '$titular desde $fechaMatriculacion' : 'N/A');
    
    // Get mileage info - calculate from kilometraje readings
    String kmReales = 'N/A';
    final lecturas = kilometrajeData?['lecturas'] as List?;
    if (lecturas != null && lecturas.length >= 2) {
      final latest = lecturas[0] as Map<String, dynamic>;
      final previous = lecturas[1] as Map<String, dynamic>;
      final kmDiff = (latest['kilometros'] ?? 0) - (previous['kilometros'] ?? 0);
      kmReales = '$kmDiff km';
    } else if (caeResults.containsKey('TRA050')) {
      final tra050 = caeResults['TRA050'] as Map<String, dynamic>?;
      if (tra050 != null && tra050.containsKey('standard_km_year')) {
        kmReales = tra050['standard_km_year'].toString();
      }
    }
    
    // Get total KPIs: EUR, CAE, Carbon
    int totalMin = 0;
    int totalMax = 0;
    int totalCAE = 0;
    double totalCarbon = 0.0;
    
    // Only process if caeResults contains actual measures (not just error status)
    if (!caeResults.containsKey('eligible') && !caeResults.containsKey('error')) {
      for (var entry in caeResults.entries) {
        final measure = entry.value;
        if (measure is Map && measure['eligible'] != false) {
        // EUR totals - use lifetime values for TRA050, annual for others
        if (entry.key == 'TRA050') {
          // TRA050: Use TOTAL lifetime EUR values (eur_min/eur_max)
          totalMin += (measure['eur_min'] as num?)?.toInt() ?? 0;
          totalMax += (measure['eur_max'] as num?)?.toInt() ?? 0;
        } else {
          // TRA020/TRA010: Use annual EUR values
          totalMin += (measure['eur_anual_min'] as num?)?.toInt() ?? 0;
          totalMax += (measure['eur_anual_max'] as num?)?.toInt() ?? 0;
        }
        
        // CAE totals
        if (entry.key == 'TRA050' && measure['cae_total'] != null) {
          totalCAE += (measure['cae_total'] as num).toInt();
        } else if ((entry.key == 'TRA020' || entry.key == 'TRA010') && measure['cae_anual'] != null) {
          totalCAE += (measure['cae_anual'] as num).toInt();
        }
        
        // Carbon totals
        if (entry.key == 'TRA050') {
          totalCarbon += _calculateTRA050Carbon(measure as Map<String, dynamic>);
        } else if (entry.key == 'TRA020') {
          totalCarbon += _calculateTRA020Carbon(measure as Map<String, dynamic>, tipo);
        } else if (entry.key == 'TRA010') {
          totalCarbon += _calculateTRA010Carbon(measure as Map<String, dynamic>, tipo);
        }
        }
      }
    }
    
    return Scaffold(
      backgroundColor: const Color(0xFF2C3E50),
      // 🆕 MINIMAL HEADER: Match dashboard 60px AppBar
      appBar: AppBar(
        backgroundColor: const Color(0xFF2C3E50),
        elevation: 0,
        toolbarHeight: 60,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Icon(
              _getVehicleIcon(tipo),
              size: 24,
              color: Colors.white70,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    matricula,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    tipo,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.download, color: Colors.white),
            onPressed: () {
              // Download PDF action
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Scrollable content
            Expanded(
              child: Container(
                decoration: const BoxDecoration(
                  color: Color(0xFFE8E8E8),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(24),
                    topRight: Radius.circular(24),
                  ),
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Titular
                      const Text(
                        'Titular',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        titular.toString().toUpperCase(),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                      const SizedBox(height: 16),
                      
                      // Two-column info
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Arrendatario desde',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.black87,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _formatDate(arrendatarioDesde),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Fecha matriculación',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.black87,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _formatDate(fechaMatriculacion),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      
                      // Second row
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Fecha matriculación',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.black87,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _formatDate(fechaMatriculacion),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Km reales últimos 12 meses',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.black87,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${_formatNumber(kmReales)} km',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      
                      // Vehicle identification details
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Bastidor (VIN)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.black87,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  bastidor,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'CIF/NIF',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.black87,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  cif,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      
                      // Brand and model
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Marca',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.black87,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  marca,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Modelo',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.black87,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  modelo,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      
                      // 📊 THREE KPIs SUMMARY
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Colors.blue.shade600, Colors.blue.shade800],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.blue.withOpacity(0.3),
                              blurRadius: 8,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            // KPI 1: EUR Value
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(Icons.euro, color: Colors.amber, size: 28),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Valor Económico',
                                        style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${_formatCurrency(totalMin)} - ${_formatCurrency(totalMax)}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const Divider(color: Colors.white24, height: 32),
                            
                            // KPI 2: CAE Total
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(Icons.bolt, color: Colors.orange, size: 28),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'CAE Generado',
                                        style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        totalCAE > 0 
                                            ? '${_formatNumber(totalCAE)} CAE'
                                            : 'Pendiente cálculo',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const Divider(color: Colors.white24, height: 32),
                            
                            // KPI 3: Carbon Savings
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(Icons.eco, color: Colors.green, size: 28),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'CO₂ Ahorrado',
                                        style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        totalCarbon > 0
                                            ? '${_formatNumber(totalCarbon.toInt())} kg CO₂'
                                            : 'Pendiente cálculo',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      
                      // 🆕 BREAKDOWN OF € SOURCES
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.blue.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.info_outline, size: 20, color: Colors.blue.shade700),
                                const SizedBox(width: 8),
                                Text(
                                  'Desglose de Fuentes €',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.blue.shade900,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            // Only show breakdown if we have actual measures
                            if (!caeResults.containsKey('eligible') && !caeResults.containsKey('error'))
                              ...caeResults.entries.map((entry) {
                                final code = entry.key;
                                final measure = entry.value as Map<String, dynamic>;
                                final ficha = measure['ficha'] ?? code;
                                final eurMin = measure['eur_anual_min'];
                                final eurMax = measure['eur_anual_max'];
                                
                                if (eurMin == null || eurMax == null) return const SizedBox.shrink();
                              
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: code == 'TRA050' 
                                            ? Colors.green.shade100
                                            : Colors.grey.shade200,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        code,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: code == 'TRA050' 
                                              ? Colors.green.shade800
                                              : Colors.grey.shade700,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        ficha.split(' - ').last,
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                    Text(
                                      '${_formatCurrency(eurMin)} - ${_formatCurrency(eurMax)}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                              }).toList(),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      
                      // 🆕 REAL vs STANDARD KM COMPARISON
                      if (caeResults.containsKey('TRA050')) ...[
                        Builder(
                          builder: (context) {
                            final tra050 = caeResults['TRA050'] as Map<String, dynamic>;
                            final standardKm = tra050['standard_km_year'];
                            
                            if (standardKm != null) {
                              return Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [Colors.green.shade50, Colors.green.shade100],
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.green.shade300),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(Icons.speed, size: 20, color: Colors.green.shade700),
                                        const SizedBox(width: 8),
                                        Text(
                                          '¿Por qué es elegible?',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.green.shade900,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Km real (últimos 12 meses)',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.green.shade700,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                kmReales == 'N/A' ? 'No disponible' : '${_formatNumber(kmReales)} km',
                                                style: const TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Km estándar MITECO',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.green.shade700,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                '${_formatNumber(standardKm)} km/año',
                                                style: const TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(Icons.lightbulb, size: 18, color: Colors.amber.shade700),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              'El subsidio se calcula usando el km estándar MITECO, no tus km reales. ¡Esto maximiza tu valor!',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: Colors.grey.shade800,
                                                height: 1.3,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }
                            return const SizedBox.shrink();
                          },
                        ),
                      ],
                      const SizedBox(height: 24),
                      
                      // 🆕 NEXT STEPS / TIMELINE
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Colors.purple.shade50, Colors.purple.shade100],
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.purple.shade300),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.schedule, size: 20, color: Colors.purple.shade700),
                                const SizedBox(width: 8),
                                Text(
                                  'Próximos Pasos',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.purple.shade900,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            // Only show measures if we have actual TRA codes
                            if (!caeResults.containsKey('eligible') && !caeResults.containsKey('error'))
                              ...caeResults.entries.map((entry) {
                                final code = entry.key;
                                final measure = entry.value as Map<String, dynamic>;
                                final eligible = measure['eligible'] ?? false;
                              
                              String statusText = '';
                              Color statusColor = Colors.grey;
                              IconData statusIcon = Icons.pending;
                              
                              if (code == 'TRA050' && eligible) {
                                statusText = '✓ Listo para reclamar ahora';
                                statusColor = Colors.green;
                                statusIcon = Icons.check_circle;
                              } else if (code == 'TRA020' && eligible) {
                                statusText = '✓ Disponible - Requiere instalación telemática';
                                statusColor = Colors.orange;
                                statusIcon = Icons.build_circle;
                              } else if (code == 'TRA010' && eligible) {
                                statusText = '✓ Disponible - Cambio de neumáticos';
                                statusColor = Colors.blue;
                                statusIcon = Icons.tire_repair;
                              } else {
                                statusText = 'No elegible actualmente';
                                statusColor = Colors.grey;
                                statusIcon = Icons.block;
                              }
                              
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  children: [
                                    Icon(statusIcon, size: 16, color: statusColor),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        code,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        statusText,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                              }).toList(),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.info, size: 18, color: Colors.purple.shade700),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Pulsa "Reclamar" abajo para iniciar el proceso oficial con las autoridades.',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey.shade800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      
                      // CAE Measures (only if we have actual TRA codes)
                      if (!caeResults.containsKey('eligible') && !caeResults.containsKey('error'))
                        ...caeResults.entries.map((entry) {
                          final measureCode = entry.key;
                          final measure = entry.value as Map<String, dynamic>;
                        
                        final ficha = measure['ficha'] ?? measureCode;
                        final eligible = measure['eligible'] ?? true;
                        final eurMin = measure['eur_anual_min'];
                        final eurMax = measure['eur_anual_max'];
                        
                        // Special styling for TRA050
                        final isTRA050 = measureCode == 'TRA050';
                        
                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: isTRA050 
                                ? const Color(0xFF4CAF50)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.grey.shade300,
                              width: 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Ficha code
                                    Text(
                                      ficha,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: isTRA050 ? Colors.white : Colors.black,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    // What it is
                                    Text(
                                      _getKpiDescription(measureCode),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: isTRA050 ? Colors.white70 : Colors.grey.shade700,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    // EUR value (actual from CAE calculation)
                                    if (eurMin != null && eurMax != null) ...[
                                      Text(
                                        '${_formatCurrency(eurMin)} - ${_formatCurrency(eurMax)}',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: isTRA050 ? Colors.white : Colors.green.shade700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                    ],
                                    // Market range reference
                                    Text(
                                      'Range: ${_getKpiEuroRange(measureCode)}',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: isTRA050 ? Colors.white60 : Colors.grey.shade600,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    // When it applies
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.info_outline,
                                          size: 12,
                                          color: isTRA050 ? Colors.white70 : Colors.blue.shade700,
                                        ),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            _getKpiWhenApplies(measureCode),
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: isTRA050 ? Colors.white70 : Colors.blue.shade700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    // Official formula
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: isTRA050 
                                            ? Colors.white.withOpacity(0.1)
                                            : Colors.grey.shade50,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        _getKpiFormula(measureCode),
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontFamily: 'monospace',
                                          color: isTRA050 ? Colors.white : Colors.black87,
                                        ),
                                      ),
                                    ),
                                    // Carbon calculation display
                                    if (measureCode == 'TRA050' || measureCode == 'TRA020' || measureCode == 'TRA010') ...[
                                      const SizedBox(height: 8),
                                      () {
                                        double carbonKg = 0.0;
                                        if (measureCode == 'TRA050') {
                                          carbonKg = _calculateTRA050Carbon(measure);
                                        } else if (measureCode == 'TRA020') {
                                          carbonKg = _calculateTRA020Carbon(measure, tipo);
                                        } else if (measureCode == 'TRA010') {
                                          carbonKg = _calculateTRA010Carbon(measure, tipo);
                                        }
                                        
                                        return Row(
                                          children: [
                                            Icon(
                                              Icons.eco,
                                              size: 16,
                                              color: isTRA050 ? Colors.white70 : Colors.green,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              measureCode == 'TRA050'
                                                  ? '🌱 ${_formatNumber(carbonKg)} kg CO₂ ahorrado (vida útil)'
                                                  : '🌱 ${_formatNumber(carbonKg)} kg CO₂/año ahorrado',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: isTRA050 ? Colors.white70 : Colors.green.shade800,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        );
                                      }(),
                                    ],
                                  ],
                                ),
                              ),
                              if (eligible)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isTRA050 
                                        ? Colors.white
                                        : const Color(0xFF4CAF50),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.check,
                                        size: 16,
                                        color: isTRA050 
                                            ? const Color(0xFF4CAF50)
                                            : Colors.white,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        isTRA050 
                                            ? '${_formatCurrency(eurMin)} - ${_formatCurrency(eurMax)}'
                                            : 'No elegible',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: isTRA050 
                                              ? const Color(0xFF4CAF50)
                                              : Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              else
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade300,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Text(
                                    'No elegible',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black54,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                        }).toList(),
                      
                      // Additional info if available
                      if (caeResults.isNotEmpty && caeResults.containsKey('TRA050')) ...[
                        const SizedBox(height: 16),
                        // Show TRA050 measure standard km
                        Builder(
                          builder: (context) {
                            final tra050 = caeResults['TRA050'] as Map<String, dynamic>;
                            if (tra050['standard_km_year'] != null) {
                              return Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.grey.shade300,
                                    width: 1,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Km estándar oficial MITECO',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.black87,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${_formatNumber(tra050['standard_km_year'])} km/año',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }
                            return const SizedBox.shrink();
                          },
                        ),
                      ],
                      
                      const SizedBox(height: 80), // Space for button
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      
      // Floating action button
      floatingActionButton: Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(horizontal: 16),
        child: FloatingActionButton.extended(
          onPressed: () {
            // Claim vehicle action
          },
          backgroundColor: const Color(0xFF4CAF50),
          elevation: 4,
          icon: const Icon(Icons.card_giftcard, color: Colors.white),
          label: const Text(
            'Reclamar Este Vehículo',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}
