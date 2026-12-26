// End-to-end test of the real app on a device/emulator against a real
// Supabase backend (the local stack: `npx supabase start`).
//
//   flutter test integration_test --dart-define-from-file=env/local.json
//
// Never point this at the cloud project: it signs up throw-away accounts
// (local Supabase has email confirmation off; the cloud would send emails).
// Both accounts delete themselves at the end.
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:universe/app/app.dart';
import 'package:universe/app/nav.dart';
import 'package:universe/app/services.dart';
import 'package:universe/core/config/env.dart';
import 'package:universe/core/widgets/dialogs.dart';
import 'package:universe/data/models/models.dart';
import 'package:universe/data/remote/supabase_remote.dart';
import 'package:universe/data/sync/sync_engine.dart';

late Services s;
final _run = Random().nextInt(1 << 30).toRadixString(36);
String _email(String who) => 'it-$who-$_run@example.com';
const _password = 'testpass123';

/// Pumps until [finder] appears (network calls make pumpAndSettle unreliable).
Future<void> waitFor(WidgetTester t, Finder finder, {Duration timeout = const Duration(seconds: 20)}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await t.pump(const Duration(milliseconds: 200));
    if (finder.evaluate().isNotEmpty) return;
  }
  throw TestFailure('Timed out waiting for $finder');
}

/// Taps like a user would: hide the keyboard, scroll the target into view.
Future<void> tapText(WidgetTester t, String text) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await t.pumpAndSettle();
  final f = find.text(text).last;
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> go(WidgetTester t, String page) async {
  s.nav.go(page);
  await t.pumpAndSettle();
}

Future<void> signUp(WidgetTester t, String name, String email) async {
  await waitFor(t, find.text('Welcome to UniVerse'));
  await t.tap(find.text('New to UniVerse? Create an account'));
  await t.pumpAndSettle();
  await t.enterText(find.byType(TextField).at(0), name);
  await t.enterText(find.byKey(const Key('email')), email);
  await t.enterText(find.byKey(const Key('password')), _password);
  await tapText(t, 'Create account');
}

/// The first sync finds no university and lands on "My profile" (legacy
/// upgrade.js init()); "Edit profile" opens "Complete your profile".
Future<void> completeProfile(WidgetTester t) async {
  await waitFor(t, find.text('My profile'));
  await waitFor(t, find.text('Edit profile'));
  await t.tap(find.text('Edit profile'));
  await waitFor(t, find.text('Complete your profile'));
  await t.pumpAndSettle();
  await t.tap(find.text('Select your university'));
  await t.pumpAndSettle();
  await t.tap(find.text('University of Central Punjab — BS Campus').last);
  await t.pumpAndSettle();
  final fields = find.descendant(of: find.byType(Dialog), matching: find.byType(TextField));
  await t.enterText(fields.at(2), 'BSCS');
  await t.enterText(fields.at(3), 'Semester 3');
  await tapText(t, 'Save');
  expect(find.text('Complete your profile'), findsNothing);
}

Future<void> confirm(WidgetTester t) async {
  await waitFor(t, find.text('OK'));
  await t.tap(find.text('OK'));
  await t.pumpAndSettle();
}

Future<void> logout(WidgetTester t) async {
  expect(await s.logout(), isTrue, reason: 'everything synced, so logout is allowed');
  await t.pumpAndSettle();
}

