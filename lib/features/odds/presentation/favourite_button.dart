import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import 'odds_providers.dart';

/// The heart on a place's card. One glyph, outlined or filled, with a
/// little pop as it changes.
class FavouriteButton extends ConsumerWidget {
  const FavouriteButton({super.key, required this.placeId});

  final String placeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool on = ref.watch(
      oddsProvider.select((m) => m[placeId]?.favourite ?? false),
    );
    final bool still = MediaQuery.disableAnimationsOf(context);
    // One node: "Favourite, button, on".
    return MergeSemantics(
      child: Semantics(
        toggled: on,
        child: IconButton(
          tooltip: 'Favourite',
          onPressed: () {
            unawaited(HapticFeedback.selectionClick());
            ref.read(oddsProvider.notifier).toggleFavourite(placeId);
          },
          icon: AnimatedSwitcher(
            duration: still ? Duration.zero : AppMotion.medium,
            transitionBuilder: (Widget child, Animation<double> a) =>
                ScaleTransition(
                  scale: Tween<double>(begin: 0.6, end: 1).animate(
                    CurvedAnimation(parent: a, curve: Curves.easeOutBack),
                  ),
                  child: child,
                ),
            child: Icon(
              on ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
              key: ValueKey<bool>(on),
              size: 22,
              color: AppColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}
