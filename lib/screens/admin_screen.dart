import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

/// Admin panel for managing leads
/// Features: Lead list, status updates, search/filter
class AdminScreen extends StatefulWidget {
  const AdminScreen({Key? key}) : super(key: key);

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  List<Map<String, dynamic>> _leads = [];
  List<Map<String, dynamic>> _filteredLeads = [];
  bool _isLoading = true;
  String? _error;
  String _selectedFilter = 'all'; // all, new, contacted, sold
  final TextEditingController _searchController = TextEditingController();
  
  @override
  void initState() {
    super.initState();
    _loadLeads();
  }
  
  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
  
  /// Load all leads from MongoDB backend
  Future<void> _loadLeads() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    
    try {
      final response = await http.get(
        Uri.parse('/api/leads/all'),
        headers: {'Content-Type': 'application/json'},
      );
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final leads = (data['leads'] as List)
            .map((lead) => lead as Map<String, dynamic>)
            .toList();
        
        setState(() {
          _leads = leads;
          _applyFilters();
          _isLoading = false;
        });
      } else {
        throw Exception('Failed to load leads: ${response.statusCode}');
      }
    } catch (e) {
      setState(() {
        _error = 'Error loading leads: $e';
        _isLoading = false;
      });
    }
  }
  
  /// Update lead status
  Future<void> _updateLeadStatus(String leadId, String newStatus) async {
    try {
      final response = await http.put(
        Uri.parse('/api/leads/$leadId/status'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'status': newStatus}),
      );
      
      if (response.statusCode == 200) {
        // Update local state
        setState(() {
          final index = _leads.indexWhere((lead) => lead['_id'] == leadId);
          if (index != -1) {
            _leads[index]['status'] = newStatus;
          }
          _applyFilters();
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Estado actualizado a: $newStatus'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        throw Exception('Failed to update status: ${response.statusCode}');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al actualizar estado: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
  
  /// Apply filters and search
  void _applyFilters() {
    List<Map<String, dynamic>> filtered = List.from(_leads);
    
    // Status filter
    if (_selectedFilter != 'all') {
      filtered = filtered.where((lead) => lead['status'] == _selectedFilter).toList();
    }
    
    // Search filter
    final searchQuery = _searchController.text.toLowerCase();
    if (searchQuery.isNotEmpty) {
      filtered = filtered.where((lead) {
        final email = (lead['email'] ?? '').toString().toLowerCase();
        final name = (lead['name'] ?? '').toString().toLowerCase();
        final matricula = (lead['vehicle_data']?['matricula'] ?? '').toString().toLowerCase();
        return email.contains(searchQuery) || 
               name.contains(searchQuery) || 
               matricula.contains(searchQuery);
      }).toList();
    }
    
    // Sort by created_at descending (newest first)
    filtered.sort((a, b) {
      final aDate = a['created_at'] ?? '';
      final bDate = b['created_at'] ?? '';
      return bDate.compareTo(aDate);
    });
    
    setState(() {
      _filteredLeads = filtered;
    });
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Panel de Administración'),
        backgroundColor: Colors.blue.shade700,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadLeads,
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
              Colors.white,
              Colors.blue.shade50,
            ],
          ),
        ),
        child: Column(
          children: [
            // Header Stats
            _buildHeaderStats(),
            
            // Filters and Search
            _buildFiltersAndSearch(),
            
            // Leads List
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? _buildErrorView()
                      : _filteredLeads.isEmpty
                          ? _buildEmptyView()
                          : _buildLeadsList(),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildHeaderStats() {
    final totalLeads = _leads.length;
    final newLeads = _leads.where((l) => l['status'] == 'new').length;
    final contactedLeads = _leads.where((l) => l['status'] == 'contacted').length;
    final soldLeads = _leads.where((l) => l['status'] == 'sold').length;
    
    return Container(
      padding: const EdgeInsets.all(16),
      color: Colors.white,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatCard('Total', totalLeads, Colors.blue),
          _buildStatCard('Nuevos', newLeads, Colors.orange),
          _buildStatCard('Contactados', contactedLeads, Colors.purple),
          _buildStatCard('Vendidos', soldLeads, Colors.green),
        ],
      ),
    );
  }
  
  Widget _buildStatCard(String label, int count, Color color) {
    return Column(
      children: [
        Text(
          count.toString(),
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey.shade700,
          ),
        ),
      ],
    );
  }
  
  Widget _buildFiltersAndSearch() {
    return Container(
      padding: const EdgeInsets.all(16),
      color: Colors.white,
      child: Column(
        children: [
          // Search bar
          TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Buscar por email, nombre o matrícula...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              filled: true,
              fillColor: Colors.grey.shade100,
            ),
            onChanged: (_) => _applyFilters(),
          ),
          
          const SizedBox(height: 12),
          
          // Filter chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChip('Todos', 'all'),
                const SizedBox(width: 8),
                _buildFilterChip('Nuevos', 'new'),
                const SizedBox(width: 8),
                _buildFilterChip('Contactados', 'contacted'),
                const SizedBox(width: 8),
                _buildFilterChip('Vendidos', 'sold'),
              ],
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildFilterChip(String label, String value) {
    final isSelected = _selectedFilter == value;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _selectedFilter = value;
          _applyFilters();
        });
      },
      selectedColor: Colors.blue.shade200,
      checkmarkColor: Colors.blue.shade900,
    );
  }
  
  Widget _buildLeadsList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _filteredLeads.length,
      itemBuilder: (context, index) {
        return _buildLeadCard(_filteredLeads[index]);
      },
    );
  }
  
  Widget _buildLeadCard(Map<String, dynamic> lead) {
    final name = lead['name'] ?? 'Sin nombre';
    final email = lead['email'] ?? 'Sin email';
    final phone = lead['phone'] ?? '';
    final status = lead['status'] ?? 'new';
    final createdAt = lead['created_at'] ?? '';
    final vehicleData = lead['vehicle_data'] as Map<String, dynamic>?;
    final caeResults = lead['cae_results'] as Map<String, dynamic>?;
    final authMethod = lead['auth_method'] ?? 'email';
    
    // Calculate total potential value
    int totalMin = 0;
    int totalMax = 0;
    if (caeResults != null) {
      for (var measure in caeResults.values) {
        if (measure is Map && measure['eligible'] != false) {
          if (measure.containsKey('eur_anual_min')) {
            totalMin += (measure['eur_anual_min'] as num?)?.toInt() ?? 0;
            totalMax += (measure['eur_anual_max'] as num?)?.toInt() ?? 0;
          }
        }
      }
    }
    
    // Status color
    Color statusColor;
    switch (status) {
      case 'new':
        statusColor = Colors.orange;
        break;
      case 'contacted':
        statusColor = Colors.purple;
        break;
      case 'sold':
        statusColor = Colors.green;
        break;
      default:
        statusColor = Colors.grey;
    }
    
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row
            Row(
              children: [
                // Status indicator
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 12),
                
                // Name and auth method
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Row(
                        children: [
                          Icon(
                            authMethod == 'google' 
                                ? Icons.g_mobiledata 
                                : Icons.email,
                            size: 16,
                            color: Colors.grey,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            authMethod == 'google' ? 'Google' : 'Email',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                
                // Total value
                if (totalMax > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '€${NumberFormat('#,##0').format(totalMin)}-${NumberFormat('#,##0').format(totalMax)}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.green.shade900,
                      ),
                    ),
                  ),
              ],
            ),
            
            const SizedBox(height: 12),
            
            // Contact info
            _buildInfoRow(Icons.email, email),
            if (phone.isNotEmpty) _buildInfoRow(Icons.phone, phone),
            
            // Vehicle info
            if (vehicleData != null) ...[
              const SizedBox(height: 8),
              _buildInfoRow(
                Icons.directions_car,
                '${vehicleData['matricula'] ?? ''} - ${vehicleData['tipo'] ?? ''}',
              ),
            ],
            
            // CAE measures
            if (caeResults != null && caeResults.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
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
                      color: eligible 
                          ? Colors.green.shade900 
                          : Colors.grey.shade700,
                    ),
                  );
                }).toList(),
              ),
            ],
            
            // Created date
            const SizedBox(height: 8),
            Text(
              'Creado: ${_formatDate(createdAt)}',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
            
            const SizedBox(height: 12),
            
            // Action buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (status == 'new') ...[
                  TextButton.icon(
                    onPressed: () => _updateLeadStatus(lead['_id'], 'contacted'),
                    icon: const Icon(Icons.phone_in_talk, size: 18),
                    label: const Text('Contactar'),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.purple,
                    ),
                  ),
                ],
                if (status == 'contacted') ...[
                  TextButton.icon(
                    onPressed: () => _updateLeadStatus(lead['_id'], 'sold'),
                    icon: const Icon(Icons.check_circle, size: 18),
                    label: const Text('Marcar Vendido'),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.green,
                    ),
                  ),
                ],
                if (status == 'sold') ...[
                  const Icon(
                    Icons.check_circle,
                    color: Colors.green,
                    size: 24,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Vendido',
                    style: TextStyle(
                      color: Colors.green,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildInfoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.grey.shade600),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade800,
              ),
            ),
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
            onPressed: _loadLeads,
            child: const Text('Reintentar'),
          ),
        ],
      ),
    );
  }
  
  Widget _buildEmptyView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.inbox, size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text(
            _selectedFilter == 'all' 
                ? 'No hay leads registrados'
                : 'No hay leads con filtro: $_selectedFilter',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey.shade600,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
  
  String _formatDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return 'Fecha desconocida';
    try {
      final date = DateTime.parse(dateStr);
      return DateFormat('dd/MM/yyyy HH:mm').format(date);
    } catch (e) {
      return dateStr;
    }
  }
}
