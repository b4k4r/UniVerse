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
import '../common/stored_image.dart';
import '../editors/editors.dart';

/// `pages.study`.
class StudyPage extends StatelessWidget {
  const StudyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    final nav = s.nav;
    final subjects = s.store.subjects;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const UvHero(title: 'Study', subtitle: 'Your subjects, notes and preparation.'),
        SectionTitle('Your subjects', onAction: () => nav.go(P.subjects), actionLabel: 'Manage'),
        if (subjects.isEmpty)
          const EmptyState('Add your first subject.')
        else
          UvGrid(
            children: [
              for (final x in subjects)
                Tile(
                  title: x.name,
                  desc: x.teacher.isEmpty ? 'Open notes' : x.teacher,
                  icon: '▤',
                  tone: UvTone.parse(x.color).color,
                  onTap: () => nav.subjectNotes(x.id),
                ),
            ],
          ),
        const SectionTitle('Study tools'),
        UvGrid(
          children: [
            Tile(
              title: 'Notes library',
              desc: 'Your files, organized',
              icon: '▤',
              tone: UvColors.peach,
              onTap: () => nav.subjectNotes(''),
            ),
            Tile(
              title: 'Marks',
              desc: 'Record assessment results',
              icon: '▥',
              tone: UvColors.blue,
              onTap: () => nav.subjectMarks(''),
            ),
            Tile(
              title: 'Focus timer',
              desc: 'Study in sessions',
              icon: '◴',
              tone: UvColors.sage,
              onTap: () => nav.go(P.timer),
            ),
            Tile(
              title: 'Exam plan',
              desc: 'Preparation tasks',
              icon: '▦',
              tone: UvColors.lav,
              onTap: () => nav.go(P.exams),
            ),
            Tile(
              title: 'My Doubts',
              desc: 'Questions to understand',
              icon: '?',
              tone: UvColors.yellow,
              onTap: () => nav.go(P.doubts),
            ),
            Tile(
              title: 'Calculator',
              desc: 'Calculate quickly',
              icon: '+',
              tone: UvColors.lav,
              onTap: () => nav.go(P.calculator),
            ),
          ],
        ),
      ],
    );
  }
}

/// `pages.subjects`.
class SubjectsPage extends StatelessWidget {
  const SubjectsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Subhead('Subjects', onBack: () => s.nav.go(P.study)),
        UvList(
          children: [
            for (final x in s.store.subjects)
              ItemRow(
                title: x.name,
                icon: '▤',
                details: [Small(x.teacher.isEmpty ? 'No teacher entered' : x.teacher)],
                actions: modActions(context, 'subjects', x.id),
              ),
          ],
          empty: 'No subjects yet.',
        ),
        const SectionTitle('Add a subject'),
        UvButton('+ Add subject', () => openEditor(context, 'subjects'), full: true),
      ],
    );
  }
}

