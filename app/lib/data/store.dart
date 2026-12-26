import 'package:flutter/foundation.dart';

import '../core/utils/format.dart';
import 'local/local_db.dart';
import 'models/models.dart';

/// In-memory view of the student's data, persisted to [LocalDb].
///
/// Mirrors the legacy `data` object + `save()/render()` loop: screens read
/// from the store synchronously and rebuild when it notifies. Every write is
/// stored locally first (works offline) and flagged for sync.
class AppStore extends ChangeNotifier {
  AppStore(this._db);
  final LocalDb _db;

  final Map<String, Map<String, Rec>> _tables = {};

  /// Called after every local write (sync scheduling, reminder refresh).
  VoidCallback? onLocalChange;

  LocalDb get db => _db;

  Future<void> load() async {
    _tables.clear();
    for (final r in await _db.loadAll()) {
      (_tables[r.table] ??= {})[r.id] = r.data;
    }
    notifyListeners();
  }

  /// Live (not soft-deleted) rows of [table], in insertion order.
  List<Rec> rows(String table) =>
      (_tables[table]?.values ?? const <Rec>[]).where((r) => r['deleted_at'] == null).toList();

  Rec? row(String table, String? id) {
    if (id == null) return null;
    final r = _tables[table]?[id];
    return (r == null || r['deleted_at'] != null) ? null : r;
  }

  /// Inserts or replaces a row. Assigns an id when missing.
  Future<Rec> save(String table, Rec data) async {
    final row = Map<String, dynamic>.of(data);
    row['id'] ??= newId();
    row['created_at'] ??= DateTime.now().toUtc().toIso8601String();
    (_tables[table] ??= {})[row['id'] as String] = row;
    notifyListeners();
    await _db.putLocal(table, row);
    onLocalChange?.call();
    return row;
  }

  /// Soft delete: the tombstone syncs so other devices remove it too.
  Future<void> delete(String table, String id) async {
    final existing = _tables[table]?[id];
    if (existing == null) return;
    await save(table, {...existing, 'deleted_at': DateTime.now().toUtc().toIso8601String()});
  }

  /// Applies a row pulled from the server (no-op if a local edit is pending).
  /// Applies a server row unless it has unsynced local edits. Returns true if
  /// it was new or changed (the pull overlaps, so most rows repeat).
  Future<bool> applyRemote(String table, Rec data) async {
    final before = _tables[table]?[data['id']];
    if (!await _db.putRemote(table, data)) return false;
    (_tables[table] ??= {})[data['id'] as String] = data;
    return before == null || before['updated_at'] != data['updated_at'];
  }

  /// Replaces a just-pushed row with the server's copy in memory.
  void replaceInMemory(String table, Rec data) {
    (_tables[table] ??= {})[data['id'] as String] = data;
  }

  void refresh() => notifyListeners();

  Future<void> clear() async {
    await _db.clear();
    _tables.clear();
    notifyListeners();
  }

  // ───────────── typed accessors (the legacy `data.*` collections) ─────────────

  Profile get profile {
    final all = _tables[T.profiles]?.values;
    return Profile(all == null || all.isEmpty ? <String, dynamic>{} : all.first);
  }

  Future<void> saveProfile(Rec changes) async {
    final current = profile.m;
    await save(T.profiles, {...current, ...changes});
  }

  List<Subject> get subjects => rows(T.subjects).map(Subject.new).toList();
  List<ClassSlot> get classes => rows(T.classes).map(ClassSlot.new).toList();
  List<Task> get tasks => rows(T.tasks).map(Task.new).toList();
  List<Doubt> get doubts => rows(T.doubts).map(Doubt.new).toList();
  List<Note> get notes => rows(T.notes).map(Note.new).toList();
  List<Mark> get marks => rows(T.marks).map(Mark.new).toList();
  List<Expense> get expenses => rows(T.expenses).map(Expense.new).toList();
  List<Budget> get budgets => rows(T.budgets).map(Budget.new).toList();
  List<Event> get events => rows(T.events).map(Event.new).toList();
  List<StudyGroup> get groups => rows(T.groups).map(StudyGroup.new).toList();
  List<Poll> get polls => rows(T.polls).map(Poll.new).toList();
  List<LostItem> get lost => rows(T.lost).map(LostItem.new).toList();
  List<Friend> get friends => rows(T.friends).map(Friend.new).toList();
  List<BucketItem> get bucket => rows(T.bucket).map(BucketItem.new).toList();
  List<Memory> get memories => rows(T.memories).map(Memory.new).toList();
  List<FocusSession> get sessions => rows(T.sessions).map(FocusSession.new).toList();
  List<Suggestion> get suggestions => rows(T.suggestions).map(Suggestion.new).toList();

  StoredFile? file(String? id) {
    final r = row(T.files, id);
    return r == null ? null : StoredFile(r);
  }

  // ───────────── derived values used across screens (app.js helpers) ─────────────

  Subject? subject(String? id) {
    final r = row(T.subjects, id);
    return r == null ? null : Subject(r);
  }

  /// `sn(x)`: subject name or 'General'.
  String subjectName(String? id) => subject(id)?.name ?? 'General';

  /// `sc(x)`: subject colour key or 'lav'.
  String subjectColor(String? id) => subject(id)?.color ?? 'lav';

  /// `upcoming()`: pending tasks sorted by date (undated last).
  List<Task> upcoming() {
    final list = tasks.where((t) => !t.done).toList();
    list.sort((a, b) => (a.date ?? '9999').compareTo(b.date ?? '9999'));
    return list;
  }

  /// `remaining(type)`.
  int remaining(String type) => upcoming().where((t) => t.type == type).length;

  /// Classes on [day] ('Mon'..'Sun'), sorted by start time.
  List<ClassSlot> classesOn(String day) {
    final idx = weekdayIndex(day);
    final list = classes.where((c) => c.weekday == idx).toList();
    list.sort((a, b) => a.start.compareTo(b.start));
    return list;
  }

  /// Budget for 'YYYY-MM' (`data.budgets[month] ?? data.budget`).
  num budgetFor(String month) {
    for (final b in budgets) {
      if (b.month == month) return b.amount;
    }
    return profile.defaultBudget;
  }

  Budget? budgetRow(String month) {
    for (final b in budgets) {
      if (b.month == month) return b;
    }
    return null;
  }
}
