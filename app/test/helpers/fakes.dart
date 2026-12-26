import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:universe/data/local/local_db.dart';
import 'package:universe/data/models/models.dart';
import 'package:universe/data/store.dart';
import 'package:universe/data/sync/remote_api.dart';
import 'package:universe/data/sync/sync_engine.dart';

/// Fresh in-memory SQLite database per test.
Future<LocalDb> memoryDb() async {
  sqfliteFfiInit();
  return LocalDb.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath, singleInstance: false);
}

Future<AppStore> memoryStore() async {
  final s = AppStore(await memoryDb());
  await s.load();
  return s;
}

/// In-memory stand-in for Supabase: one map per table, server clock ticks
/// one second per write.
class FakeRemote implements RemoteApi {
  final Map<String, Map<String, Rec>> tables = {};
  Rec profile = {'id': 'me', 'name': 'Student', 'prefs': <String, dynamic>{}};
  DateTime _clock = DateTime.utc(2026, 1, 1);
  bool offline = false;
  final List<String> opsRun = [];
  int upserts = 0;

  String _tick() => (_clock = _clock.add(const Duration(seconds: 1))).toIso8601String();

  void _check() {
    if (offline) throw Exception('SocketException: Failed host lookup');
  }

  /// Simulates another device writing directly to the server.
  Rec serverWrite(String table, Rec row) {
    final stored = {...row, 'updated_at': _tick()};
    (tables[table] ??= {})[row['id'] as String] = stored;
    return stored;
  }

  @override
  Future<Rec> upsert(String table, Rec row) async {
    _check();
    upserts++;
    return serverWrite(table, Map.of(row)..remove('updated_at'));
  }

  @override
  Future<Rec> updateProfile(Rec changes) async {
    _check();
    profile = {...profile, ...changes, 'updated_at': _tick()};
    return profile;
  }

  @override
  Future<List<Rec>> changedSince(String table, String? sinceIso, {int limit = 500}) async {
    _check();
    final rows =
        (tables[table]?.values ?? const <Rec>[])
            .where((r) => sinceIso == null || DateTime.parse(r['updated_at']).isAfter(DateTime.parse(sinceIso)))
            .toList()
          ..sort((a, b) => (a['updated_at'] as String).compareTo(b['updated_at'] as String));
    return rows.take(limit).toList();
  }

  @override
  Future<Rec?> fetchProfile() async {
    _check();
    return profile;
  }

  @override
  Future<void> runOp(String kind, Map<String, dynamic> payload) async {
    _check();
    opsRun.add(kind);
  }
}

SyncEngine engine(AppStore s, FakeRemote r) => SyncEngine(s, r, debounce: Duration.zero);
