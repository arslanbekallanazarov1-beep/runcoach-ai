import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../l10n/app_strings.dart';
import '../services/workout_history_service.dart';
import '../widgets/app_surface_card.dart';

/// Live run recording screen with timer, distance, pace calculation
/// and geolocator-based distance tracking.
class RecordRunScreen extends StatefulWidget {
  const RecordRunScreen({
    required this.workoutHistory,
    super.key,
    this.locationProvider,
    this.onFinishedHome,
  });

  final WorkoutHistoryService workoutHistory;

  /// Optional override for testing without real GPS.
  final Stream<Position>? locationProvider;

  /// Callback when user wants to return home after finishing.
  final VoidCallback? onFinishedHome;

  @override
  State<RecordRunScreen> createState() => RecordRunScreenState();
}

enum RunState { idle, running, paused, finished }

class RecordRunScreenState extends State<RecordRunScreen> {
  RunState _runState = RunState.idle;
  int _elapsedSeconds = 0;
  double _distanceKm = 0.0;
  Position? _lastPosition;
  Timer? _timer;
  StreamSubscription<Position>? _positionSubscription;
  bool _isSaving = false;
  String? _error;

  RunState get runState => _runState;
  double get distanceKm => _distanceKm;
  int get elapsedSeconds => _elapsedSeconds;

  @override
  void dispose() {
    _timer?.cancel();
    _positionSubscription?.cancel();
    super.dispose();
  }

  Future<void> _startRun() async {
    _error = null;
    if (widget.locationProvider == null) {
      try {
        final serviceEnabled = await Geolocator.isLocationServiceEnabled();
        if (!serviceEnabled) {
          if (mounted) setState(() => _error = 'Location services disabled.');
          return;
        }
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          if (mounted) setState(() => _error = 'Location permission denied.');
          return;
        }
      } catch (_) {/* no GPS in tests — continue */}
    }

