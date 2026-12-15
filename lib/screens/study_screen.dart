import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/models.dart';
import '../core/motion.dart';
import '../core/theme.dart';
import '../data/exam_subjects.dart';
import '../data/study_notes.dart';
import '../data/syllabus_topic.dart';
import '../data/syllabus_topics.dart';
import '../services/app_state.dart';
import '../widgets/art.dart';
import '../widgets/scenes.dart';
import '../widgets/ui.dart';
import 'launch.dart';
import 'topics_screen.dart';

/// Study: topics to sharpen, the student's subjects with how much of each
/// syllabus they have practised, subject drills and study skills.
class StudyScreen extends StatefulWidget {
  const StudyScreen({super.key});

  @override
  State<StudyScreen> createState() => _StudyScreenState();
}

/// Enough to find a topic without listing a whole syllabus.
const _maxTopicResults = 20;

class _StudyScreenState extends State<StudyScreen> {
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
    final subjects = [
      for (final id in app.profile.subjects) ?examSubjectById(id),
    ];
    final searching = _query.isNotEmpty;
    return TabPage(
      children: [
        const PageHeader(title: 'Study'),
        TextField(
          controller: _search,
          onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search topics and notes',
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
        ...searching ? _results(app, subjects) : _sections(app, subjects),
      ],
    );
  }

  List<Widget> _sections(AppState app, List<ExamSubject> subjects) {
    final steps = app.nextSteps(app.subjectCodes);
    final comingSoon = [
      for (final s in subjects)
        if (s.practice == null) s.label,
    ];
    return [
      const SectionHeader(
        'Sharpen up',
        trailing: SectionNote('From your matches'),
        top: Space.xxl,
      ),
      if (steps.isEmpty)
        const Panel(
          child: EmptyState(
            icon: Icons.track_changes_rounded,
            title: 'Nothing to sharpen yet',
            message: 'Topics to work on appear here as you answer questions.',
          ),
        )
      else
        _TopicPanel(
          key: const Key('focusAreas'),
          rows: [for (final s in steps) (s.topic, s.reason)],
        ),
      const SectionHeader('Your subjects', top: Space.xxl),
      if (subjects.isEmpty)
        const EmptyState(
          icon: Icons.menu_book_rounded,
          title: 'No subjects yet',
          message: 'Choose your subjects in Profile, under Edit profile.',
        )
      else
        _SubjectGrid(subjects: subjects),
      const SizedBox(height: Space.xxl),
      _FoldRow(
        key: const Key('subjectDrills'),
        title: 'Subject drills',
        note: '$subjectQuizQuestions questions',
        deep: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: Space.s,
              runSpacing: Space.s,
              children: [
                for (final s in practiceSubjectsFor(app.profile.subjects))
                  ActionChip(
                    key: Key('drill-${s.name}'),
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
            if (comingSoon.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: Space.s),
                child: Text(
                  'Questions for ${_listNames(comingSoon)} are being written.',
                  style: context.type.bodySmall,
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: Space.m),
      _FoldRow(
        key: const Key('studySkills'),
        title: 'Study skills',
        note: '${studyNotes.length} guides',
        child: _NoteList(notes: studyNotes, read: app.profile.notesRead),
      ),
    ];
  }

  List<Widget> _results(AppState app, List<ExamSubject> mine) {
    final subjects = mine.where((s) => _matches(s.label)).toList();
    final codes = app.subjectCodes.toSet();
    final topics = syllabusTopics
        .where((t) => codes.contains(t.subjectCode) && _matches(t.name))
        .take(_maxTopicResults)
        .toList();
    final notes = studyNotes
        .where((n) => _matches(n.title) || _matches(n.summary))
        .toList();
    if (subjects.isEmpty && topics.isEmpty && notes.isEmpty) {
      return [
        const SizedBox(height: Space.xl),
        EmptyState(
          icon: Icons.search_off_rounded,
          title: 'Nothing matches "${_search.text.trim()}"',
          message: 'Try a topic like "fractions" or a word like "exam".',
        ),
      ];
    }
    return [
      if (subjects.isNotEmpty) ...[
        const SectionHeader('Your subjects', top: Space.xxl),
        _SubjectGrid(subjects: subjects),
      ],
      if (topics.isNotEmpty) ...[
        const SectionHeader('Topics', top: Space.xxl),
        _TopicPanel(rows: [for (final t in topics) (t, null)]),
      ],
      if (notes.isNotEmpty) ...[
        const SectionHeader('Study skills', top: Space.xxl),
        _NoteList(notes: notes, read: app.profile.notesRead),
      ],
    ];
  }
}

/// Topics with how the student is doing on each and a way to practise it.
class _TopicPanel extends StatelessWidget {
  const _TopicPanel({super.key, required this.rows});
  final List<(SyllabusTopic, StepReason?)> rows;

  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, (topic, reason)) in rows.indexed) ...[
          if (i > 0) const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.l, 0),
            child: Text(
              (examSubjectByCode(topic.subjectCode)?.label ?? '').toUpperCase(),
              style: context.type.labelSmall!.copyWith(letterSpacing: 0.8),
            ),
          ),
          TopicRow(topic: topic, reason: reason),
        ],
      ],
    ),
  );
}

