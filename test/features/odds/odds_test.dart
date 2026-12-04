import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makan_mana/core/clock/clock.dart';
import 'package:makan_mana/features/odds/data/prefs_odds_store.dart';
import 'package:makan_mana/features/odds/domain/odds.dart';
import 'package:makan_mana/features/odds/domain/odds_store.dart';
import 'package:makan_mana/features/odds/domain/place_record.dart';
import 'package:makan_mana/features/odds/presentation/odds_providers.dart';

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
      'kafe': PlaceRecord(wins: <DateTime>[today, today]),
    };
    final Map<String, PlaceRecord> after = decodeRecords(encodeRecords(before));
    expect(after['kafe']!.wins, <DateTime>[today, today]);
  });
}
