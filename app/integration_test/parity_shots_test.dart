// Screenshots every page with the legacy demo data (legacy app.js seed()),
// for side-by-side comparison with tools/parity/legacy_shots.mjs output.
//
//   SHOTS_DIR=/some/dir flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/parity_shots_test.dart \
//     --dart-define-from-file=env/local.json -d emulator-5554
//
// Local Supabase only: signs up a throw-away account and deletes it after.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:universe/app/app.dart';
import 'package:universe/app/services.dart';
import 'package:universe/core/config/env.dart';
import 'package:universe/core/utils/format.dart';
import 'package:universe/data/models/models.dart';

const pages = [
  'home',
  'study',
  'planner',
  'campus',
  'more',
  'subjects',
  'timetable',
  'tasks',
  'exams',
  'doubts',
  'notes',
  'marks',
  'timer',
  'calculator',
  'budget',
  'games',
  'bucket',
  'memories',
  'profile',
  'events',
  'groups',
  'polls',
  'lost',
  'friends',
  'shared',
  'notices',
  'suggestions',
];

/// legacy app.js `seed()`.
Future<void> legacySeed(Services s) async {
  final st = s.store;
  await st.saveProfile({
    'name': 'Student',
    'semester': 'Semester 1',
    'university_id': 'ucp-bs',
    'degree': 'BSCS',
    'prefs': {...st.profile.prefs, 'default_budget': 15000},
  });
  final e = await st.save(T.subjects, {'name': 'Electronics', 'teacher': '', 'color': 'lav'});
  final p = await st.save(T.subjects, {'name': 'Programming', 'teacher': '', 'color': 'blue'});
  final c = await st.save(T.subjects, {'name': 'Calculus', 'teacher': '', 'color': 'sage'});
  final day = DateTime.now().weekday;
  await st.save(T.classes, {
    'subject_id': e['id'],
    'weekday': day,
    'start_time': '09:00',
    'end_time': '10:00',
    'room': 'E-204',
  });
  await st.save(T.classes, {
    'subject_id': p['id'],
    'weekday': day,
    'start_time': '11:00',
    'end_time': '12:00',
    'room': 'C-101',
  });
  await st.save(T.tasks, {
    'type': 'Class',
    'title': 'Review circuit diagrams',
    'subject_id': e['id'],
    'due_date': offsetDate(1),
    'done': false,
  });
  await st.save(T.tasks, {
    'type': 'Assignment',
    'title': 'Programming practice',
    'subject_id': p['id'],
    'due_date': offsetDate(3),
    'done': false,
  });
  await st.save(T.tasks, {
    'type': 'Quiz',
    'title': 'Prepare for calculus quiz',
    'subject_id': c['id'],
    'due_date': offsetDate(2),
    'done': false,
  });
  await st.save(T.tasks, {
    'type': 'Exam',
    'title': 'Electronics midterm',
    'subject_id': e['id'],
    'due_date': offsetDate(9),
    'done': false,
  });
  await st.save(T.doubts, {
    'title': 'How does a transistor work?',
    'subject_id': e['id'],
    'answer': '',
    'done': false,
    'asked_on': today(),
  });
  await st.save(T.marks, {'subject_id': e['id'], 'type': 'Quiz', 'title': 'Quiz 1', 'earned': 17, 'total': 20});
  await st.save(T.marks, {
    'subject_id': e['id'],
    'type': 'Assignment',
    'title': 'Assignment 1',
    'earned': 18,
    'total': 20,
  });
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('parity screenshots', (t) async {
    expect(Env.supabaseUrl, contains('10.0.2.2'), reason: 'local Supabase only');
    final s = await Services.create();
    if (s.auth.signedIn) await s.auth.signOut();
    await s.auth.signUp('Student', 'parity-${Random().nextInt(1 << 30)}@example.com', 'testpass123');
    await t.pumpWidget(UniVerseApp(services: s));
    await t.pump(const Duration(seconds: 2));
    await s.sync.sync();
    await legacySeed(s);
    await s.sync.sync();
    await binding.convertFlutterSurfaceToImage();
    for (final p in pages) {
      s.nav.go(p);
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 120)); // page transition + images
      }
      await binding.takeScreenshot(p);
    }
    await s.deleteAccount();
    await s.auth.signOut();
  });
}
