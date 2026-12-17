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
  static const _countdownId = 1002;

  /// Channel ids carry a version suffix. Android freezes a channel's sound,
  /// importance and audio-usage the first time it is created and ignores every
  /// later change to those fields, so a channel whose behaviour changed has to
  /// be published under a new id (and the stale one deleted) to take effect on
  /// devices that already ran an older build.
  static const _channelId = 'pomodoro_alarm_v2';
  static const _countdownChannelId = 'pomodoro_countdown_v2';
  static const _legacyChannelIds = <String>[
    'pomodoro_alarm',
    'pomodoro_countdown',
  ];

  /// FLAG_INSISTENT — keeps the notification sound looping until the user
  /// dismisses it, so it behaves like a real alarm.
  static final Int32List _insistent = Int32List.fromList(<int>[4]);

  bool _ready = false;

  /// Android can revoke exact-alarm access independently from notification
  /// permission. Keep the last known result so scheduling the timer does not
  /// need to wait for another platform round trip right when the user locks
  /// their phone.
  bool _canScheduleExactAlarms = true;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Sets up the plugin and its channels. Deliberately does *not* request any
  /// permission: those calls can show a system dialog (or even open a Settings
  /// screen) and only complete once the user answers, which would stall the
  /// splash screen if awaited before `runApp`. See [requestPermissions].
  Future<void> init() async {
    tz.initializeTimeZones();

    const android = AndroidInitializationSettings('ic_stat_alarm');
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(android: android, iOS: darwin),
    );

    // Mark the service usable as soon as the plugin itself is up. Anything
    // below is best-effort: a single failing platform call must not silently
    // disable every notification for the whole session.
    _ready = true;

    final android13 = _android;
    if (android13 == null) return;

    for (final legacy in _legacyChannelIds) {
      try {
        await android13.deleteNotificationChannel(channelId: legacy);
      } catch (error) {
        debugPrint('Could not delete legacy channel $legacy: $error');
      }
    }

    try {
      await android13.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          'Pomodoro Alarm',
          description: 'Plays when a focus session or break ends.',
          importance: Importance.max,
          playSound: true,
          sound: RawResourceAndroidNotificationSound('alarm'),
          enableVibration: true,
          // Route the clip through the alarm stream rather than the
          // notification stream, so it stays audible when the ringer volume is
          // turned down and follows the device's alarm volume instead.
          audioAttributesUsage: AudioAttributesUsage.alarm,
        ),
      );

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
    } catch (error) {
      debugPrint('Could not create notification channels: $error');
    }

    try {
      _canScheduleExactAlarms =
          await android13.canScheduleExactNotifications() ?? true;
    } catch (error) {
      debugPrint('Could not read exact-alarm permission: $error');
    }
  }

  /// Asks for the runtime permissions the alarm needs. Must be called once the
  /// UI is on screen — never from `main` before `runApp`, because each request
  /// blocks until the user answers the system prompt.
  ///
  /// Every step is independent: a denied (or unavailable) permission must not
  /// prevent the remaining ones from being requested.
  Future<void> requestPermissions() async {
    if (!_ready) return;
    final android13 = _android;

    if (android13 != null) {
      try {
        await android13.requestNotificationsPermission();
      } catch (error) {
        debugPrint('Notification permission request failed: $error');
      }

      // With USE_EXACT_ALARM declared this is granted at install time on
      // Android 13+, so the request resolves immediately without sending the
      // user to Settings. It still matters on Android 12, where the user can
      // revoke "Alarms & reminders" by hand.
      try {
        _canScheduleExactAlarms =
            await android13.canScheduleExactNotifications() ?? true;
        if (!_canScheduleExactAlarms) {
          await android13.requestExactAlarmsPermission();
          _canScheduleExactAlarms =
              await android13.canScheduleExactNotifications() ?? false;
        }
      } catch (error) {
        debugPrint('Exact-alarm permission request failed: $error');
      }

      // Android 14+ gates full-screen intents behind their own grant; without
      // it the alarm still posts, it just cannot take over a locked screen.
      try {
        await android13.requestFullScreenIntentPermission();
      } catch (error) {
        debugPrint('Full-screen intent permission request failed: $error');
      }
      return;
    }

    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, sound: true, badge: false);
    } catch (error) {
      debugPrint('iOS notification permission request failed: $error');
    }
  }

  /// Whether the OS will actually surface a notification. Used to warn the user
  /// instead of letting a focus session end in silence.
  Future<bool> areNotificationsEnabled() async {
    if (!_ready) return false;
    try {
      final android13 = _android;
      if (android13 != null) {
        return await android13.areNotificationsEnabled() ?? true;
      }
    } catch (error) {
      debugPrint('Could not read notification permission: $error');
    }
    return true;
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
        audioAttributesUsage: AudioAttributesUsage.alarm,
        additionalFlags: _insistent,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
        interruptionLevel: InterruptionLevel.timeSensitive,
      ),
    );

    final scheduledDate = tz.TZDateTime.from(when, tz.local);

    // Ordered strongest-first. `alarmClock` maps to AlarmManager.setAlarmClock,
    // the only mode Doze and App Standby never defer — which is exactly what a
    // phase-end alarm needs once the screen has been off for a while. The
    // weaker modes are fallbacks for when exact-alarm access is missing.
    final modes = _canScheduleExactAlarms
        ? const [
            AndroidScheduleMode.alarmClock,
            AndroidScheduleMode.exactAllowWhileIdle,
            AndroidScheduleMode.inexactAllowWhileIdle,
          ]
        : const [AndroidScheduleMode.inexactAllowWhileIdle];

    Object? lastError;
    for (final mode in modes) {
      try {
        await _plugin.zonedSchedule(
          id: _alarmId,
          title: title,
          body: body,
          scheduledDate: scheduledDate,
          notificationDetails: details,
          androidScheduleMode: mode,
        );
        return;
      } catch (error) {
        // A user can revoke exact-alarm access while the app is open. Do not
        // lose the end notification in that case: Android can still deliver an
        // inexact alarm while idle, only its timing may be slightly delayed.
        lastError = error;
        if (mode != AndroidScheduleMode.inexactAllowWhileIdle) {
          _canScheduleExactAlarms = false;
        }
      }
    }
    debugPrint('Unable to schedule timer notification: $lastError');
  }

  Future<void> cancel() async {
    if (!_ready) return;
    try {
      await _plugin.cancel(id: _alarmId);
    } catch (error) {
      debugPrint('Unable to cancel timer notification: $error');
    }
  }

  /// Shows (or updates) a persistent, silent notification that displays a
  /// live-ticking countdown to [end] using Android's native chronometer —
  /// the OS renders and updates the remaining time itself, no periodic Dart
  /// code needs to run in the background. iOS has no equivalent primitive for
  /// a self-updating notification, so this is a no-op there (the Live
  /// Activity covers it instead).
  ///
  /// On Android 16+ the notification is promoted to a "Live Update", which
  /// pins the ticking countdown as a chip in the status bar and gives it a
  /// prominent spot on the lock screen. Older versions show it as before.
  Future<void> showCountdown({
    required DateTime end,
    required String title,
    String? body,
  }) async {
    if (!_ready) return;
    if (_android == null) return;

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
        requestPromotedOngoing: true,
      ),
    );

    try {
      await _plugin.show(
        id: _countdownId,
        title: title,
        body: body,
        notificationDetails: details,
      );
    } catch (error) {
      debugPrint('Unable to show countdown notification: $error');
    }
  }

  Future<void> cancelCountdown() async {
    if (!_ready) return;
    try {
      await _plugin.cancel(id: _countdownId);
    } catch (error) {
      debugPrint('Unable to cancel countdown notification: $error');
    }
  }
}

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => NotificationService(),
);
