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
    final featured = subjectOfTheDay(
      app.todaySeed,
      mine: practiceSubjectsFor(p.subjects),
    );

    // The student's own subjects first, then the rest.
    final mine = {for (final id in p.subjects) ?examSubjectById(id)?.practice};
    final subjects =
        Subject.values
            .where((s) => _matches(s.label) || _matches(s.blurb))
            .toList()
          ..sort(
            (a, b) =>
                (mine.contains(a) ? 0 : 1).compareTo(mine.contains(b) ? 0 : 1),
          );
    final comingSoon = [
      for (final id in p.subjects)
        if (examSubjectById(id) case final s? when s.practice == null) s.label,
    ];
    final mySyllabi = [for (final id in p.subjects) ?examSubjectById(id)];
    final notes = studyNotes
        .where((n) => _matches(n.title) || _matches(n.summary))
        .toList();
    final recentSubjects = [
      for (final id in app.recentActivities)
        for (final s in Subject.values)
          if (s.activityId == id) s,
    ];
    final searching = _query.isNotEmpty;

    return TabPage(
      children: [
        const PageHeader(
          eyebrow: 'Learning library',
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
        if (!searching) ...[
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
                    side: BorderSide(color: context.arena.border),
                    backgroundColor: context.arena.surface,
                    shape: const StadiumBorder(),
                    onPressed: () => openSubjectPractice(context, s),
                  ),
              ],
            ),
          ],
        ],
        if (!searching && mySyllabi.isNotEmpty) ...[
          const SectionHeader(
            'Your topics',
            caption: 'Your score on every syllabus topic, and what to work on',
          ),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, s) in mySyllabi.indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  _SyllabusRow(
                    subject: s,
                    coverage: app.mastery.coverage(s.code),
                    weak: app.mastery.weakest([
                      s.code,
                    ], today: app.today).length,
                    onTap: () => openTopics(context, s),
                  ),
                ],
              ],
            ),
          ),
        ],
        if (subjects.isNotEmpty) ...[
          SectionHeader(
            'Subjects',
            caption:
                'Bars show your best quiz score out of $subjectQuizMaxScore',
          ),
          if (!searching && comingSoon.isNotEmpty) ...[
            Text(
              'Questions for ${_listNames(comingSoon)} are being written.',
              style: context.type.bodySmall,
            ),
            const SizedBox(height: Space.m),
          ],
          LayoutBuilder(
            builder: (context, c) {
              final cols = c.maxWidth > 560 ? 3 : 2;
              const gap = Space.m;
              final w = (c.maxWidth - gap * (cols - 1)) / cols;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final s in subjects)
                    SizedBox(
                      width: w,
                      child: _SubjectCard(
                        subject: s,
                        best: p.bestScores[s.practiceId],
                        onTap: () => openSubjectPractice(context, s),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
        if (notes.isNotEmpty) ...[
          SectionHeader(
            'Study skills',
            caption: 'Short guides on how to revise and sit exams',
            trailing: Tag(
              '${p.notesRead.length}/${studyNotes.length} read',
              color: Brand.amber,
              icon: Icons.menu_book_rounded,
            ),
          ),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, n) in notes.indexed) ...[
                  if (i > 0) Divider(indent: Space.l, endIndent: Space.l),
                  _NoteRow(
                    number: studyNotes.indexOf(n) + 1,
                    note: n,
                    read: p.notesRead.contains(n.id),
                    onTap: () => openNote(context, n),
                  ),
                ],
              ],
            ),
          ),
        ],
        if (subjects.isEmpty && notes.isEmpty)
          EmptyState(
            icon: Icons.search_off_rounded,
            title: 'Nothing matches "${_search.text.trim()}"',
            message:
                'Try a subject name like "Science" or a topic like "exam".',
          ),
      ],
    );
  }
}

class _FeaturedSubject extends StatelessWidget {
  const _FeaturedSubject({required this.subject, required this.best});
  final Subject subject;
  final int? best;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final c = subject.color;
    return Pressable(
      onTap: () => openSubjectPractice(context, subject),
      semanticLabel: 'Subject of the day: ${subject.label}',
      child: Container(
        padding: const EdgeInsets.all(Space.xl),
        decoration: BoxDecoration(
          color: t.tint(c, 1.1),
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
                      color: t.ink(c),
                      letterSpacing: 1,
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
                        color: t.ink(c),
                        size: 22,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          best == null
                              ? 'Start a $subjectQuizQuestions-question quiz'
                              : 'Best $best · try to beat it',
                          style: context.type.titleSmall!.copyWith(
                            color: t.ink(c),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: Space.m),
            ArenaArt(kind: subject.art, color: c, size: 104),
          ],
        ),
      ),
    );
  }
}

class _SubjectCard extends StatelessWidget {
  const _SubjectCard({required this.subject, required this.onTap, this.best});

  final Subject subject;
  final int? best;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final c = subject.color;
    final mastery = (best ?? 0) / subjectQuizMaxScore;
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.all(Space.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ArtTile(kind: subject.art, color: c, size: 52),
          const SizedBox(height: Space.l),
          // Two lines are always reserved for the name, so "Human & Social
          // Biology" fits and cards in a row stay the same height.
          SizedBox(
            height:
                MediaQuery.textScalerOf(context)
                    .scale(context.type.titleMedium!.fontSize!) *
                context.type.titleMedium!.height! *
                2,
            child: Text(
              subject.label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.type.titleMedium,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${questionsFor(subject).length} questions',
            style: context.type.bodySmall,
          ),
          const SizedBox(height: Space.m),
          ProgressBar(value: mastery, color: c, height: 6),
          const SizedBox(height: 6),
          Text(
            best == null
                ? 'Not started'
                : 'Best quiz ${(mastery * 100).round()}%',
            style: context.type.labelSmall!.copyWith(
              color: best == null ? t.textMuted : t.text,
            ),
          ),
        ],
      ),
    );
  }
}

class _SyllabusRow extends StatelessWidget {
  const _SyllabusRow({
    required this.subject,
    required this.coverage,
    required this.weak,
    required this.onTap,
  });

  final ExamSubject subject;
  final ({int practised, int total}) coverage;
  final int weak;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final (:practised, :total) = coverage;
    return InkWell(
      key: Key('syllabus-${subject.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(Space.l),
        child: Row(
          children: [
            ProgressRing(
              value: total == 0 ? 0 : practised / total,
              color: t.accent,
              size: 40,
              stroke: 5,
            ),
            const SizedBox(width: Space.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(subject.label, style: context.type.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    '$practised of $total topics practised',
                    style: context.type.bodySmall,
                  ),
                ],
              ),
            ),
            if (weak > 0) ...[
              const SizedBox(width: Space.s),
              Tag(
                '$weak to work on',
                color: Brand.coral,
                icon: Icons.flag_rounded,
              ),
            ],
            Icon(Icons.chevron_right_rounded, color: t.textMuted),
          ],
        ),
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
      borderRadius: BorderRadius.circular(Radii.lg),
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
                  color: read ? t.textMuted : t.ink(Brand.amber),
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
