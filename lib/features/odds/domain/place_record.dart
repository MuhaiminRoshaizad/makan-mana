/// What the app remembers about one place, to set its odds
/// (docs/decisions.md 028). Days are kept as dates at midnight, local time.
class PlaceRecord {
  const PlaceRecord({this.wins = const <DateTime>[]});

  /// The days the place won a spin, once for each win.
  final List<DateTime> wins;

  bool get isEmpty => wins.isEmpty;

  PlaceRecord copyWith({List<DateTime>? wins}) =>
      PlaceRecord(wins: wins ?? this.wins);

  /// The record with nothing older than [today] that no longer counts.
  PlaceRecord prunedTo(DateTime today) => copyWith(
    wins: <DateTime>[
      for (final DateTime d in wins)
        if (!d.isBefore(today)) d,
    ],
  );
}

/// [at] as a date: midnight that day.
DateTime dayOf(DateTime at) => DateTime(at.year, at.month, at.day);