/// A quiet pill that folds its content out below it.
class _FoldRow extends StatefulWidget {
  const _FoldRow({
    super.key,
    required this.title,
    required this.note,
    required this.child,
    this.deep = false,
  });

  final String title;
  final String note;
  final Widget child;
  final bool deep;

  @override
  State<_FoldRow> createState() => _FoldRowState();
}

class _FoldRowState extends State<_FoldRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final fg = widget.deep ? Colors.white : t.text;
    final muted = widget.deep
        ? Colors.white.withValues(alpha: 0.85)
        : t.textMuted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          expanded: _open,
          child: Panel(
            color: widget.deep ? t.deep : t.surface,
            padding: const EdgeInsets.symmetric(
              horizontal: Space.xl,
              vertical: Space.l,
            ),
            onTap: () => setState(() => _open = !_open),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: context.type.titleMedium!.copyWith(color: fg),
                  ),
                ),
                Text(
                  widget.note,
                  style: context.type.bodyMedium!.copyWith(color: muted),
                ),
                const SizedBox(width: Space.xs),
                AnimatedRotation(
                  turns: _open ? 0.5 : 0,
                  duration: Motion.duration(context, Motion.standard),
                  child: Icon(Icons.expand_more_rounded, color: muted),
                ),
              ],
            ),
          ),
        ),
        if (_open) ...[const SizedBox(height: Space.m), widget.child],
      ],
    );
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

/// The student's subjects, each with how much of its syllabus they have
/// practised, opening the topic list.
class _SubjectGrid extends StatelessWidget {
  const _SubjectGrid({required this.subjects});
  final List<ExamSubject> subjects;

  @override
  Widget build(BuildContext context) =>
      _TileGrid(children: [for (final s in subjects) _SubjectCard(subject: s)]);
}

class _SubjectCard extends StatelessWidget {
  const _SubjectCard({required this.subject});
  final ExamSubject subject;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final practice = subject.practice;
    final (:practised, :total) = AppScope.of(context).mastery
        .coverage(subject.code);
    final detail = total == 0
        ? 'Topics are being added'
        : '$practised of $total topics practised';
    return NextTile(
      key: Key('syllabus-${subject.id}'),
      index: _TileIndex.of(context),
      art: practice?.art ?? ArtKind.quiz,
      color: practice?.color ?? Brand.blue,
      title: practice?.shortLabel ?? subject.label,
      trailing: total == 0 ? null : '$practised/$total',
      subtitle: null,
      semanticLabel: '${subject.label}, $detail',
      onTap: total > 0
          ? () => openTopics(context, subject)
          : practice != null
          ? () => openSubjectPractice(context, practice)
          : null,
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (total > 0) ...[
            ProgressBar(
              value: practised / total,
              color: t.accentFill,
              trackColor: t.isDark ? t.background : t.surface,
            ),
            const SizedBox(height: 6),
          ],
          Text(detail, style: context.type.labelSmall),
        ],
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
