import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../places/domain/places_repository.dart';
import '../data/geolocator_location_repository.dart';
import '../domain/location_repository.dart';

final Provider<LocationRepository> locationRepositoryProvider =
    Provider<LocationRepository>(
      (Ref ref) => const GeolocatorLocationRepository(),
    );

/// Where the phone is. Reading it never shows a prompt; only [ask] does,
/// when the person taps to share their location (docs/decisions.md 003).
final AsyncNotifierProvider<LocationNotifier, LocationState> locationProvider =
    AsyncNotifierProvider<LocationNotifier, LocationState>(
      LocationNotifier.new,
      retry: (_, _) => null,
    );

class LocationNotifier extends AsyncNotifier<LocationState> {
  LocationRepository get _repo => ref.read(locationRepositoryProvider);

  @override
  Future<LocationState> build() => _repo.current();

  /// Asks for permission, or takes the person to the right settings page
  /// when only Settings can change things.
  Future<void> ask() async {
    switch (state.value) {
      case RefusedForGood():
        await _repo.openAppSettings();
      case LocationOff():
        await _repo.openLocationSettings();
      default:
        state = const AsyncLoading<LocationState>();
        state = await AsyncValue.guard(_repo.ask);
    }
  }

  /// A new reading closer than this to the last is taken as GPS wander and
  /// leaves the places on the wheel as they were.
  static const double wander = 100;

  /// Reads the location again: each time the app comes back to the front,
  /// since the phone may have moved while it was away, and after Settings.
  /// A phone that knew where it was keeps that when no new position comes.
  Future<void> recheck() async {
    final LocationState? was = state.value;
    final AsyncValue<LocationState> now = await AsyncValue.guard(_repo.current);
    if (was is Located) {
      final LocationState? fresh = now.value;
      if (now.hasError || fresh is PositionUnavailable) return;
      if (fresh is Located &&
          distanceMetres(
                was.latitude,
                was.longitude,
                fresh.latitude,
                fresh.longitude,
              ) <
              wander) {
        return;
      }
    }
    state = now;
  }
}
