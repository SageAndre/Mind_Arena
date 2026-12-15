import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';
import '../core/catalog.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/art.dart';

/// Shows a question and its options, or an answer box for a typed
/// question. When [selected] is non-null the answer is revealed (use -1 for
/// "time ran out"); for a typed question [typed] is then what was submitted.
class QuestionCard extends StatelessWidget {
  const QuestionCard({
    super.key,
    required this.question,
    required this.selected,
    required this.onSelect,
    this.typed,
    this.onSubmitTyped,
  });

  final Question question;
  final int? selected;
  final ValueChanged<int> onSelect;
  final String? typed;
  final ValueChanged<String>? onSubmitTyped;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final s = question.subject;
    final revealed = selected != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ArtTile(kind: s.art, color: s.color, size: 28, radius: 8),
            const SizedBox(width: Space.s),
            Flexible(
              child: Text(
                s.label.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.labelMedium!.copyWith(
                  color: t.ink(s.color),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.m),
        Text(question.prompt, style: context.type.headlineSmall),
        const SizedBox(height: Space.xxl),
        if (question.typed case final key?)
          _TypedAnswerField(
            answer: key,
            revealed: revealed,
            submitted: typed,
            onSubmit: (v) {
              Motion.answerTick(correct: key.accepts(v));
              onSubmitTyped?.call(v);
            },
          ),
        for (var i = 0; i < question.options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.m),
            child: _OptionTile(
              label: question.options[i],
              letter: String.fromCharCode(65 + i),
              state: !revealed
                  ? _OptionState.idle
                  : i == question.answerIndex
                  ? _OptionState.correct
                  : i == selected
                  ? _OptionState.wrong
                  : _OptionState.dimmed,
              onTap: revealed
                  ? null
                  : () {
                      // No answer on the phone (ranked): the caller ticks
                      // once the server has marked it.
                      if (question.answerIndex >= 0) {
                        Motion.answerTick(correct: i == question.answerIndex);
                      }
                      onSelect(i);
                    },
            ),
          ),
      ],
    );
  }
}

enum _OptionState { idle, correct, wrong, dimmed }

/// The answer box for a typed question, with its Check button. Once
/// revealed it shows what was submitted, marked right or wrong.
class _TypedAnswerField extends StatefulWidget {
  const _TypedAnswerField({
    required this.answer,
    required this.revealed,
    required this.submitted,
    required this.onSubmit,
  });

  final TypedAnswer answer;
  final bool revealed;
  final String? submitted;
  final ValueChanged<String> onSubmit;

  @override
  State<_TypedAnswerField> createState() => _TypedAnswerFieldState();
}

class _TypedAnswerFieldState extends State<_TypedAnswerField> {
  final _text = TextEditingController();

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void didUpdateWidget(_TypedAnswerField old) {
    super.didUpdateWidget(old);
    if (widget.revealed && widget.submitted != null) {
      _text.text = widget.submitted!;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final v = _text.text.trim();
    if (v.isEmpty || widget.revealed) return;
    FocusScope.of(context).unfocus();
    widget.onSubmit(v);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final a = widget.answer;
    final right = widget.revealed && a.accepts(widget.submitted ?? '');
    final mark = !widget.revealed
        ? null
        : right
        ? t.correct
        : t.wrong;
    OutlineInputBorder border(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(Radii.md),
      borderSide: BorderSide(color: c, width: 1.5),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _text,
          readOnly: widget.revealed,
          autofocus: false,
          textInputAction: TextInputAction.done,
          maxLength: 200, // the server keeps at most 200 characters
          onSubmitted: (_) => _submit(),
          style: context.type.titleMedium,
          decoration: InputDecoration(
            labelText: a.isNumeric ? 'Your answer (a number)' : 'Your answer',
            suffixText: a.units,
            counterText: '',
            filled: true,
            fillColor: mark == null ? t.surface : t.tint(mark, 1.1),
            enabledBorder: border(mark ?? t.border),
            focusedBorder: border(mark ?? t.accentFill),
            suffixIcon: mark == null
                ? null
                : Icon(
                    right ? Icons.check_circle_rounded : Icons.cancel_rounded,
                    color: mark,
                    semanticLabel: right ? 'Correct' : 'Incorrect',
                  ),
          ),
        ),
        if (!widget.revealed) ...[
          const SizedBox(height: Space.m),
          FilledButton(
            onPressed: _text.text.trim().isEmpty ? null : _submit,
            child: const Text('Check answer'),
          ),
        ],
      ],
    );
  }
}

class _OptionTile extends StatefulWidget {
  const _OptionTile({
    required this.label,
    required this.letter,
    required this.state,
    required this.onTap,
  });

  final String label;
  final String letter;
  final _OptionState state;
  final VoidCallback? onTap;

  @override
  State<_OptionTile> createState() => _OptionTileState();
}

