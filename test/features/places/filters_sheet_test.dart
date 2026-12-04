import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makan_mana/core/theme/app_theme.dart';
import 'package:makan_mana/features/odds/domain/place_record.dart';
import 'package:makan_mana/features/odds/presentation/odds_providers.dart';
import 'package:makan_mana/features/places/data/demo_places_repository.dart';
import 'package:makan_mana/features/places/domain/place.dart';
import 'package:makan_mana/features/places/domain/places_repository.dart';
import 'package:makan_mana/features/places/presentation/filters_button.dart';
import 'package:makan_mana/features/places/presentation/places_providers.dart';

/// Android 14 and later scale small text by the full factor but damp large
/// sizes, which a linear scaler cannot reproduce.
class _DampedScaler extends TextScaler {
  const _DampedScaler();

  @override
  double scale(double fontSize) =>
      fontSize <= 14 ? fontSize * 2 : 28 + (fontSize - 14) * 1.3;

  @override
  double get textScaleFactor => 2;
}

/// Shows the wheel's count beside the Filters button.
class _Count extends ConsumerWidget {
  const _Count();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<Place>? on = ref.watch(wheelPlacesProvider).value;
    return Text('on wheel: ${on?.length}');
  }
}

/// The switch on the row labelled [label].
CupertinoSwitch switchOf(WidgetTester tester, String label) =>
    tester.widget<CupertinoSwitch>(
      find.descendant(
        of: find.widgetWithText(ListTile, label),
        matching: find.byType(CupertinoSwitch),
      ),
    );

CupertinoSwitch openNow(WidgetTester tester) => switchOf(tester, 'Open now');

