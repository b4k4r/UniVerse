import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/tokens.dart';
import '../core/widgets/dialogs.dart';
import '../features/campus/campus_pages.dart';
import '../features/home/home_pages.dart';
import '../features/more/more_pages.dart';
import '../features/planner/planner_pages.dart';
import '../features/profile/profile_page.dart';
import '../features/study/study_pages.dart';
import 'nav.dart';
import '../features/notifications/feed_alerts.dart';
import 'services.dart';

/// Page registry — same keys as the legacy `pages` object.
final Map<String, WidgetBuilder> pages = {
  P.home: (_) => const HomePage(),
  P.notices: (_) => const NoticesPage(),
  P.suggestions: (_) => const SuggestionsPage(),
  P.study: (_) => const StudyPage(),
  P.subjects: (_) => const SubjectsPage(),
  P.notes: (_) => const NotesPage(),
  P.marks: (_) => const MarksPage(),
  P.doubts: (_) => const DoubtsPage(),
  P.timer: (_) => const TimerPage(),
  P.planner: (_) => const PlannerPage(),
  P.timetable: (_) => const TimetablePage(),
  P.tasks: (_) => const TasksPage(),
  P.exams: (_) => const ExamsPage(),
  P.campus: (_) => const CampusPage(),
  P.events: (_) => const EventsPage(),
  P.groups: (_) => const GroupsPage(),
  P.polls: (_) => const PollsPage(),
  P.lost: (_) => const LostPage(),
  P.friends: (_) => const FriendsPage(),
  P.shared: (_) => const SharedPage(),
  P.more: (_) => const MorePage(),
  P.budget: (_) => const BudgetPage(),
  P.calculator: (_) => const CalculatorPage(),
  P.games: (_) => const GamesPage(),
  P.bucket: (_) => const BucketPage(),
  P.memories: (_) => const MemoriesPage(),
  P.profile: (_) => const ProfilePage(),
};

/// The signed-in app frame: header, current page, bottom navigation,
/// floating "My Doubts" button and toast (index.html `.shell`).
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  Timer? _homeTick;
  Timer? _feedTick;
  Timer? _beat;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Home re-renders every minute (greeting / today), feed refreshes every 45 s.
    _homeTick = Timer.periodic(const Duration(seconds: 60), (_) {
      if (mounted && context.svc.nav.page == P.home) setState(() {});
    });
    // Tells the background feed check the app is open (it then stands down).
    unawaited(FeedAlerts.heartbeat());
    _beat = Timer.periodic(const Duration(seconds: 60), (_) => unawaited(FeedAlerts.heartbeat()));
    _feedTick = Timer.periodic(const Duration(seconds: 45), (_) {
      final s = context.svc;
      if ([P.notices, P.campus].contains(s.nav.page)) unawaited(s.feed.load());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final s = context.svc;
    if (state == AppLifecycleState.resumed) {
      unawaited(FeedAlerts.heartbeat());
      unawaited(() async {
        await s.auth.adoptStoredSession(FeedAlerts.sessionKey);
        await s.sync.sync();
      }());
      s.store.refresh();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      unawaited(FeedAlerts.heartbeat(visible: false));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _homeTick?.cancel();
    _feedTick?.cancel();
    _beat?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    return ListenableBuilder(
      listenable: s.changes,
      builder: (context, _) {
        final page = s.nav.page;
        final bottomInset = MediaQuery.paddingOf(context).bottom;
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            if (!s.nav.back()) SystemNavigator.pop();
          },
          child: Scaffold(
            backgroundColor: UvColors.cream,
            // expand: SingleChildScrollView shrink-wraps short pages, which
            // would pull the bottom nav up to the end of the content.
            body: Stack(
              fit: StackFit.expand,
              children: [
                SafeArea(
                  bottom: false,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    // Default layout centres children; pages start at the top.
                    layoutBuilder: (current, previous) =>
                        Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: Tween(begin: .6, end: 1.0).animate(anim),
                      child: SlideTransition(
                        position: Tween(begin: const Offset(0, .006), end: Offset.zero).animate(anim),
                        child: child,
                      ),
                    ),
                    child: SingleChildScrollView(
                      key: ValueKey(page),
                      padding: EdgeInsets.fromLTRB(15, 17, 15, 96 + bottomInset),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const _Header(),
                              const SizedBox(height: 20),
                              (pages[page] ?? pages[P.home]!)(context),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (page == P.home) Positioned(right: 15, bottom: 83 + bottomInset, child: const _DoubtFab()),
                const Positioned(left: 0, right: 0, bottom: 0, child: _BottomNav()),
                const ToastLayer(),
              ],
            ),
          ),
        );
      },
    );
  }
}

// SVG icons from upgrade.js `iconSVG`, stroked in indigo like style.css.
const _svgAttrs =
    'viewBox="0 0 24 24" fill="none" stroke="#504B81" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"';
