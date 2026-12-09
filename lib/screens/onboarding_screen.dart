import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/theme.dart';
import '../data/bec_centres.dart';
import '../services/app_state.dart';
import '../widgets/art.dart';
import '../widgets/ui.dart';

/// Collects the player's name and BGCSE examination centre, which decide
/// their school, region and national leaderboards. Also reused to edit the
/// profile.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.editing = false});

  final bool editing;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _form = GlobalKey<FormState>();
  late final AppState _app = AppScope.read(context);
  late final _name = TextEditingController(text: _app.profileOrNull?.name);
  late ExamCentre? _centre = switch (_app.profileOrNull) {
    final p? => centreForSchool(p.school, p.region),
    null => null,
  };
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Required' : null;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final centre = _centre!;
    final args = (
      name: _name.text,
      school: centre.name,
      region: centre.region,
      nation: bgcseNation,
    );
    if (widget.editing) {
      await _app.updateProfile(
        name: args.name,
        school: args.school,
        region: args.region,
        nation: args.nation,
      );
      if (mounted) Navigator.pop(context);
    } else {
      await _app.createProfile(
        name: args.name,
        school: args.school,
        region: args.region,
        nation: args.nation,
      );
    }
  }

  Widget _field({
    required Key key,
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputAction action = TextInputAction.next,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.m),
      child: TextFormField(
        key: key,
        controller: controller,
        decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
        textCapitalization: TextCapitalization.words,
        textInputAction: action,
        validator: _required,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Scaffold(
      appBar: widget.editing ? AppBar(title: const Text('Edit profile')) : null,
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              Space.xxl,
              Space.xxl,
              Space.xxl,
              Space.xxl,
            ),
            children: [
              ContentWidth(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!widget.editing) ...[
                        const SizedBox(height: Space.xl),
                        const Center(child: BrandMark(size: 72)),
                        const SizedBox(height: Space.xl),
                        Text(
                          'Mind Arena',
                          textAlign: TextAlign.center,
                          style: context.type.displaySmall,
                        ),
                        const SizedBox(height: Space.s),
                        Text(
                          'THINK. TRAIN. MASTER.',
                          textAlign: TextAlign.center,
                          style: context.type.labelMedium!.copyWith(
                            color: t.accent,
                            letterSpacing: 3,
                          ),
                        ),
                        const SizedBox(height: Space.l),
                        Text(
                          'Train your brain every day. Learn from every '
                          'mistake. Rise up the rankings in your school, '
                          'region and nation.',
                          textAlign: TextAlign.center,
                          style: context.type.bodyLarge!.copyWith(
                            color: t.textMuted,
                          ),
                        ),
                        const SizedBox(height: Space.xxl),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ArtTile(
                              kind: ArtKind.math,
                              color: Brand.indigo,
                              size: 48,
                            ),
                            SizedBox(width: Space.s),
                            ArtTile(
                              kind: ArtKind.memoryGrid,
                              color: Brand.teal,
                              size: 48,
                            ),
                            SizedBox(width: Space.s),
                            ArtTile(
                              kind: ArtKind.speedMath,
                              color: Brand.coral,
                              size: 48,
                            ),
                            SizedBox(width: Space.s),
                            ArtTile(
                              kind: ArtKind.stoneDuel,
                              color: Brand.amber,
                              size: 48,
                            ),
                          ],
                        ),
                        const SizedBox(height: Space.xxxl),
                        Text(
                          'Set up your profile',
                          style: context.type.titleLarge,
                        ),
                        const SizedBox(height: Space.xs),
                        Text(
                          'Choose the BGCSE examination centre you write '
                          'at. It decides your school and region '
                          'leaderboards.',
                          style: context.type.bodySmall,
                        ),
                        const SizedBox(height: Space.l),
                      ] else ...[
                        Text(
                          'Changing your examination centre moves you to '
                          'different leaderboards.',
                          style: context.type.bodySmall,
                        ),
                        const SizedBox(height: Space.l),
                      ],
                      _field(
                        key: const Key('name'),
                        controller: _name,
                        label: 'Your name',
                        icon: Icons.person_outline_rounded,
                      ),
                      _SchoolFields(
                        initialSchool: _app.profileOrNull?.school,
                        initialCentre: _centre,
                        onChanged: (c) => _centre = c,
                        onSubmitted: _submit,
                      ),
                      const SizedBox(height: Space.l),
                      FilledButton(
                        onPressed: _saving ? null : _submit,
                        child: _saving
                            ? const SizedBox.square(
                                dimension: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                            : Text(widget.editing ? 'Save' : 'Enter the Arena'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// School (BEC examination centre) with type-ahead, plus the region and
/// country it implies. Students type part of a school name, town or BW code,
/// or open the field to browse every centre; picking one fills in region
/// and country automatically (read-only, so they always match the centre).
class _SchoolFields extends StatefulWidget {
  const _SchoolFields({
    required this.initialSchool,
    required this.initialCentre,
    required this.onChanged,
    required this.onSubmitted,
  });

  /// Saved school name, shown when editing (may predate BEC centres).
  final String? initialSchool;
  final ExamCentre? initialCentre;
  final ValueChanged<ExamCentre?> onChanged;
  final VoidCallback onSubmitted;

  @override
  State<_SchoolFields> createState() => _SchoolFieldsState();
}

class _SchoolFieldsState extends State<_SchoolFields> {
  late ExamCentre? _centre = widget.initialCentre;
  late final _region = TextEditingController(text: _centre?.region);
  late final _nation = TextEditingController(
    text: _centre == null ? null : bgcseNation,
  );

  @override
  void dispose() {
    _region.dispose();
    _nation.dispose();
    super.dispose();
  }

  void _choose(ExamCentre? c) {
    if (c?.code == _centre?.code) return;
    setState(() {
      _centre = c;
      _region.text = c?.region ?? '';
      _nation.text = c == null ? '' : bgcseNation;
    });
    widget.onChanged(c);
  }

  /// Typing keeps the choice only while the text still names that centre;
  /// typing a centre's full name selects it without using the list.
  void _onTyped(String text) => _choose(centreForSchool(text));

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Autocomplete<ExamCentre>(
          initialValue: TextEditingValue(text: widget.initialSchool ?? ''),
          displayStringForOption: (c) => c.name,
          optionsBuilder: (v) =>
              // Once a centre is chosen, don't keep offering it.
              _centre != null && v.text == _centre!.name
              ? const <ExamCentre>[]
              : searchCentres(v.text),
          onSelected: _choose,
          optionsMaxHeight: 300,
          fieldViewBuilder: (context, controller, focus, submit) =>
              _SchoolInput(
                controller: controller,
                focusNode: focus,
                centre: _centre,
                previousSchool: _centre == null ? widget.initialSchool : null,
                onChanged: _onTyped,
                onSubmitted: () {
                  submit(); // Picks the highlighted suggestion, if any.
                  widget.onSubmitted();
                },
              ),
          optionsViewBuilder: (context, onSelected, options) =>
              _SchoolOptions(options: options.toList(), onSelected: onSelected),
        ),
        const SizedBox(height: Space.m),
        _AutoFilled(
          key: const Key('region'),
          controller: _region,
          label: 'Region',
          icon: Icons.map_outlined,
        ),
        const SizedBox(height: Space.m),
        _AutoFilled(
          key: const Key('nation'),
          controller: _nation,
          label: 'Country',
          icon: Icons.flag_outlined,
        ),
      ],
    );
  }
}

class _SchoolInput extends StatefulWidget {
  const _SchoolInput({
    required this.controller,
    required this.focusNode,
    required this.centre,
    required this.previousSchool,
    required this.onChanged,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ExamCentre? centre;
  final String? previousSchool;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmitted;

  @override
  State<_SchoolInput> createState() => _SchoolInputState();
}

class _SchoolInputState extends State<_SchoolInput> {
  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocus);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    super.dispose();
  }

  /// Once the keyboard is up, scroll the field near the top so the
  /// suggestions have room below it.
  void _onFocus() {
    if (!widget.focusNode.hasFocus) return;
    Future<void>.delayed(const Duration(milliseconds: 300), () {
      if (!mounted || !widget.focusNode.hasFocus) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.1,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.controller.text.trim();
    final c = widget.centre;
    final String? helper;
    if (c != null) {
      helper = 'BEC centre ${c.code} · ${c.town}';
    } else if (text.isNotEmpty && searchCentres(text).isEmpty) {
      helper = 'No school matches. Try your town or the BW code.';
    } else if (widget.previousSchool != null &&
        text == widget.previousSchool!.trim()) {
      helper = 'Pick your school from the list to update it.';
    } else {
      helper = 'Start typing, or tap to see every school.';
    }
    return TextFormField(
      key: const Key('school'),
      controller: widget.controller,
      focusNode: widget.focusNode,
      decoration: InputDecoration(
        labelText: 'School',
        prefixIcon: const Icon(Icons.school_outlined),
        suffixIcon: c != null
            ? Icon(Icons.check_circle_rounded, color: context.arena.correct)
            : const Icon(Icons.search_rounded),
        helperText: helper,
        helperMaxLines: 2,
      ),
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.done,
      // Long centre names wrap instead of being cut off.
      minLines: 1,
      maxLines: 2,
      autocorrect: false,
      onChanged: (v) {
        widget.onChanged(v);
        setState(() {}); // Refresh the helper text.
      },
      onFieldSubmitted: (_) => widget.onSubmitted(),
      validator: (_) => c != null
          ? null
          : text.isEmpty
          ? 'Choose your school'
          : 'Pick your school from the list',
    );
  }
}

class _SchoolOptions extends StatelessWidget {
  const _SchoolOptions({required this.options, required this.onSelected});

  final List<ExamCentre> options;
  final AutocompleteOnSelected<ExamCentre> onSelected;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final highlighted = AutocompleteHighlightedOption.of(context);
    return Align(
      alignment: AlignmentDirectional.topStart,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xs),
        child: Material(
          color: t.surface,
          elevation: 3,
          shadowColor: t.shadow.withValues(alpha: 0.25),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.md),
            side: BorderSide(color: t.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 300),
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: Space.xs),
              shrinkWrap: true,
              itemCount: options.length,
              itemBuilder: (context, i) {
                final c = options[i];
                return ListTile(
                  key: ValueKey('centre-${c.code}'),
                  tileColor: i == highlighted ? t.tint(t.accent, 0.6) : null,
                  title: Text(c.name, style: context.type.titleSmall),
                  subtitle: Text(
                    '${c.town} · ${c.region} · ${c.code}',
                    style: context.type.bodySmall,
                  ),
                  onTap: () => onSelected(c),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Read-only field filled in from the chosen school.
class _AutoFilled extends StatelessWidget {
  const _AutoFilled({
    super.key,
    required this.controller,
    required this.label,
    required this.icon,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return TextField(
      controller: controller,
      readOnly: true,
      canRequestFocus: false,
      enableInteractiveSelection: false,
      decoration: InputDecoration(
        labelText: label,
        hintText: 'Filled in from your school',
        floatingLabelBehavior: FloatingLabelBehavior.always,
        prefixIcon: Icon(icon),
        suffixIcon: Icon(Icons.lock_outline_rounded, color: t.textMuted),
        filled: true,
        fillColor: t.surfaceAlt,
      ),
    );
  }
}