/// `pages.notes` (+ upgrade.js "Image notes" section).
class NotesPage extends StatelessWidget {
  const NotesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    final st = s.store;
    final nav = s.nav;
    final q = nav.query.toLowerCase();
    String fileName(Note n) => st.file(n.fileId)?.name ?? '';
    final items = st.notes
        .where((x) => nav.noteFilter.isEmpty || x.subjectId == nav.noteFilter)
        .where((x) => q.isEmpty || '${x.title} ${fileName(x)} ${st.subjectName(x.subjectId)}'.toLowerCase().contains(q))
        .toList();
    final imageNotes = st.notes
        .where((x) => st.file(x.fileId)?.isImage == true && (nav.noteFilter.isEmpty || x.subjectId == nav.noteFilter))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Subhead('Notes library', onBack: () => nav.go(P.study)),
        _SearchField(initial: nav.query, onChanged: (v) => nav.set(() => nav.query = v)),
        const SectionTitle('Subject folders'),
        UvGrid(
          children: [
            Tile(
              title: 'All notes',
              desc: '${st.notes.length} files',
              icon: '▤',
              tone: UvColors.lav,
              onTap: () => nav.subjectNotes(''),
            ),
            for (final sub in st.subjects)
              Tile(
                title: sub.name,
                desc: '${st.notes.where((x) => x.subjectId == sub.id).length} files',
                icon: '▱',
                tone: UvTone.parse(sub.color).color,
                onTap: () => nav.subjectNotes(sub.id),
              ),
          ],
        ),
        SectionTitle(nav.noteFilter.isNotEmpty ? st.subjectName(nav.noteFilter) : 'All notes'),
        UvList(
          children: [
            for (final x in items)
              ItemRow(
                title: x.title,
                icon: '▤',
                details: [Small('${st.subjectName(x.subjectId)} · ${fileName(x).isEmpty ? 'Text note' : fileName(x)}')],
                actions: [
                  MiniButton(
                    'Open',
                    () => x.fileId != null ? s.files.open(x.fileId) : openEditor(context, 'notes', id: x.id),
                  ),
                  ...modActions(context, 'notes', x.id),
                ],
              ),
          ],
          empty: 'Upload your first note.',
        ),
        const SectionTitle('Add notes'),
        UvButton('+ Upload notes', () => openEditor(context, 'notes'), full: true),
        const SectionTitle('Image notes'),
        UvList(
          children: [
            for (final x in imageNotes)
              UvCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(x.title, style: UvText.h3),
                    StoredImage(x.fileId!),
                    UvButton.secondary('Open full-size image', () => s.files.open(x.fileId)),
                  ],
                ),
              ),
          ],
          empty: 'No image notes.',
        ),
      ],
    );
  }
}

/// `.search` input; keeps its own controller so typing is not interrupted by re-renders.
class _SearchField extends StatefulWidget {
  const _SearchField({required this.initial, required this.onChanged});
  final String initial;
  final ValueChanged<String> onChanged;
  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  late final TextEditingController c = TextEditingController(text: widget.initial);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: TextField(
        controller: c,
        onChanged: widget.onChanged,
        decoration: InputDecoration(
          hintText: 'Search notes',
          contentPadding: const EdgeInsets.symmetric(vertical: 13, horizontal: 15),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: UvColors.line),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: UvColors.indigo, width: 2),
          ),
        ),
      ),
    );
  }
}

