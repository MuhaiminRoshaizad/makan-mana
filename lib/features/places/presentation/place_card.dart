import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/nav_cover.dart';
import '../../../core/widgets/tab_back.dart';
import '../../odds/presentation/been_here.dart';
import '../../odds/presentation/favourite_button.dart';
import '../../odds/presentation/place_chance.dart';
import '../domain/place.dart';
import 'place_sheet.dart';
import '../domain/place_name.dart';

/// A place as a card over its tab, at three heights (docs/decisions.md 025):
/// small with the name and three figures, medium with the hours and the
/// buttons too, and the full sheet with the reviews, which widens to the
/// screen's edges and rises to the top as the tab bar slides away under it
/// (022). A pull up or a tap goes up a height and a pull down comes back
/// one; below the small card it goes. A place with nothing more to show
/// stops at medium.
///
/// Put it in a [Stack] filling the tab. A new [place] swaps what the card
/// shows in place; null sends the card away. Back steps down a height, then
/// closes the card.
class PlaceCardHost extends ConsumerStatefulWidget {
  const PlaceCardHost({
    super.key,
    required this.place,
    required this.won,
    required this.onClose,
    this.onSeeOnMap,
    this.onSkip,
    this.onBack,
    this.onGone,
  });

  final Place? place;

  /// A spin's winner, so the card says so.
  final bool won;

  /// The card was closed from inside it: its Close, a pull down or Back.
  final VoidCallback onClose;

  /// Shows the place on the map, from a tap on its distance.
  final VoidCallback? onSeeOnMap;
  final VoidCallback? onSkip;

  /// Back on the card, in place of stepping it down a height at a time.
  final VoidCallback? onBack;

  /// The card has finished leaving.
  final VoidCallback? onGone;

  @override
  ConsumerState<PlaceCardHost> createState() => _PlaceCardHostState();
}

