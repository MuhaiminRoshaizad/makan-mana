import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/clock.dart';
import '../../../core/format/formatters.dart';
import '../../../core/theme/app_tokens.dart';
import '../../odds/domain/place_record.dart';
import '../../odds/presentation/lunch_here.dart';
import '../../odds/presentation/odds_providers.dart';
import '../domain/place.dart';
import '../domain/place_name.dart';
import '../domain/review.dart';
import 'hours_text.dart';
import 'maps_link.dart';
import 'places_providers.dart';

/// The ways onward from a place (docs/decisions.md 029): one main button
/// across the card that says where lunch is, a winner's We're going or any
/// other place's We're eating here, and under it the quieter Google Maps,
/// beside Spin again on a winner's card.
class PlaceActions extends ConsumerWidget {
  const PlaceActions({
    super.key,
    required this.place,
    this.won = false,
    this.onSkip,
  });

  final Place place;

  /// A spin's winner, which says We're going and can be spun again.
  final bool won;

  /// Passes over a spin's winner and spins again without it. Null leaves
  /// Spin again out.
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? lunch = ref.watch(
      oddsProvider.select(
        (Map<String, PlaceRecord> m) =>
            lunchTodayIn(m, dayOf(ref.read(clockProvider)())),
      ),
    );
    final bool here = lunch == place.id;
    final VoidCallback? skip = won ? onSkip : null;
    final bool still = MediaQuery.disableAnimationsOf(context);

