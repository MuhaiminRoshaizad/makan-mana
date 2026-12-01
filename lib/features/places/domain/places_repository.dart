import 'dart:math' as math;

import 'place.dart';

/// Where to look: a centre and how far round it.
class SearchArea {
  const SearchArea({
    required this.latitude,
    required this.longitude,
    required this.radiusMetres,
  });

  final double latitude;
  final double longitude;

  /// How far round the centre to look. The app always asks for 15 km, the
  /// reach of the bundled list (docs/decisions.md 017).
  final int radiusMetres;
}

/// The places to eat in an area. Every screen reads places through this,
/// so a source can be swapped without touching them (docs/decisions.md 017).
abstract interface class PlacesRepository {
  /// The places to eat in [area], nearest first. A source may return more
  /// than fit on the wheel.
  Future<List<Place>> nearby(SearchArea area);

  /// Whether its places say if they are open now. The Open now filter is
  /// offered only when they do.
  bool get knowsOpeningHours;

  /// The middle of the area this source covers, where a map with no
  /// location to go on starts; null for a source that covers everywhere.
  Future<LatLon?> middle();
}

/// A point on the Earth.
typedef LatLon = ({double latitude, double longitude});

/// Straight-line distance in metres between two points on the Earth, by the
/// haversine formula.
double distanceMetres(double lat1, double lon1, double lat2, double lon2) {
  const double earth = 6371000;
  double rad(double d) => d * math.pi / 180;
  final double dLat = rad(lat2 - lat1);
  final double dLon = rad(lon2 - lon1);
  final double h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.pow(math.sin(dLon / 2), 2);
  return 2 * earth * math.asin(math.sqrt(h));
}
