// Dialogs and editors: pets, reminders, journal entries, expenses, memories, tasks, confirmations,
// backups, the search palette and the More sheet. Ported from app.mjs and views/forms.mjs.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'art.dart';
import 'browser/browser.dart';
import 'copy.dart';
import 'logic/backup.dart';
import 'logic/care.dart';
import 'logic/format.dart';
import 'logic/insights.dart';
import 'logic/local.dart';
import 'logic/storage.dart';
import 'screens/services.dart' show editProvider;
import 'state.dart';
import 'theme.dart';
import 'widgets.dart';

// ---------- the dialog frame ----------

/// Shows [editor] as a centred dialog, or as a sheet from the bottom on narrow screens.
/// Completes with true when the editor was submitted successfully.
Future<bool> openEditor(BuildContext context, Widget editor) async {
  final reduced = AppScope.read(context).reducedMotion;
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: const Color(0x80101C18),
    transitionDuration: reduced ? Duration.zero : Motion.sheet,
    pageBuilder: (context, _, _) => editor,
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(parent: animation, curve: Motion.easeOut, reverseCurve: Motion.easeIn);
      if (isNarrow(context) || screenWidth(context) <= 899) {
        return SlideTransition(position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(curved), child: child);
      }
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, .03), end: Offset.zero).animate(curved),
          child: ScaleTransition(scale: Tween(begin: .98, end: 1.0).animate(curved), child: child),
        ),
      );
    },
  );
  return result == true;
}

class Editor extends StatefulWidget {
  const Editor({super.key, required this.title, required this.body, this.submitLabel = 'Save', this.onSubmit, this.extras = const [], this.wide = false, this.danger = false});
  final String title;
  final Widget body;
  final String? submitLabel;

  /// Returns a problem to show, or null when done (the dialog then closes).
  final FutureOr<String?> Function()? onSubmit;
  final List<Widget> extras;
  final bool wide, danger;

  @override
  State<Editor> createState() => EditorState();
}

class EditorState extends State<Editor> {
  bool _busy = false;
  String? _error;

  void showError(String? message) => setState(() => _error = message);

  Future<void> submit() async {
    if (_busy || widget.onSubmit == null) return;
    setState(() => _busy = true);
    try {
      final problem = await widget.onSubmit!();
      if (!mounted) return;
      if (problem == null) {
        Navigator.of(context).pop(true);
      } else {
        // An empty problem means "stay open": multi-step dialogs move to their next step.
        setState(() => _error = problem.isEmpty ? null : problem);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final size = MediaQuery.sizeOf(context);
    final sheet = size.width <= 899;
    final radius = sheet ? const BorderRadius.vertical(top: Radius.circular(24)) : BorderRadius.circular(24);
    final hasActions = widget.submitLabel != null || widget.extras.isNotEmpty;
    return Align(
      alignment: sheet ? Alignment.bottomCenter : Alignment.center,
      child: Padding(
        padding: sheet ? EdgeInsets.zero : const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: sheet ? size.width : (widget.wide ? 760 : 560),
            maxHeight: sheet ? size.height * .92 : math.min(size.height * .88, 820),
          ),
          child: Material(
            color: p.ground,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            elevation: 24,
            shadowColor: Colors.black54,
            child: Semantics(
              scopesRoute: true,
              namesRoute: true,
              label: widget.title,
              explicitChildNodes: true,
              child: CallbackShortcuts(
                bindings: {const SingleActivator(LogicalKeyboardKey.enter, control: true): submit},
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 18, 20, 8),
                    child: Row(children: [
                      Expanded(child: H2(widget.title, size: 22.4)),
                      IconBtn('close', label: 'Close', onPressed: () => Navigator.of(context).pop()),
                    ]),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(22, 8, 22, 18),
                      child: FocusTraversalGroup(child: widget.body),
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
                      child: Semantics(liveRegion: true, child: Text(_error!, style: sansStyle(15, weight: FontWeight.w600, color: p.error))),
                    ),
                  if (hasActions)
                    Container(
                      padding: EdgeInsets.fromLTRB(22, 12, 22, 14 + MediaQuery.paddingOf(context).bottom),
                      decoration: BoxDecoration(color: p.ground, border: Border(top: BorderSide(color: p.line))),
                      child: Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        Wrap(spacing: 8, runSpacing: 8, children: widget.extras),
                        if (widget.submitLabel != null)
                          Btn(widget.submitLabel!,
                              style: widget.danger ? BtnStyle.danger : BtnStyle.primary, onPressed: _busy ? null : submit),
                      ]),
                    ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String? _text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
String _saveFailed(AppState state) => state.storageError ?? 'PawPal could not save this change.';

// ---------- confirmations ----------

Future<bool> confirm(BuildContext context,
    {required String title, required String text, String label = 'Delete', String? confirmText, required FutureOr<bool> Function() run}) {
  return openEditor(context, _Confirm(title: title, text: text, label: label, confirmText: confirmText, run: run));
}

class _Confirm extends StatefulWidget {
  const _Confirm({required this.title, required this.text, required this.label, this.confirmText, required this.run});
  final String title, text, label;
  final String? confirmText;
  final FutureOr<bool> Function() run;
  @override
  State<_Confirm> createState() => _ConfirmState();
}

class _ConfirmState extends State<_Confirm> {
  bool _sure = false;
  @override
  Widget build(BuildContext context) => Editor(
        title: widget.title,
        submitLabel: widget.label,
        danger: true,
        extras: [Btn('Cancel', onPressed: () => Navigator.of(context).pop())],
        body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.text),
          if (widget.confirmText != null) ...[const Gap(8), CheckRow(value: _sure, label: widget.confirmText!, onChanged: (v) => setState(() => _sure = v))],
        ]),
        onSubmit: () async {
          if (widget.confirmText != null && !_sure) return 'Tick the box to confirm.';
          final state = AppScope.read(context);
          return await widget.run() ? null : _saveFailed(state);
        },
      );
}

Future<void> showMessage(BuildContext context, String title, List<String> lines) => openEditor(
      context,
      Builder(
        builder: (context) => Editor(
          title: title,
          submitLabel: null,
          extras: [Btn('Close', onPressed: () => Navigator.of(context).pop())],
          body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (i, line) in lines.indexed) Padding(padding: const EdgeInsets.only(bottom: 8), child: i == 0 ? Text(line) : Muted(line)),
          ]),
        ),
      ),
    );

// ---------- photos in forms ----------

/// A chosen photo and its crop, before it is saved.
class PhotoChoice {
  PickedFile? file;
  ui.Image? image;
  double zoom = 1, x = .5, y = .5;
  bool remove = false;
}

/// Saves a newly chosen photo and returns its id; the caller deletes the old one after the data is saved.
Future<String?> storeChosenPhoto(AppState state, PhotoChoice choice) async {
  final file = choice.file;
  if (file == null) return null;
  final photo = await state.browser.crop(file, zoom: choice.zoom, x: choice.x, y: choice.y);
  return state.storePhoto(photo);
}

/// Square photo picker with zoom and position sliders. Used by pets, memories and onboarding.
class PhotoField extends StatefulWidget {
  const PhotoField({super.key, required this.choice, required this.hasPhoto, this.label = 'Add photo'});
  final PhotoChoice choice;
  final bool hasPhoto;
  final String label;
  @override
  State<PhotoField> createState() => _PhotoFieldState();
}

class _PhotoFieldState extends State<PhotoField> {
  String? _error;

  Future<void> _pick() async {
    final state = AppScope.read(context);
    setState(() => _error = null);
    final file = await state.browser.pickFile('image/*');
    if (file == null || !mounted) return;
    try {
      if (!file.type.startsWith('image/')) throw const FormatException('Choose an image file (JPEG, PNG, WebP or HEIC converted by your device).');
      if (file.size > 25000000) throw const FormatException('This image is larger than 25 MB. Choose a smaller one.');
      await state.browser.checkImage(file);
      ui.Image? image;
      try {
        image = await decodeImage(file.bytes);
      } catch (_) {
        throw const FormatException('This image could not be opened. Try a JPEG or PNG.');
      }
      if (!mounted) return;
      setState(() {
        widget.choice
          ..file = file
          ..image = image
          ..zoom = 1
          ..x = .5
          ..y = .5;
      });
    } on FormatException catch (problem) {
      setState(() => _error = problem.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = widget.choice;
    final side = isNarrow(context) ? 96.0 : 120.0;
    Widget slider(String label, double value, double min, double max, ValueChanged<double> set) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Muted(label, size: 12.8),
          SizedBox(
            height: 32,
            child: Slider(value: value, min: min, max: max, label: label, semanticFormatterCallback: (v) => '$label ${v.toStringAsFixed(2)}', onChanged: (v) => setState(() => set(v))),
          ),
        ]);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(999), bottom: Radius.circular(16)),
        child: Container(
          width: side,
          height: side,
          color: p.sand,
          alignment: Alignment.center,
          padding: c.image == null ? const EdgeInsets.all(6) : EdgeInsets.zero,
          child: c.image == null
              ? Text(widget.hasPhoto ? 'Current photo kept' : 'No photo', textAlign: TextAlign.center, style: sansStyle(12.8, color: p.ink2))
              : Semantics(label: 'Photo preview', image: true, child: CustomPaint(size: Size.square(side), painter: _CropPainter(c.image!, c.zoom, c.x, c.y))),
        ),
      ),
      const Gap(14),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Btn(widget.hasPhoto || c.file != null ? 'Replace photo' : widget.label, icon: 'camera', small: true, onPressed: _pick),
          if (widget.hasPhoto && c.file == null) CheckRow(value: c.remove, label: 'Remove photo', onChanged: (v) => setState(() => c.remove = v)),
          if (c.image != null) ...[
            const Gap(6),
            slider('Zoom', c.zoom, 1, 3, (v) => c.zoom = v),
            slider('Left to right', c.x, 0, 1, (v) => c.x = v),
            slider('Top to bottom', c.y, 0, 1, (v) => c.y = v),
          ],
          if (_error != null) Semantics(liveRegion: true, child: Text(_error!, style: sansStyle(15, weight: FontWeight.w600, color: p.error))),
        ]),
      ),
    ]);
  }
}

