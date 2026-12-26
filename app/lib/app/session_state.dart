import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../core/utils/format.dart';
import '../core/widgets/dialogs.dart';
import '../data/models/models.dart';
import '../data/store.dart';

/// Screen state that survives navigation, like the globals in app.js:
/// focus timer, calculator and mini-games.
class SessionState extends ChangeNotifier {
  SessionState(this.store) {
    timer = FocusTimer(this);
    calc = Calculator(this);
    games = Games(this);
  }

  final AppStore store;
  late final FocusTimer timer;
  late final Calculator calc;
  late final Games games;

  void changed() => notifyListeners();
}

// ───────────────────────────── focus timer ─────────────────────────────

/// Pomodoro timer (`timerSeconds, timerLength, timerEnd, timerMode,
/// timerRunning` and `updateClock()` in app.js). Uses wall-clock end time so
/// it stays correct if the app is backgrounded.
class FocusTimer {
  FocusTimer(this._s);
  final SessionState _s;

  int seconds = 25 * 60;
  int length = 25;
  String mode = 'Focus';
  bool running = false;
  DateTime? _end;
  Timer? _tick;

  String get clockText => '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';

  void choose(String m) {
    mode = m;
    length = m == 'Focus' ? 25 : 5;
    seconds = length * 60;
    _stop();
    _s.changed();
  }

  void toggle() {
    if (running) {
      _update();
      _stop();
    } else {
      if (seconds == 0) seconds = length * 60;
      _end = clock().add(Duration(seconds: seconds));
      running = true;
      _tick = Timer.periodic(const Duration(milliseconds: 250), (_) => _update());
    }
    _s.changed();
  }

  void reset() {
    _stop();
    seconds = length * 60;
    _s.changed();
  }

  /// `timerCustom()`: returns an error message or null.
  String? setCustom(String raw) {
    final n = num.tryParse(raw.trim());
    if (n == null || n != n.roundToDouble() || n < 1 || n > 180) return 'Choose 1–180 whole minutes.';
    length = n.toInt();
    seconds = length * 60;
    _stop();
    _s.changed();
    return null;
  }

  void _update() {
    if (!running || _end == null) return;
    final left = (_end!.difference(clock()).inMilliseconds / 1000).ceil();
    seconds = math.max(0, left);
    if (seconds == 0) {
      _stop();
      if (mode == 'Focus') {
        unawaited(_s.store.save(T.sessions, {'session_date': today(), 'minutes': length}));
      }
      toast(mode == 'Focus' ? 'Focus session complete!' : 'Break complete!');
    }
    _s.changed();
  }

  /// Exposed for tests: advance the clock and process a tick.
  @visibleForTesting
  void tick() => _update();

  void _stop() {
    running = false;
    _tick?.cancel();
    _tick = null;
  }
}

// ───────────────────────────── calculator ─────────────────────────────

/// Calculator (`expr, result, calcDone, calc(k), arithmetic(s)` in app.js).
class Calculator {
  Calculator(this._s);
  final SessionState _s;

  String expr = '';
  String result = '';
  bool done = false;
  List<({String expr, String result})> history = [];
  bool _loaded = false;

  String get display => expr.isEmpty ? '0' : expr.replaceAll('*', '×').replaceAll('/', '÷');

  /// History is device-local (it was a convenience list in the web app).
  Future<void> loadHistory() async {
    if (_loaded) return;
    _loaded = true;
    final raw = await _s.store.db.getMeta('calc_history');
    if (raw != null) {
      history = (jsonDecode(raw) as List)
          .map((e) => (expr: e['expr'] as String, result: e['result'] as String))
          .toList();
    }
  }

  void press(String k) {
    if (k == 'AC') {
      expr = '';
      result = '';
      done = false;
    } else if (k == 'DEL') {
      if (expr.isNotEmpty) expr = expr.substring(0, expr.length - 1);
      result = '';
      done = false;
    } else if (k == '=') {
      try {
        result = jsNum(evaluate(expr));
        history.insert(0, (expr: expr, result: result));
        if (history.length > 30) history = history.sublist(0, 30);
        unawaited(
          _s.store.db.setMeta(
            'calc_history',
            jsonEncode([
              for (final h in history) {'expr': h.expr, 'result': h.result},
            ]),
          ),
        );
      } catch (_) {
        result = 'Error';
      }
      done = true;
    } else if (k == 'x²') {
      expr = '${expr.isNotEmpty ? '($expr)' : '0'}^2';
      done = false;
    } else {
      if (done) {
        expr = ('+-*/^%'.contains(k) && result != 'Error') ? result : '';
        result = '';
        done = false;
      }
      expr += k;
    }
    _s.changed();
  }

