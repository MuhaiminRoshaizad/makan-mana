import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/odds_store.dart';
import '../domain/place_record.dart';

/// Records kept on the phone with shared_preferences, as one JSON string.
/// Nothing leaves the phone.
class PrefsOddsStore implements OddsStore {
  PrefsOddsStore(this._prefs);

  static const String key = 'odds.v1';

  final SharedPreferencesWithCache _prefs;

  @override
  Map<String, PlaceRecord> load() {
    final String? raw = _prefs.getString(key);
    if (raw == null) return <String, PlaceRecord>{};
    try {
      return decodeRecords(jsonDecode(raw) as Map<String, dynamic>);
    } on Object catch (_) {
      // Saved by an older build in a shape this one cannot read.
      return <String, PlaceRecord>{};
    }
  }

  @override
  Future<void> save(Map<String, PlaceRecord> records) =>
      _prefs.setString(key, jsonEncode(encodeRecords(records)));
}

String _date(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime _parse(Object? s) => DateTime.parse(s! as String);

Map<String, Object?> encodeRecords(Map<String, PlaceRecord> records) =>
    <String, Object?>{
      for (final MapEntry<String, PlaceRecord> e in records.entries)
        e.key: <String, Object?>{
          'wins': <String>[for (final DateTime d in e.value.wins) _date(d)],
          'skips': <String>[for (final DateTime d in e.value.skips) _date(d)],
          if (e.value.favourite) 'favourite': true,
          if (e.value.verdict case final Verdict v) 'verdict': _verdicts[v],
          if (e.value.note case final String n) 'note': n,
          if (e.value.askedAbout case final DateTime d) 'askedAbout': _date(d),
          'visits': <String>[for (final DateTime d in e.value.visits) _date(d)],
        },
    };

Map<String, PlaceRecord> decodeRecords(Map<String, dynamic> j) {
  List<DateTime> dates(Map<String, dynamic> r, String key) => <DateTime>[
    for (final Object? d in r[key] as List<dynamic>? ?? const <Object?>[])
      _parse(d),
  ];
  return <String, PlaceRecord>{
    for (final MapEntry<String, dynamic> e in j.entries)
      if (e.value case final Map<String, dynamic> r)
        e.key: PlaceRecord(
          wins: dates(r, 'wins'),
          skips: dates(r, 'skips'),
          favourite: r['favourite'] == true,
          visits: dates(r, 'visits'),
          verdict: _verdicts.entries
              .where((MapEntry<Verdict, String> v) => v.value == r['verdict'])
              .firstOrNull
              ?.key,
          note: r['note'] as String?,
          askedAbout: r['askedAbout'] == null ? null : _parse(r['askedAbout']),
        ),
  };
}

/// How a verdict is written down.
const Map<Verdict, String> _verdicts = <Verdict, String>{
  Verdict.good: 'good',
  Verdict.notGreat: 'not-great',
};