class _CropPainter extends CustomPainter {
  _CropPainter(this.image, this.zoom, this.x, this.y);
  final ui.Image image;
  final double zoom, x, y;
  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(image.width, image.height) / zoom;
    final src = Rect.fromLTWH((image.width - side) * x, (image.height - side) * y, side, side);
    canvas.drawImageRect(image, src, Offset.zero & size, Paint()..filterQuality = FilterQuality.medium);
  }

  @override
  bool shouldRepaint(_CropPainter old) => old.zoom != zoom || old.x != x || old.y != y || old.image != image;
}

// ---------- pets ----------

Future<void> editPet(BuildContext context, [Json? pet]) async {
  final router = GoRouter.of(context);
  final added = await openEditor(context, PetEditor(pet: pet));
  if (added && pet == null) router.go('/today');
}

class PetEditor extends StatefulWidget {
  const PetEditor({super.key, this.pet});
  final Json? pet;
  @override
  State<PetEditor> createState() => _PetEditorState();
}

class _PetEditorState extends State<PetEditor> {
  late final Json pet = widget.pet ?? {};
  late final _c = {
    for (final key in ['name', 'breed', 'color', 'traits', 'favorites', 'allergies', 'medical', 'microchip', 'clinic', 'emergency'])
      key: TextEditingController(text: str(pet[key])),
  };
  late String _species = str(pet['species']).isEmpty ? 'Dog' : pet['species'] as String;
  late String _sex = str(pet['sex']);
  late String _birthday = str(pet['birthday']), _adoption = str(pet['adoption']);
  late bool _more = const ['birthday', 'sex', 'color', 'adoption', 'traits', 'favorites', 'allergies', 'medical', 'microchip', 'emergency', 'clinic'].any((k) => truthy(pet[k]));
  final _photo = PhotoChoice();

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<String?> _submit() async {
    final state = AppScope.read(context);
    final name = _c['name']!.text.trim();
    if (name.isEmpty) return 'Name is required.';
    if (_birthday.isNotEmpty && after(_birthday, state.today)) return 'The birthday cannot be in the future.';
    String? photoId = pet['photoId'] as String?;
    String? newPhoto;
    try {
      newPhoto = await storeChosenPhoto(state, _photo);
    } catch (_) {
      return 'The photo could not be saved. Your browser may be blocking site storage.';
    }
    if (newPhoto != null) {
      photoId = newPhoto;
    } else if (_photo.remove) {
      photoId = null;
    }
    final editing = widget.pet != null;
    final next = compact({
      ...pet,
      'id': pet['id'] ?? newId(),
      'name': name,
      'species': _species,
      'breed': _text(_c['breed']!),
      'photoId': photoId,
      'birthday': _birthday.isEmpty ? null : _birthday,
      'sex': _sex.isEmpty ? null : _sex,
      'color': _text(_c['color']!),
      'adoption': _adoption.isEmpty ? null : _adoption,
      for (final key in ['traits', 'favorites', 'allergies', 'medical', 'microchip', 'emergency', 'clinic']) key: _text(_c[key]!),
    });
    if (photoId != null) next.remove('sample');
    final saved = state.commit((draft) {
      if (editing) {
        final list = draft['pets'] as List;
        list[list.indexWhere((item) => (item as Map)['id'] == pet['id'])] = next;
      } else {
        (draft['pets'] as List).add(next);
        draft['activePetId'] = next['id'];
      }
    }, message: editing ? 'Profile saved' : '$name added');
    if (!saved) {
      await state.deletePhoto(newPhoto);
      return _saveFailed(state);
    }
    if (pet['photoId'] != null && pet['photoId'] != photoId) state.deletePhoto(pet['photoId'] as String);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final narrow = isNarrow(context);
    Widget row(Widget a, Widget b) => narrow ? Column(children: [a, const Gap(12), b]) : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const Gap(12), Expanded(child: b)]);
    Widget input(String key, String label, {int max = 120, String? hint, int lines = 1}) =>
        Field(label: label, child: Input(controller: _c[key]!, label: label, maxLength: max, hint: hint, lines: lines));
    return Editor(
      title: widget.pet != null ? 'Edit ${pet['name']}' : 'Add a pet',
      submitLabel: widget.pet != null ? 'Save profile' : 'Add pet',
      onSubmit: _submit,
      extras: [
        if (widget.pet != null)
          Btn('Delete', icon: 'trash', style: BtnStyle.danger, onPressed: () async {
            Navigator.of(context).pop();
            await deletePetForever(context, pet['id'] as String);
          }),
      ],
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Field(label: 'Name', child: Input(controller: _c['name']!, label: 'Name', maxLength: 36, autofocus: true)),
        const Gap(14),
        row(
          Field(label: 'Species', child: Select(label: 'Species', value: _species, options: {for (final s in species) s: s}, onChanged: (v) => setState(() => _species = v))),
          Field(label: 'Breed', optional: true, child: Input(controller: _c['breed']!, label: 'Breed', maxLength: 48)),
        ),
        const Gap(14),
        PhotoField(choice: _photo, hasPhoto: pet['photoId'] != null),
        const Gap(10),
        Container(
          decoration: BoxDecoration(border: Border(top: BorderSide(color: p.line))),
          padding: const EdgeInsets.only(top: 10),
          child: Semantics(
            expanded: _more,
            button: true,
            child: InkWell(
              onTap: () => setState(() => _more = !_more),
              child: SizedBox(
                height: 44,
                child: Row(children: [
                  AnimatedRotation(turns: _more ? 0 : -.25, duration: Motion.micro, child: PawIcon('down', size: 18, color: p.ink)),
                  const Gap(8),
                  Text('More details', style: sansStyle(15, weight: FontWeight.w600)),
                  const Gap(8),
                  Muted('all optional', size: 15),
                ]),
              ),
            ),
          ),
        ),
        if (_more) ...[
          const Gap(12),
          row(
            Field(label: 'Birthday', child: DateInput(label: 'Birthday', value: _birthday, last: state.today, optional: true, onChanged: (v) => setState(() => _birthday = v))),
            Field(label: 'Sex', child: Select(label: 'Sex', value: _sex, options: sexes, onChanged: (v) => setState(() => _sex = v))),
          ),
          const Gap(12),
          row(
            input('color', 'Colour', max: 40, hint: 'Golden, black and white'),
            Field(label: 'Adoption date', child: DateInput(label: 'Adoption date', value: _adoption, optional: true, onChanged: (v) => setState(() => _adoption = v))),
          ),
          const Gap(12),
          input('traits', 'Personality', hint: 'Gentle, curious, scared of thunder'),
          const Gap(12),
          input('favorites', 'Favourite things'),
          const Gap(12),
          input('allergies', 'Allergies'),
          const Gap(12),
          input('medical', 'Medical notes', max: 600, lines: 2),
          const Gap(12),
          row(input('microchip', 'Microchip number', max: 40), input('clinic', 'Usual vet clinic', max: 80)),
          const Gap(12),
          input('emergency', 'Emergency contact', hint: 'Name and phone number'),
        ],
      ]),
    );
  }
}

Future<void> archivePet(BuildContext context, String id) {
  final state = AppScope.read(context);
  final name = state.petById(id)?['name'];
  return confirm(context,
      title: 'Archive $name?',
      label: 'Archive',
      text: '$name will be hidden from Today, Calendar and the inbox. All records stay, and you can restore $name from Pets at any time.',
      run: () => state.archivePet(id));
}

Future<void> deletePetForever(BuildContext context, String id) async {
  final state = AppScope.read(context);
  final router = GoRouter.of(context);
  final name = state.petById(id)?['name'];
  final deleted = await confirm(context,
      title: 'Delete $name permanently?',
      text: 'This deletes $name’s profile, reminders, task history, journal, memories, photos and expenses. It cannot be undone. To keep the records, archive $name instead.',
      label: 'Delete permanently',
      confirmText: 'I understand $name’s records will be gone',
      run: () => state.deletePet(id));
  if (deleted) router.go('/pets');
}

// ---------- reminders ----------

/// [day] is the date a new reminder starts on; [occurrence] the day being edited in a series.
Future<void> editReminder(BuildContext context, {Json? reminder, String? occurrence, String? day}) {
  final state = AppScope.read(context);
  if (reminder == null && state.activePet == null) return editPet(context);
  final start = day ?? state.today;
  return openEditor(context, ReminderEditor(reminder: reminder, occurrence: occurrence, day: before(start, state.today) ? state.today : start));
}

class ReminderEditor extends StatefulWidget {
  const ReminderEditor({super.key, this.reminder, this.occurrence, required this.day});
  final Json? reminder;
  final String? occurrence;
  final String day;
  @override
  State<ReminderEditor> createState() => _ReminderEditorState();
}

