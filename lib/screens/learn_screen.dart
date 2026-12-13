import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/daily.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../data/exam_subjects.dart';
import '../data/question_bank.dart';
import '../data/study_notes.dart';
import '../services/app_state.dart';
import '../widgets/art.dart';
import '../widgets/scenes.dart';
import '../widgets/ui.dart';
import 'launch.dart';

class LearnScreen extends StatefulWidget {
  const LearnScreen({super.key});

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(String text) =>
      _query.isEmpty || text.toLowerCase().contains(_query);

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.profile;
    final searching = _query.isNotEmpty;

    final featured = subjectOfTheDay(
      app.todaySeed,
      mine: practiceSubjectsFor(p.subjects),
    );
    final mySyllabi = [for (final id in p.subjects) ?examSubjectById(id)];
    // Every practice subject, the student's own first.
    final subjects = subjectsMineFirst(p.subjects);
    final comingSoon = [
      for (final s in mySyllabi)
        if (s.practice == null) s.label,
    ];
    final recentSubjects = [
      for (final id in app.recentActivities)
        for (final s in Subject.values)
          if (s.activityId == id) s,
    ];

    return TabPage(
      children: [
        const PageHeader(
          title: 'Learn',
          subtitle:
              'Untimed practice where every answer teaches you something.',
        ),
        TextField(
          controller: _search,
          onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search subjects and study skills',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: searching
                ? IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() {
                      _search.clear();
                      _query = '';
                    }),
                  )
                : null,
          ),
        ),
        if (searching)
          ..._results(context, p)
        else ...[
          const SizedBox(height: Space.xl),
          _FeaturedSubject(
            subject: featured,
            best: p.bestScores[featured.practiceId],
          ),
          if (recentSubjects.isNotEmpty) ...[
            const SectionHeader('Recently practised'),
            Wrap(
              spacing: Space.s,
              runSpacing: Space.s,
              children: [
                for (final s in recentSubjects)
                  ActionChip(
                    avatar: ArenaArt(kind: s.art, color: s.color, size: 20),
                    label: Text(s.label),
                    labelStyle: context.type.titleSmall,
                    side: BorderSide.none,
                    backgroundColor: context.arena.surface,
                    shape: const StadiumBorder(),
                    onPressed: () => openSubjectPractice(context, s),
                  ),
              ],
            ),
          ],
          if (mySyllabi.isNotEmpty) ...[
            const SectionHeader(
              'Your subjects',
              caption:
                  'Your score on every syllabus topic, and what to work on',
            ),
            _TileGrid(
              children: [
                for (final s in mySyllabi)
                  _SyllabusCard(
                    subject: s,
                    coverage: app.mastery.coverage(s.code),
                    weak: app
                        .nextSteps([s.code], limit: 99)
                        .where(
                          (n) =>
                              n.reason == StepReason.needsWork ||
                              n.reason == StepReason.dueForReview,
                        )
                        .length,
                  ),
              ],
            ),
          ],
          SectionHeader(
            'Quizzes',
            caption:
                'Bars show your best quiz score out of $subjectQuizMaxScore',
          ),
          if (comingSoon.isNotEmpty) ...[
            Text(
              'Questions for ${_listNames(comingSoon)} are being written.',
              style: context.type.bodySmall,
            ),
            const SizedBox(height: Space.m),
          ],
          _TileGrid(
            children: [
              for (final s in subjects)
                _PracticeCard(subject: s, best: p.bestScores[s.practiceId]),
            ],
          ),
          SectionHeader(
            'Study skills',
            caption: 'Short guides on how to revise and sit exams',
            trailing: Tag(
              '${p.notesRead.length}/${studyNotes.length} read',
              color: Brand.amber,
              icon: Icons.menu_book_rounded,
            ),
          ),
          _NoteList(notes: studyNotes, read: p.notesRead),
        ],
      ],
    );
  }

  List<Widget> _results(BuildContext context, PlayerProfile p) {
    final subjects = subjectsMineFirst(p.subjects)
        .where((s) => _matches(s.label) || _matches(s.blurb))
        .toList();
    final notes = studyNotes
        .where((n) => _matches(n.title) || _matches(n.summary))
        .toList();
    if (subjects.isEmpty && notes.isEmpty) {
      return [
        const SizedBox(height: Space.xl),
        EmptyState(
          icon: Icons.search_off_rounded,
          title: 'Nothing matches "${_search.text.trim()}"',
          message: 'Try a subject name like "Science" or a topic like "exam".',
        ),
      ];
    }
    return [
      if (subjects.isNotEmpty) ...[
        const SectionHeader('Subjects', top: Space.xxl),
        _TileGrid(
          children: [
            for (final s in subjects)
              _PracticeCard(subject: s, best: p.bestScores[s.practiceId]),
          ],
        ),
      ],
      if (notes.isNotEmpty) ...[
        const SectionHeader('Study skills'),
        _NoteList(notes: notes, read: p.notesRead),
      ],
    ];
  }
}

