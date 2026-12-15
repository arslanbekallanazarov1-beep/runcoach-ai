import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/workout_history.dart';
import '../services/workout_history_service.dart';
import '../utils/duration_format.dart';
import '../widgets/app_surface_card.dart';

class WorkoutHistoryScreen extends StatefulWidget {
  const WorkoutHistoryScreen({
    required this.languageCode,
    super.key,
    this.service,
  });

  final String languageCode;
  final WorkoutHistoryService? service;

  @override
  State<WorkoutHistoryScreen> createState() => WorkoutHistoryScreenState();
}

class WorkoutHistoryScreenState extends State<WorkoutHistoryScreen> {
  late final WorkoutHistoryService _service;
  late final bool _ownsService;
  final _distanceController = TextEditingController();
  final _timeController = TextEditingController();
  final _elevationController = TextEditingController();
  final _hrController = TextEditingController();
  final Set<String> _deletingWorkoutIds = {};
  bool _isAdding = false;

  @override
  void initState() {
    super.initState();
    _ownsService = widget.service == null;
    _service = widget.service ?? WorkoutHistoryService();
    _service.addListener(_onHistoryChanged);
    unawaited(_service.load());
  }

  void _onHistoryChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _distanceController.dispose();
    _timeController.dispose();
    _elevationController.dispose();
    _hrController.dispose();
    _service.removeListener(_onHistoryChanged);
    if (_ownsService) _service.dispose();
    super.dispose();
  }

  int? _parseDurationSeconds(String raw) {
    final parts = raw.trim().split(':');
    if (parts.length == 2) {
      final minutes = int.tryParse(parts[0]);
      final seconds = int.tryParse(parts[1]);
      if (minutes == null ||
          seconds == null ||
          minutes < 0 ||
          seconds < 0 ||
          seconds >= 60) {
        return null;
      }
      final total = minutes * 60 + seconds;
      return total > 0 ? total : null;
    }
    if (parts.length == 3) {
      final hours = int.tryParse(parts[0]);
      final minutes = int.tryParse(parts[1]);
      final seconds = int.tryParse(parts[2]);
      if (hours == null ||
          minutes == null ||
          seconds == null ||
          hours < 0 ||
          minutes < 0 ||
          minutes >= 60 ||
          seconds < 0 ||
          seconds >= 60) {
        return null;
      }
      final total = hours * 3600 + minutes * 60 + seconds;
      return total > 0 ? total : null;
    }
    return null;
  }

  Future<void> _addWorkout() async {
    final distance =
        double.tryParse(_distanceController.text.replaceAll(',', '.'));
    final timeSeconds = _parseDurationSeconds(_timeController.text);
    final elevation =
        double.tryParse(_elevationController.text.replaceAll(',', '.')) ?? 0.0;
    final hr = int.tryParse(_hrController.text.trim());

    if (distance == null ||
        !distance.isFinite ||
        distance <= 0 ||
        timeSeconds == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.of(context).invalidRunDetails)),
      );
      return;
    }

    setState(() => _isAdding = true);
    try {
      await _service.addWorkout(
        distanceKm: distance,
        timeSeconds: timeSeconds,
        elevationGainMeters: elevation,
        averageHeartRate: hr,
      );
      if (mounted) {
        Navigator.of(context).pop();
        _distanceController.clear();
        _timeController.clear();
        _elevationController.clear();
        _hrController.clear();
      }
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppStrings.of(context).runSaveFailed),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isAdding = false);
    }
  }

  void showAddWorkoutDialog() {
    final strings = AppStrings.of(context);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.addWorkout),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _distanceController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: strings.distance,
                  suffixText: strings.kilometersShort,
                  hintText: strings.runDistanceHint,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _timeController,
                keyboardType: TextInputType.datetime,
                decoration: InputDecoration(
                  labelText: strings.duration,
                  hintText: strings.runDurationHint,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _elevationController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: strings.elevationLabel,
                  hintText: '120',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _hrController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: strings.avgHrLabel,
                  hintText: strings.runHeartRateHint,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _isAdding ? null : () => Navigator.of(context).pop(),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: _isAdding ? null : _addWorkout,
            child: _isAdding
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(strings.addWorkout),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _WorkoutHistoryHeader(onAdd: showAddWorkoutDialog),
                  const SizedBox(height: 24),
                  if (_service.isLoaded && _service.loadError != null) ...[
                    _ErrorBanner(message: _service.loadError!),
                    const SizedBox(height: 16),
                  ],
                  if (_service.isLoaded) ...[
                    _StatsOverview(service: _service),
                    const SizedBox(height: 20),
                  ],
                  if (!_service.isLoaded)
                    const Center(child: CircularProgressIndicator())
                  else if (_service.workouts.isEmpty)
                    _EmptyState(
                      message: strings.noRuns,
                      onAdd: showAddWorkoutDialog,
                    )
                  else
                    ..._service.workouts.map(
                      (workout) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _WorkoutCard(
                          workout: workout,
                          isDeleting: _deletingWorkoutIds.contains(workout.id),
                          onDelete: () => _confirmDelete(workout),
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
  }

  Future<void> _confirmDelete(WorkoutHistory workout) async {
    final strings = AppStrings.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.deleteWorkout),
        content: Text(strings.deleteWorkoutConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: colorScheme.error,
            ),
            child: Text(strings.deleteWorkout),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deletingWorkoutIds.add(workout.id));
    try {
      await _service.removeWorkout(workout.id);
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(strings.historyDeleteFailed)),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _deletingWorkoutIds.remove(workout.id));
      }
    }
  }
}

