import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Holds the strokes drawn on a [SignaturePad] and can export them as PNG.
class SignaturePadController extends ChangeNotifier {
  final List<List<Offset>> _strokes = [];
  Size _canvasSize = Size.zero;

  List<List<Offset>> get strokes => _strokes;

  bool get isEmpty => _strokes.every((stroke) => stroke.isEmpty);

  void _setCanvasSize(Size size) => _canvasSize = size;

  void _startStroke(Offset point) {
    _strokes.add([point]);
    notifyListeners();
  }

  void _addPoint(Offset point) {
    if (_strokes.isEmpty) return;
    _strokes.last.add(point);
    notifyListeners();
  }

  void clear() {
    _strokes.clear();
    notifyListeners();
  }

  /// Returns 'data:image/png;base64,...' or null if nothing was drawn.
  Future<String?> toPngDataUrl() async {
    if (isEmpty || _canvasSize.isEmpty) return null;

    final width = _canvasSize.width.ceil();
    final height = _canvasSize.height.ceil();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()));
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint()..color = Colors.white,
    );
    _SignaturePainter.paintStrokes(canvas, _strokes);

    final image = await recorder.endRecording().toImage(width, height);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (bytes == null) return null;
    return 'data:image/png;base64,${base64Encode(bytes.buffer.asUint8List())}';
  }
}

/// A simple finger-drawing area for signatures.
///
/// Do not place it inside a vertically scrolling widget or a draggable bottom
/// sheet, otherwise vertical strokes are taken by the scroll gesture.
class SignaturePad extends StatelessWidget {
  final SignaturePadController controller;
  final double height;

  const SignaturePad({
    super.key,
    required this.controller,
    this.height = 180,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, height);
        controller._setCanvasSize(size);

        Offset clamp(Offset p) => Offset(
              p.dx.clamp(0.0, size.width).toDouble(),
              p.dy.clamp(0.0, size.height).toDouble(),
            );

        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: size.width,
            height: size.height,
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: const Color(0xFFCBD5E1)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (d) => controller._startStroke(clamp(d.localPosition)),
              onPanUpdate: (d) => controller._addPoint(clamp(d.localPosition)),
              child: CustomPaint(
                size: size,
                painter: _SignaturePainter(controller),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SignaturePainter extends CustomPainter {
  final SignaturePadController controller;

  _SignaturePainter(this.controller) : super(repaint: controller);

  static final Paint _ink = Paint()
    ..color = const Color(0xFF0F172A)
    ..strokeWidth = 2.6
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke;

  static void paintStrokes(Canvas canvas, List<List<Offset>> strokes) {
    for (final stroke in strokes) {
      if (stroke.isEmpty) continue;
      if (stroke.length == 1) {
        canvas.drawCircle(stroke.first, 1.4, Paint()..color = _ink.color);
        continue;
      }
      final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
      for (var i = 1; i < stroke.length; i++) {
        path.lineTo(stroke[i].dx, stroke[i].dy);
      }
      canvas.drawPath(path, _ink);
    }
  }

  @override
  void paint(Canvas canvas, Size size) => paintStrokes(canvas, controller.strokes);

  @override
  bool shouldRepaint(covariant _SignaturePainter oldDelegate) => true;
}
