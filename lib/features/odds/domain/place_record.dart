/// What the app remembers about one place, to set its odds
/// (docs/decisions.md 028). Days are kept as dates at midnight, local time.
class PlaceRecord {
  const PlaceRecord({
    this.wins = const <DateTime>[],
    this.skips = const <DateTime>[],
    this.favourite = false,
    this.visits = const <DateTime>[],
  });

  /// The days the place won a spin, once for each win.
  final List<DateTime> wins;

  /// The days it was skipped as a spin's winner, once for each skip.
  final List<DateTime> skips;

  /// Hearted on its card: its odds double until the heart comes off.
  final bool favourite;

  /// The days lunch was had there, oldest first, at most one a day.
  final List<DateTime> visits;

  /// Skips older than this no longer change the odds enough to keep.
  static const int skipKeptDays = 60;

  bool get isEmpty =>
      wins.isEmpty && skips.isEmpty && !favourite && visits.isEmpty;

  PlaceRecord copyWith({
    List<DateTime>? wins,
    List<DateTime>? skips,
    bool? favourite,
    List<DateTime>? visits,
  }) => PlaceRecord(
    wins: wins ?? this.wins,
    skips: skips ?? this.skips,
    favourite: favourite ?? this.favourite,
    visits: visits ?? this.visits,
  );

  /// The record with nothing older than [today] that no longer counts.
  PlaceRecord prunedTo(DateTime today) => copyWith(
    wins: <DateTime>[
      for (final DateTime d in wins)
        if (!d.isBefore(today)) d,
    ],
    skips: <DateTime>[
      for (final DateTime d in skips)
        if (daysBetween(d, today) < skipKeptDays) d,
    ],
  );
}

/// [at] as a date: midnight that day.
DateTime dayOf(DateTime at) => DateTime(at.year, at.month, at.day);

/// Whole days from [from] to [to], both dates. Counted in UTC so a change
/// of clocks cannot make a day 23 or 25 hours long.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;
