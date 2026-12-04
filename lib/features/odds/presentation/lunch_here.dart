import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../places/domain/place.dart';
import '../../places/domain/place_name.dart';
import '../domain/lunch_reminder.dart';
import 'odds_providers.dart';

/// How long after lunch is marked the reminder comes.
const Duration reminderAfter = Duration(hours: 2);

/// Lunch today is at [place]. The first time, it offers a reminder to say
/// how it was, with the reason, before the phone asks for permission
/// (docs/decisions.md 028).
Future<void> eatHere(BuildContext context, WidgetRef ref, Place place) async {
  ref.read(oddsProvider.notifier).eatHere(place.id);
  final LunchReminder reminder = ref.read(lunchReminderProvider);
  if (!reminder.offered) {
    final bool? yes = await showCupertinoDialog<bool>(
      context: context,
      builder: (BuildContext context) => CupertinoAlertDialog(
        title: const Text('Remind you to rate it?'),
        content: const Text(
          'Two hours after lunch, Makan Mana can ask how it was, so the '
          'wheel learns what you like. Nothing leaves your phone.',
        ),
        actions: <Widget>[
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Not now'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remind me'),
          ),
        ],
      ),
    );
    if (yes != true) {
      await reminder.decline();
      return;
    }
    await reminder.enable();
  }
  if (!reminder.enabled) return;
  await reminder.remind(
    placeId: place.id,
    placeName: place.shownName.title,
    after: reminderAfter,
  );
}

/// Lunch today is not at [place] after all, so neither is the reminder.
void notEatingHere(WidgetRef ref, Place place) {
  ref.read(oddsProvider.notifier).notEatingHere(place.id);
  ref.read(lunchReminderProvider).cancel();
}
