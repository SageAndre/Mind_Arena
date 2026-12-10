import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/motion.dart';
import '../core/mastery.dart';
import '../core/theme.dart';
import '../data/exam_subjects.dart';
import '../data/syllabus_topic.dart';
import '../services/app_state.dart';
import '../widgets/ui.dart';
import 'launch.dart';

/// A subject's syllabus with the student's mastery of every topic, the
/// topics to work on next, and a way to practise each topic that has
/// questions.
class TopicsScreen extends StatelessWidget {
  const TopicsScreen({super.key, required this.subject});

  final ExamSubject subject;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final log = app.mastery;
    final today = app.today;
    final modules = childrenOf(null, subjectCode: subject.code);
    final cover = log.coverage(subject.code);
    final weak = log.weakest([subject.code], today: today);
    final overall = _overall(log, modules, today);

    return Scaffold(
      appBar: AppBar(title: Text(subject.label)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Space.page,
          Space.s,
          Space.page,
          Space.xxl,
        ),
        children: [
          ContentWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${subject.curriculum.label} · SYLLABUS ${subject.code}',
                  style: context.type.labelMedium,
                ),
                const SizedBox(height: Space.xs),
                Text('Your topics', style: context.type.headlineSmall),
                const SizedBox(height: Space.l),
                _Summary(
                  practised: cover.practised,
                  total: cover.total,
                  overall: overall,
                ),
                if (subject.practice case final quiz?) ...[
                  const SizedBox(height: Space.m),
                  FilledButton.icon(
                    key: const Key('subjectQuiz'),
                    onPressed: () => openSubjectPractice(context, quiz),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text('Quick quiz · $subjectQuizQuestions questions'),
                  ),
                ],
                if (weak.isNotEmpty) ...[
                  const SectionHeader(
                    'Work on next',
                    caption: 'Your lowest-scoring topics from recent answers',
                    top: Space.xl,
                  ),
                  Panel(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (final (i, (t, m)) in weak.indexed) ...[
                          if (i > 0) const Divider(height: 1),
                          TopicRow(topic: t, mastery: m, showPath: true),
                        ],
                      ],
                    ),
                  ),
                ],
                SectionHeader(
                  'Syllabus',
                  caption: log.isEmpty
                      ? 'Answer quiz questions and your score for each topic '
                            'appears here.'
                      : 'A score shows once you have answered '
                            '${MasteryLog.minAnswers} questions on a topic.',
                  top: Space.xl,
                ),
                for (final module in modules) ...[
                  _ModuleCard(module: module, today: today),
                  const SizedBox(height: Space.m),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Mastery across the whole subject, or null before enough answers.
  static TopicMastery? _overall(
    MasteryLog log,
    List<SyllabusTopic> modules,
    String today,
  ) {
    var answered = 0, correct = 0;
    for (final m in modules) {
      final s = log.of(m.id, today: today);
      answered += s.answered;
      correct += s.correct;
    }
    final total = TopicMastery(answered: answered, correct: correct);
    return total.isPractised ? total : null;
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.practised,
    required this.total,
    required this.overall,
  });

  final int practised;
  final int total;
  final TopicMastery? overall;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Panel(
      child: Row(
        children: [
          ProgressRing(
            value: total == 0 ? 0 : practised / total,
            color: t.accent,
            size: 64,
            child: Text(
              '$practised/$total',
              style: context.type.labelMedium!.copyWith(color: t.text),
            ),
          ),
          const SizedBox(width: Space.l),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Practised $practised of $total topics',
                  style: context.type.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  overall == null
                      ? 'No score yet'
                      : '${overall!.percent}% correct across this subject',
                  style: context.type.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ModuleCard extends StatelessWidget {
  const _ModuleCard({required this.module, required this.today});

  final SyllabusTopic module;
  final String today;

  @override
  Widget build(BuildContext context) {
    final log = AppScope.of(context).mastery;
    final topics = childrenOf(module.id);
    if (topics.isEmpty) {
      return Panel(
        padding: EdgeInsets.zero,
        child: TopicRow(
          topic: module,
          mastery: log.of(module.id, today: today),
          heading: true,
        ),
      );
    }
    final m = log.of(module.id, today: today);
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.l,
              Space.l,
              Space.l,
              Space.s,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(module.label, style: context.type.titleMedium),
                ),
                if (m.isPractised) _Score(mastery: m),
              ],
            ),
          ),
          for (final topic in topics) _TopicTree(topic: topic, today: today),
          const SizedBox(height: Space.s),
        ],
      ),
    );
  }
}

/// A topic and, folded away, its sub-topics. The fold-out arrow sits in
/// its own column after the practise button, so buttons line up down the
/// whole syllabus whether or not a row folds out.
class _TopicTree extends StatefulWidget {
  const _TopicTree({required this.topic, required this.today});

  final SyllabusTopic topic;
  final String today;

  @override
  State<_TopicTree> createState() => _TopicTreeState();
}

class _TopicTreeState extends State<_TopicTree> {
  // Remembered while scrolling away and back, like an ExpansionTile.
  late bool _open =
      PageStorage.maybeOf(context)?.readState(context, identifier: _key)
          as bool? ??
      false;

  String get _key => 'topic-open-${widget.topic.id}';

  void _toggle() {
    Motion.selectionTick();
    setState(() => _open = !_open);
    PageStorage.maybeOf(context)?.writeState(context, _open, identifier: _key);
  }

