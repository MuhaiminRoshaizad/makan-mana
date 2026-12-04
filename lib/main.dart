import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/system_style.dart';
import 'features/odds/data/local_lunch_reminder.dart';
import 'features/odds/data/prefs_odds_store.dart';
import 'features/odds/presentation/odds_providers.dart';
import 'features/places/data/prefs_filters_store.dart';
import 'features/places/presentation/places_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Draw behind the status and navigation bars; screens handle the insets.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(appSystemStyle);
  final SharedPreferencesWithCache prefs =
      await SharedPreferencesWithCache.create(
        cacheOptions: const SharedPreferencesWithCacheOptions(
          allowList: <String>{
            PrefsFiltersStore.key,
            PrefsOddsStore.key,
            LocalLunchReminder.key,
          },
        ),
      );
  final LocalLunchReminder reminder = await LocalLunchReminder.open(prefs);
  runApp(
    ProviderScope(
      overrides: [
        filtersStoreProvider.overrideWithValue(PrefsFiltersStore(prefs)),
        oddsStoreProvider.overrideWithValue(PrefsOddsStore(prefs)),
        lunchReminderProvider.overrideWithValue(reminder),
      ],
      child: const MakanManaApp(opening: true),
    ),
  );
}
