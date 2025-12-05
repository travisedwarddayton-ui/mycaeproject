import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:intl/intl.dart';
import '../models/itv_record.dart';

/// PDF report generation service
class PdfReportService {
  static Future<Uint8List> generateReport(List<ITVRecord> records) async {
    final pdf = pw.Document();
    final dateFormat = DateFormat('dd/MM/yyyy');
    final numberFormat = NumberFormat('#,##0', 'es_ES');
    
    // Calculate totals
    final elegibleCount = records.where((r) => r.elegible).length;
    final totalKmNac = records.where((r) => r.elegible).fold<int>(0, (sum, r) => sum + r.kmNac);
    
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: pw.EdgeInsets.all(20),
        build: (context) => [
          // Header
          pw.Header(
            level: 0,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'CAE Express TRA020',
                  style: pw.TextStyle(
                    fontSize: 24,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.blue900,
                  ),
                ),
                pw.SizedBox(height: 5),
                pw.Text(
                  'Análisis de Vehículos para Certificados de Ahorro Energético',
                  style: pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  'Fecha de generación: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}',
                  style: pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
                ),
                pw.Divider(thickness: 2, color: PdfColors.blue900),
              ],
            ),
          ),
          
          pw.SizedBox(height: 20),
          
          // Summary section
          pw.Container(
            padding: pw.EdgeInsets.all(15),
            decoration: pw.BoxDecoration(
              color: PdfColors.blue50,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: PdfColors.blue900, width: 2),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                _buildSummaryItem('Vehículos procesados', records.length.toString()),
                _buildSummaryItem('Vehículos elegibles', elegibleCount.toString()),
                _buildSummaryItem('Suma km nac anuales', '${numberFormat.format(totalKmNac)} km'),
              ],
            ),
          ),
          
          pw.SizedBox(height: 20),
          
          // Table
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400),
            columnWidths: {
              0: pw.FixedColumnWidth(60),  // Matrícula
              1: pw.FixedColumnWidth(65),  // Fecha penúltima
              2: pw.FixedColumnWidth(55),  // km penúltima
              3: pw.FixedColumnWidth(65),  // Fecha última
              4: pw.FixedColumnWidth(55),  // km última
              5: pw.FixedColumnWidth(40),  // Días
              6: pw.FixedColumnWidth(45),  // km ITV
              7: pw.FixedColumnWidth(50),  // km 1 año
              8: pw.FixedColumnWidth(40),  // km int
              9: pw.FixedColumnWidth(50),  // km nac
              10: pw.FixedColumnWidth(150), // Comentarios
              11: pw.FixedColumnWidth(60),  // Estado
            },
            children: [
              // Header row
              pw.TableRow(
                decoration: pw.BoxDecoration(color: PdfColors.blue900),
                children: [
                  _buildHeaderCell('Matrícula'),
                  _buildHeaderCell('Fecha\npenúltima'),
                  _buildHeaderCell('Lectura km\npenúltima'),
                  _buildHeaderCell('Fecha\núltima'),
                  _buildHeaderCell('Lectura km\núltima'),
                  _buildHeaderCell('Días\nentre'),
                  _buildHeaderCell('km\nITV'),
                  _buildHeaderCell('km\n1 año'),
                  _buildHeaderCell('km\nint'),
                  _buildHeaderCell('km\nnac'),
                  _buildHeaderCell('Comentarios'),
                  _buildHeaderCell('Estado'),
                ],
              ),
              
              // Data rows
              ...records.map((record) {
                return pw.TableRow(
                  decoration: pw.BoxDecoration(
                    color: record.elegible ? PdfColors.green50 : PdfColors.red50,
                  ),
                  children: [
                    _buildDataCell(record.matricula),
                    _buildDataCell(record.fechaPenultima != null ? dateFormat.format(record.fechaPenultima!) : ''),
                    _buildDataCell(record.kmPenultima != null ? numberFormat.format(record.kmPenultima!) : '', align: pw.TextAlign.right),
                    _buildDataCell(record.fechaUltima != null ? dateFormat.format(record.fechaUltima!) : ''),
                    _buildDataCell(record.kmUltima != null ? numberFormat.format(record.kmUltima!) : '', align: pw.TextAlign.right),
                    _buildDataCell(record.diasEntre?.toString() ?? '', align: pw.TextAlign.right),
                    _buildDataCell(record.kmItv != null ? numberFormat.format(record.kmItv!) : '', align: pw.TextAlign.right),
                    _buildDataCell(record.km1Anio != null ? numberFormat.format(record.km1Anio!) : '', align: pw.TextAlign.right),
                    _buildDataCell(numberFormat.format(record.kmInt), align: pw.TextAlign.right),
                    _buildDataCell(numberFormat.format(record.kmNac), align: pw.TextAlign.right),
                    _buildDataCell(record.comentarios, fontSize: 7),
                    _buildDataCell(record.elegible ? 'Elegible' : 'No elegible'),
                  ],
                );
              }),
            ],
          ),
          
          pw.SizedBox(height: 20),
          
          // Footer notes
          pw.Container(
            padding: pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(5),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Notas:',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
                ),
                pw.SizedBox(height: 5),
                pw.Text(
                  '• Este informe ha sido generado automáticamente por CAE Express TRA020',
                  style: pw.TextStyle(fontSize: 9),
                ),
                pw.Text(
                  '• Los vehículos elegibles cumplen con los criterios de titularidad (≥14 meses), dos ITV favorables crecientes, y sin bajas post-2023',
                  style: pw.TextStyle(fontSize: 9),
                ),
                pw.Text(
                  '• El campo "km int" puede editarse manualmente si se dispone de datos de tacógrafo',
                  style: pw.TextStyle(fontSize: 9),
                ),
              ],
            ),
          ),
        ],
        footer: (context) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: pw.EdgeInsets.only(top: 10),
          child: pw.Text(
            'Página ${context.pageNumber} de ${context.pagesCount}',
            style: pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
        ),
      ),
    );
    
    return pdf.save();
  }
  
  static pw.Widget _buildSummaryItem(String label, String value) {
    return pw.Column(
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
        ),
        pw.SizedBox(height: 5),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 18,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.blue900,
          ),
        ),
      ],
    );
  }
  
  static pw.Widget _buildHeaderCell(String text) {
    return pw.Container(
      padding: pw.EdgeInsets.all(5),
      alignment: pw.Alignment.center,
      child: pw.Text(
        text,
        style: pw.TextStyle(
          color: PdfColors.white,
          fontWeight: pw.FontWeight.bold,
          fontSize: 8,
        ),
        textAlign: pw.TextAlign.center,
      ),
    );
  }
  
  static pw.Widget _buildDataCell(String text, {double fontSize = 8, pw.TextAlign align = pw.TextAlign.left}) {
    return pw.Container(
      padding: pw.EdgeInsets.all(4),
      alignment: align == pw.TextAlign.right ? pw.Alignment.centerRight : pw.Alignment.centerLeft,
      child: pw.Text(
        text,
        style: pw.TextStyle(fontSize: fontSize),
        textAlign: align,
      ),
    );
  }
}