/// Two columns of equal tiles on phones, three on wider screens. Tiles get
/// their alternating fill from their position.
class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth > 560 ? 3 : 2;
        const gap = Space.m;
        final rows = <Widget>[];
        for (var i = 0; i < children.length; i += cols) {
          if (i > 0) rows.add(const SizedBox(height: gap));
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = 0; j < cols; j++) ...[
                    if (j > 0) const SizedBox(width: gap),
                    Expanded(
                      child: i + j < children.length
                          ? _TileIndex(
                              // Checkerboard, so neighbours always differ.
                              index: (i ~/ cols + j) % 2,
                              child: children[i + j],
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          );
        }
        return Column(children: rows);
      },
    );
  }
}

/// Hands a tile its position in the grid's checkerboard.
class _TileIndex extends InheritedWidget {
  const _TileIndex({required this.index, required super.child});
  final int index;

  static int of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_TileIndex>()?.index ?? 0;

  @override
  bool updateShouldNotify(_TileIndex old) => old.index != index;
}

/// One of the student's syllabus subjects: topic coverage and topics to
/// work on, opening the topic list (which also starts a quick quiz).
class _SyllabusCard extends StatelessWidget {
  const _SyllabusCard({
    required this.subject,
    required this.coverage,
    required this.weak,
  });