  @override
  Widget build(BuildContext context) {
    final log = AppScope.of(context).mastery;
    final topic = widget.topic;
    final subs = childrenOf(topic.id);
    final row = TopicRow(
      topic: topic,
      mastery: log.of(topic.id, today: widget.today),
      inTree: true,
      expandable: subs.isNotEmpty,
      expanded: _open,
      onToggle: subs.isEmpty ? null : _toggle,
    );
    if (subs.isEmpty) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        AnimatedSize(
          duration: Motion.duration(context, Motion.standard),
          curve: Motion.ease,
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(left: Space.l),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final s in subs)
                        TopicRow(
                          topic: s,
                          mastery: log.of(s.id, today: widget.today),
                          dense: true,
                          inTree: true,
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// One topic: its name, score (or "not practised yet") and a practise
/// button when questions exist for it.
class TopicRow extends StatelessWidget {
  const TopicRow({
    super.key,
    required this.topic,
    required this.mastery,
    this.dense = false,
    this.heading = false,
    this.showPath = false,
    this.inTree = false,
    this.expandable = false,
    this.expanded = false,
    this.onToggle,
  });

  final SyllabusTopic topic;
  final TopicMastery mastery;
  final bool dense;
  final bool heading;

  /// Show the module and topic above the name (used outside the tree).
  final bool showPath;

  /// Part of a syllabus tree: keeps an empty arrow column so its buttons
  /// line up with rows that fold out.
  final bool inTree;

  /// Has sub-topics that fold out; [onToggle] opens or closes them.
  final bool expandable;
  final bool expanded;
  final VoidCallback? onToggle;

  /// Width of each trailing column (practise, fold-out arrow).
  static const _column = 44.0;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final hasQuestions = questionsForTopic(topic.id).isNotEmpty;
    final path = showPath
        ? topicPath(topic.id).reversed.skip(1).toList().reversed
        : const <SyllabusTopic>[];
    final choose = topic.choose;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Space.l,
        dense ? Space.xs : Space.s,
        Space.xs,
        dense ? Space.xs : Space.s,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (path.isNotEmpty)
                  Text(
                    path.map((p) => p.label).join(' › '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.labelSmall!.copyWith(
                      color: t.textMuted,
                    ),
                  ),
                Text(
                  topic.label,
                  style: heading
                      ? context.type.titleMedium
                      : dense
                      ? context.type.bodySmall!.copyWith(color: t.text)
                      : context.type.bodyMedium,
                ),
                if (choose != null)
                  Text(
                    'Students study ${choose == 1 ? 'one' : '$choose'} of '
                    'these',
                    style: context.type.labelSmall!.copyWith(
                      color: t.textMuted,
                    ),
                  ),
                const SizedBox(height: Space.xs),
                if (mastery.isPractised)
                  Row(
                    children: [
                      Expanded(
                        child: ProgressBar(
                          value: mastery.ratio,
                          color: masteryColor(context, mastery),
                          height: 6,
                        ),
                      ),
                      const SizedBox(width: Space.s),
                      _Score(mastery: mastery),
                    ],
                  )
                else
                  Text(
                    mastery.answered == 0
                        ? 'Not practised yet'
                        : '${mastery.answered} answered · score after '
                              '${MasteryLog.minAnswers}',
                    style: context.type.labelSmall!.copyWith(
                      color: t.textMuted,
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            width: _column,
            child: hasQuestions
                ? IconButton(
                    key: Key('practise-${topic.id}'),
                    tooltip: 'Practise ${topic.name}',
                    icon: Icon(Icons.play_circle_fill_rounded, color: t.accent),
                    onPressed: () => openTopicPractice(context, topic),
                  )
                : null,
          ),
          if (expandable)
            SizedBox(
              width: _column,
              child: IconButton(
                key: Key('expand-${topic.id}'),
                tooltip: expanded ? 'Hide sub-topics' : 'Show sub-topics',
                onPressed: onToggle,
                icon: AnimatedRotation(
                  turns: expanded ? 0.5 : 0,
                  duration: Motion.duration(context, Motion.standard),
                  curve: Motion.ease,
                  child: Icon(
                    Icons.expand_more_rounded,
                    color: t.textMuted,
                    semanticLabel: expanded ? 'expanded' : 'collapsed',
                  ),
                ),
              ),
            )
          else if (inTree)
            const SizedBox(width: _column),
        ],
      ),
    );
  }
}

/// "62%" with the 7-day change, e.g. "↑8".
class _Score extends StatelessWidget {
  const _Score({required this.mastery});

  final TopicMastery mastery;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final change = mastery.change;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('${mastery.percent}%', style: context.type.labelLarge),
        if (change != null && change != 0) ...[
          const SizedBox(width: 4),
          Icon(
            change > 0
                ? Icons.arrow_upward_rounded
                : Icons.arrow_downward_rounded,
            size: 14,
            color: change > 0 ? t.correctInk : t.wrongInk,
            semanticLabel: change > 0 ? 'up' : 'down',
          ),
          Text(
            '${change.abs()}',
            style: context.type.labelSmall!.copyWith(
              color: change > 0 ? t.correctInk : t.wrongInk,
            ),
          ),
        ],
      ],
    );
  }
}

/// Green when strong, amber in the middle, red when under half right.
Color masteryColor(BuildContext context, TopicMastery m) {
  final t = context.arena;
  if (m.ratio >= 0.85) return t.correct;
  if (m.ratio >= 0.5) return t.warning;
  return t.wrong;
}
