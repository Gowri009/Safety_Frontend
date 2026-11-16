import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import '../../../services/app_toast.dart';

class LoaPdfGenerator {
  static Future<void> generateAndDownload(BuildContext context, dynamic item) async {
    try {
      final pdf = pw.Document();

      // Extract details safely
      final appointeeName = (item.appointeeName ?? 'Appointee').toString();
      final jobTitle = (item.jobTitle ?? 'Officer').toString();
      final siteName = (item.siteName ?? 'Main Site').toString();
      final projectName = (item.projectName ?? 'Project').toString();
      final clientName = (item.clientName ?? 'Client').toString();
      final email = (item.email ?? '–').toString();
      final id = (item.id ?? 'LOA-${DateTime.now().millisecondsSinceEpoch}').toString();
      final status = (item.status ?? 'Active').toString().toUpperCase();

      final effDate = item.effectiveDate != null
          ? '${item.effectiveDate.year}-${item.effectiveDate.month.toString().padLeft(2, '0')}-${item.effectiveDate.day.toString().padLeft(2, '0')}'
          : '–';
      final expDate = item.expiryDate != null
          ? '${item.expiryDate.year}-${item.expiryDate.month.toString().padLeft(2, '0')}-${item.expiryDate.day.toString().padLeft(2, '0')}'
          : '–';

      final designations = (item.designations is List)
          ? (item.designations as List).map((e) => e.toString()).toList()
          : <String>['Safety Supervisor'];

      final uploadedDocs = (item.uploadedDocs is List)
          ? (item.uploadedDocs as List).map((e) => e.toString()).toList()
          : <String>[];

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(36),
          build: (pw.Context pwContext) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // Top Header Banner
                pw.Container(
                  padding: const pw.EdgeInsets.only(bottom: 12),
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(
                      bottom: pw.BorderSide(color: PdfColors.blueGrey800, width: 2),
                    ),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'LETTER OF APPOINTMENT',
                            style: pw.TextStyle(
                              fontSize: 20,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.blueGrey900,
                            ),
                          ),
                          pw.SizedBox(height: 3),
                          pw.Text(
                            'Workplace Safety & Health (WSH) Statutory Appointment',
                            style: const pw.TextStyle(
                              fontSize: 10,
                              color: PdfColors.blueGrey600,
                            ),
                          ),
                        ],
                      ),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: pw.BoxDecoration(
                          color: status == 'ACTIVE' ? PdfColors.green50 : PdfColors.orange50,
                          borderRadius: pw.BorderRadius.circular(6),
                          border: pw.Border.all(
                            color: status == 'ACTIVE' ? PdfColors.green700 : PdfColors.orange700,
                            width: 1,
                          ),
                        ),
                        child: pw.Text(
                          status,
                          style: pw.TextStyle(
                            fontSize: 11,
                            fontWeight: pw.FontWeight.bold,
                            color: status == 'ACTIVE' ? PdfColors.green800 : PdfColors.orange800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                pw.SizedBox(height: 12),

                // Meta Info Table
                pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey100,
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text('Ref No: $id', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
                      pw.Text('Issued: $effDate', style: const pw.TextStyle(fontSize: 9.5)),
                      pw.Text('Valid Until: $expDate', style: const pw.TextStyle(fontSize: 9.5)),
                    ],
                  ),
                ),

                pw.SizedBox(height: 14),

                // Section 1: Project & Site Details
                _buildPdfSectionHeader('PROJECT & SITE DETAILS'),
                pw.SizedBox(height: 6),
                _buildPdfGrid([
                  ['Project Name:', projectName],
                  ['Site / Location:', siteName],
                  ['Client / Developer:', clientName],
                ]),

                pw.SizedBox(height: 14),

                // Section 2: Appointee Information
                _buildPdfSectionHeader('APPOINTEE INFORMATION'),
                pw.SizedBox(height: 6),
                _buildPdfGrid([
                  ['Appointee Name:', appointeeName],
                  ['Designation / Title:', jobTitle],
                  ['Official Email:', email],
                ]),

                pw.SizedBox(height: 14),

