import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import '../models/itv_record.dart';

/// Excel export service - generates .xlsx identical to verifier's TRA020 template
class ExcelExportService {
  /// Generate Excel file with exact TRA020 table format
  static Future<Uint8List> generateExcel(List<ITVRecord> records) async {
    final excel = Excel.createExcel();
    final sheet = excel['TRA020'];
    
    // Remove default sheet
    excel.delete('Sheet1');
    
    // Set column widths
    sheet.setColumnWidth(0, 12);  // Matrícula
    sheet.setColumnWidth(1, 16);  // Fecha penúltima
    sheet.setColumnWidth(2, 18);  // Lectura km penúltima
    sheet.setColumnWidth(3, 16);  // Fecha última
    sheet.setColumnWidth(4, 18);  // Lectura km última
    sheet.setColumnWidth(5, 12);  // Días entre
    sheet.setColumnWidth(6, 12);  // km ITV
    sheet.setColumnWidth(7, 12);  // km 1 año
    sheet.setColumnWidth(8, 12);  // km int
    sheet.setColumnWidth(9, 12);  // km nac
    sheet.setColumnWidth(10, 50); // Comentarios
    sheet.setColumnWidth(11, 15); // Estado
    
    // Header row with styling
    final headerStyle = CellStyle(
      bold: true,
      backgroundColorHex: ExcelColor.blue,
      fontColorHex: ExcelColor.white,
      horizontalAlign: HorizontalAlign.Center,
      verticalAlign: VerticalAlign.Center,
    );
    
    final headers = [
      'Matrícula',
      'Fecha penúltima',
      'Lectura km penúltima',
      'Fecha última',
      'Lectura km última',
      'Días entre',
      'km ITV',
      'km 1 año',
      'km int',
      'km nac',
      'Comentarios',
      'Estado',
    ];
    
    for (int i = 0; i < headers.length; i++) {
      final cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0));
      cell.value = TextCellValue(headers[i]);
      cell.cellStyle = headerStyle;
    }
    
    // Data rows
    final dateFormat = DateFormat('dd/MM/yyyy');
    
    for (int i = 0; i < records.length; i++) {
      final record = records[i];
      final rowIndex = i + 1;
      
      // Green for eligible, red for not eligible
      final rowStyle = CellStyle(
        backgroundColorHex: record.elegible 
            ? ExcelColor.green
            : ExcelColor.red,
      );
      
      // Column 1: Matrícula
      _setCell(sheet, rowIndex, 0, record.matricula, rowStyle);
      
      // Column 2: Fecha penúltima
      _setCell(sheet, rowIndex, 1, 
          record.fechaPenultima != null ? dateFormat.format(record.fechaPenultima!) : '',
          rowStyle);
      
      // Column 3: Lectura km penúltima
      _setCell(sheet, rowIndex, 2, 
          record.kmPenultima != null ? record.kmPenultima.toString() : '',
          rowStyle);
      
      // Column 4: Fecha última
      _setCell(sheet, rowIndex, 3,
          record.fechaUltima != null ? dateFormat.format(record.fechaUltima!) : '',
          rowStyle);
      
      // Column 5: Lectura km última
      _setCell(sheet, rowIndex, 4,
          record.kmUltima != null ? record.kmUltima.toString() : '',
          rowStyle);
      
      // Column 6: Días entre
      _setCell(sheet, rowIndex, 5,
          record.diasEntre != null ? record.diasEntre.toString() : '',
          rowStyle);
      
      // Column 7: km ITV
      _setCell(sheet, rowIndex, 6,
          record.kmItv != null ? record.kmItv.toString() : '',
          rowStyle);
      
      // Column 8: km 1 año
      _setCell(sheet, rowIndex, 7,
          record.km1Anio != null ? record.km1Anio.toString() : '',
          rowStyle);
      
      // Column 9: km int
      _setCell(sheet, rowIndex, 8, record.kmInt.toString(), rowStyle);
      
      // Column 10: km nac
      _setCell(sheet, rowIndex, 9, record.kmNac.toString(), rowStyle);
      
      // Column 11: Comentarios
      _setCell(sheet, rowIndex, 10, record.comentarios, rowStyle);
      
      // Column 12: Estado
      _setCell(sheet, rowIndex, 11, 
          record.elegible ? 'Elegible' : 'No elegible',
          rowStyle);
    }
    
    // Add totals row
    final totalRowIndex = records.length + 2;
    final totalStyle = CellStyle(
      bold: true,
      backgroundColorHex: ExcelColor.yellow,
    );
    
    _setCell(sheet, totalRowIndex, 0, 'TOTALES', totalStyle);
    
    // Calculate totals
    final elegibleCount = records.where((r) => r.elegible).length;
    final totalKmNac = records.where((r) => r.elegible).fold<int>(0, (sum, r) => sum + r.kmNac);
    
    _setCell(sheet, totalRowIndex, 9, totalKmNac.toString(), totalStyle);
    _setCell(sheet, totalRowIndex, 11, '$elegibleCount elegibles de ${records.length}', totalStyle);
    
    // Generate bytes
    final bytes = excel.encode();
    return Uint8List.fromList(bytes!);
  }
  
  static void _setCell(Sheet sheet, int row, int col, String value, CellStyle style) {
    final cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row));
    cell.value = TextCellValue(value);
    cell.cellStyle = style;
  }
}
