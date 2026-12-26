import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/nav.dart';
import '../../app/services.dart';
import '../../app/session_state.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/uv.dart';
import '../../data/models/models.dart';
import '../campus/campus_pages.dart' show ChoiceButton;
import '../common/rows.dart';
import '../common/stored_image.dart';
import '../editors/editors.dart';

/// `pages.more`.
class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    final nav = context.svc.nav;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const UvHero(title: 'More', subtitle: 'Everything beyond your classes.'),
        UvGrid(
          children: [
            Tile(
              title: 'Budget',
              desc: 'Manage your spending',
              icon: '◉',
              tone: UvColors.sage,
              onTap: () => nav.go(P.budget),
            ),
            Tile(
              title: 'Calculator',
              desc: 'Everyday calculations',
              icon: '＋',
              tone: UvColors.lav,
              onTap: () => nav.go(P.calculator),
            ),
            Tile(
              title: 'Mini-games',
              desc: 'Take a short break',
              icon: '♟\uFE0E',
              tone: UvColors.blue,
              onTap: () => nav.go(P.games),
            ),
            Tile(
              title: 'Bucket list',
              desc: 'Before graduation',
              icon: '✓',
              tone: UvColors.peach,
              onTap: () => nav.go(P.bucket),
            ),
            Tile(
              title: 'Campus memories',
              desc: 'Keep special moments',
              icon: '▧',
              tone: UvColors.yellow,
              onTap: () => nav.go(P.memories),
            ),
            Tile(
              title: 'My profile',
              desc: 'Personal details and backup',
              icon: '◉',
              tone: UvColors.lav,
              onTap: () => nav.go(P.profile),
            ),
          ],
        ),
      ],
    );
  }
}

// ───────────────────────────── budget ─────────────────────────────

/// `pages.budget`.
class BudgetPage extends StatelessWidget {
  const BudgetPage({super.key});

