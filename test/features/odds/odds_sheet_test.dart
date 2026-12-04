import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makan_mana/core/clock/clock.dart';
import 'package:makan_mana/core/theme/app_theme.dart';
import 'package:makan_mana/features/odds/domain/place_record.dart';
import 'package:makan_mana/features/odds/presentation/odds_providers.dart';
import 'package:makan_mana/features/odds/presentation/odds_sheet.dart';
import 'package:makan_mana/features/places/domain/place.dart';
import 'package:makan_mana/features/places/presentation/places_providers.dart';

Place place(int i) => Place(
  id: 'p$i',
  name: 'Kedai $i',
  rating: 4.2,
  reviewCount: 100,
  latitude: 0,
  longitude: 0,
  distanceMetres: 100,
  openNow: true,
);

/// Android 14 and later damp large text; a linear scaler cannot show it.
class _DampedScaler extends TextScaler {
  const _DampedScaler();

  @override
  double scale(double fontSize) =>
      fontSize <= 14 ? fontSize * 2 : 28 + (fontSize - 14) * 1.3;

  @override
  double get textScaleFactor => 2;
}

void main() {
  final DateTime now = DateTime(2026, 12, 4, 12);
  final DateTime today = DateTime(2026, 12, 4);

  Future<ProviderContainer> open(
    WidgetTester tester, {
    required List<Place> places,
    String? focus,
    TextScaler scaler = TextScaler.noScaling,
  }) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final ProviderContainer c = ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(() => now),
        wheelPlacesProvider.overrideWithValue(AsyncData<List<Place>>(places)),
      ],
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          theme: buildAppTheme(),
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: scaler),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) => TextButton(
                onPressed: () => showOddsSheet(context, focus: focus),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    return c;
  }

  Future<void> tapOpen(WidgetTester tester) async {
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('places grouped by better, even and lower odds, each that '
      'differs with its chance and what moved it', (WidgetTester tester) async {
    final List<Place> wheel = <Place>[for (int i = 0; i < 4; i++) place(i)];
    final ProviderContainer c = await open(tester, places: wheel);
    c.read(oddsProvider.notifier)
      ..toggleFavourite('p2')
      ..skip('p0');
    await tapOpen(tester);
    expect(find.text("Today's odds"), findsOneWidget);
    // Weights: p2 2, p1 1, p3 1, p0 0.7, out of 4.7.
    final List<double> tops = <double>[
      for (final String n in <String>[
        'Kedai 2',
        'Kedai 1',
        'Kedai 3',
        'Kedai 0',
      ])
        tester.getTopLeft(find.text(n)).dy,
    ];
    expect(tops, orderedEquals(<double>[...tops]..sort()));
    expect(find.text('Better odds'), findsOneWidget);
    expect(find.text('Even odds'), findsOneWidget);
    expect(find.text('Lower odds'), findsOneWidget);
    expect(find.text('1 in 2'), findsOneWidget);
    // The even places share one chance, said once in their header.
    expect(find.text('1 in 5 each'), findsOneWidget);
    expect(find.text('1 in 5'), findsNothing);
    expect(find.text('1 in 7'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    // A screen reader hears each row whole, its reasons included.
    expect(
      tester.getSemantics(find.text('Kedai 2')).label,
      contains('Favourite, raises the odds'),
    );
    expect(
      tester.getSemantics(find.text('Kedai 0')).label,
      contains('Skipped today, lowers the odds'),
    );
  });

  testWidgets("a win today is named, and halves the place's chance", (
    WidgetTester tester,
  ) async {
    final ProviderContainer c = await open(
      tester,
      places: <Place>[place(0), place(1)],
    );
    c.read(oddsProvider.notifier).won('p0');
    expect(c.read(oddsProvider)['p0']!.wins, <DateTime>[today]);
    await tapOpen(tester);
    expect(find.textContaining('Won today'), findsOneWidget);
    expect(find.text('1 in 3'), findsOneWidget);
    expect(find.text('1 in 2 each'), findsOneWidget);
  });

  testWidgets('opened on a place far down the list, it scrolls to that '
      'place and marks it', (WidgetTester tester) async {
    final List<Place> wheel = <Place>[for (int i = 0; i < 80; i++) place(i)];
    final ProviderContainer c = await open(tester, places: wheel, focus: 'p70');
    // Lowered, so it ranks near the foot.
    c.read(oddsProvider.notifier).rate('p70', Verdict.notGreat);
    await tapOpen(tester);
    final Finder row = find.text('Kedai 70');
    expect(row.hitTestable(), findsOneWidget);
    final Container marked = tester.widget<Container>(
      find.ancestor(of: row, matching: find.byType(Container)).first,
    );
    expect((marked.decoration! as BoxDecoration).color, isNotNull);
  });

  testWidgets('past a few, the even places fold away until asked for', (
    WidgetTester tester,
  ) async {
    final List<Place> wheel = <Place>[for (int i = 0; i < 10; i++) place(i)];
    await open(tester, places: wheel);
    await tapOpen(tester);
    expect(find.text('Kedai 3'), findsOneWidget);
    expect(find.text('Kedai 4'), findsNothing);
    await tester.tap(find.text('And 6 more'));
    await tester.pumpAndSettle();
    expect(find.text('And 6 more'), findsNothing);
    expect(find.text('Kedai 9'), findsOneWidget);
  });

  testWidgets('opened on an even place past the fold, the fold stays open', (
    WidgetTester tester,
  ) async {
    final List<Place> wheel = <Place>[for (int i = 0; i < 10; i++) place(i)];
    await open(tester, places: wheel, focus: 'p8');
    await tapOpen(tester);
    expect(find.text('Kedai 8').hitTestable(), findsOneWidget);
    expect(find.textContaining(RegExp(r'^And \d+ more')), findsNothing);
  });

  testWidgets('no lines between the rows', (WidgetTester tester) async {
    final List<Place> wheel = <Place>[for (int i = 0; i < 4; i++) place(i)];
    final ProviderContainer c = await open(tester, places: wheel);
    c.read(oddsProvider.notifier).toggleFavourite('p1');
    await tapOpen(tester);
    final Iterable<Container> boxes = tester.widgetList<Container>(
      find.descendant(
        of: find.byType(OddsSheet),
        matching: find.byType(Container),
      ),
    );
    expect(
      boxes.where(
        (Container b) =>
            b.decoration is BoxDecoration &&
            (b.decoration! as BoxDecoration).border != null,
      ),
      isEmpty,
    );
  });

  testWidgets('Reset odds at the foot asks first, then forgets what the '
      'wheel learned but keeps hearts and notes', (WidgetTester tester) async {
    final List<Place> wheel = <Place>[for (int i = 0; i < 3; i++) place(i)];
    final ProviderContainer c = await open(tester, places: wheel);
    c.read(oddsProvider.notifier)
      ..won('p0')
      ..skip('p1')
      ..toggleFavourite('p1')
      ..setNote('p2', 'Ask for less spicy')
      ..rate('p2', Verdict.good);
    await tapOpen(tester);
    await tester.ensureVisible(find.text('Reset odds'));
    await tester.tap(find.text('Reset odds'));
    await tester.pumpAndSettle();
    expect(find.text('Reset odds?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(c.read(oddsProvider)['p0']!.wins, isNotEmpty);

    await tester.tap(find.text('Reset odds'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CupertinoDialogAction, 'Reset'));
    await tester.pumpAndSettle();
    final Map<String, PlaceRecord> left = c.read(oddsProvider);
    expect(left.keys, unorderedEquals(<String>['p1', 'p2']));
    expect(left['p1']!.favourite, isTrue);
    expect(left['p1']!.skips, isEmpty);
    expect(left['p2']!.note, 'Ask for less spicy');
    expect(left['p2']!.verdict, isNull);
    expect(find.text('Odds reset'), findsOneWidget);
    // The list shows the reset at once: only the hearted place differs.
    expect(find.text('Lower odds'), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('with nothing on the wheel it says how to fill it', (
    WidgetTester tester,
  ) async {
    await open(tester, places: const <Place>[]);
    await tapOpen(tester);
    expect(find.textContaining('Nothing on the wheel yet'), findsOneWidget);
  });

  testWidgets('with large system text every row still fits', (
    WidgetTester tester,
  ) async {
    final List<Place> wheel = <Place>[for (int i = 0; i < 6; i++) place(i)];
    final ProviderContainer c = await open(
      tester,
      places: wheel,
      scaler: const _DampedScaler(),
    );
    c.read(oddsProvider.notifier)
      ..toggleFavourite('p1')
      ..rate('p1', Verdict.good)
      ..eatHere('p1')
      ..skip('p1');
    await tapOpen(tester);
    expect(tester.takeException(), isNull);
  });
}