  final ExamSubject subject;
  final ({int practised, int total}) coverage;
  final int weak;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final practice = subject.practice;
    final (:practised, :total) = coverage;
    final detail = '$practised of $total topics';
    return NextTile(
      key: Key('syllabus-${subject.id}'),
      index: _TileIndex.of(context),
      art: practice?.art ?? ArtKind.quiz,
      color: practice?.color ?? Brand.blue,
      title: subject.label,
      subtitle: detail,
      semanticLabel: [
        subject.label,
        '$detail practised',
        if (weak > 0) '$weak to work on',
      ].join(', '),
      onTap: total > 0
          ? () => openTopics(context, subject)
          : practice != null
          ? () => openSubjectPractice(context, practice)
          : null,
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProgressBar(
            value: total == 0 ? 0 : practised / total,
            color: t.accentFill,
            trackColor: t.isDark ? t.background : t.surface,
            height: 10,
          ),
          if (weak > 0) ...[
            const SizedBox(height: Space.s),
            Row(
              children: [
                Icon(Icons.flag_rounded, size: 14, color: t.wrongInk),
                const SizedBox(width: 4),
                Text(
                  '$weak to work on',
                  style: context.type.labelSmall!.copyWith(color: t.wrongInk),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// A practice subject: question count and best quiz score, starting a quiz.
class _PracticeCard extends StatelessWidget {
  const _PracticeCard({required this.subject, required this.best});

  final Subject subject;
  final int? best;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final value = (best ?? 0) / subjectQuizMaxScore;
    final status = best == null
        ? 'Not started'
        : 'Best quiz ${(value * 100).round()}%';
    final count = '${questionsFor(subject).length} questions';
    return NextTile(
      index: _TileIndex.of(context),
      art: subject.art,
      color: subject.color,
      title: subject.label,
      subtitle: count,
      semanticLabel: '${subject.label}, $count, $status',
      onTap: () => openSubjectPractice(context, subject),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProgressBar(
            value: value,
            color: t.accentFill,
            trackColor: t.isDark ? t.background : t.surface,
            height: 10,
          ),
          const SizedBox(height: 6),
          Text(
            status,
            style: context.type.labelSmall!.copyWith(
              color: best == null ? t.textMuted : t.text,
            ),
          ),
        ],
      ),
    );
  }
}

/// Today's featured subject, on a tinted card.
class _FeaturedSubject extends StatelessWidget {
  const _FeaturedSubject({required this.subject, required this.best});
  final Subject subject;
  final int? best;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Pressable(
      onTap: () => openSubjectPractice(context, subject),
      semanticLabel: 'Subject of the day: ${subject.label}',
      child: Container(
        padding: const EdgeInsets.all(Space.xl),
        decoration: BoxDecoration(
          color: t.tileCyan,
          borderRadius: BorderRadius.circular(Radii.xl),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SUBJECT OF THE DAY',
                    style: context.type.labelSmall!.copyWith(
                      color: t.accent,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: Space.s),
                  Text(subject.label, style: context.type.headlineSmall),
                  const SizedBox(height: Space.xs),
                  Text(subject.blurb, style: context.type.bodySmall),
                  const SizedBox(height: Space.l),
                  Row(
                    children: [
                      Icon(
                        Icons.play_circle_fill_rounded,
                        color: t.accent,
                        size: 22,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          best == null
                              ? 'Start a $subjectQuizQuestions-question quiz'
                              : 'Best $best · try to beat it',
                          style: context.type.titleSmall!.copyWith(
                            color: t.accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: Space.m),
            ArtDisc(kind: subject.art, color: subject.color, size: 96),
          ],
        ),
      ),
    );
  }
}

class _NoteList extends StatelessWidget {
  const _NoteList({required this.notes, required this.read});
  final List<StudyNote> notes;
  final Iterable<String> read;

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (i, n) in notes.indexed) ...[
            if (i > 0) const Divider(indent: Space.l, endIndent: Space.l),
            _NoteRow(
              number: studyNotes.indexOf(n) + 1,
              note: n,
              read: read.contains(n.id),
              onTap: () => openNote(context, n),
            ),
          ],
        ],
      ),
    );
  }
}

class _NoteRow extends StatelessWidget {
  const _NoteRow({
    required this.number,
    required this.note,
    required this.read,
    required this.onTap,
  });

  final int number;
  final StudyNote note;
  final bool read;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(Space.l),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 34,
              child: Text(
                number.toString().padLeft(2, '0'),
                style: context.type.titleLarge!.copyWith(
                  color: read ? t.textMuted : t.accent,
                ),
              ),
            ),
            const SizedBox(width: Space.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(note.title, style: context.type.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    note.summary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.bodySmall,
                  ),
                  const SizedBox(height: Space.s),
                  Row(
                    children: [
                      Icon(
                        Icons.schedule_rounded,
                        size: 14,
                        color: t.textMuted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${note.minutes} min read',
                        style: context.type.labelSmall,
                      ),
                      if (read) ...[
                        const SizedBox(width: Space.m),
                        Icon(
                          Icons.check_circle_rounded,
                          size: 14,
                          color: t.correctInk,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Read',
                          style: context.type.labelSmall!.copyWith(
                            color: t.correctInk,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: t.textMuted),
          ],
        ),
      ),
    );
  }
}

/// "A", "A and B", "A, B and C", or "A, B and 3 more".
String _listNames(List<String> names) {
  if (names.length == 1) return names.single;
  if (names.length <= 3) {
    return '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';
  }
  return '${names.take(2).join(', ')} and ${names.length - 2} more';
}
