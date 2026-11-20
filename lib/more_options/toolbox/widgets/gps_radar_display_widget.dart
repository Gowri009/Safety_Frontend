import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class RadarWorkerData {
  final String id;
  final String name;
  final String initials;
  final String role;
  final String company;
  final int distanceMeters;
  final int angle; // 0 - 360 degrees
  final bool inRange;
  final List<String> skills;

  const RadarWorkerData({
    required this.id,
    required this.name,
    required this.initials,
    required this.role,
    required this.company,
    required this.distanceMeters,
    required this.angle,
    required this.inRange,
    this.skills = const ['Basic Safety'],
  });

  factory RadarWorkerData.fromJson(Map<String, dynamic> json) {
    final role = json['role']?.toString() ?? 'Field Worker';
    return RadarWorkerData(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Worker',
      initials: json['initials']?.toString() ?? 'WK',
      role: role,
      company: json['company']?.toString() ?? 'Main Contractor',
      distanceMeters: (json['distanceMeters'] as num?)?.toInt() ?? 0,
      angle: (json['angle'] as num?)?.toInt() ?? 0,
      inRange: json['inRange'] == true,
      skills: (json['skills'] as List?)?.map((e) => e.toString()).toList() ??
          ['Basic Safety', role],
    );
  }
}

class GpsRadarDisplayWidget extends StatefulWidget {
  final int radiusMeters;
  final List<RadarWorkerData> workers;
  final Set<String> selectedWorkerIds;
  final ValueChanged<String>? onWorkerTapped;
  final bool isLoading;

  const GpsRadarDisplayWidget({
    super.key,
    required this.radiusMeters,
    required this.workers,
    required this.selectedWorkerIds,
    this.onWorkerTapped,
    this.isLoading = false,
  });

  @override
  State<GpsRadarDisplayWidget> createState() => _GpsRadarDisplayWidgetState();
}

