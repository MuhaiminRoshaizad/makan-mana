import 'package:flutter_test/flutter_test.dart';
import 'package:makan_mana/features/odds/domain/odds_reasons.dart';
import 'package:makan_mana/features/odds/domain/place_record.dart';

void main() {
  final DateTime now = DateTime(2026, 12, 4, 12, 30);
  final DateTime today = DateTime(2026, 12, 4);
  DateTime daysAgo(int n) => today.subtract(Duration(days: n));

  group('reasonsFor', () {
    test('a place nobody did anything with has no reasons', () {
      expect(reasonsFor(null, now), isEmpty);
      expect(reasonsFor(const PlaceRecord(), now), isEmpty);
    });

    test('a heart and a Good raise the odds; Not great lowers them', () {
      expect(
        reasonsFor(
          const PlaceRecord(favourite: true, verdict: Verdict.good),
          now,
        ),
        <OddsReason>[
          (label: 'Favourite', raises: true),
          (label: 'Good', raises: true),
        ],
      );
      expect(
        reasonsFor(const PlaceRecord(verdict: Verdict.notGreat), now),
        <OddsReason>[(label: 'Not great', raises: false)],
      );
    });

    test('a lunch this week says when, and is gone after a week', () {
      String lunch(int ago) => reasonsFor(
        PlaceRecord(visits: <DateTime>[daysAgo(ago)]),
        now,
      ).single.label;
      expect(lunch(0), 'Lunch here today');
      expect(lunch(1), 'Lunch here yesterday');
      expect(lunch(6), 'Lunch here 6 days ago');
      expect(
        reasonsFor(PlaceRecord(visits: <DateTime>[daysAgo(7)]), now),
        isEmpty,
      );
    });

    test('the latest skip is named for two weeks', () {
      expect(
        reasonsFor(
          PlaceRecord(skips: <DateTime>[daysAgo(20), daysAgo(3)]),
          now,
        ),
        <OddsReason>[(label: 'Skipped 3 days ago', raises: false)],
      );
      expect(
        reasonsFor(PlaceRecord(skips: <DateTime>[daysAgo(15)]), now),
        isEmpty,
      );
    });

    test("today's wins are counted; earlier days' are not", () {
      String? won(List<DateTime> wins) =>
          reasonsFor(PlaceRecord(wins: wins), now).firstOrNull?.label;
      expect(won(<DateTime>[today]), 'Won today');
      expect(won(<DateTime>[today, today]), 'Won twice today');
      expect(won(<DateTime>[today, today, today]), 'Won 3 times today');
      expect(won(<DateTime>[daysAgo(1)]), isNull);
    });

    test('raises come before lowers', () {
      final List<OddsReason> r = reasonsFor(
        PlaceRecord(
          favourite: true,
          wins: <DateTime>[today],
          skips: <DateTime>[today],
          visits: <DateTime>[daysAgo(2)],
          verdict: Verdict.good,
        ),
        now,
      );
      expect(r.map((OddsReason e) => e.label), <String>[
        'Favourite',
        'Good',
        'Lunch here 2 days ago',
        'Skipped today',
        'Won today',
      ]);
    });
  });

  test('a chance reads as 1 in N and as a percentage', () {
    expect(oneIn(2, 24), '1 in 12');
    expect(oneIn(1, 31.4), '1 in 31');
    expect(oneIn(5, 5), '1 in 1');
    expect(percentOf(2, 24), '8%');
    expect(percentOf(0.1, 31), 'Under 1%');
  });
}
