# Infrastructure

The app has no server, no database and no API keys. It depends on three
things outside the code: a places list prepared on the developer's computer,
OpenFreeMap's tile servers, and GitHub Actions for CI.

## Places data

Places are not fetched at runtime. A list is prepared on the developer's
computer by a private tool, saved as `assets/places/places.private.json`, and
bundled into builds made there. Files matching `*.private.*` are ignored by
git, so the list never reaches the repository.

The list covers 15 km round one point and is refreshed about once a month.
Ratings and review counts are refreshed each time; weekly hours and reviews
up to every three months.

Shape of the file:

```json
{
  "places": [
    {
      "id": "Google place id",
      "name": "Name as listed on Google",
      "rating": 4.3,
      "reviews": 812,
      "category": "Malaysian restaurant",
      "lat": 0.0,
      "lon": 0.0,
      "hours": { "mon": "...", "tue": "...", "sun": "..." },
      "topReviews": [{ "rating": 5, "text": "...", "month": "2026-08" }],
      "temporarilyClosed": false
    }
  ]
}
```

`BundledPlacesRepository` parses it on a background isolate with `compute`
and works out each place's distance from the search centre. Names are kept
as Google lists them and tidied only where they are shown (`cleanName` in
`place_name.dart`). Places without hours count as unknown and are left out
by Open now. Reviews carry no reviewer names.

Builds made anywhere else, including CI, have no list and show the "no
places" state. Use the demo source to try the app without it:

| Build flag                                | Source |
|-------------------------------------------|--------|
| none                                      | Bundled list |
| `--dart-define=MAKAN_MANA_DEMO=true`      | 20 made-up places round Dataran Merdeka |
| `--dart-define=MAKAN_MANA_PLACES=demo`    | Same as above |

A live source such as Google Places can replace the list by adding a
`PlacesRepository`; no screen reads the file directly.

## Map tiles

The map loads the Liberty style from
`https://tiles.openfreemap.org/styles/liberty`, with vector tiles and 3D
buildings from the same host. No key or account is needed. OpenFreeMap is run
by one person on donations with no SLA; if it goes, `mapStyleUrl` in
`places_map.dart` points at another vector tile host with a compatible
style.

The map needs the internet; the app adds no offline store of its own.

## External links

Open Google Maps hands a Google Maps URL for the place to the phone through
`url_launcher`. No Google API is called.

## Permissions

| Platform | Declared | Used for |
|----------|----------|----------|
| Android  | `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `INTERNET` | Search centre; map tiles |
| iOS      | `NSLocationWhenInUseUsageDescription` | Search centre |

Location is foreground only, asked for when the person first searches, never
at launch. Refusing it leaves the dropped pin as the way to search.

## Continuous integration

`.github/workflows/ci.yml` runs on every push to `main` and every pull
request. Actions are pinned by commit SHA.

| Job     | Runner         | Steps |
|---------|----------------|-------|
| `check` | ubuntu-latest  | JDK 21, Flutter from `pubspec.yaml`, format check, `flutter analyze`, `flutter test`, debug APK for arm64 |
| `ios`   | macos-latest   | Flutter from `pubspec.yaml`, `flutter build ios --debug --no-codesign` |

Development happens on Windows, so the `ios` job is the only place the iOS app
is compiled. Dependabot keeps the dependencies and actions current.

## Building and installing

Release APK for a phone, from a machine that has the places list:

```bash
flutter build apk --release --target-platform android-arm64
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

| Setting            | Value |
|--------------------|-------|
| Application id     | `my.minned.makanmana` |
| Android SDK levels | Flutter's defaults (`flutter.minSdkVersion`, `flutter.targetSdkVersion`) |
| Java / Kotlin      | Builds with JDK 21, targets Java 17 |
| iOS deployment     | 15.5 |

The app is not on either store. Releases are installed by hand.

## Secrets and private files

There are no secrets in the app or the repository. The private files are
the places list (`*.private.*`, ignored) and the tool that makes it, which
lives outside the tracked tree. Test fixtures and the demo use made-up places
round Dataran Merdeka, never the real search centre.
