import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'vehicle_detail_screen.dart';

/// Dashboard showing user's vehicle fleet with CAE values
class DashboardScreen extends StatefulWidget {
  final String userEmail;
  
  const DashboardScreen({
    Key? key,
    required this.userEmail,
  }) : super(key: key);

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  List<Map<String, dynamic>> _userLeads = [];
  bool _isLoading = true;
  String? _error;
  
  @override
  void initState() {
    super.initState();
    _loadUserLeads();
  }
  
  Future<void> _loadUserLeads() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    
    try {
      final response = await http.get(
        Uri.parse('/api/leads/user/${Uri.encodeComponent(widget.userEmail)}'),
        headers: {'Content-Type': 'application/json'},
      );
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final leads = (data['leads'] as List)
            .map((lead) => lead as Map<String, dynamic>)
            .toList();
        
        setState(() {
          _userLeads = leads;
          _isLoading = false;
        });
      } else {
        throw Exception('Failed to load leads: ${response.statusCode}');
      }
    } catch (e) {
      setState(() {
        _error = 'Error loading vehicles: $e';
        _isLoading = false;
      });
    }
  }
  
  /// Calculate fleet totals
  Map<String, int> _calculateFleetTotals() {
    int totalMin = 0;
    int totalMax = 0;
    int eligibleVehicles = 0;
    
    for (var lead in _userLeads) {
      final caeResults = lead['cae_results'] as Map<String, dynamic>?;
      if (caeResults != null && caeResults.isNotEmpty) {
        bool hasEligible = false;
        for (var measure in caeResults.values) {
          if (measure is Map && measure['eligible'] != false) {
            hasEligible = true;
            if (measure.containsKey('eur_anual_min')) {
              totalMin += (measure['eur_anual_min'] as num?)?.toInt() ?? 0;
              totalMax += (measure['eur_anual_max'] as num?)?.toInt() ?? 0;
            }
          }
        }
        if (hasEligible) eligibleVehicles++;
      }
    }
    
    return {
      'totalMin': totalMin,
      'totalMax': totalMax,
      'eligibleVehicles': eligibleVehicles,
      'totalVehicles': _userLeads.length,
    };
  }
  
  /// Get vehicle icon based on tipo
  IconData _getVehicleIcon(String? tipo) {
    if (tipo == null) return Icons.local_shipping;
    
    final tipoLower = tipo.toLowerCase();
    
    // Truck/Camion types
    if (tipoLower.contains('camion') || tipoLower.contains('frigori')) {
      // Orange truck for refrigerated
      if (tipoLower.contains('frigori')) {
        return Icons.local_shipping;
      }
      // White truck for regular
      return Icons.local_shipping_outlined;
    }
    
    // Bus/Autobus
    if (tipoLower.contains('autobus') || tipoLower.contains('bus')) {
      return Icons.directions_bus;
    }
    
    // Van/Furgoneta
    if (tipoLower.contains('furgon')) {
      return Icons.airport_shuttle;
    }
    
    // Default
    return Icons.local_shipping;
  }
  
  /// Get vehicle color based on tipo
  Color _getVehicleColor(String? tipo) {
    if (tipo == null) return Colors.grey;
    
    final tipoLower = tipo.toLowerCase();
    
    // Orange for refrigerated trucks
    if (tipoLower.contains('frigori')) {
      return const Color(0xFFFF9800); // Orange
    }
    
    // White/Light grey for regular trucks and buses
    if (tipoLower.contains('camion') || tipoLower.contains('autobus')) {
      return const Color(0xFFE0E0E0); // Light grey (white-ish)
    }
    
    // Orange for vans
    if (tipoLower.contains('furgon')) {
      return const Color(0xFFFF9800); // Orange
    }
    
    return Colors.grey;
  }
  
  /// Get formatted TRA code (TRA050, TRA020, etc)
  String _getTraCode(Map<String, dynamic> caeResults) {
    if (caeResults.isEmpty) return '';
    
    // Find first TRA code
    for (var key in caeResults.keys) {
      if (key.startsWith('TRA')) {
        return key;
      }
    }
    return '';
  }
  
  /// Get status badge for vehicle
  Widget _getStatusBadge(Map<String, dynamic>? caeResults) {
    if (caeResults == null || caeResults.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.orange.withOpacity(0.2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.pending, size: 14, color: Colors.orange),
            SizedBox(width: 4),
            Text(
              'Pendiente',
              style: TextStyle(
                color: Colors.orange,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }
    
    // Check if eligible
    bool isEligible = false;
    for (var measure in caeResults.values) {
      if (measure is Map && measure['eligible'] == true) {
        isEligible = true;
        break;
      }
    }
    
    if (isEligible) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.green.withOpacity(0.2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.check_circle, size: 14, color: Colors.green),
            SizedBox(width: 4),
            Text(
              'Excelente',
              style: TextStyle(
                color: Colors.green,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.yellow.withOpacity(0.2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: const [
          Icon(Icons.info, size: 14, color: Colors.orange),
          SizedBox(width: 4),
          Text(
            'Excelente',
            style: TextStyle(
              color: Colors.orange,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
  
  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: const Color(0xFF2C3E50),
        appBar: AppBar(
          backgroundColor: const Color(0xFF2C3E50),
          elevation: 0,
          title: const Text('Mi Flota'),
          centerTitle: true,
        ),
        body: const Center(
          child: CircularProgressIndicator(color: Colors.white),
        ),
      );
    }
    
    if (_error != null) {
      return Scaffold(
        backgroundColor: const Color(0xFF2C3E50),
        appBar: AppBar(
          backgroundColor: const Color(0xFF2C3E50),
          elevation: 0,
          title: const Text('Mi Flota'),
          centerTitle: true,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadUserLeads,
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }
    
    if (_userLeads.isEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFF2C3E50),
        appBar: AppBar(
          backgroundColor: const Color(0xFF2C3E50),
          elevation: 0,
          title: const Text('Mi Flota'),
          centerTitle: true,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(Icons.inbox, size: 64, color: Colors.white54),
              SizedBox(height: 16),
              Text(
                'No tienes vehículos registrados',
                style: TextStyle(color: Colors.white, fontSize: 18),
              ),
              SizedBox(height: 8),
              Text(
                'Sube tu primer informe DGT para comenzar',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
            ],
          ),
        ),
      );
    }
    
    final totals = _calculateFleetTotals();
    final formatter = NumberFormat.currency(locale: 'es_ES', symbol: '€', decimalDigits: 0);
    
    return Scaffold(
      backgroundColor: const Color(0xFF2C3E50),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2C3E50),
        elevation: 0,
        title: const Text('Mi Flota'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.menu),
            onPressed: () {
              // Menu action
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Fleet Value Header with gradient
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF4A5F7F), Color(0xFF5A8B7F)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                const Text(
                  'Valor Total de tu Flota',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${formatter.format(totals['totalMin'])} - ${formatter.format(totals['totalMax'])}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'TRA${totals['eligibleVehicles']}50',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.electric_bolt, size: 14, color: Colors.white),
                          const SizedBox(width: 4),
                          Text(
                            '€0 vehículos',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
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
          
          // Vehicle Grid
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                childAspectRatio: 0.75,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: _userLeads.length,
              itemBuilder: (context, index) {
                final lead = _userLeads[index];
                final vehicleData = lead['vehicle_data'] as Map<String, dynamic>?;
                final caeResults = lead['cae_results'] as Map<String, dynamic>?;
                
                final matricula = vehicleData?['matricula'] ?? 'N/A';
                final tipo = vehicleData?['tipo'] ?? 'VEHÍCULO';
                final traCode = _getTraCode(caeResults ?? {});
                
                // Get € value
                String eurValue = 'Valor Estimado';
                if (caeResults != null && caeResults.isNotEmpty) {
                  for (var measure in caeResults.values) {
                    if (measure is Map && measure.containsKey('eur_anual_min')) {
                      final min = measure['eur_anual_min'];
                      eurValue = 'Valor Estimado';
                      break;
                    }
                  }
                }
                
                return GestureDetector(
                  onTap: () {
                    // Navigate to vehicle detail screen
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => VehicleDetailScreen(
                          vehicleData: vehicleData ?? {},
                          caeResults: caeResults ?? {},
                          matricula: matricula,
                        ),
                      ),
                    );
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF3D4F66),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Vehicle icon section
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF2C3E50),
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(12),
                              topRight: Radius.circular(12),
                            ),
                          ),
                          child: Center(
                            child: Icon(
                              _getVehicleIcon(tipo),
                              size: 48,
                              color: _getVehicleColor(tipo),
                            ),
                          ),
                        ),
                      ),
                      
                      // Vehicle info section
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Matricula and Status
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  matricula,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                _getStatusBadge(caeResults),
                              ],
                            ),
                            const SizedBox(height: 4),
                            
                            // Tipo
                            Text(
                              tipo,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 8),
                            
                            // Value
                            Text(
                              eurValue,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            
                            // TRA Code and icon
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    traCode.isEmpty ? 'Anot' : traCode,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                    ),
                                  ),
                                ),
                                Row(
                                  children: [
                                    Icon(
                                      caeResults != null && caeResults.isNotEmpty
                                          ? Icons.check_circle
                                          : Icons.pending,
                                      size: 14,
                                      color: caeResults != null && caeResults.isNotEmpty
                                          ? Colors.green
                                          : Colors.orange,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      caeResults != null && caeResults.isNotEmpty
                                          ? 'Excelente'
                                          : 'Pendiente',
                                      style: TextStyle(
                                        color: caeResults != null && caeResults.isNotEmpty
                                            ? Colors.green
                                            : Colors.orange,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  ),
                );
              },
            ),
          ),
          
          // Bottom Claim Button
          Container(
            padding: const EdgeInsets.all(16),
            child: ElevatedButton(
              onPressed: () {
                // Claim action
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFFA726),
                minimumSize: const Size(double.infinity, 56),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.card_giftcard, color: Colors.white),
                  const SizedBox(width: 8),
                  Text(
                    'Reclamar Todo (${_userLeads.length} vehículos)',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
