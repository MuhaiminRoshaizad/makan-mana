# Architecture

Makan Mana is a Flutter app for Android and iOS with no backend. Everything it
shows comes from a places list bundled at build time, the phone's location,
and map tiles fetched from OpenFreeMap.

## Stack

| Concern    | Choice |
|------------|--------|
| State      | `flutter_riverpod` 3 |
| Navigation | `go_router` with a `StatefulShellRoute` for the two tabs |
| Map        | `maplibre_gl` with OpenFreeMap's Liberty style |
| Location   | `geolocator` |
| Storage    | `shared_preferences` (`SharedPreferencesWithCache`) for the filters and each place's odds |
| Links      | `url_launcher` to open a place in Google Maps |
| Reminders  | `flutter_local_notifications` for the one local reminder to rate lunch |

## Folder layout

The code is organised by feature. Each feature splits into `domain` (models
and interfaces), `data` (implementations) and `presentation` (widgets and
providers), and has only the layers it needs.

```
lib/
  main.dart                 edge-to-edge system UI, prefs, ProviderScope
  app/                      router, shell, floating tab bar, Back handling
    opening/                the slot-machine opening and the icon drawing
  core/
    format/                 distances, counts and other display formats
    theme/                  tokens (spacing, radii, motion), theme, wedge colours
    widgets/                sheet helper, toast, Spin button, Back guard, status message
  features/
    location/               where the phone is, and why it can't tell
    places/                 the Place model, filters, sources, place card and sheet
    map/                    the Map tab and its MapLibre view
    odds/                   what the app remembers about each place, and its odds
    spin/                   the wheel's physics and the Spin tab
```

## Layers and data flow

Widgets read providers; providers call repositories through interfaces in
`domain`; the implementations in `data` do the I/O. Nothing in `presentation`
talks to a plugin or an asset directly.

| Interface            | Implementations | Chosen by |
|----------------------|-----------------|-----------|
| `PlacesRepository`   | `BundledPlacesRepository`, `DemoPlacesRepository` | `--dart-define=MAKAN_MANA_PLACES` or `MAKAN_MANA_DEMO=true` |
| `LocationRepository` | `GeolocatorLocationRepository` | always |
| `FiltersStore`       | `PrefsFiltersStore`, `MemoryFiltersStore` | `main.dart` overrides with prefs; tests use memory |
| `OddsStore`          | `PrefsOddsStore`, `MemoryOddsStore` | `main.dart` overrides with prefs; tests use memory |
| `LunchReminder`      | `LocalLunchReminder`, `MemoryLunchReminder` | `main.dart` overrides with the local one; tests use memory |

The places a screen shows are worked out by a chain of providers in
`features/places/presentation/places_providers.dart`:

1. `searchAreaProvider` picks the centre: a dropped pin (`pinProvider`) if
   there is one, else the phone (`locationProvider`), else it throws
   `NeedsLocation` with the reason. The radius is always 15 km, the reach of
   the bundled list.
2. `nearbyPlacesProvider` asks the repository for every place in that area,
   nearest first.
3. `wheelPlacesProvider` applies `filtersProvider` to that list. Changing a
   filter refilters in memory without searching again.

`LocationNotifier` holds one reading of the location at a time. It takes one
when the app starts, again each time the app comes back to the front, and
again when You is tapped on the map. A new reading within 100 m of the last
is treated as GPS wander and ignored, so the wheel is not reshuffled. No
reading is trusted once it is 10 minutes old: a return with no new position
keeps the last one only that long, and when no fix arrives within 10 s the
phone's last known position is used only if it is that recent. While the
app stays open the places do not follow the phone.

While a reading is taken over an existing one, `locationCheckingProvider` is
true and the Spin tab shows "Checking where you are" with the wheel faded.
A spin holds new readings (`LocationNotifier.hold`) until its card closes,
so the places never change under a spin. A real move shows a toast.

Both tabs watch `wheelPlacesProvider`, so the wheel and the map always show
the same places in the same order, and a pin takes its wedge's colour.

Other state:

| Provider                | Holds |
|-------------------------|-------|
| `filtersChosenProvider` | Whether the filters were ever chosen; until then the wheel is empty and asks |
| `aloneOnMapProvider`    | The one place the map shows on its own after See on map |
| `backToWheelProvider`   | A card sent from the wheel going back to it, to spin again or not |
| `oddsProvider`          | What the app remembers about each place, which sets its odds |
| `lunchReminderProvider` | The reminder to say how lunch was, and taps on it |
| `mapStartProvider`      | Where a map with no location starts: the middle of the list |
| `clockProvider`         | The time now, fixed in tests, for open and closed |
| `routerProvider`        | The `GoRouter` |

