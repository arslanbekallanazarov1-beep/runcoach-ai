import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/workout_history_service.dart';
import '../utils/duration_format.dart';
import '../widgets/app_surface_card.dart';
import 'analyze_run_screen.dart';

class RecordRunScreen extends StatefulWidget {
  const RecordRunScreen({
    required this.workoutHistory,
    super.key,
    this.onFinishedHome,
    this.tokenProvider,
  });

  final WorkoutHistoryService workoutHistory;
  final VoidCallback? onFinishedHome;
  final Future<String?> Function()? tokenProvider;

  @override
  State<RecordRunScreen> createState() => _RecordRunScreenState();
}

class _RecordRunScreenState extends State<RecordRunScreen> {
  final _formKey = GlobalKey<FormState>();
  final _distanceController = TextEditingController();
  final _durationController = TextEditingController();
  final _heartRateController = TextEditingController();

  bool _isSaving = false;
  String? _error;
  double? _savedDistanceKm;
  int? _savedTimeSeconds;

  @override
  void dispose() {
    _distanceController.dispose();
    _durationController.dispose();
    _heartRateController.dispose();
    super.dispose();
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

  Future<void> _saveRun() async {
    if (!_formKey.currentState!.validate()) return;
    final distanceKm =
        double.parse(_distanceController.text.trim().replaceAll(',', '.'));
    final timeSeconds = _parseDuration(_durationController.text)!;
    final heartRate = int.tryParse(_heartRateController.text.trim());

    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      await widget.workoutHistory.addWorkout(
        distanceKm: distanceKm,
        timeSeconds: timeSeconds,
        averageHeartRate: heartRate,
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
            const SizedBox(height: 24),
            AppSurfaceCard(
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
                        if (distance == null ||
                            !distance.isFinite ||
                            distance <= 0) {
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
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Text(
                        _error!,
                        style: TextStyle(color: colorScheme.error),
                      ),
                    ],
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      key: const ValueKey('save-run-button'),
                      onPressed: _isSaving ? null : _saveRun,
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
            ),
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
}
