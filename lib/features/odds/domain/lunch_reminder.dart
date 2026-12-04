import 'package:flutter/foundation.dart';

/// A reminder, some time after lunch is marked, to say how it was
/// (docs/decisions.md 028). There is only ever one, for today's lunch.
abstract interface class LunchReminder {
  /// Whether the person has been asked if they want reminders, so the
  /// question comes once.
  bool get offered;

  /// Whether reminders are on: they said yes and the phone allowed it.
  bool get enabled;

  /// Asks the phone for permission to notify. Returns whether it was given.
  Future<bool> enable();

  /// They said no to reminders; they are not asked again.
  Future<void> decline();

  /// Reminds about lunch at [placeId] after [after], replacing any reminder
  /// already set.
  Future<void> remind({
    required String placeId,
    required String placeName,
    required Duration after,
  });

  /// Takes back the reminder, if one is set.
  Future<void> cancel();

  /// The place whose reminder was tapped, until [handled] is called.
  ValueListenable<String?> get tapped;

  /// The tap has been answered.
  void handled();
}

/// Remembers what was asked of it and shows nothing. Tests use it, and so
/// does any build without notifications.
class MemoryLunchReminder implements LunchReminder {
  MemoryLunchReminder({this.grant = true});

  /// What the phone answers when asked for permission.
  final bool grant;

  @override
  bool offered = false;

  @override
  bool enabled = false;

  /// The place the reminder is set for, if any.
  String? remindingAbout;

  @override
  Future<bool> enable() async {
    offered = true;
    enabled = grant;
    return grant;
  }

  @override
  Future<void> decline() async => offered = true;

  @override
  Future<void> remind({
    required String placeId,
    required String placeName,
    required Duration after,
  }) async => remindingAbout = placeId;

  @override
  Future<void> cancel() async => remindingAbout = null;

  @override
  final ValueNotifier<String?> tapped = ValueNotifier<String?>(null);

  @override
  void handled() => tapped.value = null;
}
