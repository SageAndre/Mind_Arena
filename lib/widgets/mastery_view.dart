import 'package:material_ui/material_ui.dart';

import '../core/mastery.dart';
import '../core/mastery_engine.dart';
import '../core/theme.dart';
import '../data/question_bank.dart';
import '../data/syllabus_topic.dart';
import '../services/app_state.dart';
import 'ui.dart';

/// Shows mastery from the knowledge model (`core/mastery_engine.dart`): a
/// level in words, never a bare percentage, and always a way to ask "why?".

Color levelColor(BuildContext context, MasteryLevel level) {
  final t = context.arena;
  return switch (level) {
    MasteryLevel.notAssessed => t.textMuted,
    MasteryLevel.emerging => t.wrong,
    MasteryLevel.developing => t.warning,
    MasteryLevel.secure => t.accent,
    MasteryLevel.mastered => t.correct,
  };
}

class LevelTag extends StatelessWidget {
  const LevelTag(this.level, {super.key});

  final MasteryLevel level;

  @override
  Widget build(BuildContext context) =>
      Tag(level.label, color: levelColor(context, level));
}

/// The status line under a topic's name: level and estimate when there is
/// enough evidence, otherwise what is still needed. Answers from before the
/// engine show as earlier practice until new evidence replaces them.
class MasteryLine extends StatelessWidget {
  const MasteryLine({
    super.key,
    required this.topic,
    required this.rollup,
    required this.legacy,
  });

  final SyllabusTopic topic;
  final TopicRollup rollup;
  final TopicMastery legacy;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final muted = context.type.labelSmall!.copyWith(color: t.textMuted);
    final estimate = rollup.estimate;
    if (estimate != null) {
      final level = rollup.level;
      final many = rollup.states.length > 1;
      return Row(
        children: [
          LevelTag(level),
          const SizedBox(width: Space.s),
          Expanded(
            child: ProgressBar(
              value: estimate / 100,
              color: levelColor(context, level),
              height: 6,
            ),
          ),
          const SizedBox(width: Space.s),
          Text(
            many
                ? '${rollup.assessed.length}/${rollup.states.length}'
                : '${estimate.round()}',
            style: context.type.labelLarge,
            semanticsLabel: many
                ? '${rollup.assessed.length} of ${rollup.states.length} '
                      'parts assessed'
                : 'estimate ${estimate.round()} of 100',
          ),
        ],
      );
    }
    if (rollup.hasEvidence) {
      final asked = rollup.states
          .map((s) => s.distinctQuestions)
          .fold(0, (a, b) => a > b ? a : b);
      return Text(
        asked < 3
            ? 'Not assessed · ${3 - asked} more '
                  '${3 - asked == 1 ? 'question' : 'questions'} to go'
            : 'Not assessed · keep practising',
        style: muted,
      );
    }
    if (legacy.answered > 0) {
      return Text(
        'Answered ${legacy.answered} · ${legacy.correct} right',
        style: muted,
      );
    }
    return Text('Not practised yet', style: muted);
  }
}

/// Opens the "why?" sheet for [topic]. The app state goes with it, because
/// the sheet's route may sit above the [AppScope] it was opened from.
Future<void> showMasteryExplanation(BuildContext context, SyllabusTopic topic) {
  final app = AppScope.read(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => AppScope(
      state: app,
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        builder: (context, scroll) =>
            _Explanation(topic: topic, scroll: scroll),
      ),
    ),
  );
}

class _Explanation extends StatelessWidget {
  const _Explanation({required this.topic, required this.scroll});

  final SyllabusTopic topic;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final t = context.arena;
    final rollup = app.rollup(topic.id);
    final own = app.objectiveState(topic.id);
    final parts = [
      for (final s in rollup.states)
        if (s.objectiveId != topic.id) s,
    ]..sort((a, b) => a.objectiveId.compareTo(b.objectiveId));

    return ListView(
      key: const Key('masterySheet'),
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(Space.page, 0, Space.page, Space.xxl),
      children: [
        Text(topic.label, style: context.type.titleLarge),
        const SizedBox(height: Space.m),
        if (own != null) _StateSummary(state: own, now: app.now),
        if (parts.isNotEmpty) ...[
          SectionHeader(
            own == null ? 'Made up of' : 'Parts of this topic',
            caption: 'A topic\'s level is its weakest assessed part',
            top: own == null ? 0 : Space.xl,
          ),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, s) in parts.indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  _PartRow(state: s),
                ],
              ],
            ),
          ),
        ],
        if (own != null) ...[
          const SectionHeader(
            'Answers that count',
            caption: 'Newest first. Newer answers count for more.',
            top: Space.xl,
          ),
          _AttemptList(objectiveId: topic.id),
        ],
        const SectionHeader('How this is worked out', top: Space.xl),
        Text(
          'Everyone starts at 50. Each answer moves the estimate by how much '
          'it tells us: first tries count more than repeats, answers without '
          'a hint more than hinted ones, and quizzes more than quick '
          'practice. Multiple choice counts a little less because it can be '
          'guessed, and very fast answers count less. Time passing never '
          'lowers it; only new answers do.',
          style: context.type.bodySmall!.copyWith(color: t.textMuted),
        ),
      ],
    );
  }
}

