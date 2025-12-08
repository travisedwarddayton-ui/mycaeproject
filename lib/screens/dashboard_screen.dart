import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../models/itv_record.dart';
import 'auth_screen.dart';

/// User dashboard showing vehicle history and fleet totals
/// Features: Vehicle list, fleet € calculation, bulk claim action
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
  bool _isClaimingAll = false;
  
  @override
  void initState() {
    super.initState();
    _loadUserLeads();
  }
  
  /// Load user's leads from MongoDB backend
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
  
  /// Claim all eligible vehicles
  Future<void> _claimAllVehicles() async {
    if (_isClaimingAll) return;
    
    // Confirm action
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reclamar Todo'),
        content: Text(
          '¿Desea reclamar todos los vehículos elegibles?\n\n'
          'Esto iniciará el proceso para ${_calculateFleetTotals()['eligibleVehicles']} vehículos.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
            ),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    
    if (confirmed != true) return;
    
    setState(() => _isClaimingAll = true);
    
    try {
      // In a real implementation, this would create bulk claim requests
      // For now, we'll simulate the action
      await Future.delayed(const Duration(seconds: 2));
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('¡Solicitud de reclamación enviada para todos los vehículos!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() => _isClaimingAll = false);
    }
  }
  
  @override
  Widget build(BuildContext context) {
    final fleetTotals = _calculateFleetTotals();
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi Flota'),
        backgroundColor: Colors.blue.shade700,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadUserLeads,
            tooltip: 'Recargar',
          ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.blue.shade50,
              Colors.green.shade50,
              Colors.blue.shade50,
            ],
          ),
        ),
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? _buildErrorView()
                : Column(
                    children: [
                      // Fleet summary
                      _buildFleetSummary(fleetTotals),
                      
                      // Vehicle list
                      Expanded(
                        child: _userLeads.isEmpty
                            ? _buildEmptyView()
                            : _buildVehiclesList(),
                      ),
                      
                      // Claim all button
                      if (fleetTotals['eligibleVehicles']! > 0)
                        _buildClaimAllButton(fleetTotals),
                    ],
                  ),
      ),
    );
  }
  
  Widget _buildFleetSummary(Map<String, int> totals) {
    final numberFormat = NumberFormat('#,##0', 'es_ES');
    
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.green.shade400, Colors.green.shade600],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.green.withOpacity(0.3),
            blurRadius: 10,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        children: [
          const Text(
            'Valor Total de tu Flota',
            style: TextStyle(
              fontSize: 18,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '€${numberFormat.format(totals['totalMin'])} - €${numberFormat.format(totals['totalMax'])}',
            style: const TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildSummaryChip(
                Icons.directions_car,
                '${totals['totalVehicles']} vehículos',
              ),
              const SizedBox(width: 12),
              _buildSummaryChip(
                Icons.check_circle,
                '${totals['eligibleVehicles']} elegibles',
              ),
            ],
          ),
        ],
      ),
    );
  }
  
  Widget _buildSummaryChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              fontSize: 14,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildVehiclesList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _userLeads.length,
      itemBuilder: (context, index) {
        return _buildVehicleCard(_userLeads[index]);
      },
    );
  }
  
  Widget _buildVehicleCard(Map<String, dynamic> lead) {
    final vehicleData = lead['vehicle_data'] as Map<String, dynamic>?;
    final caeResults = lead['cae_results'] as Map<String, dynamic>?;
    final createdAt = lead['created_at'] ?? '';
    final status = lead['status'] ?? 'new';
    
    final matricula = vehicleData?['matricula'] ?? 'Sin matrícula';
    final tipo = vehicleData?['tipo'] ?? '';
    final fecha = vehicleData?['fecha_matriculacion'] ?? '';
    
    // Calculate vehicle potential
    int totalMin = 0;
    int totalMax = 0;
    int eligibleCount = 0;
    
    if (caeResults != null) {
      for (var measure in caeResults.values) {
        if (measure is Map && measure['eligible'] != false) {
          eligibleCount++;
          if (measure.containsKey('eur_anual_min')) {
            totalMin += (measure['eur_anual_min'] as num?)?.toInt() ?? 0;
            totalMax += (measure['eur_anual_max'] as num?)?.toInt() ?? 0;
          }
        }
      }
    }
    
    // Status color
    Color statusColor;
    String statusText;
    switch (status) {
      case 'new':
        statusColor = Colors.orange;
        statusText = 'Pendiente';
        break;
      case 'contacted':
        statusColor = Colors.purple;
        statusText = 'En proceso';
        break;
      case 'sold':
        statusColor = Colors.green;
        statusText = 'Completado';
        break;
      default:
        statusColor = Colors.grey;
        statusText = 'Desconocido';
    }
    
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        onTap: () {
          // Show vehicle details dialog
          _showVehicleDetails(lead);
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header row
              Row(
                children: [
                  // Vehicle icon
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.blue.shade100,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.local_shipping,
                      color: Colors.blue.shade700,
                    ),
                  ),
                  const SizedBox(width: 12),
                  
                  // Matricula and type
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          matricula,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          tipo,
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  // Status badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: statusColor),
                    ),
                    child: Text(
                      statusText,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: statusColor,
                      ),
                    ),
                  ),
                ],
              ),
              
              const SizedBox(height: 12),
              
              // Value display
              if (totalMax > 0) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Valor Estimado:',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        '€${NumberFormat('#,##0').format(totalMin)}-${NumberFormat('#,##0').format(totalMax)}',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.green.shade900,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
              
              // CAE measures
              if (caeResults != null && caeResults.isNotEmpty) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: caeResults.keys.map((key) {
                    final measure = caeResults[key] as Map?;
                    final eligible = measure?['eligible'] != false;
                    return Chip(
                      label: Text(key),
                      backgroundColor: eligible 
                          ? Colors.green.shade100 
                          : Colors.grey.shade200,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: eligible 
                            ? Colors.green.shade900 
                            : Colors.grey.shade700,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    );
                  }).toList(),
                ),
              ],
              
              const SizedBox(height: 8),
              
              // Date
              Text(
                'Añadido: ${_formatDate(createdAt)}',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  Widget _buildClaimAllButton(Map<String, int> totals) {
    return Container(
      padding: const EdgeInsets.all(16),
      color: Colors.white,
      child: SafeArea(
        child: ElevatedButton(
          onPressed: _isClaimingAll ? null : _claimAllVehicles,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green.shade600,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 20),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30),
            ),
            elevation: 8,
            shadowColor: Colors.green.withOpacity(0.5),
          ),
          child: _isClaimingAll
              ? const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    ),
                    SizedBox(width: 12),
                    Text(
                      'Procesando...',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.account_balance_wallet, size: 28),
                    const SizedBox(width: 12),
                    Text(
                      'Reclamar Todo (${totals['eligibleVehicles']} vehículos)',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
  
  void _showVehicleDetails(Map<String, dynamic> lead) {
    final vehicleData = lead['vehicle_data'] as Map<String, dynamic>?;
    final caeResults = lead['cae_results'] as Map<String, dynamic>?;
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(vehicleData?['matricula'] ?? 'Detalles del Vehículo'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (vehicleData != null) ...[
                _buildDetailRow('Tipo', vehicleData['tipo']),
                _buildDetailRow('Fecha Matriculación', vehicleData['fecha_matriculacion']),
                const SizedBox(height: 16),
              ],
              
              if (caeResults != null && caeResults.isNotEmpty) ...[
                const Text(
                  'Medidas CAE:',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                ...caeResults.entries.map((entry) {
                  final measure = entry.value as Map?;
                  final eligible = measure?['eligible'] != false;
                  return Card(
                    color: eligible ? Colors.green.shade50 : Colors.grey.shade100,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.key,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (eligible && measure != null) ...[
                            if (measure.containsKey('eur_anual_min'))
                              Text(
                                '€${NumberFormat('#,##0').format(measure['eur_anual_min'])} - €${NumberFormat('#,##0').format(measure['eur_anual_max'])}',
                                style: TextStyle(
                                  color: Colors.green.shade900,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                          ] else
                            const Text('No elegible'),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }
  
  Widget _buildDetailRow(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$label: ',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Expanded(
            child: Text(value?.toString() ?? 'N/A'),
          ),
        ],
      ),
    );
  }
  
  Widget _buildErrorView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 64, color: Colors.red.shade300),
          const SizedBox(height: 16),
          Text(
            _error ?? 'Error desconocido',
            style: const TextStyle(fontSize: 16),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _loadUserLeads,
            child: const Text('Reintentar'),
          ),
        ],
      ),
    );
  }
  
  Widget _buildEmptyView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inbox, size: 80, color: Colors.grey.shade300),
            const SizedBox(height: 24),
            const Text(
              'No tienes vehículos registrados',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              'Sube tu primer informe DGT para comenzar',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey.shade600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.upload_file),
              label: const Text('Subir Informe'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue.shade600,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  String _formatDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return 'Fecha desconocida';
    try {
      final date = DateTime.parse(dateStr);
      return DateFormat('dd/MM/yyyy').format(date);
    } catch (e) {
      return dateStr;
    }
  }
}
