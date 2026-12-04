import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/clock.dart';
import '../../places/domain/place.dart';
import '../domain/odds.dart';
import '../domain/lunch_reminder.dart';
import '../domain/odds_store.dart';
import '../domain/place_record.dart';

/// Where the records are kept between launches. The app opens it in main;
/// tests get one that forgets.
final Provider<OddsStore> oddsStoreProvider = Provider<OddsStore>(
  (Ref ref) => MemoryOddsStore(),
);

/// The reminder to say how lunch was. The app opens the real one in main;
/// tests get one that shows nothing.
final Provider<LunchReminder> lunchReminderProvider = Provider<LunchReminder>(
  (Ref ref) => MemoryLunchReminder(),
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

  /// Says how lunch at [id] was; the same answer again takes it back.
  void rate(String id, Verdict verdict) => _update(
    id,
    (PlaceRecord r) =>
        r.copyWith(verdict: () => r.verdict == verdict ? null : verdict),
  );

  /// Keeps [note] for [id]; a blank one is dropped.
  void setNote(String id, String note) => _update(
    id,
    (PlaceRecord r) =>
        r.copyWith(note: () => note.trim().isEmpty ? null : note.trim()),
  );

  /// A place where lunch was on an earlier day, not yet rated and not yet
  /// asked about; the newest such lunch.
  String? get unasked {
    final DateTime today = dayOf(_now);
    String? found;
    DateTime? newest;
    for (final MapEntry<String, PlaceRecord> e in state.entries) {
      final PlaceRecord r = e.value;
      if (r.visits.isEmpty || r.verdict != null) continue;
      final DateTime day = r.visits.last;
      if (!day.isBefore(today) || r.askedAbout == day) continue;
      if (newest == null || day.isAfter(newest)) {
        newest = day;
        found = e.key;
      }
    }
    return found;
  }

  /// The question about lunch at [id] has been put.
  void asked(String id) =>
      _update(id, (PlaceRecord r) => r.copyWith(askedAbout: r.visits.last));

  /// Lunch at [id] was marked but nobody went: the visit is let go.
  void didNotGo(String id) {
    final List<DateTime> visits = state[id]?.visits ?? const <DateTime>[];
    if (visits.isNotEmpty) _dropVisit(id, visits.last);
  }

  /// The place where lunch is today, by Google id, if it has been chosen.
  String? get lunchToday => lunchTodayIn(state, dayOf(_now));

  /// Lunch today is at [id]. Only one place a day counts, so a place
  /// marked earlier today is let go, as if it had never been chosen.
  void eatHere(String id) {
    final DateTime today = dayOf(_now);
    final String? before = lunchToday;
    if (before == id) return;
    if (before != null) _dropVisit(before, today);
    _update(
      id,
      (PlaceRecord r) => r.copyWith(visits: <DateTime>[...r.visits, today]),
    );
  }

  /// Lunch today is not at [id] after all.
  void notEatingHere(String id) => _dropVisit(id, dayOf(_now));

  void _dropVisit(String id, DateTime day) => _update(
    id,
    (PlaceRecord r) => r.copyWith(
      visits: <DateTime>[
        for (final DateTime d in r.visits)
          if (d != day) d,
      ],
    ),
  );

  /// Every place back to even odds. Hearts and notes stay, since they are
  /// things people said rather than what the wheel learned.
  void reset() {
    state = <String, PlaceRecord>{
      for (final MapEntry<String, PlaceRecord> e in state.entries)
        if (e.value.favourite || e.value.note != null)
          e.key: PlaceRecord(favourite: e.value.favourite, note: e.value.note),
    };
    ref.read(oddsStoreProvider).save(state);
  }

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

/// The ids of the hearted places. It changes only when a heart does, not
/// on every win or skip, so the wheel's places are not rebuilt mid-spin.
final Provider<Set<String>> favouritesProvider = Provider<Set<String>>((
  Ref ref,
) {
  final String ids = ref.watch(
    oddsProvider.select(
      (Map<String, PlaceRecord> m) => (<String>[
        for (final MapEntry<String, PlaceRecord> e in m.entries)
          if (e.value.favourite) e.key,
      ]..sort()).join(','),
    ),
  );
  return ids.isEmpty ? const <String>{} : ids.split(',').toSet();
});

/// The place in [records] where lunch is on [today], if any.
String? lunchTodayIn(Map<String, PlaceRecord> records, DateTime today) {
  for (final MapEntry<String, PlaceRecord> e in records.entries) {
    if (e.value.visits.isNotEmpty && e.value.visits.last == today) {
      return e.key;
    }
  }
  return null;
}
