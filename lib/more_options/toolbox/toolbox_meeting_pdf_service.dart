import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

/// Builds the Toolbox Meeting PDF in the company "Toolbox Meeting Form" layout:
/// header, reference details, topics, mandatory reminders, safety & health
/// provisions, attendance with end-of-day declaration, supervisor's declaration.
///
/// Anything the app does not capture (BSC level, time out, injury, supervisor
/// signature, discussion notes) is left blank so it can be filled in by hand.
class ToolboxMeetingPdfService {
  /// Generates a SHA-256 hash string from meeting data.
  static String generateSha256(String meetingId, String date, String time) {
    final raw = '$meetingId-$date-$time-isafety-verified';
    final bytes = utf8.encode(raw);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  /// The two checks printed under "Mandatory Reminders" (same wording as the form).
  static const List<String> mandatoryCheckTexts = [
    "Workers are medically fit to perform today's work. (Medication, Alcohol, MC, etc)",
    'Workers are physically & mentally fit to perform work. (Sufficient rest, meals taken, etc.)',
  ];

  /// The five rows printed under "Safety & Health Provisions".
  static const List<String> provisionLabels = [
    'Drinking Water Location:',
    'Rest Area Location:',
    'First Aid Box:',
    'Nearest AED:',
    'Emergency Assembly Point:',
  ];

  static final PdfColor _border = PdfColor.fromHex('#000000');
  static final PdfColor _headerFill = PdfColor.fromHex('#EDEDED');
  static final PdfColor _absentText = PdfColor.fromHex('#C62828');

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
    // Form header fields (blank when not known)
    String tbmNo = '',
    String projectName = '',
    String contractorName = '',
    String subContractorName = '',
    /// 'Y', 'N' or 'NA' for each entry of [mandatoryCheckTexts] ('' = not answered)
    List<String> mandatoryChecks = const [],
    /// Values for each entry of [provisionLabels]
    List<String> provisionValues = const [],
    /// Topic -> discussion notes (AI talking points) for the "Discussion Notes" column
    Map<String, List<String>> topicNotes = const {},
    /// Supervisor's digital signature (PNG data URL) taken at Complete Meeting
    String supervisorSignature = '',
  }) async {
    final pdf = pw.Document();

    // Company logo from the app assets (falls back to the word LOGO)
    pw.ImageProvider? logo;
    try {
      final data = await rootBundle.load('assets/images/logo.png');
      logo = pw.MemoryImage(data.buffer.asUint8List());
    } catch (e) {
      debugPrint('PDF logo not loaded: $e');
    }

    // Sub contractor: given value, otherwise the companies of the attendees
    var subCon = subContractorName.trim();
    if (subCon.isEmpty) {
      final companies = <String>{};
      for (final w in [...presentWorkers, ...absentWorkers]) {
        final c = (w['company'] ?? w['subcontractor_name'] ?? '').toString().trim();
        if (c.isNotEmpty && c.toLowerCase() != 'internal') companies.add(c);
      }
      subCon = companies.join(', ');
    }

    // Whole form on ONE A4 page: the content is drawn at full width and
    // scaled down only when it is taller than the page.
    const margin = pw.EdgeInsets.fromLTRB(28, 28, 28, 22);
    final contentWidth = PdfPageFormat.a4.width - margin.left - margin.right;
    final reference = tbmNo.isNotEmpty ? tbmNo : meetingCode;

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: margin,
        build: (ctx) => pw.Column(
          children: [
            pw.Expanded(
              child: pw.FittedBox(
                fit: pw.BoxFit.scaleDown,
                alignment: pw.Alignment.topCenter,
                child: pw.SizedBox(
                  width: contentWidth,
                  child: pw.Column(
                    mainAxisSize: pw.MainAxisSize.min,
                    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                    children: [
                      _titleBlock(logo),
                      pw.SizedBox(height: 8),
                      _referenceBlock(
                        project: projectName,
                        tbmNo: reference,
                        contractor: contractorName,
                        venue: locationName,
                        subContractor: subCon,
                        date: dateFormatted,
                        time: timeFormatted,
                        conductedBy: chairpersonName,
                      ),
                      pw.SizedBox(height: 8),
                      _topicsBlock(topics, topicNotes),
                      pw.SizedBox(height: 8),
                      _mandatoryBlock(mandatoryChecks),
                      pw.SizedBox(height: 8),
                      _provisionsBlock(provisionValues),
                      pw.SizedBox(height: 8),
                      ..._attendanceBlock(presentWorkers, absentWorkers, timeFormatted),
                      pw.SizedBox(height: 8),
                      _supervisorBlock(chairpersonName, dateFormatted, supervisorSignature),
                    ],
                  ),
                ),
              ),
            ),
            pw.Container(
              alignment: pw.Alignment.centerRight,
              margin: const pw.EdgeInsets.only(top: 4),
              child: pw.Text(
                'iSafety · $reference · Verification ${shaHash.length > 16 ? shaHash.substring(0, 16) : shaHash}',
                style: pw.TextStyle(fontSize: 7, color: PdfColor.fromHex('#777777')),
              ),
            ),
          ],
        ),
      ),
    );

    return pdf.save();
  }

  // ---------------------------------------------------------------------------
  // Building blocks
  // ---------------------------------------------------------------------------

  static pw.TextStyle _text({double size = 9, bool bold = false, PdfColor? color}) => pw.TextStyle(
        fontSize: size,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        color: color,
      );

  static pw.Widget _cell(
    String text, {
    bool bold = false,
    bool fill = false,
    double size = 9,
    pw.Alignment align = pw.Alignment.centerLeft,
    double minHeight = 18,
    PdfColor? color,
  }) {
    return pw.Container(
      constraints: pw.BoxConstraints(minHeight: minHeight),
      color: fill ? _headerFill : null,
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      alignment: align,
      child: pw.Text(text, style: _text(size: size, bold: bold, color: color)),
    );
  }

  /// Table border. Tables stacked under another table skip their top line.
  static pw.TableBorder _tableBorder({bool top = true}) => pw.TableBorder(
        top: top ? pw.BorderSide(color: _border, width: 0.8) : pw.BorderSide.none,
        left: pw.BorderSide(color: _border, width: 0.8),
        right: pw.BorderSide(color: _border, width: 0.8),
        bottom: pw.BorderSide(color: _border, width: 0.8),
        horizontalInside: pw.BorderSide(color: _border, width: 0.6),
        verticalInside: pw.BorderSide(color: _border, width: 0.6),
      );

  static pw.Widget _table(
    List<List<pw.Widget>> rows,
    List<double> flex, {
    bool top = true,
  }) {
    return pw.Table(
      border: _tableBorder(top: top),
      columnWidths: {
        for (var i = 0; i < flex.length; i++) i: pw.FlexColumnWidth(flex[i]),
      },
      defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
      children: rows.map((r) => pw.TableRow(children: r)).toList(),
    );
  }

  /// A full-width shaded heading row (used for section titles).
  static pw.Widget _sectionHeading(String title, {bool top = true}) {
    return _table([
      [_cell(title, bold: true, fill: true, size: 10)],
    ], [1], top: top);
  }

  static pw.Widget _titleBlock(pw.ImageProvider? logo) {
    return _table([
      [
        pw.Container(
          height: 52,
          alignment: pw.Alignment.center,
          padding: const pw.EdgeInsets.all(4),
          child: logo != null
              ? pw.Image(logo, fit: pw.BoxFit.contain)
              : pw.Text('LOGO', style: _text(size: 12, bold: true)),
        ),
        pw.Container(
          height: 52,
          alignment: pw.Alignment.center,
          child: pw.Text('Toolbox Meeting Form', style: _text(size: 16, bold: true)),
        ),
      ],
    ], [1.6, 4.9]);
  }

  // Column widths shared by the reference rows so the label column lines up
  static const List<double> _ref4 = [1.6, 2.6, 0.9, 1.4];
  static const List<double> _ref2 = [1.6, 4.9];

  static pw.Widget _referenceBlock({
    required String project,
    required String tbmNo,
    required String contractor,
    required String venue,
    required String subContractor,
    required String date,
    required String time,
    required String conductedBy,
  }) {
    pw.Widget label(String t) => _cell(t, bold: true);
    pw.Widget value(String t) => _cell(t);

    return pw.Column(
      children: [
        _sectionHeading('Reference'),
        _table([
          [label('Project:'), value(project), label('TBM No:'), value(tbmNo)],
          [label('Contractor:'), value(contractor), label('Venue:'), value(venue)],
        ], _ref4, top: false),
        _table([
          [label('Sub Contractor Name:'), value(subContractor)],
        ], _ref2, top: false),
        _table([
          [label('Date:'), value(date), label('Time:'), value(time)],
        ], _ref4, top: false),
        _table([
          [label('Conducted By:'), value(conductedBy)],
        ], _ref2, top: false),
      ],
    );
  }

  static pw.Widget _topicsBlock(List<String> topics, Map<String, List<String>> topicNotes) {
    final clean = topics.map((t) => t.trim()).where((t) => t.isNotEmpty).toList();
    // Only as many rows as there are topics (one empty row when there are none)
    final rowCount = clean.isEmpty ? 1 : clean.length;

    String notesFor(String topic) {
      final notes = topicNotes[topic] ?? topicNotes[topic.trim()] ?? const <String>[];
      return notes
          .map((n) => n.trim())
          .where((n) => n.isNotEmpty)
          .map((n) => '- $n')
          .join('\n');
    }

    return _table([
      [_cell('Meeting Topic', bold: true, fill: true), _cell('Discussion Notes', bold: true, fill: true)],
      for (var i = 0; i < rowCount; i++)
        [
          _cell(i < clean.length ? clean[i] : '', minHeight: 20),
          _cell(i < clean.length ? notesFor(clean[i]) : '', minHeight: 20, size: 8.5),
        ],
    ], [2, 3]);
  }

  static pw.Widget _mandatoryBlock(List<String> checks) {
    String statusAt(int i) => i < checks.length ? checks[i].trim().toUpperCase() : '';

    return pw.Column(
      children: [
        _sectionHeading('Mandatory Reminders'),
        _table([
          [
            _cell('SN', bold: true, align: pw.Alignment.center),
            _cell('Safety Checks', bold: true),
            _cell('Y/N', bold: true, align: pw.Alignment.center),
            _cell('NA', bold: true, align: pw.Alignment.center),
          ],
          for (var i = 0; i < mandatoryCheckTexts.length; i++)
            [
              _cell(String.fromCharCode(97 + i), align: pw.Alignment.center),
              _cell(mandatoryCheckTexts[i]),
              _cell(
                statusAt(i) == 'Y' || statusAt(i) == 'N' ? statusAt(i) : '',
                bold: true,
                align: pw.Alignment.center,
              ),
              _cell(statusAt(i) == 'NA' ? 'NA' : '', bold: true, align: pw.Alignment.center),
            ],
        ], [0.5, 6.2, 0.8, 0.8], top: false),
      ],
    );
  }

  static pw.Widget _provisionsBlock(List<String> values) {
    return pw.Column(
      children: [
        _sectionHeading('Safety & Health Provisions'),
        _table([
          for (var i = 0; i < provisionLabels.length; i++)
            [
              _cell(String.fromCharCode(97 + i), align: pw.Alignment.center),
              _cell(provisionLabels[i]),
              _cell(i < values.length ? values[i].trim() : ''),
            ],
        ], [0.5, 2.2, 5.6], top: false),
      ],
    );
  }

  /// 'HH:mm' (local time) from an ISO date string or DateTime; '' when empty.
  static String timeOf(dynamic value) {
    if (value == null) return '';
    final dt = value is DateTime ? value.toLocal() : DateTime.tryParse(value.toString())?.toLocal();
    if (dt == null) return '';
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  /// Text for the "Injury/Ill-health" column ('' when not declared yet).
  static String injuryText(dynamic reported, dynamic details) {
    if (reported == true) {
      final d = (details ?? '').toString().trim();
      return d.isEmpty ? 'Yes' : 'Yes - $d';
    }
    if (reported == false) return 'No';
    return '';
  }

  static pw.Widget? _signatureImage(Map<String, dynamic> w, {String key = 'signature_data'}) {
    final raw = (w[key] ?? '').toString();
    if (raw.isEmpty) return null;
    try {
      final comma = raw.indexOf(',');
      final bytes = base64Decode((comma >= 0 ? raw.substring(comma + 1) : raw).trim());
      return pw.Image(pw.MemoryImage(bytes), height: 18, fit: pw.BoxFit.contain);
    } catch (e) {
      debugPrint('Error decoding signature for worker: $e');
      return null;
    }
  }

  // Attendance (5 columns) + End of Day Health & Fitness Declaration (3 columns)
  static const List<double> _att = [0.5, 2.3, 1.0, 0.9, 1.3, 0.9, 1.4, 1.3];

  static List<pw.Widget> _attendanceBlock(
    List<Map<String, dynamic>> present,
    List<Map<String, dynamic>> absent,
    String meetingTime,
  ) {
    final rows = <List<pw.Widget>>[];
    var sn = 1;

    for (final w in present) {
      final name = (w['name'] ?? w['worker_name'] ?? '').toString();
      final timeIn = (w['time_in'] ?? w['signed_time'] ?? meetingTime).toString();
      final sig = _signatureImage(w);
      // End of Day Health & Fitness Declaration
      final checkoutSig = _signatureImage(w, key: 'checkout_signature');
      final injury = (w['injury'] ?? '').toString();
      rows.add([
        _cell('${sn++}', align: pw.Alignment.center),
        _cell(name),
        _cell((w['bsc_level'] ?? '').toString(), align: pw.Alignment.center),
        _cell(timeIn, align: pw.Alignment.center),
        sig != null
            ? pw.Container(height: 22, alignment: pw.Alignment.center, padding: const pw.EdgeInsets.all(2), child: sig)
            : _cell(''),
        _cell((w['time_out'] ?? '').toString(), align: pw.Alignment.center),
        _cell(
          injury,
          size: 8,
          align: pw.Alignment.center,
          bold: injury.startsWith('Yes'),
          color: injury.startsWith('Yes') ? _absentText : null,
        ),
        checkoutSig != null
            ? pw.Container(height: 22, alignment: pw.Alignment.center, padding: const pw.EdgeInsets.all(2), child: checkoutSig)
            : _cell(''),
      ]);
    }

    for (final w in absent) {
      final name = (w['name'] ?? w['worker_name'] ?? '').toString();
      rows.add([
        _cell('${sn++}', align: pw.Alignment.center),
        _cell(name),
        _cell((w['bsc_level'] ?? '').toString(), align: pw.Alignment.center),
        _cell('Absent', bold: true, align: pw.Alignment.center, color: _absentText),
        _cell(''),
        _cell(''),
        _cell(''),
        _cell(''),
      ]);
    }

    // Only as many rows as there are invited workers (no blank padding rows)
    if (rows.isEmpty) {
      rows.add([
        _cell('-', align: pw.Alignment.center),
        _cell('No workers recorded', color: _absentText),
        for (var i = 0; i < 6; i++) _cell(''),
      ]);
    }

    final attendanceWidth = _att.sublist(0, 5).reduce((a, b) => a + b);
    final declarationWidth = _att.sublist(5).reduce((a, b) => a + b);

    return [
      _table([
        [
          _cell('Attendance', bold: true, fill: true, size: 10),
          _cell('End of Day Health & Fitness Declaration', bold: true, fill: true, size: 10),
        ],
      ], [attendanceWidth, declarationWidth]),
      _table([
        [
          _cell('SN', bold: true, align: pw.Alignment.center),
          _cell('Name', bold: true),
          _cell('BSC Level', bold: true, align: pw.Alignment.center),
          _cell('Time In', bold: true, align: pw.Alignment.center),
          _cell('Sign', bold: true, align: pw.Alignment.center),
          _cell('Time Out', bold: true, align: pw.Alignment.center),
          _cell('Injury/Ill-health', bold: true, align: pw.Alignment.center),
          _cell('Sign', bold: true, align: pw.Alignment.center),
        ],
        ...rows,
      ], _att, top: false),
    ];
  }

  static pw.Widget _supervisorBlock(String supervisorName, String date, String signature) {
    final sig = _signatureImage({'sig': signature}, key: 'sig');
    return pw.Column(
      children: [
        _sectionHeading("Supervisor's Declaration"),
        _table([
          [
            _cell(
              'I declare that we have completed our works for today. I confirm that other than those listed '
              'in the injury/ill-health above, there was no incident/accident involving any persons or equipment.',
              minHeight: 30,
            ),
          ],
        ], [1], top: false),
        _table([
          [
            _cell('Name', bold: true),
            _cell('Signature', bold: true),
            _cell('Date', bold: true),
          ],
          // One row for the supervisor who conducted the meeting
          [
            _cell(supervisorName.trim().isNotEmpty ? supervisorName.trim() : '-', minHeight: 34),
            sig != null
                ? pw.Container(height: 34, alignment: pw.Alignment.center, padding: const pw.EdgeInsets.all(3), child: sig)
                : _cell('', minHeight: 34),
            _cell(date, minHeight: 34),
          ],
        ], [3.6, 2.6, 1.6], top: false),
      ],
    );
  }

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
