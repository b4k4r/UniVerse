import 'package:flutter_test/flutter_test.dart';
import 'package:universe/features/notifications/feed_alerts.dart';

void main() {
  final posts = [
    {'id': 'a', 'kind': 'notes', 'title': 'Circuit laws ', 'user_id': 'other'},
    {'id': 'b', 'kind': 'lost', 'title': 'Calculator', 'user_id': 'other'},
    {'id': 'c', 'kind': 'events', 'title': 'Tech fair', 'user_id': 'me'},
    {'id': 'd', 'kind': 'classes', 'title': 'Electronics moved', 'user_id': 'other'},
    {'id': 'e', 'kind': 'unknown', 'title': 'x', 'user_id': 'other'},
  ];

  test('legacy titles, own posts and unknown kinds skipped', () {
    final a = planFeedAlerts(posts, uid: 'me');
    expect(a.map((x) => x.title), ['UniVerse · New notes', 'UniVerse · Lost & found', 'UniVerse · Timetable update']);
    expect(a.first.body, 'Circuit laws');
    expect(a.map((x) => x.id).toSet().length, 3, reason: 'one notification per post');
  });

  test('notification settings are honoured (classes → timetable)', () {
    final a = planFeedAlerts(posts, uid: 'me', prefs: {'notes': false, 'timetable': false, 'lost': true});
    expect(a.map((x) => x.body), ['Calculator']);
  });
}
