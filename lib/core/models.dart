import 'dart:convert';
import 'dart:math' as math;

/// The BGCSE subjects that have questions in the app. Enum names are
/// stored in saved progress (e.g. `learn_history`) and accepted by the server
/// as `learn_<name>`, so they never change; [label] and [bgcseId] follow the
/// BEC subject list (`examSubjects` and the `subjects` table).
enum Subject {
  math('Mathematics', 'mathematics', 0xFF6255E8),
  science('Science Double Award', 'science_double', 0xFF36B99A),
  english('English Language', 'english', 0xFFF27679),
  geography('Geography', 'geography', 0xFF4C9BE8),
  history('Social Studies', 'social_studies', 0xFFF5B942),
  scienceSingle('Science Single Award', 'science_single', 0xFF2FA58A),
  chemistry('Chemistry', 'chemistry', 0xFF9B6BE0),
  physics('Physics', 'physics', 0xFF3F7FD6),
  biology('Biology', 'biology', 0xFF4CAF6A),
  socialBiology('Human & Social Biology', 'human_social_biology', 0xFFE0708F),
  computerStudies('Computer Studies', 'computer_studies', 0xFF5A6ACF),
  commerce('Commerce', 'commerce', 0xFFE8904C),
  accounting('Accounting', 'accounting', 0xFF2E9CB0),
  businessStudies('Business Studies', 'business_studies', 0xFFD9A43B);

  /// Subjects every student meets, used for the Daily Challenge and duels so
  /// that everyone gets a fair, shared set of questions.
  static const general = [math, science, english, geography, history];

  const Subject(this.label, this.bgcseId, this.colorValue);
  final String label;

  /// Id of this subject in the database `subjects` table.
  final String bgcseId;
  final int colorValue;
}

enum Difficulty { easy, medium, hard }

/// The key for a question answered by typing rather than picking. Marking
/// must stay the same as `mark_typed()` in supabase/mastery.sql, which
/// marks the same answer on the server.
class TypedAnswer {
  /// A number, right within [tolerance]. Units may be typed or left out.
  const TypedAnswer.numeric(double this.value, {this.tolerance = 0, this.units})
    : accepted = const [];

  /// A word or phrase from [accepted], ignoring case, spacing, punctuation
  /// and a leading "a", "an" or "the".
  const TypedAnswer.short(this.accepted)
    : value = null,
      tolerance = 0,
      units = null;

  final double? value;
  final double tolerance;
  final String? units;
  final List<String> accepted;

  bool get isNumeric => value != null;

  /// What the answer panel shows as the right answer.
  String get display => isNumeric
      ? '${_plain(value!)}${units == null ? '' : ' $units'}'
      : accepted.first;

  bool accepts(String input) {
    if (isNumeric) {
      final n = parseNumber(input);
      return n != null &&
          (n - value!).abs() <= tolerance + 1e-9 * (1 + value!.abs());
    }
    final tight = compact(input);
    final said = normaliseText(input);
    if (said.isEmpty || tight.isEmpty) return false;
    final words = said.split(' ').length;
    final hedged = RegExp(r'\bor\b').hasMatch(said);
    for (final a in accepted) {
      if (compact(a) case final k when k.isNotEmpty && k == tight) {
        return true;
      }
      // Wording only for word answers: dropping brackets and spacing would
      // make "(x+3)(x+4)" look like "x+3x+4".
      if (_mathy.hasMatch(a)) continue;
      final key = normaliseText(a);
      if (key.isEmpty) continue;
      if (said == key) return true;
      // A short sentence around a worded key also counts ("they are poor
      // conductors of heat"), but not a list of guesses ("x or y").
      // shortcut: phrase matching, not meaning; explain-type items need
      // a teacher-written list or later a rubric marker.
      if (!hedged &&
          RegExp('[a-z]').hasMatch(key) &&
          words <= key.split(' ').length + 3 &&
          ' $said '.contains(' $key ')) {
        return true;
      }
    }
    return false;
  }