class _WorkoutHistoryHeader extends StatelessWidget {
  const _WorkoutHistoryHeader({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);

    return Row(
      children: [
        Expanded(
          child: Text(
            strings.recentRuns,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filledTonal(
          key: const ValueKey('history-add-workout-button'),
          tooltip: strings.addWorkout,
          onPressed: onAdd,
          icon: const Icon(Icons.add_rounded),
        ),
      ],
    );
  }
}

class _StatsOverview extends StatelessWidget {
  const _StatsOverview({required this.service});

  final WorkoutHistoryService service;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      children: [
        Expanded(
          child: _StatCard(
            title: strings.totalDistance,
            value:
                '${service.totalDistanceKm.toStringAsFixed(1)} ${strings.kilometersShort}',
            icon: Icons.directions_run_rounded,
            color: colorScheme.primary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatCard(
            title: strings.totalTime,
            value: formatRunDuration(service.totalTimeSeconds),
            icon: Icons.timer_rounded,
            color: Colors.blue,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatCard(
            title: strings.avgPace,
            value: service.averagePaceMinPerKm > 0
                ? formatPace(service.averagePaceMinPerKm)
                : '--',
            icon: Icons.speed_rounded,
            color: Colors.green,
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return AppSurfaceCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 12),
            Text(
              value,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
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
      ),
    );
  }
}

class _WorkoutCard extends StatelessWidget {
  const _WorkoutCard({
    required this.workout,
    required this.isDeleting,
    required this.onDelete,
  });

  final WorkoutHistory workout;
  final bool isDeleting;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    const stravaOrange = Color(0xFFFC4C02);

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border:
            Border.all(color: stravaOrange.withValues(alpha: 0.3), width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: stravaOrange.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.map_rounded,
                            color: stravaOrange, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          MaterialLocalizations.of(context)
                              .formatMediumDate(workout.date),
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: isDeleting
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          Icons.delete_outline_rounded,
                          color: colorScheme.error,
                        ),
                  onPressed: isDeleting ? null : onDelete,
                  tooltip: strings.deleteWorkout,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _WorkoutInfoChip(
                  icon: Icons.directions_run_rounded,
                  label: strings.distance,
                  value:
                      '${workout.distanceKm.toStringAsFixed(2)} ${strings.kilometersShort}',
                  color: colorScheme.primary,
                ),
                _WorkoutInfoChip(
                  icon: Icons.timer_rounded,
                  label: strings.duration,
                  value: formatRunDuration(workout.timeSeconds),
                  color: Colors.blue,
                ),
                _WorkoutInfoChip(
                  icon: Icons.speed_rounded,
                  label: strings.pace,
                  value: formatPace(workout.paceMinPerKm),
                  color: Colors.green,
                ),
                if (workout.elevationGainMeters > 0)
                  _WorkoutInfoChip(
                    icon: Icons.terrain_rounded,
                    label: 'Elevation',
                    value: '+${workout.elevationGainMeters.toStringAsFixed(0)} m',
                    color: Colors.orange,
                  ),
                if (workout.averageHeartRate != null &&
                    workout.averageHeartRate! > 0)
                  _WorkoutInfoChip(
                    icon: Icons.favorite_rounded,
                    label: 'Avg HR',
                    value: '${workout.averageHeartRate} bpm',
                    color: Colors.red,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkoutInfoChip extends StatelessWidget {
  const _WorkoutInfoChip({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.message,
    required this.onAdd,
  });

  final String message;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    return AppSurfaceCard(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            Icon(
              Icons.directions_run_rounded,
              size: 64,
              color: colorScheme.primary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            if (onAdd != null) ...[
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add_rounded),
                label: Text(strings.addWorkout),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child:
          Text(message, style: TextStyle(color: colorScheme.onErrorContainer)),
    );
  }
}
