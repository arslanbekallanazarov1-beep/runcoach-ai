import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../models/workout_history.dart';
import '../services/workout_history_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
// AI Coach Insights Card
// ─────────────────────────────────────────────────────────────────────────────

class AiCoachInsightsCard extends StatelessWidget {
  const AiCoachInsightsCard({
    required this.workoutHistory,
    required this.isRu,
    super.key,
  });

  final WorkoutHistoryService workoutHistory;
  final bool isRu;

  String _generateInsight(List<WorkoutHistory> workouts, bool ru) {
    if (workouts.isEmpty) {
      return ru
          ? 'Запишите первую пробежку — и я дам персональный разбор. Вы на верном пути! 🏃'
          : 'Log your first run and I\'ll give you a personal breakdown. You\'re on the right track! 🏃';
    }

    final last = workouts.first;
    final pace = last.paceMinPerKm;
    final dist = last.distanceKm;

    if (pace > 0 && pace < 5.5 && dist >= 5) {
      return ru
          ? '🔥 Отличная скорость на последней пробежке! Темп ${_fmt(pace)} /km — это зона 3–4. Сегодня добавьте лёгкий бег 30 мин для восстановления перед следующим интервальным блоком.'
          : '🔥 Great speed on your last run! Pace ${_fmt(pace)} /km puts you in Zone 3–4. Today, add an easy 30-min jog for recovery before your next interval block.';
    } else if (pace >= 5.5 && pace <= 6.5) {
      return ru
          ? '✅ Отличный темп ${_fmt(pace)} /km — классическая зона 2. Пульс держится стабильно. Завтра попробуйте темповую работу 4×1 км.'
          : '✅ Solid pace ${_fmt(pace)} /km — classic Zone 2. Heart rate is stable. Tomorrow, try 4×1 km tempo reps.';
    } else if (pace > 6.5) {
      return ru
          ? '💚 Лёгкий восстановительный бег ${_fmt(pace)} /km — именно то, что нужно. Организм адаптируется. Скоро можно добавить 1–2 км к длинной пробежке.'
          : '💚 Easy recovery run at ${_fmt(pace)} /km — exactly right. Your body is adapting. Soon you can add 1–2 km to your long run.';
    }

    return ru
        ? '📊 Анализирую ваши данные… Пробегите ещё несколько тренировок для точных рекомендаций.'
        : '📊 Analyzing your data… Run a few more sessions for precise recommendations.';
  }

