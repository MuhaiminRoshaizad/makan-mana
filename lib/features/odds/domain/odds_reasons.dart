import 'dart:math' as math;

import 'odds.dart';
import 'place_record.dart';

/// One thing that moved a place's odds, and which way.
typedef OddsReason = ({String label, bool raises});

/// How many days a skip is still named: by then it lowers the odds by
/// less than a tenth (docs/decisions.md 028).
const int skipNamedForDays = 14;

/// What moved [record]'s odds on the day of [now], raises first, in the
/// words the odds list shows.
List<OddsReason> reasonsFor(PlaceRecord? record, DateTime now) {
  if (record == null) return const <OddsReason>[];
  final DateTime today = dayOf(now);
  String when(DateTime day) => switch (daysBetween(day, today)) {
    0 => 'today',
    1 => 'yesterday',
    final int n => '$n days ago',
  };
  final int lunchAge = record.visits.isEmpty
      ? -1
      : daysBetween(record.visits.last, today);
  final DateTime? skip = record.skips.isEmpty
      ? null
      : record.skips.reduce((DateTime a, DateTime b) => a.isAfter(b) ? a : b);
  final int wins = record.wins.where((DateTime d) => d == today).length;
  return <OddsReason>[
    if (record.favourite) (label: 'Favourite', raises: true),
    if (record.verdict == Verdict.good) (label: 'Good', raises: true),
    if (record.verdict == Verdict.notGreat) (label: 'Not great', raises: false),
    if (lunchAge >= 0 && lunchAge < visitRecoveryDays)
      (label: 'Lunch here ${when(record.visits.last)}', raises: false),
    if (skip != null && daysBetween(skip, today) <= skipNamedForDays)
      (label: 'Skipped ${when(skip)}', raises: false),
    if (wins > 0)
      (
        label: switch (wins) {
          1 => 'Won today',
          2 => 'Won twice today',
          _ => 'Won $wins times today',
        },
        raises: false,
      ),
  ];
}

/// A chance of [weight] out of [total], as "1 in 12".
String oneIn(double weight, double total) =>
    '1 in ${math.max(1, (total / weight).round())}';

/// A chance of [weight] out of [total], as a whole percentage.
String percentOf(double weight, double total) {
  final double p = weight / total * 100;
  return p < 1 ? 'Under 1%' : '${p.round()}%';
}
