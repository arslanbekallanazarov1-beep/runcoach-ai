import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../l10n/app_strings.dart';
import '../services/workout_history_service.dart';
import '../theme/elite_theme.dart';
import '../utils/duration_format.dart';
import '../widgets/app_surface_card.dart';
import 'analyze_run_screen.dart';

enum RunRecordingState { idle, running, paused }

class RecordRunScreen extends StatefulWidget {
  const RecordRunScreen({
    required this.workoutHistory,
    super.key,
    this.onFinishedHome,
    this.tokenProvider,
    this.locationStreamProvider,
  });

  final WorkoutHistoryService workoutHistory;
  final VoidCallback? onFinishedHome;
  final Future<String?> Function()? tokenProvider;

  /// Optional GPS stream override for tests without device hardware.
  final Stream<Position>? locationStreamProvider;

  @override
  State<RecordRunScreen> createState() => _RecordRunScreenState();
}

class _RecordRunScreenState extends State<RecordRunScreen> {
  final _formKey = GlobalKey<FormState>();
  final _distanceController = TextEditingController();
  final _durationController = TextEditingController();
  final _heartRateController = TextEditingController();

  bool _manualMode = false;
  RunRecordingState _recordingState = RunRecordingState.idle;
  int _elapsedSeconds = 0;
  double _gpsDistanceKm = 0.0;
  bool _hasGpsFix = false;
  int? _abandonedElapsedSeconds;
  Position? _lastPosition;
  Timer? _timer;
  StreamSubscription<Position>? _positionSub;

  bool _isSaving = false;
  String? _error;
  double? _savedDistanceKm;
  int? _savedTimeSeconds;

  @override
  void dispose() {
    _timer?.cancel();
    _positionSub?.cancel();
    _distanceController.dispose();
    _durationController.dispose();
    _heartRateController.dispose();
    super.dispose();
  }

  double get _livePaceMinPerKm {
    if (_gpsDistanceKm < 0.01 || _elapsedSeconds <= 0) return 0;
    return (_elapsedSeconds / 60.0) / _gpsDistanceKm;
  }

  void _switchToManualMode({int? prefillSeconds}) {
    _timer?.cancel();
    _timer = null;
    unawaited(_positionSub?.cancel());
    _positionSub = null;
    final secondsToFill = prefillSeconds ?? _abandonedElapsedSeconds;
    if (secondsToFill != null &&
        secondsToFill > 0 &&
        _durationController.text.trim().isEmpty) {
      _durationController.text = formatRunDuration(secondsToFill);
    }
    setState(() {
      _manualMode = true;
      _recordingState = RunRecordingState.idle;
      _hasGpsFix = false;
      _abandonedElapsedSeconds = null;
      _error = null;
    });
  }

  String _gpsErrorMessage(Object error, AppStrings strings) {
    if (error is PermissionDeniedException) {
      return strings.gpsPermissionDenied;
    }
    if (error is LocationServiceDisabledException) {
      return strings.gpsLocationDisabled;
    }
    return strings.gpsSignalUnavailable;
  }

  Future<void> _startGpsRun() async {
    final strings = AppStrings.of(context);
    setState(() {
      _error = null;
      _abandonedElapsedSeconds = null;
      _savedDistanceKm = null;
      _savedTimeSeconds = null;
    });

    if (widget.locationStreamProvider == null) {
      try {
        final enabled = await Geolocator.isLocationServiceEnabled();
        if (!enabled) {
          if (mounted) setState(() => _error = strings.gpsLocationDisabled);
          return;
        }
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          if (mounted) setState(() => _error = strings.gpsPermissionDenied);
          return;
        }
      } on Object catch (error) {
        if (mounted) {
          setState(() => _error = _gpsErrorMessage(error, strings));
        }
        return;
      }
    }

    _timer?.cancel();
    unawaited(_positionSub?.cancel());
    _positionSub = null;

