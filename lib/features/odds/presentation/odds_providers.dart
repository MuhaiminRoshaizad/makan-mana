import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/clock.dart';
import '../../places/domain/place.dart';
import '../domain/odds.dart';
import '../domain/odds_store.dart';
import '../domain/place_record.dart';

/// Where the records are kept between launches. The app opens it in main;
/// tests get one that forgets.
final Provider<OddsStore> oddsStoreProvider = Provider<OddsStore>(
  (Ref ref) => MemoryOddsStore(),
);

/// What the app remembers about each place, by Google place id.
final NotifierProvider<OddsNotifier, Map<String, PlaceRecord>> oddsProvider =
    NotifierProvider<OddsNotifier, Map<String, PlaceRecord>>(OddsNotifier.new);

class OddsNotifier extends Notifier<Map<String, PlaceRecord>> {
  DateTime get _now => ref.read(clockProvider)();

  @override
  Map<String, PlaceRecord> build() {
    final DateTime today = dayOf(ref.read(clockProvider)());
    return <String, PlaceRecord>{
      for (final MapEntry<String, PlaceRecord> e
          in ref.read(oddsStoreProvider).load().entries)
        if (e.value.prunedTo(today) case final PlaceRecord r when !r.isEmpty)
          e.key: r,
    };
  }

  void _update(String id, PlaceRecord Function(PlaceRecord r) change) {
    final PlaceRecord next = change(state[id] ?? const PlaceRecord());
    state = <String, PlaceRecord>{...state, id: next};
    ref.read(oddsStoreProvider).save(state);
  }

  /// [id] won a spin: its odds halve until midnight.
  void won(String id) => _update(
    id,
    (PlaceRecord r) => r.copyWith(wins: <DateTime>[...r.wins, dayOf(_now)]),
  );

  /// [id] was skipped as a spin's winner: its odds drop a little, and
  /// recover over the following weeks.
  void skip(String id) => _update(
    id,
    (PlaceRecord r) => r.copyWith(skips: <DateTime>[...r.skips, dayOf(_now)]),
  );

  /// Hearts [id], or takes the heart off.
  void toggleFavourite(String id) =>
      _update(id, (PlaceRecord r) => r.copyWith(favourite: !r.favourite));

  /// The odds of each of [places], in order.
  List<double> weightsFor(List<Place> places) {
    final DateTime now = _now;
    return <double>[for (final Place p in places) weightOf(state[p.id], now)];
  }

  /// One of [places], picked by their odds, leaving out [except] when
  /// there is any other.
  Place pick(List<Place> places, math.Random random, {String? except}) {
    final List<Place> from = places.length > 1 && except != null
        ? <Place>[
            for (final Place p in places)
              if (p.id != except) p,
          ]
        : places;
    return from[pickByWeight(weightsFor(from), random)];
  }
}
