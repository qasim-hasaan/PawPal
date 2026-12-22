// First-run onboarding in five steps, and the recovery screen for unreadable data.
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../art.dart';
import '../copy.dart';
import '../editors.dart';
import '../kit.dart';
import '../logic/care.dart';
import '../logic/format.dart';
import '../motion.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'pets.dart' show WelcomeArch;

const _steps = ['Welcome', 'You', 'Your pet', 'Details', 'Routine', 'Ready'];
const _last = 5;

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late final AppState state = AppScope.read(context);
  late final Json draft = state.onboardingDraft;
  late final _name = TextEditingController(text: str(draft['name']));
  late final _petName = TextEditingController(text: str(draft['petName']));
  late final _breed = TextEditingController(text: str(draft['breed']));
  late String _species = str(draft['species']).isEmpty ? 'Dog' : draft['species'] as String;
  late String _birthday = str(draft['birthday']);
  final _photo = PhotoChoice();
  late final Map<String, (bool, String)> _routine = {
    for (final choice in routineChoices)
      choice.key: draft['routine'] is Map && (draft['routine'] as Map)[choice.key] != null
          ? (draft['routine'] as Map)[choice.key] as (bool, String)
          : (choice.forSpecies.split(' ').contains(_species), choice.time),
  };
  late final _weight = TextEditingController(text: draft['weightText'] as String? ?? '');
  late final _notes = TextEditingController(text: str(draft['notes']));
  late final _years = TextEditingController(text: str(draft['years']));
  late bool _breedUnsure = draft['breedUnsure'] == true;
  late bool _ageUnsure = draft['ageUnsure'] == true;
  late final Set<String> _priorities = {...?(draft['priorities'] as Set<String>?)};
  late String _alerts = str(draft['alerts']); // '', 'granted', 'denied', 'unsupported', 'later'
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _petName, _breed, _weight, _notes, _years]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Care priorities turn their routine items on or off for this species.
  void _togglePriority(String key, bool on) => setState(() {
        on ? _priorities.add(key) : _priorities.remove(key);
        for (final item in carePriorities[key]!.$2) {
          final choice = routineChoices.firstWhere((c) => c.key == item);
          final fits = choice.forSpecies.isEmpty || choice.forSpecies.split(' ').contains(_species);
          _routine[item] = (on && fits, _routine[item]!.$2);
        }
      });

  void _go(int step) {
    setState(() => _error = null);
    state.onboardingStep = step;
    state.refresh();
  }

  Future<void> _submit(int step) async {
    if (_busy) return;
    if (step == 1) {
      draft['name'] = _name.text.trim();
      return _go(2);
    }
    if (step == 2) {
      final name = _petName.text.trim();
      if (name.isEmpty) return setState(() => _error = 'Enter your pet’s name.');
      final speciesChanged = draft['species'] != null && draft['species'] != _species;
      draft
        ..['petName'] = name
        ..['species'] = _species;
      if (speciesChanged || draft['priorities'] == null) {
        // Start with the priorities this species usually needs; the person can change them on the next step.
        _priorities
          ..clear()
          ..addAll([
            for (final e in carePriorities.entries)
              if (e.value.$2.any((item) => routineChoices.firstWhere((c) => c.key == item).forSpecies.split(' ').contains(_species))) e.key,
          ]);
        draft['priorities'] = Set.of(_priorities);
      }
      if (_photo.file != null) {
        setState(() => _busy = true);
        try {
          draft['photo'] = await state.browser.crop(_photo.file!, zoom: _photo.zoom, x: _photo.x, y: _photo.y);
        } catch (_) {
          draft.remove('photo');
        } finally {
          if (mounted) setState(() => _busy = false);
        }
      }
      return _go(3);
    }
    if (step == 3) {
      final unit = prefs.unit;
      if (!_ageUnsure && _birthday.isNotEmpty && after(_birthday, state.today)) return setState(() => _error = 'The birthday cannot be in the future.');
      String birthday = _ageUnsure ? '' : _birthday;
      if (_ageUnsure && _years.text.trim().isNotEmpty) {
        final years = num.tryParse(_years.text.trim().replaceAll(',', '.'));
        if (years == null || years < 0 || years > 40) return setState(() => _error = 'Enter an estimated age from 0 to 40 years, or leave it blank.');
        // An estimate becomes a birthday that many years (and months) ago; it can be corrected on the profile.
        birthday = dateKey(localDate(state.today).subtract(Duration(days: (years * 365.25).round())));
      }
      final weightText = _weight.text.trim().replaceAll(',', '.');
      num? kg;
      if (weightText.isNotEmpty) {
        final value = num.tryParse(weightText);
        kg = value == null ? null : fromUnit(value, unit);
        if (kg == null || kg < .2 || kg > 120) return setState(() => _error = 'Enter a weight greater than 0, up to ${trimNumber(toUnit(120, unit), 0)} $unit, or leave it blank.');
      }
      draft
        ..['breed'] = _breedUnsure ? '' : _breed.text.trim()
        ..['breedUnsure'] = _breedUnsure
        ..['ageUnsure'] = _ageUnsure
        ..['years'] = _years.text.trim()
        ..['birthday'] = birthday
        ..['weight'] = kg == null ? null : num.parse(kg.toStringAsFixed(3))
        ..['weightText'] = _weight.text.trim()
        ..['notes'] = _notes.text.trim()
        ..['priorities'] = Set.of(_priorities);
      if (draft['routine'] == null) {
        for (final choice in routineChoices) {
          final group = carePriorities.entries.where((e) => e.value.$2.contains(choice.key)).firstOrNull?.key;
          final fits = choice.forSpecies.isEmpty || choice.forSpecies.split(' ').contains(_species);
          _routine[choice.key] = (group != null && _priorities.contains(group) && fits, _routine[choice.key]!.$2);
        }
      }
      return _go(4);
    }
    if (step == 4) {
      draft['routine'] = Map.of(_routine);
      final weekdayToday = state.now.weekday % 7;
      final alert = _alerts == 'granted' ? 0 : null;
      final reminders = [
        for (final choice in routineChoices)
          if (_routine[choice.key]!.$1)
            {
              'id': newId(), 'title': choice.title, 'date': state.today, 'time': _routine[choice.key]!.$2, 'repeat': choice.repeat,
              'days': choice.repeat == 'weekly' ? [weekdayToday] : <int>[], 'every': 1, 'until': '', 'category': choice.category, 'notes': '',
              'alert': ?alert,
            },
      ];
      setState(() => _busy = true);
      final saved = await state.finishOnboarding(reminders);
      if (mounted) setState(() => _busy = false);
      if (!saved && mounted) setState(() => _error = state.storageError ?? 'PawPal could not save. Check that this browser allows site storage.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final step = state.onboardingReady ? _last : state.onboardingStep;
    final width = screenWidth(context);
    final petName = str(draft['petName']).isEmpty ? 'your pet' : draft['petName'] as String;
    final pet = {'name': petName, 'species': str(draft['species']).isEmpty ? 'Dog' : draft['species']};
    Widget body = switch (step) {
      0 => _welcome(context, width),
      1 => _form([
          const H1('What should we call you?'),
          const Lede('PawPal uses it to greet you. You can leave it empty.'),
          Field(label: 'Your name', child: Input(controller: _name, label: 'Your name', maxLength: 40, autofocus: true, onSubmitted: (_) => _submit(1))),
          _actions(1, back: false),
        ]),
      2 => _form([
          const H1('Meet your pet'),
          const Lede('A name, the kind of animal and a photo if you like.'),
          Field(label: 'Pet’s name', child: Input(controller: _petName, label: 'Pet’s name', maxLength: 36, autofocus: true)),
          _speciesPick(context, width),
          PhotoField(choice: _photo, hasPhoto: false, label: 'Add a photo'),
          _actions(2),
        ]),
      3 => _form([
          H1('A few details about $petName'),
          const Lede('All optional. They help PawPal suggest a routine and show age and weight on the profile.'),
          _breedField(),
          CheckRow(value: _breedUnsure, label: 'I’m not sure of the breed', onChanged: (v) => setState(() => _breedUnsure = v)),
          _ageUnsure
              ? Field(label: 'Estimated age in years', optional: true, child: Input(controller: _years, label: 'Estimated age in years', number: true, maxLength: 4, hint: '3'))
              : _birthdayField(state),
          CheckRow(value: _ageUnsure, label: 'I don’t know the birthday', onChanged: (v) => setState(() => _ageUnsure = v)),
          Field(
            label: 'Weight',
            optional: true,
            child: Row(children: [
              Expanded(child: Input(controller: _weight, label: 'Weight in ${prefs.unit}', number: true, maxLength: 8)),
              const Gap(10),
              Segmented<String>(label: 'Weight unit', options: const {'kg': 'kg', 'lb': 'lb'}, value: prefs.unit, onChanged: state.setUnit),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(header: true, child: Text('Care priorities', style: sansStyle(14.4, weight: FontWeight.w600))),
            const Gap(4),
            const Muted('These choose which reminders are suggested next.', size: 13.6),
            const Gap(8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in carePriorities.entries) FilterPill(e.value.$1, selected: _priorities.contains(e.key), icon: _priorities.contains(e.key) ? 'check' : null, onTap: () => _togglePriority(e.key, !_priorities.contains(e.key))),
            ]),
          ]),
          Field(label: 'Short note', optional: true, child: Input(controller: _notes, label: 'Short note', maxLength: 200, lines: 2, hint: 'Loves the park loop; sensitive to chicken treats.')),
          _actions(3),
        ]),
      4 => _form([
          H1('$petName’s starter routine'),
          const Lede('Pick what you do and set the times. Everything can change later.'),
          _routinePicks(context),
          _alertsPrompt(context, petName),
          _actions(4),
        ]),
      _ => _ready(context, pet),
    };
    return Align(
      alignment: Alignment.center,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 1160, minHeight: MediaQuery.sizeOf(context).height - 88),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (step > 0) ...[
            Center(
              child: SizedBox(
                width: (width * .7).clamp(0, 260).toDouble(),
                child: PawPathLine(count: _steps.length, reached: step + 1, height: 26, nodeRadius: 6, label: 'Step ${step + 1} of ${_steps.length}: ${_steps[step]}'),
              ),
            ),
            const Gap(22),
          ],
          body,
          if (step > 0 && step < _last) ...[
            const Gap(22),
            Center(
              child: LinkBtn('Skip setup', onPressed: () {
                state.skipOnboarding(step == 1 ? _name.text.trim() : str(draft['name']));
                context.go('/pets');
              }),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _welcome(BuildContext context, double width) {
    final p = context.pal;
    final copy = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.asset('assets/images/pawpal-192.png', width: 36, height: 36, excludeFromSemantics: true, errorBuilder: (_, _, _) => PawIcon('paw', size: 36, color: p.forest))),
        const Gap(10),
        Text('PawPal', style: serifStyle(21.6)),
      ]),
      const Gap(18),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: H1('Every little moment of care matters.', size: (25.6 + .036 * width).clamp(40, 68.8).toDouble()),
      ),
      const Gap(18),
      const Lede('Plan meals, walks and medicine, keep a health journal, and remember the good days. Everything stays on this device.'),
      const Gap(18),
      Wrap(spacing: 10, runSpacing: 10, children: [
        Btn('Get started', style: BtnStyle.primary, large: true, onPressed: () => _go(1)),
        Btn('Explore with Milo', large: true, onPressed: () {
          state.enterDemo();
          context.go('/today');
        }),
      ]),
      const Gap(18),
      const Muted('Milo is a sample dog. Exploring him never mixes with your own pets.', size: 13.8),
      const Gap(10),
      LinkBtn('I already have a backup', icon: 'upload', onPressed: () => restoreFromFile(context)),
    ]);
    final height = MediaQuery.sizeOf(context).height;
    if (width <= 640) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: SizedBox(width: (width - 32).clamp(0, 360).toDouble(), height: (height * .42).clamp(0, 360).toDouble(), child: const WelcomeArch(radius: 28))),
        const Gap(24),
        copy,
      ]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Expanded(
        flex: 100,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: height * .76),
          child: const AspectRatio(aspectRatio: 4 / 5, child: WelcomeArch(radius: 28)),
        ),
      ),
      SizedBox(width: (width * .05).clamp(24, 72).toDouble()),
      Expanded(flex: 105, child: copy),
    ]);
  }

  Widget _form(List<Widget> children) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, child) in children.indexed) ...[if (i > 0) const Gap(18), child],
            if (_error != null) ...[const Gap(12), Semantics(liveRegion: true, child: Text(_error!, style: sansStyle(15, weight: FontWeight.w600, color: context.pal.error)))],
          ]),
        ),
      );

  Widget _actions(int step, {bool back = true}) => Wrap(spacing: 10, runSpacing: 10, children: [
        if (back) Btn('Back', icon: 'left', large: true, onPressed: () => _go(step - 1)),
        Btn('Continue', style: BtnStyle.primary, large: true, onPressed: _busy ? null : () => _submit(step)),
      ]);

  Widget _breedField() => Field(label: 'Breed', optional: true, child: Input(controller: _breed, label: 'Breed', maxLength: 48));
  Widget _birthdayField(AppState state) => Field(
        label: 'Birthday',
        optional: true,
        child: DateInput(label: 'Birthday', value: _birthday, optional: true, last: state.today, onChanged: (v) => setState(() => _birthday = v)),
      );

  Widget _speciesPick(BuildContext context, double width) {
    final p = context.pal;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Semantics(header: true, child: Text('Species', style: sansStyle(14.4, weight: FontWeight.w600))),
      const Gap(8),
      Grid(columns: width <= 640 ? 3 : 5, gap: 8, children: [
        for (final name in species)
          Semantics(
            inMutuallyExclusiveGroup: true,
            checked: _species == name,
            button: true,
            label: name,
            excludeSemantics: true, onTap: () => setState(() => _species = name),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => setState(() => _species = name),
              child: AnimatedContainer(
                duration: Motion.micro,
                padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
                decoration: BoxDecoration(
                  color: _species == name ? p.mint : p.paper,
                  border: Border.all(color: _species == name ? p.forest : p.line, width: 1.5),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(children: [
                  Companion(pet: {'species': name}, size: 64),
                  const Gap(4),
                  Text(name, style: sansStyle(14, weight: FontWeight.w600, color: _species == name ? p.mintInk : p.ink)),
                ]),
              ),
            ),
          ),
      ]),
    ]);
  }

  Widget _routinePicks(BuildContext context) {
    final p = context.pal;
    return Column(children: [
      for (final choice in routineChoices)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: p.line))),
          child: Row(children: [
            Expanded(
              child: CheckRow(
                value: _routine[choice.key]!.$1,
                label: choice.title,
                onChanged: (v) => setState(() => _routine[choice.key] = (v, _routine[choice.key]!.$2)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(choice.title, style: sansStyle(16, weight: FontWeight.w600)),
                  Muted(switch (choice.repeat) { 'weekly' => 'Once a week', 'monthly' => 'Once a month', _ => 'Every day' }, size: 14),
                ]),
              ),
            ),
            const Gap(12),
            SizedBox(
              width: 140,
              child: TimeInput(
                label: 'Time for ${choice.title}',
                value: _routine[choice.key]!.$2,
                onChanged: (v) => setState(() => _routine[choice.key] = (_routine[choice.key]!.$1, v)),
              ),
            ),
          ]),
        ),
    ]);
  }


  /// b5: offer alerts once, with what happens for each browser answer.
  Widget _alertsPrompt(BuildContext context, String petName) {
    final p = context.pal;
    final (title, body) = switch (_alerts) {
      'granted' => ('Alerts are on', 'Each reminder alerts you at its time while PawPal is open. Change this per reminder or in Settings.'),
      'denied' => ('Alerts are blocked', 'This browser blocked notifications. Today and the Inbox still show everything; you can allow alerts later in Settings.'),
      'unsupported' => ('Alerts are not available here', 'This browser cannot show alerts. Today and the Inbox still show everything.'),
      'later' => ('No alerts for now', 'You can turn alerts on any time in Settings.'),
      _ => ('Gentle nudges, right on time', 'PawPal can alert you for $petName’s scheduled care while it is open in a tab. Nothing else, ever.'),
    };
    return Grow(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: p.butter, borderRadius: BorderRadius.circular(20)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          PawIcon(_alerts == 'granted' ? 'bell' : _alerts.isEmpty ? 'bell' : 'bell-off', color: p.butterInk),
          const Gap(12),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: sansStyle(16.5, weight: FontWeight.w700, color: p.butterInk)),
                const Gap(2),
                Text(body, style: sansStyle(15, color: p.butterInk)),
                if (_alerts.isEmpty) ...[
                  const Gap(10),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    Btn('Enable alerts', icon: 'bell', small: true, onPressed: () async {
                      final answer = await state.enableAlerts();
                      if (!mounted) return;
                      setState(() => _alerts = draft['alerts'] = answer == 'granted' ? 'granted' : answer == 'unsupported' ? 'unsupported' : 'denied');
                    }),
                    Btn('Not now', small: true, onPressed: () => setState(() => _alerts = draft['alerts'] = 'later')),
                  ]),
                ],
              ]),
            ),
          ),
        ]),
      ),
    );
  }
  Widget _ready(BuildContext context, Json pet) {
    final count = (draft['count'] as int?) ?? 0;
    final name = str(draft['name']);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Column(children: [
          Companion(pet: pet, mood: 'happy', label: '${pet['name']}, happy', size: 170),
          const Gap(16),
          Text('${name.isNotEmpty ? 'Welcome, $name.' : 'Welcome.'} ${pet['name']}’s day is ready.',
              textAlign: TextAlign.center, style: serifStyle((21.6 + .017 * screenWidth(context)).clamp(29.6, 40.8).toDouble(), height: 1.08, spacing: -.025)),
          const Gap(16),
          Text(
            '${count > 0 ? '$count reminder${count == 1 ? '' : 's'} added to the calendar.' : 'Add reminders from Today whenever you are ready.'} Tick them off as you go and the leash line fills in.',
            textAlign: TextAlign.center,
            style: sansStyle(16.8, color: context.pal.ink2),
          ),
          const Gap(16),
          Btn('Open today', style: BtnStyle.primary, large: true, onPressed: () {
            state.resetOnboarding();
            context.go('/today');
          }),
        ]),
      ),
    );
  }
}

class RecoveryScreen extends StatelessWidget {
  const RecoveryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Companion(pet: {'species': 'Dog'}, mood: 'curious', size: 120),
            const Gap(16),
            const H1('PawPal could not read its saved data'),
            const Gap(16),
            Lede('The data in this browser is damaged or from an unknown version (${state.loadError}). Nothing has been changed or deleted.'),
            const Gap(16),
            Wrap(spacing: 10, runSpacing: 10, children: [
              Btn('Download the saved data', icon: 'download', onPressed: state.recoveryExport),
              Btn('Restore from a backup', icon: 'upload', onPressed: () => restoreFromFile(context)),
              Btn('Start fresh and keep a copy', style: BtnStyle.danger, onPressed: state.recoveryReset),
            ]),
            const Gap(16),
            const Muted('Starting fresh moves the unreadable data to a separate storage key instead of deleting it.', size: 13.8),
          ]),
        ),
      ),
    );
  }
}