  void _shift(Nav nav, int step) {
    final p = nav.month.split('-').map(int.parse).toList();
    final d = DateTime(p[0], p[1] + step, 1);
    nav.set(() => nav.month = localDate(d).substring(0, 7));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    final nav = s.nav;
    final ex = s.store.expenses.where((x) => x.date.startsWith(nav.month)).toList();
    final spent = ex.fold<num>(0, (a, x) => a + x.amount);
    final budget = s.store.budgetFor(nav.month);
    final values = [
      for (final c in expenseCategories) ex.where((x) => x.category == c).fold<num>(0, (a, x) => a + x.amount),
    ];
    ex.sort((a, b) => b.date.compareTo(a.date));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Subhead('Budget', onBack: () => nav.go(P.more)),
        UvCard(
          child: Row(
            children: [
              UvButton.secondary('‹', () => _shift(nav, -1)),
              Expanded(
                child: Text(monthTitle(nav.month), textAlign: TextAlign.center, style: UvText.strong),
              ),
              UvButton.secondary('›', () => _shift(nav, 1)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        UvGrid(
          children: [
            _ValueTile(label: 'Remaining balance', value: money(budget - spent), tone: UvColors.sage),
            _ValueTile(label: 'Spent', value: money(spent), tone: UvColors.lav),
          ],
        ),
        UvCard(
          margin: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text('Monthly budget: ${money(budget)}', style: UvText.strong)),
                  UvButton.link('Edit', () => _budgetEdit(context)),
                ],
              ),
              ProgressBar(budget > 0 ? (spent / budget).toDouble() : 0),
              Small('${budget > 0 ? (spent / budget * 100).round() : 0}% of monthly budget spent'),
            ],
          ),
        ),
        const SectionTitle('Spending breakdown'),
        UvCard(
          child: Row(
            children: [
              SizedBox(
                width: 105,
                height: 105,
                child: _Donut(values: values, total: spent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  children: [
                    for (final (i, c) in expenseCategories.indexed)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Container(
                              width: 11,
                              height: 11,
                              decoration: BoxDecoration(color: chartColors[i], shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 8),
                            Expanded(child: Text(c, style: UvText.body.copyWith(fontSize: 14))),
                            Text(money(values[i]), style: UvText.strong.copyWith(fontSize: 14)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SectionTitle('Expenses'),
        UvList(
          children: [
            for (final x in ex)
              ItemRow(
                title: x.title,
                details: [
                  Small('${x.category} · ${fmtDate(x.date)}'),
                  Text(money(x.amount), style: UvText.strong),
                ],
                actions: modActions(context, 'expenses', x.id),
              ),
          ],
          empty: 'No expenses for this month.',
        ),
        const SectionTitle('Record spending'),
        UvButton('+ Add expense', () => openEditor(context, 'expenses'), full: true),
      ],
    );
  }

  Future<void> _budgetEdit(BuildContext context) {
    final s = context.svc;
    final month = s.nav.month;
    return showFormModal(
      context,
      title: 'Monthly budget',
      fields: const [FieldSpec('budget', 'Budget (PKR)', type: FieldType.number)],
      values: {'budget': s.store.budgetFor(month)},
      onSubmit: (v) async {
        final amount = num.tryParse((v['budget'] as String).trim()) ?? 0;
        final existing = s.store.budgetRow(month);
        await s.store.save(T.budgets, {...?existing?.m, 'month': month, 'amount': amount});
        toast('Budget updated');
        return true;
      },
    );
  }
}

/// Budget summary tile: small label above a large amount.
class _ValueTile extends StatelessWidget {
  const _ValueTile({required this.label, required this.value, required this.tone});
  final String label;
  final String value;
  final Color tone;
  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 98),
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(color: tone, borderRadius: BorderRadius.circular(UvRadius.card)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Small(label),
        const SizedBox(height: 8),
        Text(value, style: UvText.strong.copyWith(fontSize: 24.8)),
      ],
    ),
  );
}

/// `.chart` conic-gradient donut, starting at 12 o'clock.
class _Donut extends StatelessWidget {
  const _Donut({required this.values, required this.total});
  final List<num> values;
  final num total;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        CustomPaint(size: const Size.square(105), painter: _DonutPainter(values, total)),
        Container(
          width: 73.5,
          height: 73.5,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: UvColors.paper, shape: BoxShape.circle),
          child: Text(
            money(total),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.8, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.values, this.total);
  final List<num> values;
  final num total;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (total <= 0) {
      canvas.drawOval(rect, Paint()..color = UvColors.chartEmpty);
      return;
    }
    var start = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = values[i] / total * 2 * math.pi;
      if (sweep > 0) canvas.drawArc(rect, start, sweep, true, Paint()..color = chartColors[i]);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.total != total || old.values.toString() != values.toString();
}

// ───────────────────────────── calculator ─────────────────────────────

/// `pages.calculator`.
class CalculatorPage extends StatelessWidget {
  const CalculatorPage({super.key});

  static const _keys = [
    ('√', '√', 'op'),
    ('x²', 'x²', 'op'),
    ('^', '^', 'op'),
    ('History', 'History', 'op'),
    ('AC', 'AC', 'fn'),
    ('%', '%', 'fn'),
    ('DEL', '⌫', 'fn'),
    ('/', '÷', 'op'),
    ('7', '7', ''),
    ('8', '8', ''),
    ('9', '9', ''),
    ('*', '×', 'op'),
    ('4', '4', ''),
    ('5', '5', ''),
    ('6', '6', ''),
    ('-', '−', 'op'),
    ('1', '1', ''),
    ('2', '2', ''),
    ('3', '3', ''),
    ('+', '+', 'op'),
    ('(', '(', ''),
    ('0', '0', ''),
    ('.', '.', ''),
    (')', ')', ''),
  ];

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    final c = s.session.calc;
    Widget key(String k, String label, String cls) => _CalcKey(
      label: label,
      tone: cls == 'op'
          ? UvColors.sage
          : cls == 'fn'
          ? UvColors.lav
          : UvColors.calcKey,
      small: k == 'History',
      onTap: k == 'History' ? () => _history(context) : () => c.press(k),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Subhead('Calculator', onBack: () => s.nav.go(P.more)),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  constraints: const BoxConstraints(minHeight: 114),
                  padding: const EdgeInsets.all(23),
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(color: UvColors.calcDisplay, borderRadius: BorderRadius.circular(20)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(c.display, key: const Key('expr'), textAlign: TextAlign.right, style: UvText.p),
                      // An empty `<div class="result">` has no height in legacy.
                      if (c.result.isNotEmpty)
                        Text(
                          c.result,
                          key: const Key('result'),
                          textAlign: TextAlign.right,
                          style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800, letterSpacing: -1.6),
                        ),
                    ],
                  ),
                ),
                for (var r = 0; r < _keys.length; r += 4)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        for (var i = r; i < r + 4; i++) ...[
                          if (i > r) const SizedBox(width: 8),
                          Expanded(child: key(_keys[i].$1, _keys[i].$2, _keys[i].$3)),
                        ],
                      ],
                    ),
                  ),
                key('=', '=', 'fn'),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _history(BuildContext context) async {
    final c = context.svc.session.calc;
    await c.loadHistory();
    if (!context.mounted) return;
    await showInfoModal(
      context,
      title: 'Calculation history',
      body: UvList(
        children: [
          for (final h in c.history)
            ItemRow(
              title: h.expr,
              details: [Text('= ${h.result}', style: UvText.strong)],
            ),
        ],
        empty: 'No calculations yet.',
      ),
    );
  }
}

