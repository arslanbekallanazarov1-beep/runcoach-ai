import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/workout_history_service.dart';
import '../widgets/app_surface_card.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Maps Screen — Custom Canvas Route (no external tiles / no API keys needed)
// ─────────────────────────────────────────────────────────────────────────────

class MapsScreen extends StatefulWidget {
  const MapsScreen({
    required this.workoutHistory,
    super.key,
  });

  final WorkoutHistoryService workoutHistory;

  @override
  State<MapsScreen> createState() => _MapsScreenState();
}

class _MapsScreenState extends State<MapsScreen>
    with TickerProviderStateMixin {
  late final AnimationController _drawController;
  late final Animation<double> _drawProgress;

  late final AnimationController _pulseController;
  late final Animation<double> _pulseScale;

  // Selected route index (0 = Medeo, 1 = Esentai, 2 = Kok-Tobe)
  int _selectedRoute = 0;

  static const _routes = [_medeoRoute, _esentaiRoute, _kokTobeRoute];
  static const _routeNames = [
    ['Медео → Горный', 'Medeo → Mountain'],
    ['Есентай Парк', 'Esentai Park'],
    ['Кок-Тобе Лупп', 'Kok-Tobe Loop'],
  ];
  static const _routeStats = [
    ['9.2 км', '+340 м', '~52 мин'],
    ['5.1 км', '+25 м', '~28 мин'],
    ['7.8 км', '+210 м', '~44 мин'],
  ];

  // ── Medeo→Mountain: normalised (0..1) x/y coords ────────────────────────
  static const _medeoRoute = <Offset>[
    Offset(0.22, 0.85), // Start – Medeo
    Offset(0.25, 0.80),
    Offset(0.29, 0.73),
    Offset(0.34, 0.66),
    Offset(0.40, 0.60),
    Offset(0.47, 0.55),
    Offset(0.54, 0.51),
    Offset(0.61, 0.47),
    Offset(0.68, 0.44),
    Offset(0.74, 0.40), // Kok-Tobe peak
    Offset(0.79, 0.38),
    Offset(0.84, 0.39),
    Offset(0.88, 0.43),
    Offset(0.86, 0.50),
    Offset(0.82, 0.56),
    Offset(0.76, 0.61),
    Offset(0.69, 0.65),
    Offset(0.61, 0.68),
    Offset(0.53, 0.70),
    Offset(0.44, 0.72),
    Offset(0.35, 0.75),
    Offset(0.28, 0.80),
    Offset(0.22, 0.85), // Back
  ];

  // ── Esentai Park loop ────────────────────────────────────────────────────
  static const _esentaiRoute = <Offset>[
    Offset(0.50, 0.50), // Start
    Offset(0.60, 0.45),
    Offset(0.72, 0.43),
    Offset(0.82, 0.47),
    Offset(0.86, 0.55),
    Offset(0.84, 0.64),
    Offset(0.77, 0.70),
    Offset(0.66, 0.73),
    Offset(0.55, 0.71),
    Offset(0.46, 0.66),
    Offset(0.44, 0.57),
    Offset(0.50, 0.50), // Close
  ];

  // ── Kok-Tobe Loop ────────────────────────────────────────────────────────
  static const _kokTobeRoute = <Offset>[
    Offset(0.30, 0.70), // Start
    Offset(0.38, 0.62),
    Offset(0.46, 0.55),
    Offset(0.55, 0.49),
    Offset(0.63, 0.44),
    Offset(0.70, 0.40),
    Offset(0.76, 0.38), // Summit
    Offset(0.72, 0.44),
    Offset(0.65, 0.51),
    Offset(0.56, 0.57),
    Offset(0.47, 0.63),
    Offset(0.38, 0.68),
    Offset(0.30, 0.70), // Close
  ];

  @override
  void initState() {
    super.initState();

    _drawController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _drawProgress = CurvedAnimation(
      parent: _drawController,
      curve: Curves.easeInOut,
    );

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _pulseScale = Tween<double>(begin: 0.85, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _drawController.forward();
  }

  @override
  void dispose() {
    _drawController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _selectRoute(int index) {
    if (_selectedRoute == index) return;
    setState(() => _selectedRoute = index);
    _drawController
      ..reset()
      ..forward();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final isRu = strings.isRussian;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colorScheme = Theme.of(context).colorScheme;

    final routePoints = _routes[_selectedRoute];
    final routeName = _routeNames[_selectedRoute][isRu ? 0 : 1];
    final stats = _routeStats[_selectedRoute];

    return Scaffold(
      appBar: AppBar(
        title: Text(isRu ? 'Карты и маршруты' : 'Maps & Routes'),
        actions: [
          IconButton(
            icon: const Icon(Icons.replay_rounded),
            tooltip: isRu ? 'Перезапустить анимацию' : 'Replay animation',
            onPressed: () => _drawController
              ..reset()
              ..forward(),
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Route selector tabs ──────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Row(
              children: List.generate(3, (i) {
                final selected = _selectedRoute == i;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => _selectRoute(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: selected
                            ? colorScheme.primary
                            : colorScheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _routeNames[i][isRu ? 0 : 1],
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? colorScheme.onPrimary
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),

          // ── Canvas map ───────────────────────────────────────────────────
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: AnimatedBuilder(
                  animation: Listenable.merge([_drawProgress, _pulseScale]),
                  builder: (context, _) {
                    return CustomPaint(
                      painter: _RoutePainter(
                        points: routePoints,
                        progress: _drawProgress.value,
                        pulseScale: _pulseScale.value,
                        isDark: isDark,
                        primaryColor: colorScheme.primary,
                      ),
                      child: const SizedBox.expand(),
                    );
                  },
                ),
              ),
            ),
          ),

          // ── Bottom info card ─────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            child: AppSurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: colorScheme.primary.withAlpha(30),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.route_rounded,
                            color: colorScheme.primary, size: 18),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              routeName,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              isRu
                                  ? 'Алматы, Казахстан'
                                  : 'Almaty, Kazakhstan',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                      color: colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _StatPill(
                        icon: Icons.straighten_rounded,
                        label: stats[0],
                        color: colorScheme.primary,
                      ),
                      _StatPill(
                        icon: Icons.landscape_rounded,
                        label: stats[1],
                        color: const Color(0xFFD7F36A),
                      ),
                      _StatPill(
                        icon: Icons.timer_outlined,
                        label: stats[2],
                        color: const Color(0xFF6AC4E0),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// CustomPainter — draws the dark blueprint canvas + animated route
// ─────────────────────────────────────────────────────────────────────────────

class _RoutePainter extends CustomPainter {
  const _RoutePainter({
    required this.points,
    required this.progress,
    required this.pulseScale,
    required this.isDark,
    required this.primaryColor,
  });

  final List<Offset> points;
  final double progress;
  final double pulseScale;
  final bool isDark;
  final Color primaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    // ── Background ──────────────────────────────────────────────────────────
    final bgColor =
        isDark ? const Color(0xFF0D1F17) : const Color(0xFF1A2E22);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = bgColor,
    );

    // ── Grid lines ──────────────────────────────────────────────────────────
    final gridPaint = Paint()
      ..color = const Color(0xFF8FE0A8).withAlpha(15)
      ..strokeWidth = 0.8;
    for (var i = 0; i <= 8; i++) {
      final x = size.width * i / 8;
      final y = size.height * i / 8;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // ── Elevation profile (decorative wavy silhouette) ─────────────────────
    final elevPath = Path();
    elevPath.moveTo(0, size.height * 0.72);
    for (var i = 0; i <= 60; i++) {
      final t = i / 60;
      final x = size.width * t;
      final wave = math.sin(t * math.pi * 3.2) * 0.06 +
          math.sin(t * math.pi * 1.4) * 0.04;
      final y = size.height * (0.72 - 0.22 * t * (1 - t) * 4 + wave);
      if (i == 0) {
        elevPath.moveTo(x, y);
      } else {
        elevPath.lineTo(x, y);
      }
    }
    elevPath.lineTo(size.width, size.height);
    elevPath.lineTo(0, size.height);
    elevPath.close();
    canvas.drawPath(
      elevPath,
      Paint()..color = const Color(0xFF8FE0A8).withAlpha(12),
    );

    if (points.isEmpty) return;

    // ── Convert normalised coords to canvas pixels ─────────────────────────
    final px = points
        .map((p) => Offset(p.dx * size.width, p.dy * size.height))
        .toList();

    // ── Build animated sub-path ─────────────────────────────────────────────
    final totalSegments = px.length - 1;
    final drawnFloat = progress * totalSegments;
    final drawnFull = drawnFloat.floor();
    final partial = drawnFloat - drawnFull;

    final animatedPath = Path();
    if (totalSegments > 0) {
      animatedPath.moveTo(px[0].dx, px[0].dy);
      for (var i = 0; i < drawnFull && i < totalSegments; i++) {
        animatedPath.lineTo(px[i + 1].dx, px[i + 1].dy);
      }
      if (drawnFull < totalSegments) {
        final p0 = px[drawnFull];
        final p1 = px[drawnFull + 1];
        animatedPath.lineTo(
          p0.dx + (p1.dx - p0.dx) * partial,
          p0.dy + (p1.dy - p0.dy) * partial,
        );
      }
    }

    // ── Glow outer ──────────────────────────────────────────────────────────
    canvas.drawPath(
      animatedPath,
      Paint()
        ..color = primaryColor.withAlpha(40)
        ..strokeWidth = 18
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // ── Glow mid ────────────────────────────────────────────────────────────
    canvas.drawPath(
      animatedPath,
      Paint()
        ..color = primaryColor.withAlpha(80)
        ..strokeWidth = 10
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // ── Main neon line ──────────────────────────────────────────────────────
    canvas.drawPath(
      animatedPath,
      Paint()
        ..color = primaryColor
        ..strokeWidth = 3.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    if (progress < 0.02) return;

    // ── Start marker ────────────────────────────────────────────────────────
    _drawPin(canvas, px.first, const Color(0xFF4CAF50), 'S', size);

    // ── Finish / highlight marker ────────────────────────────────────────────
    if (progress > 0.48) {
      final finishIdx = (px.length * 0.48).round().clamp(0, px.length - 1);
      _drawPin(canvas, px[finishIdx], const Color(0xFFD7F36A), '★', size);
    }

    // ── Animated runner dot ─────────────────────────────────────────────────
    final currentIdx = drawnFull.clamp(0, totalSegments - 1);
    final nextIdx = (currentIdx + 1).clamp(0, px.length - 1);
    final runnerPos = Offset(
      px[currentIdx].dx + (px[nextIdx].dx - px[currentIdx].dx) * partial,
      px[currentIdx].dy + (px[nextIdx].dy - px[currentIdx].dy) * partial,
    );

    // Pulse ring
    canvas.drawCircle(
      runnerPos,
      12 * pulseScale,
      Paint()..color = primaryColor.withAlpha(50),
    );
    // Dot outline
    canvas.drawCircle(
      runnerPos,
      7,
      Paint()..color = const Color(0xFF0D1F17),
    );
    // Dot fill
    canvas.drawCircle(
      runnerPos,
      5,
      Paint()..color = primaryColor,
    );

    // ── KM markers (dots every ~25% of route) ───────────────────────────────
    final markerIndices = [
      (px.length * 0.25).round(),
      (px.length * 0.50).round(),
      (px.length * 0.75).round(),
    ];
    for (final idx in markerIndices) {
      if (idx >= px.length || progress < idx / totalSegments) continue;
      canvas.drawCircle(
        px[idx],
        3.5,
        Paint()..color = primaryColor.withAlpha(180),
      );
    }
  }

  void _drawPin(Canvas canvas, Offset pos, Color color, String label, Size size) {
    // Shadow
    canvas.drawCircle(
      pos.translate(0, 2),
      14,
      Paint()..color = Colors.black38,
    );
    // Circle
    canvas.drawCircle(pos, 12, Paint()..color = color);
    // Border
    canvas.drawCircle(
      pos,
      12,
      Paint()
        ..color = Colors.white
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
    // Label
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: Colors.black87,
          fontSize: label.length == 1 ? 11 : 9,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      pos - Offset(tp.width / 2, tp.height / 2),
    );
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      old.progress != progress ||
      old.pulseScale != pulseScale ||
      old.points != points ||
      old.isDark != isDark;
}

// ─────────────────────────────────────────────────────────────────────────────
// Helper widgets
// ─────────────────────────────────────────────────────────────────────────────

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 5),
        Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: color,
              ),
        ),
      ],
    );
  }
}
