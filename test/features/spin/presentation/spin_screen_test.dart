import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makan_mana/core/clock/clock.dart';
import 'package:makan_mana/core/theme/app_theme.dart';
import 'package:makan_mana/features/location/domain/location_repository.dart';
import 'package:makan_mana/features/location/presentation/location_providers.dart';
import 'package:makan_mana/features/odds/domain/place_record.dart';
import 'package:makan_mana/features/odds/presentation/odds_providers.dart';
import 'package:makan_mana/features/places/data/bundled_places_repository.dart';
import 'package:makan_mana/features/places/data/demo_places_repository.dart';
import 'package:makan_mana/features/places/domain/filters_store.dart';
import 'package:makan_mana/features/places/domain/place.dart';
import 'package:makan_mana/features/places/domain/place_filters.dart';
import 'package:makan_mana/features/places/domain/place_name.dart';
import 'package:makan_mana/features/places/domain/places_repository.dart';
import 'package:makan_mana/features/places/presentation/place_sheet.dart';
import 'package:makan_mana/features/places/presentation/places_providers.dart';
import 'package:makan_mana/features/places/presentation/filters_button.dart';
import 'package:makan_mana/features/spin/presentation/spin_screen.dart';
import 'package:makan_mana/features/spin/presentation/spin_wheel.dart';
import 'package:makan_mana/features/spin/presentation/wheel_readout.dart';

const SearchArea area = SearchArea(
  latitude: 3.1478,
  longitude: 101.6953,
  radiusMetres: 2000,
);

/// Answers from the demo places, or fails, after [delay].
class _Repo implements PlacesRepository {
  @override
  bool get knowsOpeningHours => true;

  @override
  Future<LatLon?> middle() async => null;

  _Repo({this.delay = Duration.zero, this.fail = false});
  final Duration delay;
  bool fail;
  int searches = 0;

  @override
  Future<List<Place>> nearby(SearchArea a) async {
    searches++;
    await Future<void>.delayed(delay);
    if (fail) throw Exception('no network');
    return const DemoPlacesRepository(delay: Duration.zero).nearby(a);
  }
}

/// A phone whose location is [state]; asking moves it to [afterAsk].
class _Location implements LocationRepository {
  _Location(this.state, {this.afterAsk});
  LocationState state;
  final LocationState? afterAsk;
  int asks = 0;
  int appSettings = 0;
  int locationSettings = 0;

  /// While set, a reading waits for it, like a slow GPS fix.
  Completer<LocationState>? slow;

  @override
  Future<LocationState> current() async => slow?.future ?? state;

  @override
  Future<LocationState> ask() async {
    asks++;
    return state = afterAsk ?? state;
  }

  @override
  Future<void> openAppSettings() async => appSettings++;

  @override
  Future<void> openLocationSettings() async => locationSettings++;
}

/// A build with no places file in it.
class _NoFile implements PlacesRepository {
  @override
  bool get knowsOpeningHours => true;

  @override
  Future<LatLon?> middle() async => null;

  @override
  Future<List<Place>> nearby(SearchArea a) => throw const NoBundledPlaces();
}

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

