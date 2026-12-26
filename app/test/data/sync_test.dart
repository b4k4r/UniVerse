import 'package:flutter_test/flutter_test.dart';
import 'package:universe/data/models/models.dart';
import 'package:universe/data/sync/sync_engine.dart';

import '../helpers/fakes.dart';

void main() {
  test('pushes pending rows and clears pending flag', () async {
    final s = await memoryStore();
    final r = FakeRemote();
    final row = await s.save(T.tasks, {'title': 'Quiz prep', 'type': 'Quiz', 'done': false});
    await engine(s, r).sync();
    expect(r.tables[T.tasks]![row['id']]!['title'], 'Quiz prep');
    expect(await s.db.pendingCount(), 0);
    expect(s.tasks.single.m['updated_at'], isNotNull, reason: 'server copy stored');
  });

  test('pulls rows written by another device', () async {
    final s = await memoryStore();
    final r = FakeRemote();
    r.serverWrite(T.subjects, {'id': 's1', 'name': 'Physics', 'color': 'blue'});
    await engine(s, r).sync();
    expect(s.subjects.single.name, 'Physics');
    // Second device edits; next sync picks up the change via the cursor.
    r.serverWrite(T.subjects, {'id': 's1', 'name': 'Physics II', 'color': 'blue'});
    await engine(s, r).sync();
    expect(s.subjects.single.name, 'Physics II');
  });

  test('remote soft delete removes the row locally', () async {
    final s = await memoryStore();
    final r = FakeRemote();
    r.serverWrite(T.notes, {'id': 'n1', 'title': 'Old'});
    await engine(s, r).sync();
    r.serverWrite(T.notes, {'id': 'n1', 'title': 'Old', 'deleted_at': '2026-01-02T00:00:00Z'});
    await engine(s, r).sync();
    expect(s.notes, isEmpty);
  });

  test('offline: edits stay pending and sync later', () async {
    final s = await memoryStore();
    final r = FakeRemote()..offline = true;
    final e = engine(s, r);
    await s.save(T.tasks, {'title': 'Offline task', 'type': 'Class', 'done': false});
    await e.sync();
    expect(e.status, SyncStatus.offline);
    expect(await s.db.pendingCount(), 1);
    r.offline = false;
    await e.sync();
    expect(e.status, SyncStatus.idle);
    expect(await s.db.pendingCount(), 0);
    expect(r.tables[T.tasks]!.values.single['title'], 'Offline task');
  });

  test('pending local edit wins over a concurrent remote edit (last write wins)', () async {
    final s = await memoryStore();
    final r = FakeRemote();
    r.serverWrite(T.tasks, {'id': 't1', 'title': 'Original', 'type': 'Quiz', 'done': false});
    await engine(s, r).sync();
    // Both devices edit while this one is offline.
    r.serverWrite(T.tasks, {'id': 't1', 'title': 'Remote edit', 'type': 'Quiz', 'done': false});
    await s.save(T.tasks, {...s.tasks.single.m, 'title': 'Local edit'});
    await engine(s, r).sync();
    expect(s.tasks.single.title, 'Local edit');
    expect(r.tables[T.tasks]!['t1']!['title'], 'Local edit');
  });

  test('profile pushes only student-editable columns', () async {
    final s = await memoryStore();
    final r = FakeRemote();
    await engine(s, r).sync();
    await s.saveProfile({'name': 'Ali', 'university_id': 'ucp-bs', 'is_disabled': false});
    await engine(s, r).sync();
    expect(r.profile['name'], 'Ali');
    expect(r.profile['university_id'], 'ucp-bs');
    expect(r.profile.containsKey('is_disabled'), isFalse);
  });

  test('queued ops replay in order and are removed', () async {
    final s = await memoryStore();
    final r = FakeRemote();
    await s.db.addOp('storage.remove', {'path': 'me/f1'});
    await s.db.addOp('feed.unpublish', {'kind': 'notes', 'ref_id': 'n1'});
    await engine(s, r).sync();
    expect(r.opsRun, ['storage.remove', 'feed.unpublish']);
    expect(await s.db.ops(), isEmpty);
  });

  test('files rows are pushed before rows that reference them', () async {
    final s = await memoryStore();
    final order = <String>[];
    final r = _RecordingRemote(order);
    await s.save(T.notes, {'title': 'n', 'file_id': 'f1'});
    await s.save(T.files, {
      'id': 'f1',
      'path': 'me/f1',
      'name': 'a.pdf',
      'mime': 'application/pdf',
      'size': 1,
      'kind': 'notes',
    });
    await engine(s, r).sync();
    expect(order.first, T.files);
  });
  test('onRemoteChanges fires only when a pull brings new or changed rows', () async {
    final s = await memoryStore();
    final r = FakeRemote();
    final e = engine(s, r);
    var calls = 0;
    e.onRemoteChanges = () => calls++;
    await e.sync(); // first profile pull
    calls = 0;
    await e.sync();
    expect(calls, 0, reason: 'overlapping re-pull of unchanged rows');
    r.serverWrite(T.tasks, {'id': 't1', 'title': 'From laptop', 'type': 'Quiz', 'done': false});
    await e.sync();
    expect(calls, 1);
    await e.sync();
    expect(calls, 1, reason: 'same row again within the overlap window');
  });
}

class _RecordingRemote extends FakeRemote {
  _RecordingRemote(this.order);
  final List<String> order;
  @override
  Future<Rec> upsert(String table, Rec row) {
    order.add(table);
    return super.upsert(table, row);
  }
}