  String _fmt(double pace) {
    final totalSeconds = (pace * 60).round();
    final m = totalSeconds ~/ 60;
    final s = totalSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final workouts = workoutHistory.workouts;
    final insight = _generateInsight(workouts, isRu);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1A3A28),
            Color(0xFF0D2318),
          ],
        ),
        border: Border.all(
          color: const Color(0xFF8FE0A8),
          width: 1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0xFF8FE0A8),
            blurRadius: 24,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF8FE0A8), Color(0xFFD7F36A)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: Color(0xFF0D2318),
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isRu ? 'AI Coach Insights' : 'AI Coach Insights',
                      style: const TextStyle(
                        color: Color(0xFF8FE0A8),
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        letterSpacing: 0.3,
                      ),
                    ),
                    Text(
                      isRu ? 'Персональный разбор' : 'Personal breakdown',
                      style: const TextStyle(
                        color: Color(0xFF6BA888),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF8FE0A8).withAlpha(38),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: const Color(0xFF8FE0A8).withAlpha(80),
                    ),
                  ),
                  child: const Text(
                    'AI',
                    style: TextStyle(
                      color: Color(0xFF8FE0A8),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            // Insight text
            Text(
              insight,
              style: const TextStyle(
                color: Color(0xFFD0ECD8),
                fontSize: 14,
                height: 1.55,
                fontWeight: FontWeight.w400,
              ),
            ),
            if (workouts.length >= 2) ...[
              const SizedBox(height: 18),
              const Divider(color: Color(0xFF2A4A38), height: 1),
              const SizedBox(height: 16),
              Text(
                isRu ? 'Темп последних пробежек' : 'Recent Pace Trend',
                style: const TextStyle(
                  color: Color(0xFF8FE0A8),
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 90,
                child: _PaceSparkline(workouts: workouts.take(7).toList()),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Pace Sparkline (mini line chart)
// ─────────────────────────────────────────────────────────────────────────────

class _PaceSparkline extends StatelessWidget {
  const _PaceSparkline({required this.workouts});

  final List<WorkoutHistory> workouts;

  @override
  Widget build(BuildContext context) {
    // Reverse so oldest is on left
    final reversed = workouts.reversed.toList();
    final spots = <FlSpot>[];
    for (var i = 0; i < reversed.length; i++) {
      final p = reversed[i].paceMinPerKm;
      if (p > 0) spots.add(FlSpot(i.toDouble(), p));
    }
    if (spots.isEmpty) return const SizedBox.shrink();

    final minY = spots.map((s) => s.y).reduce((a, b) => a < b ? a : b) - 0.3;
    final maxY = spots.map((s) => s.y).reduce((a, b) => a > b ? a : b) + 0.3;

    return LineChart(
      LineChartData(
        minY: minY,
        maxY: maxY,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: const FlTitlesData(show: false),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => const Color(0xFF1A3A28),
            getTooltipItems: (spots) => spots.map((s) {
              final m = s.y.floor();
              final sec = ((s.y - m) * 60).round();
              return LineTooltipItem(
                '$m:${sec.toString().padLeft(2, '0')}',
                const TextStyle(
                  color: Color(0xFF8FE0A8),
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              );
            }).toList(),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            curveSmoothness: 0.35,
            color: const Color(0xFF8FE0A8),
            barWidth: 2.5,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, pct, bar, idx) => FlDotCirclePainter(
                radius: 3.5,
                color: const Color(0xFFD7F36A),
                strokeWidth: 1.5,
                strokeColor: const Color(0xFF8FE0A8),
              ),
            ),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFF8FE0A8).withAlpha(64),
                  const Color(0xFF8FE0A8).withAlpha(0),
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
// Heart Rate Zones Chart — vertical progress bars (Strava/Garmin style)
// ─────────────────────────────────────────────────────────────────────────────

class HeartRateZonesChart extends StatelessWidget {
  const HeartRateZonesChart({
    required this.workouts,
    required this.isRu,
    this.maxHr,
    super.key,
  });

  final List<WorkoutHistory> workouts;
  final bool isRu;
  final int? maxHr;

  /// Computes actual share of recorded workout time spent in each HR zone
  /// (Z1–Z5) from workouts that have averageHeartRate. Uses the same % of
  /// max HR thresholds as backend `heart_rate.py`.
  Map<String, double> _computeZones() {
    final effectiveMaxHr =
        (maxHr != null && maxHr! > 0) ? maxHr!.toDouble() : 195.0;
    final secondsByZone = <String, double>{
      'Z1': 0,
      'Z2': 0,
      'Z3': 0,
      'Z4': 0,
      'Z5': 0,
    };
    var totalWeight = 0.0;

    for (final workout in workouts) {
      final hr = workout.averageHeartRate;
      if (hr == null || hr <= 0) continue;
      final weight =
          workout.timeSeconds > 0 ? workout.timeSeconds.toDouble() : 1.0;
      final pct = hr / effectiveMaxHr;
      final zoneKey = pct < 0.60
          ? 'Z1'
          : pct < 0.70
              ? 'Z2'
              : pct < 0.80
                  ? 'Z3'
                  : pct < 0.90
                      ? 'Z4'
                      : 'Z5';
      secondsByZone[zoneKey] = secondsByZone[zoneKey]! + weight;
      totalWeight += weight;
    }

    if (totalWeight <= 0) {
      return {'Z1': 0, 'Z2': 0, 'Z3': 0, 'Z4': 0, 'Z5': 0};
    }
    return {
      for (final entry in secondsByZone.entries)
        entry.key: (entry.value / totalWeight) * 100.0,
    };
  }

  @override
  Widget build(BuildContext context) {
    final zones = _computeZones();

    const zoneColors = [
      Color(0xFF4FC3F7), // Z1 – Very Light – blue
      Color(0xFF66BB6A), // Z2 – Light – green
      Color(0xFFFFD54F), // Z3 – Moderate – yellow
      Color(0xFFFF8A65), // Z4 – Hard – orange
      Color(0xFFEF5350), // Z5 – Maximum – red
    ];
    const zoneKeys = ['Z1', 'Z2', 'Z3', 'Z4', 'Z5'];
    final zoneNames = isRu
        ? ['Очень\nлёгкая', 'Лёгкая', 'Умерен-\nная', 'Тяжёлая', 'Макси-\nмум']
        : ['Very Light', 'Light', 'Moderate', 'Hard', 'Maximum'];

    final maxVal =
        zoneKeys.map((k) => zones[k] ?? 0).reduce((a, b) => a > b ? a : b);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(5, (i) {
        final key = zoneKeys[i];
        final value = zones[key] ?? 0;
        final fillFraction = maxVal > 0 ? value / maxVal : 0.0;

        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Percentage label
                Text(
                  '${value.round()}%',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: zoneColors[i],
                  ),
                ),
                const SizedBox(height: 4),
                // Bar track
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    height: 110,
                    child: Stack(
                      alignment: Alignment.bottomCenter,
                      children: [
                        // Track background
                        Container(
                          width: double.infinity,
                          height: 110,
                          decoration: BoxDecoration(
                            color: zoneColors[i].withAlpha(22),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        // Fill
                        if (fillFraction > 0)
                          FractionallySizedBox(
                            heightFactor: fillFraction.clamp(0.05, 1.0),
                          child: Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [
                                  zoneColors[i],
                                  zoneColors[i].withAlpha(180),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(6),
                              boxShadow: [
                                BoxShadow(
                                  color: zoneColors[i].withAlpha(80),
                                  blurRadius: 8,
                                  spreadRadius: 0,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                // Zone key (Z1–Z5)
                Text(
                  key,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: zoneColors[i],
                  ),
                ),
                const SizedBox(height: 2),
                // Zone name
                Text(
                  zoneNames[i],
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 9,
                        height: 1.3,
                      ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}