/// `pages.marks`.
class MarksPage extends StatelessWidget {
  const MarksPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    final st = s.store;
    final nav = s.nav;
    final ids = nav.markFilter.isNotEmpty ? [nav.markFilter] : st.subjects.map((x) => x.id).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Subhead('Marks', onBack: () => nav.go(P.study)),
        const FieldLabel('Subject'),
        DropdownButtonFormField<String>(
          initialValue: nav.markFilter,
          isExpanded: true,
          dropdownColor: UvColors.paper,
          items: [
            const DropdownMenuItem(value: '', child: Text('All subjects')),
            for (final x in st.subjects) DropdownMenuItem(value: x.id, child: Text(x.name)),
          ],
          onChanged: (v) => nav.set(() => nav.markFilter = v ?? ''),
        ),
        const SectionTitle('Assessment records'),
        for (final id in ids) _subjectMarks(context, id),
        UvButton('+ Add marks', () => openEditor(context, 'marks'), full: true),
      ],
    );
  }

  Widget _subjectMarks(BuildContext context, String id) {
    final st = context.svc.store;
    final ms = st.marks.where((m) => m.subjectId == id).toList();
    final got = ms.fold<num>(0, (a, m) => a + m.earned);
    final total = ms.fold<num>(0, (a, m) => a + m.total);
    return UvCard(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(st.subjectName(id), style: UvText.h2)),
              UvChip(
                '${jsNum(got)}/${jsNum(total)} · ${total > 0 ? '${(100 * got / total).toStringAsFixed(1)}%' : '—'}',
              ),
            ],
          ),
          if (ms.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text('No marks recorded.', style: UvText.p),
            )
          else
            for (final m in ms)
              Padding(
                padding: const EdgeInsets.only(top: 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(m.title.isEmpty ? m.type : m.title, style: UvText.strong)),
                        Text('${jsNum(m.earned)}/${jsNum(m.total)}', style: UvText.strong),
                      ],
                    ),
                    Small(m.type),
                    ProgressBar(m.total > 0 ? (m.earned / m.total).toDouble() : 0),
                    Row(
                      children: [
                        for (final a in modActions(context, 'marks', m.id)) ...[a, const SizedBox(width: 10)],
                      ],
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

/// `pages.doubts`.
class DoubtsPage extends StatelessWidget {
  const DoubtsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    final st = s.store;
    final pending = s.nav.doubtFilter == 'Pending';
    final items = st.doubts.where((x) => pending ? !x.done : x.done).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Subhead('My Doubts', onBack: () => s.nav.go(P.home)),
        UvTabs(
          options: const ['Pending', 'Understood'],
          active: s.nav.doubtFilter,
          onSelect: (t) => s.nav.set(() => s.nav.doubtFilter = t),
        ),
        UvList(
          children: [
            for (final x in items)
              UvCard(
                tone: UvTone.parse(st.subjectColor(x.subjectId)).color,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [UvChip(st.subjectName(x.subjectId)), const Spacer(), Small(fmtDate(x.date))]),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(x.title, style: UvText.h3),
                    ),
                    if (x.answer.isNotEmpty) Article(x.answer),
                    Wrap10(
                      top: 12,
                      children: [
                        UvButton.secondary(
                          x.done ? 'Mark pending' : 'Mark understood',
                          () => toggleDone(context, T.doubts, x.id),
                        ),
                        ...modActions(context, 'doubts', x.id),
                        if (x.fileId != null) MiniButton('Open', () => s.files.open(x.fileId)),
                      ],
                    ),
                  ],
                ),
              ),
          ],
          empty: 'No questions here.',
        ),
        const SectionTitle('New question'),
        UvButton('+ Add question', () => openEditor(context, 'doubts'), full: true),
      ],
    );
  }
}

/// `pages.timer`.
class TimerPage extends StatelessWidget {
  const TimerPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    final t = s.session.timer;
    final minutesToday = s.store.sessions.where((x) => x.date == today()).fold<int>(0, (a, x) => a + x.minutes);
    final width = MediaQuery.sizeOf(context).width;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Subhead('Focus timer', onBack: () => s.nav.go(P.study)),
        UvTabs(options: const ['Focus', 'Break'], active: t.mode, onSelect: t.choose),
        UvCard(
          padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 15),
          child: Column(
            children: [
              Text(t.mode == 'Focus' ? 'One task at a time.' : 'Take a little break.', style: UvText.p),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  t.clockText,
                  key: const Key('clock'),
                  style: TextStyle(
                    fontSize: (width * .13).clamp(56, 96),
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.06 * (width * .13).clamp(56, 96),
                    color: UvColors.indigo,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  UvButton(t.running ? 'Pause' : 'Start', t.toggle),
                  UvButton.secondary('Reset', t.reset),
                  UvButton.secondary('Duration', () => _custom(context)),
                ],
              ),
            ],
          ),
        ),
        const SectionTitle('Study statistics'),
        UvGrid(
          children: [
            MetricTile(title: 'Minutes today', value: minutesToday, tone: UvColors.sage),
            MetricTile(title: 'Sessions completed', value: s.store.sessions.length, tone: UvColors.lav),
          ],
        ),
      ],
    );
  }

  Future<void> _custom(BuildContext context) {
    final t = context.svc.session.timer;
    return showFormModal(
      context,
      title: 'Session duration',
      fields: const [FieldSpec('minutes', 'Minutes (1–180)', type: FieldType.number)],
      values: {'minutes': t.length},
      onSubmit: (v) async {
        final err = t.setCustom(v['minutes'] as String);
        if (err != null) toast(err);
        return err == null;
      },
    );
  }
}
