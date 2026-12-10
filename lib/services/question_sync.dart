import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/models.dart';
import '../data/question_bank.dart';
import 'backend.dart';

/// Keeps the question bank in step with the server's `questions` table.
///
/// The phone starts from the questions built into the app. Rows downloaded
/// from the server are cached and laid over them: a row replaces the
/// built-in question with the same id, adds a new one, or removes it when
/// the row is retired (`active` false). Each refresh downloads only the rows
/// changed since the newest change already seen, so it is cheap to run on
/// every sync and the questions keep working offline.
class QuestionSync {
  QuestionSync({required this.backend, required this.prefs});

  final ArenaBackend backend;
  final SharedPreferences prefs;

  static const cacheKey = 'questions.v1';

  /// Each refresh looks this far back again, for a change that was saved
  /// while the previous download was running.
  static const overlap = Duration(minutes: 5);

  /// Downloaded rows by id, kept as the server sent them so that a later
  /// app version can use rows this one cannot (e.g. a new subject).
  final Map<String, Map<String, dynamic>> _rows = {};

  /// Time of the newest change downloaded.
  DateTime? _newest;

  /// Loads the cached rows and puts the questions in use. A corrupt cache
  /// is dropped; the next refresh downloads everything again.
  void load() {
    _rows.clear();
    _newest = null;
    final raw = prefs.getString(cacheKey);
    if (raw != null) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        for (final r in j['rows'] as List) {
          final row = Map<String, dynamic>.from(r as Map);
          _rows[row['id'] as String] = row;
        }
        _newest = DateTime.parse(j['newest'] as String);
      } catch (_) {
        _rows.clear();
        _newest = null;
      }
    }
    _apply();
  }

  /// Downloads changed rows. Returns true when the questions in use
  /// changed. Throws when the server can't be reached.
  Future<bool> refresh() async {
    final rows = await backend.fetchQuestions(
      since: _newest?.subtract(overlap),
    );
    var changed = false;
    for (final row in rows) {
      final id = row['id'];
      final time = DateTime.tryParse('${row['updated_at']}');
      if (id is! String || time == null) continue;
      final old = _rows[id];
      if (old == null || jsonEncode(old) != jsonEncode(row)) changed = true;
      _rows[id] = row;
      if (_newest == null || time.isAfter(_newest!)) _newest = time;
    }
    if (!changed) return false;
    await prefs.setString(
      cacheKey,
      jsonEncode({
        'newest': _newest!.toUtc().toIso8601String(),
        'rows': _rows.values.toList(),
      }),
    );
    _apply();
    return true;
  }

  void _apply() {
    final byId = {for (final q in bundledQuestions) q.id: q};
    for (final row in _rows.values) {
      final id = row['id'] as String;
      if (row['active'] == false) {
        byId.remove(id);
      } else if (questionFromRow(row) case final q?) {
        byId[id] = q;
      }
      // A row this version can't use leaves the built-in question alone.
    }
    useQuestions(byId.values.toList());
  }
}

/// A question from a `questions` table row, or null when the row is not a
/// usable question for this version of the app.
Question? questionFromRow(Map<String, dynamic> row) {
  try {
    final subject = Subject.values.asNameMap()[row['subject']];
    final options = List<String>.from(row['options'] as List);
    final answer = (row['answer_index'] as num).toInt();
    final prompt = row['prompt'] as String;
    final explanation = row['explanation'] as String;
    if (subject == null ||
        options.length != 4 ||
        options.any((o) => o.trim().isEmpty) ||
        options.map((o) => o.trim().toLowerCase()).toSet().length != 4 ||
        answer < 0 ||
        answer > 3 ||
        prompt.trim().isEmpty ||
        explanation.trim().isEmpty) {
      return null;
    }
    return Question(
      id: row['id'] as String,
      subject: subject,
      topics: List<String>.from(row['topics'] as List? ?? const []),
      prompt: prompt,
      options: options,
      answerIndex: answer,
      explanation: explanation,
      tip: row['tip'] as String? ?? '',
      difficulty: Difficulty.values.asNameMap()[row['difficulty']],
    );
  } catch (_) {
    return null;
  }
}
