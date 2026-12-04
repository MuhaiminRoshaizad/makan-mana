import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/clock.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/wedge_colors.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/toast.dart';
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

/// The places on the wheel in three groups: better odds, even odds and
/// lower odds. A place that differs shows its chance and what moved it; the
/// even ones share one chance and fold away after a few.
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

  /// Whether every even place shows, past the first few.
  bool _allEven = false;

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

  /// Forgets what the wheel learned, once the person says so.
  Future<void> _confirmReset(BuildContext context) async {
    final bool? reset = await showCupertinoDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) => CupertinoAlertDialog(
        title: const Text('Reset odds?'),
        content: const Text(
          'Every place goes back to even. The wheel forgets wins, skips, '
          'lunches and ratings, and keeps your favourites and notes.',
        ),
        actions: <Widget>[
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (reset != true || !mounted) return;
    ref.read(oddsProvider.notifier).reset();
    if (context.mounted) showToast(context, 'Odds reset');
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
    final List<_Row> better = ranked
        .where((_Row r) => r.weight > 1 && !_isEven(r.weight))
        .toList();
    final List<_Row> even = ranked
        .where((_Row r) => _isEven(r.weight))
        .toList();
    final List<_Row> lower = ranked
        .where((_Row r) => r.weight < 1 && !_isEven(r.weight))
        .toList();
    // A fold that would hide a single place, or the marked one, stays open.
    final bool fold =
        !_allEven &&
        even.length > _evenShown + 1 &&
        !even.skip(_evenShown).any((_Row r) => r.place.id == widget.focus);
    final List<_Item> items = <_Item>[
      if (better.isNotEmpty) ...<_Item>[
        const _Header('Better odds'),
        for (final _Row r in better) _PlaceItem(r, oneIn(r.weight, total)),
      ],
      if (even.isNotEmpty) ...<_Item>[
        _Header('Even odds', '${oneIn(1, total)} each'),
        for (final _Row r in fold ? even.take(_evenShown) : even)
          _PlaceItem(r, null),
        if (fold) _More(even.length - _evenShown),
      ],
      if (lower.isNotEmpty) ...<_Item>[
        const _Header('Lower odds'),
        for (final _Row r in lower) _PlaceItem(r, oneIn(r.weight, total)),
      ],
      if (ranked.isNotEmpty) const _Reset(),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xxl,
            0,
            AppSpacing.xxl,
            AppSpacing.xs,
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
                'Places you heart or rate Good come up more often. Places '
                'you ate at this week, skipped, won today or rated Not great '
                'come up less, for a while.',
                style: TextStyle(fontSize: 15, color: AppColors.muted),
              ),
            ],
          ),
        ),
        Flexible(
          child: ranked.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.xxl),
                  child: Text(
                    'Nothing on the wheel yet. Pick your filters and the '
                    'odds will show here.',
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
                  itemCount: items.length,
                  itemBuilder: (BuildContext context, int i) =>
                      switch (items[i]) {
                        _Header(:final String label, :final String? trailing) =>
                          _GroupHeader(label: label, trailing: trailing),
                        _PlaceItem(:final _Row row, :final String? chance) =>
                          _OddsRow(
                            key: row.place.id == widget.focus
                                ? _focusRow
                                : null,
                            row: row,
                            chance: chance,
                            marked: row.place.id == widget.focus,
                          ),
                        _More(:final int count) => _MoreButton(
                          count: count,
                          onTap: () => setState(() => _allEven = true),
                        ),
                        _Reset() => Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xl),
                          child: OutlinedButton(
                            onPressed: () => _confirmReset(context),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: AppColors.surface,
                              foregroundColor: _OddsRow._down,
                              side: const BorderSide(color: AppColors.line),
                            ),
                            child: const Text('Reset odds'),
                          ),
                        ),
                      },
                ),
        ),
      ],
    );
  }
}

/// Whether a weight counts as even: a skip two weeks old has all but worn
/// off, and should not set its place apart.
bool _isEven(double w) => (w - 1).abs() < 0.005;

/// How many even places show before the rest fold away.
const int _evenShown = 4;

sealed class _Item {
  const _Item();
}

class _Header extends _Item {
  const _Header(this.label, [this.trailing]);
  final String label;
  final String? trailing;
}

class _PlaceItem extends _Item {
  const _PlaceItem(this.row, this.chance);
  final _Row row;

  /// "1 in N", or null where the group's header already says it.
  final String? chance;
}

class _More extends _Item {
  const _More(this.count);
  final int count;
}

class _Reset extends _Item {
  const _Reset();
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

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.label, this.trailing});

  final String label;
  final String? trailing;

  static const TextStyle _style = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.muted,
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.sm,
      AppSpacing.lg,
      AppSpacing.sm,
      AppSpacing.xs,
    ),
    child: MergeSemantics(
      child: Semantics(
        header: true,
        child: Row(
          children: <Widget>[
            Expanded(child: Text(label, style: _style)),
            if (trailing != null)
              Text(
                trailing!,
                style: _style.copyWith(
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _OddsRow extends StatelessWidget {
  const _OddsRow({
    super.key,
    required this.row,
    required this.chance,
    required this.marked,
  });

  final _Row row;
  final String? chance;
  final bool marked;

  /// Up in the wheel's green, down in its tomato, both 4.5:1 or better on
  /// the sheet.
  static final Color _up = wedgeColors[3].fill;
  static final Color _down = wedgeColors[0].fill;

  @override
  Widget build(BuildContext context) {
    final bool moved = chance != null;
    return MergeSemantics(
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: marked ? AppColors.fill : null,
          borderRadius: BorderRadius.circular(AppRadii.sm),
        ),
        child: Row(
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
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    row.place.shownName.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.3,
                      fontWeight: moved ? FontWeight.w600 : FontWeight.w500,
                      color: AppColors.ink,
                    ),
                  ),
                  if (row.reasons.isNotEmpty) _reasons(),
                ],
              ),
            ),
            if (chance != null) ...<Widget>[
              const SizedBox(width: AppSpacing.md),
              Text(
                chance!,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                  color: AppColors.ink,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// "Favourite, Good" with an arrow before each saying which way it moved
  /// the odds; a screen reader hears the direction in words.
  Widget _reasons() => Semantics(
    label: <String>[
      for (final OddsReason r in row.reasons)
        '${r.label}, ${r.raises ? 'raises' : 'lowers'} the odds',
    ].join('; '),
    excludeSemantics: true,
    child: Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text.rich(
        TextSpan(
          children: <InlineSpan>[
            for (int i = 0; i < row.reasons.length; i++) ...<InlineSpan>[
              if (i > 0) const TextSpan(text: ' · '),
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Icon(
                  row.reasons[i].raises
                      ? CupertinoIcons.arrow_up
                      : CupertinoIcons.arrow_down,
                  size: 12,
                  color: row.reasons[i].raises ? _up : _down,
                ),
              ),
              TextSpan(text: ' ${row.reasons[i].label}'),
            ],
          ],
        ),
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: AppColors.muted,
        ),
      ),
    ),
  );
}

/// Shows the even places hidden past the first few.
class _MoreButton extends StatelessWidget {
  const _MoreButton({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.ink,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      ),
      iconAlignment: IconAlignment.end,
      icon: const Icon(CupertinoIcons.chevron_down, size: 14),
      label: Text(
        'And $count more',
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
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
