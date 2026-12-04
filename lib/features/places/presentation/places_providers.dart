import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderException;

import '../../location/domain/location_repository.dart';
import '../../location/presentation/location_providers.dart';
import '../../odds/presentation/odds_providers.dart';
import '../data/bundled_places_repository.dart';
import '../data/demo_places_repository.dart';
import '../domain/place.dart';
import '../domain/filters_store.dart';
import '../domain/place_filters.dart';
import '../domain/places_repository.dart';

/// Where places come from, chosen when the app is built with
/// `--dart-define=MAKAN_MANA_PLACES=<source>` (docs/decisions.md 017).
enum PlacesSource {
  /// Twenty made-up places round Dataran Merdeka, for trying the app.
  demo,

  /// The list bundled into this build. The default.
  bundled,
}

/// The source this build uses. `MAKAN_MANA_DEMO=true` still picks the demo.
final PlacesSource placesSource = const bool.fromEnvironment('MAKAN_MANA_DEMO')
    ? PlacesSource.demo
    : PlacesSource.values.firstWhere(
        (PlacesSource s) =>
            s.name == const String.fromEnvironment('MAKAN_MANA_PLACES'),
        orElse: () => PlacesSource.bundled,
      );

bool get demoMode => placesSource == PlacesSource.demo;

/// How far round the centre the app looks: as far as the places list
/// reaches (docs/decisions.md 017). The Distance filter narrows it, so the
/// filters can count matches at any distance without searching again.
const int searchRadiusMetres = 15000;

/// Raised while the app has no way to find places: the source has nothing
/// in this build.
class PlacesUnavailable implements Exception {
  const PlacesUnavailable();
}

final Provider<PlacesRepository> placesRepositoryProvider =
    Provider<PlacesRepository>(
      (Ref ref) => switch (placesSource) {
        PlacesSource.demo => const DemoPlacesRepository(),
        PlacesSource.bundled => BundledPlacesRepository(),
      },
    );

/// The error behind [error]: one from a provider that another watches
/// arrives wrapped, once for each provider it passed through.
Object rootCause(Object error) {
  Object e = error;
  while (e is ProviderException) {
    e = e.exception;
  }
  return e;
}

/// Raised while the search has no centre: location is not shared, is off,
/// or gave no position. [state] says which.
class NeedsLocation implements Exception {
  const NeedsLocation(this.state);
  final LocationState state;
}

/// A spot the person chose on the map instead of their location
/// (docs/decisions.md 003); null while searching round the phone.
final NotifierProvider<PinNotifier, LatLon?> pinProvider =
    NotifierProvider<PinNotifier, LatLon?>(PinNotifier.new);

class PinNotifier extends Notifier<LatLon?> {
  @override
  LatLon? build() => null;

  void drop(double latitude, double longitude) =>
      state = (latitude: latitude, longitude: longitude);

  void clear() => state = null;
}

/// The one place the map shows on its own, by Google id: a wheel's winner
/// sent there with See it on the map. Null shows every place.
final NotifierProvider<AloneOnMapNotifier, String?> aloneOnMapProvider =
    NotifierProvider<AloneOnMapNotifier, String?>(AloneOnMapNotifier.new);

class AloneOnMapNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void show(String placeId) => state = placeId;

  void clear() => state = null;
}

/// The way back from a card the wheel sent to the map: the Spin tab opens,
/// and the wheel spins again when [spin] says so, leaving out [skipped].
class BackToWheel {
  const BackToWheel({required this.spin, this.skipped});

  final bool spin;

  /// The place skipped on the card, by Google id.
  final String? skipped;
}

/// The last card sent back to the wheel. Each sending is a new value, so
/// listeners hear every one.
final NotifierProvider<BackToWheelNotifier, BackToWheel?> backToWheelProvider =
    NotifierProvider<BackToWheelNotifier, BackToWheel?>(
      BackToWheelNotifier.new,
    );

class BackToWheelNotifier extends Notifier<BackToWheel?> {
  @override
  BackToWheel? build() => null;

