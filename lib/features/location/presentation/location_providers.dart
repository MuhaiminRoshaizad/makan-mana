import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/clock.dart';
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

/// Whether the app is reading the location again while it already has
/// one, as on coming back to it. The places on screen stay meanwhile.
final NotifierProvider<CheckingNotifier, bool> locationCheckingProvider =
    NotifierProvider<CheckingNotifier, bool>(CheckingNotifier.new);

class CheckingNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool checking) => state = checking;
}

class LocationNotifier extends AsyncNotifier<LocationState> {
  LocationRepository get _repo => ref.read(locationRepositoryProvider);

  /// A new reading closer than this to the last is taken as GPS wander and
  /// leaves the places on the wheel as they were.
  static const double wander = 100;

  /// How long a reading still stands for where the phone is, when no new
  /// one comes. Older, the phone may be somewhere else entirely.
  static const Duration fresh = Duration(minutes: 10);

  /// When the location in [state] was read.
  DateTime? _readAt;

  /// Whatever asked for updates to wait, such as a spin and its card.
  final Set<Object> _holds = <Object>{};

  /// A new location that came while updates were held.
  AsyncValue<LocationState>? _waiting;

  DateTime _now() => ref.read(clockProvider)();

  @override
  Future<LocationState> build() async {
    final LocationState here = await _repo.current();
    if (here is Located) _readAt = _now();
    return here;
  }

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
        _apply(await AsyncValue.guard(_repo.ask));
    }
  }

  /// Reads the location again: each time the app comes back to the front,
  /// since the phone may have moved while it was away, and after Settings.
  /// A phone that knew where it was keeps that for [fresh] when no new
  /// position comes.
  Future<void> recheck() async {
    final LocationState? was = state.value;
    final CheckingNotifier checking = ref.read(
      locationCheckingProvider.notifier,
    );
    if (was is Located) checking.set(true);
    final AsyncValue<LocationState> now;
    try {
      now = await AsyncValue.guard(_repo.current);
    } finally {
      checking.set(false);
    }
    if (was is Located) {
      final LocationState? read = now.value;
      final bool recent =
          _readAt != null && _now().difference(_readAt!) < fresh;
      if ((now.hasError || read is PositionUnavailable) && recent) return;
      if (read is Located &&
          distanceMetres(
                was.latitude,
                was.longitude,
                read.latitude,
                read.longitude,
              ) <
              wander) {
        _readAt = _now();
        return;
      }
    }
    if (_holds.isNotEmpty) {
      _waiting = now;
    } else {
      _apply(now);
    }
  }

  /// Keeps a new location from changing the places until [release], so a
  /// spin and the card it opens keep the places they started with.
  void hold(Object by) => _holds.add(by);

  void release(Object by) {
    _holds.remove(by);
    final AsyncValue<LocationState>? waiting = _waiting;
    if (_holds.isEmpty && waiting != null) {
      _waiting = null;
      _apply(waiting);
    }
  }

  void _apply(AsyncValue<LocationState> next) {
    if (next.value is Located) _readAt = _now();
    state = next;
  }
}
