import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/motion.dart';
import '../core/mastery.dart';
import '../core/mastery_engine.dart';
import '../core/theme.dart';
import '../data/exam_subjects.dart';
import '../data/syllabus_topic.dart';
import '../services/app_state.dart';
import '../widgets/mastery_view.dart';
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
    final steps = app.nextSteps([subject.code], limit: 5);
    final overall = app.rollup(subject.code);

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
                if (steps.isNotEmpty) ...[
                  const SectionHeader(
                    'Next steps',
                    caption: 'From your answers, most useful first',
                    top: Space.xl,
                  ),
                  Panel(
                    key: const Key('nextSteps'),
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (final (i, step) in steps.indexed) ...[
                          if (i > 0) const Divider(height: 1),
                          TopicRow(
                            topic: step.topic,
                            showPath: true,
                            reason: step.reason,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                SectionHeader(
                  'Syllabus',
                  caption: overall.hasEvidence || !log.isEmpty
                      ? 'A level shows once you have answered 3 different '
                            'questions on a topic. Tap a topic to see why.'
                      : 'Answer quiz questions and your level for each '
                            'topic appears here.',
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
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.practised,
    required this.total,
    required this.overall,
  });

  final int practised;
  final int total;
  final TopicRollup overall;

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
                  overall.hasEvidence
                      ? '${overall.assessed.length} assessed · '
                            '${overall.count(MasteryLevel.secure) + overall.count(MasteryLevel.mastered)} '
                            'secure or better'
                      : 'No levels yet',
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
    final rollup = AppScope.of(context).rollup(module.id);
    final topics = childrenOf(module.id);
    if (topics.isEmpty) {
      return Panel(
        padding: EdgeInsets.zero,
        child: TopicRow(topic: module, heading: true),
      );
    }
    final level = rollup.estimate == null ? null : rollup.level;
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
                if (level != null) LevelTag(level),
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
    final topic = widget.topic;
    final subs = childrenOf(topic.id);
    final row = TopicRow(
      topic: topic,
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
                        TopicRow(topic: s, dense: true, inTree: true),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// One topic: its name, mastery level (or what is still needed) and a
/// practise button when questions exist for it. Tapping it explains the
/// level.
class TopicRow extends StatelessWidget {
  const TopicRow({
    super.key,
    required this.topic,
    this.reason,
    this.dense = false,
    this.heading = false,
    this.showPath = false,
    this.inTree = false,
    this.expandable = false,
    this.expanded = false,
    this.onToggle,
  });

  final SyllabusTopic topic;

  /// Why it is suggested, when shown as a next step.
  final StepReason? reason;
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
    final app = AppScope.of(context);
    final rollup = app.rollup(topic.id);
    final legacy = app.mastery.of(topic.id, today: app.today);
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
            child: InkWell(
              key: Key('why-${topic.id}'),
              borderRadius: BorderRadius.circular(Radii.sm),
              onTap: rollup.hasEvidence
                  ? () => showMasteryExplanation(context, topic)
                  : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (reason case final r?)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        r.label.toUpperCase(),
                        style: context.type.labelSmall!.copyWith(
                          color: r == StepReason.needsWork
                              ? t.wrongInk
                              : r == StepReason.dueForReview
                              ? t.warningInk
                              : t.accent,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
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
                  MasteryLine(topic: topic, rollup: rollup, legacy: legacy),
                ],
              ),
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
