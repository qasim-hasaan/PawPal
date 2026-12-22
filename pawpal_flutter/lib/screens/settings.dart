// Settings: name, appearance, formats, inbox choices, data and backups, the sample pet, and deleting everything.
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../art.dart';
import '../copy.dart';
import '../editors.dart';
import '../logic/care.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final _name = TextEditingController(text: AppScope.read(context).settings['name'] as String? ?? '');
  final _nameFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _nameFocus.addListener(() {
      if (!_nameFocus.hasFocus) _saveName();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppScope.read(context).refreshStorage();
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  void _saveName() {
    final state = AppScope.read(context);
    final name = _name.text.trim();
    if (name != state.settings['name']) state.setSetting('name', name);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final s = state.settings;
    final notify = (s['notify'] as Map).cast<String, dynamic>();
    final narrow = isNarrow(context);
    String size(int? bytes) => bytes == null
        ? 'unknown'
        : bytes >= 1073741824
            ? '${(bytes / 1073741824).toStringAsFixed(1)} GB'
            : '${(bytes / 1048576).toStringAsFixed(1)} MB';
    final storage = state.storage;
    final demo = state.mode == 'demo';
    Widget panel(String title, List<Widget> children) => RuledPanel(
          top: 18,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            H2(title),
            for (final child in children) ...[const Gap(14), child],
          ]),
        );
    Widget toggle(String key, String label) => MergeSemantics(
          child: InkWell(
            onTap: () => state.setNotify(key, notify[key] != true),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(children: [
                Switch(value: notify[key] == true, onChanged: (v) => state.setNotify(key, v)),
                const Gap(12),
                Expanded(child: Text(label)),
              ]),
            ),
          ),
        );
    final formats = [
      Field(
        label: 'Date format',
        child: Select(label: 'Date format', value: s['dateFormat'] as String, options: const {'mdy': 'Dec 22, 2026', 'dmy': '22 Dec 2026', 'iso': '2026-12-22'}, onChanged: (v) => state.setSetting('dateFormat', v)),
      ),
      Field(
        label: 'Time',
        child: Select(label: 'Time', value: '${s['clock']}', options: const {'12': '12-hour (8:30 PM)', '24': '24-hour (20:30)'}, onChanged: (v) => state.setSetting('clock', v)),
      ),
      Field(
        label: 'Weight unit',
        child: Select(label: 'Weight unit', value: s['unit'] as String, options: const {'kg': 'Kilograms (kg)', 'lb': 'Pounds (lb)'}, onChanged: (v) => state.setSetting('unit', v)),
      ),
      Field(label: 'Currency', child: Select(label: 'Currency', value: s['currency'] as String, options: currencies, onChanged: (v) => state.setSetting('currency', v))),
      Field(
        label: 'First day of the week',
        child: Select(label: 'First day of the week', value: (s['weekStart'] as num).toInt(), options: const {1: 'Monday', 0: 'Sunday', 6: 'Saturday'}, onChanged: (v) => state.setSetting('weekStart', v)),
      ),
    ];
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const PageHead('Settings', lede: 'Changes save as you make them.'),
        panel('You', [
          Field(
            label: 'What should PawPal call you?',
            child: TextField(
              controller: _name,
              focusNode: _nameFocus,
              maxLength: 40,
              onSubmitted: (_) => _saveName(),
              decoration: const InputDecoration(counterText: ''),
            ),
          ),
        ]),
        const Gap(30),
        panel('Appearance', [
          Choices<String>(label: 'Theme', value: s['theme'] as String, options: const {'system': 'Match device', 'light': 'Light', 'dark': 'Dark'}, onChanged: (v) => state.setSetting('theme', v)),
          Choices<String>(label: 'Motion', value: s['motion'] as String, options: const {'system': 'Match device', 'reduced': 'Reduced', 'full': 'Full'}, onChanged: (v) => state.setSetting('motion', v)),
          const Muted('Reduced turns off the companion’s movement, page transitions and celebrations.', size: 13.8),
          Choices<String>(
            label: 'Text size',
            value: state.textScale >= 1.25 ? '1.3' : state.textScale >= 1.1 ? '1.15' : '1.0',
            options: const {'1.0': '100%', '1.15': '115%', '1.3': '130%'},
            onChanged: (v) => state.setSetting('textScale', double.parse(v)),
          ),
          const Muted('Adds to the text size set on your device.', size: 13.8),
        ]),
        const Gap(30),
        panel('Formats', [narrow ? Column(children: [for (final (i, f) in formats.indexed) ...[if (i > 0) const Gap(12), f]]) : Grid(columns: 2, children: formats)]),
        const Gap(30),
        panel('Alerts', [
          _AlertsSetting(),
        ]),
        const Gap(30),
        panel('Inbox', [
          const Muted('PawPal lists these inside the app only. It cannot alert you when it is closed.', size: 13.8),
          Column(children: [
            toggle('overdue', 'Overdue tasks'),
            toggle('upcoming', 'Today’s tasks and upcoming appointments'),
            toggle('vaccines', 'Vaccinations due'),
            toggle('milestones', 'Birthdays and adoption anniversaries'),
            toggle('bookings', 'Bookings in the next two days'),
          ]),
        ]),
        const Gap(30),
        panel('Your data', [
          const Text('Everything you enter stays in this browser on this device. PawPal has no account and sends nothing to a server. Clearing this site’s data in the browser deletes it, so keep a backup.'),
          Glance([
            (state.pets.length, 'pet', 'pets'),
            (state.data!['reminders'].length as int, 'reminder', 'reminders'),
            (state.data!['entries'].length as int, 'journal entry', 'journal entries'),
            (state.data!['memories'].length as int, 'moment', 'moments'),
            ((state.data!['providers'] as List?)?.length ?? 0, 'provider', 'providers'),
            ((state.data!['bookings'] as List?)?.length ?? 0, 'booking', 'bookings'),
            (state.data!['expenses'].length as int, 'expense', 'expenses'),
          ]),
          Text(
            'Storage used by this site: ${size(storage.usage)} of ${size(storage.quota)} available. ${storage.persisted ? 'The browser will keep this data when space runs low.' : 'The browser may clear this data when the device runs low on space.'}',
            style: const TextStyle(fontSize: 13.8),
          ),
          Wrap(spacing: 10, runSpacing: 10, children: [
            Btn('Export backup', icon: 'download', style: BtnStyle.primary, onPressed: state.exportBackup),
            Btn('Restore from backup', icon: 'upload', onPressed: () => restoreFromFile(context)),
            if (!storage.persisted) Btn('Ask the browser to keep data', icon: 'database', onPressed: state.askPersist),
          ]),
        ]),
        const Gap(30),
        panel('Sample pet', [
          Muted(demo ? 'You are exploring the sample data. It is kept apart from your own pets.' : 'Explore PawPal with Milo, a sample dog. His records stay separate from yours.'),
          Align(
            alignment: Alignment.centerLeft,
            child: demo
                ? Btn('Leave the sample', icon: 'left', onPressed: () => leaveSample(context))
                : Btn('Explore with Milo', icon: 'paw', onPressed: () {
                    state.enterDemo();
                    context.go('/today');
                  }),
          ),
        ]),
        const Gap(30),
        panel('About PawPal', [
          const Muted('Version $version. Flutter web build. Fonts: Fraunces and DM Sans (SIL Open Font License). Icons and illustrations are original to PawPal.', size: 13.8),
        ]),
        const Gap(30),
        panel('Delete everything', [
          Muted('Removes every pet, record and photo ${demo ? 'in the sample' : 'from this device'}. Export a backup first if you might want it back.'),
          Align(alignment: Alignment.centerLeft, child: Btn('Delete all data', icon: 'trash', style: BtnStyle.danger, onPressed: () => deleteEverything(context))),
        ]),
      ]),
    );
  }
}