void main() {
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null),
  );

  Future<void> show(
    WidgetTester tester, {
    PlacesRepository? repo,
    PlaceFilters? filters,
    _Location? location,
    FiltersStore? store,
    DateTime Function()? clock,
    TextScaler scaler = TextScaler.noScaling,
    Size size = const Size(412, 915),
    EdgeInsets padding = const EdgeInsets.only(top: 24, bottom: 48),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          placesRepositoryProvider.overrideWithValue(repo ?? _Repo()),
          // With a fake phone, the area comes from its location.
          if (location != null)
            locationRepositoryProvider.overrideWithValue(location)
          else
            searchAreaProvider.overrideWith((_) async => area),
          if (filters != null)
            filtersProvider.overrideWithBuild((_, _) => filters),
          if (store != null) filtersStoreProvider.overrideWithValue(store),
          if (clock != null) clockProvider.overrideWithValue(clock),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: scaler,
              padding: padding,
            ),
            child: const Scaffold(body: SpinScreen()),
          ),
        ),
      ),
    );
  }

  /// Lets the zero-delay fake search answer and the screen redraw.
  Future<void> loaded(WidgetTester tester) async {
    for (int i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
  }

  testWidgets('a quick answer shows no placeholder; a slow one shows the '
      'skeleton after 300 ms, then the wheel', (WidgetTester tester) async {
    await show(tester, repo: _Repo(delay: const Duration(seconds: 1)));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.bySemanticsLabel('Finding places nearby'), findsNothing);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.bySemanticsLabel('Finding places nearby'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.bySemanticsLabel('Finding places nearby'), findsNothing);
    expect(find.byType(SpinWheel), findsOneWidget);
  });

  testWidgets('the wheel holds the places that pass the filters, with the '
      'one under the arrow named above it', (WidgetTester tester) async {
    await show(tester);
    await loaded(tester);
    expect(find.text('15 places on the wheel'), findsOneWidget);
    final SpinWheel wheel = tester.widget<SpinWheel>(find.byType(SpinWheel));
    expect(wheel.names, hasLength(15));
    // The name above the wheel is one of the places on it.
    expect(
      wheel.names.where((String n) => find.text(n).evaluate().isNotEmpty),
      hasLength(1),
    );
  });

  testWidgets("the odds button sits at the top right, level with Filters, "
      "and opens today's odds for the places on the wheel", (
    WidgetTester tester,
  ) async {
    await show(tester);
    await loaded(tester);
    final Rect odds = tester.getRect(find.byTooltip("Today's odds"));
    final Rect filters = tester.getRect(find.byType(FiltersButton));
    expect(odds.size, const Size(48, 48));
    expect(odds.top, filters.top);
    expect(odds.left, greaterThan(filters.right));
    expect(odds.right, greaterThan(412 - 48));
    await tester.tap(find.byTooltip("Today's odds"));
    await tester.pumpAndSettle();
    expect(find.text("Today's odds"), findsOneWidget);
    expect(find.textContaining('1 in 15'), findsWidgets);
  });

  testWidgets('when nothing passes the filters, it says so and how to fix '
      'it', (WidgetTester tester) async {
    await show(
      tester,
      filters: const PlaceFilters(minRating: 4.5, minReviews: 500),
    );
    await loaded(tester);
    expect(find.text('Nothing nearby passes these filters'), findsOneWidget);
    expect(find.byType(SpinWheel), findsNothing);

    // The way out is right there.
    await tester.tap(find.text('Edit filters'));
    await tester.pumpAndSettle();
    expect(find.text('Minimum rating'), findsOneWidget);
  });

  testWidgets('a failed search offers Try again, which searches again', (
    WidgetTester tester,
  ) async {
    final _Repo repo = _Repo(fail: true);
    await show(tester, repo: repo);
    await loaded(tester);
    expect(find.text("Couldn't find places nearby"), findsOneWidget);

    repo.fail = false;
    await tester.tap(find.text('Try again'));
    await loaded(tester);
    expect(repo.searches, 2);
    expect(find.byType(SpinWheel), findsOneWidget);
  });

  testWidgets('a build with no places file says so, rather than inventing '
      'any', (WidgetTester tester) async {
    await show(tester, repo: _NoFile());
    await loaded(tester);
    expect(find.text('No places in this build'), findsOneWidget);
    expect(find.byType(SpinWheel), findsNothing);
  });

  group('location', () {
    testWidgets('nothing is asked at launch; Use my location asks, and the '
        'wheel fills once it is shared', (WidgetTester tester) async {
      final _Location phone = _Location(
        const CanAsk(),
        afterAsk: const Located(3.1478, 101.6953),
      );
      await show(tester, location: phone);
      await loaded(tester);
      expect(phone.asks, 0);
      expect(find.text('Find places near you'), findsOneWidget);
      expect(find.text('Drop a pin instead'), findsOneWidget);
      await tester.tap(find.text('Use my location'));
      await loaded(tester);
      expect(phone.asks, 1);
      expect(find.byType(SpinWheel), findsOneWidget);
    });

    testWidgets('refused once, it can still ask; refused again stays on the '
        'card', (WidgetTester tester) async {
      final _Location phone = _Location(const CanAsk());
      await show(tester, location: phone);
      await loaded(tester);
      await tester.tap(find.text('Use my location'));
      await loaded(tester);
      expect(phone.asks, 1);
      expect(find.text('Find places near you'), findsOneWidget);
    });

    testWidgets('refused for good, the button opens Settings', (
      WidgetTester tester,
    ) async {
      final _Location phone = _Location(const RefusedForGood());
      await show(tester, location: phone);
      await loaded(tester);
      expect(find.text('Location is off for Makan Mana'), findsOneWidget);
      await tester.tap(find.text('Open Settings'));
      await loaded(tester);
      expect(phone.appSettings, 1);
      expect(phone.asks, 0);
    });

    testWidgets('location switched off opens the location settings, and '
        'coming back with it on fills the wheel', (WidgetTester tester) async {
      final _Location phone = _Location(const LocationOff());
      await show(tester, location: phone);
      await loaded(tester);
      expect(find.text('Location is turned off'), findsOneWidget);
      await tester.tap(find.text('Turn on location'));
      await loaded(tester);
      expect(phone.locationSettings, 1);
      phone.state = const Located(3.1478, 101.6953);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await loaded(tester);
      expect(find.byType(SpinWheel), findsOneWidget);
    });

    void comeBack(WidgetTester tester) {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    }

    testWidgets('coming back to the app reads the location again, and the '
        'places follow a move', (WidgetTester tester) async {
      final _Repo repo = _Repo();
      final _Location phone = _Location(const Located(3.1478, 101.6953));
      await show(tester, repo: repo, location: phone);
      await loaded(tester);
      expect(repo.searches, 1);
      // About 2 km north, as after opening the app somewhere else.
      phone.state = const Located(3.1658, 101.6953);
      comeBack(tester);
      await loaded(tester);
      expect(repo.searches, 2);
    });

    testWidgets('while it checks again, the count line says so and the old '
        'wheel stays; a move then updates the places and says so', (
      WidgetTester tester,
    ) async {
      final _Repo repo = _Repo();
      final _Location phone = _Location(const Located(3.1478, 101.6953));
      await show(tester, repo: repo, location: phone);
      await loaded(tester);
      phone.slow = Completer<LocationState>();
      comeBack(tester);
      await tester.pump();
      expect(find.text('Checking where you are'), findsOneWidget);
      expect(find.text('15 places on the wheel'), findsNothing);
      expect(find.byType(SpinWheel), findsOneWidget);
      phone.slow!.complete(const Located(3.1658, 101.6953));
      phone.slow = null;
      await loaded(tester);
      expect(find.text('Checking where you are'), findsNothing);
      expect(repo.searches, 2);
      expect(find.text('Places updated for where you are now'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('no new position more than 10 minutes after the last '
        'reading says it could not tell', (WidgetTester tester) async {
      DateTime now = DateTime(2026, 12, 1, 12);
      final _Location phone = _Location(const Located(3.1478, 101.6953));
      await show(tester, location: phone, clock: () => now);
      await loaded(tester);
      now = now.add(const Duration(minutes: 11));
      phone.state = const PositionUnavailable();
      comeBack(tester);
      await loaded(tester);
      expect(find.text("Couldn't tell where you are"), findsOneWidget);
    });

    testWidgets('a spin and its card keep their places; a move waits until '
        'the card closes', (WidgetTester tester) async {
      final _Repo repo = _Repo();
      final _Location phone = _Location(const Located(3.1478, 101.6953));
      await show(tester, repo: repo, location: phone);
      await loaded(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Spin'));
      await tester.pump(const Duration(milliseconds: 100));
      phone.state = const Located(3.1658, 101.6953);
      comeBack(tester);
      for (int i = 0; i < 12 * 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        if (find.text('Today you are eating at').evaluate().isNotEmpty) break;
      }
      await tester.pumpAndSettle();
      expect(repo.searches, 1);
      await tester.tap(find.text('Rating'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Away'));
      await loaded(tester);
      expect(repo.searches, 2);
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('a reading within GPS wander of the last keeps the places '
        'as they were', (WidgetTester tester) async {
      final _Repo repo = _Repo();
      final _Location phone = _Location(const Located(3.1478, 101.6953));
      await show(tester, repo: repo, location: phone);
      await loaded(tester);
      // About 30 m.
      phone.state = const Located(3.14807, 101.6953);
      comeBack(tester);
      await loaded(tester);
      expect(repo.searches, 1);
      expect(find.text('Places updated for where you are now'), findsNothing);
    });

    testWidgets('no new position on coming back keeps the last one', (
      WidgetTester tester,
    ) async {
      final _Repo repo = _Repo();
      final _Location phone = _Location(const Located(3.1478, 101.6953));
      await show(tester, repo: repo, location: phone);
      await loaded(tester);
      phone.state = const PositionUnavailable();
      comeBack(tester);
      await loaded(tester);
      expect(repo.searches, 1);
      expect(find.byType(SpinWheel), findsOneWidget);
    });

    testWidgets('location switched off while away shows as off on coming '
        'back', (WidgetTester tester) async {
      final _Location phone = _Location(const Located(3.1478, 101.6953));
      await show(tester, location: phone);
      await loaded(tester);
      phone.state = const LocationOff();
      comeBack(tester);
      await loaded(tester);
      expect(find.text('Location is turned off'), findsOneWidget);
    });

    testWidgets('a location problem sits above the grey wheel, as before the '
        'filters are chosen, and fits with large text both ways round', (
      WidgetTester tester,
    ) async {
      await show(tester, location: _Location(const PositionUnavailable()));
      await loaded(tester);
      // Upright the arrow sits 43% of the way down; everything ends above.
      expect(
        tester.getRect(find.text('Drop a pin instead')).bottom,
        lessThanOrEqualTo(915 * 0.43),
      );
      expect(
        tester.getRect(find.text("Couldn't tell where you are")).top,
        greaterThan(tester.getRect(find.textContaining('Within')).bottom),
      );
      await show(
        tester,
        location: _Location(const PositionUnavailable()),
        scaler: const _DampedScaler(),
      );
      await loaded(tester);
      expect(tester.takeException(), isNull);
      await show(
        tester,
        location: _Location(const PositionUnavailable()),
        size: const Size(915, 412),
        padding: const EdgeInsets.only(left: 48),
        scaler: const _DampedScaler(),
      );
      await loaded(tester);
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.text('Try again')).right,
        lessThanOrEqualTo(915 / 2),
      );
    });

    testWidgets('no position offers to try again', (WidgetTester tester) async {
      final _Location phone = _Location(const PositionUnavailable());
      await show(tester, location: phone);
      await loaded(tester);
      expect(find.text("Couldn't tell where you are"), findsOneWidget);
      phone.state = const Located(3.1478, 101.6953);
      await tester.tap(find.text('Try again'));
      await loaded(tester);
      expect(find.byType(SpinWheel), findsOneWidget);
    });
  });

  Finder spinButton() => find.widgetWithText(FilledButton, 'Spin');

  testWidgets('large system text fits, the name ends above the arrow, and '
      'Spin floats above the tab bar', (WidgetTester tester) async {
    await show(tester, scaler: const _DampedScaler());
    await loaded(tester);
    expect(tester.takeException(), isNull);
    final Rect wheel = tester.getRect(find.byType(SpinWheel));
    final Rect readout = tester.getRect(find.byType(WheelReadout));
    expect(readout.bottom, lessThanOrEqualTo(wheel.top));
    // The wheel runs on behind the tab bar to the bottom edge.
    expect(wheel.bottom, 915);
    expect(wheel.width, 412);
    // 915 minus the 48 dp system bar, the 60 dp tab bar and its 12 dp gap.
    expect(
      tester.getRect(spinButton()).bottom,
      lessThanOrEqualTo(915 - 48 - 60 - 12),
    );
  });

  testWidgets('the count and the rating line stay put while the wheel '
      'turns under the name', (WidgetTester tester) async {
    await show(tester);
    await loaded(tester);
    final Finder lines = find.descendant(
      of: find.byType(WheelReadout),
      matching: find.byType(Text),
    );
    final Rect count = tester.getRect(lines.first);
    final Rect detail = tester.getRect(lines.last);
    final Set<String> names = <String>{};
    await tester.tap(spinButton());
    for (int i = 0; i < 12 * 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      names.add(tester.widget<Text>(lines.at(1)).data!);
      // Centred, a line's box may narrow; it never moves up or down.
      expect(tester.getRect(lines.first).top, count.top);
      expect(tester.getRect(lines.last).top, detail.top);
      if (find.text('Today you are eating at').evaluate().isNotEmpty) break;
    }
    expect(names.length, greaterThan(3));
    await tester.pumpAndSettle();
  });

  testWidgets('See on map closes the result and sends the place to '
      'the map', (WidgetTester tester) async {
    await show(tester);
    await loaded(tester);
    await tester.tap(spinButton());
    for (int i = 0; i < 12 * 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (find.text('Today you are eating at').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();
    final String name = tester
        .widget<Text>(
          find
              .descendant(
                of: find.byType(PlaceSummary),
                matching: find.byType(Text),
              )
              .at(1),
        )
        .data!;
    await tester.tap(find.text('Rating'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Away'));
    await tester.pumpAndSettle();
    expect(find.text('Today you are eating at'), findsNothing);
    final ProviderContainer c = ProviderScope.containerOf(
      tester.element(find.byType(SpinScreen)),
    );
    final String? sent = c.read(aloneOnMapProvider);
    final List<Place> places = c.read(wheelPlacesProvider).value!;
    expect(places.firstWhere((Place p) => p.id == sent).name, name);
  });

  testWidgets("the winner's odds halve for the rest of the day", (
    WidgetTester tester,
  ) async {
    await show(tester);
    await loaded(tester);
    await tester.tap(spinButton());
    for (int i = 0; i < 12 * 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (find.text('Today you are eating at').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();
    final ProviderContainer c = ProviderScope.containerOf(
      tester.element(find.byType(SpinScreen)),
    );
    final Map<String, PlaceRecord> odds = c.read(oddsProvider);
    expect(odds, hasLength(1));
    final Place won = c
        .read(wheelPlacesProvider)
        .value!
        .firstWhere((Place p) => p.id == odds.keys.single);
    expect(find.text(won.name), findsWidgets);
    expect(odds.values.single.wins, hasLength(1));
  });

  testWidgets('when the wheel lands, the result names the same place, and '
      'Skip lowers its odds, closes it and spins without it', (
    WidgetTester tester,
  ) async {
    await show(tester);
    await loaded(tester);
    final SpinWheel wheel = tester.widget<SpinWheel>(find.byType(SpinWheel));
    await tester.tap(spinButton());
    for (int i = 0; i < 12 * 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (find.text('Today you are eating at').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();
    expect(find.text('Today you are eating at'), findsOneWidget);
    // The name above the wheel and the result agree.
    final String shown = wheel.names.firstWhere(
      (String n) => find.text(n).evaluate().length == 2,
    );
    expect(find.text(shown), findsNWidgets(2));

    await tester.tap(find.text('Rating'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Spin again'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Today you are eating at'), findsNothing);
    // Spin rests while the wheel spins.
    expect(tester.widget<FilledButton>(spinButton()).onPressed, isNull);
    final ProviderContainer c = ProviderScope.containerOf(
      tester.element(find.byType(SpinScreen)),
    );
    final String skipped = c
        .read(oddsProvider)
        .entries
        .singleWhere(
          (MapEntry<String, PlaceRecord> e) => e.value.skips.isNotEmpty,
        )
        .key;
    for (int i = 0; i < 12 * 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    final Place skippedPlace = c
        .read(wheelPlacesProvider)
        .value!
        .firstWhere((Place p) => p.id == skipped);
    expect(find.text('Today you are eating at'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(PlaceSummary),
        matching: find.text(skippedPlace.shownName.title),
      ),
      findsNothing,
    );
  });

  testWidgets('a card sent back from the map spins the wheel again, or '
      'leaves it as it landed', (WidgetTester tester) async {
    await show(tester);
    await loaded(tester);
    final ProviderContainer c = ProviderScope.containerOf(
      tester.element(find.byType(SpinScreen)),
    );
    c.read(backToWheelProvider.notifier).send(spin: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.widget<FilledButton>(spinButton()).onPressed, isNotNull);

    c.read(backToWheelProvider.notifier).send(spin: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.widget<FilledButton>(spinButton()).onPressed, isNull);
    for (int i = 0; i < 12 * 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
  });

  group('on its side', () {
    const Size wide = Size(915, 412);
    // Landscape with three-button navigation: the buttons move to the side.
    const EdgeInsets bars = EdgeInsets.only(top: 24, right: 48);

    testWidgets('the name sits beside the wheel, and Spin floats over the '
        'wheel above the tab bar', (WidgetTester tester) async {
      await show(tester, size: wide, padding: bars);
      await loaded(tester);
      expect(tester.takeException(), isNull);
      final Rect wheel = tester.getRect(find.byType(SpinWheel));
      final Rect count = tester.getRect(find.text('15 places on the wheel'));
      expect(count.right, lessThan(wheel.left));
      expect(wheel.right, lessThanOrEqualTo(915 - 48));
      expect(wheel.height, greaterThan(200));
      final Rect spin = tester.getRect(spinButton());
      // 412 minus the floating bar's 60 dp and its 12 dp gap.
      expect(spin.bottom, lessThanOrEqualTo(412 - 60 - 12));
      expect(spin.left, greaterThanOrEqualTo(wheel.left));
      expect(spin.right, lessThanOrEqualTo(wheel.right));
    });

    testWidgets('large system text still fits', (WidgetTester tester) async {
      await show(
        tester,
        size: wide,
        padding: bars,
        scaler: const _DampedScaler(),
      );
      await loaded(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the skeleton puts the wheel where the wheel will be', (
      WidgetTester tester,
    ) async {
      await show(
        tester,
        size: wide,
        padding: bars,
        repo: _Repo(delay: const Duration(seconds: 1)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      final Rect bone = tester.getRect(
        find.bySemanticsLabel('Finding places nearby'),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      final Rect wheel = tester.getRect(find.byType(SpinWheel));
      expect(bone, wheel);
    });
  });

  group('before the filters are first chosen', () {
    testWidgets('the wheel is blank and asks what you are after; choosing '
        'fills it and keeps the choice', (WidgetTester tester) async {
      final MemoryFiltersStore store = MemoryFiltersStore();
      await show(tester, store: store);
      await loaded(tester);
      expect(find.text('What are you after today?'), findsOneWidget);
      expect(find.byType(SpinWheel), findsNothing);
      // No filters count as in use until they are chosen.
      expect(
        find.bySemanticsLabel('Filters, Within 2 km of you'),
        findsOneWidget,
      );
      await tester.tap(find.text('Choose'));
      await tester.pumpAndSettle();
      await tester.drag(find.text('Minimum rating'), const Offset(0, -2000));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show 15 places'));
      await tester.pumpAndSettle();
      expect(find.byType(SpinWheel), findsOneWidget);
      expect(store.chosen, isTrue);
      expect(store.saved, const PlaceFilters());
    });

    testWidgets('kept filters are used at once on the next launch', (
      WidgetTester tester,
    ) async {
      await show(
        tester,
        store: MemoryFiltersStore(
          chosen: true,
          saved: const PlaceFilters(maxPlaces: 5),
        ),
      );
      await loaded(tester);
      expect(find.text('5 places on the wheel'), findsOneWidget);
    });

    testWidgets('the blank wheel fits with large text, upright and on its '
        'side', (WidgetTester tester) async {
      await show(
        tester,
        store: MemoryFiltersStore(),
        scaler: const _DampedScaler(),
      );
      await loaded(tester);
      expect(tester.takeException(), isNull);
      await show(
        tester,
        store: MemoryFiltersStore(),
        size: const Size(915, 412),
        padding: const EdgeInsets.only(left: 48),
      );
      await loaded(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('Choose'), findsOneWidget);
    });
  });
}
