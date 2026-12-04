import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../domain/lunch_reminder.dart';

/// The lunch reminder as a local notification, scheduled on the phone with
/// flutter_local_notifications. Nothing goes through a server.
class LocalLunchReminder implements LunchReminder {
  LocalLunchReminder._(this._prefs, this._plugin);

  /// Where the answer to "remind you?" is kept: 'on' or 'off'.
  static const String key = 'reminder.v1';

  /// One reminder at a time, so one id; setting it again replaces it.
  static const int _id = 1;

  static const AndroidNotificationDetails _android = AndroidNotificationDetails(
    'lunch',
    'Lunch reminders',
    channelDescription: 'Asks how lunch was, a while after you go.',
  );

  final SharedPreferencesWithCache _prefs;
  final FlutterLocalNotificationsPlugin _plugin;

  @override
  final ValueNotifier<String?> tapped = ValueNotifier<String?>(null);

  /// Sets the plugin up without asking for anything: permission is asked
  /// only when someone first marks lunch. A tap that opened the app is
  /// picked up here.
  static Future<LocalLunchReminder> open(
    SharedPreferencesWithCache prefs,
  ) async {
    final FlutterLocalNotificationsPlugin plugin =
        FlutterLocalNotificationsPlugin();
    final LocalLunchReminder reminder = LocalLunchReminder._(prefs, plugin);
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_launcher_monochrome'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (NotificationResponse r) =>
          reminder.tapped.value = r.payload,
    );
    final NotificationAppLaunchDetails? launch = await plugin
        .getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      reminder.tapped.value = launch?.notificationResponse?.payload;
    }
    return reminder;
  }

  @override
  bool get offered => _prefs.containsKey(key);

  @override
  bool get enabled => _prefs.getString(key) == 'on';

  @override
  Future<bool> enable() async {
    final bool granted = await _ask() ?? false;
    await _prefs.setString(key, granted ? 'on' : 'off');
    return granted;
  }

  Future<bool?> _ask() {
    if (Platform.isAndroid) {
      return _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission() ??
          Future<bool?>.value(false);
    }
    return _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, sound: true) ??
        Future<bool?>.value(false);
  }

  @override
  Future<void> decline() => _prefs.setString(key, 'off');

  @override
  Future<void> remind({
    required String placeId,
    required String placeName,
    required Duration after,
  }) => _plugin.zonedSchedule(
    id: _id,
    title: 'How was $placeName?',
    body: 'Tap to say Good or Not great.',
    // An instant, not a wall-clock time, so UTC needs no time zone data.
    scheduledDate: tz.TZDateTime.now(tz.UTC).add(after),
    notificationDetails: const NotificationDetails(
      android: _android,
      iOS: DarwinNotificationDetails(),
    ),
    // Loose timing is fine for this, and needs no exact-alarm permission.
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    payload: placeId,
  );

  @override
  Future<void> cancel() => _plugin.cancel(id: _id);

  @override
  void handled() => tapped.value = null;
}
