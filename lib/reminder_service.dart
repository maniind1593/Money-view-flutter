import 'dart:math' as math;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as tz;

/// Schedules local monthly bill reminders on the device. No account or server
/// access is required; the next 12 due dates are refreshed whenever the app
/// starts or the bill list changes.
class ReminderNotificationService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  Future<bool> initialize() async {
    timezone_data.initializeTimeZones();
    try {
      final zoneName = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zoneName));
    } catch (_) {
      // Saudi Arabia is a safe fallback if the platform timezone plugin fails.
      tz.setLocalLocation(tz.getLocation('Asia/Riyadh'));
    }

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(settings);
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final granted = await android?.requestNotificationsPermission();
    return granted ?? true;
  }

  Future<void> syncBills(List<Map<String, Object?>> bills) async {
    final pending = await _plugin.pendingNotificationRequests();
    for (final request in pending) {
      if (request.id >= 1000000 && request.id < 2000000000) {
        await _plugin.cancel(request.id);
      }
    }

    final now = tz.TZDateTime.now(tz.local);
    for (final bill in bills) {
      final billId = bill['id']?.toString() ?? '';
      final name = bill['name']?.toString() ?? 'Bill';
      final amount = (bill['amount'] as num?)?.toDouble() ?? 0;
      final dueDay = (bill['day'] as num?)?.toInt() ?? 1;
      final startDate = DateTime.tryParse(bill['startDate']?.toString() ?? '') ?? DateTime(now.year, now.month, dueDay);
      final firstMonth = DateTime(startDate.year, startDate.month);
      final currentMonth = DateTime(now.year, now.month);
      final hour = ((bill['hour'] as num?)?.toInt() ?? 9).clamp(0, 23);
      final minute = ((bill['minute'] as num?)?.toInt() ?? 0).clamp(0, 59);
      if (billId.isEmpty || amount <= 0) continue;

      for (var offset = 0; offset < 12; offset++) {
        final month = DateTime(currentMonth.year, currentMonth.month + offset, 1);
        final lastDay = DateTime(month.year, month.month + 1, 0).day;
        final day = math.min(dueDay, lastDay);
        if (month.isBefore(firstMonth) ||
            DateTime(month.year, month.month, day)
                .isBefore(DateTime(startDate.year, startDate.month, startDate.day))) {
          continue;
        }
        final scheduled = tz.TZDateTime(
          tz.local,
          month.year,
          month.month,
          day,
          hour,
          minute,
        );
        if (!scheduled.isAfter(now)) continue;

        final notificationId = _notificationId(
          '$billId-${month.year}-${month.month}',
        );
        await _plugin.zonedSchedule(
          notificationId,
          'Bill due today',
          '$name · ₹${amount.toStringAsFixed(0)}',
          scheduled,
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'bill_reminders',
              'Bill reminders',
              channelDescription: 'Monthly reminders for recurring bills',
              importance: Importance.high,
              priority: Priority.high,
              icon: '@mipmap/ic_launcher',
            ),
          ),
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: 'bill:$billId',
        );
      }
    }
  }

  int _notificationId(String value) {
    var hash = 2166136261;
    for (final unit in value.codeUnits) {
      hash = ((hash ^ unit) * 16777619) & 0x7fffffff;
    }
    return 1000000 + (hash % 1000000000);
  }
}
