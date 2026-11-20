import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/almaty_route.dart';

/// Neon-styled elevation profile chart for a single running route.
class ElevationProfileChart extends StatelessWidget {
  const ElevationProfileChart({
    required this.route,
    this.height = 120,
    super.key,
  });

  final AlmatyRoute route;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _ElevationProfilePainter(
          profile: route.elevationProfile,
          lineColor: route.color,
          gridColor: colorScheme.outlineVariant,
          labelColor: colorScheme.onSurfaceVariant,
          elevationGain: route.elevationGainMeters,
        ),
      ),
    );
  }
}

class _ElevationProfilePainter extends CustomPainter {
  _ElevationProfilePainter({
    required this.profile,
    required this.lineColor,
    required this.gridColor,
    required this.labelColor,
    required this.elevationGain,
  });

  final List<double> profile;
  final Color lineColor;
  final Color gridColor;
  final Color labelColor;
  final int elevationGain;

  @override
  void paint(Canvas canvas, Size size) {
    if (profile.length < 2) return;

    const labelWidth = 38.0;
    const bottomPadding = 14.0;
    final chartRect = Rect.fromLTWH(
      labelWidth,
      6,
      math.max(1, size.width - labelWidth - 4),
      math.max(1, size.height - bottomPadding - 6),
    );

    _paintGrid(canvas, chartRect);

    final step = chartRect.width / (profile.length - 1);
    final path = Path();
    for (var i = 0; i < profile.length; i++) {
      final x = chartRect.left + i * step;
      final y = chartRect.bottom - (profile[i].clamp(0.0, 1.0) * chartRect.height);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    // Neon glow behind the main stroke.
    final glowPaint = Paint()
      ..color = lineColor.withAlpha(70)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.drawPath(path, glowPaint);

    final linePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, linePaint);

    // Gradient fill under the profile.
    final fillPath = Path.from(path)
      ..lineTo(chartRect.right, chartRect.bottom)
      ..lineTo(chartRect.left, chartRect.bottom)
      ..close();
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [lineColor.withAlpha(70), lineColor.withAlpha(8)],
      ).createShader(chartRect);
    canvas.drawPath(fillPath, fillPaint);

    // Peak marker.
    final peakIndex = profile.indexOf(profile.reduce(math.max));
    final peakX = chartRect.left + peakIndex * step;
    final peakY = chartRect.bottom - (profile[peakIndex] * chartRect.height);
    canvas.drawCircle(
      Offset(peakX, peakY),
      4,
      Paint()..color = lineColor,
    );

    _paintLabels(canvas, chartRect, size);
  }

  void _paintGrid(Canvas canvas, Rect rect) {
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 1; i < 4; i++) {
      final y = rect.bottom - (rect.height * i / 4);
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), gridPaint);
    }
  }

  void _paintLabels(Canvas canvas, Rect rect, Size size) {
    final textPainter = TextPainter(textDirection: TextDirection.ltr);
    final maxLabel = '${elevationGain}m';
    textPainter.text = TextSpan(
      text: maxLabel,
      style: TextStyle(color: labelColor, fontSize: 9, fontWeight: FontWeight.w600),
    );
    textPainter.layout();
    textPainter.paint(canvas, Offset(0, rect.top - 2));

    textPainter.text = TextSpan(
      text: '0m',
      style: TextStyle(color: labelColor, fontSize: 9, fontWeight: FontWeight.w600),
    );
    textPainter.layout();
    textPainter.paint(canvas, Offset(0, rect.bottom - textPainter.height));
  }

  @override
  bool shouldRepaint(covariant _ElevationProfilePainter oldDelegate) =>
      oldDelegate.profile != profile ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.elevationGain != elevationGain;
}
