import 'package:material_ui/material_ui.dart';

import '../../app/nav.dart';
import '../../app/services.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/uv.dart';
import '../../data/models/models.dart';
import '../common/rows.dart';
import '../editors/editors.dart';

/// `pages.planner`.
class PlannerPage extends StatelessWidget {
  const PlannerPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    final st = s.store;
    final nav = s.nav;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const UvHero(title: 'Planner', subtitle: 'Keep classes and deadlines in sight.'),
        SectionTitle('Weekly timetable', onAction: () => nav.go(P.timetable), actionLabel: 'Edit timetable'),
        UvTabs(options: weekDays, active: nav.day, onSelect: (d) => nav.set(() => nav.day = d)),
        UvList(children: [for (final c in st.classesOn(nav.day)) ClassRow(c)], empty: 'No classes on ${nav.day}'),
        SectionTitle('Your work', onAction: () => nav.filterTasks('All')),
        UvGrid(
          children: [
            MetricTile(
              title: 'Assignments',
              value: st.remaining('Assignment'),
              tone: UvColors.peach,
              onTap: () => nav.filterTasks('Assignment'),
            ),
            MetricTile(
              title: 'Quizzes',
              value: st.remaining('Quiz'),
              tone: UvColors.blue,
              onTap: () => nav.filterTasks('Quiz'),
            ),
            MetricTile(
              title: 'Classes',
              value: st.remaining('Class'),
              tone: UvColors.sage,
              onTap: () => nav.filterTasks('Class'),
            ),
            MetricTile(title: 'Exams', value: st.remaining('Exam'), tone: UvColors.lav, onTap: () => nav.go(P.exams)),
          ],
        ),
        const SectionTitle('Upcoming deadlines'),
        UvList(children: [for (final t in st.upcoming().take(6)) TaskRow(t)], empty: 'No pending work.'),
      ],
    );
  }
}

/// `pages.timetable` (+ upgrade.js "Share timetable update").
class TimetablePage extends StatelessWidget {
  const TimetablePage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    final nav = s.nav;
    final classes = s.store.classesOn(nav.day);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Subhead('Timetable', onBack: () => nav.go(P.planner)),
        UvTabs(options: weekDays, active: nav.day, onSelect: (d) => nav.set(() => nav.day = d)),
        UvList(children: [for (final c in classes) ClassRow(c)], empty: 'No classes on this day.'),
        const SectionTitle('Schedule'),
        UvButton('+ Add class', () => openEditor(context, 'classes'), full: true),
        if (classes.isNotEmpty) ...[
          const SectionTitle('Share timetable update'),
          UvList(
            children: [
              for (final c in classes)
                ItemRow(
                  title: s.store.subjectName(c.subjectId),
                  details: [Small(fmtTime(c.start))],
                  actions: [UvButton.secondary('Publish update', () => publishEntry(context, 'classes', c.m))],
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// `pages.tasks`.
class TasksPage extends StatelessWidget {
  const TasksPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    final nav = s.nav;
    final f = nav.taskFilter;
    final items = s.store.tasks.where((x) => f == 'All' || x.type == f || (f == 'Completed' && x.done)).toList()
      ..sort((a, b) {
        final d = (a.done ? 1 : 0) - (b.done ? 1 : 0);
        return d != 0 ? d : (a.date ?? '9999').compareTo(b.date ?? '9999');
      });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Subhead('Pending work', onBack: () => nav.go(P.planner)),
        UvTabs(
          options: const ['All', 'Class', 'Assignment', 'Quiz', 'Exam', 'Completed'],
          active: f,
          onSelect: (t) => nav.set(() => nav.taskFilter = t),
        ),
        UvButton('+ Add work', () => openEditor(context, 'tasks'), full: true),
        const SectionTitle('Tasks'),
        UvList(children: [for (final t in items) TaskRow(t)], empty: 'Nothing in this category.'),
      ],
    );
  }
}

/// `pages.exams`.
class ExamsPage extends StatelessWidget {
  const ExamsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    final exams = s.store.tasks.where((t) => t.type == 'Exam').toList()
      ..sort((a, b) => (a.date ?? '').compareTo(b.date ?? ''));
    final prep = s.store.tasks.where((t) => t.type == 'Preparation').toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Subhead('Exam planner', onBack: () => s.nav.go(P.planner)),
        UvButton(
          '+ Add exam or preparation task',
          () => openEditor(context, 'tasks', over: {'type': 'Exam'}),
          full: true,
        ),
        const SectionTitle('Exam schedule'),
        UvList(children: [for (final t in exams) TaskRow(t)], empty: 'No exams added.'),
        const SectionTitle('Preparation tasks'),
        UvList(children: [for (final t in prep) TaskRow(t)], empty: 'Add daily revision tasks for your exams.'),
      ],
    );
  }
}

/// `publishEntry(kind, key)` — share an item with the student's university.
Future<void> publishEntry(BuildContext context, String kind, Rec x) async {
  final s = context.svc;
  if (s.store.profile.universityId == null) {
    toast('Enter your university in your profile first.');
    return;
  }
  final ok = await confirmDialog(
    context,
    'Share this item publicly with students at your university? Do not share private or copyrighted material.',
  );
  if (!ok) return;
  try {
    await s.feed.publish(kind, x);
    toast('Shared with your university');
  } on UserError catch (e) {
    toast(e.message);
  }
}
