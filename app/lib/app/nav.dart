import 'package:flutter/foundation.dart';

import '../core/utils/format.dart';

/// Page names — identical to the legacy `pages` keys so behaviour maps 1:1.
abstract final class P {
  static const home = 'home';
  static const study = 'study';
  static const planner = 'planner';
  static const campus = 'campus';
  static const more = 'more';
  static const subjects = 'subjects';
  static const timetable = 'timetable';
  static const tasks = 'tasks';
  static const exams = 'exams';
  static const doubts = 'doubts';
  static const notes = 'notes';
  static const marks = 'marks';
  static const timer = 'timer';
  static const calculator = 'calculator';
  static const budget = 'budget';
  static const games = 'games';
  static const bucket = 'bucket';
  static const memories = 'memories';
  static const profile = 'profile';
  static const events = 'events';
  static const groups = 'groups';
  static const polls = 'polls';
  static const lost = 'lost';
  static const friends = 'friends';
  static const shared = 'shared';
  static const notices = 'notices';
  static const suggestions = 'suggestions';
}

/// Bottom navigation entries (`navs` in app.js).
const navItems = [
  (P.home, '⌂', 'Home'),
  (P.study, '▤', 'Study'),
  (P.planner, '▦', 'Planner'),
  (P.campus, '♧', 'Campus'),
  (P.more, '⋯', 'More'),
];

/// Which bottom tab a sub-page highlights (the map inside `go()`).
const _tabFor = {
  P.doubts: P.home,
  P.tasks: P.planner,
  P.timetable: P.planner,
  P.notes: P.study,
  P.marks: P.study,
  P.subjects: P.study,
  P.timer: P.study,
  P.exams: P.planner,
  P.budget: P.more,
  P.calculator: P.more,
  P.games: P.more,
  P.bucket: P.more,
  P.memories: P.more,
  P.profile: P.more,
  P.events: P.campus,
  P.groups: P.campus,
  P.polls: P.campus,
  P.lost: P.campus,
  P.friends: P.campus,
  P.shared: P.campus,
  P.notices: P.home,
  P.suggestions: P.home,
};

/// Where each page's ‹ back button leads (its `subhead(…, back)` target).
const backTarget = {
  P.subjects: P.study,
  P.timetable: P.planner,
  P.tasks: P.planner,
  P.exams: P.planner,
  P.doubts: P.home,
  P.notes: P.study,
  P.marks: P.study,
  P.timer: P.study,
  P.calculator: P.more,
  P.budget: P.more,
  P.games: P.more,
  P.bucket: P.more,
  P.memories: P.more,
  P.profile: P.more,
  P.events: P.campus,
  P.groups: P.campus,
  P.polls: P.campus,
  P.lost: P.campus,
  P.friends: P.campus,
  P.shared: P.campus,
  P.notices: P.home,
  P.suggestions: P.home,
  P.study: P.home,
  P.planner: P.home,
  P.campus: P.home,
  P.more: P.home,
};

/// Current page + the per-screen UI state that app.js kept in globals
/// (`page, tab, day, taskFilter, doubtFilter, noteFilter, markFilter, month,
/// query`, plus upgrade.js `notificationTab`).
class Nav extends ChangeNotifier {
  String page = P.home;
  String tab = P.home;
  String day = nowDay();
  String taskFilter = 'All';
  String doubtFilter = 'Pending';
  String noteFilter = '';
  String markFilter = '';
  String month = today().substring(0, 7);
  String query = '';
  String notificationTab = 'Tasks & preparation';

  /// Hooks run after navigation (feed refresh on notices/campus).
  final List<void Function(String page)> listeners = [];

  void go(String p) {
    page = p;
    query = '';
    tab = navItems.any((n) => n.$1 == p) ? p : (_tabFor[p] ?? tab);
    notifyListeners();
    for (final l in listeners) {
      l(p);
    }
  }

  /// Android back: returns false when already at Home (let the app close).
  bool back() {
    final target = backTarget[page];
    if (target == null) return false;
    go(target);
    return true;
  }

  void set(void Function() change) {
    change();
    notifyListeners();
  }

  // Shortcuts used by tiles (app.js `filterTasks`, `subjectNotes`, `subjectMarks`).
  void filterTasks(String t) {
    taskFilter = t;
    go(P.tasks);
  }

  void subjectNotes(String s) {
    noteFilter = s;
    go(P.notes);
  }

  void subjectMarks(String s) {
    markFilter = s;
    go(P.marks);
  }
}