class _GpsRadarDisplayWidgetState extends State<GpsRadarDisplayWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _sweepController;
  String? _activeWorkerId;

  @override
  void initState() {
    super.initState();
    _sweepController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
  }

  @override
  void dispose() {
    _sweepController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inRangeCount = widget.workers
        .where((w) => w.distanceMeters <= widget.radiusMeters)
        .length;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF060B18), // Deep navy
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Colors.black45,
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 1. Top Header: GPS RADAR ACTIVE • 100m RADIUS | 7 detected
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFFEA580C), // Orange dot
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'GPS RADAR ACTIVE · ${widget.radiusMeters}m RADIUS',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          color: const Color(0xFFEA580C),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              widget.isLoading
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF10B981),
                      ),
                    )
                  : Text(
                      '$inRangeCount detected',
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF10B981), // Green
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ],
          ),

          const SizedBox(height: 14),

          // 2. Interactive Circular Radar Graphic
          SizedBox(
            width: double.infinity,
            height: 290,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final radarSize = math.min(constraints.maxWidth, 280.0);
                final radarRadius = radarSize / 2;

                return Center(
                  child: SizedBox(
                    width: radarSize,
                    height: radarSize,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // Radar Background Canvas (Rings + Rotating Sweep Hand)
                        Positioned.fill(
                          child: AnimatedBuilder(
                            animation: _sweepController,
                            builder: (context, child) {
                              return CustomPaint(
                                painter: _RadarSweepPainter(
                                  sweepProgress: _sweepController.value,
                                  radiusMeters: widget.radiusMeters,
                                ),
                              );
                            },
                          ),
                        ),

                        // Center "YOU" Marker
                        Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEA580C),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFFEA580C)
                                          .withValues(alpha: 0.6),
                                      blurRadius: 8,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'YOU',
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFFEA580C),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Worker Dots Placed on Radar
                        ...widget.workers.map((worker) {
                          final bool isWorkerInRange =
                              worker.distanceMeters <= widget.radiusMeters;
                          // Calculate distance fraction (0.0 at center, 1.0 at outer boundary)
                          final distRatio = math.min(
                            worker.distanceMeters / widget.radiusMeters,
                            1.15,
                          );
                          // Pixel distance from center (leave padding for outer ring text)
                          final pixelDist = distRatio * (radarRadius - 18);
                          // Angle in radians (converted from degrees)
                          final angleRad = (worker.angle - 90) * (math.pi / 180);

                          // Position (x, y) relative to center
                          final x = radarRadius + pixelDist * math.cos(angleRad) - 15;
                          final y = radarRadius + pixelDist * math.sin(angleRad) - 15;

                          final isSelected =
                              widget.selectedWorkerIds.contains(worker.id);
                          final isActive = _activeWorkerId == worker.id;

                          Color dotColor;
                          if (isSelected) {
                            dotColor = const Color(0xFF10B981); // Selected: Green
                          } else if (isWorkerInRange) {
                            dotColor = const Color(0xFFEA580C); // In Range: Orange
                          } else {
                            dotColor = const Color(0xFF64748B); // Out of Range: Grey
                          }

                          return Positioned(
                            left: x,
                            top: y,
                            child: GestureDetector(
                              onTap: () {
                                setState(() {
                                  _activeWorkerId =
                                      (_activeWorkerId == worker.id)
                                          ? null
                                          : worker.id;
                                });
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: isActive ? 34 : 30,
                                height: isActive ? 34 : 30,
                                decoration: BoxDecoration(
                                  color: dotColor,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isActive
                                        ? const Color(0xFFFDE047) // Bright amber highlight ring
                                        : isSelected
                                            ? Colors.white
                                            : Colors.black45,
                                    width: isActive ? 2.5 : 1.5,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: isActive
                                          ? const Color(0xFFFDE047).withValues(alpha: 0.8)
                                          : dotColor.withValues(alpha: 0.5),
                                      blurRadius: isActive ? 10 : 5,
                                      spreadRadius: isActive ? 3 : 1,
                                    ),
                                  ],
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  worker.initials,
                                  style: GoogleFonts.outfit(
                                    color: Colors.white,
                                    fontSize: isActive ? 11 : 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // Worker Details Callout Card when a first-letter dot is tapped
          if (_activeWorkerId != null) ...[
            Builder(
              builder: (context) {
                final activeWorker = widget.workers.firstWhere(
                  (w) => w.id == _activeWorkerId,
                  orElse: () => widget.workers.first,
                );
                final isSel = widget.selectedWorkerIds.contains(activeWorker.id);
                final inR = activeWorker.distanceMeters <= widget.radiusMeters;

                return Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 2),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                    color: const Color(0xFF131D36),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0xFFF59E0B),
                      width: 1.4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.5),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      // Initials badge
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFFF59E0B),
                            width: 1.2,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          activeWorker.initials,
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF0F172A),
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              activeWorker.name,
                              style: GoogleFonts.outfit(
                                color: Colors.white,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${activeWorker.role} · ${activeWorker.distanceMeters}m',
                              style: GoogleFonts.outfit(
                                color: const Color(0xFF94A3B8),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Select / Deselect Button
                      InkWell(
                        onTap: () {
                          if (widget.onWorkerTapped != null) {
                            widget.onWorkerTapped!(activeWorker.id);
                          }
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: isSel
                                ? const Color(0xFF10B981)
                                : inR
                                    ? const Color(0xFFEA580C)
                                    : const Color(0xFF334155),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isSel
                                    ? Icons.check_circle_rounded
                                    : Icons.add_circle_outline_rounded,
                                color: Colors.white,
                                size: 14,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isSel ? 'Selected' : 'Select',
                                style: GoogleFonts.outfit(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Dismiss Button
                      InkWell(
                        onTap: () => setState(() => _activeWorkerId = null),
                        borderRadius: BorderRadius.circular(6),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(
                            Icons.close_rounded,
                            color: Color(0xFF94A3B8),
                            size: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],

          const SizedBox(height: 12),

          // 3. Legend: Selected (Green) | In range (<100m) (Orange) | Out of range (Grey)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildLegendItem(const Color(0xFF10B981), 'Selected'),
              const SizedBox(width: 16),
              _buildLegendItem(
                const Color(0xFFEA580C),
                'In range (<${widget.radiusMeters}m)',
              ),
              const SizedBox(width: 16),
              _buildLegendItem(const Color(0xFF64748B), 'Out of range'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: GoogleFonts.outfit(
            color: const Color(0xFF94A3B8),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _RadarSweepPainter extends CustomPainter {
  final double sweepProgress; // 0.0 to 1.0
  final int radiusMeters;

  _RadarSweepPainter({
    required this.sweepProgress,
    required this.radiusMeters,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = (size.width / 2) - 18;

    final ringPaint = Paint()
      ..color = const Color(0xFFB45309).withValues(alpha: 0.6) // Amber/Orange border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final axisPaint = Paint()
      ..color = const Color(0xFF475569).withValues(alpha: 0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    // Draw Cross Axes
    canvas.drawLine(
      Offset(center.dx - maxRadius, center.dy),
      Offset(center.dx + maxRadius, center.dy),
      axisPaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - maxRadius),
      Offset(center.dx, center.dy + maxRadius),
      axisPaint,
    );

    // Draw 3 Concentric Distance Rings: 25%, 50%, 100%
    final rings = [0.25, 0.5, 1.0];
    for (final r in rings) {
      canvas.drawCircle(center, maxRadius * r, ringPaint);
    }

    // Distance Labels: Outer (Selected Radius e.g. 100m), Middle (Half Radius e.g. 50m)
    _drawDistanceText(
      canvas,
      '${radiusMeters}m',
      Offset(center.dx, center.dy - maxRadius - 2),
    );
    final midDist = (radiusMeters * 0.5).round();
    _drawDistanceText(
      canvas,
      '${midDist}m',
      Offset(center.dx, center.dy - (maxRadius * 0.5) - 2),
    );

    // Rotating Radar Sweep Hand
    final sweepAngle = sweepProgress * 2 * math.pi;
    final sweepEndX = center.dx + maxRadius * math.cos(sweepAngle);
    final sweepEndY = center.dy + maxRadius * math.sin(sweepAngle);

    final sweepLinePaint = Paint()
      ..color = const Color(0xFFF59E0B) // Amber sweep line
      ..strokeWidth = 2.0;

    canvas.drawLine(center, Offset(sweepEndX, sweepEndY), sweepLinePaint);

    // Subtle Sweep Trail Shader
    final trailPaint = Paint()
      ..shader = SweepGradient(
        center: FractionalOffset.center,
        startAngle: sweepAngle - 0.5,
        endAngle: sweepAngle,
        colors: [
          Colors.transparent,
          const Color(0xFFF59E0B).withValues(alpha: 0.18),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: maxRadius))
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, maxRadius, trailPaint);
  }

  void _drawDistanceText(Canvas canvas, String text, Offset position) {
    final textSpan = TextSpan(
      text: text,
      style: const TextStyle(
        color: Color(0xFFD97706),
        fontSize: 10,
        fontWeight: FontWeight.w700,
      ),
    );
    final textPainter = TextPainter(
      text: textSpan,
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(position.dx - (textPainter.width / 2), position.dy - textPainter.height),
    );
  }

  @override
  bool shouldRepaint(covariant _RadarSweepPainter oldDelegate) {
    return oldDelegate.sweepProgress != sweepProgress ||
        oldDelegate.radiusMeters != radiusMeters;
  }
}