                // Section 3: Appointed Statutory Functions
                _buildPdfSectionHeader('STATUTORY FUNCTIONS & ROLES'),
                pw.SizedBox(height: 6),
                pw.Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: designations.map((d) {
                    return pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: pw.BoxDecoration(
                        color: PdfColors.blue50,
                        borderRadius: pw.BorderRadius.circular(4),
                        border: pw.Border.all(color: PdfColors.blue300, width: 0.8),
                      ),
                      child: pw.Text(
                        '•  $d',
                        style: pw.TextStyle(
                          fontSize: 9.5,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.blue900,
                        ),
                      ),
                    );
                  }).toList(),
                ),

                pw.SizedBox(height: 14),

                // Section 4: Declarations & Duties
                _buildPdfSectionHeader('APPOINTMENT DECLARATION & TERMS'),
                pw.SizedBox(height: 6),
                _buildBulletPoint('1. Strictly comply with Singapore Workplace Safety & Health Act (WSHA) Cap. 354A.'),
                _buildBulletPoint('2. Ensure thorough inspection, hazard identification, and risk control measures on site.'),
                _buildBulletPoint('3. Maintain timely accident reporting and statutory safety records.'),

                if (uploadedDocs.isNotEmpty) ...[
                  pw.SizedBox(height: 10),
                  pw.Text(
                    'Supporting Documents: ${uploadedDocs.join(", ")}',
                    style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
                  ),
                ],

                pw.Spacer(),

                // Sign-off / Digital Stamp Box
                pw.Container(
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey50,
                    border: pw.Border.all(color: PdfColors.grey300),
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'OFFICIALLY APPOINTED & CONFIRMED',
                            style: pw.TextStyle(
                              fontSize: 9,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.blueGrey800,
                            ),
                          ),
                          pw.SizedBox(height: 3),
                          pw.Text('Authorized Signatory: Company Admin', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                          pw.Text('Appointed Appointee: $appointeeName', style: const pw.TextStyle(fontSize: 8.5)),
                          pw.Text('Signed electronically under WSH statutory framework', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
                        ],
                      ),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(color: PdfColors.green700, width: 1.5),
                          borderRadius: pw.BorderRadius.circular(6),
                        ),
                        child: pw.Column(
                          children: [
                            pw.Text('DIGITALLY SIGNED', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.green800)),
                            pw.Text('VERIFIED & ACTIVE', style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.green700)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      );

      final pdfBytes = await pdf.save();
      final safeName = appointeeName.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final fileName = 'LOA_${safeName}_${DateTime.now().millisecondsSinceEpoch}.pdf';

      String savedPath = '';

      // Save to phone's public Downloads folder or App Documents
      try {
        Directory? targetDir;
        if (Platform.isAndroid) {
          final downloadDir = Directory('/storage/emulated/0/Download');
          if (downloadDir.existsSync()) {
            targetDir = downloadDir;
          }
        }
        targetDir ??= await getExternalStorageDirectory();
        targetDir ??= await getApplicationDocumentsDirectory();

        final savedFile = File('${targetDir.path}/$fileName');
        await savedFile.writeAsBytes(pdfBytes);
        savedPath = savedFile.path;
      } catch (_) {
        final docsDir = await getApplicationDocumentsDirectory();
        final fallbackFile = File('${docsDir.path}/$fileName');
        await fallbackFile.writeAsBytes(pdfBytes);
        savedPath = fallbackFile.path;
      }

      if (context.mounted) {
        showDialog(
          context: context,
          builder: (dialogCtx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 24),
                const SizedBox(width: 8),
                Text(
                  'PDF Downloaded',
                  style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Letter of Appointment has been generated and saved successfully to your device.',
                  style: GoogleFonts.outfit(fontSize: 13.5, color: const Color(0xFF475569)),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.picture_as_pdf_rounded, color: Color(0xFFEF4444), size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          fileName,
                          style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF0F172A)),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                if (savedPath.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Saved at: $savedPath',
                    style: GoogleFonts.outfit(fontSize: 11, color: const Color(0xFF94A3B8)),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: Text('Close', style: GoogleFonts.outfit(fontWeight: FontWeight.w700, color: const Color(0xFF2563EB))),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        AppToast.error(context, 'Failed to generate PDF: $e');
      }
    }
  }

  static pw.Widget _buildPdfSectionHeader(String title) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 2),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: PdfColors.blueGrey300, width: 0.8),
        ),
      ),
      child: pw.Text(
        title,
        style: pw.TextStyle(
          fontSize: 10,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.blueGrey800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  static pw.Widget _buildPdfGrid(List<List<String>> rows) {
    return pw.Column(
      children: rows.map((r) {
        return pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 3),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.SizedBox(
                width: 120,
                child: pw.Text(
                  r[0],
                  style: pw.TextStyle(
                    fontSize: 9,
                    color: PdfColors.grey700,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.Expanded(
                child: pw.Text(
                  r[1],
                  style: const pw.TextStyle(fontSize: 9, color: PdfColors.black),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  static pw.Widget _buildBulletPoint(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 3),
      child: pw.Text(
        text,
        style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey800),
      ),
    );
  }
}
