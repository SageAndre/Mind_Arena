import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';
import '../core/catalog.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../data/bec_centres.dart';
import '../data/exam_subjects.dart';
import '../services/app_state.dart';
import '../widgets/art.dart';
import '../widgets/ui.dart';

/// Sign-up in three steps: nickname and level, where the student studies
/// (a BEC centre, or independently with a region), and their subjects.
///
/// [editing] shows every section on one page to edit an existing profile;
/// [completing] walks an older profile through the steps it is missing.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    this.editing = false,
    this.completing = false,
  });

  final bool editing;
  final bool completing;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _stepCount = 3;
  static const _practiceIcon = Icons.auto_stories_rounded;

  final _form = GlobalKey<FormState>();
  late final AppState _app = AppScope.read(context);
  late final PlayerProfile? _existing = _app.profileOrNull;

  late final _name = TextEditingController(text: _existing?.name);
  final _nation = TextEditingController(text: bgcseNation);
  late StudyLevel? _level = _existing?.level;
  late bool _independent = _existing != null && !_existing.hasSchool;
  late ExamCentre? _centre = switch (_existing) {
    final p? when p.hasSchool => centreForSchool(p.school, p.region),
    _ => null,
  };
  late String? _region = switch (_existing) {
    final p? when !p.hasSchool && bgcseRegions.contains(p.region) => p.region,
    _ => null,
  };
  late final Set<String> _subjects = {...?_existing?.subjects};

  int _step = 0;
  bool _showErrors = false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _nation.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ validation

  static final _nicknamePattern = RegExp(r"^[A-Za-z0-9 ._'-]{3,20}$");

  String? _nicknameError(String? v) {
    final text = v?.trim() ?? '';
    if (text.isEmpty) return 'Required';
    if (!_nicknamePattern.hasMatch(text)) {
      return 'Use 3–20 letters or numbers';
    }
    return null;
  }

  bool _stepValid(int step) => switch (step) {
    0 => _nicknameError(_name.text) == null && _level != null,
    1 => _independent ? _region != null : _centre != null,
    _ => _subjects.isNotEmpty,
  };

  /// Validates the visible fields; shows errors for the non-text choices.
  bool _validate(Iterable<int> steps) {
    final formOk = _form.currentState!.validate();
    final ok = steps.every(_stepValid);
    if (!ok) setState(() => _showErrors = true);
    return formOk && ok;
  }

  // ------------------------------------------------------------ actions

  void _next() {
    if (!_validate([_step])) return;
    if (_step + 1 < _stepCount) {
      setState(() {
        _step++;
        _showErrors = false;
      });
    } else {
      _submit();
    }
  }

  void _back() => setState(() {
    _step--;
    _showErrors = false;
  });

  Future<void> _submit() async {
    if (widget.editing && !_validate([0, 1, 2])) return;
    setState(() => _saving = true);
    final school = _independent ? '' : _centre!.name;
    final region = _independent ? _region! : _centre!.region;
    final subjects = [
      for (final s in examSubjects)
        if (_subjects.contains(s.id)) s.id,
    ];
    if (_existing != null) {
      await _app.updateProfile(
        name: _name.text,
        school: school,
        region: region,
        nation: bgcseNation,
        level: _level,
        subjects: subjects,
      );
      if (widget.editing && mounted) Navigator.pop(context);
    } else {
      await _app.createProfile(
        name: _name.text,
        school: school,
        region: region,
        nation: bgcseNation,
        level: _level,
        subjects: subjects,
      );
    }
  }

  // ------------------------------------------------------------ sections

  Widget _sectionTitle(String title, String caption) => Padding(
    padding: const EdgeInsets.only(bottom: Space.l),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: context.type.titleLarge),
        const SizedBox(height: Space.xs),
        Text(caption, style: context.type.bodySmall),
      ],
    ),
  );

  Widget _errorText(String text) => Padding(
    padding: const EdgeInsets.only(top: Space.s, left: Space.s),
    child: Text(
      text,
      style: context.type.bodySmall!.copyWith(
        color: Theme.of(context).colorScheme.error,
      ),
    ),
  );

  Widget _aboutSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _sectionTitle(
        'About you',
        'Your nickname is what other students see on the leaderboards.',
      ),
      TextFormField(
        key: const Key('name'),
        controller: _name,
        decoration: const InputDecoration(
          labelText: 'Nickname',
          prefixIcon: Icon(Icons.person_outline_rounded),
          helperText: 'Shown on leaderboards. Don\'t use your full name.',
          helperMaxLines: 2,
        ),
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        maxLength: 20,
        validator: _nicknameError,
      ),
      const SizedBox(height: Space.l),
      Text('What are you studying for?', style: context.type.titleSmall),
      const SizedBox(height: Space.s),
      Wrap(
        spacing: Space.s,
        runSpacing: Space.s,
        children: [
          for (final l in StudyLevel.values)
            ChoiceChip(
              key: Key('level-${l.name}'),
              label: Text(l.label),
              selected: _level == l,
              onSelected: (_) => setState(() => _level = l),
            ),
        ],
      ),
      if (_showErrors && _level == null) _errorText('Choose your level'),
    ],
  );

  Widget _whereSection() {
    final t = context.arena;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(
          'Where you study',
          'Your school and region decide which leaderboards you appear on. '
              'No school? You can still compete in your region and nationally.',
        ),
        SegmentedTabs<bool>(
          values: const [false, true],
          labelOf: (independent) => independent ? 'Independent' : 'At a school',
          selected: _independent,
          onChanged: (v) => setState(() => _independent = v),
        ),
        const SizedBox(height: Space.l),
        if (!_independent)
          _SchoolFields(
            initialSchool: _centre?.name ?? _existing?.school,
            initialCentre: _centre,
            onChanged: (c) => setState(() => _centre = c),
            onSubmitted: widget.editing ? () {} : _next,
          )
        else ...[
          DropdownButtonFormField<String>(
            key: const Key('regionPicker'),
            initialValue: _region,
            decoration: const InputDecoration(
              labelText: 'Region',
              prefixIcon: Icon(Icons.map_outlined),
            ),
            items: [
              for (final r in bgcseRegions)
                DropdownMenuItem(value: r, child: Text(r)),
            ],
            onChanged: (r) => setState(() => _region = r),
            validator: (r) => r == null ? 'Choose your region' : null,
          ),
          const SizedBox(height: Space.m),
          _AutoFilled(
            key: const Key('nation'),
            controller: _nation,
            label: 'Country',
            icon: Icons.flag_outlined,
          ),
          const SizedBox(height: Space.m),
          Text(
            'You can add your school later from your profile.',
            style: context.type.bodySmall!.copyWith(color: t.textMuted),
          ),
        ],
      ],
    );
  }

  Widget _subjectsSection() {
    final t = context.arena;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(
          'Your subjects',
          'Pick every subject you are taking. The BEC is running the BGCSE and '
              'the new BSSE side by side, so check which one each subject is.',
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: Space.m),
          child: Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Subjects marked '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Icon(_practiceIcon, size: 16, color: t.accent),
                ),
                const TextSpan(
                  text:
                      ' already have practice questions; more are being '
                      'written.',
                ),
              ],
            ),
            style: context.type.bodySmall,
          ),
        ),
        for (final c in Curriculum.values) ...[
          Padding(
            padding: const EdgeInsets.only(top: Space.s, bottom: Space.s),
            child: Text(
              c == Curriculum.bgcse ? 'BGCSE' : 'BSSE (new curriculum)',
              key: Key('curriculum-${c.name}'),
              style: context.type.titleSmall,
            ),
          ),
          Wrap(
            spacing: Space.s,
            runSpacing: Space.s,
            children: [
              for (final s in examSubjects)
                if (s.curriculum == c)
                  FilterChip(
                    key: Key('subject-${s.id}'),
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(s.name, overflow: TextOverflow.ellipsis),
                        ),
                        if (s.practice != null) ...[
                          const SizedBox(width: 6),
                          Icon(
                            _practiceIcon,
                            size: 16,
                            semanticLabel: 'practice available',
                          ),
                        ],
                      ],
                    ),
                    selected: _subjects.contains(s.id),
                    onSelected: (on) => setState(
                      () => on ? _subjects.add(s.id) : _subjects.remove(s.id),
                    ),
                  ),
            ],
          ),
        ],
        const SizedBox(height: Space.m),
        Text(
          _subjects.isEmpty
              ? 'No subjects chosen yet'
              : '${_subjects.length} '
                    '${_subjects.length == 1 ? 'subject' : 'subjects'} chosen',
          style: context.type.bodySmall!.copyWith(color: t.textMuted),
        ),
        if (_showErrors && _subjects.isEmpty)
          _errorText('Choose at least one subject'),
      ],
    );
  }

  Widget _hero() {
    final t = context.arena;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
          'Train your brain every day. Learn from every mistake. Rise up '
          'the rankings in your school, region and nation.',
          textAlign: TextAlign.center,
          style: context.type.bodyLarge!.copyWith(color: t.textMuted),
        ),
        const SizedBox(height: Space.xxl),
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ArtTile(kind: ArtKind.math, color: Brand.indigo, size: 48),
            SizedBox(width: Space.s),
            ArtTile(kind: ArtKind.memoryGrid, color: Brand.teal, size: 48),
            SizedBox(width: Space.s),
            ArtTile(kind: ArtKind.speedMath, color: Brand.coral, size: 48),
            SizedBox(width: Space.s),
            ArtTile(kind: ArtKind.stoneDuel, color: Brand.amber, size: 48),
          ],
        ),
        const SizedBox(height: Space.xxxl),
      ],
    );
  }

  Widget _stepHeader() {
    final t = context.arena;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.completing && _step == 0) ...[
            Text('A few quick questions', style: context.type.headlineSmall),
            const SizedBox(height: Space.xs),
            Text(
              'Mind Arena now matches practice to your BGCSE level and '
              'subjects. This takes under a minute.',
              style: context.type.bodyMedium!.copyWith(color: t.textMuted),
            ),
            const SizedBox(height: Space.l),
          ],
          Text(
            'STEP ${_step + 1} OF $_stepCount',
            style: context.type.labelSmall!.copyWith(
              color: t.accent,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: Space.s),
          ProgressBar(value: (_step + 1) / _stepCount, height: 6),
        ],
      ),
    );
  }

  Widget _primaryButton(String label, VoidCallback onPressed) => FilledButton(
    onPressed: _saving ? null : onPressed,
    child: _saving
        ? const SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: Colors.white,
            ),
          )
        : Text(label),
  );

  @override
  Widget build(BuildContext context) {
    final last = _step == _stepCount - 1;
    final List<Widget> content;
    if (widget.editing) {
      content = [
        _aboutSection(),
        const Divider(height: Space.xxxl),
        _whereSection(),
        const Divider(height: Space.xxxl),
        _subjectsSection(),
        const SizedBox(height: Space.xl),
        _primaryButton('Save', _submit),
      ];
    } else {
      content = [
        if (_step == 0 && !widget.completing) _hero(),
        _stepHeader(),
        switch (_step) {
          0 => _aboutSection(),
          1 => _whereSection(),
          _ => _subjectsSection(),
        },
        const SizedBox(height: Space.xl),
        Row(
          children: [
            if (_step > 0) ...[
              Expanded(
                child: OutlinedButton(
                  onPressed: _saving ? null : _back,
                  child: const Text('Back'),
                ),
              ),
              const SizedBox(width: Space.m),
            ],
            Expanded(
              flex: 2,
              child: _primaryButton(
                last
                    ? (widget.completing
                          ? 'Save and continue'
                          : 'Enter the Arena')
                    : 'Continue',
                _next,
              ),
            ),
          ],
        ),
      ];
    }
    return PopScope(
      // Back on steps 2–3 goes to the previous step, not out of sign-up.
      canPop: widget.editing || _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step > 0) _back();
      },
      child: Scaffold(
        appBar: widget.editing
            ? AppBar(title: const Text('Edit profile'))
            : null,
        body: SafeArea(
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(Space.xxl),
              children: [
                ContentWidth(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: content,
                    ),
                  ),
                ),
              ],
            ),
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
        duration: Motion.duration(context, Motion.standard),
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
