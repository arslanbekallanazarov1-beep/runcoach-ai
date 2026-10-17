import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/auth_user.dart';
import '../services/workout_history_service.dart';
import '../widgets/app_surface_card.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    required this.languageCode,
    required this.workoutHistory,
    this.user,
    super.key,
  });

  final String languageCode;
  final WorkoutHistoryService workoutHistory;
  final AuthUser? user;

  double get _thisWeekDistanceKm {
    final now = DateTime.now();
    final monday = now.subtract(Duration(days: now.weekday - 1));
    final startOfWeek = DateTime(monday.year, monday.month, monday.day);
    return workoutHistory.workouts
        .where((w) => w.date.isAfter(startOfWeek.subtract(const Duration(seconds: 1))))
        .fold(0.0, (sum, w) => sum + w.distanceKm);
  }

  String _formatPace(double pace) {
    if (pace <= 0) return '--';
    final minutes = pace.floor();
    final seconds = ((pace - minutes) * 60).round();
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  String _getAiTip(bool isRussian, int totalWorkouts, double thisWeekDist) {
    if (totalWorkouts == 0) {
      return isRussian
          ? '💡 Совет ИИ: Начните свою первую пробежку! Даже легкие 3-5 км заложат отличную базу для марафона в Алматы.'
          : '💡 AI Coach Tip: Start your first run! Even an easy 3-5 km run builds a great foundation for the Almaty Marathon.';
    }
    if (thisWeekDist >= 15) {
      return isRussian
          ? '🔥 Отличная неделя! Вы набрали уже $thisWeekDist км. Не забывайте про растяжку и качественное восстановление.'
          : '🔥 Great weekly volume! You have logged $thisWeekDist km. Remember recovery and stretching.';
    }
    return isRussian
       ? '🎯 Совет ИИ: Поддерживайте регулярность. Плавное увеличение объема поможет избежать травм и улучшить темп.'
       : '🎯 AI Coach Tip: Stay consistent. Gradual volume increases prevent injuries and improve pace.';
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final colorScheme = Theme.of(context).colorScheme;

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
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  languageCode == 'ru' ? 'Привет, ${user?.firstName ?? "Арысланбек"}! 🏃‍♂️' : 'Hello, ${user?.firstName ?? "Runner"}! 🏃‍♂️',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  languageCode == 'ru' ? 'Готовы к новым победам в Алматы?' : 'Ready for new achievements in Almaty?',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(color: colorScheme.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: colorScheme.primaryContainer,
                            child: Icon(Icons.bolt_rounded, color: colorScheme.primary, size: 28),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      AppSurfaceCard(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.psychology_rounded, color: colorScheme.primary, size: 22),
                                  const SizedBox(width: 8),
                                  Text(
                                    languageCode == 'ru' ? 'Советы от ИИ тренера' : 'AI Coach Tips',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _getAiTip(languageCode == 'ru', workoutHistory.totalWorkouts, _thisWeekDistanceKm),
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(height: 1.4),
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
                              Text(strings.overview, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Expanded(child: _StatCard(title: strings.thisWeek, value: thisWeek, subtitle: 'km', icon: Icons.directions_run_rounded, color: colorScheme.primary)),
                                  const SizedBox(width: 12),
                                  Expanded(child: _StatCard(title: strings.totalRuns, value: totalRuns, subtitle: strings.workouts, icon: Icons.timeline_rounded, color: Colors.orange)),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(child: _StatCard(title: strings.avgPace, value: avgPace, subtitle: 'min/km', icon: Icons.speed_rounded, color: Colors.green)),
                                  const SizedBox(width: 12),
                                  Expanded(child: _StatCard(title: strings.totalDistance, value: totalDistance, subtitle: 'km', icon: Icons.route_rounded, color: Colors.blue)),
                                ],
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
                              Row(
                                children: [
                                  Icon(Icons.info_outline_rounded, size: 20, color: colorScheme.primary),
                                  const SizedBox(width: 8),
                                  Text(strings.quickStart, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(strings.dashboardWelcome, style: Theme.of(context).textTheme.bodyMedium),
                            ],
                          ),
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
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