class _ReminderEditorState extends State<ReminderEditor> {
  late final Json r = widget.reminder ?? {'date': widget.day, 'time': '08:00', 'repeat': 'once', 'category': 'other', 'days': <int>[], 'every': 2, 'until': '', 'notes': '', 'title': ''};
  late final _title = TextEditingController(text: str(r['title']));
  late final _notes = TextEditingController(text: str(r['notes']));
  late final _every = TextEditingController(text: '${math.max(2, (r['every'] as num?)?.toInt() ?? 2)}');
  late String? _scope = widget.reminder != null && r['repeat'] != 'once' && widget.occurrence != null ? 'future' : null;
  late String _date = _scope != null ? widget.occurrence! : r['date'] as String;
  late String _time = r['time'] as String;
  late String _category = r['category'] as String;
  late String _repeat = r['repeat'] as String;
  late final Set<int> _days = {...((r['days'] as List?)?.isNotEmpty == true ? (r['days'] as List).cast<int>() : [weekday(r['date'] as String)])};
  late String _until = str(r['until']);
  late String? _petId = AppScope.read(context).activePet?['id'] as String?;
  late int _alert = (r['alert'] as num?)?.toInt() ?? -1;
  bool _confirmDuplicate = false;

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    _every.dispose();
    super.dispose();
  }

  void _set(VoidCallback change) => setState(() {
        change();
        _confirmDuplicate = false;
      });

  String get _kind => _scope == 'one' ? 'once' : _repeat;

  Future<String?> _submit() async {
    final state = AppScope.read(context);
    final title = _title.text.trim();
    if (title.isEmpty) return 'Reminder name is required.';
    final scope = _scope ?? 'all';
    final repeat = _kind;
    if (!isDateKey(_date) || !isTime(_time)) return 'Choose a date and time.';
    final days = _days.toList()..sort();
    if (repeat == 'weekly' && days.isEmpty) return 'Choose at least one day of the week.';
    final every = num.tryParse(_every.text.trim())?.round() ?? 0;
    if (repeat == 'interval' && !(every >= 2 && every <= 365)) return 'Choose a gap between 2 and 365 days.';
    final until = repeat == 'once' ? '' : _until;
    if (until.isNotEmpty && before(until, _date)) return 'The end date is before the start date.';
    final reminder = widget.reminder;
    final next = <String, dynamic>{
      'id': reminder?['id'] ?? newId(),
      'petId': reminder?['petId'] ?? _petId ?? state.activePet!['id'],
      'title': title,
      'date': _date,
      'time': _time,
      'category': _category,
      'repeat': repeat,
      'days': repeat == 'weekly' ? days : <int>[],
      'every': repeat == 'interval' ? every : 1,
      'until': until,
      'notes': _notes.text.trim(),
      if (reminder?['fromSeries'] != null) 'fromSeries': reminder!['fromSeries'],
      if (reminder?['linkedEntryId'] != null && scope == 'all') 'linkedEntryId': reminder!['linkedEntryId'],
      if (reminder?['bookingId'] != null && scope == 'all') 'bookingId': reminder!['bookingId'],
      if (_alert >= 0) 'alert': _alert,
    };
    if (!_confirmDuplicate && scope != 'one') {
      final duplicate = findDuplicate(state.data!, next, reminder?['id'] as String?);
      if (duplicate != null) {
        setState(() => _confirmDuplicate = true);
        return '“${duplicate['title']}” at ${formatTime(duplicate['time'] as String)} is already planned on some of the same days. Save again to keep both.';
      }
    }
    final occurrence = widget.occurrence;
    final saved = state.commit((draft) {
      final list = draft['reminders'] as List;
      if (reminder == null) {
        list.add(next);
      } else if (reminder['repeat'] == 'once' || scope == 'all' || occurrence == null) {
        list[list.indexWhere((item) => (item as Map)['id'] == reminder['id'])] = next;
      } else if (scope == 'one') {
        editOccurrence(draft, reminder['id'] as String, occurrence, next, newId());
      } else {
        editFuture(draft, reminder['id'] as String, occurrence, next, newId());
      }
    }, message: 'Reminder saved');
    return saved ? null : _saveFailed(state);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final narrow = isNarrow(context);
    final pets = state.visiblePets;
    final reminder = widget.reminder;
    final kind = _kind;
    final preview = isDateKey(_date)
        ? describeSchedule({'date': _date, 'time': _time, 'repeat': kind, 'days': _days.toList(), 'every': num.tryParse(_every.text)?.round() ?? 2, 'until': _until})
        : '';
    final forPet = state.petById(reminder?['petId'] as String? ?? _petId)?['name'];
    final schedule = preview.endsWith('.') ? preview.substring(0, preview.length - 1) : preview;
    final summary = [
      if (forPet != null) ...['For $forPet', if (schedule.isNotEmpty) schedule[0].toLowerCase() + schedule.substring(1)] else schedule,
      if (_alert >= 0) 'alert ${alertChoices[_alert]!.toLowerCase()}',
    ].where((s) => s.isNotEmpty).join(', ');
    Widget row(Widget a, Widget b) => narrow ? Column(children: [a, const Gap(12), b]) : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const Gap(12), Expanded(child: b)]);
    return Editor(
      title: reminder != null ? 'Edit reminder' : 'New reminder${state.activePet != null ? ' for ${state.activePet!['name']}' : ''}',
      submitLabel: 'Save reminder',
      onSubmit: _submit,
      extras: [
        if (reminder != null) ...[
          Btn('Delete', icon: 'trash', style: BtnStyle.danger, onPressed: () async {
            final navigator = Navigator.of(context);
            final deleted = await confirm(context,
                title: 'Delete this reminder?',
                text: reminder['repeat'] == 'once'
                    ? 'This removes the reminder.'
                    : 'This removes every date of this reminder and its task history. To stop it from today on, edit it and set an end date instead.',
                run: () => state.deleteReminder(reminder['id'] as String));
            if (deleted && navigator.mounted) navigator.pop();
          }),
          Btn('Duplicate', icon: 'copy', onPressed: () {
            final copyId = state.duplicateReminder(reminder['id'] as String);
            if (copyId == null) return;
            final navigator = Navigator.of(context);
            navigator.pop();
            editReminder(navigator.context, reminder: state.reminder(copyId));
          }),
        ],
      ],
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_scope != null) ...[
          Choices<String>(
            label: 'Apply changes to',
            vertical: true,
            value: _scope!,
            options: const {'one': 'This occurrence only', 'future': 'This and future occurrences', 'all': 'The entire series'},
            onChanged: (v) => _set(() {
              _scope = v;
              _date = v == 'all' ? r['date'] as String : widget.occurrence!;
            }),
          ),
          const Gap(14),
        ],
        Field(label: 'Reminder name', child: Input(controller: _title, label: 'Reminder name', maxLength: 64, hint: 'Morning walk', autofocus: true, onChanged: (_) => _set(() {}))),
        if (reminder == null && pets.length > 1) ...[
          const Gap(14),
          Field(label: 'Pet', child: Select(label: 'Pet', value: _petId, options: {for (final pet in pets) pet['id'] as String?: pet['name'] as String}, onChanged: (v) => _set(() => _petId = v))),
        ],
        const Gap(14),
        row(
          Field(label: _scope == null || _scope == 'all' ? 'Starts' : 'Date', child: DateInput(label: 'Date', value: _date, onChanged: (v) => _set(() => _date = v))),
          Field(label: 'Time', child: TimeInput(label: 'Time', value: _time, onChanged: (v) => _set(() => _time = v))),
        ),
        const Gap(14),
        Field(label: 'Alert', child: Select<int>(label: 'Alert', value: alertChoices.containsKey(_alert) ? _alert : -1, options: alertChoices, onChanged: (v) => _set(() => _alert = v))),
        if (_alert >= 0 && state.settings['alerts'] != true) ...[
          const Gap(4),
          const Muted('Turn on alerts in Settings to be notified while PawPal is open. The reminder still shows on Today.', size: 13.4),
        ],
        const Gap(14),
        Field(
          label: 'Category',
          child: Select(label: 'Category', value: _category, options: {for (final e in categories.entries) e.key: e.value.label}, onChanged: (v) => _set(() => _category = v)),
        ),
        if (_scope != 'one') ...[
          const Gap(14),
          Field(label: 'Repeat', child: Select(label: 'Repeat', value: _repeat, options: repeats, onChanged: (v) => _set(() => _repeat = v))),
        ],
        if (kind == 'weekly') ...[
          const Gap(14),
          Text('On these days', style: sansStyle(14.4, weight: FontWeight.w600)),
          const Gap(8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final d in const [1, 2, 3, 4, 5, 6, 0])
              Semantics(
                toggled: _days.contains(d),
                button: true,
                label: weekdayName(d),
                excludeSemantics: true, onTap: () => _set(() => _days.contains(d) ? _days.remove(d) : _days.add(d)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _set(() => _days.contains(d) ? _days.remove(d) : _days.add(d)),
                  child: Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _days.contains(d) ? p.pine : p.paper,
                      border: Border.all(color: _days.contains(d) ? p.pine : p.lineStrong),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(weekdayName(d, short: true).substring(0, 2), style: sansStyle(14, weight: FontWeight.w600, color: _days.contains(d) ? p.onPine : p.ink)),
                  ),
                ),
              ),
          ]),
        ],
        if (kind == 'interval') ...[
          const Gap(14),
          Field(label: 'Every how many days', child: Input(controller: _every, label: 'Every how many days', number: true, maxLength: 3, onChanged: (_) => _set(() {}))),
        ],
        if (kind != 'once') ...[
          const Gap(14),
          Field(label: 'Ends', optional: true, child: DateInput(label: 'Ends', value: _until, optional: true, onChanged: (v) => _set(() => _until = v))),
        ],
        const Gap(14),
        Field(label: 'Notes', optional: true, child: Input(controller: _notes, label: 'Notes', maxLength: 600, lines: 2, onChanged: (_) => _set(() {}))),
        const Gap(14),
        Semantics(
          liveRegion: true,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: p.peach, borderRadius: BorderRadius.circular(14)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              PawIcon('calendar', color: p.peachInk),
              const Gap(10),
              Expanded(child: Text(summary, style: sansStyle(15, weight: FontWeight.w600, color: p.peachInk))),
            ]),
          ),
        ),
      ]),
    );
  }
}