    final Widget eat = here
        ? OutlinedButton.icon(
            key: const ValueKey<String>('here'),
            onPressed: () => notEatingHere(ref, place),
            icon: const Icon(CupertinoIcons.checkmark_alt, size: 20),
            label: Text(
              won ? 'Going' : 'Eating here today',
              textAlign: TextAlign.center,
            ),
          )
        : FilledButton(
            key: const ValueKey<String>('eat'),
            onPressed: () => eatHere(context, ref, place),
            child: Text(
              won
                  ? "We're going"
                  : lunch == null
                  ? "We're eating here"
                  : 'Eat here instead',
              textAlign: TextAlign.center,
            ),
          );
    final String? elsewhere = lunch == null || here
        ? null
        : ref
              .watch(nearbyPlacesProvider)
              .value
              ?.where((Place p) => p.id == lunch)
              .firstOrNull
              ?.shownName
              .title;
    final Widget maps = TextButton.icon(
      onPressed: () => openInMaps(context, ref, place),
      icon: const Icon(CupertinoIcons.map, size: 17),
      label: const Text(
        'Google Maps',
        textAlign: TextAlign.center,
        style: _quiet,
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // One control, on once lunch here is marked; tapping it then
        // takes the mark back.
        MergeSemantics(
          child: Semantics(
            toggled: here,
            child: AnimatedSwitcher(
              duration: still ? Duration.zero : AppMotion.medium,
              switchInCurve: AppMotion.enter,
              // The default layout loosens the width, so a short label
              // would shrink the button instead of filling its space.
              layoutBuilder: (Widget? current, List<Widget> previous) => Stack(
                fit: StackFit.passthrough,
                children: <Widget>[...previous, ?current],
              ),
              child: eat,
            ),
          ),
        ),
        if (elsewhere != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              "Today's lunch is $elsewhere for now",
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: AppColors.muted),
            ),
          ),
        const SizedBox(height: AppSpacing.xs),
        if (skip == null)
          Center(child: maps)
        else
          // Side by side, sharing a height; with large text a label wraps
          // and both grow.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(child: maps),
                const SizedBox(width: AppSpacing.sm),
                // Once lunch here is marked there is nothing to spin again
                // for; it fades where it stands, so nothing else moves.
                Expanded(
                  child: AnimatedOpacity(
                    opacity: here ? 0 : 1,
                    duration: still ? Duration.zero : AppMotion.short,
                    child: IgnorePointer(
                      ignoring: here,
                      child: ExcludeSemantics(
                        excluding: here,
                        child: TextButton.icon(
                          onPressed: skip,
                          icon: const Icon(
                            CupertinoIcons.arrow_clockwise,
                            size: 17,
                          ),
                          label: const Text(
                            'Spin again',
                            textAlign: TextAlign.center,
                            style: _quiet,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The two buttons under the main one, at the card's text size so they
/// read as quieter than it.
const TextStyle _quiet = TextStyle(fontSize: 15, fontWeight: FontWeight.w600);

/// The underlined style of the links to reviews on Google Maps.
const TextStyle _link = TextStyle(
  fontSize: 15,
  fontWeight: FontWeight.w700,
  decoration: TextDecoration.underline,
);

/// The top of a place's card and sheet: a spin's winner says so, then the
/// name and three figures. [compact] is the card over the map.
class PlaceSummary extends ConsumerWidget {
  const PlaceSummary({
    super.key,
    required this.place,
    required this.won,
    this.compact = false,
    this.nameEndGap = 0,
    this.onSeeOnMap,
  });

  final Place place;
  final bool won;
  final bool compact;

  /// Shows the place on the map, from a tap on its distance; null leaves
  /// the distance a plain figure.
  final VoidCallback? onSeeOnMap;

  /// Room kept clear at the end of the name and the line above it, as for
  /// a Close button in the corner.
  final double nameEndGap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final double? rating = place.rating;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (won) ...<Widget>[
          Padding(
            padding: EdgeInsets.only(right: nameEndGap),
            child: Text(
              'Today you are eating at',
              style: TextStyle(
                fontSize: compact ? 13 : 15,
                fontWeight: FontWeight.w600,
                color: AppColors.muted,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
        Padding(
          padding: EdgeInsets.only(right: nameEndGap),
          child: Semantics(
            header: true,
            child: Text(
              place.shownName.title,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 21 : 28,
                height: 1.2,
                fontWeight: FontWeight.w800,
                letterSpacing: compact ? -0.2 : -0.4,
                color: AppColors.ink,
              ),
            ),
          ),
        ),
        // The name on the sign in another script, such as a kopitiam's
        // Chinese, for those who read it.
        if (place.shownName.other case final String other) ...<Widget>[
          const SizedBox(height: AppSpacing.xs),
          Padding(
            padding: EdgeInsets.only(right: nameEndGap),
            child: Text(
              other,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 14 : 16,
                fontWeight: FontWeight.w600,
                color: AppColors.muted,
              ),
            ),
          ),
        ],
        SizedBox(height: compact ? AppSpacing.md : AppSpacing.lg),
        _Stats(
          cells: <(String, String, bool)>[
            (
              rating == null ? 'None' : rating.toStringAsFixed(1),
              'Rating',
              rating != null,
            ),
            (formatCount(place.reviewCount), 'Reviews', false),
            (formatDistance(place.distanceMetres), 'Away', false),
          ],
          onLast: onSeeOnMap,
          lastHint: 'See on map',
        ),
      ],
    );
  }
}

/// Whether a place is open now and until when, or that nobody knows.
class PlaceHours extends ConsumerWidget {
  const PlaceHours({super.key, required this.place});

  final Place place;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DateTime now = ref.read(clockProvider)();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Icon(CupertinoIcons.clock, size: 17, color: AppColors.muted),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: switch (place.hours) {
            final hours? => Text(
              hoursLine(hours, now),
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
            // Many small kedai list no hours on Google but are open at
            // lunch, so they stay on the wheel with Open now on, and the
            // card warns that they might be closed.
            null => const Text(
              'Hours not known',
              style: TextStyle(fontSize: 15, color: AppColors.muted),
            ),
          },
        ),
      ],
    );
  }
}

/// A place's kept reviews, a link to the rest on Google Maps, and the
/// credit Google asks for.
class PlaceReviews extends ConsumerWidget {
  const PlaceReviews({super.key, required this.place});

  final Place place;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DateTime now = ref.read(clockProvider)();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (place.reviews.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.xxl),
          Semantics(
            header: true,
            child: const Text(
              'Reviews',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
                color: AppColors.ink,
              ),
            ),
          ),
          for (final Review r in place.reviews)
            _ReviewTile(
              review: r,
              now: now,
              onReadMore: () => openInMaps(context, ref, place),
            ),
        ],
        // The list keeps a few reviews; Google Maps has them all, in
        // any order, newest first included.
        if (place.reviewCount > place.reviews.length) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => openInMaps(context, ref, place),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(48, 48),
              ),
              child: Text(
                place.reviewCount == 1
                    ? 'Read the review on Google Maps'
                    : 'Read all ${formatCount(place.reviewCount)} reviews on Google Maps',
                style: _link,
              ),
            ),
          ),
        ],
        // Places from Google must say so; the demo's are made up.
        if (!demoMode) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          const Text(
            'Google Maps',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ],
      ],
    );
  }
}

