import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/clock.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/wedge_colors.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../places/domain/place.dart';
import '../../places/domain/place_name.dart';
import '../../places/presentation/places_providers.dart';
import '../domain/odds.dart';
import '../domain/odds_reasons.dart';
import '../domain/place_record.dart';
import 'odds_providers.dart';

/// Opens today's odds for every place on the wheel (docs/decisions.md
/// 029). With [focus], the list opens on that place, marked.
Future<void> showOddsSheet(BuildContext context, {String? focus}) =>
    showAppSheet<void>(
      context,
      scrollControlled: true,
      builder: (_) => OddsSheet(focus: focus),
    );

/// The places on the wheel, most likely first: each with its chance, a
/// bar against the likeliest, and what raised or lowered it.
class OddsSheet extends ConsumerStatefulWidget {
  const OddsSheet({super.key, this.focus});

  /// A place's id to open on and mark.
  final String? focus;

  @override
  ConsumerState<OddsSheet> createState() => _OddsSheetState();
}

class _OddsSheetState extends ConsumerState<OddsSheet> {
  final ScrollController _scroll = ScrollController();
  final GlobalKey _focusRow = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.focus != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _toFocus(0));
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// The list builds only the rows on screen, so the marked row may not
  /// exist yet: scroll towards it until it does, then bring it into view.
  void _toFocus(int tries) {
    if (!mounted || !_scroll.hasClients) return;
    final BuildContext? row = _focusRow.currentContext;
    if (row != null) {
      Scrollable.ensureVisible(row, alignment: 0.3);
      return;
    }
    if (tries > 20) return;
    final ScrollPosition p = _scroll.position;
    _scroll.jumpTo(
      (p.pixels + p.viewportDimension).clamp(0.0, p.maxScrollExtent),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _toFocus(tries + 1));
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, PlaceRecord> records = ref.watch(oddsProvider);
    final DateTime now = ref.read(clockProvider)();
    final List<Place> wheel =
        ref.watch(wheelPlacesProvider).value ?? const <Place>[];
    final List<_Row> rows = <_Row>[
      for (int i = 0; i < wheel.length; i++)
        _Row(
          place: wheel[i],
          weight: weightOf(records[wheel[i].id], now),
          colour: wedgeColorFor(i, wheel.length).fill,
          reasons: reasonsFor(records[wheel[i].id], now),
        ),
    ];
    // Most likely first; level places keep their order on the wheel.
    final List<_Row> ranked = <_Row>[...rows]
      ..sort((_Row a, _Row b) => b.weight.compareTo(a.weight));
    final double total = rows.fold(0, (double t, _Row r) => t + r.weight);
    final double most = ranked.isEmpty ? 1 : ranked.first.weight;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xxl,
            0,
            AppSpacing.xxl,
            AppSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Semantics(
                header: true,
                child: const Text(
                  "Today's odds",
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              const Text(
                'A heart or a Good raises a place\'s chance. A lunch there '
                'this week, a skip, a win today or Not great lowers it for '
                'a while. Reset odds is in Filters.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: AppColors.muted,
                ),
              ),
            ],
          ),
        ),
        Flexible(
          child: ranked.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.xxl),
                  child: Text(
                    'No places on the wheel yet. Choose your filters and '
                    'the odds show here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 15, color: AppColors.muted),
                  ),
                )
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    0,
                    AppSpacing.lg,
                    AppSpacing.lg,
                  ),
                  itemCount: ranked.length,
                  itemBuilder: (BuildContext context, int i) {
                    final _Row r = ranked[i];
                    final bool marked = r.place.id == widget.focus;
                    return _OddsRow(
                      key: marked ? _focusRow : null,
                      row: r,
                      total: total,
                      most: most,
                      marked: marked,
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _Row {
  const _Row({
    required this.place,
    required this.weight,
    required this.colour,
    required this.reasons,
  });

  final Place place;
  final double weight;

  /// Its wedge's colour, to find it on the wheel.
  final Color colour;
  final List<OddsReason> reasons;
}

class _OddsRow extends StatelessWidget {
  const _OddsRow({
    super.key,
    required this.row,
    required this.total,
    required this.most,
    required this.marked,
  });

  final _Row row;
  final double total;
  final double most;
  final bool marked;

  /// Up in the wheel's green, down in its tomato, both 4.5:1 or better on
  /// the chip.
  static final Color _up = wedgeColors[3].fill;
  static final Color _down = wedgeColors[0].fill;

  @override
  Widget build(BuildContext context) {
    final String percent = percentOf(row.weight, total);
    final String chance = oneIn(row.weight, total);
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: marked ? AppColors.fill : null,
          borderRadius: BorderRadius.circular(AppRadii.sm),
          border: marked
              ? null
              : const Border(bottom: BorderSide(color: AppColors.line)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                ExcludeSemantics(
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: row.colour,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    row.place.shownName.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  percent,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  chance,
                  style: const TextStyle(
                    fontSize: 13,
                    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Padding(
              padding: const EdgeInsets.only(left: 18),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: SizedBox(
                  height: 6,
                  child: Stack(
                    children: <Widget>[
                      const Positioned.fill(
                        child: ColoredBox(color: AppColors.line),
                      ),
                      FractionallySizedBox(
                        widthFactor: (row.weight / most).clamp(0.0, 1.0),
                        heightFactor: 1,
                        child: const ColoredBox(color: AppColors.ink),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (row.reasons.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Padding(
                padding: const EdgeInsets.only(left: 18),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final OddsReason r in row.reasons) _chip(r),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _chip(OddsReason r) => Semantics(
    label: '${r.label}, ${r.raises ? 'raises' : 'lowers'} the odds',
    excludeSemantics: true,
    child: Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
      decoration: ShapeDecoration(
        color: AppColors.background,
        shape: StadiumBorder(side: const BorderSide(color: AppColors.line)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            r.raises ? CupertinoIcons.arrow_up : CupertinoIcons.arrow_down,
            size: 13,
            color: r.raises ? _up : _down,
          ),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              r.label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The round button at the Spin tab's top right that opens today's odds.
class OddsButton extends StatelessWidget {
  const OddsButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: () => showOddsSheet(context),
    tooltip: "Today's odds",
    style: IconButton.styleFrom(
      backgroundColor: AppColors.surface,
      side: const BorderSide(color: AppColors.line),
      minimumSize: const Size(48, 48),
    ),
    icon: const Icon(CupertinoIcons.chart_bar, size: 20, color: AppColors.ink),
  );
}