// ---------- tasks ----------

/// The sheet for one occurrence: done, snooze, move, skip, edit. [viewDay] is the day on screen.
Future<void> openTask(BuildContext context, String id, String day, String viewDay) =>
    openEditor(context, TaskSheet(id: id, day: day, viewDay: viewDay));

class TaskSheet extends StatefulWidget {
  const TaskSheet({super.key, required this.id, required this.day, required this.viewDay});
  final String id, day, viewDay;
  @override
  State<TaskSheet> createState() => _TaskSheetState();
}

class _TaskSheetState extends State<TaskSheet> {
  final _minutes = TextEditingController(text: '15');
  String? _moveDate, _moveTime;
  final _editor = GlobalKey<EditorState>();

  @override
  void dispose() {
    _minutes.dispose();
    super.dispose();
  }

  void _close(bool ok) {
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final reminder = state.reminder(widget.id);
    if (reminder == null) return Editor(title: 'Reminder deleted', submitLabel: null, body: const Text('This reminder no longer exists.'));
    final day = widget.day, viewDay = widget.viewDay;
    final row = careForDay(state.data!, reminder['petId'] as String, viewDay).where((item) => item.id == widget.id && item.originalDay == day).firstOrNull ??
        CareRow(
          reminder: reminder,
          originalDay: day,
          time: reminder['time'] as String,
          done: state.outcome(widget.id, day)?['done'] == true,
          skipped: state.outcome(widget.id, day)?['skipped'] == true,
          snoozed: false,
          moved: false,
        );
    final status = rowStatus(row, viewDay, state.now);
    final category = categories[reminder['category']] ?? categories['other']!;
    final pet = state.petById(reminder['petId'] as String?);
    final when = localDate(day, row.time);
    _moveDate ??= dateKey(when);
    _moveTime ??= clockTime(when);
    final pending = status == 'upcoming' || status == 'overdue';
    Widget group(String legend, List<Widget> children) => Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.only(top: 12),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: p.line))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(header: true, child: Text(legend, style: sansStyle(14.4, weight: FontWeight.w600))),
            const Gap(8),
            Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: children),
          ]),
        );
    final statusChip = switch (status) {
      'overdue' => Text('Overdue', style: sansStyle(15, weight: FontWeight.w600, color: p.overdue)),
      'done' => Text('Done', style: sansStyle(15, weight: FontWeight.w600, color: p.forest)),
      'skipped' => Muted('Skipped'),
      _ => null,
    };
    return Editor(
      key: _editor,
      title: reminder['title'] as String,
      submitLabel: null,
      extras: [
        if (status != 'done')
          Btn(status == 'skipped' ? 'Unskip' : 'Skip this time', icon: 'skip', onPressed: () => _close(state.skipTask(widget.id, day))),
        Btn('Edit', icon: 'edit', onPressed: () {
          final navigator = Navigator.of(context);
          navigator.pop();
          editReminder(navigator.context, reminder: reminder, occurrence: day);
        }),
      ],
      body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          PawIcon(category.icon, color: p.ink2),
          const Gap(8),
          Expanded(child: Text('${category.label} for ${pet?['name'] ?? ''}', style: sansStyle(16, weight: FontWeight.w600, color: p.ink2))),
        ]),
        const Gap(12),
        Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.end, children: [
          Text(formatTime(row.time), style: serifStyle(25.6)),
          Text(formatDate(day == row.originalDay ? day : viewDay, 'long')),
          ?statusChip,
        ]),
        const Gap(12),
        Muted(describeSchedule(reminder)),
        if (str(reminder['notes']).isNotEmpty) ...[const Gap(12), Text(reminder['notes'] as String)],
        if (!after(day, state.today) && status != 'skipped') ...[
          const Gap(12),
          Btn(status == 'done' ? 'Mark not done' : 'Mark done',
              icon: 'check', style: status == 'done' ? BtnStyle.outline : BtnStyle.primary, onPressed: () => _close(state.toggleTask(widget.id, day))),
        ],
        if (pending) ...[
          group('Snooze', [
            for (final m in const [10, 30, 60]) Btn(m == 60 ? '1 hour' : '$m min', small: true, onPressed: () => _close(state.snooze(widget.id, day, m))),
            Row(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(width: 84, child: Input(controller: _minutes, label: 'Custom minutes', number: true, maxLength: 4)),
              const Gap(6),
              const Text('min'),
            ]),
            Btn('Snooze', small: true, onPressed: () {
              final minutes = num.tryParse(_minutes.text.trim())?.round() ?? 0;
              if (minutes < 1 || minutes > 1440) return _editor.currentState?.showError('Choose between 1 and 1440 minutes.');
              _close(state.snooze(widget.id, day, minutes));
            }),
          ]),
          group('Move this occurrence', [
            SizedBox(width: 190, child: DateInput(label: 'New date', value: _moveDate!, onChanged: (v) => setState(() => _moveDate = v))),
            SizedBox(width: 150, child: TimeInput(label: 'New time', value: _moveTime!, onChanged: (v) => setState(() => _moveTime = v))),
            Btn('Move', icon: 'move', small: true, onPressed: () {
              if (!isDateKey(_moveDate) || !isTime(_moveTime)) return _editor.currentState?.showError('Choose a date and time.');
              _close(state.moveTask(widget.id, day, localDate(_moveDate!, _moveTime!)));
            }),
          ]),
        ],
      ]),
    );
  }
}

// ---------- journal entries ----------

Future<void> editEntry(BuildContext context, {Json? entry, String kind = 'weight', String? petId}) {
  final state = AppScope.read(context);
  if (entry == null && state.activePet == null) return editPet(context);
  return openEditor(context, EntryEditor(entry: entry, kind: kind, petId: petId));
}

class EntryEditor extends StatefulWidget {
  const EntryEditor({super.key, this.entry, this.kind = 'weight', this.petId});
  final String? petId;
  final Json? entry;
  final String kind;
  @override
  State<EntryEditor> createState() => _EntryEditorState();
}

class _EntryEditorState extends State<EntryEditor> {
  late final Json e = widget.entry ?? {'kind': widget.kind, 'date': AppScope.read(context).today, if (widget.petId != null) 'petId': widget.petId};
  late String _kind = e['kind'] as String;
  late String _date = e['date'] as String;
  late String _followUp = str(e['followUp']), _nextDue = str(e['nextDue']);
  late String _mood = e['kind'] == 'mood' ? str(e['level']) : 'good';
  late String _appetite = e['kind'] == 'appetite' ? str(e['level']) : 'normal';
  late bool _link = widget.entry == null || e['followUpReminderId'] != null;
  late String _time = str(e['time']).isNotEmpty ? e['time'] as String : (widget.entry == null ? clockTime(AppScope.read(context).now) : '');
  String? _task; // null: the first open walk that day; 'none': no link
  final _photo = PhotoChoice();
  late final List<Json> _files = [for (final a in (e['attachments'] as List?) ?? const []) (a as Map).cast<String, dynamic>()];
  final _picked = <String, PickedFile>{}; // attachments chosen in this dialog, not stored yet
  String? _fileError;
  late final _c = {
    'weight': TextEditingController(text: e['weight'] is num ? trimNumber(toUnit(e['weight'] as num), 2) : ''),
    'minutes': TextEditingController(text: e['minutes'] == null ? '' : '${e['minutes']}'),
    'cost': TextEditingController(text: e['cost'] == null ? '' : '${e['cost']}'),
    for (final key in ['detail', 'reason', 'vaccine', 'medication', 'dose', 'clinic', 'vet', 'notes']) key: TextEditingController(text: str(e[key])),
  };

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  static const _fileKinds = {'vet', 'vaccine', 'medication'};

  /// Open walk or exercise tasks on the entry's date that this exercise entry can tick off.
  List<CareRow> _walks(AppState state) => careForDay(state.data!, (e['petId'] ?? state.activePet!['id']) as String, _date)
      .where((row) => const ['walk', 'exercise'].contains(row.reminder['category']) && !row.done && !row.skipped)
      .toList();

  Future<void> _attach() async {
    final state = AppScope.read(context);
    setState(() => _fileError = null);
    final file = await state.browser.pickFile('application/pdf,image/*');
    if (file == null || !mounted) return;
    if (file.type != 'application/pdf' && !file.type.startsWith('image/')) return setState(() => _fileError = '${file.name} is not a PDF or an image.');
    if (file.size > 10000000) return setState(() => _fileError = '${file.name} is larger than 10 MB. Choose a smaller file.');
    if (_files.length >= 5) return setState(() => _fileError = 'Up to 5 files can be attached to one record.');
    final id = newId();
    setState(() {
      _picked[id] = file;
      _files.add({'id': id, 'name': file.name, 'type': file.type, 'size': file.size});
    });
  }