class _CalcKey extends StatelessWidget {
  const _CalcKey({required this.label, required this.tone, required this.onTap, this.small = false});
  final String label;
  final Color tone;
  final VoidCallback onTap;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: tone,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: SizedBox(
          height: 54,
          child: Center(
            child: Text(
              label,
              style: TextStyle(fontSize: small ? 14.4 : 23.2, fontWeight: FontWeight.w600, color: UvColors.ink),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────── games ─────────────────────────────

/// `pages.games`.
class GamesPage extends StatelessWidget {
  const GamesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    final g = s.session.games;
    if (g.game.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Subhead('Mini-games', onBack: () => s.nav.go(P.more)),
          UvGrid(
            children: [
              Tile(
                title: 'Tic-tac-toe',
                desc: 'Two players',
                icon: '×',
                tone: UvColors.lav,
                onTap: () => g.start('ttt'),
              ),
              Tile(
                title: 'Memory match',
                desc: 'Find pairs',
                icon: '✳',
                tone: UvColors.sage,
                onTap: () => g.start('memory'),
              ),
              Tile(
                title: 'Mini Sudoku',
                desc: '4 × 4 puzzle',
                icon: '▦',
                tone: UvColors.blue,
                onTap: () => g.start('sudoku'),
              ),
              Tile(
                title: 'Word scramble',
                desc: 'Unscramble words',
                icon: 'Aa',
                tone: UvColors.peach,
                onTap: () => g.start('word'),
              ),
              Tile(
                title: 'General knowledge',
                desc: 'Five quick questions',
                icon: '?',
                tone: UvColors.yellow,
                onTap: () => g.start('quiz'),
              ),
            ],
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Subhead(gameTitles[g.game]!, onBack: g.exit),
        switch (g.game) {
          'ttt' => _ticTacToe(g),
          'memory' => _memory(g),
          'sudoku' => const _Sudoku(),
          'word' => const _WordScramble(),
          _ => _quiz(g),
        },
      ],
    );
  }

  Widget _ticTacToe(Games g) => UvCard(
    child: Column(
      children: [
        Text(g.tttWinner.isNotEmpty ? g.tttWinner : "${g.tttTurn}'s turn", style: UvText.h2),
        _BoardGrid(
          columns: 3,
          maxWidth: 360,
          cells: [for (var i = 0; i < 9; i++) _Cell(text: g.ttt[i], onTap: () => g.tttPlay(i))],
        ),
        UvButton('New game', () => g.start('ttt')),
      ],
    ),
  );

  Widget _memory(Games g) => UvCard(
    child: Column(
      children: [
        Text(
          g.memoryMatched.length == g.memory.length
              ? 'All pairs matched!'
              : '${g.memoryMatched.length ~/ 2} of 6 pairs',
          style: UvText.h2,
        ),
        _BoardGrid(
          columns: 4,
          maxWidth: 400,
          cells: [
            for (var i = 0; i < g.memory.length; i++)
              _Cell(
                text: g.memoryOpen.contains(i) || g.memoryMatched.contains(i) ? g.memory[i] : '?',
                tone: g.memoryMatched.contains(i) ? UvColors.sage : UvColors.lav,
                onTap: () => g.memPlay(i),
              ),
          ],
        ),
        UvButton('New game', () => g.start('memory')),
      ],
    ),
  );

  Widget _quiz(Games g) {
    if (g.quizIndex >= quizzes.length) {
      return UvCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Score: ${g.quizScore}/${quizzes.length}', style: UvText.h2),
            const SizedBox(height: 10),
            UvButton('Play again', () => g.start('quiz')),
          ],
        ),
      );
    }
    final q = quizzes[g.quizIndex];
    return UvCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Small('Question ${g.quizIndex + 1} of ${quizzes.length}'),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(q.$1, style: UvText.h2),
          ),
          for (final (i, o) in q.$2.indexed)
            ChoiceButton(
              label: o,
              tone: g.quizAnswered == null
                  ? UvColors.lav
                  : i == q.$3
                  ? UvColors.sage
                  : g.quizAnswered == i
                  ? UvColors.peach
                  : UvColors.lav,
              onTap: () => g.answerQuiz(i),
            ),
          if (g.quizAnswered != null) UvButton('Next question', g.nextQuiz, full: true),
        ],
      ),
    );
  }
}

class _BoardGrid extends StatelessWidget {
  const _BoardGrid({required this.columns, required this.maxWidth, required this.cells});
  final int columns;
  final double maxWidth;
  final List<Widget> cells;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 18),
    child: Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: GridView.count(
          crossAxisCount: columns,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: cells,
        ),
      ),
    ),
  );
}

