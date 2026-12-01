# Makan Mana

A lunch picker for an office that can never decide where to eat. It fills a
wheel with the places to eat around you, keeps the ones that pass your
filters, and one spin settles it.

There is no account and no server. Places, with their ratings, review counts,
weekly hours and a few reviews, come from a list bundled into the app at
build time. Your location is read only while the app is open and never leaves
the phone.

## Features

| Area     | What it does |
|----------|--------------|
| Spin     | A wheel of the nearest places that pass the filters (5, 10, 20 or all). Throw it with a finger or tap Spin; it slows peg by peg and can roll back off the arrow at the last moment. |
| Filters  | Distance (500 m to 15 km), kind of place, minimum rating, minimum reviews, open now, and how many go on the wheel. Kept between launches. |
| Map      | The same places as pins in their wedge colours, with the distance drawn as a ring. A spin on the map hops across pins and lands on one. |
| Place    | One card for the wheel and the map, at three heights: the name and figures, then hours and buttons, then the reviews. Opens the place in Google Maps. |
| Location | Live position, asked for the first time you search. Without it, you drop a pin on the map instead. |

## Status

In use on Android by its developer. Spin, Filters, Map, the place card and the
opening animation are built. iOS compiles on CI but has not been run on a
device.

## Getting started

Requires Flutter 3.44.6 (pinned in `pubspec.yaml`) and JDK 21 for Android
builds. iOS needs 15.5 or later.

```bash
flutter pub get
flutter run --dart-define=MAKAN_MANA_DEMO=true
```

The demo build fills the wheel with 20 made-up places round Dataran Merdeka.
A normal build reads `assets/places/places.private.json`, which is never
committed; without it the app says it has no places. See
[Infrastructure](docs/infrastructure.md) for where that file comes from.

Before committing:

```bash
dart format lib test
flutter analyze
flutter test
```

## Documentation

| Doc                                         | Covers |
|---------------------------------------------|--------|
| [Architecture](docs/architecture.md)        | Folder layout, layers, state, routing and the main components |
| [Infrastructure](docs/infrastructure.md)    | Places data, map tiles, CI, builds and private files |
| [Decisions](docs/decisions.md)              | Architecture decision records: what was chosen and why |

## Credits

The idea came from [MARUTSU](https://github.com/Ikmal1270), who suggested
putting the places to eat on a wheel and spinning it to decide where to have
lunch. Designed and built by
[Muhaimin Roshaizad](https://github.com/MuhaiminRoshaizad).