  Future<String?> _submit() async {
    final state = AppScope.read(context);
    final unit = prefs.unit;
    final k = _kind;
    if (!isDateKey(_date)) return 'Choose a date.';
    if (after(_date, state.today)) return 'Journal entries cannot be in the future.';
    if (_date == state.today && _time.isNotEmpty && _time.compareTo(clockTime(state.now)) > 0) return 'The time is later than now.';
    final notes = _c['notes']!.text.trim();
    String? text(String key) => _text(_c[key]!);
    final entry = widget.entry;
    final next = <String, dynamic>{'id': entry?['id'] ?? newId(), 'petId': entry?['petId'] ?? widget.petId ?? state.activePet!['id'], 'kind': k, 'date': _date, 'notes': notes};
    if (_time.isNotEmpty) next['time'] = _time;
    if (k == 'weight') {
      final value = num.tryParse(_c['weight']!.text.trim().replaceAll(',', '.')) ?? 0;
      final kg = fromUnit(value, unit);
      if (!(value > 0)) return 'Enter a weight in $unit.';
      if (kg < .2 || kg > 120) return 'Enter a weight between ${trimNumber(toUnit(.2, unit), 1)} and ${trimNumber(toUnit(120, unit), 0)} $unit.';
      next['weight'] = num.parse(kg.toStringAsFixed(3));
    }
    CareRow? walk;
    if (k == 'exercise') {
      if (entry?['taskKey'] != null) {
        next['taskKey'] = entry!['taskKey'];
      } else if (_task != 'none') {
        final walks = _walks(state);
        walk = walks.where((row) => row.key == _task).firstOrNull ?? (_task == null ? walks.firstOrNull : null);
        if (walk != null) next['taskKey'] = walk.key;
      }
    }
    if (const ['meal', 'water', 'grooming'].contains(k)) next['detail'] = text('detail');
    if (k == 'exercise' && _c['minutes']!.text.trim().isNotEmpty) next['minutes'] = num.tryParse(_c['minutes']!.text.trim())?.round();
    if (k == 'mood') next['level'] = _mood;
    if (k == 'appetite') next['level'] = _appetite;
    if (k == 'vet') {
      next['reason'] = text('reason');
      if (next['reason'] == null) return 'Enter the reason for the visit.';
      next['clinic'] = text('clinic');
      next['vet'] = text('vet');
      next['followUp'] = _followUp.isEmpty ? null : _followUp;
      final cost = _c['cost']!.text.trim();
      if (cost.isNotEmpty) {
        next['cost'] = num.tryParse(cost);
        if (next['cost'] == null || next['cost'] < 0) return 'Enter a cost of 0 or more.';
      }
      if (_followUp.isNotEmpty && before(_followUp, _date)) return 'The follow-up date is before the visit.';
    }
    if (k == 'vaccine') {
      next['vaccine'] = text('vaccine');
      if (next['vaccine'] == null) return 'Enter the vaccine name.';
      next['clinic'] = text('clinic');
      next['nextDue'] = _nextDue.isEmpty ? null : _nextDue;
    }
    if (k == 'medication') {
      next['medication'] = text('medication');
      if (next['medication'] == null) return 'Enter the medication name.';
      next['dose'] = text('dose');
    }
    if (k == 'note' && notes.isEmpty) return 'Write the note.';
    compact(next);
    // Files are stored before the record, and removed again if the record cannot be saved.
    final stored = <String>[];
    String? newPhoto;
    try {
      newPhoto = await storeChosenPhoto(state, _photo);
      if (_fileKinds.contains(k)) {
        final files = <Json>[];
        for (final file in _files) {
          final picked = _picked[file['id']];
          if (picked == null) {
            files.add(file);
            continue;
          }
          final id = await state.storePhoto(Photo(picked.bytes, picked.type));
          stored.add(id);
          files.add({...file, 'id': id});
        }
        if (files.isNotEmpty) next['attachments'] = files;
      }
    } catch (_) {
      for (final id in [newPhoto, ...stored]) {
        await state.deletePhoto(id);
      }
      return 'The photo or file could not be saved. Your browser may be blocking site storage.';
    }
    final photoId = newPhoto ?? (_photo.remove ? null : entry?['photoId'] as String?);
    if (photoId != null) next['photoId'] = photoId;
    final link = _link && (k == 'vet' || k == 'vaccine');
    final saved = state.commit((draft) {
      if (walk != null) setOutcome(draft, walk.id, walk.originalDay, {'done': true});
      final linkedId = entry?['followUpReminderId'] as String?;
      final due = k == 'vet' ? next['followUp'] as String? : k == 'vaccine' ? next['nextDue'] as String? : null;
      final reminders = draft['reminders'] as List;
      if (link && due != null) {
        final existing = listOf(draft, 'reminders').where((item) => item['id'] == linkedId).firstOrNull;
        final reminder = {
          'id': existing?['id'] ?? newId(), 'petId': next['petId'], 'date': due, 'time': existing?['time'] ?? '09:00', 'repeat': 'once',
          'days': <int>[], 'every': 1, 'until': '', 'category': k == 'vet' ? 'vet' : 'vaccine',
          'title': k == 'vet' ? 'Vet follow-up: ${next['reason']}' : '${next['vaccine']} vaccination due',
          'notes': next['clinic'] != null ? 'At ${next['clinic']}.' : '', 'linkedEntryId': next['id'],
        };
        if (existing != null) {
          reminders[reminders.indexWhere((item) => (item as Map)['id'] == existing['id'])] = reminder;
        } else {
          reminders.add(reminder);
        }
        next['followUpReminderId'] = reminder['id'];
      } else if (linkedId != null) {
        removeReminder(draft, linkedId);
      }
      final entries = draft['entries'] as List;
      if (entry != null) {
        entries[entries.indexWhere((item) => (item as Map)['id'] == entry['id'])] = next;
      } else {
        entries.add(next);
      }
      final expenses = draft['expenses'] as List;
      final linkedExpense = listOf(draft, 'expenses').where((item) => item['entryId'] == next['id']).firstOrNull;
      if (k == 'vet' && (next['cost'] as num? ?? 0) > 0) {
        final expense = {
          'id': linkedExpense?['id'] ?? newId(), 'petId': next['petId'], 'date': _date, 'category': 'vet', 'amount': next['cost'],
          'notes': 'Vet visit: ${next['reason']}', 'entryId': next['id'],
        };
        if (linkedExpense != null) {
          expenses[expenses.indexWhere((item) => (item as Map)['id'] == linkedExpense['id'])] = expense;
        } else {
          expenses.add(expense);
        }
      } else if (linkedExpense != null) {
        expenses.removeWhere((item) => (item as Map)['id'] == linkedExpense['id']);
      }
    }, message: walk != null ? 'Entry saved and “${walk.reminder['title']}” marked done' : 'Journal entry saved', undo: walk != null, done: walk?.key);
    if (!saved) {
      for (final id in [newPhoto, ...stored]) {
        await state.deletePhoto(id);
      }
      return _saveFailed(state);
    }
    // Old photo and removed files go once the undo window has passed and nothing refers to them.
    final kept = {for (final f in (next['attachments'] as List?) ?? const []) (f as Map)['id']};
    state.deleteFilesLater([
      if (entry?['photoId'] != photoId) entry?['photoId'] as String?,
      for (final f in (entry?['attachments'] as List?) ?? const []) if (!kept.contains((f as Map)['id'])) f['id'] as String?,
    ]);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final narrow = isNarrow(context);
    final k = _kind;
    Widget row(Widget a, Widget b) => narrow ? Column(children: [a, const Gap(12), b]) : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const Gap(12), Expanded(child: b)]);
    Widget input(String key, String label, {bool optional = false, int max = 80, String? hint, bool number = false, int lines = 1}) =>
        Field(label: label, optional: optional, child: Input(controller: _c[key]!, label: label, maxLength: max, hint: hint, number: number, lines: lines));
    const gap = Gap(14);
    return Editor(
      title: widget.entry != null ? 'Edit journal entry' : 'Log for ${state.activePet?['name'] ?? ''}',
      submitLabel: 'Save entry',
      onSubmit: _submit,
      extras: [
        if (widget.entry != null)
          Btn('Delete', icon: 'trash', style: BtnStyle.danger, onPressed: () async {
            final navigator = Navigator.of(context);
            final deleted = await confirm(context,
                title: 'Delete this journal entry?',
                text: 'Any reminder or expense created from it is removed too.',
                run: () => state.deleteEntry(widget.entry!['id'] as String));
            if (deleted && navigator.mounted) navigator.pop();
          }),
      ],
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Field(label: 'Type', child: Select(label: 'Type', value: _kind, options: {for (final e in entryTypes.entries) e.key: e.value.label}, onChanged: (v) => setState(() => _kind = v))),
        gap,
        row(
          Field(label: 'Date', child: DateInput(label: 'Date', value: _date, last: state.today, onChanged: (v) => setState(() => _date = v))),
          Field(
            label: 'Time',
            optional: true,
            child: Row(children: [
              Expanded(child: _time.isEmpty ? Btn('Add a time', icon: 'clock', onPressed: () => setState(() => _time = clockTime(state.now))) : TimeInput(label: 'Time', value: _time, onChanged: (v) => setState(() => _time = v))),
              if (_time.isNotEmpty) IconBtn('close', quiet: true, label: 'Remove the time', onPressed: () => setState(() => _time = '')),
            ]),
          ),
        ),
        if (k == 'weight') ...[gap, input('weight', 'Weight (${prefs.unit})', number: true, max: 8)],
        if (const ['meal', 'water', 'grooming'].contains(k)) ...[gap, input('detail', 'What and how much', optional: true, hint: '1 cup of kibble')],
        if (k == 'exercise') ...[gap, input('minutes', 'Minutes', optional: true, number: true, max: 4)],
        if (k == 'exercise' && widget.entry?['taskKey'] == null)
          if (_walks(state) case final walks when walks.isNotEmpty) ...[
            gap,
            Field(
              label: 'Tick off a task',
              child: Select<String>(
                label: 'Tick off a task',
                value: _task ?? walks.first.key,
                options: {for (final row in walks) row.key: '${row.reminder['title']}, ${formatTime(row.time)}', 'none': 'Don’t tick off a task'},
                onChanged: (v) => setState(() => _task = v),
              ),
            ),
          ],
        if (k == 'mood') ...[gap, Field(label: 'Mood', child: Select(label: 'Mood', value: _mood, options: moods, onChanged: (v) => setState(() => _mood = v)))],
        if (k == 'appetite') ...[gap, Field(label: 'Appetite', child: Select(label: 'Appetite', value: _appetite, options: appetites, onChanged: (v) => setState(() => _appetite = v)))],
        if (k == 'vet') ...[gap, input('reason', 'Reason for visit')],
        if (k == 'vaccine') ...[gap, input('vaccine', 'Vaccine', hint: 'Rabies')],
        if (k == 'medication') ...[gap, input('medication', 'Medication'), gap, input('dose', 'Dose, as prescribed', optional: true)],
        if (k == 'vet') ...[gap, row(input('clinic', 'Clinic', optional: true), input('vet', 'Veterinarian', optional: true))],
        if (k == 'vaccine') ...[gap, input('clinic', 'Clinic', optional: true)],
        if (k == 'vet') ...[
          gap,
          row(
            Field(label: 'Follow-up date', optional: true, child: DateInput(label: 'Follow-up date', value: _followUp, optional: true, onChanged: (v) => setState(() => _followUp = v))),
            input('cost', 'Cost', optional: true, number: true, max: 12),
          ),
        ],
        if (k == 'vaccine') ...[
          gap,
          Field(label: 'Next due', optional: true, child: DateInput(label: 'Next due', value: _nextDue, optional: true, onChanged: (v) => setState(() => _nextDue = v))),
        ],
        if (k == 'vet' || k == 'vaccine') ...[
          const Gap(6),
          CheckRow(value: _link, label: 'Add the follow-up or due date to the calendar', onChanged: (v) => setState(() => _link = v)),
        ],
        gap,
        Field(label: 'Notes', optional: k != 'note', child: Input(controller: _c['notes']!, label: 'Notes', maxLength: 1000, lines: 3)),
        if (_fileKinds.contains(k)) ...[
          gap,
          Semantics(header: true, child: Text('Documents', style: sansStyle(14.4, weight: FontWeight.w600))),
          const Gap(6),
          for (final file in _files)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
              decoration: BoxDecoration(color: context.pal.paper, border: Border.all(color: context.pal.line), borderRadius: BorderRadius.circular(14)),
              child: Row(children: [
                PawIcon(file['type'] == 'application/pdf' ? 'file' : 'camera', color: context.pal.ink2),
                const Gap(10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(str(file['name']), overflow: TextOverflow.ellipsis, style: sansStyle(15, weight: FontWeight.w600)),
                    Muted('${fileSize(file['size'] as num? ?? 0)}${_picked.containsKey(file['id']) ? ', saved with the record' : ''}', size: 13.4),
                  ]),
                ),
                IconBtn('close', quiet: true, label: 'Remove ${file['name']}', onPressed: () => setState(() {
                  _files.remove(file);
                  _picked.remove(file['id']);
                })),
              ]),
            ),
          Align(alignment: Alignment.centerLeft, child: Btn('Attach a PDF or photo', icon: 'clip', small: true, onPressed: _attach)),
          if (_fileError != null) Semantics(liveRegion: true, child: Text(_fileError!, style: sansStyle(15, weight: FontWeight.w600, color: context.pal.error))),
          const Gap(4),
          const Muted('Vaccine certificates, lab results or prescriptions, up to 10 MB each. Kept on this device and in your backups.', size: 13.4),
        ],
        gap,
        PhotoField(choice: _photo, hasPhoto: e['photoId'] != null, label: 'Add a photo'),
      ]),
    );
  }
}

