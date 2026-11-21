import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/auth_user.dart';
import '../models/workout_history.dart';
import '../services/workout_history_service.dart';
import '../theme/elite_theme.dart';
import '../widgets/ai_coach_insights_card.dart';
import '../widgets/app_surface_card.dart';
import 'analyze_run_screen.dart';
import 'maps_screen.dart';
import 'weather_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    required this.languageCode,
    required this.workoutHistory,
    this.user,
    this.onRecordRun,
    this.tokenProvider,
    super.key,
  });

  final String languageCode;
  final WorkoutHistoryService workoutHistory;
  final AuthUser? user;
  final VoidCallback? onRecordRun;
  final Future<String?> Function()? tokenProvider;

  double get _thisWeekDistanceKm {
    final now = DateTime.now();
    final monday = now.subtract(Duration(days: now.weekday - 1));
    final startOfWeek = DateTime(monday.year, monday.month, monday.day);
    return workoutHistory.workouts
        .where((w) =>
            w.date.isAfter(startOfWeek.subtract(const Duration(seconds: 1))))
        .fold(0.0, (sum, w) => sum + w.distanceKm);
  }

  String _formatPace(double pace) {
    if (!pace.isFinite || pace <= 0) return '--';
    final totalSeconds = (pace * 60).round();
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final isRu = languageCode == 'ru';
    return AnimatedBuilder(
      animation: workoutHistory,
      builder: (context, child) {
        final totalDistance = workoutHistory.totalDistanceKm.toStringAsFixed(1);
        final totalRuns = workoutHistory.totalWorkouts.toString();
        final avgPace = _formatPace(workoutHistory.averagePaceMinPerKm);
        final thisWeek = _thisWeekDistanceKm.toStringAsFixed(1);
        return Scaffold(
          body: SafeArea(
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isRu
                                      ? 'Привет, ${user?.firstName ?? "Бегун"}! 🏃'
                                      : 'Hello, ${user?.firstName ?? "Runner"}! 🏃',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  isRu
                                      ? 'Небольшой прогресс с каждой пробежкой.'
                                      : 'A little progress, every run.',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(
                                          color: colorScheme.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 54,
                              child: FilledButton.icon(
                                key: const ValueKey('dashboard-record-run'),
                                onPressed: onRecordRun,
                                icon: const Icon(
                                    Icons.play_circle_filled_rounded,
                                    size: 24),
                                label: Text(strings.recordRun,
                                    style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: SizedBox(
                              height: 54,
                              child: OutlinedButton.icon(
                                key: const ValueKey('dashboard-analyze-run'),
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => AnalyzeRunScreen(
                                        languageCode: languageCode,
                                        tokenProvider: tokenProvider,
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.auto_awesome_rounded,
                                    size: 22),
                                label: Text(
                                  isRu ? 'Анализ' : 'Analyze',
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      GestureDetector(
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => WeatherScreen(
                                languageCode: languageCode,
                                tokenProvider: tokenProvider,
                              ),
                            ),
                          );
                        },
                        child: AppSurfaceCard(
                          child: Row(
                            children: [
                              Icon(
                                Icons.cloud_outlined,
                                size: 36,
                                color: colorScheme.primary,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      strings.weatherNav,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      strings.weatherIntro,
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
                              Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 14,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      GestureDetector(
                        key: const ValueKey('dashboard-kz-routes'),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => MapsScreen(
                                workoutHistory: workoutHistory,
                                onStartRun: onRecordRun,
                              ),
                            ),
                          );
                        },
                        child: AppSurfaceCard(
                          child: Row(
                            children: [
                              Icon(
                                Icons.map_rounded,
                                size: 32,
                                color: colorScheme.primary,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      isRu
                                          ? 'Маршруты Казахстана'
                                          : 'Kazakhstan Routes',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      isRu
                                          ? 'Алматы · Астана · Шымкент'
                                          : 'Almaty · Astana · Shymkent',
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
                              Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 14,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      AppSurfaceCard(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(strings.overview,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w700)),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Expanded(
                                      child: _StatCard(
                                          title: strings.thisWeek,
                                          value: thisWeek,
                                          subtitle: 'km',
                                          icon: Icons.directions_run_rounded,
                                          color: colorScheme.primary)),
                                  const SizedBox(width: 12),
                                  Expanded(
                                      child: _StatCard(
                                          title: strings.totalRuns,
                                          value: totalRuns,
                                          subtitle: strings.workouts,
                                          icon: Icons.timeline_rounded,
                                          color: EliteColors.stravaOrange)),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                      child: _StatCard(
                                          title: strings.avgPace,
                                          value: avgPace,
                                          subtitle: '/km',
                                          icon: Icons.speed_rounded,
                                          color: EliteColors.statusSuccess)),
                                  const SizedBox(width: 12),
                                  Expanded(
                                      child: _StatCard(
                                          title: strings.totalDistance,
                                          value: totalDistance,
                                          subtitle: 'km',
                                          icon: Icons.route_rounded,
                                          color: EliteColors.statusInfo)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (workoutHistory.workouts.any((workout) =>
                          workout.averageHeartRate != null &&
                          workout.averageHeartRate! > 0)) ...[
                        const SizedBox(height: 14),
                        AppSurfaceCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.favorite_rounded,
                                    size: 20,
                                    color: EliteColors.statusError,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    isRu ? 'Зоны пульса' : 'Heart Rate Zones',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              HeartRateZonesChart(
                                workouts: workoutHistory.workouts,
                                isRu: isRu,
                                maxHr: user?.maxHr ??
                                    (user?.age != null
                                        ? 220 - user!.age!
                                        : null),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      AppSurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Row(
                                    children: [
                                      Icon(Icons.history_rounded,
                                          size: 20, color: colorScheme.primary),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          strings.recentActivities,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                  fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (workoutHistory.workouts.isNotEmpty) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: colorScheme.primaryContainer,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '${workoutHistory.workouts.length}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color:
                                                colorScheme.onPrimaryContainer,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (workoutHistory.workouts.isEmpty)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8),
                                child: Text(
                                  strings.noRecentActivities,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                ),
                              )
                            else
                              ...workoutHistory.workouts.take(4).map(
                                    (run) => _RecentRunCard(
                                      run: run,
                                      formatPace: _formatPace,
                                    ),
                                  ),
                          ],
                        ),
                      ),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1C),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withAlpha(40), width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x20000000),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withAlpha(25),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: Colors.white,
                ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: color.withAlpha(200),
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 11,
                ),
          ),
        ],
      ),
    );
  }
}

class _RecentRunCard extends StatelessWidget {
  const _RecentRunCard({
    required this.run,
    required this.formatPace,
  });

  final WorkoutHistory run;
  final String Function(double) formatPace;

  String _formatDuration(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    final h = m ~/ 60;
    if (h > 0) {
      final remM = m % 60;
      return '${h}h ${remM}m';
    }
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.inDays == 0 && date.day == now.day) {
      return 'Today, ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    }
    return '${date.day} ${_monthName(date.month)}, ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  String _monthName(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    if (month >= 1 && month <= 12) return months[month - 1];
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant.withAlpha(40)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: cs.primary.withAlpha(25),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.directions_run_rounded,
                  color: cs.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            '${run.distanceKm.toStringAsFixed(2)} km',
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            _formatDate(run.date),
                            overflow: TextOverflow.ellipsis,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: cs.onSurfaceVariant,
                                      fontSize: 11,
                                    ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.timer_outlined,
                                size: 13, color: cs.onSurfaceVariant),
                            const SizedBox(width: 4),
                            Text(
                              _formatDuration(run.timeSeconds),
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: cs.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.speed_rounded,
                                size: 13, color: cs.onSurfaceVariant),
                            const SizedBox(width: 4),
                            Text(
                              '${formatPace(run.paceMinPerKm)} /km',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: cs.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ),
                        if (run.elevationGainMeters > 0)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.landscape_rounded,
                                  size: 13, color: cs.onSurfaceVariant),
                              const SizedBox(width: 3),
                              Text(
                                '+${run.elevationGainMeters.round()}m',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: cs.onSurfaceVariant,
                                    ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
