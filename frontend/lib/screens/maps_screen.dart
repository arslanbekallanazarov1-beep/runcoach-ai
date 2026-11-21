import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/almaty_route.dart';
import '../services/workout_history_service.dart';
import '../theme/elite_theme.dart';
import '../widgets/app_surface_card.dart';
import '../widgets/elevation_profile_card.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Maps Screen — Curated Kazakhstan Megacities Routes (Almaty, Astana, Shymkent)
// ─────────────────────────────────────────────────────────────────────────────

class MapsScreen extends StatefulWidget {
  const MapsScreen({
    required this.workoutHistory,
    this.onStartRun,
    super.key,
  });

  final WorkoutHistoryService workoutHistory;
  final VoidCallback? onStartRun;

  @override
  State<MapsScreen> createState() => _MapsScreenState();
}

class _MapsScreenState extends State<MapsScreen> with TickerProviderStateMixin {
  late final AnimationController _drawController;
  late final Animation<double> _drawProgress;

  late final AnimationController _pulseController;
  late final Animation<double> _pulseScale;

  KzCity _selectedCity = KzCity.almaty;
  int _selectedRouteIndex = 0;

  List<AlmatyRoute> get _cityRoutes => routesForCity(_selectedCity);

  @override
  void initState() {
    super.initState();

    _drawController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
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

  void _selectCity(KzCity city) {
    if (_selectedCity == city) return;
    setState(() {
      _selectedCity = city;
      _selectedRouteIndex = 0;
    });
    _drawController
      ..reset()
      ..forward();
  }

  void _selectRoute(int index) {
    if (_selectedRouteIndex == index) return;
    setState(() => _selectedRouteIndex = index);
    _drawController
      ..reset()
      ..forward();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final isRu = strings.isRussian;
    final colorScheme = Theme.of(context).colorScheme;

    final routes = _cityRoutes;
    final route = routes[_selectedRouteIndex.clamp(0, routes.length - 1)];

    return Scaffold(
      appBar: AppBar(
        title: Text(isRu ? 'Маршруты Казахстана' : 'Kazakhstan Routes'),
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
          // ── Megacity selector (Almaty / Astana / Shymkent) ───────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            child: Row(
              children: KzCity.values.map((city) {
                final selected = _selectedCity == city;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      key: ValueKey('city-chip-${city.name}'),
                      label: SizedBox(
                        width: double.infinity,
                        child: Text(
                          city.localizedName(isRu),
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      selected: selected,
                      onSelected: (_) => _selectCity(city),
                    ),
                  ),
                );
              }).toList(growable: false),
            ),
          ),

          // ── Route selector tabs ──────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 0),
            child: Row(
              children: List.generate(routes.length, (i) {
                final selected = _selectedRouteIndex == i;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => _selectRoute(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      padding: const EdgeInsets.symmetric(
                        vertical: 9,
                        horizontal: 6,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? EliteColors.stravaOrange
                            : EliteColors.backgroundCard,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        routes[i].localizedName(isRu),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? Colors.white
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),

          // ── Canvas map (Elite dark theme) ────────────────────────────────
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
                        points: route.canvasPoints,
                        progress: _drawProgress.value,
                        pulseScale: _pulseScale.value,
                        primaryColor: route.color,
                      ),
                      child: const SizedBox.expand(),
                    );
                  },
                ),
              ),
            ),
          ),

          // ── Bottom route details + elevation profile ─────────────────────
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
                          color: route.color.withAlpha(30),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.route_rounded,
                          color: route.color,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              route.localizedName(isRu),
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              '${route.city.localizedName(isRu)}, '
                              '${isRu ? 'Казахстан' : 'Kazakhstan'} · '
                              '${route.localizedDescription(isRu)}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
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
                        label:
                            '${route.distanceKm.toStringAsFixed(1)} ${strings.kilometersShort}',
                        color: EliteColors.stravaOrange,
                      ),
                      _StatPill(
                        icon: Icons.landscape_rounded,
                        label: '+${route.elevationGainMeters} m',
                        color: EliteColors.statusWarning,
                      ),
                      _StatPill(
                        icon: Icons.timer_outlined,
                        label: '~${route.estimatedMinutes} ${isRu ? 'мин' : 'min'}',
                        color: EliteColors.statusInfo,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ElevationProfileChart(route: route, height: 76),
                  if (widget.onStartRun != null) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        key: const ValueKey('maps-start-run'),
                        onPressed: () {
                          Navigator.of(context).pop();
                          widget.onStartRun!.call();
                        },
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(
                          isRu ? 'Пробежать этот маршрут' : 'Run this route',
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoutePainter extends CustomPainter {
  const _RoutePainter({
    required this.points,
    required this.progress,
    required this.pulseScale,
    required this.primaryColor,
  });

  final List<Offset> points;
  final double progress;
  final double pulseScale;
  final Color primaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = EliteColors.backgroundElevated,
    );

    final gridPaint = Paint()
      ..color = Colors.white.withAlpha(14)
      ..strokeWidth = 0.8;
    for (var i = 0; i <= 8; i++) {
      final x = size.width * i / 8;
      final y = size.height * i / 8;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final elevPath = Path()..moveTo(0, size.height * 0.78);
    for (var i = 0; i <= 40; i++) {
      final t = i / 40;
      final x = size.width * t;
      final wave = math.sin(t * math.pi * 3.0) * 0.04;
      final y = size.height * (0.78 - 0.16 * t * (1 - t) * 4 + wave);
      elevPath.lineTo(x, y);
    }
    elevPath
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      elevPath,
      Paint()..color = primaryColor.withAlpha(16),
    );

    if (points.length < 2) return;

    final px = points
        .map((p) => Offset(p.dx * size.width, p.dy * size.height))
        .toList(growable: false);

    final totalSegments = px.length - 1;
    final drawnFloat = progress * totalSegments;
    final drawnFull = drawnFloat.floor();
    final partial = drawnFloat - drawnFull;

    final animatedPath = Path()..moveTo(px[0].dx, px[0].dy);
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

    canvas.drawPath(
      animatedPath,
      Paint()
        ..color = primaryColor.withAlpha(45)
        ..strokeWidth = 16
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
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
    _drawPin(canvas, px.first, EliteColors.statusSuccess, 'S');

    final currentIdx = drawnFull.clamp(0, totalSegments - 1);
    final nextIdx = (currentIdx + 1).clamp(0, px.length - 1);
    final runnerPos = Offset(
      px[currentIdx].dx + (px[nextIdx].dx - px[currentIdx].dx) * partial,
      px[currentIdx].dy + (px[nextIdx].dy - px[currentIdx].dy) * partial,
    );

    canvas.drawCircle(
      runnerPos,
      12 * pulseScale,
      Paint()..color = primaryColor.withAlpha(55),
    );
    canvas.drawCircle(
      runnerPos,
      6,
      Paint()..color = EliteColors.backgroundPrimary,
    );
    canvas.drawCircle(
      runnerPos,
      4.5,
      Paint()..color = primaryColor,
    );
  }

  void _drawPin(Canvas canvas, Offset pos, Color color, String label) {
    canvas.drawCircle(pos, 11, Paint()..color = color);
    canvas.drawCircle(
      pos,
      11,
      Paint()
        ..color = Colors.white
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          color: Colors.black87,
          fontSize: 10,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      old.progress != progress ||
      old.pulseScale != pulseScale ||
      old.points != points ||
      old.primaryColor != primaryColor;
}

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