class _OptionTileState extends State<_OptionTile>
    with SingleTickerProviderStateMixin {
  bool _down = false;

  /// Plays once when the tile is marked: a shake for a wrong choice, a
  /// small pop for the right answer.
  late final AnimationController _mark = AnimationController(
    vsync: this,
    duration: Motion.gentle,
  );

  @override
  void didUpdateWidget(_OptionTile old) {
    super.didUpdateWidget(old);
    final marked =
        widget.state == _OptionState.correct ||
        widget.state == _OptionState.wrong;
    if (marked && old.state != widget.state && !Motion.reduced(context)) {
      _mark.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _mark.dispose();
    super.dispose();
  }

  Widget _feedback(Widget child) => AnimatedBuilder(
    animation: _mark,
    child: child,
    builder: (context, child) {
      final v = _mark.value;
      if (v == 0 || v == 1) return child!;
      if (widget.state == _OptionState.wrong) {
        // Three quick swings that die away.
        final dx = math.sin(v * math.pi * 6) * 7 * (1 - v);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      }
      return Transform.scale(
        scale: 1 + 0.035 * math.sin(v * math.pi),
        child: child,
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final (bg, border, badgeBg, badgeFg) = switch (widget.state) {
      _OptionState.idle => (t.surface, t.border, t.surfaceAlt, t.text),
      _OptionState.correct => (
        t.tint(t.correct, 1.1),
        t.correct,
        Brand.tealDeep,
        Colors.white,
      ),
      _OptionState.wrong => (
        t.tint(t.wrong, 1.1),
        t.wrong,
        Brand.coralDeep,
        Colors.white,
      ),
      _OptionState.dimmed => (t.surface, t.border, t.surfaceAlt, t.textMuted),
    };
    return _feedback(
      AnimatedOpacity(
        duration: Motion.duration(context, Motion.standard),
        opacity: widget.state == _OptionState.dimmed ? 0.55 : 1,
        child: AnimatedScale(
          duration: Motion.duration(context, Motion.quick),
          scale: _down ? 0.98 : 1,
          child: Semantics(
            button: widget.onTap != null,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: widget.onTap == null
                  ? null
                  : (_) => setState(() => _down = true),
              onTapUp: widget.onTap == null
                  ? null
                  : (_) => setState(() => _down = false),
              onTapCancel: () => setState(() => _down = false),
              onTap: widget.onTap,
              child: AnimatedContainer(
                duration: Motion.duration(context, Motion.standard),
                curve: Curves.easeOut,
                constraints: const BoxConstraints(minHeight: 60),
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.l,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(Radii.md),
                  border: Border.all(color: border, width: 1.5),
                ),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: Motion.duration(context, Motion.standard),
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: switch (widget.state) {
                        _OptionState.correct => const Icon(
                          Icons.check_rounded,
                          size: 20,
                          color: Colors.white,
                        ),
                        _OptionState.wrong => const Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: Colors.white,
                        ),
                        _ => Text(
                          widget.letter,
                          style: context.type.titleSmall!.copyWith(
                            color: badgeFg,
                          ),
                        ),
                      },
                    ),
                    const SizedBox(width: Space.m),
                    Expanded(
                      child: Text(
                        widget.label,
                        style: context.type.bodyLarge!.copyWith(
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The teaching panel shown after an answer.
class ExplanationPanel extends StatelessWidget {
  const ExplanationPanel({
    super.key,
    required this.question,
    required this.correct,
    this.timedOut = false,
  });

  final Question question;
  final bool correct;
  final bool timedOut;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final color = correct ? t.correct : t.wrong;
    final ink = correct ? t.correctInk : t.wrongInk;
    final heading = correct
        ? 'Correct!'
        : timedOut
        ? 'Time\'s up. The answer is "${question.answer}"'
        : 'Not quite. The answer is "${question.answer}"';
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Motion.duration(context, Motion.standard),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(
          offset: Offset(0, 16 * (1 - v)),
          child: child,
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(Space.l),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(Radii.lg),
          border: Border.all(color: color.withValues(alpha: 0.6), width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  correct
                      ? Icons.check_circle_rounded
                      : timedOut
                      ? Icons.timer_off_rounded
                      : Icons.info_rounded,
                  color: ink,
                  size: 22,
                ),
                const SizedBox(width: Space.s),
                Expanded(
                  child: Text(
                    heading,
                    style: context.type.titleMedium!.copyWith(color: ink),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.s),
            Text(question.explanation, style: context.type.bodyMedium),
            if (!correct && question.tip.isNotEmpty) ...[
              const SizedBox(height: Space.m),
              Container(
                padding: const EdgeInsets.all(Space.m),
                decoration: BoxDecoration(
                  color: t.tint(t.warning, 1.1),
                  borderRadius: BorderRadius.circular(Radii.sm),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.lightbulb_rounded,
                      color: t.warningInk,
                      size: 20,
                    ),
                    const SizedBox(width: Space.s),
                    Expanded(
                      child: Text(
                        'Study tip: ${question.tip}',
                        style: context.type.bodyMedium!.copyWith(color: t.text),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