void leaveSample(BuildContext context) {
  final state = AppScope.read(context);
  state.exitDemo();
  context.go(state.settings['onboarded'] == true ? '/today' : '/welcome');
}

Future<void> deleteEverything(BuildContext context) async {
  final state = AppScope.read(context);
  final router = GoRouter.of(context);
  final demo = state.mode == 'demo';
  final deleted = await confirm(context,
      title: 'Delete all data?',
      label: 'Delete everything',
      text: demo ? 'The sample data is reset to its starting state.' : 'Every pet, reminder, journal entry, memory, expense and photo on this device is deleted.',
      confirmText: 'I have a backup or do not need this data',
      run: () async {
        await state.deleteAll();
        return true;
      });
  if (deleted) router.go(demo ? '/today' : '/welcome');
}

/// Alerts while PawPal is open, with each browser permission state explained, and quiet hours.
class _AlertsSetting extends StatefulWidget {
  @override
  State<_AlertsSetting> createState() => _AlertsSettingState();
}

class _AlertsSettingState extends State<_AlertsSetting> {
  bool _asking = false;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final permission = state.browser.notificationPermission;
    final on = state.settings['alerts'] == true && permission == 'granted';
    final quiet = ((state.settings['quietHours'] as Map?) ?? const {}).cast<String, dynamic>();
    final (icon, message, tone) = switch (permission) {
      'unsupported' => ('bell-off', 'This browser cannot show alerts. Today and the Inbox still list everything that is due.', p.ink2),
      'denied' => ('bell-off', 'Alerts are blocked for this site. Allow notifications in your browser’s site settings, then turn this on again. Today and the Inbox still show your schedule.', p.error),
      _ when on => ('bell', 'On. Alerts appear for reminders that have an alert time, while PawPal is open in a tab or window.', p.forest),
      _ => ('bell', 'Off. Your browser asks for permission the first time you turn this on.', p.ink2),
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      MergeSemantics(
        child: InkWell(
          onTap: permission == 'unsupported' || _asking ? null : () => _toggle(state, !on),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(children: [
              Switch(value: on, onChanged: permission == 'unsupported' || _asking ? null : (v) => _toggle(state, v)),
              const Gap(12),
              const Expanded(child: Text('Show alerts for reminders')),
            ]),
          ),
        ),
      ),
      const Gap(6),
      Semantics(
        liveRegion: true,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: PawIcon(icon, size: 18, color: tone)),
          const Gap(8),
          Expanded(child: Text(message, style: sansStyle(14.4, color: tone))),
        ]),
      ),
      const Gap(6),
      const Muted('PawPal has no server, so it cannot alert you when every PawPal tab is closed. Choose the alert time for each reminder in its editor.', size: 13.6),
      const Gap(14),
      CheckRow(value: quiet['on'] == true, label: 'Quiet hours: no alerts between these times', onChanged: (v) => state.setQuietHours({'on': v})),
      if (quiet['on'] == true) ...[
        const Gap(8),
        Row(children: [
          Expanded(child: Field(label: 'From', child: TimeInput(label: 'Quiet from', value: str(quiet['from']).isEmpty ? '22:00' : quiet['from'] as String, onChanged: (v) => state.setQuietHours({'from': v})))),
          const Gap(12),
          Expanded(child: Field(label: 'To', child: TimeInput(label: 'Quiet until', value: str(quiet['to']).isEmpty ? '07:00' : quiet['to'] as String, onChanged: (v) => state.setQuietHours({'to': v})))),
        ]),
      ],
    ]);
  }

  Future<void> _toggle(AppState state, bool value) async {
    if (!value) {
      state.disableAlerts();
      return;
    }
    setState(() => _asking = true);
    await state.enableAlerts();
    if (mounted) setState(() => _asking = false);
  }
}
