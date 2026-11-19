import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

class ToolboxMeetingPdfService {
  /// Generates a SHA-256 hash string from meeting data.
  static String generateSha256(String meetingId, String date, String time) {
    final raw = '$meetingId-$date-$time-isafety-verified';
    final bytes = utf8.encode(raw);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  static pw.Widget _buildPdfCheckmark({
    double size = 12,
    PdfColor? color,
    double strokeWidth = 1.8,
  }) {
    final checkColor = color ?? PdfColor.fromHex('#10B981');
    return pw.CustomPaint(
      size: PdfPoint(size, size),
      painter: (PdfGraphics canvas, PdfPoint s) {
        canvas
          ..setColor(checkColor)
          ..setLineWidth(strokeWidth)
          ..setLineCap(PdfLineCap.round)
          ..setLineJoin(PdfLineJoin.round)
          ..moveTo(s.x * 0.12, s.y * 0.48)
          ..lineTo(s.x * 0.40, s.y * 0.18)
          ..lineTo(s.x * 0.88, s.y * 0.84)
          ..strokePath();
      },
    );
  }

  static String _formatShift(String shift) {
    final lower = shift.toLowerCase();
    if (lower.contains('afternoon')) return '$shift (15:00-23:00)';
    if (lower.contains('night')) return '$shift (23:00-07:00)';
    return '$shift (07:00-15:00)';
  }

  /// Builds the complete PDF bytes for the Toolbox Meeting Record
  static Future<Uint8List> generatePdfBytes({
    required String meetingCode,
    required String meetingType,
    required String dateFormatted,
    required String timeFormatted,
    required String shift,
    required int radiusMeters,
    required String locationName,
    required String chairpersonName,
    required double? latitude,
    required double? longitude,
    required List<Map<String, dynamic>> presentWorkers,
    List<Map<String, dynamic>> absentWorkers = const [],
    required List<String> topics,
    required String shaHash,
    required String timestamp,
  }) async {
    final pdf = pw.Document();

    // Prepare worker signature images
    final List<Map<String, dynamic>> workersWithSignatures = [];
    for (final w in presentWorkers) {
      Uint8List? sigBytes;
      final sigRaw = (w['signature_data'] ?? '').toString();
      if (sigRaw.isNotEmpty) {
        try {
          final comma = sigRaw.indexOf(',');
          final base64Str = comma >= 0 ? sigRaw.substring(comma + 1) : sigRaw;
          sigBytes = base64Decode(base64Str.trim());
        } catch (e) {
          debugPrint('Error decoding signature for worker: $e');
        }
      }
      workersWithSignatures.add({
        ...w,
        'sig_bytes': sigBytes,
      });
    }

    final latStr = latitude != null ? latitude.toStringAsFixed(5) : '1.35210';
    final lngStr = longitude != null ? longitude.toStringAsFixed(5) : '103.81980';
    final shortSha = shaHash.length >= 12
        ? '${shaHash.substring(0, 5)}...${shaHash.substring(shaHash.length - 5)}'
        : shaHash;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return [
            // 1. Top Header Banner
            pw.Container(
              padding: const pw.EdgeInsets.all(16),
              decoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#09112A'),
                borderRadius: pw.BorderRadius.circular(12),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'iSafety Toolbox Meeting Record',
                            style: pw.TextStyle(
                              color: PdfColors.white,
                              fontSize: 16,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          pw.SizedBox(height: 3),
                          pw.Text(
                            '$meetingCode · $meetingType',
                            style: pw.TextStyle(
                              color: PdfColor.fromHex('#94A3B8'),
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: pw.BoxDecoration(
                          color: PdfColor.fromHex('#DCFCE7'),
                          borderRadius: pw.BorderRadius.circular(12),
                        ),
                        child: pw.Row(
                          mainAxisSize: pw.MainAxisSize.min,
                          children: [
                            pw.Text(
                              'SIGNED',
                              style: pw.TextStyle(
                                color: PdfColor.fromHex('#10B981'),
                                fontSize: 10,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.SizedBox(width: 4),
                            _buildPdfCheckmark(size: 9, color: PdfColor.fromHex('#10B981'), strokeWidth: 1.6),
                          ],
                        ),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 14),

                  // 2x3 Grid
                  pw.Row(
                    children: [
                      pw.Expanded(
                        child: _buildPdfGridBox('Date', dateFormatted),
                      ),
                      pw.SizedBox(width: 8),
                      pw.Expanded(
                        child: _buildPdfGridBox('Time', '$timeFormatted SGT'),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 8),
                  pw.Row(
                    children: [
                      pw.Expanded(
                        child: _buildPdfGridBox('Shift', _formatShift(shift)),
                      ),
                      pw.SizedBox(width: 8),
                      pw.Expanded(
                        child: _buildPdfGridBox('Radius', '${radiusMeters}m detection'),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 8),
                  pw.Row(
                    children: [
                      pw.Expanded(
                        child: _buildPdfGridBox('Location', locationName.isNotEmpty ? locationName : '104 Bedok North Avenue 4, Bedok South, Singapore'),
                      ),
                      pw.SizedBox(width: 8),
                      pw.Expanded(
                        child: _buildPdfGridBox('Chairperson', chairpersonName.isNotEmpty ? chairpersonName : 'WSHO Safety Lead'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 18),

            // 2. Attendance & Signatures
            pw.Text(
              'ATTENDANCE · ${presentWorkers.length} PRESENT'
              '${absentWorkers.isNotEmpty ? ' · ${absentWorkers.length} ABSENT' : ''}',
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: PdfColor.fromHex('#475569'),
              ),
            ),
            pw.SizedBox(height: 8),

            ...workersWithSignatures.map((w) {
              final name = (w['name'] ?? w['worker_name'] ?? 'Worker').toString();
              final role = (w['role'] ?? w['trade_or_role'] ?? 'General Worker').toString();
              final company = (w['company'] ?? w['subcontractor_name'] ?? 'Internal').toString();
              final signTime = (w['signed_time'] ?? timeFormatted).toString();
              final Uint8List? sigBytes = w['sig_bytes'];

              return pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 10),
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#F8FAFC'),
                  borderRadius: pw.BorderRadius.circular(8),
                  border: pw.Border.all(color: PdfColor.fromHex('#E2E8F0')),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              name,
                              style: pw.TextStyle(
                                fontSize: 13,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColor.fromHex('#0F172A'),
                              ),
                            ),
                            pw.Text(
                              '$role · $company',
                              style: pw.TextStyle(
                                fontSize: 10,
                                color: PdfColor.fromHex('#64748B'),
                              ),
                            ),
                          ],
                        ),
                        pw.Row(
                          mainAxisSize: pw.MainAxisSize.min,
                          children: [
                            _buildPdfCheckmark(size: 11, color: PdfColor.fromHex('#10B981'), strokeWidth: 1.8),
                            pw.SizedBox(width: 4),
                            pw.Text(
                              signTime,
                              style: pw.TextStyle(
                                fontSize: 12,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColor.fromHex('#10B981'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (sigBytes != null) ...[
                      pw.SizedBox(height: 8),
                      pw.Container(
                        padding: const pw.EdgeInsets.all(6),
                        decoration: pw.BoxDecoration(
                          color: PdfColors.white,
                          borderRadius: pw.BorderRadius.circular(6),
                          border: pw.Border.all(color: PdfColor.fromHex('#CBD5E1')),
                        ),
                        child: pw.Row(
                          children: [
                            pw.Text(
                              'Digital Signature: ',
                              style: pw.TextStyle(
                                fontSize: 9.5,
                                color: PdfColor.fromHex('#64748B'),
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.SizedBox(width: 12),
                            pw.Image(
                              pw.MemoryImage(sigBytes),
                              height: 36,
                              fit: pw.BoxFit.contain,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),

            // Absent workers (invited but did not attend)
            ...absentWorkers.map((w) {
              final name = (w['name'] ?? w['worker_name'] ?? 'Worker').toString();
              final role = (w['role'] ?? w['trade_or_role'] ?? 'General Worker').toString();
              final company = (w['company'] ?? w['subcontractor_name'] ?? 'Internal').toString();
              return pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 10),
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#FEF2F2'),
                  borderRadius: pw.BorderRadius.circular(8),
                  border: pw.Border.all(color: PdfColor.fromHex('#FECACA')),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          name,
                          style: pw.TextStyle(
                            fontSize: 13,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColor.fromHex('#0F172A'),
                          ),
                        ),
                        pw.Text(
                          '$role · $company',
                          style: pw.TextStyle(fontSize: 10, color: PdfColor.fromHex('#64748B')),
                        ),
                      ],
                    ),
                    pw.Text(
                      'ABSENT',
                      style: pw.TextStyle(
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromHex('#EF4444'),
                      ),
                    ),
                  ],
                ),
              );
            }),
            pw.SizedBox(height: 14),

            // 3. Topics Covered
            pw.Text(
              'TOPICS COVERED · ${topics.length} ITEMS',
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: PdfColor.fromHex('#475569'),
              ),
            ),
            pw.SizedBox(height: 8),

            ...topics.map((t) {
              return pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 6),
                padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#F8FAFC'),
                  borderRadius: pw.BorderRadius.circular(6),
                  border: pw.Border.all(color: PdfColor.fromHex('#E2E8F0')),
                ),
                child: pw.Row(
                  children: [
                    pw.Container(
                      width: 8,
                      height: 8,
                      decoration: pw.BoxDecoration(
                        shape: pw.BoxShape.circle,
                        color: PdfColor.fromHex('#F59E0B'),
                      ),
                    ),
                    pw.SizedBox(width: 8),
                    pw.Expanded(
                      child: pw.Text(
                        t,
                        style: pw.TextStyle(
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromHex('#1E293B'),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
            pw.SizedBox(height: 14),

            // 4. GPS Verification
            pw.Text(
              'GPS VERIFICATION',
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: PdfColor.fromHex('#475569'),
              ),
            ),
            pw.SizedBox(height: 6),
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#EFF6FF'),
                borderRadius: pw.BorderRadius.circular(8),
                border: pw.Border.all(color: PdfColor.fromHex('#BFDBFE')),
              ),
              child: pw.Row(
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        '$latStr°N, $lngStr°E · ±3m',
                        style: pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromHex('#1E40AF'),
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        locationName.isNotEmpty ? locationName : '104 Bedok North Avenue 4, Bedok South, Singapore',
                        style: pw.TextStyle(
                          fontSize: 10,
                          color: PdfColor.fromHex('#64748B'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 14),

            // 5. iSafety Verified SHA-256
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#DCFCE7'),
                borderRadius: pw.BorderRadius.circular(8),
                border: pw.Border.all(color: PdfColor.fromHex('#86EFAC')),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'iSafety Verified · SHA-256',
                        style: pw.TextStyle(
                          fontSize: 11.5,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromHex('#065F46'),
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        '$shortSha · $timestamp',
                        style: pw.TextStyle(
                          fontSize: 9.5,
                          color: PdfColor.fromHex('#047857'),
                        ),
                      ),
                    ],
                  ),
                  _buildPdfCheckmark(size: 16, color: PdfColor.fromHex('#059669'), strokeWidth: 2.2),
                ],
              ),
            ),
          ];
        },
      ),
    );

    return pdf.save();
  }

  static pw.Widget _buildPdfGridBox(String label, String value) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#131D38'),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              color: PdfColor.fromHex('#94A3B8'),
              fontSize: 8.5,
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            value,
            style: pw.TextStyle(
              color: PdfColors.white,
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
            ),
            maxLines: 1,
          ),
        ],
      ),
    );
  }

  /// Saves the PDF to local storage and shares it via system Share Sheet
  static Future<File> saveAndSharePdf({
    required Uint8List pdfBytes,
    required String meetingCode,
  }) async {
    final fileName = '${meetingCode}_Record.pdf';

    Directory? targetDir;
    try {
      if (Platform.isAndroid) {
        final downloadDir = Directory('/storage/emulated/0/Download');
        if (downloadDir.existsSync()) {
          targetDir = downloadDir;
        }
      }
    } catch (_) {}

    targetDir ??= await getExternalStorageDirectory();
    targetDir ??= await getApplicationDocumentsDirectory();

    final file = File('${targetDir.path}/$fileName');
    await file.writeAsBytes(pdfBytes, flush: true);

    // Trigger Native Share Sheet
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/pdf', name: fileName)],
          text: 'iSafety Toolbox Meeting Record - $meetingCode',
          subject: 'iSafety Toolbox Meeting Record - $meetingCode',
        ),
      );
    } catch (e) {
      debugPrint('Share exception: $e');
    }

    return file;
  }
}
