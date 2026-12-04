import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/clock.dart';
import '../../../core/theme/app_tokens.dart';
import '../../places/domain/place.dart';
import '../../places/presentation/places_providers.dart';
import '../domain/odds.dart';
import '../domain/odds_reasons.dart';
import '../domain/place_record.dart';
import 'odds_providers.dart';
import 'odds_sheet.dart';

/// A place's chance on the wheel, as "1 in 12 today", and a tap to see
/// all of today's odds (docs/decisions.md 029). A spin's winner shows the
/// chance it won at, since the win has halved it since. A place not on the
/// wheel shows nothing.
class PlaceChance extends ConsumerWidget {
  const PlaceChance({super.key, required this.place, this.won = false});

  final Place place;
  final bool won;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<Place> wheel =
        ref.watch(wheelPlacesProvider).value ?? const <Place>[];
    if (!wheel.any((Place p) => p.id == place.id)) {
      return const SizedBox.shrink();
    }
    final Map<String, PlaceRecord> records = ref.watch(oddsProvider);
    final DateTime now = ref.read(clockProvider)();
    double weight = 0;
    double total = 0;
    for (final Place p in wheel) {
      final double w = weightOf(records[p.id], now);
      total += w;
      if (p.id == place.id) weight = w;
    }
    final bool wonToday =
        won && (records[place.id]?.wins.contains(dayOf(now)) ?? false);
    // Before its latest win the place weighed twice as much, and the
    // total was larger by the half it lost.
    final String text = wonToday
        ? 'Won at ${oneIn(weight * 2, total + weight)}'
        : '${oneIn(weight, total)} today';
    return Semantics(
      button: true,
      label: text,
      hint: "See today's odds",
      excludeSemantics: true,
      child: TextButton(
        onPressed: () => showOddsSheet(context, focus: place.id),
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.ink,
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(CupertinoIcons.chart_bar, size: 17),
            const SizedBox(width: AppSpacing.sm),
            // The size goes on the text: a text style on the button
            // would replace the theme's, font family and all.
            Flexible(
              child: Text(
                text,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            const Icon(
              CupertinoIcons.chevron_right,
              size: 14,
              color: AppColors.muted,
            ),
          ],
        ),
      ),
    );
  }
}
