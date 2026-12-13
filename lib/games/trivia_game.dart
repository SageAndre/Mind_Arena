import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/ui.dart';
import 'question_card.dart';

/// Quiz round. In timed mode, faster answers earn a bonus. Every answer shows
/// an explanation, and wrong answers add a study tip.
class TriviaGame extends StatefulWidget {
  const TriviaGame({
    super.key,
    required this.questions,
    required this.onFinished,
    this.perQuestion,
    this.gameId = 'trivia',
    this.title = 'Trivia',
    this.onAnswer,
  });

  final List<Question> questions;
  final Duration? perQuestion;
  final String gameId;
  final String title;
  final GameFinished onFinished;
  final AnswerRecorded? onAnswer;

  static const pointsPerCorrect = 100;
  static const maxSpeedBonus = 50;

  @override
  State<TriviaGame> createState() => _TriviaGameState();
}

class _TriviaGameState extends State<TriviaGame> {
  int _index = 0;
  int? _selected;
  String? _typed;
  bool _right = false;
  int _score = 0;
  int _correct = 0;
  final _outcomes = <bool>[];
  final _lessons = <String>[];
  final _watch = Stopwatch()..start();
  final _scroll = ScrollController();

  // Captured once so a parent rebuild can't swap questions mid-game.
  late final List<Question> _questions = widget.questions;

  Question get _q => _questions[_index];

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// [choice] is the option picked, -1 when time ran out, or 0 with
  /// [typed] for a typed question.
  void _answer(int choice, {String? typed}) {
    if (_selected != null) return;
    final correct =
        choice >= 0 &&
        (_q.typed?.accepts(typed ?? '') ?? choice == _q.answerIndex);
    var gained = 0;
    if (correct) {
      gained = TriviaGame.pointsPerCorrect;
      final limit = widget.perQuestion;
      if (limit != null) {
        final left = 1 - _watch.elapsedMilliseconds / limit.inMilliseconds;
        gained += (TriviaGame.maxSpeedBonus * left.clamp(0, 1)).round();
      }
      _correct++;
    } else {
      _lessons.add(_q.tip);
    }
    _outcomes.add(correct);
    widget.onAnswer?.call(
      _q,
      correct,
      choice,
      _watch.elapsedMilliseconds,
      typed,
    );
    setState(() {
      _selected = choice;
      _typed = typed;
      _right = correct;
      _score += gained;
    });
    // Bring the explanation into view on small screens.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  void _next() {
    if (_index + 1 >= _questions.length) {
      widget.onFinished(
        GameResult(
          gameId: widget.gameId,
          title: widget.title,
          score: _score,
          summary: '$_correct / ${_questions.length} correct',
          lessons: _lessons,
        ),
      );
      return;
    }
    setState(() {
      _index++;
      _selected = null;
      _typed = null;
      _watch.reset();
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final revealed = _selected != null;
    return SafeArea(
      top: false,
      child: Column(
        children: [
          ContentWidth(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.page,
                Space.s,
                Space.page,
                0,
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: QuestionProgress(
                          total: _questions.length,
                          current: _index,
                          outcomes: _outcomes,
                        ),
                      ),
                      const SizedBox(width: Space.l),
                      ScoreChip(score: _score),
                    ],
                  ),
                  if (widget.perQuestion != null) ...[
                    const SizedBox(height: Space.m),
                    CountdownBar(
                      key: ValueKey(_index),
                      duration: widget.perQuestion!,
                      running: !revealed,
                      showSeconds: true,
                      onExpired: () => _answer(-1),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(
                Space.page,
                Space.xxl,
                Space.page,
                Space.xl,
              ),
              children: [
                ContentWidth(
                  child: AnimatedSwitcher(
                    duration: Motion.duration(context, Motion.standard),
                    transitionBuilder: (child, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(
                        position: Tween(
                          begin: const Offset(0.06, 0),
                          end: Offset.zero,
                        ).animate(a),
                        child: child,
                      ),
                    ),
                    child: KeyedSubtree(
                      key: ValueKey(_index),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Question ${_index + 1} of ${_questions.length}',
                            style: context.type.bodySmall,
                          ),
                          const SizedBox(height: Space.s),
                          QuestionCard(
                            question: _q,
                            selected: _selected,
                            onSelect: _answer,
                            typed: _typed,
                            onSubmitTyped: (v) => _answer(0, typed: v),
                          ),
                          if (revealed) ...[
                            const SizedBox(height: Space.xs),
                            ExplanationPanel(
                              question: _q,
                              correct: _right,
                              timedOut: _selected == -1,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (revealed)
            ContentWidth(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.page,
                  Space.s,
                  Space.page,
                  Space.l,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _next,
                    child: Text(
                      _index + 1 >= _questions.length
                          ? 'Finish'
                          : 'Next question',
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
