import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makan_mana/core/clock/clock.dart';
import 'package:makan_mana/core/theme/app_theme.dart';
import 'package:makan_mana/core/widgets/tab_back.dart';
import 'package:makan_mana/features/odds/domain/lunch_reminder.dart';
import 'package:makan_mana/features/odds/domain/place_record.dart';
import 'package:makan_mana/features/odds/presentation/odds_providers.dart';
import 'package:makan_mana/features/places/domain/place_name.dart';
import 'package:makan_mana/features/places/domain/opening_hours.dart';
import 'package:makan_mana/features/places/domain/place.dart';
import 'package:makan_mana/features/places/domain/review.dart';
import 'package:makan_mana/features/places/presentation/maps_link.dart';
import 'package:makan_mana/features/places/presentation/place_card.dart';
import 'package:makan_mana/features/places/presentation/places_providers.dart';
import 'package:makan_mana/features/places/presentation/place_sheet.dart';

const Place mamak = Place(
  id: 'ChIJ-mamak',
  name: 'Restoran Mamak',
  rating: 4.0,
  reviewCount: 5420,
  latitude: 0,
  longitude: 0,
  distanceMetres: 1200,
  openNow: true,
);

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

/// The button labelled [label].
Rect button(WidgetTester tester, String label) => tester.getRect(
  find
      .ancestor(
        of: find.text(label),
        matching: find.byWidgetPredicate((Widget w) => w is ButtonStyleButton),
      )
      .first,
);

