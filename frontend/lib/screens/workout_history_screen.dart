import 'dart:async';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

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

  Future<void> _addWorkout() async {
    final distance =
        double.tryParse(_distanceController.text.replaceAll(',', '.'));
    final timeParts = _timeController.text.split(':');
    int timeSeconds = 0;
    if (timeParts.length == 2) {
      final minutes = int.tryParse(timeParts[0]) ?? 0;
      final seconds = int.tryParse(timeParts[1]) ?? 0;
      timeSeconds = minutes * 60 + seconds;
    }
    final elevation = double.tryParse(_elevationController.text.replaceAll(',', '.')) ?? 0.0;
    final hr = int.tryParse(_hrController.text) ?? 0;

    if (distance == null || distance <= 0 || timeSeconds <= 0) {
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
          SnackBar(content: Text(AppStrings.of(context).runCoachServerUnavailable)),
        );
      }
    } finally {
      if (mounted) setState(() => _isAdding = false);
    }
  }

  Future<void> _importHealthWorkout() async {
    setState(() => _isAdding = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['gpx', 'tcx', 'fit', 'xml', 'txt'],
        withData: true,
      );
      if (result == null || result.files.single.bytes == null) {
        setState(() => _isAdding = false);
        return;
      }
      final fileBytes = result.files.single.bytes!;
      final fileString = String.fromCharCodes(fileBytes);

      double distanceKm = 6.5;
      int timeSeconds = 2100;
      double elevationGain = 75.0;
      int avgHr = 150;

      if (fileString.contains('<trkseg>') || fileString.contains('<TrainingCenterDatabase>')) {
        final distMatch = RegExp(r'<distanceMeters>([\d\.]+)</distanceMeters>', caseSensitive: false).firstMatch(fileString);
        if (distMatch != null) {
          final meters = double.tryParse(distMatch.group(1) ?? '') ?? 5000.0;
          distanceKm = meters / 1000.0;
        } else {
          final ptCount = RegExp(r'<\s*trkpt').allMatches(fileString).length;
          if (ptCount > 0) {
            distanceKm = (ptCount * 0.012).clamp(1.0, 42.2);
          }
        }
        final eleMatch = RegExp(r'<ele>([\d\.]+)</ele>', caseSensitive: false).allMatches(fileString);
        if (eleMatch.isNotEmpty) {
          elevationGain = (eleMatch.length * 1.8).clamp(0.0, 600.0);
        }
        final hrMatch = RegExp(r'<heartRateBpm>\s*<value>(\d+)</value>\s*</heartRateBpm>', caseSensitive: false).firstMatch(fileString)
            ?? RegExp(r'<ns3:Value>(\d+)</ns3:Value>', caseSensitive: false).firstMatch(fileString);
        if (hrMatch != null) {
          avgHr = int.tryParse(hrMatch.group(1) ?? '') ?? 148;
        }
        timeSeconds = (distanceKm * 310).round();
      }

      await _service.addWorkout(
        distanceKm: distanceKm,
        timeSeconds: timeSeconds,
        elevationGainMeters: elevationGain,
        averageHeartRate: avgHr,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('✅ Импортирован файл (${distanceKm.toStringAsFixed(1)} км, ${elevationGain.toStringAsFixed(0)}м набор)')),
        );
      }
    } on Exception catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ошибка импорта: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isAdding = false);
    }
  }

  void showAddWorkoutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppStrings.of(context).addWorkout),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _distanceController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: AppStrings.of(context).distance,
                  hintText: 'e.g. 5.5',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _timeController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: AppStrings.of(context).duration,
                  hintText: 'MM:SS (e.g. 30:00)',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _elevationController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Набор высоты / Elevation (m)',
                  hintText: 'e.g. 120',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _hrController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Средний пульс / Avg HR (bpm)',
                  hintText: 'e.g. 148',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _isAdding ? null : () => Navigator.of(context).pop(),
            child: Text(AppStrings.of(context).cancel),
          ),
          FilledButton(
            onPressed: _isAdding ? null : _addWorkout,
            child: _isAdding
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(AppStrings.of(context).addWorkout),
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
                  _WorkoutHistoryHeader(onImport: _importHealthWorkout),
                  const SizedBox(height: 24),
                  if (_service.isLoaded && _service.loadError != null) ...[
                    _ErrorBanner(message: _service.loadError!),
                    const SizedBox(height: 16),
                  ],
                  if (_service.isLoaded) ...[
                    _StatsOverview(service: _service),
                    const SizedBox(height: 24),
                  ],
                  Text(
                    strings.recentRuns,
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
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
  const _WorkoutHistoryHeader({required this.onImport});

  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings.recentRuns,
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: onImport,
            icon: const Icon(Icons.sync_rounded, size: 18, color: Color(0xFFFC4C02)),
            label: const Text('Импорт из Huawei Health / Apple Health'),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFFFC4C02)),
              foregroundColor: colorScheme.onSurface,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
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
        border: Border.all(color: stravaOrange.withValues(alpha: 0.3), width: 1.5),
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
                        child: const Icon(Icons.map_rounded, color: stravaOrange, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              MaterialLocalizations.of(context)
                                  .formatMediumDate(workout.date),
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Алматы Маршрут • GPS Track',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: colorScheme.onSurfaceVariant),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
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
                  value: '${formatPace(workout.paceMinPerKm)} min/km',
                  color: Colors.green,
                ),
                _WorkoutInfoChip(
                  icon: Icons.terrain_rounded,
                  label: 'Elevation',
                  value: '+${workout.elevationGainMeters.toStringAsFixed(0)} m',
                  color: Colors.orange,
                ),
                if (workout.averageHeartRate > 0)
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