String fileSize(num bytes) => bytes >= 1000000 ? '${trimNumber(bytes / 1000000, 1)} MB' : '${math.max(1, (bytes / 1000).round())} KB';

// ---------- expenses ----------

Future<void> editExpense(BuildContext context, [Json? expense]) {
  final state = AppScope.read(context);
  if (expense == null && state.activePet == null) return editPet(context);
  return openEditor(context, ExpenseEditor(expense: expense));
}

class ExpenseEditor extends StatefulWidget {
  const ExpenseEditor({super.key, this.expense});
  final Json? expense;
  @override
  State<ExpenseEditor> createState() => _ExpenseEditorState();
}

class _ExpenseEditorState extends State<ExpenseEditor> {
  late final Json x = widget.expense ?? {'date': AppScope.read(context).today, 'category': 'food', 'notes': ''};
  late final _amount = TextEditingController(text: x['amount'] == null ? '' : '${x['amount']}');
  late final _notes = TextEditingController(text: str(x['notes']));
  late String _date = x['date'] as String;
  late String _category = x['category'] as String;

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<String?> _submit() async {
    final state = AppScope.read(context);
    if (_amount.text.trim().isEmpty) return 'Amount (${prefs.currency}) is required.';
    final amount = num.tryParse(_amount.text.trim());
    if (amount == null || amount < 0) return 'Enter an amount of 0 or more.';
    if (!expenseCategories.containsKey(_category)) return 'Choose a category.';
    if (!isDateKey(_date)) return 'Choose a date.';
    final expense = widget.expense;
    final next = <String, dynamic>{
      ...?expense,
      'id': expense?['id'] ?? newId(),
      'petId': expense?['petId'] ?? state.activePet!['id'],
      'date': _date,
      'category': _category,
      'amount': (amount * 100).round() / 100,
      'notes': _notes.text.trim(),
    };
    final saved = state.commit((draft) {
      final list = draft['expenses'] as List;
      if (expense != null) {
        list[list.indexWhere((item) => (item as Map)['id'] == expense['id'])] = next;
      } else {
        list.add(next);
      }
      if (next['entryId'] != null) {
        for (final entry in listOf(draft, 'entries')) {
          if (entry['id'] == next['entryId']) entry['cost'] = next['amount'];
        }
      }
    }, message: 'Expense saved');
    if (!saved) return _saveFailed(state);
    state.expenseMonth = _date;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final narrow = isNarrow(context);
    final amount = Field(label: 'Amount (${prefs.currency})', child: Input(controller: _amount, label: 'Amount', number: true, maxLength: 12, autofocus: true));
    final date = Field(label: 'Date', child: DateInput(label: 'Date', value: _date, onChanged: (v) => setState(() => _date = v)));
    return Editor(
      title: widget.expense != null ? 'Edit expense' : 'Expense for ${state.activePet?['name'] ?? ''}',
      submitLabel: 'Save expense',
      onSubmit: _submit,
      extras: [
        if (widget.expense != null)
          Btn('Delete', icon: 'trash', style: BtnStyle.danger, onPressed: () async {
            final navigator = Navigator.of(context);
            final deleted = await confirm(context,
                title: 'Delete this expense?', text: 'It is removed from the monthly totals.', run: () => state.deleteExpense(widget.expense!['id'] as String));
            if (deleted && navigator.mounted) navigator.pop();
          }),
      ],
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        narrow ? Column(children: [amount, const Gap(12), date]) : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: amount), const Gap(12), Expanded(child: date)]),
        const Gap(14),
        Field(label: 'Category', child: Select(label: 'Category', value: _category, options: expenseCategories, onChanged: (v) => setState(() => _category = v))),
        const Gap(14),
        Field(label: 'What was it for', optional: true, child: Input(controller: _notes, label: 'What was it for', maxLength: 80)),
        if (x['entryId'] != null) ...[const Gap(14), const Muted('Linked to a vet visit. Changing the cost here also changes it on the visit.', size: 13.8)],
      ]),
    );
  }
}

// ---------- moments (stored as "memories", the same shape as the web app) ----------

const _draftKey = 'pawpal:draft:moment';

/// Opens the moment composer. A new moment opens on its own page once saved.
Future<void> editMemory(BuildContext context, [Json? memory, String? petId]) async {
  final state = AppScope.read(context);
  if (memory == null && state.activePet == null) return editPet(context);
  final router = GoRouter.of(context);
  final saved = await openEditor(context, MemoryEditor(memory: memory, petId: petId));
  final id = MemoryEditor.lastSaved;
  if (saved && memory == null && id != null) router.go('/moment/$id');
}

class MemoryEditor extends StatefulWidget {
  const MemoryEditor({super.key, this.memory, this.petId});
  final Json? memory;
  final String? petId;
  static String? lastSaved;
  @override
  State<MemoryEditor> createState() => _MemoryEditorState();
}

class _MemoryEditorState extends State<MemoryEditor> {
  late final AppState state = AppScope.read(context);
  late final Json m = widget.memory ?? {'date': state.today, 'title': '', 'notes': ''};
  late final _title = TextEditingController(text: str(m['title']));
  late final _notes = TextEditingController(text: str(m['notes']));
  late final _alt = TextEditingController(text: str(m['alt']));
  late final _tags = TextEditingController(text: ((m['tags'] as List?) ?? const []).map((t) => '#$t').join(' '));
  late String _date = m['date'] as String;
  late String _petId = m['petId'] as String? ?? widget.petId ?? state.activePet!['id'] as String;
  final _photo = PhotoChoice();
  bool _preview = false;
  String? _recovered;

