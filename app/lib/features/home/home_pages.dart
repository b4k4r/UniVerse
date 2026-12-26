import 'package:material_ui/material_ui.dart';

import '../../app/nav.dart';
import '../../app/services.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/uv.dart';
import '../../data/models/models.dart';
import '../common/rows.dart';

/// `pages.home`.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    final st = s.store;
    final nav = s.nav;
    final classes = st.classesOn(nowDay());
    final exams = st.upcoming().where((t) => t.type == 'Exam').toList();
    final next = exams.isEmpty ? null : exams.first;
    final dueToday = st.upcoming().where((t) => t.date == today()).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        UvHero(title: '${greeting()}, ${st.profile.name}!', subtitle: '${longToday()} · ${st.profile.semester}'),
        SectionTitle("Today's classes", onAction: () => nav.go(P.timetable), actionLabel: 'Timetable'),
        UvList(children: [for (final c in classes) ClassRow(c)], empty: 'No classes scheduled today.'),
        SectionTitle('Pending work', onAction: () => nav.filterTasks('All')),
        UvGrid(
          children: [
            MetricTile(
              title: 'Classes to catch up',
              value: st.remaining('Class'),
              tone: UvColors.lav,
              onTap: () => nav.filterTasks('Class'),
            ),
            MetricTile(
              title: 'Assignments',
              value: st.remaining('Assignment'),
              tone: UvColors.sage,
              onTap: () => nav.filterTasks('Assignment'),
            ),
            MetricTile(
              title: 'Quizzes',
              value: st.remaining('Quiz'),
              tone: UvColors.peach,
              onTap: () => nav.filterTasks('Quiz'),
            ),
            MetricTile(
              title: 'Deadlines',
              value: st.upcoming().where((t) => t.date != null).length,
              tone: UvColors.blue,
              onTap: () => nav.filterTasks('All'),
            ),
          ],
        ),
        SectionTitle('Upcoming exam', onAction: () => nav.go(P.exams), actionLabel: 'Exam plan'),
        if (next != null)
          ItemRow(
            title: next.title,
            icon: '▦',
            details: [Small('${fmtDate(next.date)} · ${next.date == null ? 0 : daysUntil(next.date!)} days remaining')],
          )
        else
          const EmptyState('No exam added.'),
        SectionTitle('Today’s deadlines', onAction: () => nav.go(P.notices)),
        UvList(children: [for (final t in dueToday) TaskRow(t)], empty: "You're clear for today."),
        const SectionTitle('Quick access'),
        UvGrid(
          children: [
            Tile(
              title: 'Notes library',
              desc: 'Upload and organize',
              icon: '▤',
              tone: UvColors.peach,
              onTap: () => nav.go(P.notes),
            ),
            Tile(
              title: 'My marks',
              desc: 'Subject-wise record',
              icon: '▥',
              tone: UvColors.blue,
              onTap: () => nav.go(P.marks),
            ),
            Tile(
              title: 'Budget',
              desc: 'Monthly spending',
              icon: '◉',
              tone: UvColors.sage,
              onTap: () => nav.go(P.budget),
            ),
            Tile(
              title: 'Calculator',
              desc: 'Quick calculations',
              icon: '+',
              tone: UvColors.lav,
              onTap: () => nav.go(P.calculator),
            ),
          ],
        ),
        SectionTitle('Campus events', onAction: () => nav.go(P.events)),
        UvList(
          children: [
            for (final e in st.events.take(2)) ItemRow(title: e.title, details: [Small(fmtDate(e.date))]),
          ],
          empty: 'No events added.',
        ),
        // Room for the floating "My Doubts" button.
        const SizedBox(height: 56),
      ],
    );
  }
}