  /// Recursive-descent parser identical to `arithmetic(s)`: + − × ÷ ^ % √ ( ).
  static num evaluate(String s) {
    final tokens = RegExp(
      r'\d*\.?\d+(?:e[+\-]?\d+)?|[+\-*/^()%√]',
      caseSensitive: false,
    ).allMatches(s).map((m) => m.group(0)!).toList();
    if (tokens.join() != s) throw const FormatException('Invalid input');
    var i = 0;
    late num Function() plus;
    num atom() {
      final t = i < tokens.length ? tokens[i++] : null;
      num v;
      if (t == '-') {
        v = -atom();
      } else if (t == '+') {
        v = atom();
      } else if (t == '√') {
        v = math.sqrt(atom());
      } else if (t == '(') {
        v = plus();
        if (i >= tokens.length || tokens[i++] != ')') throw const FormatException('Missing parenthesis');
      } else if (t != null && RegExp(r'^(?:\d*\.)?\d+(?:e[+\-]?\d+)?$', caseSensitive: false).hasMatch(t)) {
        v = double.parse(t);
      } else {
        throw const FormatException('Invalid expression');
      }
      while (i < tokens.length && tokens[i] == '%') {
        i++;
        v /= 100;
      }
      return v;
    }

    num power() {
      var a = atom();
      if (i < tokens.length && tokens[i] == '^') {
        i++;
        a = math.pow(a, power());
      }
      return a;
    }

    num mul() {
      var a = power();
      while (i < tokens.length && (tokens[i] == '*' || tokens[i] == '/')) {
        final t = tokens[i++];
        final b = power();
        a = t == '*' ? a * b : a / b;
      }
      return a;
    }

    plus = () {
      var a = mul();
      while (i < tokens.length && (tokens[i] == '+' || tokens[i] == '-')) {
        final t = tokens[i++];
        final b = mul();
        a = t == '+' ? a + b : a - b;
      }
      return a;
    };
    final v = plus();
    if (i != tokens.length || !v.isFinite) throw const FormatException('Invalid calculation');
    // Number(v.toPrecision(12))
    return double.parse(v.toStringAsPrecision(12));
  }
}

// ───────────────────────────── mini-games ─────────────────────────────

const gameTitles = {
  'ttt': 'Tic-tac-toe',
  'memory': 'Memory match',
  'sudoku': 'Mini Sudoku',
  'word': 'Word scramble',
  'quiz': 'General knowledge',
};

const scrambleWords = [
  ('TDUYS', 'STUDY'),
  ('ETNO', 'NOTE'),
  ('LACSS', 'CLASS'),
  ('XAME', 'EXAM'),
  ('RILBARY', 'LIBRARY'),
];

const quizzes = [
  ('Which planet is known as the Red Planet?', ['Earth', 'Mars', 'Venus', 'Saturn'], 1),
  ('What is the largest ocean?', ['Pacific', 'Indian', 'Atlantic', 'Arctic'], 0),
  ('How many sides does a hexagon have?', ['Four', 'Five', 'Six', 'Eight'], 2),
  ('Which gas do plants absorb during photosynthesis?', ['Oxygen', 'Nitrogen', 'Helium', 'Carbon dioxide'], 3),
  ('What is 12 × 8?', ['84', '96', '92', '108'], 1),
];

/// The five mini-games from app.js, same rules and content.
class Games {
  Games(this._s);
  final SessionState _s;
  final _rand = math.Random();

  String game = '';

  // Tic-tac-toe
  List<String> ttt = List.filled(9, '');
  String tttTurn = 'X';
  String tttWinner = '';

  // Memory
  List<String> memory = [];
  List<int> memoryOpen = [];
  List<int> memoryMatched = [];
  bool memoryLock = false;