const _suggestSvg =
    '<svg $_svgAttrs><path d="M21 11.5a8.5 8.5 0 0 1-8.5 8.5H4l2-4a8.5 8.5 0 1 1 15-4.5Z"/><path d="M12 8v6m-3-3h6"/></svg>';
const _bellSvg = '<svg $_svgAttrs><path d="M18 8a6 6 0 0 0-12 0c0 7-3 8-3 8h18s-3-1-3-8m-8 12h4"/></svg>';
const _userSvg = '<svg $_svgAttrs><circle cx="12" cy="8" r="4"/><path d="M4 21v-2a8 8 0 0 1 16 0v2"/></svg>';

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    // getNotificationCount(): tasks due within 3 days + campus updates.
    final soon = s.store.upcoming().where((t) => (t.date ?? '9999').compareTo(_in3Days()) <= 0).length;
    final count = soon + s.feed.items.length;
    final narrow = MediaQuery.sizeOf(context).width <= 380;
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: () => s.nav.go(P.home),
            child: Row(
              children: [
                BrandMark(size: narrow ? 29 : 35),
                SizedBox(width: narrow ? 5 : 10),
                Flexible(
                  child: Text(
                    'UniVerse',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: UvColors.indigo,
                      fontSize: narrow ? 18.4 : 22.7,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.05 * 22.7,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        _HeaderIcon(svg: _suggestSvg, label: 'Suggestions', narrow: narrow, onTap: () => s.nav.go(P.suggestions)),
        const SizedBox(width: 6),
        _HeaderIcon(
          svg: _bellSvg,
          label: 'Notifications',
          narrow: narrow,
          badge: count,
          onTap: () => s.nav.go(P.notices),
        ),
        const SizedBox(width: 6),
        _HeaderIcon(svg: _userSvg, label: 'Profile', narrow: narrow, avatar: true, onTap: () => s.nav.go(P.profile)),
      ],
    );
  }

  static String _in3Days() {
    final d = DateTime.now().add(const Duration(days: 3));
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }
}

/// `.brandmark` — the app icon in a rounded lavender square.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 35});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: UvColors.lav,
      borderRadius: BorderRadius.circular(12),
      image: const DecorationImage(image: AssetImage('assets/images/icon.png'), fit: BoxFit.cover),
    ),
  );
}

class _HeaderIcon extends StatelessWidget {
  const _HeaderIcon({
    required this.svg,
    required this.label,
    required this.onTap,
    this.badge = 0,
    this.avatar = false,
    this.narrow = false,
  });
  final String svg;
  final String label;
  final VoidCallback onTap;
  final int badge;
  final bool avatar;
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final box = narrow ? 35.0 : 42.0;
    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Material(
              color: avatar ? UvColors.lav : UvColors.paper,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: UvColors.line),
              ),
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: box,
                  height: box,
                  child: Center(
                    child: SvgPicture.string(svg, width: narrow ? 20 : 23, height: narrow ? 20 : 23),
                  ),
                ),
              ),
            ),
            if (badge > 0)
              Positioned(
                right: 1,
                top: 0,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 16),
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(color: UvColors.indigo, borderRadius: BorderRadius.circular(20)),
                  child: Text(
                    '${badge > 99 ? 99 : badge}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 10, height: 1.1),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav();

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: EdgeInsets.fromLTRB(8, 7, 8, 7 + bottom),
          decoration: const BoxDecoration(
            color: UvColors.navBg,
            border: Border(top: BorderSide(color: UvColors.line)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (final (page, icon, label) in navItems)
                Expanded(
                  child: Center(
                    // `.navbtn{flex:1;max-width:77px}`: fills its slot up to 77 px.
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 77, minWidth: 77),
                      child: Semantics(
                        button: true,
                        selected: s.nav.tab == page,
                        label: label,
                        excludeSemantics: true,
                        child: Material(
                          color: s.nav.tab == page ? UvColors.lav : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            onTap: () => s.nav.go(page),
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 5),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(icon, style: TextStyle(fontSize: 22, height: 1.15, color: _c(s, page))),
                                  const SizedBox(height: 3),
                                  Text(
                                    label,
                                    style: TextStyle(fontSize: 11.7, fontWeight: FontWeight.w600, color: _c(s, page)),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Color _c(Services s, String page) => s.nav.tab == page ? UvColors.ink : UvColors.muted;
}

/// `.doubtfab` — "▢  My Doubts N".
class _DoubtFab extends StatelessWidget {
  const _DoubtFab();
  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    final n = s.store.doubts.where((d) => !d.done).length;
    return Material(
      color: UvColors.indigo,
      borderRadius: BorderRadius.circular(19),
      elevation: 0,
      child: InkWell(
        onTap: () => s.nav.go(P.doubts),
        borderRadius: BorderRadius.circular(19),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(19),
            boxShadow: const [BoxShadow(color: UvColors.fabShadow, offset: Offset(0, 6), blurRadius: 22)],
          ),
          child: Text(
            '▢   My Doubts${n > 0 ? ' $n' : ''}',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
          ),
        ),
      ),
    );
  }
}