class _PlaceCardHostState extends ConsumerState<PlaceCardHost>
    with TickerProviderStateMixin {
  /// 0 the small card, 1 medium, 2 the full sheet; a spring passes each a
  /// little.
  late final AnimationController _grow = AnimationController.unbounded(
    vsync: this,
  );

  /// 0 gone below the screen, 1 in place.
  late final AnimationController _shown = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
    reverseDuration: AppMotion.medium,
  );

  final ScrollController _scroll = ScrollController();

  /// The small and medium cards' heights, measured from what they show.
  double _small = 200;
  double _medium = 330;

  /// The full sheet's height, set at each layout.
  double _full = 800;
  late Place? _place = widget.place;
  TabBack? _back;
  late final ValueNotifier<double> _cover;

  bool get _still => MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _cover = ref.read(navCoverProvider);
    _grow.addListener(_tellCover);
    _shown.addListener(_tellCover);
  }

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      if (_place != null) _enter();
    }
    final TabBack? back = TabBackScope.maybeOf(context);
    if (back != _back) {
      _back?.release(_onBack);
      _back = back;
      if (_place != null) _back?.claim(_onBack);
    }
  }

  @override
  void didUpdateWidget(PlaceCardHost old) {
    super.didUpdateWidget(old);
    final Place? next = widget.place;
    if (next == null) {
      if (_place != null) _leave();
    } else if (next.id != _place?.id ||
        _shown.status == AnimationStatus.reverse) {
      final bool wasShown = _place != null && _shown.value > 0;
      setState(() => _place = next);
      if (_scroll.hasClients) _scroll.jumpTo(0);
      if (!wasShown || _shown.status == AnimationStatus.reverse) {
        _enter();
      } else {
        // Another place: the card stays and only what it shows changes.
        _settle(0);
      }
    }
  }

  @override
  void dispose() {
    _back?.release(_onBack);
    // The tab bar comes back whatever happens to the card.
    _cover.value = 0;
    _grow.dispose();
    _shown.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// How far the card has turned into the full sheet, 0 to 1.
  double get _sheet => _top == 2 ? (_grow.value - 1).clamp(0.0, 1.0) : 0;

  /// The tallest height: the full sheet, or medium for a place whose
  /// reviews section would be empty.
  int get _top {
    final Place? p = _place;
    return p != null && (p.reviews.isNotEmpty || p.reviewCount > 0) ? 2 : 1;
  }

  /// The card's height at [g] on _grow's scale.
  double _heightAt(double g) => g <= 1 || _top == 1
      ? lerpDouble(_small, _medium, g)!
      : lerpDouble(_medium, _full, g - 1)!;

  /// Pixels for one unit of _grow around [g].
  double _spanAt(double g) => g < 1 || _top == 1
      ? math.max(1, _medium - _small)
      : math.max(1, _full - _medium);

  void _tellCover() {
    _cover.value = _sheet * _shown.value;
  }

  void _enter() {
    _grow.value = 0;
    _back?.claim(_onBack);
    if (_still) {
      _shown.value = 1;
    } else {
      _shown.forward(from: _shown.value);
    }
  }

  Future<void> _leave() async {
    _back?.release(_onBack);
    if (_still) {
      _shown.value = 0;
    } else {
      await _shown.reverse();
    }
    if (!mounted || widget.place != null) return;
    setState(() => _place = null);
    _grow.value = 0;
    widget.onGone?.call();
  }

  void _close() {
    widget.onClose();
    // The parent drops the place, and didUpdateWidget sends the card away;
    // leave now too, in case it keeps the place.
    if (widget.place != null) _leave();
  }

  /// The distance's tap, where the page gives one: the card drops to its
  /// smallest so the place shows above it.
  VoidCallback? get _seeOnMap => switch (widget.onSeeOnMap) {
    final VoidCallback see => () {
      _settle(0);
      see();
    },
    null => null,
  };

  /// A tap on the card: up a height, if there is one.
  void _growStep() {
    if (_grow.value < _top - 0.5) _settle(_grow.value.round() + 1.0);
  }

  bool _onBack() {
    if (_place == null) return false;
    if (widget.onBack case final VoidCallback back) {
      back();
      return true;
    }
    final int at = _grow.value.round();
    if (at > 0) {
      _settle(at - 1.0);
    } else {
      _close();
    }
    return true;
  }

  /// Each card is as tall as what it shows, with the handle above and the
  /// padding below.
  void _measured(Size size, {required bool small}) {
    final double h = size.height + 26 + AppSpacing.lg;
    if ((h - (small ? _small : _medium)).abs() <= 0.5) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => small ? _small = h : _medium = h);
    });
  }

  void _settle(double to, [double velocity = 0]) {
    if (_still) {
      _grow.value = to;
      return;
    }
    _grow
        .animateWith(
          SpringSimulation(AppMotion.spring, _grow.value, to, velocity),
        )
        // The spring stops a hair short; land exactly.
        .then((_) {
          if (mounted) _grow.value = to;
        });
  }

  /// The height the card was at when the finger came down: a quarter of
  /// the way from there is enough to go on to the next.
  int _dragFrom = 0;

  /// A flick this fast, in pixels a second, goes a height whatever the
  /// distance.
  static const double _flick = 700;

  void _dragStart(DragStartDetails d) {
    _grow.stop();
    _dragFrom = _grow.value.round();
  }

  void _drag(DragUpdateDetails d) {
    _grow.stop();
    _grow.value -= d.delta.dy / _spanAt(_grow.value);
  }

  void _release(DragEndDetails d) {
    final double down = d.primaryVelocity ?? 0;
    final double at = _grow.value;
    // Pulled well below the small card, or flicked down from it: it goes.
    if (_heightAt(at) < _small * 0.75 || (at < 0.15 && down > _flick)) {
      _close();
      return;
    }
    final int to = down > _flick
        ? (at - 0.001).ceil() - 1
        : down < -_flick
        ? (at + 0.001).floor() + 1
        : (at - _dragFrom).abs() > 0.75
        ? at.round()
        : at > _dragFrom + 0.25
        ? _dragFrom + 1
        : at < _dragFrom - 0.25
        ? _dragFrom - 1
        : _dragFrom;
    _settle(to.clamp(0, _top).toDouble(), -down / _spanAt(at));
  }

  /// A finger is dragging the full sheet's content. The content stays
  /// scrollable to the end of that drag, even once the sheet has started
  /// to shrink: switching it off mid-drag would cancel the drag.
  bool _contentDrag = false;

  /// A pull down on the full sheet's content, once it is scrolled to the
  /// top, shrinks the sheet; pushed back up in the same drag, the sheet
  /// grows again before the content scrolls.
  bool _onScroll(ScrollNotification n) {
    if (n is ScrollStartNotification && n.dragDetails != null) {
      setState(() => _contentDrag = true);
      _dragFrom = 2;
    } else if (n is OverscrollNotification &&
        n.dragDetails != null &&
        n.overscroll < 0) {
      _grow.stop();
      _grow.value += n.overscroll / _spanAt(_grow.value);
    } else if (n is ScrollUpdateNotification &&
        n.dragDetails != null &&
        _grow.value < 2 &&
        (n.scrollDelta ?? 0) > 0) {
      _grow.value = math.min(
        2,
        _grow.value + n.scrollDelta! / _spanAt(_grow.value),
      );
      _scroll.jumpTo(0);
    } else if (n is ScrollEndNotification && _contentDrag) {
      setState(() => _contentDrag = false);
      if (_grow.value < 1.999) {
        _release(n.dragDetails ?? DragEndDetails(primaryVelocity: 0));
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final Place? place = _place;
    if (place == null) return const SizedBox.shrink();
    final EdgeInsets safe = MediaQuery.paddingOf(context);
    final double gap = AppNavMetrics.clearance(safe.bottom);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        _full = c.maxHeight - safe.top - AppSpacing.sm;
        return AnimatedBuilder(
          animation: Listenable.merge(<Listenable>[_grow, _shown]),
          builder: (BuildContext context, Widget? child) {
            final double g = _grow.value;
            final double k = _sheet;
            final double shown = _shown.value;
            final double rise = _shown.status == AnimationStatus.reverse
                ? Curves.easeIn.transform(1 - shown)
                : 1 - const Cubic(0.3, 1.4, 0.5, 1).transform(shown);
            final double height = math.max(_small * 0.6, _heightAt(g));
            final double side = lerpDouble(AppSpacing.lg, 0, k)!;
            final double bottom = lerpDouble(gap, 0, k)!;
            final double top = lerpDouble(20, AppRadii.sheet, k)!;
            final double foot = lerpDouble(20, 0, k)!;
            return Stack(
              children: <Widget>[
                Positioned.fill(
                  child: IgnorePointer(
                    ignoring: k < 0.05,
                    child: GestureDetector(
                      onTap: () => _settle(1),
                      child: ColoredBox(
                        color: AppColors.ink.withValues(
                          alpha: 0.32 * k * shown,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: side,
                  right: side,
                  bottom: bottom,
                  height: height,
                  child: Transform.translate(
                    offset: Offset(0, rise * (height + bottom + 24)),
                    child: Opacity(
                      opacity: shown.clamp(0.0, 1.0),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(top),
                            bottom: Radius.circular(foot),
                          ),
                          boxShadow: AppShadows.float,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(top),
                            bottom: Radius.circular(foot),
                          ),
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
          child: _content(place, safe.bottom),
        );
      },
    );
  }

  Widget _content(Place place, double systemBottom) {
    return Semantics(
      container: true,
      label: 'Show more about ${place.shownName.title}',
      onTap: _growStep,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _growStep,
        onVerticalDragStart: _dragStart,
        onVerticalDragUpdate: _drag,
        onVerticalDragEnd: _release,
        child: Stack(
          children: <Widget>[
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // The handle says the card can be pulled.
                SizedBox(
                  height: 26,
                  child: Center(
                    child: Container(
                      width: 36,
                      height: 5,
                      decoration: BoxDecoration(
                        color: AppColors.handle,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: NotificationListener<ScrollNotification>(
                    onNotification: _onScroll,
                    child: AnimatedBuilder(
                      animation: _grow,
                      builder: (BuildContext context, Widget? child) =>
                          SingleChildScrollView(
                            controller: _scroll,
                            // Only the full sheet scrolls; the card's drags
                            // move the card.
                            physics: _grow.value >= 1.999 || _contentDrag
                                ? const ClampingScrollPhysics()
                                : const NeverScrollableScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(
                              AppSpacing.lg,
                              0,
                              AppSpacing.lg,
                              AppSpacing.lg + systemBottom,
                            ),
                            child: child,
                          ),
                      child: AnimatedSwitcher(
                        duration: AppMotion.short,
                        layoutBuilder:
                            (Widget? current, List<Widget> previous) => Stack(
                              alignment: Alignment.topCenter,
                              children: <Widget>[...previous, ?current],
                            ),
                        child: Column(
                          key: ValueKey<String>(place.id),
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            _ReportSize(
                              onSize: (Size s) => _measured(s, small: false),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  _ReportSize(
                                    onSize: (Size s) =>
                                        _measured(s, small: true),
                                    child: PlaceSummary(
                                      place: place,
                                      won: widget.won,
                                      compact: true,
                                      onSeeOnMap: _seeOnMap,
                                      // Room for the heart and Close at
                                      // the top right.
                                      nameEndGap: 88,
                                    ),
                                  ),
                                  _Fade(
                                    grow: _grow,
                                    shown: (double g) => g / 0.7,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: <Widget>[
                                        const SizedBox(height: AppSpacing.md),
                                        // The hours at the left, the odds
                                        // at the right; with large text the
                                        // odds wrap below.
                                        Wrap(
                                          alignment: WrapAlignment.spaceBetween,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          spacing: AppSpacing.sm,
                                          runSpacing: AppSpacing.xs,
                                          children: <Widget>[
                                            PlaceHours(place: place),
                                            PlaceChance(
                                              place: place,
                                              won: widget.won,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: AppSpacing.lg),
                                        PlaceActions(
                                          place: place,
                                          won: widget.won,
                                          onSkip: widget.onSkip,
                                        ),
                                        BeenHere(placeId: place.id),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Faded out below the full sheet, so nothing
                            // of it shows at the medium card's foot.
                            _Fade(
                              grow: _grow,
                              shown: (double g) =>
                                  _top == 2 ? (g - 1) / 0.35 : 0,
                              child: PlaceReviews(place: place),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Positioned(
              top: AppSpacing.md,
              right: AppSpacing.xs + 48,
              child: FavouriteButton(placeId: place.id),
            ),
            Positioned(
              top: AppSpacing.md,
              right: AppSpacing.xs,
              child: IconButton(
                onPressed: _close,
                tooltip: 'Close',
                icon: const Icon(CupertinoIcons.xmark, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows [child] as much as [shown] gives for _grow's value, from 0 to 1.
/// Hidden, it takes no taps and screen readers skip it.
class _Fade extends StatelessWidget {
  const _Fade({required this.grow, required this.shown, required this.child});

  final Animation<double> grow;
  final double Function(double g) shown;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: grow,
    builder: (BuildContext context, Widget? child) {
      final double o = shown(grow.value).clamp(0.0, 1.0);
      return Opacity(
        opacity: o,
        child: IgnorePointer(
          ignoring: o == 0,
          child: ExcludeSemantics(excluding: o == 0, child: child),
        ),
      );
    },
    child: child,
  );
}

/// Tells [onSize] its child's size after each layout.
class _ReportSize extends SingleChildRenderObjectWidget {
  const _ReportSize({required this.onSize, required super.child});

  final ValueChanged<Size> onSize;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderReportSize(onSize);

  @override
  void updateRenderObject(BuildContext context, _RenderReportSize render) {
    render.onSize = onSize;
  }
}

class _RenderReportSize extends RenderProxyBox {
  _RenderReportSize(this.onSize);

  ValueChanged<Size> onSize;

  @override
  void performLayout() {
    super.performLayout();
    onSize(size);
  }
}