  // Sudoku
  static const _solution = [1, 2, 3, 4, 3, 4, 1, 2, 2, 1, 4, 3, 4, 3, 2, 1];
  static const _givens = [0, 3, 5, 6, 9, 10, 12, 15];
  List<int> sudokuPuzzle = [];
  List<int> sudokuVals = [];

  // Word scramble / quiz
  int wordIndex = 0;
  int quizIndex = 0;
  int quizScore = 0;
  int? quizAnswered;

  void start(String g) {
    game = g;
    switch (g) {
      case 'ttt':
        ttt = List.filled(9, '');
        tttTurn = 'X';
        tttWinner = '';
      case 'memory':
        memory = (['🌿', '🌿', '📘', '📘', '☀️', '☀️', '🍑', '🍑', '⭐', '⭐', '☕', '☕']..shuffle(_rand));
        memoryOpen = [];
        memoryMatched = [];
        memoryLock = false;
      case 'sudoku':
        sudokuPuzzle = [for (var i = 0; i < 16; i++) _givens.contains(i) ? _solution[i] : 0];
        sudokuVals = List.of(sudokuPuzzle);
      case 'quiz':
        quizIndex = 0;
        quizScore = 0;
        quizAnswered = null;
    }
    _s.changed();
  }

  void exit() {
    game = '';
    _s.changed();
  }

  static const _lines = [
    [0, 1, 2],
    [3, 4, 5],
    [6, 7, 8],
    [0, 3, 6],
    [1, 4, 7],
    [2, 5, 8],
    [0, 4, 8],
    [2, 4, 6],
  ];

  void tttPlay(int i) {
    if (ttt[i].isNotEmpty || tttWinner.isNotEmpty) return;
    ttt[i] = tttTurn;
    if (_lines.any((l) => l.every((j) => ttt[j] == tttTurn))) {
      tttWinner = '$tttTurn wins!';
    } else if (ttt.every((c) => c.isNotEmpty)) {
      tttWinner = 'Draw!';
    } else {
      tttTurn = tttTurn == 'X' ? 'O' : 'X';
    }
    _s.changed();
  }

  void memPlay(int i) {
    if (memoryLock || memoryMatched.contains(i) || memoryOpen.contains(i)) return;
    memoryOpen.add(i);
    _s.changed();
    if (memoryOpen.length == 2) {
      final a = memoryOpen[0], b = memoryOpen[1];
      if (memory[a] == memory[b]) {
        memoryMatched.addAll([a, b]);
        memoryOpen = [];
        _s.changed();
      } else {
        memoryLock = true;
        Timer(const Duration(milliseconds: 800), () {
          memoryOpen = [];
          memoryLock = false;
          _s.changed();
        });
      }
    }
  }

  void sudokuSet(int i, String v) => sudokuVals[i] = int.tryParse(v) ?? 0;

  /// `sudokuCheck()`.
  bool sudokuSolved() {
    final checks = <List<int>>[];
    for (var i = 0; i < 4; i++) {
      checks.add([for (var j = 0; j < 4; j++) 4 * i + j]);
      checks.add([for (var j = 0; j < 4; j++) 4 * j + i]);
    }
    for (final r in [0, 2]) {
      for (final c in [0, 2]) {
        checks.add([r * 4 + c, r * 4 + c + 1, (r + 1) * 4 + c, (r + 1) * 4 + c + 1]);
      }
    }
    return checks.every(
      (l) => l.map((i) => sudokuVals[i]).toSet().length == 4 && l.every((i) => [1, 2, 3, 4].contains(sudokuVals[i])),
    );
  }

  bool wordCheck(String answer) {
    if (answer.trim().toUpperCase() == scrambleWords[wordIndex % scrambleWords.length].$2) {
      wordIndex++;
      _s.changed();
      return true;
    }
    return false;
  }

  void answerQuiz(int i) {
    if (quizAnswered != null) return;
    quizAnswered = i;
    if (i == quizzes[quizIndex].$3) quizScore++;
    _s.changed();
  }

  void nextQuiz() {
    quizIndex++;
    quizAnswered = null;
    _s.changed();
  }
}