  bool get _isNew => widget.memory == null;

  @override
  void initState() {
    super.initState();
    if (_isNew) _restoreDraft();
    for (final c in [_title, _notes, _alt, _tags]) {
      c.addListener(_saveDraft);
    }
  }

  void _restoreDraft() {
    try {
      final raw = state.store.getItem(_draftKey);
      if (raw == null) return;
      final draft = jsonDecode(raw) as Map<String, dynamic>;
      if ([draft['title'], draft['notes'], draft['alt'], draft['tags']].every((v) => str(v).trim().isEmpty)) return;
      _title.text = str(draft['title']);
      _notes.text = str(draft['notes']);
      _alt.text = str(draft['alt']);
      _tags.text = str(draft['tags']);
      if (isDateKey(draft['date']) && !after(draft['date'] as String, state.today)) _date = draft['date'] as String;
      if (state.visiblePets.any((pet) => pet['id'] == draft['petId']) && widget.petId == null) _petId = draft['petId'] as String;
      final at = DateTime.tryParse(str(draft['at']));
      _recovered = at == null ? 'earlier' : '${dateKey(at) == state.today ? '' : '${formatDate(dateKey(at), 'short')}, '}${formatTime(clockTime(at))}';
    } catch (_) {
      // An unreadable draft is left alone and simply not offered.
    }
  }

  void _saveDraft() {
    if (!_isNew) return;
    try {
      state.store.setItem(_draftKey, jsonEncode({
        'petId': _petId,
        'title': _title.text,
        'notes': _notes.text,
        'alt': _alt.text,
        'tags': _tags.text,
        'date': _date,
        'at': state.now.toIso8601String(),
      }));
    } catch (_) {
      // Storage full or blocked: the moment itself still saves normally.
    }
  }

  void _discardDraft() {
    try {
      state.store.removeItem(_draftKey);
    } catch (_) {}
    setState(() {
      _recovered = null;
      for (final c in [_title, _notes, _alt, _tags]) {
        c.removeListener(_saveDraft);
        c.clear();
        c.addListener(_saveDraft);
      }
      _date = state.today;
    });
  }

  @override
  void dispose() {
    for (final c in [_title, _notes, _alt, _tags]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<String?> _submit() async {
    final title = _title.text.trim();
    if (title.isEmpty) return 'Write a caption.';
    if (!isDateKey(_date) || after(_date, state.today)) return 'Choose a date up to today.';
    final tags = parseTags(_tags.text);
    String? newPhoto;
    try {
      newPhoto = await storeChosenPhoto(state, _photo);
    } catch (_) {
      return 'The photo could not be saved. Your browser may be blocking site storage. Your words are kept as a draft.';
    }
    final memory = widget.memory;
    final photoId = newPhoto ?? (_photo.remove ? null : memory?['photoId'] as String?);
    final next = compact({
      ...?memory,
      'id': memory?['id'] ?? newId(),
      'petId': _petId,
      'date': _date,
      'title': title,
      'notes': _notes.text.trim(),
      'alt': _alt.text.trim(),
      'tags': tags.isEmpty ? null : tags,
      'photoId': photoId,
    });
    if (tags.isEmpty) next.remove('tags');
    if (_alt.text.trim().isEmpty) next.remove('alt');
    final saved = state.commit((draft) {
      final list = draft['memories'] as List;
      if (memory != null) {
        list[list.indexWhere((item) => (item as Map)['id'] == memory['id'])] = next;
      } else {
        list.add(next);
      }
    }, message: 'Moment saved');
    if (!saved) {
      await state.deletePhoto(newPhoto);
      return _saveFailed(state);
    }
    MemoryEditor.lastSaved = next['id'] as String;
    if (_isNew) {
      try {
        state.store.removeItem(_draftKey);
      } catch (_) {}
    }
    if (memory?['photoId'] != null && memory!['photoId'] != photoId) state.deletePhoto(memory['photoId'] as String);
    return null;
  }

  Widget _previewCard(BuildContext context) {
    final p = context.pal;
    final pet = state.petById(_petId);
    final tags = parseTags(_tags.text);
    final hasOld = m['photoId'] != null && !_photo.remove;
    return Container(
      decoration: BoxDecoration(color: p.paper, border: Border.all(color: p.line), borderRadius: BorderRadius.circular(22)),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Avatar(pet, size: 36),
            const Gap(10),
            Expanded(child: Text(str(pet?['name']), style: sansStyle(15, weight: FontWeight.w700))),
            Muted(_date == state.today ? 'Today' : formatDate(_date, 'short'), size: 13.6),
          ]),
        ),
        if (_photo.image != null)
          AspectRatio(aspectRatio: 1, child: CustomPaint(painter: _CropPainter(_photo.image!, _photo.zoom, _photo.x, _photo.y)))
        else if (hasOld)
          AspectRatio(aspectRatio: 4 / 3, child: StoredPhoto(id: m['photoId'] as String, semanticLabel: _alt.text.trim())),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_title.text.trim().isEmpty ? 'Your caption' : _title.text.trim(), style: serifStyle(20, color: _title.text.trim().isEmpty ? p.ink2 : p.ink)),
            if (_notes.text.trim().isNotEmpty) ...[const Gap(4), Text(_notes.text.trim())],
            if (tags.isNotEmpty) ...[const Gap(6), Text(tags.map((t) => '#$t').join('  '), style: sansStyle(14.4, weight: FontWeight.w600, color: p.forest))],
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final p = context.pal;
    final pets = appState.visiblePets;
    final petName = appState.petById(_petId)?['name'] ?? '';
    final form = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_isNew && pets.length > 1) ...[
        Choices(label: 'Pet', value: _petId, options: {for (final pet in pets) pet['id'] as String: pet['name'] as String}, onChanged: (v) {
          setState(() => _petId = v);
          _saveDraft();
        }),
        const Gap(14),
      ],
      PhotoField(choice: _photo, hasPhoto: m['photoId'] != null),
      const Gap(14),
      Field(label: 'Caption', child: Input(controller: _title, label: 'Caption', maxLength: 80, hint: 'He brought the ball home. Finally.', autofocus: _recovered == null)),
      const Gap(14),
      Field(label: 'The story', optional: true, child: Input(controller: _notes, label: 'The story', maxLength: 1000, lines: 3)),
      const Gap(14),
      Field(
        label: 'Describe the photo',
        optional: true,
        child: Input(controller: _alt, label: 'Describe the photo for screen readers', maxLength: 200, hint: 'Milo carrying a red ball across the grass'),
      ),
      const Gap(14),
      Field(label: 'Tags', optional: true, child: Input(controller: _tags, label: 'Tags', maxLength: 200, hint: '#walks #lake')),
      const Gap(14),
      Field(label: 'Date', child: DateInput(label: 'Date', value: _date, last: appState.today, onChanged: (v) {
        setState(() => _date = v);
        _saveDraft();
      })),
    ]);
    return Editor(
      title: _isNew ? 'A moment with $petName' : 'Edit moment',
      submitLabel: 'Save moment',
      onSubmit: _submit,
      extras: [
        Btn(_preview ? 'Edit' : 'Preview', icon: _preview ? 'edit' : 'sparkle', onPressed: () => setState(() => _preview = !_preview)),
        if (!_isNew)
          Btn('Delete', icon: 'trash', style: BtnStyle.danger, onPressed: () async {
            final navigator = Navigator.of(context);
            final router = GoRouter.of(context);
            final id = widget.memory!['id'] as String;
            final deleted = await confirm(context,
                title: 'Delete this moment?',
                text: widget.memory!['photoId'] != null ? 'The moment and its photo are deleted.' : 'The moment is deleted.',
                run: () => appState.deleteMemory(id));
            if (deleted && navigator.mounted) {
              navigator.pop();
              if (router.state.matchedLocation.startsWith('/moment/')) router.go('/moments');
            }
          }),
      ],
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_recovered != null) ...[
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
            decoration: BoxDecoration(color: p.butter, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              PawIcon('history', color: p.butterInk),
              const Gap(10),
              Expanded(child: Text('Recovered your unsaved draft from $_recovered. Photos are not kept in drafts.', style: sansStyle(14.6, color: p.butterInk))),
              LinkBtn('Discard', onPressed: _discardDraft),
            ]),
          ),
          const Gap(14),
        ],
        AnimatedSwitcher(
          duration: appState.reducedMotion ? Duration.zero : Motion.content,
          child: _preview ? KeyedSubtree(key: const ValueKey('preview'), child: _previewCard(context)) : KeyedSubtree(key: const ValueKey('form'), child: form),
        ),
        const Gap(10),
        const Muted('Moments stay on this device. Share sends one through your device only when you choose.', size: 13.6),
      ]),
    );
  }
}

// ---------- backup ----------

Future<void> restoreFromFile(BuildContext context) async {
  final state = AppScope.read(context);
  final router = GoRouter.of(context);
  final file = await state.browser.pickFile('application/json,.json');
  if (file == null || !context.mounted) return;
  late final Backup backup;
  try {
    backup = readBackup(utf8.decode(file.bytes, allowMalformed: true));
  } on FormatException catch (error) {
    return showMessage(context, 'This backup cannot be restored', [error.message, 'Your current data has not been changed.']);
  }
  final restored = await openEditor(context, _RestoreBackup(backup: backup));
  if (restored) router.go('/today');
}

