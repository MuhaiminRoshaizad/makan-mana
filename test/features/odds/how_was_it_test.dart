import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makan_mana/core/clock/clock.dart';
import 'package:makan_mana/core/theme/app_theme.dart';
import 'package:makan_mana/features/odds/domain/lunch_reminder.dart';
import 'package:makan_mana/features/odds/domain/odds_store.dart';
import 'package:makan_mana/features/odds/domain/place_record.dart';
import 'package:makan_mana/features/odds/presentation/how_was_it.dart';
import 'package:makan_mana/features/odds/presentation/odds_providers.dart';
import 'package:makan_mana/features/places/domain/place.dart';
import 'package:makan_mana/features/places/presentation/places_providers.dart';

const Place kafe = Place(
  id: 'kafe',
  name: 'Kafe Bertam',
  rating: 4.4,
  reviewCount: 120,
  latitude: 0,
  longitude: 0,
  distanceMetres: 300,
  openNow: true,
);

void main() {
  final DateTime now = DateTime(2026, 12, 4, 9);
  final DateTime yesterday = DateTime(2026, 12, 3);

  Future<ProviderContainer> open(
    WidgetTester tester,
    MemoryOddsStore store, {
    MemoryLunchReminder? reminder,
  }) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          clockProvider.overrideWithValue(() => now),
          oddsStoreProvider.overrideWithValue(store),
          nearbyPlacesProvider.overrideWith((_) async => <Place>[kafe]),
          lunchReminderProvider.overrideWithValue(
            reminder ?? MemoryLunchReminder(),
          ),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const HowWasIt(child: Scaffold()),
        ),
      ),
    );
    await tester.pump(HowWasIt.wait);
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(HowWasIt)));
  }

  MemoryOddsStore ateYesterday() =>
      MemoryOddsStore()..save(<String, PlaceRecord>{
        'kafe': PlaceRecord(visits: <DateTime>[yesterday]),
      });

  testWidgets('after the opening, it asks once how yesterday\'s lunch was', (
    WidgetTester tester,
  ) async {
    final MemoryOddsStore store = ateYesterday();
    final ProviderContainer c = await open(tester, store);
    expect(find.text('How was Kafe Bertam?'), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
    await tester.tap(find.text('Good'));
    await tester.pumpAndSettle();
    expect(c.read(oddsProvider)['kafe']!.verdict, Verdict.good);
    expect(find.text("Saved to Kafe Bertam's card"), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('closed without an answer, it is not asked again', (
    WidgetTester tester,
  ) async {
    final MemoryOddsStore store = ateYesterday();
    await open(tester, store);
    expect(find.text('How was Kafe Bertam?'), findsOneWidget);
    await tester.tapAt(const Offset(200, 100));
    await tester.pumpAndSettle();
    expect(find.text('How was Kafe Bertam?'), findsNothing);

    await open(tester, store);
    expect(find.text('How was Kafe Bertam?'), findsNothing);
  });

  testWidgets("We didn't go lets the lunch go", (WidgetTester tester) async {
    final ProviderContainer c = await open(tester, ateYesterday());
    await tester.tap(find.text("We didn't go"));
    await tester.pumpAndSettle();
    expect(c.read(oddsProvider)['kafe']!.visits, isEmpty);
  });

  testWidgets('today\'s lunch is not asked about yet', (
    WidgetTester tester,
  ) async {
    final MemoryOddsStore store = MemoryOddsStore()
      ..save(<String, PlaceRecord>{
        'kafe': PlaceRecord(visits: <DateTime>[DateTime(2026, 12, 4)]),
      });
    await open(tester, store);
    expect(find.text('How was Kafe Bertam?'), findsNothing);
  });

  testWidgets("a tapped reminder asks about today's lunch at once", (
    WidgetTester tester,
  ) async {
    final MemoryLunchReminder reminder = MemoryLunchReminder()
      ..tapped.value = 'kafe';
    final MemoryOddsStore store = MemoryOddsStore()
      ..save(<String, PlaceRecord>{
        'kafe': PlaceRecord(visits: <DateTime>[DateTime(2026, 12, 4)]),
      });
    final ProviderContainer c = await open(tester, store, reminder: reminder);
    expect(find.text('How was Kafe Bertam?'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(reminder.tapped.value, isNull);
    await tester.tap(find.text('Not great'));
    await tester.pumpAndSettle();
    expect(c.read(oddsProvider)['kafe']!.verdict, Verdict.notGreat);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });
}
