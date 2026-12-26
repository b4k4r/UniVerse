import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workmanager/workmanager.dart';

import '../../core/config/env.dart';

/// Campus-feed alerts while the app is closed, without Firebase.
///
/// Android WorkManager wakes a background isolate about every 15 minutes (the
/// OS may stretch this under Doze/battery saver). It asks Supabase for posts at
/// the student's university created since the last check and shows them as
/// local notifications, exactly like the legacy server push (`sendCampus` in
/// legacy/backend/server.mjs): own posts skipped, notification settings honoured.
///
/// Session safety: the background isolate may refresh the access token. It
/// writes the new session to the same storage supabase_flutter uses, and the
/// main isolate adopts it on resume before refreshing again
/// ([AuthService.adoptStoredSession]), so a rotated refresh token is never reused.
abstract final class FeedAlerts {
  static const task = 'universe.feedAlerts';
  static const _enabled = 'uv.bg.enabled';
  static const _uid = 'uv.bg.uid';
  static const _prefs = 'uv.bg.prefs';
  static const _since = 'uv.bg.since';
  static const heartbeatKey = 'uv.bg.heartbeat';

  /// Skip background checks while the app is in the foreground (it loads the
  /// feed itself and owns token refresh).
  static const foregroundWindow = Duration(minutes: 3);

  static String get sessionKey => 'sb-${Uri.parse(Env.supabaseUrl).host.split('.').first}-auth-token';

  /// Registers the dispatcher. Call once at startup.
  static Future<void> init() => Workmanager().initialize(feedAlertsDispatcher);

  /// Turns background checks on/off and mirrors what the isolate needs.
  static Future<void> configure({required bool enabled, String? uid, Map<String, bool> prefs = const {}}) async {
    final sp = await SharedPreferences.getInstance();
    if (!enabled || uid == null) {
      await sp.setBool(_enabled, false);
      await Workmanager().cancelByUniqueName(task);
      return;
    }
    final wasOn = (sp.getBool(_enabled) ?? false) && sp.getString(_uid) == uid;
    await sp.setBool(_enabled, true);
    await sp.setString(_uid, uid);
    await sp.setString(_prefs, jsonEncode(prefs));
    // Only posts after alerts were turned on; never a backlog.
    if (!wasOn) await sp.setString(_since, DateTime.now().toUtc().toIso8601String());
    await Workmanager().registerPeriodicTask(
      task,
      task,
      frequency: const Duration(minutes: 15),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  }

  /// Called every minute while the app is visible, and with 0 on pause.
  static Future<void> heartbeat({bool visible = true}) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setInt(heartbeatKey, visible ? DateTime.now().millisecondsSinceEpoch : 0);
  }
}

/// One notification to show.
typedef FeedAlert = ({int id, String title, String body});

const _prefFor = {'notes': 'notes', 'lost': 'lost', 'events': 'events', 'classes': 'timetable'};
const _titleFor = {
  'notes': 'New notes',
  'lost': 'Lost & found',
  'events': 'Campus event',
  'classes': 'Timetable update',
};

/// Pure: which posts become notifications (legacy `sendCampus`).
List<FeedAlert> planFeedAlerts(
  List<Map<String, dynamic>> posts, {
  required String uid,
  Map<String, bool> prefs = const {},
}) {
  final out = <FeedAlert>[];
  for (final p in posts) {
    final kind = p['kind'] as String? ?? '';
    final pref = _prefFor[kind];
    if (pref == null || p['user_id'] == uid || prefs[pref] == false) continue;
    out.add((
      id: (p['id'] as String).hashCode & 0x7fffffff,
      title: 'UniVerse · ${_titleFor[kind]}',
      body: (p['title'] as String? ?? '').trim(),
    ));
  }
  return out;
}

@pragma('vm:entry-point')
void feedAlertsDispatcher() {
  Workmanager().executeTask((task, _) async {
    try {
      final shown = await runFeedCheck();
      debugPrint('UniVerse feed check: $shown alert(s)');
    } catch (e) {
      debugPrint('UniVerse feed check failed: $e');
    }
    return true; // never retry-storm; the next period checks again
  });
}

/// One background check. Returns how many notifications were shown.
Future<int> runFeedCheck() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!Env.configured) return 0;
  final sp = await SharedPreferences.getInstance();
  if (!(sp.getBool(FeedAlerts._enabled) ?? false)) return 0;
  final lastBeat = DateTime.fromMillisecondsSinceEpoch(sp.getInt(FeedAlerts.heartbeatKey) ?? 0);
  if (DateTime.now().difference(lastBeat) < FeedAlerts.foregroundWindow) return 0;
  final uid = sp.getString(FeedAlerts._uid);
  final stored = sp.getString(FeedAlerts.sessionKey);
  if (uid == null || stored == null) return 0;

  final client = SupabaseClient(
    Env.supabaseUrl,
    Env.supabaseAnonKey,
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
  try {
    await client.auth.recoverSession(stored); // refreshes only if the access token expired
    final session = client.auth.currentSession;
    if (session == null || session.user.id != uid) return 0;
    if (session.refreshToken != (jsonDecode(stored) as Map)['refresh_token']) {
      await sp.setString(FeedAlerts.sessionKey, jsonEncode(session.toJson()));
    }

    final since = sp.getString(FeedAlerts._since) ?? DateTime.now().toUtc().toIso8601String();
    final rows = await client
        .from('feed_posts')
        .select('id, kind, title, user_id, created_at')
        .gt('created_at', since)
        .neq('user_id', uid)
        .isFilter('deleted_at', null)
        .eq('hidden', false)
        .order('created_at')
        .limit(20);
    if (rows.isEmpty) return 0;
    await sp.setString(FeedAlerts._since, rows.last['created_at'] as String);

    final prefs = (jsonDecode(sp.getString(FeedAlerts._prefs) ?? '{}') as Map).cast<String, bool>();
    final alerts = planFeedAlerts(rows, uid: uid, prefs: prefs);
    if (alerts.isEmpty) return 0;
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('@drawable/ic_notification')),
    );
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'campus',
        'Campus updates',
        channelDescription: 'New notes, events and lost & found at your university',
        color: Color(0xFF504B81), // UvColors.indigo
      ),
    );
    for (final a in alerts.reversed.take(5)) {
      await plugin.show(id: a.id, title: a.title, body: a.body, notificationDetails: details);
    }
    return alerts.length.clamp(0, 5);
  } finally {
    client.dispose();
  }
}