class _RestoreBackup extends StatefulWidget {
  const _RestoreBackup({required this.backup});
  final Backup backup;
  @override
  State<_RestoreBackup> createState() => _RestoreBackupState();
}

class _RestoreBackupState extends State<_RestoreBackup> {
  bool _sure = false;
  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final s = widget.backup.summary;
    final exported = s.exportedAt == null ? null : DateTime.tryParse(s.exportedAt!)?.toLocal();
    return Editor(
      title: 'Restore this backup?',
      submitLabel: 'Replace my data',
      extras: [Btn('Cancel', onPressed: () => Navigator.of(context).pop())],
      onSubmit: () async {
        if (!_sure) return 'Tick the box to confirm.';
        return state.restoreBackup(widget.backup);
      },
      body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Backup from ${exported == null ? 'an unknown date' : '${formatDate(dateKey(exported))}, ${formatTime(clockTime(exported))}'}:'),
        const Gap(10),
        Glance([
          (s.pets, 'pet', 'pets'),
          (s.reminders, 'reminder', 'reminders'),
          (s.entries, 'journal entry', 'journal entries'),
          (s.memories, 'memory', 'memories'),
          (s.expenses, 'expense', 'expenses'),
          (s.photos, 'photo', 'photos'),
        ]),
        if (s.petNames.isNotEmpty) ...[const Gap(6), Muted('Pets: ${s.petNames.join(', ')}')],
        if (s.missingPhotos > 0) ...[
          const Gap(10),
          Muted('${s.missingPhotos} photo${s.missingPhotos == 1 ? ' is' : 's are'} missing from the file; those pets show an illustration instead.', size: 13.8),
        ],
        const Gap(10),
        Text('This replaces everything currently in PawPal${state.mode == 'demo' ? ' (you will leave the sample)' : ''}. Export a backup of the current data first if you might need it.',
            style: sansStyle(16, weight: FontWeight.w700)),
        const Gap(8),
        CheckRow(value: _sure, label: 'I want to replace my current data', onChanged: (v) => setState(() => _sure = v)),
      ]),
    );
  }
}

// ---------- search palette ----------

class _Command {
  const _Command(this.label, this.icon, {this.route, this.action});
  final String label, icon;
  final String? route, action;
}

const _commands = [
  _Command('Go to Today', 'today', route: '/today'),
  _Command('Go to Calendar', 'calendar', route: '/calendar'),
  _Command('Go to Wellness', 'wellness', route: '/wellness'),
  _Command('Go to Pets', 'paw', route: '/pets'),
  _Command('Go to Moments', 'memories', route: '/moments'),
  _Command('Go to Records', 'records', route: '/records'),
  _Command('Go to Weight history', 'weight', route: '/weight'),
  _Command('Go to Services', 'services', route: '/services'),
  _Command('Go to My bookings', 'calendar', route: '/bookings'),
  _Command('Go to Profile', 'user', route: '/profile'),
  _Command('Manage today', 'list', route: '/today/manage'),
  _Command('Go to Insights', 'insights', route: '/insights'),
  _Command('Go to Expenses', 'expenses', route: '/expenses'),
  _Command('Go to Inbox', 'bell', route: '/inbox'),
  _Command('Go to Settings', 'settings', route: '/settings'),
  _Command('Add reminder', 'plus', action: 'reminder-add'),
  _Command('Log weight', 'weight', action: 'quick-weight'),
  _Command('Add care note', 'note', action: 'quick-note'),
  _Command('Add vet visit', 'vet', action: 'quick-vet'),
  _Command('Add expense', 'expenses', action: 'expense-add'),
  _Command('Add a moment', 'memories', action: 'memory-add'),
  _Command('Add a provider', 'services', action: 'provider-add'),
  _Command('Export backup', 'download', action: 'backup-export'),
];

/// Runs a named action from the palette or a search result.
void runAction(BuildContext context, String action, [String? id]) {
  final state = AppScope.read(context);
  Json? find(String list) => listOf(state.data!, list).where((item) => item['id'] == id).firstOrNull;
  switch (action) {
    case 'reminder-add':
      editReminder(context);
    case 'reminder-edit':
      if (find('reminders') != null) editReminder(context, reminder: find('reminders'));
    case 'quick-weight':
      editEntry(context, kind: 'weight');
    case 'quick-note':
      editEntry(context, kind: 'note');
    case 'quick-vet':
      editEntry(context, kind: 'vet');
    case 'entry-edit':
      if (find('entries') != null) editEntry(context, entry: find('entries'));
    case 'expense-add':
      editExpense(context);
    case 'expense-edit':
      if (find('expenses') != null) editExpense(context, find('expenses'));
    case 'memory-add':
      editMemory(context);
    case 'memory-edit':
      if (find('memories') != null) editMemory(context, find('memories'));
    case 'backup-export':
      state.exportBackup();
    case 'provider-add':
      editProvider(context);
    case 'pet-add':
      editPet(context);
  }
}

Future<void> openPalette(BuildContext context) {
  final reduced = AppScope.read(context).reducedMotion;
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close search',
    barrierColor: const Color(0x80101C18),
    transitionDuration: reduced ? Duration.zero : Motion.content,
    pageBuilder: (_, _, _) => const _Palette(),
    transitionBuilder: (context, animation, _, child) => FadeTransition(opacity: animation, child: child),
  );
}

class _PaletteItem {
  const _PaletteItem(this.group, this.icon, this.title, {this.detail = '', this.route, this.action, this.id});
  final String group, icon, title, detail;
  final String? route, action, id;
}

class _Palette extends StatefulWidget {
  const _Palette();
  @override
  State<_Palette> createState() => _PaletteState();
}

class _PaletteState extends State<_Palette> {
  final _query = TextEditingController();
  final _scroll = ScrollController();
  int _selected = 0;

  @override
  void dispose() {
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<_PaletteItem> _items(AppState state) {
    final q = _query.text.trim().toLowerCase();
    final commands = _commands.where((c) => q.isEmpty || c.label.toLowerCase().contains(q)).take(q.isEmpty ? 9 : 6);
    return [
      for (final c in commands) _PaletteItem('Commands', c.icon, c.label, route: c.route, action: c.action),
      if (state.pets.isNotEmpty)
        for (final SearchResult r in search(state.data!, _query.text))
          _PaletteItem(r.group, r.icon, r.title, detail: r.detail, route: r.route, action: r.action, id: r.id),
    ];
  }

  void _run(_PaletteItem item) {
    final navigator = Navigator.of(context);
    final router = GoRouter.of(context);
    navigator.pop();
    if (item.route != null) {
      router.go(item.route!);
    } else if (item.action != null) {
      runAction(navigator.context, item.action!, item.id);
    }
  }

  void _move(int step, int count) {
    if (count == 0) return;
    setState(() => _selected = (_selected + step + count) % count);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final items = _items(state);
    if (_selected >= items.length) _selected = 0;
    final rows = <Widget>[];
    String group = '';
    for (final (i, item) in items.indexed) {
      if (item.group != group) {
        group = item.group;
        rows.add(Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
          child: Semantics(header: true, child: Text(group, style: sansStyle(12.8, weight: FontWeight.w600, color: p.ink2))),
        ));
      }
      final on = i == _selected;
      rows.add(Semantics(
        selected: on,
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _run(item),
          onHover: (hovering) {
            if (hovering) setState(() => _selected = i);
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(color: on ? p.mint : null, borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              PawIcon(item.icon, color: on ? p.mintInk : p.ink),
              const Gap(12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(item.title, style: sansStyle(16, weight: FontWeight.w700, color: on ? p.mintInk : p.ink)),
                  if (item.detail.isNotEmpty) Text(item.detail, style: sansStyle(13, color: on ? p.mintInk : p.ink2)),
                ]),
              ),
            ]),
          ),
        ),
      ));
    }
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: EdgeInsets.only(top: screenWidth(context) <= 899 ? 12 : MediaQuery.sizeOf(context).height * .1, left: 12, right: 12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Material(
            color: p.ground,
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            elevation: 24,
            child: Semantics(
              scopesRoute: true,
              namesRoute: true,
              label: 'Search PawPal',
              explicitChildNodes: true,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
                  child: Row(children: [
                    PawIcon('search', color: p.ink2),
                    const Gap(10),
                    Expanded(
                      child: CallbackShortcuts(
                        bindings: {
                          const SingleActivator(LogicalKeyboardKey.arrowDown): () => _move(1, items.length),
                          const SingleActivator(LogicalKeyboardKey.arrowUp): () => _move(-1, items.length),
                        },
                        child: TextField(
                          controller: _query,
                          autofocus: true,
                          style: sansStyle(17.3),
                          onChanged: (_) => setState(() => _selected = 0),
                          onSubmitted: (_) {
                            if (items.isNotEmpty) _run(items[_selected]);
                          },
                          decoration: const InputDecoration(
                            hintText: 'Search pets, reminders, journal, or type a command',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding: EdgeInsets.symmetric(vertical: 16),
                          ),
                        ),
                      ),
                    ),
                  ]),
                ),
                Flexible(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: math.min(MediaQuery.sizeOf(context).height * .56, 460)),
                    child: items.isEmpty
                        ? Padding(padding: const EdgeInsets.all(18), child: Muted('Nothing matches “${_query.text}”.'))
                        : ListView(controller: _scroll, shrinkWrap: true, padding: const EdgeInsets.all(8), children: rows),
                  ),
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(border: Border(top: BorderSide(color: p.line))),
                  child: const Muted('Up and Down arrows to move, Enter to open, Esc to close', size: 13.8),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