class _Cell extends StatelessWidget {
  const _Cell({required this.text, required this.onTap, this.tone = UvColors.lav});
  final String text;
  final VoidCallback onTap;
  final Color tone;
  @override
  Widget build(BuildContext context) => Material(
    color: tone,
    borderRadius: BorderRadius.circular(13),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: Center(
        child: Text(text, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
      ),
    ),
  );
}

class _Sudoku extends StatelessWidget {
  const _Sudoku();
  @override
  Widget build(BuildContext context) {
    final g = context.svc.session.games;
    return UvCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Fill 1–4 in every row, column and 2×2 box.', style: UvText.p),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 320),
                decoration: BoxDecoration(border: Border.all(color: UvColors.indigo, width: 2)),
                child: GridView.count(
                  crossAxisCount: 4,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (var i = 0; i < 16; i++)
                      Container(
                        decoration: BoxDecoration(
                          color: g.sudokuPuzzle[i] != 0 ? UvColors.lav : UvColors.paper,
                          border: Border.all(color: UvColors.sudokuBorder, width: .5),
                        ),
                        alignment: Alignment.center,
                        child: g.sudokuPuzzle[i] != 0
                            ? Text(
                                '${g.sudokuPuzzle[i]}',
                                style: const TextStyle(fontSize: 22.4, fontWeight: FontWeight.w800),
                              )
                            : TextField(
                                key: ValueKey('sudoku-$i-${g.sudokuPuzzle.hashCode}'),
                                textAlign: TextAlign.center,
                                keyboardType: TextInputType.number,
                                maxLength: 1,
                                style: const TextStyle(fontSize: 22.4),
                                decoration: const InputDecoration(
                                  counterText: '',
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  filled: false,
                                ),
                                onChanged: (v) => g.sudokuSet(i, v),
                              ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          UvButton(
            'Check',
            () => toast(g.sudokuSolved() ? 'Correct! Sudoku solved.' : 'Not quite; check each row, column and box.'),
            full: true,
          ),
        ],
      ),
    );
  }
}

class _WordScramble extends StatefulWidget {
  const _WordScramble();
  @override
  State<_WordScramble> createState() => _WordScrambleState();
}

class _WordScrambleState extends State<_WordScramble> {
  final c = TextEditingController();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = context.svc.session.games;
    return UvCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Unscramble', textAlign: TextAlign.center, style: UvText.h2),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              scrambleWords[g.wordIndex % scrambleWords.length].$1,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 36,
                fontWeight: FontWeight.w800,
                letterSpacing: -2,
                color: UvColors.indigo,
              ),
            ),
          ),
          TextField(
            controller: c,
            decoration: const InputDecoration(hintText: 'Your answer'),
          ),
          const SizedBox(height: 12),
          UvButton('Check', () {
            if (g.wordCheck(c.text)) {
              c.clear();
              toast('Correct!');
            } else {
              toast('Try again.');
            }
          }, full: true),
        ],
      ),
    );
  }
}

// ───────────────────────────── bucket list & memories ─────────────────────────────

/// `pages.bucket`.
class BucketPage extends StatelessWidget {
  const BucketPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Subhead('Bucket list', onBack: () => s.nav.go(P.more)),
        UvButton('+ Add experience', () => openEditor(context, 'bucket'), full: true),
        const SectionTitle('Before graduation'),
        UvList(
          children: [
            for (final x in s.store.bucket)
              ItemRow(
                title: x.title,
                done: x.done,
                leading: CheckBox(
                  done: x.done,
                  label: 'Complete goal',
                  onTap: () => toggleDone(context, T.bucket, x.id),
                ),
                details: [Small(x.details)],
                actions: modActions(context, 'bucket', x.id),
              ),
          ],
          empty: 'What would you like to experience before graduation?',
        ),
      ],
    );
  }
}

/// `pages.memories`.
class MemoriesPage extends StatelessWidget {
  const MemoriesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.svc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Subhead('Campus memories', onBack: () => s.nav.go(P.more)),
        UvButton('+ Add memory', () => openEditor(context, 'memories'), full: true),
        const SectionTitle('My album'),
        UvList(
          children: [
            for (final x in s.store.memories)
              UvCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (x.fileId != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 240),
                          child: StoredImage(x.fileId!, photo: false),
                        ),
                      ),
                    Text(x.title, style: UvText.h2),
                    Small(fmtDate(x.date)),
                    Text(x.caption, style: UvText.p),
                    Wrap10(
                      children: [
                        ...modActions(context, 'memories', x.id),
                        if (x.fileId != null) MiniButton('Open', () => s.files.open(x.fileId)),
                      ],
                    ),
                  ],
                ),
              ),
          ],
          empty: 'Save a photo or special moment.',
        ),
      ],
    );
  }
}
