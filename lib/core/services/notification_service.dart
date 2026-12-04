import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../api/cloud_session_store.dart';
import '../api/fintrack_api_client.dart';
import '../constants/app_constants.dart';

class NotificationService {
  NotificationService({
    CloudSessionStore? session,
    FintrackApiClient? api,
  })  : _session = session ?? CloudSessionStore(),
        _api = api ?? FintrackApiClient();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final CloudSessionStore _session;
  final FintrackApiClient _api;

  bool _initialized = false;
  bool hideAmounts = true;

  Future<void> initialize() async {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation(AppConstants.defaultTimezone));
    }

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    await _plugin.initialize(
      const InitializationSettings(android: android, iOS: ios),
    );
    _initialized = true;
  }

  Future<void> requestPermissions() async {
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  Future<void> schedulePaymentReminder({
    required int id,
    required String title,
    required String body,
    required DateTime when,
    String? payload,
  }) async {
    await initialize();
    final safeBody = hideAmounts ? _stripAmounts(body) : body;
    await _plugin.zonedSchedule(
      id,
      title,
      safeBody,
      tz.TZDateTime.from(when, tz.local),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'fintrack_payments',
          'Payment reminders',
          channelDescription: 'Upcoming bills, loans and transfers',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: payload,
    );
    // Also email the linked client account when cloud is connected.
    await _emailClientCopy(title: title, body: safeBody, when: when);
  }

  Future<void> notifyNow({
    required String title,
    required String body,
  }) async {
    await initialize();
    final safeBody = hideAmounts ? _stripAmounts(body) : body;
    await _plugin.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      safeBody,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'fintrack_alerts',
          'FinTrack alerts',
          channelDescription: 'Important account and payment alerts',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
    await _emailClientCopy(title: title, body: safeBody);
  }

  Future<void> _emailClientCopy({
    required String title,
    required String body,
    DateTime? when,
  }) async {
    try {
      if (!await _session.isConnected) return;
      final token = await _session.token;
      if (token == null || token.isEmpty) return;
      final whenLine = when == null
          ? ''
          : '\nWhen: ${when.toLocal()}';
      await _api.notifyEmail(
        subject: 'FinTrack: $title',
        title: title,
        message: '$body$whenLine',
      );
    } catch (_) {
      // Local notification still works if email fails.
    }
  }

  Future<void> cancel(int id) => _plugin.cancel(id);

  Future<void> cancelAll() => _plugin.cancelAll();

  String _stripAmounts(String input) {
    return input.replaceAll(RegExp(r'[\d,.]+'), '•••');
  }
}
