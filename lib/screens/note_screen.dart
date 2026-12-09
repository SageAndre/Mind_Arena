import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../services/app_state.dart';
import '../widgets/art.dart';
import '../widgets/ui.dart';

/// Reading view for a study-skills guide, with a progress bar that follows
/// the scroll position.
class NoteScreen extends StatefulWidget {
  const NoteScreen({super.key, required this.note});
  final StudyNote note;

  @override
  State<NoteScreen> createState() => _NoteScreenState();
}

class _NoteScreenState extends State<NoteScreen> {
  /// Time spent on the guide, sent with "mark as read".
  final _opened = Stopwatch()..start();
  final _scroll = ScrollController();
  final _progress = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final pos = _scroll.position;
      _progress.value = pos.maxScrollExtent <= 0
          ? 1
          : (pos.pixels / pos.maxScrollExtent).clamp(0, 1);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final t = context.arena;
    final note = widget.note;
    final read = app.profile.notesRead.contains(note.id);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Study skills'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: ValueListenableBuilder<double>(
            valueListenable: _progress,
            builder: (context, v, _) => LinearProgressIndicator(
              value: v,
              minHeight: 3,
              color: Brand.amber,
              backgroundColor: Colors.transparent,
            ),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(
                  Space.page,
                  Space.l,
                  Space.page,
                  Space.xxxl,
                ),
                children: [
                  ContentWidth(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const ArtTile(
                              kind: ArtKind.studySkills,
                              color: Brand.amber,
                              size: 56,
                            ),
                            const SizedBox(width: Space.m),
                            Tag(
                              '${note.minutes} min read',
                              color: Brand.amber,
                              icon: Icons.schedule_rounded,
                            ),
                            if (read) ...[
                              const SizedBox(width: Space.s),
                              Tag(
                                'Read',
                                color: t.correct,
                                icon: Icons.check_rounded,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: Space.xl),
                        Text(note.title, style: context.type.headlineMedium),
                        const SizedBox(height: Space.l),
                        Container(
                          padding: const EdgeInsets.only(left: Space.l),
                          decoration: const BoxDecoration(
                            border: Border(
                              left: BorderSide(color: Brand.amber, width: 3),
                            ),
                          ),
                          child: Text(
                            note.summary,
                            style: context.type.titleMedium!.copyWith(
                              fontWeight: FontWeight.w600,
                              height: 1.5,
                              color: t.textMuted,
                            ),
                          ),
                        ),
                        for (final (heading, body) in note.sections) ...[
                          const SizedBox(height: Space.xxxl),
                          Text(heading, style: context.type.titleLarge),
                          const SizedBox(height: Space.s),
                          Text(
                            body,
                            style: context.type.bodyLarge!.copyWith(
                              height: 1.65,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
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
                  child: FilledButton.icon(
                    onPressed: read
                        ? null
                        : () async {
                            await app.markNoteRead(
                              note.id,
                              duration: _opened.elapsed,
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    '+${Xp.noteRead} XP · guide read',
                                  ),
                                ),
                              );
                              Navigator.pop(context);
                            }
                          },
                    icon: Icon(
                      read ? Icons.check_rounded : Icons.done_all_rounded,
                    ),
                    label: Text(
                      read
                          ? 'Already read'
                          : 'Mark as read (+${Xp.noteRead} XP)',
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