class _StateSummary extends StatelessWidget {
  const _StateSummary({required this.state, required this.now});

  final ObjectiveState state;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final next = state.nextReview;
    final retention = state.retention(now);
    final facts = <(String, String)>[
      ('Estimate', '${state.estimate.round()} of 100'),
      ('Confidence', '${(state.confidence * 100).round()}%'),
      ('Depth', state.depth.label),
      ('Evidence', state.evidence.label),
      (
        'Questions',
        '${state.distinctQuestions} different, '
            '${state.countedAttempts} answers counted',
      ),
      if (next != null)
        (
          'Review',
          state.dueForReview(now)
              ? 'Due now'
              : 'Next on ${_shortDate(next.toLocal())}',
        ),
      if (retention != null)
        ('Recall today', 'About ${(retention * 100).round()}%'),
    ];
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LevelTag(state.level),
          if (state.provisional) ...[
            const SizedBox(height: Space.xs),
            Text(
              'Worked out on this phone until your answers are sent',
              style: context.type.labelSmall!.copyWith(color: t.textMuted),
            ),
          ],
          const SizedBox(height: Space.m),
          for (final (label, value) in facts)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 104,
                    child: Text(
                      label,
                      style: context.type.bodySmall!.copyWith(
                        color: t.textMuted,
                      ),
                    ),
                  ),
                  Expanded(child: Text(value, style: context.type.bodyMedium)),
                ],
              ),
            ),
          if (state.level == MasteryLevel.notAssessed) ...[
            const SizedBox(height: Space.s),
            Text(
              'A level shows after answers on at least 3 different '
              'questions.',
              style: context.type.bodySmall!.copyWith(color: t.textMuted),
            ),
          ] else if (state.level == MasteryLevel.developing &&
              state.estimate >= 70) ...[
            const SizedBox(height: Space.s),
            Text(
              'Your answers are strong. Secure needs more evidence: keep '
              'practising different questions on this topic.',
              style: context.type.bodySmall!.copyWith(color: t.textMuted),
            ),
          ] else if (state.level == MasteryLevel.secure) ...[
            const SizedBox(height: Space.s),
            Text(
              'Mastered also needs harder questions answered in writing, '
              'which are coming. Multiple choice alone stops at Secure.',
              style: context.type.bodySmall!.copyWith(color: t.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

class _PartRow extends StatelessWidget {
  const _PartRow({required this.state});

  final ObjectiveState state;

  @override
  Widget build(BuildContext context) {
    final topic = topicById(state.objectiveId);
    return InkWell(
      onTap: topic == null
          ? null
          : () => showMasteryExplanation(context, topic),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.l,
          vertical: Space.m,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                topic?.label ?? state.objectiveId,
                style: context.type.bodyMedium,
              ),
            ),
            const SizedBox(width: Space.s),
            LevelTag(state.level),
            if (state.assessed) ...[
              const SizedBox(width: Space.s),
              Text('${state.estimate.round()}', style: context.type.labelLarge),
            ],
          ],
        ),
      ),
    );
  }
}

class _AttemptList extends StatefulWidget {
  const _AttemptList({required this.objectiveId});

  final String objectiveId;

  @override
  State<_AttemptList> createState() => _AttemptListState();
}

class _AttemptListState extends State<_AttemptList> {
  late final Future<List<WeightedAttempt>> _future = AppScope.read(context)
      .explainMastery(widget.objectiveId);

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return FutureBuilder(
      future: _future,
      builder: (context, snap) {
        final rows = snap.data;
        if (rows == null) {
          return const Padding(
            padding: EdgeInsets.all(Space.l),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final prompts = {for (final q in questionBank) q.id: q};
        return Panel(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, a) in rows.indexed) ...[
                if (i > 0) const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(Space.m),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        a.correct
                            ? Icons.check_circle_rounded
                            : Icons.cancel_rounded,
                        size: 20,
                        color: a.correct ? t.correctInk : t.wrongInk,
                        semanticLabel: a.correct ? 'right' : 'wrong',
                      ),
                      const SizedBox(width: Space.s),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              prompts[a.questionId]?.prompt ?? 'A question',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: context.type.bodySmall!.copyWith(
                                color: t.text,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              [
                                _shortDate(a.answeredAt.toLocal()),
                                if (a.difficulty case final d?) d.name,
                                ...a.reasons,
                              ].join(' · '),
                              style: context.type.labelSmall!.copyWith(
                                color: t.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: Space.s),
                      Text(
                        a.counted ? a.weight.toStringAsFixed(2) : '0',
                        style: context.type.labelLarge,
                        semanticsLabel: 'counts ${a.weight.toStringAsFixed(2)}',
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';
