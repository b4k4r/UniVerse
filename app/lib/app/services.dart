import 'dart:io';
import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/env.dart';
import '../core/widgets/dialogs.dart';
import '../data/auth/auth_service.dart';
import '../data/feed/feed_service.dart';
import '../data/files/file_service.dart';
import '../data/local/local_db.dart';
import '../data/remote/supabase_remote.dart';
import '../data/store.dart';
import '../data/sync/sync_engine.dart';
import '../features/notifications/reminders.dart';
import 'nav.dart';
import 'session_state.dart';

/// Everything a screen needs, created once at startup and exposed through
/// [AppScope]. Keeps widgets free of construction/wiring details.
class Services {
  Services({
    required this.store,
    required this.nav,
    required this.auth,
    required this.files,
    required this.feed,
    required this.sync,
    required this.reminders,
    required this.session,
  });

  final AppStore store;
  final Nav nav;
  final AuthService auth;
  final FileService files;
  final FeedService feed;
  final SyncEngine sync;
  final Reminders reminders;

  /// UI state that outlives a single screen (timer, calculator, games).
  final SessionState session;

  Timer? _periodic;
  StreamSubscription<List<ConnectivityResult>>? _net;

  /// Merged listenable: any change re-renders the current page (the legacy
  /// `render()` loop).
  late final Listenable changes = Listenable.merge([store, nav, auth, feed, sync, session, reminders]);

  static Future<Services> create() async {
    // Token refresh is started by us (here and on resume, after adopting a
    // session the background feed check may have refreshed); see FeedAlerts.
    await Supabase.initialize(
      url: Env.supabaseUrl,
      publishableKey: Env.supabaseAnonKey,
      authOptions: const FlutterAuthClientOptions(autoRefreshToken: false),
    );
    final client = Supabase.instance.client;
    client.auth.startAutoRefresh();
    final docs = await getApplicationSupportDirectory();
    final cacheDir = Directory(p.join(docs.path, 'files'));

    final store = AppStore(await LocalDb.open());
    await store.load();
    final auth = AuthService(client.auth);
    final files = FileService(
      store: store,
      blobs: SupabaseBlobStore(client),
      cacheDir: cacheDir,
      userId: () => auth.userId,
    );
    final remote = SupabaseRemote(client, readCached: (id) => files.bytes(id));
    final sync = SyncEngine(store, remote);
    final feed = FeedService(client, store, cacheDir);
    final reminders = Reminders(store);

    final s = Services(
      store: store,
      nav: Nav(),
      auth: auth,
      files: files,
      feed: feed,
      sync: sync,
      reminders: reminders,
      session: SessionState(store),
    );
    await s._wire();
    return s;
  }

  Future<void> _wire() async {
    store.onLocalChange = () {
      sync.schedule();
      reminders.schedule();
    };
    sync.onRemoteChanges = reminders.schedule;
    sync.onOpFailed = (kind, e) {
      if (kind == 'storage.upload') toast('A file could not be uploaded (storage limit reached).');
    };
    nav.listeners.add((page) {
      if (page == P.notices || page == P.campus) unawaited(feed.load());
    });
    auth.addListener(_onAuth);
    _net = Connectivity().onConnectivityChanged.listen((r) {
      if (!r.contains(ConnectivityResult.none) && auth.signedIn) unawaited(sync.sync());
    });
    await feed.restoreCache();
    await reminders.init();
    await _onAuth();
  }

  String? _owner;

  /// Keeps local data scoped to the signed-in account: switching accounts
  /// wipes the previous student's data from the device.
  Future<void> _onAuth() async {
    final uid = auth.userId;
    if (uid == _owner) return;
    _owner = uid;
    if (uid == null) {
      _periodic?.cancel();
      return;
    }
    final previous = await store.db.getMeta('owner');
    if (previous != null && previous != uid) {
      await store.clear();
      await files.clearCache();
      feed.clear();
    }
    await store.db.setMeta('owner', uid);
    if (store.profile.m.isEmpty) {
      await store.applyRemote('profiles', {'id': uid, 'name': 'Student', 'email': auth.email, 'prefs': {}});
      store.refresh();
    }
    _periodic?.cancel();
    _periodic = Timer.periodic(const Duration(minutes: 5), (_) => unawaited(sync.sync()));
    unawaited(
      sync.sync().then((_) {
        // First sign-in: profile without university → complete profile (upgrade.js init()).
        if (store.profile.universityId == null) nav.go(P.profile);
        reminders.schedule();
      }),
    );
    unawaited(feed.load());
  }

  /// `logout()`: refuses while changes are still unsynced.
  Future<bool> logout() async {
    await sync.sync();
    if (await store.db.pendingCount() > 0 || (await store.db.ops()).isNotEmpty) {
      toast('Unsynced changes remain. Connect to the internet and retry before logging out.');
      return false;
    }
    await auth.signOut();
    await _wipeDevice();
    return true;
  }

  /// `deleteAccount()`: removes files, then the account (cascades all rows).
  Future<void> deleteAccount() async {
    final client = Supabase.instance.client;
    final uid = auth.userId;
    if (uid == null) return;
    try {
      final objects = await client.storage.from(SupabaseRemote.bucket).list(path: uid);
      if (objects.isNotEmpty) {
        await client.storage.from(SupabaseRemote.bucket).remove([for (final o in objects) '$uid/${o.name}']);
      }
      await client.rpc('delete_my_account');
    } catch (e) {
      throw const UserError('Could not delete your account. Check your connection and try again.');
    }
    await auth.signOut();
    await _wipeDevice();
  }

  Future<void> _wipeDevice() async {
    await store.clear();
    await files.clearCache();
    await reminders.cancelAll();
    feed.clear();
    nav.go(P.home);
  }

  void dispose() {
    _periodic?.cancel();
    _net?.cancel();
  }
}

/// Makes [Services] available to the widget tree.
///
/// An [InheritedNotifier] over [Services.changes]: every widget that reads
/// `context.svc` during build is rebuilt when any service notifies — the
/// equivalent of the legacy `render()` after each change. Widgets keep their
/// state (scroll position, text fields) because only their build re-runs.
class AppScope extends InheritedNotifier<Listenable> {
  AppScope({super.key, required this.services, required super.child}) : super(notifier: services.changes);
  final Services services;

  static Services of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.services;
}

extension ServicesX on BuildContext {
  Services get svc => AppScope.of(this);
}