void main() {
  Future<void> show(
    WidgetTester tester, {
    TextScaler scaler = TextScaler.noScaling,
  }) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.view.padding = tester.view.viewPadding = FakeViewPadding(
      bottom: 48 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          placesRepositoryProvider.overrideWithValue(
            const DemoPlacesRepository(delay: Duration.zero),
          ),
          searchAreaProvider.overrideWith(
            (_) async =>
                const SearchArea(latitude: 0, longitude: 0, radiusMetres: 2000),
          ),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: scaler),
            child: child!,
          ),
          home: const Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[FiltersButton(), _Count()],
              ),
            ),
          ),
        ),
      ),
    );
    for (int i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.byType(FiltersButton));
    await tester.pumpAndSettle();
  }

  testWidgets('the button counts the filters in use', (
    WidgetTester tester,
  ) async {
    await show(tester);
    expect(find.bySemanticsLabel('Filters, 4 in use'), findsOneWidget);
    expect(find.text('on wheel: 15'), findsOneWidget);
  });

  testWidgets('choosing filters counts the matches live and applies them '
      'with Show', (WidgetTester tester) async {
    await show(tester);
    await open(tester);
    expect(find.text('Show 15 places'), findsOneWidget);

    await tester.tap(find.text('Any').first);
    await tester.pumpAndSettle();
    // Rating no longer filters: the three rated under 4.0 come back.
    expect(find.text('Show 18 places'), findsOneWidget);
    expect(find.text('on wheel: 15'), findsOneWidget);

    await tester.ensureVisible(find.text('Show 18 places'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show 18 places'));
    await tester.pumpAndSettle();
    expect(find.text('Minimum rating'), findsNothing);
    expect(find.text('on wheel: 18'), findsOneWidget);
    expect(find.bySemanticsLabel('Filters, 3 in use'), findsOneWidget);
  });

  testWidgets('distance reads in kilometres, and the place count says how '
      'many of those that pass go on the wheel', (WidgetTester tester) async {
    await show(tester);
    await open(tester);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Distance')),
      isSemantics(
        label: 'Distance',
        value: '2 km',
        increasedValue: '3 km',
        decreasedValue: '1 km',
      ),
    );
    await tester.drag(find.text('Minimum rating'), const Offset(0, -2000));
    await tester.pumpAndSettle();
    // 20 allowed, 15 pass: all of them go on.
    expect(find.text('All 15 that pass.'), findsOneWidget);
    await tester.tap(find.text('5'));
    await tester.pumpAndSettle();
    expect(find.text('The nearest 5 of the 15 that pass.'), findsOneWidget);
    expect(find.text('Show 5 places'), findsOneWidget);
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(find.text('All 15 that pass.'), findsOneWidget);
  });

  testWidgets('filters nothing passes say so and offer no way to apply', (
    WidgetTester tester,
  ) async {
    await show(tester);
    await open(tester);
    await tester.tap(find.text('4.5'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('500+'));
    await tester.pumpAndSettle();
    expect(find.text('No matches'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(find.textContaining('lower the rating'), findsOneWidget);
  });

  testWidgets('a sheet closed without Show changes nothing', (
    WidgetTester tester,
  ) async {
    await show(tester);
    await open(tester);
    await tester.tap(find.text('Any').first);
    await tester.pumpAndSettle();
    // Tap above the sheet to close it.
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();
    expect(find.text('on wheel: 15'), findsOneWidget);
    expect(find.bySemanticsLabel('Filters, 4 in use'), findsOneWidget);
  });

  testWidgets('Reset is off at the defaults and brings them back', (
    WidgetTester tester,
  ) async {
    await show(tester);
    await open(tester);
    TextButton reset() =>
        tester.widget<TextButton>(find.widgetWithText(TextButton, 'Reset'));
    expect(reset().onPressed, isNull);

    await tester.tap(find.text('Open now'));
    await tester.pumpAndSettle();
    expect(openNow(tester).value, isFalse);
    expect(reset().onPressed, isNotNull);

    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(openNow(tester).value, isTrue);
    expect(find.text('Show 15 places'), findsOneWidget);
  });

  testWidgets('with nothing hearted, Favourites only is off and says how to '
      'heart a place', (WidgetTester tester) async {
    await show(tester);
    await open(tester);
    await tester.ensureVisible(find.text('Favourites only'));
    expect(switchOf(tester, 'Favourites only').onChanged, isNull);
    expect(
      find.text("Tap the heart on a place's card to add it here."),
      findsOneWidget,
    );
  });

  testWidgets('Favourites only keeps the hearted places alone on the wheel; '
      'a heart taken off in the list can go back on', (
    WidgetTester tester,
  ) async {
    await show(tester);
    final ProviderContainer c = ProviderScope.containerOf(
      tester.element(find.byType(FiltersButton)),
    );
    final List<Place> on = c.read(wheelPlacesProvider).value!;
    final OddsNotifier odds = c.read(oddsProvider.notifier);
    odds.toggleFavourite(on[0].id);
    odds.toggleFavourite(on[1].id);
    await open(tester);
    await tester.ensureVisible(find.text('Favourites only'));
    await tester.tap(find.text('Favourites only'));
    await tester.pumpAndSettle();
    expect(switchOf(tester, 'Favourites only').value, isTrue);
    expect(find.text('Show 2 places'), findsOneWidget);

    // Off in the list: one place passes, and the row stays to undo it.
    final Finder hearts = find.byTooltip('Favourite');
    expect(hearts, findsNWidgets(2));
    await tester.tap(hearts.first);
    await tester.pumpAndSettle();
    expect(c.read(favouritesProvider), hasLength(1));
    expect(find.text('Show 1 place'), findsOneWidget);
    expect(find.byTooltip('Favourite'), findsNWidgets(2));
    await tester.tap(find.byTooltip('Favourite').first);
    await tester.pumpAndSettle();
    expect(find.text('Show 2 places'), findsOneWidget);

    await tester.ensureVisible(find.text('Show 2 places'));
    await tester.tap(find.text('Show 2 places'));
    await tester.pumpAndSettle();
    expect(find.text('on wheel: 2'), findsOneWidget);
    expect(find.bySemanticsLabel('Filters, 5 in use'), findsOneWidget);
  });

  testWidgets('Reset odds asks first, then forgets what the wheel learned '
      'but keeps hearts and notes', (WidgetTester tester) async {
    await show(tester);
    final ProviderContainer c = ProviderScope.containerOf(
      tester.element(find.byType(FiltersButton)),
    );
    final OddsNotifier odds = c.read(oddsProvider.notifier);
    odds.won('a');
    odds.skip('b');
    odds.toggleFavourite('b');
    odds.setNote('c', 'Ask for less spicy');
    odds.rate('c', Verdict.good);
    await open(tester);
    await tester.ensureVisible(find.text('Reset odds'));
    await tester.tap(find.text('Reset odds'));
    await tester.pumpAndSettle();
    expect(find.text('Reset odds?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(c.read(oddsProvider)['a']!.wins, isNotEmpty);

    await tester.tap(find.text('Reset odds'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CupertinoDialogAction, 'Reset'));
    await tester.pumpAndSettle();
    final Map<String, PlaceRecord> left = c.read(oddsProvider);
    expect(left.keys, unorderedEquals(<String>['b', 'c']));
    expect(left['b']!.favourite, isTrue);
    expect(left['b']!.skips, isEmpty);
    expect(left['c']!.note, 'Ask for less spicy');
    expect(left['c']!.verdict, isNull);
    expect(find.text('Odds reset'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('with large system text the sheet fits and Show stays above '
      'the navigation bar', (WidgetTester tester) async {
    await show(tester, scaler: const _DampedScaler());
    await open(tester);
    expect(tester.takeException(), isNull);
    await tester.drag(find.text('Minimum rating'), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.text('Show 15 places')).bottom,
      lessThanOrEqualTo(915 - 48),
    );
  });

  testWidgets('with a places list that has no opening hours, Open now is not '
      'offered', (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          placesRepositoryProvider.overrideWithValue(_NoHours()),
          searchAreaProvider.overrideWith(
            (_) async =>
                const SearchArea(latitude: 0, longitude: 0, radiusMetres: 2000),
          ),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(body: Center(child: FiltersButton())),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    // Rating and reviews only: two filters in use.
    expect(find.bySemanticsLabel('Filters, 3 in use'), findsOneWidget);
    await tester.tap(find.byType(FiltersButton));
    await tester.pumpAndSettle();
    expect(find.text('Minimum rating'), findsOneWidget);
    expect(find.text('Open now'), findsNothing);
    expect(find.byType(CupertinoSwitch), findsOneWidget);
  });

  testWidgets('kinds of place toggle on and off, but the last one stays on', (
    WidgetTester tester,
  ) async {
    await show(tester);
    await open(tester);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Kedai makan')),
      isSemantics(isToggled: true),
    );
    // Kedai makan is the only kind on, so tapping it does nothing.
    await tester.tap(find.bySemanticsLabel('Kedai makan'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.bySemanticsLabel('Kedai makan')),
      isSemantics(isToggled: true),
    );
    await tester.tap(find.bySemanticsLabel('Fast food & chains'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.bySemanticsLabel('Fast food & chains')),
      isSemantics(isToggled: true),
    );
    // With two on, kedai makan can now be switched off.
    await tester.tap(find.bySemanticsLabel('Kedai makan'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.bySemanticsLabel('Kedai makan')),
      isSemantics(isToggled: false),
    );
    // The demo's places are all kedai makan, so nothing is left.
    expect(find.text('No matches'), findsOneWidget);
  });
}

/// A source whose places never say when they are open.
class _NoHours implements PlacesRepository {
  @override
  bool get knowsOpeningHours => false;

  @override
  Future<LatLon?> middle() async => null;

  @override
  Future<List<Place>> nearby(SearchArea area) async => const <Place>[];
}
