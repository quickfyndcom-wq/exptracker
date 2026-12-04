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
    bool emailCopy = true,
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
    if (emailCopy) {
      await _emailClientCopy(title: title, body: safeBody, when: when);
    }
  }

  Future<void> notifyNow({
    required String title,
    required String body,
    bool emailCopy = true,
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
    if (emailCopy) {
      await _emailClientCopy(title: title, body: safeBody);
    }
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

  /// Pull cloud upcoming/overdue dues and schedule/show local alerts.
  /// Email copies are already sent by the SaaS cron — we only alert on-device.
  Future<int> syncDueAlertsFromCloud() async {
    if (!await _session.isConnected) return 0;
    await initialize();
    await requestPermissions();

    final data = await _api.notifications(refresh: true);
    final dues = data['dues'];
    final notifications = data['notifications'];
    var count = 0;

    // Local schedule for upcoming dues (email already handled by SaaS).
    if (dues is List) {
      for (final raw in dues) {
        if (raw is! Map) continue;
        final map = Map<String, dynamic>.from(raw);
        final id = (map['id'] as String?) ?? '';
        final name = (map['name'] as String?) ?? 'Payment';
        final status = (map['status'] as String?) ?? 'upcoming';
        final daysUntil = (map['daysUntil'] as num?)?.toInt() ?? 0;
        final dueDate =
            DateTime.tryParse(map['dueDate']?.toString() ?? '')?.toLocal();
        if (status != 'upcoming' || dueDate == null) continue;
        if (!AppConstants.paymentReminderDays.contains(daysUntil) &&
            daysUntil != 0) {
          continue;
        }
        final notifId = id.hashCode & 0x7fffffff;
        final when = DateTime(dueDate.year, dueDate.month, dueDate.day, 9)
            .subtract(Duration(days: daysUntil));
        if (when.isBefore(DateTime.now())) continue;
        await schedulePaymentReminder(
          id: notifId,
          title: daysUntil == 0 ? 'Due today: $name' : 'Upcoming due: $name',
          body: daysUntil == 0
              ? '$name is due today.'
              : '$name is due in $daysUntil day${daysUntil == 1 ? '' : 's'}.',
          when: when,
          payload: 'due:$id',
          emailCopy: false,
        );
        count++;
      }
    }

    // Surface unread cloud alerts (upcoming + overdue) as local notifications.
    if (notifications is List) {
      final unreadIds = <String>[];
      for (final raw in notifications.take(8)) {
        if (raw is! Map) continue;
        final map = Map<String, dynamic>.from(raw);
        if (map['readAt'] != null) continue;
        final id = map['id'] as String?;
        final title = (map['title'] as String?) ?? 'FinTrack alert';
        final body = (map['body'] as String?) ?? '';
        await notifyNow(title: title, body: body, emailCopy: false);
        if (id != null) unreadIds.add(id);
        count++;
      }
      if (unreadIds.isNotEmpty) {
        try {
          await _api.markNotificationsRead(unreadIds);
        } catch (_) {}
      }
    }

    return count;
  }

  String _stripAmounts(String input) {
    return input.replaceAll(RegExp(r'[\d,.]+'), '•••');
  }
}
