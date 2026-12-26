import '../models/models.dart';

/// Server operations the sync engine needs. Implemented by [SupabaseRemote];
/// tests use an in-memory fake.
abstract class RemoteApi {
  /// Inserts or updates a row; returns the stored row (with server `updated_at`).
  Future<Rec> upsert(String table, Rec row);

  /// Updates the signed-in user's profile (only student-editable columns).
  Future<Rec> updateProfile(Rec changes);

  /// Rows of [table] changed after [sinceIso] (inclusive overlap is fine:
  /// applying a row twice is idempotent), oldest first, at most [limit].
  Future<List<Rec>> changedSince(String table, String? sinceIso, {int limit = 500});

  /// Fetches the signed-in user's profile row.
  Future<Rec?> fetchProfile();

  /// Generic non-row operations replayed from the local ops queue.
  Future<void> runOp(String kind, Map<String, dynamic> payload);
}

/// Columns a student may write on `profiles` (mirrors the column grants in
/// the migration). Anything else is stripped before pushing.
const profileWritableColumns = [
  'name',
  'semester',
  'degree',
  'university_id',
  'phone',
  'birthday',
  'avatar_path',
  'currency',
  'prefs',
];