Future<void> deleteAccount() async {
  await s.deleteAccount();
  await s.auth.signOut();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    expect(Env.supabaseUrl, contains('10.0.2.2'), reason: 'integration tests run against local Supabase only');
    s = await Services.create();
    if (s.auth.signedIn) await s.auth.signOut();
  });

  testWidgets('two students: sign up, profile, note with file, sync, campus feed, delete', (t) async {
    final client = Supabase.instance.client;
    final noteBody = utf8.encode('Ohm: V = IR\n');
    pickFile = () async => PickedFile(
      name: 'ohm.txt',
      mime: 'text/plain',
      size: noteBody.length,
      read: () async => Uint8List.fromList(noteBody),
    );

    await t.pumpWidget(UniVerseApp(services: s));

    // ── Student A ──────────────────────────────────────────────
    await signUp(t, 'Ali Test', _email('a'));
    await completeProfile(t);
    await s.sync.sync();
    final profile = await client.from('profiles').select().single();
    expect(profile['name'], 'Ali Test');
    expect(profile['university_id'], 'ucp-bs');
    expect(profile['degree'], 'BSCS');

    await go(t, P.subjects);
    await t.tap(find.text('+ Add subject'));
    await t.pumpAndSettle();
    await t.enterText(find.descendant(of: find.byType(Dialog), matching: find.byType(TextField)).first, 'Electronics');
    await tapText(t, 'Save');
    expect(find.text('Electronics'), findsWidgets);

    await go(t, P.notes);
    await t.tap(find.text('+ Upload notes'));
    await t.pumpAndSettle();
    await t.enterText(find.descendant(of: find.byType(Dialog), matching: find.byType(TextField)).first, 'Circuit laws');
    await tapText(t, 'Choose file');
    expect(find.text('ohm.txt'), findsOneWidget);
    await tapText(t, 'Save');
    await waitFor(t, find.text('Circuit laws'));

    await s.sync.sync();
    expect(await s.store.db.pendingCount(), 0);
    final notes = await client.from('notes').select();
    expect(notes.single['title'], 'Circuit laws');
    final file = await client.from('files').select().single();
    expect(file['name'], 'ohm.txt');
    final stored = await client.storage.from('user-files').download(file['path'] as String);
    expect(utf8.decode(stored), 'Ohm: V = IR\n', reason: 'file reached Supabase Storage intact');

    await go(t, P.shared);
    await tapText(t, 'Publish');
    await confirm(t);
    await waitFor(t, find.text('Shared with your university'));
    final post = await client.from('feed_posts').select().eq('user_id', client.auth.currentUser!.id).single();
    expect(post['author_name'], 'Ali Test');
    expect(post['file_path'], file['path']);

    await logout(t);
    expect(s.store.notes, isEmpty, reason: 'logout wipes local data');

    // ── Student B, same university ─────────────────────────────
    await signUp(t, 'Sara Test', _email('b'));
    await completeProfile(t);
    await s.sync.sync();
    expect(s.store.notes, isEmpty, reason: "B never sees A's private rows");
    await go(t, P.campus);
    await s.feed.load();
    await t.pumpAndSettle();
    expect(find.text('Circuit laws'), findsOneWidget);
    final shared = await client.storage.from('user-files').download(post['file_path'] as String);
    expect(utf8.decode(shared), 'Ohm: V = IR\n', reason: 'same-university student can read the shared file');
    expect(await client.from('notes').select(), isEmpty);

    // Clean up both accounts (B now, A after signing back in).
    await deleteAccount();
    await t.pumpAndSettle();
    await waitFor(t, find.text('Welcome to UniVerse'));
    await s.auth.signIn(_email('a'), _password);
    await t.pump(const Duration(seconds: 1));
    await s.sync.sync();
    expect(s.store.notes.single.title, 'Circuit laws', reason: 'data restored from server on a fresh sign-in');
    await deleteAccount();
    await t.pumpAndSettle();
    expect(find.text('Welcome to UniVerse'), findsOneWidget);
  });

  testWidgets('offline: changes queue on real network errors and sync when back', (t) async {
    final client = Supabase.instance.client;
    await t.pumpWidget(UniVerseApp(services: s));
    await signUp(t, 'Offline Test', _email('c'));
    await completeProfile(t);
    await s.sync.sync();

    // Same local store, but a server that refuses connections (real Android
    // SocketException, not a fake).
    final dead = SupabaseClient(
      'http://10.0.2.2:1',
      Env.supabaseAnonKey,
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    final offline = SyncEngine(s.store, SupabaseRemote(dead, readCached: (_) async => null));

    // Let syncs already scheduled by the profile save run first, then keep the
    // real engine from racing the offline one.
    await t.pump(const Duration(seconds: 2));
    await s.sync.sync();
    final hook = s.store.onLocalChange;
    s.store.onLocalChange = null;
    await s.store.save(T.tasks, {'title': 'Written offline', 'type': 'Assignment', 'done': false});
    await offline.sync();
    expect(offline.status, SyncStatus.offline);
    expect(await s.store.db.pendingCount(), 1, reason: 'change kept for later');
    expect(await client.from('tasks').select(), isEmpty);

    s.store.onLocalChange = hook;
    await s.sync.sync(); // connection "back"
    expect(s.sync.status, SyncStatus.idle);
    expect(await s.store.db.pendingCount(), 0);
    final rows = await client.from('tasks').select();
    expect(rows.single['title'], 'Written offline');

    await deleteAccount();
    await t.pumpAndSettle();
  });
}