Errors are exceptions caught at the provider boundary and shown as screen
states: `NeedsLocation` (with `CanAsk`, `RefusedForGood`, `LocationOff` or
`PositionUnavailable`), `PlacesUnavailable` when the build has no list, and an
empty result when nothing passes the filters. Each has its own message and
action through `StatusMessage`. Riverpod's automatic retry is off for these
providers so a failure shows at once.

## Routing and the shell

`app/router.dart` builds one `StatefulShellRoute` with two branches, `/spin`
and `/map`. `AppShell` draws the floating capsule bar over both;
`TabBranches` keeps both tabs alive and switches between them with no
animation. Each tab's first page is wrapped in `TabRoot`, which applies the
Back rules: Back on Map goes to Spin, and Back on Spin needs a second press to
close the app.

`HandleEveryBack` keeps Android sending every Back to Flutter, so predictive
back cannot close the app before those rules run. Anything on a tab that wants
Back first, such as an open place card, registers with `TabBack`.

Sheets and pages that must cover the tab bar open on `rootNavigatorKey`.

## Main components

The wheel lives in `features/spin`. `wheel_physics.dart` is a pure Dart model:
constant friction, a peg between every two wedges, and a spring flapper at
the arrow that can push a slow wheel back into the previous wedge. Its
constants scale with the number of places so every size turns about the same.
`spin_wheel.dart` drives it from gestures and the Spin button, and
`wheel_painter.dart` draws only the top of a large circle rising from behind
the tab bar. A spin asks `oddsProvider` for the place to land on, and
`WheelPhysics.speedToLand` finds a throw that gets there. `wheel_readout.dart` shows the place under the arrow above it.

The map lives in `features/map`. `places_map.dart` wraps `MapLibreMap`: it
draws pins as GeoJSON symbols from images made in `pin_images.dart`, the
distance ring, and a Flutter overlay for a pin that is springing up or
settling, which hands back to MapLibre once still. `map_geometry.dart` does
the camera maths (fitting points into the space clear of the bars and the
card). `map_screen.dart` owns the tab: pin dropping, spins on the map, and
the place card.

The place card is shared by both tabs. `place_card.dart` (`PlaceCardHost`)
holds the card over its tab and moves it between three heights with one
unbounded animation controller; `place_sheet.dart` has the content
(`PlaceSummary`, `PlaceHours`, `PlaceActions`, `PlaceReviews`). A place with
no reviews stops at the middle height.

Shared widgets in `core/widgets`:

| Widget / helper      | Role |
|----------------------|------|
| `showAppSheet`       | The only way to open a bottom sheet; draws its own sheet, drag and backdrop |
| `showToast`          | Short messages from the top of the screen, over everything |
| `SpinButton`         | The floating Spin button on both tabs |
| `TabBack`            | Lets a widget on a tab take Back before the tab |
| `NavCover`           | How far a card covers the screen, so the tab bar can slide away |
| `StatusMessage`      | Empty, error and permission states |
| `GlideBackPhysics`   | iOS-style bounce that keeps a flick made while overscrolled |

`test/conventions_test.dart` enforces some of this: sheets only through
`showAppSheet`, icons only from `CupertinoIcons`, and messages only through
the toast.

## Design system

Light mode only, English only, iOS behaviour on both platforms (dimming
presses, side-sliding pages, chevron back). Spacing, radii and motion are
tokens in `core/theme/app_tokens.dart`; the only colour is the seven wedge
colours in `wedge_colors.dart`, with each label in white or ink by WCAG AA
contrast. The font is Plus Jakarta Sans, bundled. Times are 24-hour.

## Testing

Widget and unit tests live under `test/`, mirroring `lib/`. Screens are
tested on a 412 by 915 dp phone with a 48 dp three-button bar and a damped
large-text scaler, since Android 14 and later scale text non-linearly. The
wheel physics is tested with fixed throws and checked for bias with a
chi-square test. `test/app/opening/reels_art_export_test.dart` regenerates the
launcher icons and splash from the drawing with
`--dart-define=UPDATE_ICONS=true`, and otherwise fails when they drift.
