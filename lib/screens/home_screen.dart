import 'dart:typed_data';
import 'dart:html' show document, AnchorElement;
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb, kDebugMode;
import '../models/itv_data.dart';
import '../models/cae_result.dart';
import '../services/pdf_extractor_service.dart';
import '../services/cae_validator_service.dart';
import '../services/demo_data_service.dart';
import '../widgets/file_drop_zone.dart';
import '../widgets/results_table.dart';
import '../widgets/eligibility_rules_panel.dart';
import '../widgets/summary_card.dart';
import '../services/export_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final PDFExtractorService _pdfExtractor = PDFExtractorService();
  final CAEValidatorService _caeValidator = CAEValidatorService();
  final ExportService _exportService = ExportService();
  
  List<CAEResult> _results = [];
  bool _isProcessing = false;
  String? _errorMessage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totalElegibles = _caeValidator.countEligible(_results);
    final totalValorCAE = _caeValidator.calculateTotalCAE(_results);
    final totalPago = _caeValidator.calculateTotalPayout(_results);

    return Scaffold(
      appBar: AppBar(
        title: const Text('CAE Express Web - MVP'),
        centerTitle: false,
        actions: [
          if (_results.isNotEmpty) ...[
            IconButton(
              icon: const Icon(Icons.picture_as_pdf),
              tooltip: 'Exportar a PDF',
              onPressed: _exportToPDF,
            ),
            IconButton(
              icon: const Icon(Icons.table_chart),
              tooltip: 'Exportar a CSV',
              onPressed: _exportToCSV,
            ),
            const SizedBox(width: 8),
          ],
          IconButton(
            icon: Icon(
              theme.brightness == Brightness.dark
                  ? Icons.light_mode
                  : Icons.dark_mode,
            ),
            tooltip: 'Cambiar tema',
            onPressed: () {
              // Theme toggle will be handled by parent
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Text(
                  'Analizador de Elegibilidad CAE 2025-2026',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Sube informes ITV en formato PDF para verificar elegibilidad CAE',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                  textAlign: TextAlign.center,
                ),
                
                const SizedBox(height: 32),
                
                // Error message
                if (_errorMessage != null)
                  Card(
                    color: theme.colorScheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        children: [
                          Icon(
                            Icons.error_outline,
                            color: theme.colorScheme.onErrorContainer,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: TextStyle(
                                color: theme.colorScheme.onErrorContainer,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(() => _errorMessage = null),
                            color: theme.colorScheme.onErrorContainer,
                          ),
                        ],
                      ),
                    ),
                  ),
                
                if (_errorMessage != null) const SizedBox(height: 16),
                
                // File drop zone
                FileDropZone(
                  onFilesSelected: _processFiles,
                  isProcessing: _isProcessing,
                ),
                
                const SizedBox(height: 24),
                
                // Demo button
                OutlinedButton.icon(
                  onPressed: _isProcessing ? null : _loadSampleFiles,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Cargar PDFs de ejemplo (demo)'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
                
                const SizedBox(height: 32),
                
                // Eligibility rules explanation
                const EligibilityRulesPanel(),
                
                const SizedBox(height: 32),
                
                // Results section
                if (_results.isNotEmpty) ...[
                  // Summary cards
                  SummaryCard(
                    totalVehiculos: _results.length,
                    totalElegibles: totalElegibles,
                    totalValorCAE: totalValorCAE,
                    totalPago: totalPago,
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // Results table
                  ResultsTable(results: _results),
                ],
                
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Process uploaded PDF files
  Future<void> _processFiles(List<PlatformFile> files) async {
    print('📂 ===== PROCESSING ${files.length} PDF FILE(S) =====');
    
    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      final List<ITVData> extractedData = [];
      int successCount = 0;
      int failCount = 0;
      
      for (final file in files) {
        print('📄 Processing file: ${file.name}');
        print('   File size: ${file.size} bytes');
        print('   Has bytes: ${file.bytes != null}');
        
        if (file.bytes == null) {
          print('⚠️  Skipping ${file.name} - no bytes available');
          failCount++;
          continue;
        }
        
        print('🔄 Calling PDF extractor for ${file.name}...');
        final itvData = await _pdfExtractor.extractFromPDF(
          file.bytes!,
          file.name,
        );
        print('🔄 Extractor returned: ${itvData != null ? "SUCCESS" : "NULL"}');
        
        if (itvData != null) {
          extractedData.add(itvData);
          successCount++;
        } else {
          failCount++;
          if (kDebugMode) {
            debugPrint('⚠️ No se pudo extraer datos de: ${file.name}');
          }
        }
      }
      
      if (extractedData.isEmpty) {
        setState(() {
          _errorMessage = 'No se pudieron extraer datos de los PDFs seleccionados. '
              'Asegúrate de que sean informes ITV válidos en español con los campos requeridos '
              '(Matrícula, Bastidor, MMA, Resultado).';
          _isProcessing = false;
        });
        return;
      }
      
      // Validate eligibility
      final results = _caeValidator.validateBatch(extractedData);
      
      setState(() {
        _results = results;
        _isProcessing = false;
      });
      
      // Show success message
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✓ $successCount PDFs analizados correctamente${failCount > 0 ? ' ($failCount fallidos)' : ''}'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (e) {
      setState(() {
        _errorMessage = 'Error procesando archivos: $e';
        _isProcessing = false;
      });
    }
  }

  /// Load sample PDF files from assets
  /// NOTE: For this MVP, we use demo data instead of actual PDF parsing
  /// In production, replace DemoDataService with proper PDF extraction
  Future<void> _loadSampleFiles() async {
    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      // Simulate processing delay for better UX
      await Future.delayed(const Duration(milliseconds: 800));
      
      // Get demo data that matches the 8 sample PDFs
      final extractedData = DemoDataService.getDemoData();
      
      // Validate eligibility
      final results = _caeValidator.validateBatch(extractedData);
      
      setState(() {
        _results = results;
        _isProcessing = false;
      });
      
      // Show success message
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('✓ 8 informes ITV analizados correctamente'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      setState(() {
        _errorMessage = 'Error cargando ejemplos: $e';
        _isProcessing = false;
      });
    }
  }

  /// Export results to PDF
  Future<void> _exportToPDF() async {
    try {
      final totalElegibles = _caeValidator.countEligible(_results);
      final totalValorCAE = _caeValidator.calculateTotalCAE(_results);
      final totalPago = _caeValidator.calculateTotalPayout(_results);
      
      final pdfBytes = await _exportService.exportToPDF(
        _results,
        totalElegibles: totalElegibles,
        totalValorCAE: totalValorCAE,
        totalPago: totalPago,
      );
      
      // Download file
      _downloadFile(
        pdfBytes,
        'informe_cae_${DateTime.now().millisecondsSinceEpoch}.pdf',
        'application/pdf',
      );
      
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✓ PDF generado correctamente')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error generando PDF: $e')),
      );
    }
  }

  /// Export results to CSV
  Future<void> _exportToCSV() async {
    try {
      final csv = _exportService.exportToCSV(_results);
      final bytes = Uint8List.fromList(csv.codeUnits);
      
      _downloadFile(
        bytes,
        'resultados_cae_${DateTime.now().millisecondsSinceEpoch}.csv',
        'text/csv',
      );
      
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✓ CSV generado correctamente')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error generando CSV: $e')),
      );
    }
  }

  /// Download file (web-compatible)
  void _downloadFile(Uint8List bytes, String filename, String mimeType) {
    if (kIsWeb) {
      // Web download using anchor element
      final blob = bytes;
      final url = Uri.dataFromBytes(blob, mimeType: mimeType).toString();
      
      // Create anchor and trigger download
      // ignore: avoid_web_libraries_in_flutter
      final anchor = document.createElement('a') as AnchorElement
        ..href = url
        ..download = filename
        ..style.display = 'none';
      
      document.body?.children.add(anchor);
      anchor.click();
      document.body?.children.remove(anchor);
      
      // Revoke URL after download
      // URL.revokeObjectURL is not available in dart:html, so we skip it
    }
  }
}
