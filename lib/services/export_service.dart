import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import '../models/cae_result.dart';

/// Service for exporting CAE results to PDF and CSV formats
class ExportService {
  final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');
  final NumberFormat _currencyFormat = NumberFormat.currency(
    locale: 'es_ES',
    symbol: '€',
    decimalDigits: 2,
  );

  /// Export results to PDF report
  Future<Uint8List> exportToPDF(List<CAEResult> results, {
    required int totalElegibles,
    required double totalValorCAE,
    required double totalPago,
  }) async {
    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return [
            // Header
            pw.Header(
              level: 0,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'CAE Express Web - Informe de Elegibilidad',
                    style: pw.TextStyle(
                      fontSize: 24,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 8),
                  pw.Text(
                    'Generado el ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}',
                    style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
                  ),
                ],
              ),
            ),
            
            pw.SizedBox(height: 20),
            
            // Summary section
            pw.Container(
              padding: const pw.EdgeInsets.all(16),
              decoration: pw.BoxDecoration(
                color: PdfColors.blue50,
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'RESUMEN EJECUTIVO',
                    style: pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.blue900,
                    ),
                  ),
                  pw.SizedBox(height: 12),
                  _buildSummaryRow('Total vehículos analizados:', '${results.length}'),
                  _buildSummaryRow('Vehículos elegibles:', '$totalElegibles'),
                  _buildSummaryRow('Vehículos no elegibles:', '${results.length - totalElegibles}'),
                  pw.Divider(color: PdfColors.blue200, thickness: 1),
                  _buildSummaryRow(
                    'Valor total CAE estimado:',
                    _currencyFormat.format(totalValorCAE),
                    bold: true,
                  ),
                  _buildSummaryRow(
                    'Pago al transportista (90%):',
                    _currencyFormat.format(totalPago),
                    bold: true,
                    color: PdfColors.green800,
                  ),
                ],
              ),
            ),
            
            pw.SizedBox(height: 24),
            
            // Results table
            pw.Text(
              'DETALLE DE VEHÍCULOS',
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            
            pw.SizedBox(height: 12),
            
            // Table
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 10,
              ),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.grey300,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              cellHeight: 30,
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.center,
                2: pw.Alignment.centerRight,
                3: pw.Alignment.centerLeft,
                4: pw.Alignment.center,
                5: pw.Alignment.centerRight,
                6: pw.Alignment.centerRight,
              },
              headers: [
                'Matrícula',
                'Fecha ITV',
                'MMA (kg)',
                'Tipo',
                'Estado',
                'Valor CAE',
                'Pago 90%',
              ],
              data: results.map((result) {
                return [
                  result.matricula,
                  result.fechaInspeccion != null
                      ? _dateFormat.format(result.fechaInspeccion!)
                      : 'N/A',
                  result.mma.toString(),
                  result.tipoVehiculo,
                  result.esElegible ? '✓ Elegible' : '✗ No elegible',
                  result.esElegible
                      ? _currencyFormat.format(result.valorCAEEstimado)
                      : '-',
                  result.esElegible
                      ? _currencyFormat.format(result.pagoTransportista)
                      : '-',
                ];
              }).toList(),
            ),
            
            // Ineligible reasons (if any)
            if (results.any((r) => !r.esElegible)) ...[
              pw.SizedBox(height: 24),
              pw.Text(
                'RAZONES DE NO ELEGIBILIDAD',
                style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 8),
              ...results.where((r) => !r.esElegible).map((result) {
                return pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 4),
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('• ', style: const pw.TextStyle(fontSize: 10)),
                      pw.Expanded(
                        child: pw.Text(
                          '${result.matricula}: ${result.razonNoElegible}',
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
            
            // Footer note
            pw.SizedBox(height: 24),
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: PdfColors.grey100,
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Text(
                'NOTA: Los valores CAE son estimaciones basadas en datos históricos. Los valores finales pueden variar. '
                'Este informe es orientativo y no constituye garantía de pago.',
                style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
              ),
            ),
          ];
        },
      ),
    );

    return pdf.save();
  }

  /// Export results to CSV format
  String exportToCSV(List<CAEResult> results) {
    final List<List<String>> rows = [
      // Headers
      [
        'Matrícula',
        'Bastidor/VIN',
        'Fecha ITV',
        'MMA (kg)',
        'Tipo Vehículo',
        'Resultado ITV',
        'Elegible',
        'Razón No Elegible',
        'Valor CAE (€)',
        'Pago Transportista (€)',
      ],
      // Data rows
      ...results.map((result) => [
        result.matricula,
        result.bastidor,
        result.fechaInspeccion != null
            ? _dateFormat.format(result.fechaInspeccion!)
            : 'N/A',
        result.mma.toString(),
        result.tipoVehiculo,
        result.resultado,
        result.esElegible ? 'SÍ' : 'NO',
        result.razonNoElegible,
        result.valorCAEEstimado.toStringAsFixed(2),
        result.pagoTransportista.toStringAsFixed(2),
      ]),
    ];

    return const ListToCsvConverter().convert(rows);
  }

  /// Helper to build summary row in PDF
  pw.Widget _buildSummaryRow(String label, String value, {bool bold = false, PdfColor? color}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: color ?? PdfColors.black,
            ),
          ),
        ],
      ),
    );
  }
}
