import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/utils/format.dart';
import '../../data/store.dart';

/// One reminder to schedule on the device.
class PlannedReminder {
  PlannedReminder(this.key, this.when, this.body, {this.weekly = false});
  final String key;
  final DateTime when;
  final String body;

  /// Repeats every week at the same weekday/time (classes).
  final bool weekly;

  /// Stable 31-bit notification id derived from the key.
  int get id => key.codeUnits.fold<int>(17, (h, c) => (h * 31 + c) & 0x7fffffff);
}

/// The reminders the legacy app produced (`scanLocal()` in personal.js and
/// the server's due-today scan), computed ahead of time so Android can fire
/// them while the app is closed:
/// * pending tasks due on a day → 8:00 AM that day ("Due today: …")
/// * events on a day → 8:00 AM ("Event today: …")
/// * classes → weekly, 30 minutes before start ("`subject` starts at …")
/// Respects the Tasks / Events notification preferences. Looks 30 days ahead.
List<PlannedReminder> planReminders(AppStore store, DateTime now) {
  final out = <PlannedReminder>[];
  final p = store.profile;
  final horizon = now.add(const Duration(days: 30));
  DateTime at8(String date) => DateTime.parse('${date}T08:00:00');

  void addDay(String key, String? date, String body) {
    if (date == null || date.isEmpty) return;
    var when = at8(date);
    if (date == localDate(now) && when.isBefore(now)) {
      // Added/opened after 8 AM on the day itself: remind shortly.
      when = now.add(const Duration(minutes: 1));
    }
    if (when.isBefore(now) || when.isAfter(horizon)) return;
    out.add(PlannedReminder('$key:$date', when, body));
  }

  if (p.notify('tasks')) {
    for (final t in store.tasks.where((t) => !t.done)) {
      addDay('task:${t.id}', t.date, 'Due today: ${t.title}');
    }
  }
  if (p.notify('events')) {
    for (final e in store.events) {
      addDay('event:${e.id}', e.date, 'Event today: ${e.title}');
    }
    for (final c in store.classes) {
      final parts = c.start.split(':');
      if (parts.length < 2) continue;
      final start = int.parse(parts[0]) * 60 + int.parse(parts[1]);
      final alert = start - 30;
      // Next occurrence of that weekday/time.
      var day = DateTime(now.year, now.month, now.day);
      var diff = (c.weekday - now.weekday) % 7;
      var when = day.add(Duration(days: diff, minutes: alert < 0 ? 0 : alert));
      if (!when.isAfter(now)) when = when.add(const Duration(days: 7));
      out.add(
        PlannedReminder(
          'class:${c.id}',
          when,
          '${store.subjectName(c.subjectId)} starts at ${fmtTime(c.start)}',
          weekly: true,
        ),
      );
    }
  }
  out.sort((a, b) => a.when.compareTo(b.when));
  // Android allows a limited number of pending alarms per app.
  return out.take(200).toList();
}

/// Schedules [planReminders] with the OS. Phone alerts are opt-in per device
/// ("Enable phone alerts" on the notifications page).
class Reminders extends ChangeNotifier {
  Reminders(this.store);
  final AppStore store;
  FlutterLocalNotificationsPlugin? _plugin;

  bool enabled = false;
  bool _ready = false;
  Timer? _debounce;

  /// Opened from a notification tap.
  VoidCallback? onOpen;

  Future<void> init() async {
    try {
      tzdata.initializeTimeZones();
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
      _plugin ??= FlutterLocalNotificationsPlugin();
      await _plugin!.initialize(
        settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
        onDidReceiveNotificationResponse: (_) => onOpen?.call(),
      );
      enabled = await store.db.getMeta('phone_alerts') == '1';
      _ready = true;
    } catch (e) {
      // Unsupported platform (tests) — reminders stay in-app only.
      debugPrint('Reminders unavailable: $e');
    }
  }

  /// Asks for permission and turns phone alerts on. Returns a message to toast.
  Future<String> toggle() async {
    if (!_ready) return 'Phone alerts are not supported here. In-app reminders remain available.';
    if (enabled) {
      enabled = false;
      await store.db.setMeta('phone_alerts', '0');
      await cancelAll();
      notifyListeners();
      return 'Phone alerts turned off';
    }
    final android = _plugin!.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final granted = await android?.requestNotificationsPermission() ?? true;
    if (!granted) return 'Notifications permission was not granted.';
    enabled = true;
    await store.db.setMeta('phone_alerts', '1');
    await reschedule();
    notifyListeners();
    return 'Phone notifications enabled';
  }

  /// Debounced reschedule after data changes.
  void schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), () => unawaited(reschedule()));
  }

  Future<void> reschedule() async {
    if (!_ready || !enabled) return;
    await _plugin!.cancelAllPendingNotifications();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'reminders',
        'Reminders',
        channelDescription: 'Deadlines, events and classes',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
    for (final r in planReminders(store, DateTime.now())) {
      await _plugin!.zonedSchedule(
        id: r.id,
        scheduledDate: tz.TZDateTime.from(r.when, tz.local),
        notificationDetails: details,
        // Inexact: no special alarm permission needed; may fire a few minutes late.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: 'UniVerse reminder',
        body: r.body,
        matchDateTimeComponents: r.weekly ? DateTimeComponents.dayOfWeekAndTime : null,
      );
    }
  }

  Future<void> cancelAll() async {
    if (_ready) await _plugin!.cancelAll();
  }
}