/// Three figures side by side in a hairline card, each over its label.
/// The last can be tapped, as the distance shows the place on the map.
class _Stats extends StatelessWidget {
  const _Stats({required this.cells, this.onLast, this.lastHint});

  /// Value, label, and whether the value gets a star before it.
  final List<(String, String, bool)> cells;

  /// A tap on the last figure; null leaves it a plain figure.
  final VoidCallback? onLast;

  /// What a tap on the last figure does, for screen readers.
  final String? lastHint;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.line),
      ),
      child: ClipRRect(
        // Inside the hairline, so a press fills the cell up to it.
        borderRadius: BorderRadius.circular(AppRadii.card - 1),
        child: IntrinsicHeight(
          child: Row(
            children: <Widget>[
              for (int i = 0; i < cells.length; i++) ...<Widget>[
                if (i > 0) const VerticalDivider(width: 1),
                Expanded(
                  child: i == cells.length - 1 && onLast != null
                      ? Semantics(
                          button: true,
                          hint: lastHint,
                          child: Material(
                            type: MaterialType.transparency,
                            child: InkWell(
                              onTap: onLast,
                              child: Row(
                                children: <Widget>[
                                  Expanded(child: _cell(cells[i])),
                                  const Padding(
                                    padding: EdgeInsets.only(
                                      right: AppSpacing.sm,
                                    ),
                                    child: Icon(
                                      CupertinoIcons.chevron_right,
                                      size: 16,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      : _cell(cells[i]),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static Widget _cell((String, String, bool) cell) => Padding(
    padding: const EdgeInsets.all(AppSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            if (cell.$3) ...<Widget>[
              const Icon(
                CupertinoIcons.star_fill,
                size: 15,
                color: AppColors.ink,
              ),
              const SizedBox(width: AppSpacing.xs),
            ],
            Flexible(
              child: Text(
                cell.$1,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                  color: AppColors.ink,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          cell.$2,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13, color: AppColors.muted),
        ),
      ],
    ),
  );
}

/// One review: its stars, how long ago, and what it says. A review longer
/// than six lines, or cut short in the places list, ends with a link to
/// read the rest on Google Maps.
class _ReviewTile extends StatelessWidget {
  const _ReviewTile({
    required this.review,
    required this.now,
    required this.onReadMore,
  });

  final Review review;
  final DateTime now;
  final VoidCallback onReadMore;

  static const int _maxLines = 6;
  static const TextStyle _textStyle = TextStyle(
    fontSize: 15,
    height: 1.45,
    color: AppColors.ink,
  );

  bool _overflows(BuildContext context, double width) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: review.text,
        style: DefaultTextStyle.of(context).style.merge(_textStyle),
      ),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: Directionality.of(context),
      maxLines: _maxLines,
    )..layout(maxWidth: width);
    final bool cut = tp.didExceedMaxLines;
    tp.dispose();
    return cut;
  }

  @override
  Widget build(BuildContext context) {
    final DateTime? month = review.month;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Semantics(
                  label: '${review.rating} out of 5 stars',
                  child: ExcludeSemantics(
                    child: Row(
                      children: <Widget>[
                        for (int i = 1; i <= 5; i++)
                          Icon(
                            i <= review.rating
                                ? CupertinoIcons.star_fill
                                : CupertinoIcons.star,
                            size: 14,
                            color: AppColors.ink,
                          ),
                      ],
                    ),
                  ),
                ),
                if (month != null) ...<Widget>[
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      monthsAgo(month, now),
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            LayoutBuilder(
              builder: (BuildContext context, BoxConstraints c) {
                final bool cut =
                    review.mayBeCut || _overflows(context, c.maxWidth);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      review.text,
                      maxLines: _maxLines,
                      overflow: TextOverflow.ellipsis,
                      style: _textStyle,
                    ),
                    if (cut)
                      TextButton(
                        onPressed: onReadMore,
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(48, 44),
                          alignment: Alignment.centerLeft,
                        ),
                        child: Text(
                          'Read the full review on Google Maps',
                          style: _link.copyWith(fontSize: 14),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