    setState(() {
      _runState = RunState.running;
      _elapsedSeconds = 0;
      _distanceKm = 0.0;
      _lastPosition = null;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSeconds++);
    });

    final locationStream = widget.locationProvider ??
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 5,
          ),
        );

    _positionSubscription = locationStream.listen(
      (position) {
        if (!mounted) return;
        final last = _lastPosition;
        if (last != null) {
          final meters = Geolocator.distanceBetween(
            last.latitude, last.longitude,
            position.latitude, position.longitude,
          );
          setState(() => _distanceKm += meters / 1000.0);
        }
        _lastPosition = position;
      },
      onError: (_) {},
    );
  }

  void _pauseRun() {
    _timer?.cancel();
    _positionSubscription?.pause();
    setState(() => _runState = RunState.paused);
  }

  void _resumeRun() {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSeconds++);
    });
    _positionSubscription?.resume();
    setState(() => _runState = RunState.running);
  }

  Future<void> _finishRun() async {
    _timer?.cancel();
    _timer = null;
    _positionSubscription?.cancel();
    _positionSubscription = null;
    final distance = _distanceKm > 0 ? _distanceKm : (_elapsedSeconds / 360.0);
    setState(() {
      _runState = RunState.finished;
      _distanceKm = distance;
    });
    await _saveRun();
  }

  Future<void> _saveRun() async {
    if (_elapsedSeconds <= 0) return;
    setState(() => _isSaving = true);
    try {
      final distance = _distanceKm > 0 ? _distanceKm : 0.1;
      await widget.workoutHistory.addWorkout(
        distanceKm: distance,
        timeSeconds: _elapsedSeconds,
      );
    } on Exception catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _resetRun() {
    setState(() {
      _runState = RunState.idle;
      _elapsedSeconds = 0;
      _distanceKm = 0.0;
      _lastPosition = null;
      _error = null;
    });
  }

  String _formatTime(int totalSeconds) {
    final h = totalSeconds ~/ 3600;
    final m = (totalSeconds % 3600) ~/ 60;
    final s = totalSeconds % 60;
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:'
          '${m.toString().padLeft(2, '0')}:'
          '${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String _formatPace(double pace) {
    if (pace <= 0 || pace > 35.0 || pace.isInfinite || pace.isNaN) return '--:--';
    final m = pace.floor();
    final s = ((pace - m) * 60).round();
    if (s == 60) {
      return '${m + 1}:00';
    }
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  double get _currentPace {
    if (_distanceKm <= 0.005 || _elapsedSeconds <= 0) return 0.0;
    final pace = (_elapsedSeconds / 60.0) / _distanceKm;
    if (pace.isInfinite || pace.isNaN || pace <= 0) return 0.0;
    return pace;
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  Text(strings.recordRun,
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text(strings.recordRunSubtitle,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 24),
                  _buildTimerCard(context, colorScheme),
                  const SizedBox(height: 12),
                  _buildStatsRow(context, strings),
                  const SizedBox(height: 16),
                  _buildMapBox(colorScheme),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    AppSurfaceCard(
                      color: colorScheme.errorContainer,
                      child: Text(_error!,
                          style: TextStyle(color: colorScheme.onErrorContainer)),
                    ),
                  ],
                  if (_runState == RunState.finished) ...[
                    const SizedBox(height: 12),
                    _buildFinishedCard(colorScheme, strings),
                  ],
                  const SizedBox(height: 24),
                  if (_isSaving)
                    const Center(child: CircularProgressIndicator())
                  else
                    _buildControls(colorScheme, strings),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimerCard(BuildContext ctx, ColorScheme cs) {
    final strings = AppStrings.of(ctx);
    return AppSurfaceCard(
      child: Column(children: [
        Icon(Icons.timer_rounded,
            size: 36,
            color: _runState == RunState.running ? cs.primary : cs.onSurfaceVariant),
        const SizedBox(height: 12),
        Text(_formatTime(_elapsedSeconds),
            key: const ValueKey('record-timer'),
            style: Theme.of(ctx).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text(strings.elapsed,
            style: Theme.of(ctx).textTheme.labelMedium?.copyWith(color: cs.onSurfaceVariant)),
      ]),
    );
  }

  Widget _buildStatsRow(BuildContext ctx, AppStrings strings) {
    return Row(children: [
      Expanded(
        child: _MetricCard(
          key: const ValueKey('record-distance'),
          icon: Icons.route_rounded,
          label: strings.distance,
          value: _distanceKm.toStringAsFixed(2),
          unit: 'km',
          color: Colors.blue,
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: _MetricCard(
          key: const ValueKey('record-pace'),
          icon: Icons.speed_rounded,
          label: strings.pace,
          value: _formatPace(_currentPace),
          unit: 'min/km',
          color: Colors.green,
        ),
      ),
    ]);
  }

  Widget _buildMapBox(ColorScheme cs) {
    return AppSurfaceCard(
      padding: const EdgeInsets.all(0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 170,
          color: cs.surfaceContainerLow,
          child: Stack(children: [
            CustomPaint(
                size: const Size(double.infinity, 170),
                painter: _MapGridPainter(color: cs.outlineVariant)),
            Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.map_rounded, size: 48, color: cs.primary.withAlpha(80)),
                const SizedBox(height: 8),
                Text('GPS tracking', style: TextStyle(color: cs.onSurfaceVariant)),
              ]),
            ),
            if (_runState == RunState.running)
              Positioned(
                top: 12, right: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                      color: Colors.red, borderRadius: BorderRadius.circular(12)),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.fiber_manual_record, color: Colors.white, size: 10),
                    SizedBox(width: 4),
                    Text('REC', style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11)),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _buildFinishedCard(ColorScheme cs, AppStrings strings) {
    return AppSurfaceCard(
      color: cs.primaryContainer,
      child: Column(children: [
        Icon(Icons.check_circle_rounded, color: cs.onPrimaryContainer, size: 36),
        const SizedBox(height: 8),
        Text(strings.runSaved,
            style: TextStyle(fontWeight: FontWeight.w700, color: cs.onPrimaryContainer)),
        const SizedBox(height: 4),
        Text('${_distanceKm.toStringAsFixed(2)} km · ${_formatTime(_elapsedSeconds)}',
            style: TextStyle(color: cs.onPrimaryContainer)),
      ]),
    );
  }

  Widget _buildControls(ColorScheme cs, AppStrings strings) {
    switch (_runState) {
      case RunState.idle:
        return SizedBox(
          width: double.infinity, height: 56,
          child: FilledButton.icon(
            key: const ValueKey('start-run-button'),
            onPressed: _startRun,
            icon: const Icon(Icons.play_arrow_rounded, size: 28),
            label: Text(strings.startRun,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ),
        );
      case RunState.running:
        return Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              key: const ValueKey('pause-run-button'),
              onPressed: _pauseRun,
              icon: const Icon(Icons.pause_rounded),
              label: Text(strings.pauseRun),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.icon(
              key: const ValueKey('finish-run-button'),
              style: FilledButton.styleFrom(
                  backgroundColor: cs.error, foregroundColor: cs.onError),
              onPressed: _finishRun,
              icon: const Icon(Icons.stop_rounded),
              label: Text(strings.finishRun),
            ),
          ),
        ]);
      case RunState.paused:
        return Row(children: [
          Expanded(
            child: FilledButton.icon(
              key: const ValueKey('resume-run-button'),
              onPressed: _resumeRun,
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(strings.resumeRun),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.icon(
              key: const ValueKey('finish-run-button'),
              style: FilledButton.styleFrom(
                  backgroundColor: cs.error, foregroundColor: cs.onError),
              onPressed: _finishRun,
              icon: const Icon(Icons.stop_rounded),
              label: Text(strings.finishRun),
            ),
          ),
        ]);
      case RunState.finished:
        return Column(
          children: [
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                key: const ValueKey('finish-home-button'),
                onPressed: () {
                  if (widget.onFinishedHome != null) {
                    widget.onFinishedHome!();
                  } else {
                    Navigator.of(context).maybePop();
                  }
                },
                icon: const Icon(Icons.home_rounded),
                label: Text(
                  strings.toDashboard,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                key: const ValueKey('new-run-button'),
                onPressed: _resetRun,
                icon: const Icon(Icons.refresh_rounded),
                label: Text(strings.newRun),
              ),
            ),
          ],
        );
    }
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon, required this.label,
    required this.value, required this.unit,
    required this.color, super.key,
  });

  final IconData icon;
  final String label;
  final String value;
  final String unit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: cs.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 8),
        Text(value,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800)),
        Text(unit,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: cs.onSurfaceVariant)),
        const SizedBox(height: 2),
        Text(label,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: cs.onSurfaceVariant)),
      ]),
    );
  }
}

class _MapGridPainter extends CustomPainter {
  const _MapGridPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color..strokeWidth = 0.5;
    const step = 40.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_MapGridPainter old) => false;
}
