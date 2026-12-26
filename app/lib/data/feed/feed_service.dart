import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/utils/format.dart';
import '../../core/widgets/dialogs.dart';
import '../models/models.dart';
import '../remote/supabase_remote.dart';
import '../store.dart';

/// A post in the university feed (`feed` rows in upgrade.js).
class FeedItem {
  FeedItem(this.m);
  final Map<String, dynamic> m;
  String get id => m['id'] as String;
  String get kind => m['kind'] as String? ?? '';
  String get title => m['title'] as String? ?? '';
  String get summary => m['summary'] as String? ?? '';
  String? get filePath => m['file_path'] as String?;
  bool get hasFile => filePath != null && filePath!.isNotEmpty;
}

/// Campus feed: posts students explicitly publish to their university.
/// Visibility (same university, not hidden, author not blocked) is enforced
/// by row-level security on the server.
class FeedService extends ChangeNotifier {
  FeedService(this.client, this.store, this.cacheDir);
  final SupabaseClient client;
  final AppStore store;
  final Directory cacheDir;

  List<FeedItem> items = [];

  /// Last successful feed, shown offline.
  Future<void> restoreCache() async {
    final raw = await store.db.getMeta('feed_cache');
    if (raw == null) return;
    items = (jsonDecode(raw) as List).map((e) => FeedItem(Map<String, dynamic>.from(e as Map))).toList();
    notifyListeners();
  }

  /// `loadFeed()`.
  Future<void> load() async {
    if (client.auth.currentUser == null) return;
    try {
      final rows = await client
          .from('feed_posts')
          .select('id, kind, title, summary, file_path, author_name, created_at, user_id')
          .isFilter('deleted_at', null)
          .eq('hidden', false)
          .order('created_at', ascending: false)
          .limit(100);
      items = rows.map((r) => FeedItem(Map<String, dynamic>.from(r))).toList();
      await store.db.setMeta('feed_cache', jsonEncode(rows));
      notifyListeners();
    } catch (_) {
      // Keep showing the cached feed when offline.
    }
  }

  /// Builds the post exactly like `publishEntry(kind, key)` in upgrade.js.
  static ({String title, String summary}) describe(AppStore store, String kind, Rec x) {
    final title = (x['title'] as String?)?.isNotEmpty == true
        ? x['title'] as String
        : store.subjectName(x['subject_id'] as String?);
    String summary;
    switch (kind) {
      case 'classes':
        summary =
            '${weekdayName((x['weekday'] as num).toInt())} · ${fmtTime(x['start_time'])}–${fmtTime(x['end_time'])}';
      case 'lost':
        final contact = (x['contact'] as String?) ?? '';
        summary = '${x['status']} · ${x['location']} · ${x['details'] ?? ''}${contact.isNotEmpty ? ' · $contact' : ''}';
      case 'events':
        summary = '${fmtDate(x['event_date'] as String?)} · ${x['location']}';
      default:
        final d = (x['details'] as String?) ?? '';
        summary = d.isNotEmpty ? d : store.subjectName(x['subject_id'] as String?);
    }
    return (title: title, summary: summary.length > 2000 ? summary.substring(0, 2000) : summary);
  }

  /// Publishes (or re-publishes) an item to the student's university.
  Future<void> publish(String kind, Rec x) async {
    final universityId = store.profile.universityId;
    if (universityId == null) throw const UserError('Enter your university in your profile first.');
    final d = describe(store, kind, x);
    final fileId = x['file_id'] as String?;
    final file = store.file(fileId);
    try {
      await client.from('feed_posts').upsert({
        'university_id': universityId,
        'kind': kind,
        'ref_id': x['id'],
        'title': d.title,
        'summary': d.summary,
        'file_path': file?.path,
        'deleted_at': null,
      }, onConflict: 'user_id,kind,ref_id');
    } on PostgrestException catch (e) {
      throw UserError(e.message);
    } catch (_) {
      throw const UserError('You are offline. Connect to share with your university.');
    }
    await load();
  }

  /// `downloadShared(key)`: fetches a shared file and opens it.
  Future<void> openShared(FeedItem item) async {
    if (!item.hasFile) return;
    try {
      final bytes = await client.storage.from(SupabaseRemote.bucket).download(item.filePath!);
      final dir = Directory(p.join(cacheDir.path, 'shared'));
      await dir.create(recursive: true);
      final name = '${item.title.replaceAll(RegExp(r'[^\w\- ]'), '').trim()}${_ext(bytes)}';
      final f = File(p.join(dir.path, name.isEmpty ? 'shared-note' : name));
      await f.writeAsBytes(bytes, flush: true);
      await OpenFilex.open(f.path);
    } catch (e) {
      toast(e is StorageException ? e.message : 'Could not download the file.');
    }
  }

  static String _ext(Uint8List b) {
    if (b.length > 4 && b[0] == 0x25 && b[1] == 0x50 && b[2] == 0x44 && b[3] == 0x46) return '.pdf';
    if (b.length > 3 && b[0] == 0xFF && b[1] == 0xD8) return '.jpg';
    if (b.length > 8 && b[0] == 0x89 && b[1] == 0x50) return '.png';
    if (b.length > 12 && b[8] == 0x57 && b[9] == 0x45 && b[10] == 0x42 && b[11] == 0x50) return '.webp';
    return '.txt';
  }

  void clear() {
    items = [];
    notifyListeners();
  }
}
