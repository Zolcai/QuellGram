import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// Reliable local notification service for Pomodoro & QuellGram alerts.
/// - Works when the app is closed or phone is locked (with automatic exact ->
///   inexact fallback on Android 12+/14+ when exact alarms are restricted).
/// - Displays a silent ongoing status notification while a focus session runs.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const int _timerAlertId = 4100;
  static const int _timerOngoingId = 4101;
  static const String _alertChannelId = 'qg_pomodoro_alerts_v2';
  static const String _ongoingChannelId = 'qg_pomodoro_ongoing_v2';

  bool get _isSupported =>
      !kIsWeb &&
      (Platform.isAndroid ||
          Platform.isIOS ||
          Platform.isMacOS ||
          Platform.isLinux);

  Future<void> init() async {
    if (_initialized || !_isSupported) return;
    try {
      tz.initializeTimeZones();
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwin = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: false,
        requestSoundPermission: true,
      );
      const linux = LinuxInitializationSettings(defaultActionName: 'Open');
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: android,
          iOS: darwin,
          macOS: darwin,
          linux: linux,
        ),
      );
      // Do NOT prompt for notification/exact-alarm permissions on every launch.
      // Permissions are requested at most once via the UI dialog with a
      // "Don't ask me again" checkbox.
      _initialized = true;
    } catch (_) {
      // Silently ignore inside headless/test environments.
    }
  }

  /// Explicitly prompts Android notification & exact-alarm permissions when the
  /// user taps "Allow" inside our one-time permission dialog.
  Future<void> requestAndroidPermissions() async {
    if (!_initialized || kIsWeb || !Platform.isAndroid) return;
    try {
      final androidImpl = _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.requestNotificationsPermission();
      await androidImpl?.requestExactAlarmsPermission();
    } catch (_) {}
  }

  /// Checks whether Android notifications are already granted.
  Future<bool> areNotificationsEnabled() async {
    if (!_initialized || kIsWeb || !Platform.isAndroid) return true;
    try {
      final androidImpl = _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      return await androidImpl?.areNotificationsEnabled() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Shows a silent low-priority ongoing notification while focusing.
  Future<void> showOngoingTimer({
    required String phaseLabel,
    required String tag,
    required DateTime? endTime,
  }) async {
    if (!_initialized || !Platform.isAndroid) return;
    final body = endTime != null
        ? '$tag · ends at ${endTime.hour.toString().padLeft(2, '0')}:${endTime.minute.toString().padLeft(2, '0')}'
        : '$tag · running';
    try {
      await _plugin.show(
        id: _timerOngoingId,
        title: 'QuellGram · $phaseLabel',
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _ongoingChannelId,
            'Active Focus Timer',
            channelDescription: 'Silent status shown while a session is active.',
            importance: Importance.low,
            priority: Priority.low,
            ongoing: true,
            autoCancel: false,
            playSound: false,
            enableVibration: false,
            showWhen: true,
            visibility: NotificationVisibility.public,
          ),
        ),
      );
    } catch (_) {}
  }

  Future<void> cancelOngoingTimer() async {
    if (!_initialized) return;
    try {
      await _plugin.cancel(id: _timerOngoingId);
    } catch (_) {}
  }

  Future<void> scheduleTimerFinished({
    required DateTime endTime,
    required String title,
    required String body,
    bool sound = true,
    bool vibrate = true,
  }) async {
    if (!_initialized) return;
    final scheduled = tz.TZDateTime.from(endTime, tz.local);
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        _alertChannelId,
        'Focus Timer Alerts',
        channelDescription: 'High-priority alerts when a session finishes.',
        importance: Importance.max,
        priority: Priority.high,
        category: AndroidNotificationCategory.alarm,
        visibility: NotificationVisibility.public,
        fullScreenIntent: true,
        playSound: sound,
        enableVibration: vibrate,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentSound: sound,
        interruptionLevel: InterruptionLevel.timeSensitive,
      ),
      macOS: DarwinNotificationDetails(
        presentAlert: true,
        presentSound: sound,
      ),
    );
    try {
      await _plugin.zonedSchedule(
        id: _timerAlertId,
        title: 'QuellGram · $title',
        body: body,
        scheduledDate: scheduled,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } catch (_) {
      // Safe fallback when exact alarm permission is unavailable on Android 12+.
      try {
        await _plugin.zonedSchedule(
          id: _timerAlertId,
          title: 'QuellGram · $title',
          body: body,
          scheduledDate: scheduled,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      } catch (_) {}
    }
  }

  Future<void> showTimerFinishedNow({
    required String title,
    required String body,
    bool sound = true,
    bool vibrate = true,
  }) async {
    if (!_initialized) return;
    await cancelOngoingTimer();
    try {
      await _plugin.show(
        id: _timerAlertId,
        title: 'QuellGram · $title',
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _alertChannelId,
            'Focus Timer Alerts',
            channelDescription: 'High-priority alerts when a session finishes.',
            importance: Importance.max,
            priority: Priority.high,
            category: AndroidNotificationCategory.alarm,
            visibility: NotificationVisibility.public,
            playSound: sound,
            enableVibration: vibrate,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentSound: sound,
            interruptionLevel: InterruptionLevel.timeSensitive,
          ),
          macOS: DarwinNotificationDetails(
            presentAlert: true,
            presentSound: sound,
          ),
        ),
      );
    } catch (_) {}
  }

  Future<void> cancelTimerAlert() async {
    if (!_initialized) return;
    await cancelOngoingTimer();
    try {
      await _plugin.cancel(id: _timerAlertId);
    } catch (_) {}
  }
}
