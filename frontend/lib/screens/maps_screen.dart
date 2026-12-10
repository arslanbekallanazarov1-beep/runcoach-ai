import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../l10n/app_strings.dart';
import '../models/almaty_route.dart';
import '../services/workout_history_service.dart';
import '../theme/elite_theme.dart';
import '../widgets/app_surface_card.dart';
import '../widgets/elevation_profile_card.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Maps Screen — Interactive OpenStreetMap with streets, parks & KZ megacities
// ─────────────────────────────────────────────────────────────────────────────

class MapsScreen extends StatefulWidget {
  const MapsScreen({
    required this.workoutHistory,
    this.onStartRun,
    this.tileProvider,
    super.key,
  });

  final WorkoutHistoryService workoutHistory;
  final VoidCallback? onStartRun;

  /// Optional tile provider override for offline widget tests.
  final TileProvider? tileProvider;

  @override
  State<MapsScreen> createState() => _MapsScreenState();
}

class _MapsScreenState extends State<MapsScreen> {
  final MapController _mapController = MapController();

  KzCity _selectedCity = KzCity.almaty;
  int _selectedRouteIndex = 0;

  List<AlmatyRoute> get _cityRoutes => routesForCity(_selectedCity);

  AlmatyRoute get _currentRoute {
    final routes = _cityRoutes;
    return routes[_selectedRouteIndex.clamp(0, routes.length - 1)];
  }

  void _focusRoute(AlmatyRoute route) {
    _mapController.move(route.center, 14.2);
  }

  void _selectCity(KzCity city) {
    if (_selectedCity == city) return;
    setState(() {
      _selectedCity = city;
      _selectedRouteIndex = 0;
    });
    _focusRoute(_currentRoute);
  }

  void _selectRoute(int index) {
    if (_selectedRouteIndex == index) return;
    setState(() => _selectedRouteIndex = index);
    _focusRoute(_currentRoute);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final isRu = strings.isRussian;
    final colorScheme = Theme.of(context).colorScheme;

    final routes = _cityRoutes;
    final route = _currentRoute;

    return Scaffold(
      appBar: AppBar(
        title: Text(isRu ? 'Маршруты Казахстана' : 'Kazakhstan Routes'),
        actions: [
          IconButton(
            icon: const Icon(Icons.my_location_rounded),
            tooltip: isRu ? 'Центрировать маршрут' : 'Center on route',
            onPressed: () => _focusRoute(route),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isCompactHeight = constraints.maxHeight < 540;

          final citySelector = Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            child: Row(
              children: KzCity.values.map((city) {
                final selected = _selectedCity == city;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: ChoiceChip(
                      key: ValueKey('city-chip-${city.name}'),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                      label: Text(
                        city.localizedName(isRu),
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                      ),
                      selected: selected,
                      onSelected: (_) => _selectCity(city),
                    ),
                  ),
                );
              }).toList(growable: false),
            ),
          );

          final routeTabs = Padding(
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
          );

          final mapView = Padding(
            padding: const EdgeInsets.all(12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: route.center,
                  initialZoom: 14.2,
                  minZoom: 11,
                  maxZoom: 18,
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.runcoach.ai',
                    tileProvider: widget.tileProvider,
                  ),
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: route.waypoints,
                        strokeWidth: 5,
                        color: route.color,
                        borderStrokeWidth: 2,
                        borderColor: Colors.black87,
                      ),
                    ],
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: route.start,
                        width: 32,
                        height: 32,
                        child: const _MapPin(
                          color: EliteColors.statusSuccess,
                          label: 'S',
                        ),
                      ),
                      if (route.finish != route.start)
                        Marker(
                          point: route.finish,
                          width: 32,
                          height: 32,
                          child: const _MapPin(
                            color: EliteColors.stravaOrange,
                            label: 'F',
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );

          final bottomCard = Padding(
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
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 6,
                      alignment: WrapAlignment.spaceAround,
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
                          label:
                              '~${route.estimatedMinutes} ${isRu ? 'мин' : 'min'}',
                          color: EliteColors.statusInfo,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  ElevationProfileChart(route: route, height: 68),
                  if (widget.onStartRun != null) ...[
                    const SizedBox(height: 10),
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
          );

          if (isCompactHeight) {
            return SingleChildScrollView(
              child: Column(
                children: [
                  citySelector,
                  routeTabs,
                  SizedBox(height: 220, child: mapView),
                  bottomCard,
                ],
              ),
            );
          }

          return Column(
            children: [
              citySelector,
              routeTabs,
              Expanded(child: mapView),
              bottomCard,
            ],
          );
        },
      ),
    );
  }
}

class _MapPin extends StatelessWidget {
  const _MapPin({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [
          BoxShadow(color: Colors.black45, blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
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
