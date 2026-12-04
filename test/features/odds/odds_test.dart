import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makan_mana/core/clock/clock.dart';
import 'package:makan_mana/features/odds/data/prefs_odds_store.dart';
import 'package:makan_mana/features/odds/domain/odds.dart';
import 'package:makan_mana/features/odds/domain/odds_store.dart';
import 'package:makan_mana/features/odds/domain/place_record.dart';
import 'package:makan_mana/features/odds/presentation/odds_providers.dart';
import 'package:makan_mana/features/places/domain/place.dart';

Place _place(String id) => Place(
  id: id,
  name: id,
  rating: null,
  reviewCount: 0,
  distanceMetres: 100,
  latitude: 3.1,
  longitude: 101.7,
  openNow: true,
);

void main() {
  final DateTime lunch = DateTime(2026, 12, 4, 12, 30);
  final DateTime today = DateTime(2026, 12, 4);

  test('a place nobody has touched has weight 1', () {
    expect(weightOf(null, lunch), 1);
    expect(weightOf(const PlaceRecord(), lunch), 1);
  });

  test('each win today halves the odds, and the next day they are back', () {
    PlaceRecord won(int times) =>
        PlaceRecord(wins: <DateTime>[for (int i = 0; i < times; i++) today]);
    expect(weightOf(won(1), lunch), 0.5);
    expect(weightOf(won(2), lunch), 0.25);
    expect(weightOf(won(3), lunch), 0.125);
    expect(weightOf(won(3), DateTime(2026, 12, 5, 9)), 1);
  });

  test('a skip lowers the odds by 30%, wearing off by half each week', () {
    final PlaceRecord skipped = PlaceRecord(skips: <DateTime>[today]);
    expect(weightOf(skipped, lunch), closeTo(0.7, 1e-9));
    expect(weightOf(skipped, DateTime(2026, 12, 11, 12)), closeTo(0.85, 1e-9));
    expect(weightOf(skipped, DateTime(2027, 1, 1, 12)), greaterThan(0.95));
  });

  test('a favourite has twice the odds, capped at four', () {
    expect(weightOf(const PlaceRecord(favourite: true), lunch), 2);
    expect(
      weightOf(PlaceRecord(favourite: true, skips: <DateTime>[today]), lunch),
      closeTo(1.4, 1e-9),
    );
    expect(const PlaceRecord(favourite: true).isEmpty, isFalse);
  });

  test('after lunch at a place its odds drop to a third, back in a week', () {
    final PlaceRecord ate = PlaceRecord(visits: <DateTime>[today]);
    expect(weightOf(ate, lunch), closeTo(1 / 3, 1e-9));
    expect(
      weightOf(ate, DateTime(2026, 12, 7, 12)),
      closeTo(1 / 3 + 2 / 3 * 3 / 7, 1e-9),
    );
    expect(weightOf(ate, DateTime(2026, 12, 11, 12)), 1);
  });

  test('Good raises the odds by 30%, Not great halves them; the same answer '
      'again takes it back', () {
    expect(weightOf(const PlaceRecord(verdict: Verdict.good), lunch), 1.3);
    expect(weightOf(const PlaceRecord(verdict: Verdict.notGreat), lunch), 0.5);
    final ProviderContainer c = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => lunch)],
    );
    addTearDown(c.dispose);
    final OddsNotifier odds = c.read(oddsProvider.notifier);
    odds.rate('a', Verdict.good);
    odds.rate('a', Verdict.notGreat);
    expect(c.read(oddsProvider)['a']!.verdict, Verdict.notGreat);
    odds.rate('a', Verdict.notGreat);
    expect(c.read(oddsProvider)['a']!.verdict, isNull);
    odds.setNote('a', '  Ask for less spicy ');
    expect(c.read(oddsProvider)['a']!.note, 'Ask for less spicy');
    odds.setNote('a', '   ');
    expect(c.read(oddsProvider)['a']!.note, isNull);
  });

  test('only one place a day is lunch; marking another lets the first go', () {
    final ProviderContainer c = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => lunch)],
    );
    addTearDown(c.dispose);
    final OddsNotifier odds = c.read(oddsProvider.notifier);
    odds.eatHere('a');
    expect(odds.lunchToday, 'a');
    odds.eatHere('b');
    expect(odds.lunchToday, 'b');
    expect(c.read(oddsProvider)['a']!.visits, isEmpty);
    expect(c.read(oddsProvider)['b']!.visits, <DateTime>[today]);
    odds.notEatingHere('b');
    expect(odds.lunchToday, isNull);
  });

  test('no number of skips takes a place below a fifth', () {
    final PlaceRecord r = PlaceRecord(
      skips: <DateTime>[for (int i = 0; i < 20; i++) today],
    );
    expect(weightOf(r, lunch), minWeight);
    // Today's wins still halve it below that, until midnight.
    expect(weightOf(r.copyWith(wins: <DateTime>[today]), lunch), minWeight / 2);
  });

  test('skips older than two months are forgotten', () {
    final PlaceRecord r = PlaceRecord(
      skips: <DateTime>[DateTime(2026, 10, 1), DateTime(2026, 11, 20)],
    );
    expect(r.prunedTo(today).skips, <DateTime>[DateTime(2026, 11, 20)]);
  });

  test('a pick can leave out the place just skipped', () {
    final ProviderContainer c = ProviderContainer();
    addTearDown(c.dispose);
    final List<Place> two = <Place>[_place('a'), _place('b')];
    final math.Random rng = math.Random(2);
    for (int i = 0; i < 50; i++) {
      expect(c.read(oddsProvider.notifier).pick(two, rng, except: 'a').id, 'b');
    }
    // With nothing else on the wheel, it stays.
    expect(
      c
          .read(oddsProvider.notifier)
          .pick(<Place>[_place('a')], rng, except: 'a')
          .id,
      'a',
    );
  });

  test('a pick follows the weights', () {
    final math.Random rng = math.Random(1);
    final List<int> counts = <int>[0, 0, 0];
    for (int i = 0; i < 40000; i++) {
      counts[pickByWeight(<double>[1, 1, 0.5], rng)]++;
    }
    expect(counts[0] / 40000, closeTo(0.4, 0.01));
    expect(counts[1] / 40000, closeTo(0.4, 0.01));
    expect(counts[2] / 40000, closeTo(0.2, 0.01));
  });

  test('a win is kept, and forgotten once its day has passed', () async {
    final MemoryOddsStore store = MemoryOddsStore();
    DateTime now = lunch;
    ProviderContainer open() => ProviderContainer(
      overrides: [
        oddsStoreProvider.overrideWithValue(store),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    final ProviderContainer a = open();
    addTearDown(a.dispose);
    a.read(oddsProvider.notifier).won('kafe');
    expect(store.saved['kafe']!.wins, <DateTime>[today]);

    final ProviderContainer b = open();
    addTearDown(b.dispose);
    expect(b.read(oddsProvider)['kafe']!.wins, <DateTime>[today]);

    now = DateTime(2026, 12, 5, 9);
    final ProviderContainer c = open();
    addTearDown(c.dispose);
    expect(c.read(oddsProvider), isEmpty);
  });

  test('records survive a round trip through JSON', () {
    final Map<String, PlaceRecord> before = <String, PlaceRecord>{
      'kafe': PlaceRecord(
        wins: <DateTime>[today, today],
        skips: <DateTime>[DateTime(2026, 11, 30)],
        favourite: true,
        visits: <DateTime>[DateTime(2026, 11, 28)],
        verdict: Verdict.notGreat,
        note: 'Ask for less spicy',
      ),
    };
    final Map<String, PlaceRecord> after = decodeRecords(encodeRecords(before));
    expect(after['kafe']!.wins, <DateTime>[today, today]);
    expect(after['kafe']!.skips, <DateTime>[DateTime(2026, 11, 30)]);
    expect(after['kafe']!.favourite, isTrue);
    expect(after['kafe']!.visits, <DateTime>[DateTime(2026, 11, 28)]);
    expect(after['kafe']!.verdict, Verdict.notGreat);
    expect(after['kafe']!.note, 'Ask for less spicy');
  });
}
