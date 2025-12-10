import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:html' as html;

class ProcessorDashboardScreen extends StatefulWidget {
  const ProcessorDashboardScreen({Key? key}) : super(key: key);

  @override
  State<ProcessorDashboardScreen> createState() => _ProcessorDashboardScreenState();
}

class _ProcessorDashboardScreenState extends State<ProcessorDashboardScreen> {
  List<Map<String, dynamic>> _leads = [];
  bool _isLoading = true;
  String? _error;
  String _searchQuery = '';
  String _currentUser = '';

  @override
  void initState() {
    super.initState();
    _checkAuthAndLoad();
  }

  Future<void> _checkAuthAndLoad() async {
    // Check if user is authenticated
    final processorUser = html.window.localStorage['processor_user'];
    
    if (processorUser == null || processorUser.isEmpty) {
      // Not authenticated, redirect to auth screen
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Navigator.pushReplacementNamed(context, '/processor-auth');
      });
      return;
    }

    // Check if email ends with test.com
    if (!processorUser.endsWith('test.com')) {
      // Not authorized, clear session and redirect
      html.window.localStorage.remove('processor_user');
      html.window.localStorage.remove('processor_uid');
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Navigator.pushReplacementNamed(context, '/processor-auth');
      });
      return;
    }

    setState(() {
      _currentUser = processorUser;
    });

    _loadAllLeads();
  }

  Future<void> _loadAllLeads() async {
    try {
      setState(() {
        _isLoading = true;
        _error = null;
      });

      final response = await http.get(
        Uri.parse('/api/processor/all-leads'),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          setState(() {
            _leads = List<Map<String, dynamic>>.from(data['leads']);
            _isLoading = false;
          });
        } else {
          setState(() {
            _error = 'Error loading data: ${data['message']}';
            _isLoading = false;
          });
        }
      } else {
        setState(() {
          _error = 'Server error: ${response.statusCode}';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Error: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _signOut() async {
    // Clear session
    html.window.localStorage.remove('processor_user');
    html.window.localStorage.remove('processor_uid');
    
    // Navigate to auth screen
    if (mounted) {
      Navigator.pushReplacementNamed(context, '/processor-auth');
    }
  }

  void _downloadCSV() {
    // Generate CSV content
    final StringBuffer csv = StringBuffer();
    
    // CSV Headers matching the provided table
    csv.writeln('Matricu,Fecha penúlti,Lectura ki ´,Fecha últi,Lectura ki,Días entr,km ITVs,km 1 año,km int,km nac,Comentarios');
    
    // CSV Data rows
    for (var lead in _leads) {
      final vehicleData = lead['vehicle_data'] ?? {};
      final caeResults = lead['cae_results'] ?? {};
      
      final matricula = vehicleData['matricula'] ?? '';
      final fechaMatriculacion = vehicleData['fecha_matriculacion'] ?? '';
      
      // Extract km data from TRA050 if available
      String kmReal = 'N/A';
      String penultimaItv = '';
      String ultimaItv = '';
      String diasEntreItvs = '';
      String kmItvs = '';
      String km1Ano = '';
      
      if (caeResults['TRA050'] != null) {
        final tra050 = caeResults['TRA050'];
        kmReal = tra050['standard_km_year']?.toString() ?? 'N/A';
      }
      
      csv.writeln('$matricula,$penultimaItv,$kmReal,$ultimaItv,$kmReal,$diasEntreItvs,$kmItvs,$km1Ano,0,$kmReal,');
    }
    
    // Create blob and download
    final bytes = utf8.encode(csv.toString());
    final blob = html.Blob([bytes]);
    final url = html.Url.createObjectUrlFromBlob(blob);
    final anchor = html.AnchorElement(href: url)
      ..setAttribute('download', 'grecert_leads_${DateTime.now().millisecondsSinceEpoch}.csv')
      ..click();
    html.Url.revokeObjectUrl(url);
    
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('✅ CSV downloaded successfully')),
    );
  }

  List<Map<String, dynamic>> get _filteredLeads {
    if (_searchQuery.isEmpty) return _leads;
    
    return _leads.where((lead) {
      final vehicleData = lead['vehicle_data'] ?? {};
      final matricula = (vehicleData['matricula'] ?? '').toString().toLowerCase();
      final tipo = (vehicleData['tipo'] ?? '').toString().toLowerCase();
      final email = (lead['email'] ?? '').toString().toLowerCase();
      final query = _searchQuery.toLowerCase();
      
      return matricula.contains(query) || tipo.contains(query) || email.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        backgroundColor: const Color(0xFF1976D2),
        title: Row(
          children: [
            const Icon(Icons.business, color: Colors.white),
            const SizedBox(width: 12),
            const Text(
              'Grecert - Processor Dashboard',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        actions: [
          // User info
          if (_currentUser.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Center(
                child: Text(
                  _currentUser,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _loadAllLeads,
            tooltip: 'Refresh',
          ),
          IconButton(
            icon: const Icon(Icons.download, color: Colors.white),
            onPressed: _isLoading ? null : _downloadCSV,
            tooltip: 'Download CSV',
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            onPressed: _signOut,
            tooltip: 'Sign Out',
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search by matricula, tipo, or email...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                filled: true,
                fillColor: Colors.grey.shade50,
              ),
              onChanged: (value) {
                setState(() {
                  _searchQuery = value;
                });
              },
            ),
          ),
          
          // Stats Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: Colors.white,
            child: Row(
              children: [
                _buildStatChip('Total Leads', _leads.length.toString(), Colors.blue),
                const SizedBox(width: 12),
                _buildStatChip('Filtered', _filteredLeads.length.toString(), Colors.green),
              ],
            ),
          ),
          
          const Divider(height: 1),
          
          // Data Table
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.error, size: 64, color: Colors.red),
                            const SizedBox(height: 16),
                            Text(_error!, style: const TextStyle(color: Colors.red)),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: _loadAllLeads,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      )
                    : _filteredLeads.isEmpty
                        ? const Center(child: Text('No leads found'))
                        : SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: SingleChildScrollView(
                              scrollDirection: Axis.vertical,
                              child: DataTable(
                                headingRowColor: MaterialStateProperty.all(Colors.grey.shade200),
                                columns: const [
                                  DataColumn(label: Text('Matricu', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Fecha penúlti', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Lectura ki ´', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Fecha últi', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Lectura ki', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Días entr', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('km ITVs', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('km 1 año', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('km int', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('km nac', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Comentarios', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Email', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Estado', style: TextStyle(fontWeight: FontWeight.bold))),
                                ],
                                rows: _filteredLeads.map((lead) {
                                  final vehicleData = lead['vehicle_data'] ?? {};
                                  final caeResults = lead['cae_results'] ?? {};
                                  
                                  final matricula = vehicleData['matricula'] ?? 'N/A';
                                  final fechaMatriculacion = vehicleData['fecha_matriculacion'] ?? '';
                                  final email = lead['email'] ?? '';
                                  final status = lead['status'] ?? 'new';
                                  
                                  // Extract km data from TRA050 if available
                                  String kmReal = 'N/A';
                                  if (caeResults['TRA050'] != null) {
                                    final tra050 = caeResults['TRA050'];
                                    kmReal = _formatNumber(tra050['standard_km_year']);
                                  }
                                  
                                  return DataRow(
                                    cells: [
                                      DataCell(Text(matricula, style: const TextStyle(fontWeight: FontWeight.w600))),
                                      DataCell(Text('-')), // Fecha penúlti (not available)
                                      DataCell(Text(kmReal)), // Lectura ki ´
                                      DataCell(Text(_formatDate(fechaMatriculacion))), // Fecha últi
                                      DataCell(Text(kmReal)), // Lectura ki
                                      DataCell(Text('-')), // Días entr (not available)
                                      DataCell(Text('-')), // km ITVs (not available)
                                      DataCell(Text(kmReal)), // km 1 año
                                      DataCell(Text('0')), // km int
                                      DataCell(Text(kmReal)), // km nac
                                      DataCell(Text('')), // Comentarios
                                      DataCell(Text(email)),
                                      DataCell(
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: _getStatusColor(status).withOpacity(0.1),
                                            borderRadius: BorderRadius.circular(4),
                                            border: Border.all(color: _getStatusColor(status)),
                                          ),
                                          child: Text(
                                            status.toUpperCase(),
                                            style: TextStyle(
                                              color: _getStatusColor(status),
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatChip(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color),
      ),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              color: color.withOpacity(0.8),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  String _formatNumber(dynamic value) {
    if (value == null) return 'N/A';
    if (value is num) {
      return value.toStringAsFixed(0).replaceAllMapped(
        RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
        (Match m) => '${m[1]}.',
      );
    }
    return value.toString();
  }

  String _formatDate(String date) {
    if (date.isEmpty) return '-';
    try {
      final parts = date.split(' ')[0].split('-');
      if (parts.length == 3) {
        return '${parts[2]}/${parts[1]}/${parts[0]}';
      }
      return date;
    } catch (e) {
      return date;
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'new':
        return Colors.blue;
      case 'processing':
        return Colors.orange;
      case 'completed':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}