  void send({required bool spin, String? skipped}) =>
      state = BackToWheel(spin: spin, skipped: skipped);
}

/// Where a map with no location to go on starts: the middle of the places.
final FutureProvider<LatLon?> mapStartProvider = FutureProvider<LatLon?>(
  (Ref ref) => ref.watch(placesRepositoryProvider).middle(),
);

/// Where to search: round a dropped pin, else round the phone's location,
/// or in the demo round Dataran Merdeka.
final FutureProvider<SearchArea> searchAreaProvider =
    FutureProvider<SearchArea>((Ref ref) async {
      const int radius = searchRadiusMetres;
      final LatLon? pin = ref.watch(pinProvider);
      if (pin != null) {
        return SearchArea(
          latitude: pin.latitude,
          longitude: pin.longitude,
          radiusMetres: radius,
        );
      }
      if (demoMode) {
        return SearchArea(
          latitude: 3.1478,
          longitude: 101.6953,
          radiusMetres: radius,
        );
      }
      final LocationState here = await ref.watch(locationProvider.future);
      if (here is Located) {
        return SearchArea(
          latitude: here.latitude,
          longitude: here.longitude,
          radiusMetres: radius,
        );
      }
      throw NeedsLocation(here);
    }, retry: (_, _) => null);

/// Where the filters are kept between launches. The app opens it in main;
/// tests get one that counts as already chosen, so screens show places.
final Provider<FiltersStore> filtersStoreProvider = Provider<FiltersStore>(
  (Ref ref) => MemoryFiltersStore(chosen: true),
);

final NotifierProvider<FiltersNotifier, PlaceFilters> filtersProvider =
    NotifierProvider<FiltersNotifier, PlaceFilters>(FiltersNotifier.new);

class FiltersNotifier extends Notifier<PlaceFilters> {
  /// The starting filters for this source: Open now only where the source
  /// knows opening hours, since otherwise it would keep every place off.
  PlaceFilters get defaults => PlaceFilters(
    openNow: ref.read(placesRepositoryProvider).knowsOpeningHours,
  );

  @override
  PlaceFilters build() => ref.read(filtersStoreProvider).load() ?? defaults;

  /// Applies [filters] and keeps them for next time.
  void set(PlaceFilters filters) {
    state = filters;
    ref.read(filtersStoreProvider).save(filters);
    ref.read(filtersChosenProvider.notifier).mark();
  }
}

/// Whether the filters have been chosen yet. Until they are, the wheel is
/// empty and asks what the person is after (docs/decisions.md 019).
final NotifierProvider<FiltersChosenNotifier, bool> filtersChosenProvider =
    NotifierProvider<FiltersChosenNotifier, bool>(FiltersChosenNotifier.new);

class FiltersChosenNotifier extends Notifier<bool> {
  @override
  bool build() => ref.read(filtersStoreProvider).chosen;

  void mark() => state = true;
}

/// Every place found in the search area, before filtering. A failed search
/// is shown at once with Try again, instead of Riverpod's automatic retries
/// keeping the skeleton up for minutes.
final FutureProvider<List<Place>> nearbyPlacesProvider =
    FutureProvider<List<Place>>((Ref ref) async {
      final PlacesRepository repo = ref.watch(placesRepositoryProvider);
      final SearchArea area = await ref.watch(searchAreaProvider.future);
      try {
        return await repo.nearby(area);
      } on NoBundledPlaces {
        throw const PlacesUnavailable();
      }
    }, retry: (_, _) => null);

/// The places on the wheel: the nearest ones that pass the filters, as many
/// as the filters allow. Changing a filter refilters what was found without
/// searching again.
final Provider<AsyncValue<List<Place>>> wheelPlacesProvider =
    Provider<AsyncValue<List<Place>>>((Ref ref) {
      final PlaceFilters filters = ref.watch(filtersProvider);
      final Set<String> favourites = ref.watch(favouritesProvider);
      return ref
          .watch(nearbyPlacesProvider)
          .whenData((List<Place> all) => filters.pick(all, favourites));
    });
