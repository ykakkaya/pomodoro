import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// Schedules the end-of-phase alarm as a local notification so it still fires
/// when the app is backgrounded or the screen is locked (the in-app
/// [AlarmService] only rings while the UI is in the foreground).
///
/// A single notification id is reused: scheduling replaces any pending alarm,
/// and the timer cancels it whenever the user pauses/resets/skips.
class NotificationService {
  NotificationService() : _plugin = FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  static const _alarmId = 1001;
  static const _channelId = 'pomodoro_alarm';

  static const _countdownId = 1002;
  static const _countdownChannelId = 'pomodoro_countdown';

  /// FLAG_INSISTENT — keeps the notification sound looping until the user
  /// dismisses it, so it behaves like a real alarm.
  static final Int32List _insistent = Int32List.fromList(<int>[4]);

  bool _ready = false;
  // Android can revoke exact-alarm access independently from notification
  // permission. Keep the last known result so scheduling the timer does not
  // need to wait for another platform round trip right when the user locks
  // their phone.
  bool _canScheduleExactAlarms = true;

  Future<void> init() async {
    tz.initializeTimeZones();

    const android = AndroidInitializationSettings('ic_stat_alarm');
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: false,
      requestSoundPermission: true,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(android: android, iOS: darwin),
    );

    final android13 = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android13 != null) {
      await android13.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          'Pomodoro Alarm',
          description: 'Plays when a focus session or break ends.',
          importance: Importance.max,
          playSound: true,
          sound: RawResourceAndroidNotificationSound('alarm'),
          enableVibration: true,
        ),
      );
      await android13.requestNotificationsPermission();
      await android13.requestExactAlarmsPermission();
      _canScheduleExactAlarms =
          await android13.canScheduleExactNotifications() ?? true;

      // Separate, silent/low-importance channel: shows the live remaining
      // time in the notification tray while the app is backgrounded, without
      // interrupting the user the way the alarm channel does.
      await android13.createNotificationChannel(
        const AndroidNotificationChannel(
          _countdownChannelId,
          'Pomodoro Countdown',
          description:
              'Shows the remaining time while the app is backgrounded.',
          importance: Importance.low,
          playSound: false,
          enableVibration: false,
        ),
      );
    }

    _ready = true;
  }

  /// Schedules the alarm to fire at [when]. Any previously scheduled alarm is
  /// replaced (same id).
  Future<void> schedule({
    required DateTime when,
    required String title,
    required String body,
  }) async {
    if (!_ready) return;
    if (!when.isAfter(DateTime.now())) return;

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        'Pomodoro Alarm',
        channelDescription: 'Plays when a focus session or break ends.',
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.alarm,
        fullScreenIntent: true,
        playSound: true,
        sound: const RawResourceAndroidNotificationSound('alarm'),
        additionalFlags: _insistent,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
        interruptionLevel: InterruptionLevel.timeSensitive,
      ),
    );

    final scheduledDate = tz.TZDateTime.from(when, tz.local);
    final preferredMode = _canScheduleExactAlarms
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    try {
      await _plugin.zonedSchedule(
        id: _alarmId,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: details,
        androidScheduleMode: preferredMode,
      );
    } catch (error) {
      // A user can revoke exact-alarm access while the app is open. Do not
      // lose the end notification in that case: Android can still deliver an
      // inexact alarm while idle, only its timing may be slightly delayed.
      if (preferredMode == AndroidScheduleMode.exactAllowWhileIdle) {
        _canScheduleExactAlarms = false;
        try {
          await _plugin.zonedSchedule(
            id: _alarmId,
            title: title,
            body: body,
            scheduledDate: scheduledDate,
            notificationDetails: details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          );
        } catch (fallbackError) {
          debugPrint('Unable to schedule timer notification: $fallbackError');
        }
      } else {
        debugPrint('Unable to schedule timer notification: $error');
      }
    }
  }

  Future<void> cancel() async {
    if (!_ready) return;
    await _plugin.cancel(id: _alarmId);
  }

  /// Shows (or updates) a persistent, silent notification that displays a
  /// live-ticking countdown to [end] using Android's native chronometer —
  /// the OS renders and updates the remaining time itself, no periodic Dart
  /// code needs to run in the background. iOS has no equivalent primitive for
  /// a self-updating notification, so this is a no-op there.
  Future<void> showCountdown({
    required DateTime end,
    required String title,
  }) async {
    if (!_ready) return;

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        _countdownChannelId,
        'Pomodoro Countdown',
        channelDescription:
            'Shows the remaining time while the app is backgrounded.',
        importance: Importance.low,
        priority: Priority.low,
        ongoing: true,
        autoCancel: false,
        showWhen: true,
        when: end.millisecondsSinceEpoch,
        usesChronometer: true,
        chronometerCountDown: true,
        playSound: false,
        enableVibration: false,
        category: AndroidNotificationCategory.progress,
      ),
    );

    await _plugin.show(
      id: _countdownId,
      title: title,
      body: null,
      notificationDetails: details,
    );
  }

  Future<void> cancelCountdown() async {
    if (!_ready) return;
    await _plugin.cancel(id: _countdownId);
  }
}

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => NotificationService(),
);
