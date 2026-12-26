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
import '../planner/planner_pages.dart';

/// `pages.campus` (server-mode version with "University updates").
class CampusPage extends StatelessWidget {
  const CampusPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    final nav = s.nav;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const UvHero(title: 'Campus', subtitle: 'Organize your university connections.'),
        UvGrid(
          children: [
            Tile(
              title: 'Study groups',
              desc: 'Plan shared sessions',
              icon: '♧',
              tone: UvColors.lav,
              onTap: () => nav.go(P.groups),
            ),
            Tile(
              title: 'Shared notes',
              desc: 'Prepare notes to share',
              icon: '▤',
              tone: UvColors.sage,
              onTap: () => nav.go(P.shared),
            ),
            Tile(
              title: 'Events',
              desc: 'University calendar',
              icon: '▦',
              tone: UvColors.peach,
              onTap: () => nav.go(P.events),
            ),
            Tile(
              title: 'Class polls',
              desc: 'Record votes',
              icon: '▥',
              tone: UvColors.blue,
              onTap: () => nav.go(P.polls),
            ),
            Tile(
              title: 'Lost & found',
              desc: 'Record campus items',
              icon: '⌕',
              tone: UvColors.yellow,
              onTap: () => nav.go(P.lost),
            ),
            Tile(
              title: 'Friends',
              desc: 'Your contacts',
              icon: '◉',
              tone: UvColors.lav,
              onTap: () => nav.go(P.friends),
            ),
          ],
        ),
        SectionTitle('Upcoming events', onAction: () => nav.go(P.events)),
        UvList(
          children: [
            for (final e in s.store.events)
              ItemRow(
                title: e.title,
                details: [Small('${fmtDate(e.date)} · ${e.location}')],
                actions: modActions(context, 'events', e.id),
              ),
          ],
          empty: 'Add an upcoming university event.',
        ),
        const SectionTitle('University updates'),
        UvList(
          children: [
            for (final x in s.feed.items)
              ItemRow(
                title: x.title,
                details: [Small(x.kind), Article(x.summary)],
                actions: [if (x.hasFile) UvButton.secondary('Download', () => s.feed.openShared(x))],
              ),
          ],
          empty: 'No shared updates yet.',
        ),
        const Notice(
          'Your campus feed uses the university in your profile. '
          'Only content you explicitly share is visible to students at your university.',
        ),
      ],
    );
  }
}

/// An entry of `genericPage()`.
class _Entry {
  _Entry(this.id, this.title, {this.meta = const [], this.members = '', this.details = ''});
  final String id;
  final String title;
  final List<String> meta;
  final String members;
  final String details;
}

/// `genericPage(c, title, desc)`.
class _GenericPage extends StatelessWidget {
  const _GenericPage({required this.collection, required this.title, this.desc, required this.entries, this.extra});
  final String collection;
  final String title;
  final String? desc;
  final List<_Entry> entries;
  final List<Widget>? extra;

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Subhead(title, onBack: () => s.nav.go(P.campus)),
        if (desc != null) Notice(desc!),
        UvButton('+ Add ${editors[collection]!.title}', () => openEditor(context, collection), full: true),
        const SectionTitle('Your entries'),
        UvList(
          children: [
            for (final x in entries)
              ItemRow(
                title: x.title,
                details: [
                  Small(x.meta.where((m) => m.isNotEmpty).join(' · ')),
                  if (x.members.isNotEmpty) Text(x.members, style: UvText.p),
                  if (x.details.isNotEmpty) Article(x.details),
                ],
                actions: modActions(context, collection, x.id),
              ),
          ],
          empty: 'No entries yet.',
        ),
        ...?extra,
      ],
    );
  }
}

/// `pages.events` (+ "Publish event").
class EventsPage extends StatelessWidget {
  const EventsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final events = context.svc.store.events;
    return _GenericPage(
      collection: 'events',
      title: 'Campus events',
      entries: [
        for (final e in events) _Entry(e.id, e.title, meta: [fmtDate(e.date), e.location], details: e.details),
      ],
      extra: events.isEmpty
          ? null
          : [
              const SectionTitle('Publish event'),
              UvList(
                children: [
                  for (final e in events)
                    ItemRow(
                      title: e.title,
                      details: [Small(fmtDate(e.date))],
                      actions: [UvButton.secondary('Publish', () => publishEntry(context, 'events', e.m))],
                    ),
                ],
              ),
            ],
    );
  }
}

/// `pages.groups`.
class GroupsPage extends StatelessWidget {
  const GroupsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final st = context.svc.store;
    return _GenericPage(
      collection: 'groups',
      title: 'Study groups',
      desc: 'Plan sessions and assign tasks locally.',
      entries: [
        for (final g in st.groups)
          _Entry(
            g.id,
            g.title,
            meta: [if (g.date != null) fmtDate(g.date), if (g.subjectId != null) st.subjectName(g.subjectId)],
            members: g.members,
            details: g.details,
          ),
      ],
    );
  }
}