void main() {
  // The app's own font, so a row is as wide here as on the phone; the
  // test font's square glyphs run far wider.
  setUpAll(() async {
    final FontLoader font = FontLoader('PlusJakartaSans');
    for (final String w in <String>[
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
    ]) {
      font.addFont(
        rootBundle.load(
          'assets/fonts/plus_jakarta_sans/PlusJakartaSans-$w.ttf',
        ),
      );
    }
    await font.load();
  });

  late List<Uri> opened;
  late bool canOpen;
  late int skipped;

  Future<void> show(
    WidgetTester tester, {
    Place place = mamak,
    DateTime? now,
    TextScaler scaler = TextScaler.noScaling,
    bool full = true,
    bool won = true,
    VoidCallback? onSeeOnMap,
    List<Place> nearby = const <Place>[],
    List<Place>? wheel,
    LunchReminder? reminder,
  }) async {
    opened = <Uri>[];
    canOpen = true;
    skipped = 0;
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
          clockProvider.overrideWithValue(
            () => now ?? DateTime(2026, 11, 24, 12),
          ),
          openLinkProvider.overrideWithValue((Uri uri) async {
            opened.add(uri);
            return canOpen;
          }),
          nearbyPlacesProvider.overrideWith((_) async => nearby),
          if (wheel != null)
            wheelPlacesProvider.overrideWithValue(
              AsyncData<List<Place>>(wheel),
            ),
          // Already offered and turned down, unless a test says otherwise.
          lunchReminderProvider.overrideWithValue(
            reminder ?? (MemoryLunchReminder()..offered = true),
          ),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: scaler),
            child: child!,
          ),
          home: Scaffold(
            body: Stack(
              children: <Widget>[
                Positioned.fill(
                  child: PlaceCardHost(
                    place: place,
                    won: won,
                    onClose: () {},
                    onSeeOnMap: onSeeOnMap,
                    onSkip: () => skipped++,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Up to medium, then to the full sheet where there is one.
    if (full) {
      for (int i = 0; i < 2; i++) {
        await tester.tap(find.text('Rating'));
        await tester.pumpAndSettle();
      }
    }
  }

  testWidgets('it names the place with its rating, reviews and distance', (
    WidgetTester tester,
  ) async {
    await show(tester);
    expect(find.text('Today you are eating at'), findsOneWidget);
    expect(find.text('Restoran Mamak'), findsOneWidget);
    expect(find.text('4.0'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.star_fill), findsOneWidget);
    expect(find.text('5,420'), findsOneWidget);
    expect(find.text('1.2 km'), findsOneWidget);
  });

  testWidgets('a place nobody has rated says so, without a star', (
    WidgetTester tester,
  ) async {
    await show(
      tester,
      place: const Place(
        id: 'x',
        name: 'Gerai Baru',
        rating: null,
        reviewCount: 0,
        latitude: 0,
        longitude: 0,
        distanceMetres: 80,
        openNow: true,
      ),
    );
    expect(find.text('None'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.star_fill), findsNothing);
  });

  testWidgets('Google Maps hands the phone a Maps link to the place', (
    WidgetTester tester,
  ) async {
    await show(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Google Maps'));
    await tester.pump();
    expect(opened.single.host, 'www.google.com');
    expect(opened.single.path, '/maps/search/');
    expect(opened.single.queryParameters, <String, String>{
      'api': '1',
      'query': 'Restoran Mamak',
      'query_place_id': 'ChIJ-mamak',
    });
  });

  test('a made-up demo place is searched for by name only', () {
    const Place demo = Place(
      id: 'demo-warung-soto',
      name: 'Warung Soto',
      rating: 4.2,
      reviewCount: 288,
      latitude: 0,
      longitude: 0,
      distanceMetres: 1400,
      openNow: true,
    );
    expect(
      mapsLinkFor(demo).queryParameters.containsKey('query_place_id'),
      isFalse,
    );
  });

  testWidgets("when nothing can open the link, it says it couldn't", (
    WidgetTester tester,
  ) async {
    await show(tester);
    canOpen = false;
    await tester.tap(find.widgetWithText(TextButton, 'Google Maps'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text("Couldn't open Google Maps"), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('the heart makes the place a favourite, and takes it off', (
    WidgetTester tester,
  ) async {
    await show(tester, full: false);
    final ProviderContainer c = ProviderScope.containerOf(
      tester.element(find.byType(PlaceCardHost)),
    );
    Rect target(String tip) => tester.getRect(
      find.ancestor(of: find.byTooltip(tip), matching: find.byType(IconButton)),
    );
    final Rect heart = target('Favourite');
    final Rect close = target('Close');
    expect(heart.right, lessThanOrEqualTo(close.left));
    expect(heart.size, const Size(48, 48));
    // The name stops short of both.
    expect(
      tester.getRect(find.text(mamak.shownName.title)).right,
      lessThanOrEqualTo(heart.left),
    );

    await tester.tap(find.byTooltip('Favourite'));
    await tester.pumpAndSettle();
    expect(c.read(oddsProvider)[mamak.id]!.favourite, isTrue);
    expect(
      tester.getSemantics(find.byTooltip('Favourite')),
      isSemantics(hasToggledState: true, isToggled: true, isButton: true),
    );
    await tester.tap(find.byTooltip('Favourite'));
    await tester.pumpAndSettle();
    expect(c.read(oddsProvider)[mamak.id]?.favourite ?? false, isFalse);
  });

  testWidgets('Spin again asks for another spin', (WidgetTester tester) async {
    await show(tester);
    await tester.tap(find.text('Spin again'));
    expect(skipped, 1);
  });

  testWidgets('tapping the distance shows the place on the map; without a '
      'map to show it on, the distance is only a figure', (
    WidgetTester tester,
  ) async {
    int seen = 0;
    await show(tester, full: false, onSeeOnMap: () => seen++);
    expect(
      tester.getSemantics(find.text('1.2 km')),
      isSemantics(isButton: true, hasTapAction: true, hint: 'See on map'),
    );
    expect(find.byIcon(CupertinoIcons.chevron_right), findsOneWidget);
    await tester.tap(find.text('1.2 km'));
    expect(seen, 1);

    await show(tester, full: false);
    expect(find.byIcon(CupertinoIcons.chevron_right), findsNothing);
  });

  testWidgets('with large system text the sheet still fits, its last button '
      'above the navigation bar', (WidgetTester tester) async {
    await show(tester, scaler: const _DampedScaler());
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Spin again'));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.text('Spin again')).bottom,
      lessThanOrEqualTo(915 - 48),
    );
  });

  const Place other = Place(
    id: 'ChIJ-other',
    name: 'Nasi Kandar Lama',
    rating: 4.1,
    reviewCount: 900,
    latitude: 0,
    longitude: 0,
    distanceMetres: 700,
    openNow: true,
  );
  const List<(int, int)> lunchToNight = <(int, int)>[(660, 1290)];
  final Place kafe = Place(
    id: 'ChIJ-kafe',
    name: 'Kafe Bertam',
    rating: 4.5,
    reviewCount: 446,
    latitude: 0,
    longitude: 0,
    distanceMetres: 300,
    openNow: true,
    hours: const OpeningHours(<List<(int, int)>>[
      <(int, int)>[],
      lunchToNight,
      lunchToNight,
      lunchToNight,
      lunchToNight,
      lunchToNight,
      lunchToNight,
    ]),
    reviews: <Review>[
      Review(rating: 5, month: DateTime(2026, 8), text: 'Sedap, fast service.'),
      Review(rating: 3, month: DateTime(2025, 11), text: 'Okay only.'),
    ],
  );

  testWidgets('it says whether the place is open, in 24-hour time', (
    WidgetTester tester,
  ) async {
    await show(tester, place: kafe);
    expect(find.text('Open until 21:30'), findsOneWidget);
  });

  testWidgets("a place on the wheel shows today's chance on the hours' row, "
      'at its right end', (WidgetTester tester) async {
    await show(
      tester,
      place: kafe,
      won: false,
      full: false,
      wheel: <Place>[mamak, kafe, other],
    );
    await tester.tap(find.text('Rating'));
    await tester.pumpAndSettle();
    final Rect hours = tester.getRect(find.text('Open until 21:30'));
    final Rect chance = tester.getRect(find.text('1 in 3 today'));
    expect(chance.center.dy, moreOrLessEquals(hours.center.dy, epsilon: 1));
    final Rect figures = tester.getRect(
      find.ancestor(of: find.text('Rating'), matching: find.byType(Row)).last,
    );
    expect(
      tester.getRect(find.bySemanticsLabel(RegExp('1 in 3 today'))).right,
      moreOrLessEquals(figures.right, epsilon: 1),
    );
  });

  testWidgets('a winner shows the chance it won at, though the win has '
      'since halved it', (WidgetTester tester) async {
    await show(
      tester,
      place: kafe,
      full: false,
      wheel: <Place>[mamak, kafe, other],
    );
    final ProviderContainer c = ProviderScope.containerOf(
      tester.element(find.byType(PlaceCardHost)),
    );
    c.read(oddsProvider.notifier).won(kafe.id);
    await tester.tap(find.text('Rating'));
    await tester.pumpAndSettle();
    expect(find.text('Won at 1 in 3'), findsOneWidget);
  });

  testWidgets('a place not on the wheel shows no chance', (
    WidgetTester tester,
  ) async {
    await show(
      tester,
      place: kafe,
      won: false,
      full: false,
      wheel: <Place>[mamak, other],
    );
    await tester.tap(find.text('Rating'));
    await tester.pumpAndSettle();
    expect(find.textContaining(' today'), findsNothing);
    expect(find.text('Open until 21:30'), findsOneWidget);
  });

  testWidgets("tapping the chance opens today's odds on this place", (
    WidgetTester tester,
  ) async {
    await show(
      tester,
      place: kafe,
      won: false,
      full: false,
      wheel: <Place>[mamak, kafe, other],
    );
    await tester.tap(find.text('Rating'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 in 3 today'));
    await tester.pumpAndSettle();
    expect(find.text("Today's odds"), findsOneWidget);
    expect(find.text('1 in 3 each'), findsOneWidget);
  });

  testWidgets('the chance reads like the hours beside it, as plain text '
      'with no fill', (WidgetTester tester) async {
    await show(
      tester,
      place: kafe,
      won: false,
      full: false,
      wheel: <Place>[mamak, kafe, other],
    );
    await tester.tap(find.text('Rating'));
    await tester.pumpAndSettle();
    TextStyle? styleOf(String t) =>
        tester.renderObject<RenderParagraph>(find.text(t)).text.style;
    final TextStyle? hours = styleOf('Open until 21:30');
    final TextStyle? chance = styleOf('1 in 3 today');
    expect(chance?.fontSize, hours?.fontSize);
    expect(chance?.fontWeight, hours?.fontWeight);
    final TextButton tap = tester.widget<TextButton>(
      find.ancestor(
        of: find.text('1 in 3 today'),
        matching: find.byType(TextButton),
      ),
    );
    expect(tap.style?.backgroundColor?.resolve(<WidgetState>{}), isNull);
  });

  testWidgets("a winner's quiet buttons sit at the card's text size, one "
      'line each beside their icons', (WidgetTester tester) async {
    await show(tester, full: false);
    await tester.tap(find.text('Rating'));
    await tester.pumpAndSettle();
    for (final String t in <String>['Google Maps', 'Spin again']) {
      final Finder label = find.descendant(
        of: find.byType(PlaceActions),
        matching: find.text(t),
      );
      final RenderParagraph p = tester.renderObject(label);
      expect(p.text.style?.fontSize, 15, reason: t);
      expect(tester.getSize(label).height, lessThan(15 * 2), reason: t);
    }
  });

  testWidgets('on its day off it says when it opens next', (
    WidgetTester tester,
  ) async {
    // Monday 23/11/2026.
    await show(tester, place: kafe, now: DateTime(2026, 11, 23, 12));
    expect(find.text('Closed, opens tomorrow 11:00'), findsOneWidget);
  });

  testWidgets('reviews follow the buttons, each with its stars and age', (
    WidgetTester tester,
  ) async {
    await show(tester, place: kafe);
    expect(find.text('Sedap, fast service.'), findsOneWidget);
    expect(find.text('3 months ago'), findsOneWidget);
    expect(find.text('A year ago'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('5 out of 5 stars')), findsOneWidget);
    expect(
      tester.getTopLeft(find.widgetWithText(TextButton, 'Google Maps')).dy,
      // The figures card has a Reviews label too; the heading is the last.
      lessThan(tester.getTopLeft(find.text('Reviews').last).dy),
    );
  });

  testWidgets('with more reviews on Google than kept, a link opens the place '
      'there to read them all', (WidgetTester tester) async {
    await show(tester, place: kafe);
    await tester.ensureVisible(
      find.text('Read all 446 reviews on Google Maps'),
    );
    await tester.tap(find.text('Read all 446 reviews on Google Maps'));
    await tester.pump();
    expect(opened.single.queryParameters['query_place_id'], 'ChIJ-kafe');
  });

  testWidgets('the card shows the tidied name, with the name in another '
      'script under it', (WidgetTester tester) async {
    await show(
      tester,
      place: const Place(
        id: 'ChIJ-union',
        name: 'UNION CAFE 友联茶室 • Kepala Batas',
        rating: 4.3,
        reviewCount: 300,
        latitude: 0,
        longitude: 0,
        distanceMetres: 800,
        openNow: true,
      ),
    );
    expect(find.text('Union Cafe'), findsOneWidget);
    expect(find.text('友联茶室'), findsOneWidget);
    expect(find.textContaining('Kepala Batas'), findsNothing);
  });

  testWidgets('a place without hours says they are not known; without '
      'reviews it has no reviews heading', (WidgetTester tester) async {
    await show(tester);
    expect(find.textContaining('Open until'), findsNothing);
    expect(find.text('Hours not known'), findsOneWidget);
    // Only the figures card's label, no reviews heading.
    expect(find.text('Reviews'), findsOneWidget);
  });

  testWidgets('a review cut short says where to read the rest, and the link '
      'opens the place on Google Maps; a short one has no link', (
    WidgetTester tester,
  ) async {
    final String long = List<String>.filled(60, 'Sedap gila, ').join();
    final String capped = 'x' * Review.keptLength;
    await show(
      tester,
      place: Place(
        id: 'ChIJ-long',
        name: 'Kafe Panjang',
        rating: 4.5,
        reviewCount: 3,
        latitude: 0,
        longitude: 0,
        distanceMetres: 300,
        openNow: true,
        reviews: <Review>[
          const Review(rating: 5, text: 'Short and sweet.'),
          Review(rating: 4, text: long),
          // Kept at the list's limit: the end was cut before the app.
          Review(rating: 3, text: capped),
        ],
      ),
    );
    final Finder more = find.text('Read the full review on Google Maps');
    expect(more, findsNWidgets(2));
    await tester.ensureVisible(more.first);
    await tester.tap(more.first);
    await tester.pump();
    expect(opened.single.queryParameters['query_place_id'], 'ChIJ-long');
  });

  testWidgets('Back steps down a height at a time, then closes the card', (
    WidgetTester tester,
  ) async {
    final TabBack back = TabBack();
    int closed = 0;
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: TabBackScope(
              back: back,
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: PlaceCardHost(
                      place: mamak,
                      won: true,
                      onClose: () => closed++,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    double top() => tester.getTopLeft(find.text('Restoran Mamak')).dy;
    final double small = top();
    await tester.tap(find.text('Rating'));
    await tester.pumpAndSettle();
    final double medium = top();
    await tester.tap(find.text('Rating'));
    await tester.pumpAndSettle();
    expect(top(), lessThan(medium));
    expect(medium, lessThan(small));
    expect(back.handle(), isTrue);
    await tester.pumpAndSettle();
    expect(top(), medium);
    expect(back.handle(), isTrue);
    await tester.pumpAndSettle();
    expect(top(), small);
    expect(closed, 0);
    expect(back.handle(), isTrue);
    await tester.pumpAndSettle();
    expect(closed, 1);
  });

  testWidgets('in the full sheet scrolled to the top, pulling the content down '
      'shrinks it back to the card, as a finger does, step by step', (
    WidgetTester tester,
  ) async {
    final String long = List<String>.filled(30, 'Sedap gila.').join(' ');
    await show(
      tester,
      place: Place(
        id: 'ChIJ-busy',
        name: 'Kafe Bertam',
        rating: 4.5,
        reviewCount: 900,
        latitude: 0,
        longitude: 0,
        distanceMetres: 300,
        openNow: true,
        reviews: <Review>[
          const Review(rating: 5, text: 'Sedap, fast service.'),
          for (int i = 0; i < 5; i++) Review(rating: 4, text: long),
        ],
      ),
    );
    final double full = tester.getTopLeft(find.text('Kafe Bertam')).dy;
    // A finger moves a few pixels a frame, not 400 at once.
    final TestGesture g = await tester.startGesture(
      tester.getCenter(find.text('Sedap, fast service.')),
    );
    for (int i = 0; i < 40; i++) {
      await g.moveBy(const Offset(0, 12));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Kafe Bertam')).dy,
      greaterThan(full + 300),
    );
  });

  testWidgets('the card opens small, its hours and buttons hidden and out of '
      'reach; a tap brings them in', (WidgetTester tester) async {
    await show(tester, place: kafe, full: false, onSeeOnMap: () {});
    const List<String> buttons = <String>[
      'Open until 21:30',
      "We're going",
      'Google Maps',
      'Spin again',
    ];
    for (final String t in buttons) {
      expect(find.text(t).hitTestable(), findsNothing, reason: t);
    }
    expect(find.bySemanticsLabel('Spin again'), findsNothing);
    await tester.tap(find.text('Rating'));
    await tester.pumpAndSettle();
    for (final String t in buttons) {
      expect(find.text(t).hitTestable(), findsOneWidget, reason: t);
    }
    // One main button across the card, then the quieter two side by side
    // under it.
    final Rect going = button(tester, "We're going");
    final Rect maps = button(tester, 'Google Maps');
    final Rect again = button(tester, 'Spin again');
    final Rect figures = tester.getRect(
      find.ancestor(of: find.text('Rating'), matching: find.byType(Row)).last,
    );
    expect(going.left, figures.left);
    expect(going.right, figures.right);
    expect(maps.top, greaterThan(going.bottom));
    expect(again.top, maps.top);
    expect(again.left, greaterThan(maps.right));
    expect(
      find.ancestor(
        of: find.text("We're going"),
        matching: find.byType(FilledButton),
      ),
      findsOneWidget,
    );
    expect(
      find.ancestor(
        of: find.text('Spin again'),
        matching: find.byType(TextButton),
      ),
      findsOneWidget,
    );
  });

  testWidgets("a place that did not win has no Spin again, and Google "
      'Maps sits alone under the main button', (WidgetTester tester) async {
    await show(tester, place: kafe, full: false, won: false);
    await tester.tap(find.text('Rating'));
    await tester.pumpAndSettle();
    expect(find.text('Spin again'), findsNothing);
    final Rect maps = button(tester, 'Google Maps');
    final Rect eat = button(tester, "We're eating here");
    expect(maps.center.dx, moreOrLessEquals(eat.center.dx, epsilon: 0.5));
  });

  testWidgets("We're going makes this today's lunch; tapping Going takes it "
      'back', (WidgetTester tester) async {
    await show(tester, place: kafe, full: false, onSeeOnMap: () {});
    await tester.tap(find.text('Rating'));
    await tester.pumpAndSettle();
    final ProviderContainer c = ProviderScope.containerOf(
      tester.element(find.byType(PlaceCardHost)),
    );
    await tester.tap(find.text("We're going"));
    await tester.pumpAndSettle();
    expect(c.read(oddsProvider.notifier).lunchToday, kafe.id);
    expect(find.text('Going'), findsOneWidget);
    // A short label still spans the card.
    final Rect figures = tester.getRect(
      find.ancestor(of: find.text('Rating'), matching: find.byType(Row)).last,
    );
    expect(button(tester, 'Going').left, figures.left);
    expect(button(tester, 'Going').right, figures.right);
    // Nothing to spin again for once you are going; it fades where it
    // stood, so nothing else moves.
    final Rect maps = button(tester, 'Google Maps');
    expect(find.text('Spin again').hitTestable(), findsNothing);
    expect(find.semantics.byLabel('Spin again'), findsNothing);
    expect(
      tester.getSemantics(find.text('Going')),
      isSemantics(isToggled: true, hasToggledState: true, isButton: true),
    );
    await tester.tap(find.text('Going'));
    await tester.pumpAndSettle();
    expect(c.read(oddsProvider.notifier).lunchToday, isNull);
    expect(find.text("We're going"), findsOneWidget);
    expect(find.text('Spin again').hitTestable(), findsOneWidget);
    // Google Maps kept its place in the row throughout.
    expect(button(tester, 'Google Maps').left, maps.left);
    expect(button(tester, 'Google Maps').width, maps.width);
  });

  testWidgets("the first We're going offers a reminder, with the reason, "
      'before the phone asks', (WidgetTester tester) async {
    final MemoryLunchReminder reminder = MemoryLunchReminder();
    await show(tester, place: kafe, full: false, reminder: reminder);
    await tester.tap(find.text('Rating'));
    await tester.pumpAndSettle();
    await tester.tap(find.text("We're going"));
    await tester.pumpAndSettle();
    expect(find.text('Remind you to rate it?'), findsOneWidget);
    expect(reminder.offered, isFalse);
    await tester.tap(find.text('Remind me'));
    await tester.pumpAndSettle();
    expect(reminder.enabled, isTrue);
    expect(reminder.remindingAbout, kafe.id);

    // Taking the lunch back takes the reminder with it, and marking it
    // again does not ask again.
    await tester.tap(find.text('Going'));
    await tester.pumpAndSettle();
    expect(reminder.remindingAbout, isNull);
    await tester.tap(find.text("We're going"));
    await tester.pumpAndSettle();
    expect(find.text('Remind you to rate it?'), findsNothing);
    expect(reminder.remindingAbout, kafe.id);
  });

  testWidgets('Not now sets no reminder and is not asked again', (
    WidgetTester tester,
  ) async {
    final MemoryLunchReminder reminder = MemoryLunchReminder();
    await show(tester, place: kafe, full: false, reminder: reminder);
    await tester.tap(find.text('Rating'));
    await tester.pumpAndSettle();
    await tester.tap(find.text("We're going"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(reminder.offered, isTrue);
    expect(reminder.remindingAbout, isNull);
    expect(find.text('Going'), findsOneWidget);
  });

  testWidgets("any place's card can be today's lunch, moving it from "
      'another place', (WidgetTester tester) async {
    await show(
      tester,
      place: kafe,
      won: false,
      full: false,
      nearby: <Place>[mamak, kafe],
    );
    await tester.tap(find.text('Rating'));
    await tester.pumpAndSettle();
    final ProviderContainer c = ProviderScope.containerOf(
      tester.element(find.byType(PlaceCardHost)),
    );
    expect(find.text('Spin again'), findsNothing);
    c.read(oddsProvider.notifier).eatHere(mamak.id);
    await tester.pumpAndSettle();
    expect(
      find.text("Today's lunch is ${mamak.shownName.title} for now"),
      findsOneWidget,
    );
    await tester.tap(find.text('Eat here instead'));
    await tester.pumpAndSettle();
    expect(c.read(oddsProvider.notifier).lunchToday, kafe.id);
    // The first place is let go, as if never chosen.
    expect(c.read(oddsProvider)[mamak.id]!.visits, isEmpty);
    expect(find.text('Eating here today'), findsOneWidget);
    expect(find.textContaining("Today's lunch is"), findsNothing);
  });

  testWidgets('once lunch was had there, the card asks how it was and keeps '
      'a note', (WidgetTester tester) async {
    await show(tester, place: kafe, full: false);
    await tester.tap(find.text('Rating'));
    await tester.pumpAndSettle();
    expect(find.text('Been here?'), findsNothing);
    final ProviderContainer c = ProviderScope.containerOf(
      tester.element(find.byType(PlaceCardHost)),
    );
    await tester.tap(find.text("We're going"));
    await tester.pumpAndSettle();
    expect(find.text('Been here?'), findsOneWidget);

    await tester.ensureVisible(find.text('Good'));
    await tester.tap(find.text('Good'));
    await tester.pumpAndSettle();
    expect(c.read(oddsProvider)[kafe.id]!.verdict, Verdict.good);
    expect(
      tester.getSemantics(find.text('Good')),
      isSemantics(isToggled: true, hasToggledState: true, isButton: true),
    );
    // Going back on the visit keeps what was said about the food.
    await tester.tap(find.text('Going'));
    await tester.pumpAndSettle();
    expect(find.text('Been here?'), findsOneWidget);

    await tester.ensureVisible(find.text('Add a note'));
    await tester.tap(find.text('Add a note'));
    await tester.pumpAndSettle();
    // The keyboard up: Save stays above it.
    tester.view.viewInsets = FakeViewPadding(
      bottom: 300 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.text('Save')).bottom,
      lessThanOrEqualTo(915 - 300),
    );
    await tester.enterText(find.byType(TextField), 'Ask for less spicy');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(c.read(oddsProvider)[kafe.id]!.note, 'Ask for less spicy');
    expect(find.text('Ask for less spicy'), findsOneWidget);
    expect(find.text('Add a note'), findsNothing);
  });

  double creditShown(WidgetTester tester) => tester
      .widget<Opacity>(
        find
            .ancestor(
              // The credit, after the button of the same name.
              of: find.text('Google Maps').last,
              matching: find.byType(Opacity),
            )
            .first,
      )
      .opacity;

  testWidgets('the Google Maps credit shows only in the full sheet, never at '
      'the medium card\'s foot', (WidgetTester tester) async {
    await show(tester, place: kafe, full: false);
    await tester.tap(find.text('Rating'));
    await tester.pumpAndSettle();
    expect(creditShown(tester), 0);
    await tester.tap(find.text('Rating'));
    await tester.pumpAndSettle();
    expect(creditShown(tester), 1);
  });

  testWidgets('a place with no reviews stops at medium, with no empty sheet '
      'above it', (WidgetTester tester) async {
    const Place fresh = Place(
      id: 'x',
      name: 'Gerai Baru',
      rating: null,
      reviewCount: 0,
      latitude: 0,
      longitude: 0,
      distanceMetres: 80,
      openNow: true,
    );
    await show(tester, place: fresh, full: false);
    await tester.tap(find.text('Rating'));
    await tester.pumpAndSettle();
    final double medium = tester.getTopLeft(find.text('Gerai Baru')).dy;
    await tester.tap(find.text('Rating'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Gerai Baru')).dy, medium);
    await tester.drag(find.text('Rating'), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Gerai Baru')).dy, medium);
  });

  testWidgets('with large system text the medium card fits, every button '
      'whole', (WidgetTester tester) async {
    await show(
      tester,
      place: kafe,
      full: false,
      scaler: const _DampedScaler(),
      onSeeOnMap: () {},
      wheel: <Place>[mamak, kafe],
    );
    await tester.tap(find.text('Rating'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester.getRect(find.text('Spin again')).bottom,
      lessThanOrEqualTo(915 - 48),
    );
    expect(
      tester.getRect(find.text('Spin again')).right,
      lessThanOrEqualTo(412),
    );
  });
}
