import 'place_record.dart';

/// Keeps each place's record between launches, by Google place id.
abstract interface class OddsStore {
  Map<String, PlaceRecord> load();

  Future<void> save(Map<String, PlaceRecord> records);
}

/// Records kept only while the app runs.
class MemoryOddsStore implements OddsStore {
  MemoryOddsStore([Map<String, PlaceRecord>? saved])
    : saved = saved ?? <String, PlaceRecord>{};

  Map<String, PlaceRecord> saved;

  @override
  Map<String, PlaceRecord> load() => Map<String, PlaceRecord>.of(saved);

  @override
  Future<void> save(Map<String, PlaceRecord> records) async =>
      saved = Map<String, PlaceRecord>.of(records);
}
