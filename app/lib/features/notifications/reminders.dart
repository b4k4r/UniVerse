import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/utils/format.dart';
import '../../data/models/models.dart';
import '../../data/store.dart';
import 'feed_alerts.dart';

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
///
/// [bookedToday] holds one-off keys already booked (legacy
/// `notification_sent`): once their time has passed they are not re-booked,
/// so re-planning after a sync never repeats a reminder.
List<PlannedReminder> planReminders(AppStore store, DateTime now, {Set<String> bookedToday = const {}}) {
  final out = <PlannedReminder>[];
  final p = store.profile;
  final horizon = now.add(const Duration(days: 30));
  DateTime at8(String date) => DateTime.parse('${date}T08:00:00');

  void addDay(String key, String? date, String body) {
    if (date == null || date.isEmpty) return;
    var when = at8(date);
    if (date == localDate(now) && when.isBefore(now)) {
      if (bookedToday.contains('$key:$date')) return; // already fired today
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
        settings: const InitializationSettings(android: AndroidInitializationSettings('@drawable/ic_notification')),
        onDidReceiveNotificationResponse: (_) => onOpen?.call(),
      );
      enabled = await store.db.getMeta('phone_alerts') == '1';
      _ready = true;
      final launch = await _plugin!.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        WidgetsBinding.instance.addPostFrameCallback((_) => onOpen?.call());
      }
      await FeedAlerts.init();
      await _syncFeedAlerts();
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
      await FeedAlerts.configure(enabled: false);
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

  /// Campus alerts follow the phone-alerts switch and notification settings.
  Future<void> _syncFeedAlerts() async {
    try {
      final p = store.profile;
      await FeedAlerts.configure(
        enabled: enabled && p.id.isNotEmpty,
        uid: p.id.isEmpty ? null : p.id,
        prefs: {for (final k in notificationPrefLabels.keys) k: p.notify(k)},
      );
    } catch (e) {
      debugPrint('Feed alerts unavailable: $e');
    }
  }

  Future<void> reschedule() async {
    if (!_ready || !enabled) return;
    await _syncFeedAlerts();
    await _plugin!.cancelAllPendingNotifications();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'reminders',
        'Reminders',
        channelDescription: 'Deadlines, events and classes',
        color: Color(0xFF504B81), // UvColors.indigo
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
    final now = DateTime.now();
    final today = localDate(now);
    // One-off keys end with their date ("task:<id>:2026-12-26"); keep today's and later.
    final booked = (jsonDecode(await store.db.getMeta('reminders_booked') ?? '[]') as List)
        .cast<String>()
        .where((k) => k.substring(k.length - 10).compareTo(today) >= 0)
        .toSet();
    final plan = planReminders(store, now, bookedToday: booked);
    booked.addAll([
      for (final r in plan)
        if (!r.weekly) r.key,
    ]);
    await store.db.setMeta('reminders_booked', jsonEncode(booked.toList()));
    for (final r in plan) {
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
    if (!_ready) return;
    await _plugin!.cancelAll();
    try {
      await FeedAlerts.configure(enabled: false);
    } catch (_) {}
  }
}