  static final _mathy = RegExp(
    '[()+*/\u00d7\u00f7=^\u221a<>\u2264\u2265\u00b1$_sup\u207b]',
  );

  static const _vulgar = {
    '\u00bd': ' 1/2',
    '\u2153': ' 1/3',
    '\u2154': ' 2/3',
    '\u00bc': ' 1/4',
    '\u00be': ' 3/4',
    '\u2155': ' 1/5',
    '\u2156': ' 2/5',
    '\u2157': ' 3/5',
    '\u2158': ' 4/5',
    '\u2159': ' 1/6',
    '\u215a': ' 5/6',
    '\u215b': ' 1/8',
  };

  /// A maths-friendly form: brackets kept, spaces dropped except between
  /// digits ("3 1/2" is not "31/2"), "*" as "×", "sqrt" as "√", "x²" as
  /// "x^2", "½" as " 1/2", and no leading "x =".
  static String compact(String s) {
    var t = s
        .toLowerCase()
        .replaceAll(RegExp('[\u2212\u2013\u2014]'), '-')
        .replaceAll('*', '\u00d7')
        .replaceAll('sqrt', '\u221a')
        .replaceAll('\u2044', '/');
    _vulgar.forEach((k, v) => t = t.replaceAll(k, v));
    t = t
        .replaceAllMapped(
          RegExp('[$_sup\u207b]+'),
          (m) => '^${m[0]!.split('').map((c) => _superscripts[c]).join()}',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .replaceAll(RegExp(r' (?!\d)|(?<!\d) '), '')
        .replaceFirst(RegExp(r'\.$'), '')
        .replaceFirst(RegExp('^[a-z]='), '');
    return t;
  }

  static String _plain(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  /// Lower case, one dash style, no punctuation, single spaces, and no
  /// leading article.
  static String normaliseText(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[\u2212\u2013\u2014]'), '-')
      .replaceAll(RegExp('[.,;:!?\'"()]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .replaceFirst(RegExp(r'^(a|an|the) '), '');

  static const _sup =
      '\u2070\u00b9\u00b2\u00b3\u2074\u2075\u2076\u2077\u2078\u2079';

  static const _superscripts = {
    '\u2070': '0',
    '\u00b9': '1',
    '\u00b2': '2',
    '\u00b3': '3',
    '\u2074': '4',
    '\u2075': '5',
    '\u2076': '6',
    '\u2077': '7',
    '\u2078': '8',
    '\u2079': '9',
    '\u207b': '-',
  };

  /// The number typed in [input], or null. Accepts thousands separators
  /// ("6 000", "6,000"), any minus sign, a fraction ("3/4"), standard form
  /// ("7.2 x 10^-4", "7.2×10⁻⁴"), a prefix such as "P" or "x =", and any
  /// units after the number ("2.5 hours", "12 cm²"): the bank's mark schemes
  /// don't require units. Two answers ("5 or 6") are not a number.
  static double? parseNumber(String input) {
    final lower = input.toLowerCase();
    if (RegExp(r'\b(or|and)\b').hasMatch(lower)) return null;
    final s = lower
        .replaceAll(RegExp('[\u2212\u2013\u2014]'), '-')
        .replaceAll(RegExp(r'[\s,]'), '')
        .replaceFirst(RegExp(r'\.$'), '')
        .replaceFirst(RegExp(r'^[a-z$£=]+'), '');
    final m = RegExp(
      '^(?:([-+]?\\d+)/(\\d+)|([-+]?(?:\\d+\\.?\\d*|\\.\\d+))'
      '(?:(?:x|\u00d7|\\*)10(?:\\^([-+]?\\d+)|(\u207b?[$_sup]+)))?)(.*)\$',
    ).firstMatch(s);
    if (m == null) return null;
    final rest = m[6]!;
    if (rest.isNotEmpty &&
        (!RegExp('^[a-z°%\$µμ][a-z0-9°%\$/µμ^\\-$_sup\u207b]*\$')
                .hasMatch(rest) ||
            RegExp(r'\d\d|^(or|and)').hasMatch(rest))) {
      return null;
    }
    if (m[1] != null) {
      final d = double.parse(m[2]!);
      return d == 0 ? null : double.parse(m[1]!) / d;
    }
    final base = double.parse(m[3]!);
    final exp = m[4] ?? m[5]?.split('').map((c) => _superscripts[c]).join();
    if (exp == null) return base;
    final e = int.parse(exp);
    return e.abs() > 300 ? null : base * math.pow(10, e);
  }
}

/// A question. Multiple choice unless [typed] is set; then [options] is
/// empty and the student types the answer. Every question carries an
/// explanation, and most a study tip, so wrong answers become a learning
/// moment.
class Question {
  const Question({
    required this.id,
    required this.subject,
    required this.prompt,
    this.options = const [],
    this.answerIndex = -1,
    this.typed,
    required this.explanation,
    this.tip = '',
    this.difficulty,
    required this.topics,
  });

  final String id;
  final Subject subject;

  /// Syllabus topics this question tests (`SyllabusTopic.id`). A question can
  /// serve several syllabi: a cell question is tagged in Science, Biology and
  /// Human & Social Biology. Empty means it is not in any BEC syllabus.
  final List<String> topics;
  final String prompt;
  final List<String> options;
  final int answerIndex;
  final String explanation;

  /// Shown after a wrong answer. Empty when there is none.
  final String tip;

  /// As set by the question writer, when known.
  final Difficulty? difficulty;

  /// Set for a question answered by typing.
  final TypedAnswer? typed;

  bool get isMultipleChoice => typed == null;

  String get answer => typed?.display ?? options[answerIndex];
}

class StudyNote {
  const StudyNote({
    required this.id,
    required this.title,
    required this.summary,
    required this.minutes,
    required this.sections,
  });

  final String id;
  final String title;
  final String summary;
  final int minutes;

  /// (heading, body) pairs.
  final List<(String, String)> sections;
}

enum LeaderboardScope {
  school('School'),
  region('Region'),
  nation('National');

  const LeaderboardScope(this.label);
  final String label;
}

enum LeaderboardPeriod {
  /// Today's Daily Challenge scores.
  today('Today'),

  /// Weekly points (Daily Challenge, practice, duels). Weeks run Friday to
  /// Thursday, Botswana time.
  week('This week'),

  /// Last week's final points, for the "last week's top 3" strip.
  lastWeek('Last week');

  const LeaderboardPeriod(this.label);
  final String label;

  /// The periods offered as tabs on the Rankings screen.
  static const tabs = [today, week];
}

/// What the student is studying for. Required at sign-up because question
/// selection and the Daily Challenge depend on the syllabus level.
enum StudyLevel {
  form4('Form 4'),
  form5('Form 5'),
  retake('Retaking BGCSE'),
  other('Other');

  const StudyLevel(this.label);
  final String label;

  static StudyLevel? byName(String? name) {
    for (final l in values) {
      if (l.name == name) return l;
    }
    return null;
  }
}

class LeaderboardEntry {
  const LeaderboardEntry({
    required this.name,
    required this.school,
    required this.region,
    required this.score,
    this.isMe = false,
    this.rank,
    this.boardSize,
  });

  final String name;
  final String school;
  final String region;
  final int score;
  final bool isMe;

  /// Position on the board when the server ranked it (ties share a rank).
  /// When null, the position in the list is the rank.
  final int? rank;

  /// How many players are on the whole board, when the server returned only
  /// part of it. When null, the list is the whole board.
  final int? boardSize;
}

extension LeaderboardRanks on List<LeaderboardEntry> {
  /// Rank of the entry at [index].
  int rankAt(int index) => this[index].rank ?? index + 1;

  /// The player's own rank, or null when they are not on the board.
  int? get myRank {
    final i = indexWhere((e) => e.isMe);
    return i < 0 ? null : rankAt(i);
  }

  /// Players on the whole board.
  int get boardSize => isEmpty ? 0 : (first.boardSize ?? length);
}

class PlayerProfile {
  PlayerProfile({
    required this.name,
    required this.school,
    required this.region,
    required this.nation,
    this.level,
    List<String>? subjects,
    this.xp = 0,
    this.streak = 0,
    this.lastDailyDay,
    Map<String, int>? dailyScores,
    Map<String, int>? bestScores,
    this.questionsAnswered = 0,
    this.questionsCorrect = 0,
    this.duelsWon = 0,
    this.duelsPlayed = 0,
    Set<String>? notesRead,
  }) : subjects = subjects ?? [],
       dailyScores = dailyScores ?? {},
       bestScores = bestScores ?? {},
       notesRead = notesRead ?? {};

  /// Nickname shown on leaderboards (not the student's full name).
  String name;

  /// Official BEC centre name, or empty for independent learners.
  String school;
  String region;
  String nation;
  StudyLevel? level;

  /// BGCSE subject ids the student takes (see `data/bgcse_subjects.dart`).
  List<String> subjects;
  int xp;
  int streak;
  String? lastDailyDay;
  final Map<String, int> dailyScores;
  final Map<String, int> bestScores;
  int questionsAnswered;
  int questionsCorrect;
  int duelsWon;
  int duelsPlayed;
  final Set<String> notesRead;

  static const xpPerLevel = 1000;
  static int levelFor(int xp) => 1 + xp ~/ xpPerLevel;
  static double levelProgressFor(int xp) => (xp % xpPerLevel) / xpPerLevel;

  bool get hasSchool => school.trim().isNotEmpty;

  /// Profiles made before level and subjects were asked for need them
  /// filled in once.
  bool get needsDetails => level == null || subjects.isEmpty;

  int get xpLevel => levelFor(xp);
  double get levelProgress => levelProgressFor(xp);
  double get accuracy =>
      questionsAnswered == 0 ? 0 : questionsCorrect / questionsAnswered;

  Map<String, dynamic> toJson() => {
    'name': name,
    'school': school,
    'region': region,
    'nation': nation,
    'level': level?.name,
    'subjects': subjects,
    'xp': xp,
    'streak': streak,
    'lastDailyDay': lastDailyDay,
    'dailyScores': dailyScores,
    'bestScores': bestScores,
    'questionsAnswered': questionsAnswered,
    'questionsCorrect': questionsCorrect,
    'duelsWon': duelsWon,
    'duelsPlayed': duelsPlayed,
    'notesRead': notesRead.toList(),
  };

  factory PlayerProfile.fromJson(Map<String, dynamic> j) => PlayerProfile(
    name: j['name'] as String,
    school: j['school'] as String,
    region: j['region'] as String,
    nation: j['nation'] as String,
    level: StudyLevel.byName(j['level'] as String?),
    subjects: List<String>.from(j['subjects'] as List? ?? const []),
    xp: j['xp'] as int? ?? 0,
    streak: j['streak'] as int? ?? 0,
    lastDailyDay: j['lastDailyDay'] as String?,
    dailyScores: Map<String, int>.from(j['dailyScores'] as Map? ?? {}),
    bestScores: Map<String, int>.from(j['bestScores'] as Map? ?? {}),
    questionsAnswered: j['questionsAnswered'] as int? ?? 0,
    questionsCorrect: j['questionsCorrect'] as int? ?? 0,
    duelsWon: j['duelsWon'] as int? ?? 0,
    duelsPlayed: j['duelsPlayed'] as int? ?? 0,
    notesRead: Set<String>.from(j['notesRead'] as List? ?? const []),
  );

  String encode() => jsonEncode(toJson());
  static PlayerProfile decode(String s) =>
      PlayerProfile.fromJson(jsonDecode(s) as Map<String, dynamic>);
}

/// Date helpers. Days are keyed as yyyy-mm-dd in local time.
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

int daySeed(DateTime d) => d.year * 10000 + d.month * 100 + d.day;