    setState(() {
      _recordingState = RunRecordingState.running;
      _elapsedSeconds = 0;
      _gpsDistanceKm = 0.0;
      _hasGpsFix = false;
      _lastPosition = null;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSeconds++);
    });

    final Stream<Position> stream;
    try {
      stream = widget.locationStreamProvider ??
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 5,
            ),
          );
    } on Object catch (error) {
      _timer?.cancel();
      _timer = null;
      if (mounted) {
        setState(() {
          _recordingState = RunRecordingState.idle;
          _error = _gpsErrorMessage(error, strings);
        });
      }
      return;
    }

    _positionSub = stream.listen(
      (position) {
        if (!mounted || _recordingState != RunRecordingState.running) return;
        final prev = _lastPosition;
        var addedKm = 0.0;
        if (prev != null) {
          final meters = Geolocator.distanceBetween(
            prev.latitude,
            prev.longitude,
            position.latitude,
            position.longitude,
          );
          // Ignore GPS jitter (<2m) and impossible teleport spikes (>200m/sample).
          if (meters >= 2.0 && meters < 200.0) {
            addedKm = meters / 1000.0;
          }
        }
        _lastPosition = position;
        setState(() {
          _hasGpsFix = true;
          _error = null;
          _gpsDistanceKm += addedKm;
        });
      },
      onError: (Object error) {
        if (!mounted) return;
        final message = _gpsErrorMessage(error, strings);
        // If GPS fails immediately before any movement is recorded, stop the
        // session cleanly so the user does not hit a second "No GPS distance" error.
        if (_gpsDistanceKm < 0.01 && _elapsedSeconds < 2) {
          _timer?.cancel();
          _timer = null;
          unawaited(_positionSub?.cancel());
          _positionSub = null;
          setState(() {
            _recordingState = RunRecordingState.idle;
            _hasGpsFix = false;
            _error = message;
          });
        } else {
          setState(() => _error = message);
        }
      },
    );
  }

  void _pauseGpsRun() {
    _timer?.cancel();
    _timer = null;
    _positionSub?.pause();
    setState(() => _recordingState = RunRecordingState.paused);
  }

  void _resumeGpsRun() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSeconds++);
    });
    _positionSub?.resume();
    setState(() => _recordingState = RunRecordingState.running);
  }

  Future<void> _finishGpsRun() async {
    final strings = AppStrings.of(context);
    _timer?.cancel();
    _timer = null;
    unawaited(_positionSub?.cancel());
    _positionSub = null;

    final elapsed = _elapsedSeconds;
    final distance = _gpsDistanceKm;

    setState(() {
      _recordingState = RunRecordingState.idle;
      _hasGpsFix = false;
      _lastPosition = null;
    });

    if (distance < 0.01 || elapsed <= 0) {
      setState(() {
        _abandonedElapsedSeconds = elapsed > 0 ? elapsed : null;
        _error = strings.gpsNoMovement;
      });
      return;
    }

    await _persistRun(distanceKm: distance, timeSeconds: elapsed);
  }

  int? _parseDuration(String value) {
    final parts = value.trim().split(':');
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
      final totalSeconds = minutes * 60 + seconds;
      return totalSeconds > 0 ? totalSeconds : null;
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
      final totalSeconds = hours * 3600 + minutes * 60 + seconds;
      return totalSeconds > 0 ? totalSeconds : null;
    }
    return null;
  }

  Future<void> _saveManualRun() async {
    if (!_formKey.currentState!.validate()) return;
    final distanceKm =
        double.parse(_distanceController.text.trim().replaceAll(',', '.'));
    final timeSeconds = _parseDuration(_durationController.text)!;
    final heartRate = int.tryParse(_heartRateController.text.trim());
    await _persistRun(
      distanceKm: distanceKm,
      timeSeconds: timeSeconds,
      averageHeartRate: heartRate,
    );
  }

  Future<void> _persistRun({
    required double distanceKm,
    required int timeSeconds,
    int? averageHeartRate,
  }) async {
    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      await widget.workoutHistory.addWorkout(
        distanceKm: distanceKm,
        timeSeconds: timeSeconds,
        averageHeartRate: averageHeartRate,
      );
      if (!mounted) return;
      setState(() {
        _savedDistanceKm = distanceKm;
        _savedTimeSeconds = timeSeconds;
      });
    } on Exception {
      if (mounted) {
        setState(() => _error = AppStrings.of(context).runSaveFailed);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _startNewRun() {
    setState(() {
      _savedDistanceKm = null;
      _savedTimeSeconds = null;
      _elapsedSeconds = 0;
      _gpsDistanceKm = 0.0;
      _distanceController.clear();
      _durationController.clear();
      _heartRateController.clear();
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final isActiveGps = _recordingState != RunRecordingState.idle;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
          children: [
            Text(
              strings.recordRun,
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              strings.recordRunSubtitle,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment<bool>(
                  value: false,
                  label: Text(
                    strings.recordModeGps,
                    key: const ValueKey('record-mode-gps'),
                  ),
                  icon: const Icon(Icons.gps_fixed_rounded),
                ),
                ButtonSegment<bool>(
                  value: true,
                  label: Text(
                    strings.recordModeManual,
                    key: const ValueKey('record-mode-manual'),
                  ),
                  icon: const Icon(Icons.edit_note_rounded),
                ),
              ],
              selected: {_manualMode},
              onSelectionChanged: isActiveGps
                  ? null
                  : (selection) {
                      setState(() {
                        _manualMode = selection.first;
                        _error = null;
                      });
                    },
            ),
            const SizedBox(height: 20),
            if (!_manualMode)
              _buildGpsTrackerCard(context, strings, colorScheme)
            else
              _buildManualFormCard(context, strings, colorScheme),
            if (_error != null) ...[
              const SizedBox(height: 16),
              AppSurfaceCard(
                color: colorScheme.errorContainer,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _error!,
                      style: TextStyle(color: colorScheme.onErrorContainer),
                    ),
                    if (!_manualMode) ...[
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        key: const ValueKey('gps-switch-to-manual-button'),
                        onPressed: _switchToManualMode,
                        icon: const Icon(Icons.edit_note_rounded, size: 18),
                        label: Text(strings.switchToManual),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (_savedDistanceKm != null && _savedTimeSeconds != null) ...[
              const SizedBox(height: 16),
              AppSurfaceCard(
                color: colorScheme.primaryContainer,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      strings.runSavedLocally,
                      style: TextStyle(
                        color: colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${_savedDistanceKm!.toStringAsFixed(2)} ${strings.kilometersShort} · '
                      '${formatRunDuration(_savedTimeSeconds!)}',
                      style: TextStyle(color: colorScheme.onPrimaryContainer),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      key: const ValueKey('analyze-run-ai-button'),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => AnalyzeRunScreen(
                              languageCode:
                                  Localizations.localeOf(context).languageCode,
                              initialDistanceKm: _savedDistanceKm,
                              initialTimeSeconds: _savedTimeSeconds,
                              tokenProvider: widget.tokenProvider,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.auto_awesome_rounded),
                      label: Text(strings.analyzeRun),
                    ),
                    TextButton(
                      key: const ValueKey('new-run-button'),
                      onPressed: _startNewRun,
                      child: Text(strings.newRun),
                    ),
                    if (widget.onFinishedHome != null)
                      TextButton(
                        key: const ValueKey('finish-home-button'),
                        onPressed: widget.onFinishedHome,
                        child: Text(strings.toDashboard),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildGpsTrackerCard(
    BuildContext context,
    AppStrings strings,
    ColorScheme colorScheme,
  ) {
    final isRunning = _recordingState == RunRecordingState.running;
    final isPaused = _recordingState == RunRecordingState.paused;

    return AppSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Column(
              children: [
                Icon(
                  Icons.timer_rounded,
                  size: 32,
                  color: isRunning
                      ? EliteColors.stravaOrange
                      : colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 8),
                Text(
                  formatRunDuration(_elapsedSeconds),
                  key: const ValueKey('gps-timer-text'),
                  style: Theme.of(context).textTheme.displayMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  strings.duration,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                ),
                if (isRunning || isPaused) ...[
                  const SizedBox(height: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _hasGpsFix
                            ? Icons.gps_fixed_rounded
                            : Icons.gps_not_fixed_rounded,
                        size: 14,
                        color: _hasGpsFix
                            ? EliteColors.statusSuccess
                            : EliteColors.statusWarning,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _hasGpsFix
                            ? strings.gpsSignalLocked
                            : strings.gpsSearching,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: _hasGpsFix
                                  ? EliteColors.statusSuccess
                                  : EliteColors.statusWarning,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _LiveStatTile(
                  label: strings.distance,
                  value:
                      '${_gpsDistanceKm.toStringAsFixed(2)} ${strings.kilometersShort}',
                  valueKey: const ValueKey('gps-distance-text'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _LiveStatTile(
                  label: strings.pace,
                  value: formatPace(_livePaceMinPerKm),
                  valueKey: const ValueKey('gps-pace-text'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (_isSaving)
            const Center(child: CircularProgressIndicator())
          else if (_recordingState == RunRecordingState.idle)
            SizedBox(
              height: 56,
              child: FilledButton.icon(
                key: const ValueKey('gps-start-button'),
                onPressed: _startGpsRun,
                icon: const Icon(Icons.play_arrow_rounded, size: 28),
                label: Text(
                  strings.startRun,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: OutlinedButton.icon(
                      key: ValueKey(
                        isPaused ? 'gps-resume-button' : 'gps-pause-button',
                      ),
                      onPressed: isPaused ? _resumeGpsRun : _pauseGpsRun,
                      icon: Icon(
                        isPaused
                            ? Icons.play_arrow_rounded
                            : Icons.pause_rounded,
                      ),
                      label: Text(
                        isPaused ? strings.resumeRun : strings.pauseRun,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      key: const ValueKey('gps-finish-button'),
                      onPressed: _finishGpsRun,
                      style: FilledButton.styleFrom(
                        backgroundColor: EliteColors.statusError,
                      ),
                      icon: const Icon(Icons.stop_rounded),
                      label: Text(strings.finishRun),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildManualFormCard(
    BuildContext context,
    AppStrings strings,
    ColorScheme colorScheme,
  ) {
    return AppSurfaceCard(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              key: const ValueKey('record-distance-input'),
              controller: _distanceController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: strings.distance,
                suffixText: strings.kilometersShort,
                hintText: strings.runDistanceHint,
                helperText: strings.runDistanceHelper,
              ),
              validator: (value) {
                final distance = double.tryParse(
                  (value ?? '').trim().replaceAll(',', '.'),
                );
                if (distance == null || !distance.isFinite || distance <= 0) {
                  return strings.invalidDistance;
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const ValueKey('record-duration-input'),
              controller: _durationController,
              keyboardType: TextInputType.datetime,
              decoration: InputDecoration(
                labelText: strings.duration,
                hintText: strings.runDurationHint,
                helperText: strings.runDurationHelper,
              ),
              validator: (value) => _parseDuration(value ?? '') == null
                  ? strings.invalidDuration
                  : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const ValueKey('record-heart-rate-input'),
              controller: _heartRateController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: strings.averageHeartRate,
                suffixText: strings.bpm,
                hintText: strings.runHeartRateHint,
                helperText: strings.optional,
              ),
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty) return null;
                final heartRate = int.tryParse(text);
                return heartRate == null || heartRate <= 0
                    ? strings.invalidHeartRate
                    : null;
              },
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              key: const ValueKey('save-run-button'),
              onPressed: _isSaving ? null : _saveManualRun,
              icon: _isSaving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_rounded),
              label: Text(_isSaving ? strings.saving : strings.saveRun),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveStatTile extends StatelessWidget {
  const _LiveStatTile({
    required this.label,
    required this.value,
    this.valueKey,
  });

  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: EliteColors.backgroundElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.outlineVariant.withAlpha(45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            key: valueKey,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
        ],
      ),
    );
  }
}
