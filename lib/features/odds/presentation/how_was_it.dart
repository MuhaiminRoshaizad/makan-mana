import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/clock.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/toast.dart';
import '../../places/domain/place.dart';
import '../../places/domain/place_name.dart';
import '../../places/presentation/places_providers.dart';
import '../domain/lunch_reminder.dart';
import '../domain/place_record.dart';
import 'odds_providers.dart';

/// On opening the app, asks once how an earlier lunch was, if nobody said
/// (docs/decisions.md 028), and asks again whenever a lunch reminder is
/// tapped. It waits for the opening to finish and for the places to load,
/// since the question names the place.
class HowWasIt extends ConsumerStatefulWidget {
  const HowWasIt({super.key, required this.child});

  final Widget child;

  /// Long enough for the opening to play out first.
  static const Duration wait = Duration(milliseconds: 2200);

  @override
  ConsumerState<HowWasIt> createState() => _HowWasItState();
}

/// What the question sheet hands back.
enum _Answer { good, notGreat, didNotGo }

class _HowWasItState extends ConsumerState<HowWasIt> {
  Timer? _timer;
  bool _waited = false;

  /// The question on opening has been considered; it comes once.
  bool _openingDone = false;

  /// A sheet is up, so another question waits.
  bool _asking = false;

  /// The place whose reminder was tapped, waiting to be asked about.
  String? _tapped;

  late final LunchReminder _reminder = ref.read(lunchReminderProvider);

  @override
  void initState() {
    super.initState();
    _reminder.tapped.addListener(_onTap);
    _onTap();
    _timer = Timer(HowWasIt.wait, () {
      _waited = true;
      _maybeAsk();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _reminder.tapped.removeListener(_onTap);
    super.dispose();
  }

  void _onTap() {
    final String? id = _reminder.tapped.value;
    if (id == null) return;
    _reminder.handled();
    _tapped = id;
    _maybeAsk();
  }

  Future<void> _maybeAsk() async {
    if (_asking || !_waited || !mounted) return;
    final List<Place>? nearby = ref.read(nearbyPlacesProvider).value;
    if (nearby == null) return;
    final OddsNotifier odds = ref.read(oddsProvider.notifier);
    final String? id;
    if (_tapped != null) {
      id = _tapped;
      _tapped = null;
    } else if (!_openingDone) {
      _openingDone = true;
      id = odds.unasked;
    } else {
      return;
    }
    if (id == null) return;
    final List<DateTime> visits =
        ref.read(oddsProvider)[id]?.visits ?? const <DateTime>[];
    final Place? place = nearby.where((Place p) => p.id == id).firstOrNull;
    // A place no longer in the list cannot be named, and a lunch taken back
    // has nothing to ask about.
    if (place == null || visits.isEmpty) return;
    final DateTime day = visits.last;
    odds.asked(id);
    final String name = place.shownName.title;
    _asking = true;
    final _Answer? answer = await showAppSheet<_Answer>(
      context,
      builder: (_) => _Question(
        name: name,
        when: _when(day, dayOf(ref.read(clockProvider)())),
      ),
    );
    _asking = false;
    if (!mounted) return;
    switch (answer) {
      case _Answer.good:
        odds.rate(id, Verdict.good);
      case _Answer.notGreat:
        odds.rate(id, Verdict.notGreat);
      case _Answer.didNotGo:
        odds.didNotGo(id);
      case null:
        break;
    }
    if (answer == _Answer.good || answer == _Answer.notGreat) {
      showToast(context, "Saved to $name's card");
    }
    // A reminder tapped while this sheet was up.
    _maybeAsk();
  }

  /// "Today", "Yesterday", or the date for anything older.
  static String _when(DateTime day, DateTime today) {
    if (daysBetween(day, today) == 0) return 'Today';
    if (daysBetween(day, today) == 1) return 'Yesterday';
    String two(int n) => n.toString().padLeft(2, '0');
    return 'On ${two(day.day)}/${two(day.month)}/${day.year}';
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<List<Place>>>(
      nearbyPlacesProvider,
      (_, _) => _maybeAsk(),
    );
    return widget.child;
  }
}

class _Question extends StatelessWidget {
  const _Question({required this.name, required this.when});

  final String name;
  final String when;

  @override
  Widget build(BuildContext context) {
    void answer(_Answer a) {
      HapticFeedback.selectionClick();
      Navigator.of(context).pop(a);
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        0,
        AppSpacing.xl,
        AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            when,
            style: const TextStyle(fontSize: 14, color: AppColors.muted),
          ),
          const SizedBox(height: AppSpacing.xs),
          Semantics(
            header: true,
            child: Text(
              'How was $name?',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
                color: AppColors.ink,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => answer(_Answer.good),
                    icon: const Icon(CupertinoIcons.hand_thumbsup, size: 20),
                    label: const Text('Good', textAlign: TextAlign.center),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => answer(_Answer.notGreat),
                    icon: const Icon(CupertinoIcons.hand_thumbsdown, size: 20),
                    label: const Text('Not great', textAlign: TextAlign.center),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextButton(
            onPressed: () => answer(_Answer.didNotGo),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.muted,
              minimumSize: const Size(48, 48),
            ),
            child: const Text("We didn't go"),
          ),
        ],
      ),
    );
  }
}
