import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:universe/app/nav.dart';
import 'package:universe/app/services.dart';
import 'package:universe/app/session_state.dart';
import 'package:universe/app/shell.dart';
import 'package:universe/core/theme/theme.dart';
import 'package:universe/data/auth/auth_service.dart';
import 'package:universe/data/feed/feed_service.dart';
import 'package:universe/data/files/file_service.dart';
import 'package:universe/data/files/upload_rules.dart';
import 'package:universe/data/local/memory_db.dart';
import 'package:universe/data/models/models.dart';
import 'package:universe/data/store.dart';
import 'package:universe/data/sync/sync_engine.dart';
import 'package:universe/features/notifications/reminders.dart';

import 'fakes.dart';

/// Blob store kept in memory.
class MemoryBlobs implements BlobStore {
  final Map<String, Uint8List> blobs = {};
  @override
  Future<void> upload(String path, Uint8List bytes, String mime) async => blobs[path] = bytes;
  @override
  Future<Uint8List> download(String path) async => blobs[path]!;
}

/// Image codec that "encodes" by truncating, so size targets can be tested.
class FakeCodec implements ImageCodec {
  FakeCodec({this.width = 4000, this.height = 3000, this.bytesPerPixelAtQ1 = 0.5});
  final int width, height;
  final double bytesPerPixelAtQ1;
  final calls = <({int w, int h, double q})>[];
  @override
  Future<({int width, int height})> size(Uint8List bytes) async => (width: width, height: height);
  @override
  Future<Uint8List> webp(Uint8List bytes, {required int width, required int height, required double quality}) async {
    calls.add((w: width, h: height, q: quality));
    return Uint8List((width * height * bytesPerPixelAtQ1 * quality).round());
  }
}

/// Builds [Services] with no network: fake remote, memory blobs, signed-out
/// Supabase client (only used by FeedService, which no-ops without a user).
Future<Services> testServices({AuthService Function(GoTrueClient auth)? auth}) async {
  final store = AppStore(MemoryLocalDb());
  await store.load();
  final client = SupabaseClient(
    'http://localhost:1',
    'test-anon-key',
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
  final dir = Directory.systemTemp.createTempSync('uv-test');
  final files = FileService(store: store, blobs: MemoryBlobs(), cacheDir: dir, userId: () => 'me', codec: FakeCodec());
  return Services(
    store: store,
    nav: Nav(),
    auth: (auth ?? AuthService.new)(client.auth),
    files: files,
    feed: FeedService(client, store, dir),
    sync: SyncEngine(store, FakeRemote(), debounce: const Duration(days: 1)),
    reminders: Reminders(store),
    session: SessionState(store),
  );
}

/// Pumps the signed-in shell on a phone-sized screen.
Future<void> pumpShell(WidgetTester tester, Services s) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppScope(
      services: s,
      child: MaterialApp(theme: buildTheme(), home: const Shell()),
    ),
  );
  await tester.pumpAndSettle();
}

/// Realistic sample data (mirrors the legacy seed()).
Future<void> seed(AppStore st) async {
  await st.saveProfile({
    'id': 'me',
    'name': 'Ali',
    'semester': 'Semester 3',
    'university_id': 'ucp-bs',
    'degree': 'BSCS',
  });
  final e = await st.save(T.subjects, {'name': 'Electronics', 'teacher': 'Dr. Khan', 'color': 'lav'});
  final p = await st.save(T.subjects, {'name': 'Programming', 'color': 'blue'});
  final today = DateTime.now();
  String d(int n) => DateTime(today.year, today.month, today.day + n).toIso8601String().substring(0, 10);
  await st.save(T.classes, {
    'subject_id': e['id'],
    'weekday': today.weekday,
    'start_time': '09:00',
    'end_time': '10:00',
    'room': 'E-204',
  });
  await st.save(T.tasks, {
    'title': 'Review circuit diagrams',
    'type': 'Class',
    'subject_id': e['id'],
    'due_date': d(0),
    'done': false,
  });
  await st.save(T.tasks, {
    'title': 'Electronics midterm',
    'type': 'Exam',
    'subject_id': e['id'],
    'due_date': d(9),
    'done': false,
  });
  await st.save(T.tasks, {'title': 'Prep', 'type': 'Preparation', 'due_date': d(2), 'done': true});
  await st.save(T.doubts, {
    'title': 'How does a transistor work?',
    'subject_id': e['id'],
    'answer': '',
    'done': false,
    'asked_on': d(0),
  });
  await st.save(T.marks, {'subject_id': e['id'], 'type': 'Quiz', 'title': 'Quiz 1', 'earned': 17, 'total': 20});
  await st.save(T.notes, {'title': 'Lecture 1', 'subject_id': p['id'], 'details': 'Loops and arrays'});
  await st.save(T.expenses, {'title': 'Lunch', 'category': 'Food & drinks', 'amount': 450, 'spent_on': d(0)});
  await st.save(T.events, {'title': 'Tech fair', 'event_date': d(3), 'location': 'Main hall'});
  await st.save(T.groups, {'title': 'DLD project', 'members': 'Ali, Sara', 'meet_date': d(1)});
  await st.save(T.polls, {
    'title': 'Quiz day?',
    'options_text': 'Monday\nFriday',
    'votes': {'0': 2},
  });
  await st.save(T.lost, {
    'title': 'Calculator',
    'status': 'Lost',
    'location': 'Library',
    'item_date': d(0),
    'contact': '0300',
  });
  await st.save(T.friends, {'name': 'Sara', 'details': 'Lab partner'});
  await st.save(T.bucket, {'title': 'Join a society', 'done': false});
  await st.save(T.memories, {'title': 'Orientation', 'memory_date': d(-30), 'caption': 'First day'});
  await st.save(T.sessions, {'session_date': d(0), 'minutes': 25});
  await st.save(T.suggestions, {'category': 'New feature', 'message': 'Dark mode', 'status': 'Submitted'});
}
