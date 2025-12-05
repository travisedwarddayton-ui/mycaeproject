import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'dart:html' as html;
import '../models/itv_record.dart';
import '../services/itv_processor_service.dart';
import '../services/excel_export_service.dart';
import '../services/pdf_report_service.dart';
import '../services/cae_calculator_helper.dart';
import '../providers/records_provider.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _isProcessing = false;
  List<ClientInfo> _clients = [];

  @override
  void initState() {
    super.initState();
    _loadClients();
  }

  Future<void> _loadClients() async {
    try {
      final jsonString = await rootBundle.loadString('assets/clients.json');
      final jsonData = json.decode(jsonString);
      final clientsList = (jsonData['clients'] as List)
          .map((e) => ClientInfo.fromJson(e))
          .toList();
      setState(() {
        _clients = clientsList;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error al cargar la lista de clientes')),
        );
      }
    }
  }

  Future<void> _pickAndProcessPDFs() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        allowMultiple: true,
      );

      if (result == null || result.files.isEmpty) return;

      setState(() => _isProcessing = true);

      final processor = ITVProcessorService(clients: _clients);
      final List<ITVRecord> newRecords = [];

      for (final file in result.files) {
        if (file.bytes != null) {
          final record = await processor.processPDF(file.bytes!, file.name);
          if (record != null) {
            newRecords.add(record);
          }
        }
      }

      ref.read(recordsProvider.notifier).addRecords(newRecords);

      setState(() => _isProcessing = false);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Procesados ${newRecords.length} de ${result.files.length} PDFs'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      setState(() => _isProcessing = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al procesar PDFs: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _downloadExcel() async {
    try {
      final records = ref.read(recordsProvider);
      if (records.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No hay registros para exportar')),
        );
        return;
      }

      final bytes = await ExcelExportService.generateExcel(records);
      final blob = html.Blob([bytes]);
      final url = html.Url.createObjectUrlFromBlob(blob);
      final anchor = html.AnchorElement(href: url)
        ..setAttribute('download', 'TRA020_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.xlsx')
        ..click();
      html.Url.revokeObjectUrl(url);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Excel descargado correctamente'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al generar Excel: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _downloadPDFReport() async {
    try {
      final records = ref.read(recordsProvider);
      if (records.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No hay registros para exportar')),
        );
        return;
      }

      final bytes = await PdfReportService.generateReport(records);
      final blob = html.Blob([bytes]);
      final url = html.Url.createObjectUrlFromBlob(blob);
      final anchor = html.AnchorElement(href: url)
        ..setAttribute('download', 'Informe_TRA020_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.pdf')
        ..click();
      html.Url.revokeObjectUrl(url);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Informe PDF descargado correctamente'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al generar PDF: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final records = ref.watch(recordsProvider);
    final totals = ref.watch(totalsProvider);
    final numberFormat = NumberFormat('#,##0', 'es_ES');
    final dateFormat = DateFormat('dd/MM/yyyy');

    return Scaffold(
      appBar: AppBar(
        title: const Text('CAE Express TRA020'),
        backgroundColor: Colors.blue.shade900,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // Drag & Drop Zone
          Container(
            margin: const EdgeInsets.all(20),
            padding: const EdgeInsets.all(40),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.blue.shade900, width: 3, style: BorderStyle.solid),
              borderRadius: BorderRadius.circular(12),
              color: Colors.blue.shade50,
            ),
            child: Column(
              children: [
                Icon(Icons.upload_file, size: 64, color: Colors.blue.shade900),
                const SizedBox(height: 16),
                Text(
                  'Arrastra aquí los informes ITV (PDF) o haz clic para seleccionar',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.blue.shade900),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: _isProcessing ? null : _pickAndProcessPDFs,
                  icon: const Icon(Icons.folder_open),
                  label: Text(_isProcessing ? 'Procesando...' : 'Seleccionar PDFs'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue.shade900,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                    textStyle: const TextStyle(fontSize: 16),
                  ),
                ),
              ],
            ),
          ),

          // Summary Dashboard
          if (records.isNotEmpty)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                border: Border.all(color: Colors.amber.shade700, width: 2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildSummaryItem('Vehículos procesados', totals['totalVehicles'].toString()),
                  _buildSummaryItem('Vehículos elegibles', totals['eligibleCount'].toString()),
                  _buildSummaryItem('Suma km nac anuales', '${numberFormat.format(totals['totalKmNac'])} km'),
                ],
              ),
            ),

          // Action Buttons
          if (records.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton.icon(
                    onPressed: _pickAndProcessPDFs,
                    icon: const Icon(Icons.add),
                    label: const Text('Añadir más PDFs'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    ),
                  ),
                  const SizedBox(width: 16),
                  ElevatedButton.icon(
                    onPressed: _downloadExcel,
                    icon: const Icon(Icons.table_chart),
                    label: const Text('Descargar Excel idéntico al del verificador'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    ),
                  ),
                  const SizedBox(width: 16),
                  ElevatedButton.icon(
                    onPressed: _downloadPDFReport,
                    icon: const Icon(Icons.picture_as_pdf),
                    label: const Text('Descargar informe PDF bonito'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    ),
                  ),
                ],
              ),
            ),

          // Data Table
          if (records.isNotEmpty)
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.vertical,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Container(
                    margin: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade400),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(Colors.blue.shade900),
                      headingTextStyle: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                      columnSpacing: 20,
                      horizontalMargin: 20,
                      columns: const [
                        DataColumn(label: Text('Matrícula')),
                        DataColumn(label: Text('Fecha penúltima')),
                        DataColumn(label: Text('Lectura km\npenúltima'), numeric: true),
                        DataColumn(label: Text('Fecha última')),
                        DataColumn(label: Text('Lectura km\núltima'), numeric: true),
                        DataColumn(label: Text('Días entre'), numeric: true),
                        DataColumn(label: Text('km ITV'), numeric: true),
                        DataColumn(label: Text('km 1 año'), numeric: true),
                        DataColumn(label: Text('km int'), numeric: true),
                        DataColumn(label: Text('km nac'), numeric: true),
                        DataColumn(label: Text('Comentarios')),
                        DataColumn(label: Text('Estado')),
                        DataColumn(label: Text('Detalles')),
                      ],
                      rows: List<DataRow>.generate(
                        records.length,
                        (index) {
                          final record = records[index];
                          final rowColor = record.elegible
                              ? Colors.green.shade50
                              : Colors.red.shade50;

                          return DataRow(
                            color: WidgetStateProperty.all(rowColor),
                            cells: [
                              DataCell(Text(record.matricula)),
                              DataCell(Text(record.fechaPenultima != null
                                  ? dateFormat.format(record.fechaPenultima!)
                                  : '')),
                              DataCell(Text(record.kmPenultima != null
                                  ? numberFormat.format(record.kmPenultima!)
                                  : '')),
                              DataCell(Text(record.fechaUltima != null
                                  ? dateFormat.format(record.fechaUltima!)
                                  : '')),
                              DataCell(Text(record.kmUltima != null
                                  ? numberFormat.format(record.kmUltima!)
                                  : '')),
                              DataCell(Text(record.diasEntre?.toString() ?? '')),
                              DataCell(Text(record.kmItv != null
                                  ? numberFormat.format(record.kmItv!)
                                  : '')),
                              DataCell(Text(record.km1Anio != null
                                  ? numberFormat.format(record.km1Anio!)
                                  : '')),
                              DataCell(
                                InkWell(
                                  onTap: () => _showEditKmIntDialog(index, record.kmInt),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      border: Border.all(color: Colors.grey),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(numberFormat.format(record.kmInt)),
                                        const SizedBox(width: 4),
                                        const Icon(Icons.edit, size: 14),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              DataCell(Text(numberFormat.format(record.kmNac))),
                              DataCell(
                                Container(
                                  constraints: const BoxConstraints(maxWidth: 300),
                                  child: Text(
                                    record.comentarios,
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 2,
                                  ),
                                ),
                              ),
                              DataCell(
                                Row(
                                  children: [
                                    Icon(
                                      record.elegible ? Icons.check_circle : Icons.cancel,
                                      color: record.elegible ? Colors.green : Colors.red,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      record.elegible ? 'Elegible' : 'No elegible',
                                      style: TextStyle(
                                        color: record.elegible ? Colors.green : Colors.red,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              DataCell(
                                IconButton(
                                  icon: const Icon(Icons.visibility, color: Colors.blue),
                                  tooltip: 'Ver todos los datos extraídos',
                                  onPressed: () => _showRecordDetails(record),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSummaryItem(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.blue.shade900,
          ),
        ),
      ],
    );
  }

  Future<void> _showEditKmIntDialog(int index, int currentKmInt) async {
    final controller = TextEditingController(text: currentKmInt.toString());

    return showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Editar km internacionales'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'km int',
            hintText: 'Introduce km internacionales',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              final newKmInt = int.tryParse(controller.text) ?? currentKmInt;
              ref.read(recordsProvider.notifier).updateKmInt(index, newKmInt);
              Navigator.pop(context);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  Future<void> _showRecordDetails(ITVRecord record) async {
    final dateFormat = DateFormat('dd/MM/yyyy');
    final numberFormat = NumberFormat('#,##0', 'es_ES');
    
    return showDialog(
      context: context,
      builder: (context) => Dialog(
        child: Container(
          width: 800,
          constraints: const BoxConstraints(maxHeight: 700),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                color: Colors.blue.shade900,
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, color: Colors.white, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Datos completos extraídos: ${record.matricula}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildDetailSection('Identificación del Vehículo', [
                        _buildDetailRow('Matrícula', record.matricula),
                        _buildDetailRow('Bastidor', record.bastidor ?? 'No disponible'),
                        _buildDetailRow('Marca', record.marca ?? 'No disponible'),
                        _buildDetailRow('Modelo', record.modelo ?? 'No disponible'),
                        _buildDetailRow('Tipo de Vehículo', record.tipoVehiculo ?? 'No disponible'),
                        _buildDetailRow('MMA', record.mma != null ? '${numberFormat.format(record.mma)} kg' : 'No disponible'),
                      ]),
                      const Divider(height: 32, thickness: 2),
                      _buildDetailSection('Titularidad y Contrato', [
                        _buildDetailRow('Titular Actual', record.titular ?? 'No disponible'),
                        _buildDetailRow('CIF/NIF', record.cif ?? 'No disponible'),
                        _buildDetailRow('Renting', record.renting ?? 'No'),
                        if (record.arrendatario != null)
                          _buildDetailRow('Arrendatario', record.arrendatario!),
                        if (record.periodoArrendamiento != null)
                          _buildDetailRow('Periodo Arrendamiento', record.periodoArrendamiento!),
                      ]),
                      const Divider(height: 32, thickness: 2),
                      _buildDetailSection('Datos TRA020 (Validación 6 pasos)', [
                        _buildDetailRow('Fecha penúltima ITV', 
                          record.fechaPenultima != null ? dateFormat.format(record.fechaPenultima!) : 'N/A'),
                        _buildDetailRow('Lectura km penúltima', 
                          record.kmPenultima != null ? '${numberFormat.format(record.kmPenultima)} km' : 'N/A'),
                        _buildDetailRow('Fecha última ITV', 
                          record.fechaUltima != null ? dateFormat.format(record.fechaUltima!) : 'N/A'),
                        _buildDetailRow('Lectura km última', 
                          record.kmUltima != null ? '${numberFormat.format(record.kmUltima)} km' : 'N/A'),
                        _buildDetailRow('Días entre ITVs', record.diasEntre?.toString() ?? 'N/A'),
                        _buildDetailRow('km ITV (diferencia)', 
                          record.kmItv != null ? '${numberFormat.format(record.kmItv)} km' : 'N/A'),
                        _buildDetailRow('km 1 año (extrapolado)', 
                          record.km1Anio != null ? '${numberFormat.format(record.km1Anio)} km/año' : 'N/A'),
                        _buildDetailRow('km internacionales', '${numberFormat.format(record.kmInt)} km'),
                        _buildDetailRow('km nacionales', '${numberFormat.format(record.kmNac)} km'),
                      ]),
                      const Divider(height: 32, thickness: 2),
                      _buildDetailSection('Resultado de Validación', [
                        _buildDetailRow('Estado', 
                          record.elegible ? '✅ Elegible para CAE' : '❌ No elegible',
                          valueColor: record.elegible ? Colors.green : Colors.red,
                          bold: true),
                        _buildDetailRow('Comentarios', record.comentarios.isNotEmpty ? record.comentarios : 'Sin comentarios'),
                      ]),
                      const Divider(height: 32, thickness: 2),
                      _buildCaeSection(record, numberFormat),
                      if (record.inspecciones.isNotEmpty) ...[
                        const Divider(height: 32, thickness: 2),
                        _buildDetailSection('Historial completo de ITVs (${record.inspecciones.length} registros)', []),
                        const SizedBox(height: 12),
                        ...record.inspecciones.map((insp) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: Icon(
                              insp.resultado.contains('FAVORABLE') ? Icons.check_circle : Icons.cancel,
                              color: insp.resultado.contains('FAVORABLE') ? Colors.green : Colors.red,
                            ),
                            title: Text(
                              '${dateFormat.format(insp.fecha)} - ${numberFormat.format(insp.km)} km',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text('Resultado: ${insp.resultado}\nEstación: ${insp.estacion}'),
                            dense: true,
                          ),
                        )),
                      ],
                      if (record.historialTitulares.isNotEmpty) ...[
                        const Divider(height: 32, thickness: 2),
                        _buildDetailSection('Historial de Titulares (${record.historialTitulares.length} cambios)', []),
                        const SizedBox(height: 12),
                        ...record.historialTitulares.map((hist) {
                          final fechaInicio = hist['fechaInicio'] as DateTime?;
                          final fechaFin = hist['fechaFin'] as DateTime?;
                          final tipo = hist['tipo'] as String?;
                          final titular = hist['titular'] as String?;
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: const Icon(Icons.person, color: Colors.blue),
                              title: Text(titular ?? 'Titular no especificado'),
                              subtitle: Text(
                                'Desde: ${fechaInicio != null ? dateFormat.format(fechaInicio) : "?"} '
                                'hasta: ${fechaFin != null ? dateFormat.format(fechaFin) : "actualidad"}\n'
                                'Tipo: ${tipo ?? "No especificado"}',
                              ),
                              dense: true,
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  border: Border(top: BorderSide(color: Colors.grey.shade300)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue.shade900,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                      ),
                      child: const Text('Cerrar'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailSection(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.blue.shade900,
          ),
        ),
        const SizedBox(height: 12),
        ...children,
      ],
    );
  }

  Widget _buildDetailRow(String label, String value, {Color? valueColor, bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 220,
            child: Text(
              '$label:',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: valueColor ?? Colors.black87,
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCaeSection(ITVRecord record, NumberFormat numberFormat) {
    final caeData = CaeCalculatorHelper.calculateForRecord(record);
    
    if (caeData['eligible'] == false) {
      return _buildDetailSection('💰 Cálculo CAE (Certificados de Ahorro Energético)', [
        _buildDetailRow('Estado', 
          caeData['error'] ?? 'No elegible para cálculo CAE',
          valueColor: Colors.orange.shade700,
        ),
      ]);
    }
    
    final measures = caeData['measures'] as Map<String, Map<String, dynamic>>?;
    if (measures == null || measures.isEmpty) {
      return _buildDetailSection('💰 Cálculo CAE (Certificados de Ahorro Energético)', [
        _buildDetailRow('Estado', 'No hay medidas CAE aplicables',
          valueColor: Colors.orange.shade700),
      ]);
    }
    
    final widgets = <Widget>[
      _buildDetailRow('Tipo de Vehículo', record.tipoVehiculo ?? 'Desconocido', bold: true),
      _buildDetailRow('km Anuales', 
        record.km1Anio != null ? '${numberFormat.format(record.km1Anio)} km/año' : 'N/A'),
      const SizedBox(height: 8),
    ];
    
    // TRA050 - Renovación eléctrica
    if (measures.containsKey('TRA050')) {
      final tra050 = measures['TRA050']!;
      widgets.addAll([
        const Divider(height: 24),
        _buildDetailRow('🔋 TRA050 - RENOVACIÓN ELÉCTRICA', '', bold: true, 
          valueColor: Colors.green.shade900),
        _buildDetailRow('Ficha', tra050['ficha'] ?? ''),
        _buildDetailRow('CAE Total (Vida útil)', 
          '${numberFormat.format(tra050['cae_total'] ?? 0)} CAEs',
          bold: true),
        _buildDetailRow('Valor Mercado', 
          '€${numberFormat.format(tra050['eur_min'] ?? 0)} - €${numberFormat.format(tra050['eur_max'] ?? 0)}',
          valueColor: Colors.green.shade700,
          bold: true),
        _buildDetailRow('Detalles', tra050['notas'] ?? ''),
      ]);
    }
    
    // TRA020 - Telemática + Eco-conducción
    if (measures.containsKey('TRA020')) {
      final tra020 = measures['TRA020']!;
      widgets.addAll([
        const Divider(height: 24),
        _buildDetailRow('📡 TRA020 - TELEMÁTICA + ECO-CONDUCCIÓN', '', bold: true,
          valueColor: Colors.blue.shade900),
        _buildDetailRow('Ficha', tra020['ficha'] ?? ''),
        _buildDetailRow('CAE Anual', 
          '${numberFormat.format(tra020['cae_anual'] ?? 0)} CAEs/año',
          bold: true),
        _buildDetailRow('Valor Anual', 
          '€${numberFormat.format(tra020['eur_anual_min'] ?? 0)} - €${numberFormat.format(tra020['eur_anual_max'] ?? 0)}',
          valueColor: Colors.blue.shade700,
          bold: true),
        _buildDetailRow('Detalles', tra020['notas'] ?? ''),
      ]);
    }
    
    // TRA010 - Neumáticos alta eficiencia
    if (measures.containsKey('TRA010')) {
      final tra010 = measures['TRA010']!;
      widgets.addAll([
        const Divider(height: 24),
        _buildDetailRow('🛞 TRA010 - NEUMÁTICOS ALTA EFICIENCIA', '', bold: true,
          valueColor: Colors.purple.shade900),
        _buildDetailRow('Ficha', tra010['ficha'] ?? ''),
        _buildDetailRow('CAE Anual', 
          '${numberFormat.format(tra010['cae_anual'] ?? 0)} CAEs/año',
          bold: true),
        _buildDetailRow('Valor Anual', 
          '€${numberFormat.format(tra010['eur_anual_min'] ?? 0)} - €${numberFormat.format(tra010['eur_anual_max'] ?? 0)}',
          valueColor: Colors.purple.shade700,
          bold: true),
        _buildDetailRow('Detalles', tra010['notas'] ?? ''),
      ]);
    }
    
    widgets.addAll([
      const Divider(height: 24),
      _buildDetailRow('Fuente', 'BOE-A-2024-23732 | Precio CAE: €58-€72 (dic 2025)', 
        valueColor: Colors.grey.shade600),
    ]);
    
    return _buildDetailSection('💰 Cálculo CAE (Certificados de Ahorro Energético)', widgets);
  }
}
