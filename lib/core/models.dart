import 'dart:convert';

/// The BGCSE subjects that have questions in the app. Enum names are
/// stored in saved progress (e.g. `learn_history`), so they never change;
/// [label] and [bgcseId] follow the BEC subject list (`subjects` table).
enum Subject {
  math('Mathematics', 'mathematics', 0xFF6255E8),
  science('Science Double Award', 'science_double', 0xFF36B99A),
  english('English', 'english', 0xFFF27679),
  geography('Geography', 'geography', 0xFF4C9BE8),
  history('Social Studies', 'social_studies', 0xFFF5B942);

  const Subject(this.label, this.bgcseId, this.colorValue);
  final String label;

  /// Id of this subject in the database `subjects` table.
  final String bgcseId;
  final int colorValue;
}

/// A multiple-choice question. Every question carries an explanation and a
/// study tip so wrong answers become a learning moment.
class Question {
  const Question({
    required this.id,
    required this.subject,
    required this.prompt,
    required this.options,
    required this.answerIndex,
    required this.explanation,
    required this.tip,
  });

  final String id;
  final Subject subject;
  final String prompt;
  final List<String> options;
  final int answerIndex;
  final String explanation;
  final String tip;

  String get answer => options[answerIndex];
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