/// `pages.friends`.
class FriendsPage extends StatelessWidget {
  const FriendsPage({super.key});
  @override
  Widget build(BuildContext context) {
    return _GenericPage(
      collection: 'friends',
      title: 'Friends',
      desc: 'Keep a personal contact list; live friend accounts are not connected.',
      entries: [for (final f in context.svc.store.friends) _Entry(f.id, f.name, details: f.details)],
    );
  }
}

/// `pages.lost` (upgrade.js version with photos, status and sharing).
class LostPage extends StatelessWidget {
  const LostPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Subhead('Lost & found', onBack: () => s.nav.go(P.campus)),
        UvButton('+ Add lost or found item', () => openEditor(context, 'lost'), full: true),
        const SectionTitle('Your listings'),
        UvList(
          children: [
            for (final x in s.store.lost)
              UvCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(x.title, style: UvText.h2)),
                        UvChip(x.status),
                      ],
                    ),
                    if (x.fileId != null) StoredImage(x.fileId!),
                    const SizedBox(height: 6),
                    Text('${x.location} · ${fmtDate(x.date)}', style: UvText.p),
                    Article(x.details),
                    if (x.contact.isNotEmpty) Small(x.contact),
                    Wrap10(
                      top: 12,
                      children: [
                        if (x.status != 'Recovered')
                          UvButton.secondary('Mark recovered', () async {
                            await s.store.save(T.lost, {...x.m, 'status': 'Recovered'});
                            toast('Marked recovered');
                          }),
                        ...modActions(context, 'lost', x.id),
                        UvButton.secondary('Share with university', () => publishEntry(context, 'lost', x.m)),
                      ],
                    ),
                  ],
                ),
              ),
          ],
          empty: 'No listings yet.',
        ),
      ],
    );
  }
}

/// `pages.shared` (+ "Share with your university").
class SharedPage extends StatelessWidget {
  const SharedPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    final st = s.store;
    final withFiles = st.notes.where((n) => n.fileId != null && st.file(n.fileId) != null).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Subhead('Share notes', onBack: () => s.nav.go(P.campus)),
        const Notice(
          'Share a file using your phone’s share menu. '
          'If the device doesn’t support file sharing, the file downloads instead.',
        ),
        UvList(
          children: [
            for (final n in withFiles)
              ItemRow(
                title: n.title,
                details: [Small(st.file(n.fileId)!.name)],
                actions: [UvButton.secondary('Share', () => s.files.share(n.fileId))],
              ),
          ],
          empty: 'Upload notes before sharing.',
        ),
        const SectionTitle('Your files'),
        UvButton('Go to notes', () => s.nav.go(P.notes), full: true),
        if (st.notes.isNotEmpty) ...[
          const SectionTitle('Share with your university'),
          UvList(
            children: [
              for (final n in st.notes)
                ItemRow(
                  title: n.title,
                  details: [Small(st.file(n.fileId)?.name ?? 'Text note')],
                  actions: [UvButton.secondary('Publish', () => publishEntry(context, 'notes', n.m))],
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// `pages.polls` — private polls with manually recorded votes.
class PollsPage extends StatelessWidget {
  const PollsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Subhead('Class polls', onBack: () => s.nav.go(P.campus)),
        const Notice('Record votes manually. These are private polls, not live online voting.'),
        UvButton('+ Add poll', () => openEditor(context, 'polls'), full: true),
        const SectionTitle('Polls'),
        UvList(
          children: [
            for (final p in s.store.polls)
              UvCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(p.title, style: UvText.h2)),
                        ...modActions(context, 'polls', p.id).expand((w) => [const SizedBox(width: 6), w]),
                      ],
                    ),
                    for (final (i, o) in p.options.indexed)
                      ChoiceButton(
                        label: o,
                        trailing: '${p.votesFor(i)} votes +',
                        onTap: () => s.store.save(T.polls, {
                          ...p.m,
                          'votes': {...p.votes, '$i': p.votesFor(i) + 1},
                        }),
                      ),
                  ],
                ),
              ),
          ],
          empty: 'Create your first poll.',
        ),
      ],
    );
  }
}

/// `.game-choice` — full-width lavender option button (polls, quiz).
class ChoiceButton extends StatelessWidget {
  const ChoiceButton({super.key, required this.label, this.trailing, this.onTap, this.tone = UvColors.lav});
  final String label;
  final String? trailing;
  final VoidCallback? onTap;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Material(
        color: tone,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(fontWeight: FontWeight.w600, color: UvColors.ink),
                  ),
                ),
                if (trailing != null)
                  Text(
                    trailing!,
                    style: const TextStyle(fontWeight: FontWeight.w600, color: UvColors.ink),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
