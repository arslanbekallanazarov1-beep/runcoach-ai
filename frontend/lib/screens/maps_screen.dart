import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/workout_history_service.dart';
import '../widgets/app_surface_card.dart';

class MapsScreen extends StatefulWidget {
  const MapsScreen({
    required this.workoutHistory,
    super.key,
  });

  final WorkoutHistoryService workoutHistory;

  @override
  State<MapsScreen> createState() => _MapsScreenState();
}

class _MapsScreenState extends State<MapsScreen> {
  String _mapStyle = 'Standard';

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final isRu = strings.isRussian;

    return Scaffold(
      appBar: AppBar(
        title: Text(isRu ? 'Карты и маршруты' : 'Maps & Routes'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.layers_rounded),
            onSelected: (style) => setState(() => _mapStyle = style),
            itemBuilder: (context) => [
              PopupMenuItem(value: 'Standard', child: Text(isRu ? 'Стандартная' : 'Standard')),
              PopupMenuItem(value: 'Satellite', child: Text(isRu ? 'Спутник' : 'Satellite')),
              PopupMenuItem(value: 'Hybrid', child: Text(isRu ? 'Гибрид' : 'Hybrid')),
            ],
          ),
        ],
      ),
      body: Stack(
        children: [
          Container(
            color: colorScheme.surfaceContainerHighest.withAlpha(120),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.map_rounded, size: 72, color: colorScheme.primary.withAlpha(180)),
                  const SizedBox(height: 16),
                  Text(
                    isRu ? 'Интерактивная карта ($_mapStyle)' : 'Interactive Map ($_mapStyle)',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isRu ? 'Здесь отображаются ваши сохраненные треки и популярные сегменты.' : 'Your saved tracks and popular heatmaps appear here.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: AppSurfaceCard(
              child: Row(
                children: [
                  Icon(Icons.near_me_rounded, color: colorScheme.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      isRu ? 'Алматы, Казахстан • 3 сохраненных маршрута' : 'Almaty, Kazakhstan • 3 saved routes',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Chip(
                    label: Text(_mapStyle),
                    backgroundColor: colorScheme.primaryContainer,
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
