import 'dart:math' as math;

import 'place_record.dart';

/// How likely a place is to win, against the others' weights: every place
/// starts at 1 (docs/decisions.md 028).
double weightOf(PlaceRecord? record, DateTime now) {
  if (record == null) return 1;
  final DateTime today = dayOf(now);
  // A favourite is the strongest thing anyone says about a place.
  double w = record.favourite ? 2 : 1;
  // "Not today" says little, so a skip lowers the odds by 30% and wears
  // off by half every week.
  for (final DateTime d in record.skips) {
    w *= 1 - 0.3 * math.pow(0.5, daysBetween(d, today) / 7);
  }
  // No place drops out, and none takes over the wheel.
  w = w.clamp(minWeight, maxWeight);
  // Each win today halves the odds until midnight, so a run of spins at
  // lunch cannot keep landing on the same place.
  final int winsToday = record.wins.where((DateTime d) => d == today).length;
  return w * math.pow(0.5, winsToday);
}

/// The bounds on a place's weight, before today's wins.
const double minWeight = 0.2;
const double maxWeight = 4;

/// An index into [weights], each chosen in proportion to its weight.
int pickByWeight(List<double> weights, math.Random random) {
  assert(weights.isNotEmpty);
  final double total = weights.fold(0, (double a, double w) => a + w);
  double r = random.nextDouble() * total;
  for (int i = 0; i < weights.length; i++) {
    r -= weights[i];
    if (r < 0) return i;
  }
  return weights.length - 1;
}
