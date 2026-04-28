import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';

class PDFExportService {
  static Future<void> exportReportToPDF({
    required String reportName,
    required String naturalQuery,
    required String sqlQuery,
    required String explanation,
    required List<Map<String, dynamic>> results,
  }) async {
    // Initialize date formatting for English locale
    await initializeDateFormatting('en_US', null);

    final pdf = pw.Document();
    final now = DateTime.now();
    final dateFormat = DateFormat('dd.MM.yyyy HH:mm', 'en_US');

    // Load fonts
    final font = await PdfGoogleFonts.robotoRegular();
    final fontBold = await PdfGoogleFonts.robotoBold();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        theme: pw.ThemeData.withFont(
          base: font,
          bold: fontBold,
        ),
        build: (context) => [
          // Header
          pw.Header(
            level: 0,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'SQL IDE Report',
                  style: pw.TextStyle(
                    fontSize: 24,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.green700,
                  ),
                ),
                pw.Text(
                  dateFormat.format(now),
                  style: const pw.TextStyle(
                    fontSize: 12,
                    color: PdfColors.grey700,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 20),

          // Report Name
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColors.green50,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Text(
              reportName,
              style: pw.TextStyle(
                fontSize: 18,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          pw.SizedBox(height: 20),

          // Natural Query Section
          pw.Text(
            'Query:',
            style: pw.TextStyle(
              fontSize: 14,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.green700,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Text(
              naturalQuery,
              style: const pw.TextStyle(fontSize: 12),
            ),
          ),
          pw.SizedBox(height: 20),

          // SQL Query Section
          pw.Text(
            'SQL Query:',
            style: pw.TextStyle(
              fontSize: 14,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.green700,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey900,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Text(
              sqlQuery,
              style: pw.TextStyle(
                fontSize: 10,
                color: PdfColors.green300,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          pw.SizedBox(height: 20),

          // Explanation Section
          pw.Text(
            'Explanation:',
            style: pw.TextStyle(
              fontSize: 14,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.green700,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Text(
              explanation,
              style: const pw.TextStyle(fontSize: 12),
            ),
          ),
          pw.SizedBox(height: 20),

          // Results Section
          pw.Text(
            'Results (${results.length} records):',
            style: pw.TextStyle(
              fontSize: 14,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.green700,
            ),
          ),
          pw.SizedBox(height: 12),

          // Results Table
          if (results.isNotEmpty) _buildResultsTable(results),

          // Footer
          pw.SizedBox(height: 30),
          pw.Divider(),
          pw.SizedBox(height: 10),
          pw.Text(
            'Generated by SQL IDE App',
            style: const pw.TextStyle(
              fontSize: 10,
              color: PdfColors.grey600,
            ),
            textAlign: pw.TextAlign.center,
          ),
        ],
      ),
    );

    // Save and download PDF
    await Printing.layoutPdf(
      onLayout: (format) async => pdf.save(),
      name: '${reportName.replaceAll(' ', '_')}_${DateFormat('yyyyMMdd_HHmmss').format(now)}.pdf',
    );
  }

  static pw.Widget _buildResultsTable(List<Map<String, dynamic>> results) {
    if (results.isEmpty) {
      return pw.Text('No data');
    }

    final columns = results.first.keys.toList();
    final maxRows = results.length > 50 ? 50 : results.length;

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
          columnWidths: {
            for (var i = 0; i < columns.length; i++)
              i: const pw.FlexColumnWidth(),
          },
          children: [
            // Header row
            pw.TableRow(
              decoration: const pw.BoxDecoration(
                color: PdfColors.green700,
              ),
              children: columns.map((col) {
                return pw.Container(
                  padding: const pw.EdgeInsets.all(8),
                  child: pw.Text(
                    col,
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.white,
                    ),
                  ),
                );
              }).toList(),
            ),
            // Data rows
            ...results.take(maxRows).map((row) {
              return pw.TableRow(
                children: columns.map((col) {
                  final value = row[col];
                  return pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text(
                      _localizeValue(value),
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                  );
                }).toList(),
              );
            }),
          ],
        ),
        if (results.length > maxRows)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 8),
            child: pw.Text(
              '... and ${results.length - maxRows} more records',
              style: const pw.TextStyle(
                fontSize: 10,
                color: PdfColors.grey600,
              ),
            ),
          ),
      ],
    );
  }

  /// Formats value for display in PDF
  static String _localizeValue(dynamic value) {
    if (value == null) return '';

    // If it's DateTime, format with English locale
    if (value is DateTime) {
      return DateFormat('dd.MM.yyyy', 'en_US').format(value);
    }

    // If it's a string with month name, keep as is (no translation needed)
    if (value is String) {
      return value;
    }

    return value.toString();
  }
}
