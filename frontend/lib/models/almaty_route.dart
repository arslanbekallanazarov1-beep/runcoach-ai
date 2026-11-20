import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

/// A curated running route in Almaty shown on the maps screen.
class AlmatyRoute {
  const AlmatyRoute({
    required this.id,
    required this.nameRu,
    required this.nameEn,
    required this.descriptionRu,
    required this.descriptionEn,
    required this.color,
    required this.start,
    required this.finish,
    required this.elevationGainMeters,
    required this.distanceKm,
    required this.elevationProfile,
  });

  /// Unique identifier of the route.
  final String id;

  /// Localized display name (Russian).
  final String nameRu;

  /// Localized display name (English).
  final String nameEn;

  /// Short localized description.
  final String descriptionRu;
  final String descriptionEn;

  /// Neon accent color used for the track and markers.
  final Color color;

  /// Start point of the route.
  final LatLng start;

  /// Finish point of the route.
  final LatLng finish;

  /// Total elevation gain in meters.
  final int elevationGainMeters;

  /// Approximate route length in kilometers.
  final double distanceKm;

  /// Normalized elevation profile (0..1) sampled along the route.
  final List<double> elevationProfile;

  /// Waypoints forming the visible polyline.
  List<LatLng> get points => <LatLng>[start, finish];

  /// Localized name for the given language code.
  String localizedName(bool isRussian) => isRussian ? nameRu : nameEn;

  /// Localized description for the given language code.
  String localizedDescription(bool isRussian) =>
      isRussian ? descriptionRu : descriptionEn;
}

/// Popular Almaty running routes rendered on the maps screen.
const List<AlmatyRoute> almatyRoutes = <AlmatyRoute>[
  AlmatyRoute(
    id: 'esentai',
    nameRu: 'Есентай',
    nameEn: 'Medeu',
    descriptionRu: 'Маршрут через Есентайский рыбодром с видом на горы',
    descriptionEn: 'Route through Medeu fish farm with mountain views',
    color: Color(0xFFFF6B35),
    start: LatLng(43.2500, 76.8700),
    finish: LatLng(43.2400, 76.9100),
    elevationGainMeters: 450,
    distanceKm: 5.2,
    elevationProfile: <double>[
      0.0, 0.12, 0.3, 0.55, 0.82, 1.0, 0.78, 0.5, 0.28, 0.1, 0.0,
    ],
  ),
  AlmatyRoute(
    id: 'kok-tobe',
    nameRu: 'Кок-Тобе',
    nameEn: 'Kok-Tobe',
    descriptionRu: 'Подъём к Кок-Тобе с панорамным видом на город',
    descriptionEn: 'Climb to Kok-Tobe with panoramic city views',
    color: Color(0xFFFF8B3D),
    start: LatLng(43.2300, 76.8600),
    finish: LatLng(43.2400, 76.9000),
    elevationGainMeters: 800,
    distanceKm: 6.4,
    elevationProfile: <double>[
      0.0, 0.08, 0.18, 0.32, 0.5, 0.72, 0.95, 1.0, 0.72, 0.4, 0.15,
    ],
  ),
  AlmatyRoute(
    id: 'botanical-garden',
    nameRu: 'Ботанический сад',
    nameEn: 'Botanical Garden',
    descriptionRu: 'Круговой маршрут вдоль Ботанического сада',
    descriptionEn: 'Circular route around the Botanical Garden',
    color: Color(0xFFFC4C02),
    start: LatLng(43.2350, 76.8800),
    finish: LatLng(43.2400, 76.8900),
    elevationGainMeters: 150,
    distanceKm: 3.1,
    elevationProfile: <double>[
      0.0, 0.2, 0.45, 0.7, 0.9, 1.0, 0.88, 0.62, 0.35, 0.12, 0.0,
    ],
  ),
];