/// `pages.notices` (upgrade.js version: two tabs + campus updates).
class NoticesPage extends StatelessWidget {
  const NoticesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    final st = s.store;
    final events = s.nav.notificationTab == 'Events & classes';
    final upcomingEvents = st.events.where((e) => (e.date ?? '').compareTo(today()) >= 0).toList()
      ..sort((a, b) => (a.date ?? '').compareTo(b.date ?? ''));
    final feed = s.feed.items
        .where((x) => events ? ['events', 'classes', 'lost'].contains(x.kind) : x.kind == 'notes')
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Subhead('Notifications', onBack: () => s.nav.go(P.home)),
        UvTabs(
          options: const ['Tasks & preparation', 'Events & classes'],
          active: s.nav.notificationTab,
          onSelect: (t) => s.nav.set(() => s.nav.notificationTab = t),
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 10,
          runSpacing: 10,
          children: [
            UvButton.secondary('Settings', () => notificationSettings(context)),
            UvButton.secondary(s.reminders.enabled ? 'Turn off phone alerts' : 'Enable phone alerts', () async {
              toast(await s.reminders.toggle());
              s.store.refresh();
            }),
          ],
        ),
        SectionTitle(events ? 'Upcoming events and classes' : 'Tasks and deadlines'),
        if (events)
          UvList(
            children: [
              for (final e in upcomingEvents)
                ItemRow(title: e.title, details: [Small('${fmtDate(e.date)} · ${e.location}')]),
              for (final c in st.classesOn(nowDay())) ClassRow(c),
            ],
            empty: 'No scheduled events or classes.',
          )
        else
          UvList(children: [for (final t in st.upcoming()) TaskRow(t)], empty: 'No tasks pending.'),
        const SectionTitle('Campus updates'),
        UvList(
          children: [
            for (final x in feed)
              _NotificationCard(
                title: x.title,
                body: x.summary.isEmpty ? 'New update from your university' : x.summary,
              ),
          ],
          empty: 'No campus updates yet.',
        ),
      ],
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.title, required this.body});
  final String title;
  final String body;
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: UvColors.paper,
        borderRadius: BorderRadius.circular(UvRadius.card),
        border: const Border(
          left: BorderSide(color: UvColors.lav, width: 5),
          top: BorderSide(color: UvColors.line),
          right: BorderSide(color: UvColors.line),
          bottom: BorderSide(color: UvColors.line),
        ),
        boxShadow: const [BoxShadow(color: UvColors.shadow, offset: Offset(0, 5), blurRadius: 20)],
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: UvText.h3),
          const SizedBox(height: 4),
          Text(body, style: UvText.p),
        ],
      ),
    );
  }
}

/// `notificationSettings()` — per-category switches stored in profile prefs.
Future<void> notificationSettings(BuildContext context) {
  final s = context.svc;
  final p = s.store.profile;
  return showFormModal(
    context,
    title: 'Notification settings',
    fields: [
      for (final e in notificationPrefLabels.entries)
        FieldSpec(e.key, e.value, type: FieldType.select, options: const [('true', 'Enabled'), ('false', 'Disabled')]),
    ],
    values: {for (final k in notificationPrefLabels.keys) k: p.notify(k).toString()},
    onSubmit: (v) async {
      final prefs = {
        ...p.prefs,
        'notifications': {for (final k in notificationPrefLabels.keys) k: v[k] == 'true'},
      };
      await s.store.saveProfile({'prefs': prefs});
      toast('Preferences saved');
      return true;
    },
  );
}

/// `pages.suggestions`.
class SuggestionsPage extends StatelessWidget {
  const SuggestionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Subhead('Suggestions', onBack: () => s.nav.go(P.home)),
        UvCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Help improve UniVerse', style: UvText.h2),
              Text('Tell us what to add, fix or improve.', style: UvText.p),
              const SizedBox(height: 10),
              UvButton('+ Write suggestion', () => _suggestionForm(context), full: true),
            ],
          ),
        ),
        const SectionTitle('Your feedback'),
        UvList(
          children: [
            for (final x in s.store.suggestions)
              ItemRow(title: x.category, details: [Article(x.message), Small('${x.status} · ${fmtDate(x.date)}')]),
          ],
          empty: 'No suggestions yet.',
        ),
      ],
    );
  }

  Future<void> _suggestionForm(BuildContext context) {
    final s = context.svc;
    return showFormModal(
      context,
      title: 'Send feedback',
      fields: const [
        FieldSpec(
          'category',
          'Feedback type',
          type: FieldType.select,
          options: [
            ('New feature', 'New feature'),
            ('Report a problem', 'Report a problem'),
            ('Design improvement', 'Design improvement'),
            ('Other', 'Other'),
          ],
        ),
        FieldSpec('message', 'Your suggestion', type: FieldType.textarea),
      ],
      onSubmit: (v) async {
        final msg = (v['message'] as String).trim();
        if (msg.isEmpty || msg.length > 3000) {
          toast('Write a suggestion under 3,000 characters.');
          return false;
        }
        await s.store.save(T.suggestions, {
          'category': v['category'],
          'message': msg,
          'status': 'Submitted',
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
        toast('Suggestion sent');
        return true;
      },
    );
  }
}
