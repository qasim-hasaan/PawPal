// Pets: the list of pets, archived pets, and each pet's profile.
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../art.dart';
import '../editors.dart';
import '../logic/care.dart';
import '../logic/format.dart';
import '../logic/insights.dart';
import '../logic/local.dart';
import '../pawpal_design.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'wellness.dart' show RecordItem, RecordList;

String _facts(Json pet, String today) => [str(pet['breed']).isNotEmpty ? pet['breed'] as String : str(pet['species']), ageText(pet['birthday'] as String?, today)]
    .where((s) => s.isNotEmpty)
    .join(', ');

/// The welcome photo in an arch, from the web app's assets.
class WelcomeArch extends StatelessWidget {
  const WelcomeArch({super.key, this.height, this.radius = 22});
  final double? height;
  final double radius;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.vertical(top: const Radius.circular(999), bottom: Radius.circular(radius)),
        child: Image.asset(
          'assets/images/welcome.webp',
          height: height,
          width: double.infinity,
          fit: BoxFit.cover,
          alignment: const Alignment(-.16, -.1),
          semanticLabel: 'A golden retriever and a tabby cat resting together',
        ),
      );
}

class PetsScreen extends StatelessWidget {
  const PetsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final active = state.visiblePets;
    final archived = state.pets.where((pet) => pet['archived'] == true).toList();
    return LayoutBuilder(builder: (context, box) {
      final columns = ((box.maxWidth + 18) / (320 + 18)).floor().clamp(1, 4);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PageHead('Your pets',
            lede: 'Each pet keeps its own routine, journal, memories and expenses.',
            actions: [Btn('Add pet', icon: 'plus', style: BtnStyle.primary, onPressed: () => editPet(context))]),
        if (active.isNotEmpty)
          Grid(columns: columns, gap: 18, children: [for (final pet in active) _PetCard(pet: pet)])
        else ...[
          const WelcomeArch(height: 300),
          const Gap(18),
          EmptyState(title: 'Add your first pet', body: 'Give each pet a care routine and a health journal.', showArt: false, actionLabel: 'Add pet', onAction: () => editPet(context)),
        ],
        if (archived.isNotEmpty) ...[
          const Gap(36),
          const SectionHead('Archived'),
          const Muted('Archived pets keep all their records but are hidden from Today, Calendar and reminders.'),
          const Gap(8),
          RecordList(items: [
            for (final pet in archived)
              RecordItem(
                leading: Avatar(pet, size: 44),
                title: pet['name'] as String,
                subtitle: str(pet['breed']).isNotEmpty ? pet['breed'] as String : str(pet['species']),
                trailing: [
                  Btn('Restore', icon: 'restore', small: true, onPressed: () => state.restorePet(pet['id'] as String)),
                  Btn('Open', small: true, semanticLabel: 'Open ${pet['name']}', onPressed: () => context.go('/pet/${pet['id']}')),
                ],
              ),
          ]),
        ],
        const Gap(28),
        Row(children: [
          PawIcon('info', size: 18, color: p.ink2),
          const Gap(8),
          const Expanded(child: Muted('PawPal saves everything on this device. Export a backup in Settings to keep a copy.', size: 14.4)),
        ]),
      ]);
    });
  }
}

class _PetCard extends StatelessWidget {
  const _PetCard({required this.pet});
  final Json pet;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final rows = careForDay(state.data!, pet['id'] as String, state.today).where((row) => !row.skipped).toList();
    final done = rows.where((row) => row.done).length;
    final isActive = pet['id'] == state.data!['activePetId'];
    final ink = p.butterInk;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.butter,
        borderRadius: BorderRadius.circular(26),
        border: isActive ? Border.all(color: p.forest, width: 2) : null,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(
          link: true,
          label: '${pet['name']}, ${_facts(pet, state.today)}',
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => context.go('/pet/${pet['id']}'),
            child: Row(children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(999), bottom: Radius.circular(22)),
                child: SizedBox(width: 96, height: 120, child: PetPortrait(pet: pet, background: Color.lerp(p.butter, p.ground, .55))),
              ),
              const Gap(16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(pet['name'] as String, style: serifStyle(24.8, color: ink, height: 1.1, spacing: -.02)),
                  const Gap(3),
                  Text(_facts(pet, state.today), style: sansStyle(16, color: ink.withValues(alpha: .8))),
                  Text(rows.isNotEmpty ? '$done of ${rows.length} task${rows.length == 1 ? '' : 's'} done today' : 'Nothing planned today', style: sansStyle(13.8, color: ink)),
                  if (pet['sample'] == true) Text('Sample pet', style: sansStyle(13, weight: FontWeight.w600, color: ink)),
                ]),
              ),
            ]),
          ),
        ),
        const Gap(12),
        if (isActive)
          SizedBox(height: 40, child: Align(alignment: Alignment.centerLeft, child: Text('Active', style: sansStyle(13, weight: FontWeight.w600, color: p.forest))))
        else
          Btn('Make active', small: true, semanticLabel: 'Make ${pet['name']} the active pet', onPressed: () => state.activatePet(pet['id'] as String)),
      ]),
    );
  }
}

class PetProfileScreen extends StatelessWidget {
  const PetProfileScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final pet = state.petById(id);
    if (pet == null) return const PetsScreen();
    final data = state.data!;
    final today = state.today;
    final width = screenWidth(context);
    final narrow = width <= 640;
    final latest = weightSeries(data, id).lastOrNull;
    final reminders = listOf(data, 'reminders').where((item) => item['petId'] == id && (str(item['until']).isEmpty || !before(item['until'] as String, today))).toList();
    final entries = listOf(data, 'entries').where((entry) => entry['petId'] == id).length;
    final memories = listOf(data, 'memories').where((memory) => memory['petId'] == id).length;
    final milestones = nextMilestones(pet, today);
    const sexes = {'female': 'Female', 'male': 'Male', 'unknown': 'Unknown'};
    final age = ageText(pet['birthday'] as String?, today);
    final facts = <(String, String)>[
      ('Species', str(pet['species'])),
      ('Breed', str(pet['breed'])),
      ('Sex', sexes[pet['sex']] ?? ''),
      ('Colour', str(pet['color'])),
      ('Birthday', str(pet['birthday']).isEmpty ? '' : '${formatDate(pet['birthday'] as String)}${age.isNotEmpty ? ' ($age)' : ''}'),
      ('Adopted', str(pet['adoption']).isEmpty ? '' : formatDate(pet['adoption'] as String)),
      ('Latest weight', latest == null ? '' : '${formatWeight(latest.kg)}, ${relativeDay(latest.date, today)}'),
    ].where((f) => f.$2.isNotEmpty).toList();
    final health = <(String, String)>[
      ('Allergies', str(pet['allergies'])),
      ('Medical notes', str(pet['medical'])),
      ('Microchip', str(pet['microchip'])),
      ('Usual clinic', str(pet['clinic'])),
      ('Emergency contact', str(pet['emergency'])),
    ].where((f) => f.$2.isNotEmpty).toList();

    final species = str(pet['breed']).isEmpty ? str(pet['species']) : str(pet['breed']);
    final owner = str(state.settings['name']);
    final nextBooking = (listOf(data, 'bookings').where((item) =>
        item['petId'] == id && const {'today', 'upcoming'}.contains(bookingStatus(item, today, state.now))).toList()
        ..sort((a, b) => '${a['date']}${a['time']}'.compareTo('${b['date']}${b['time']}'))).firstOrNull;
    final hero = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const DesignBack('Profile', '/profile'),
      DesignHeader('${pet['name']}’s profile'),
      ClipRRect(
        borderRadius: BorderRadius.circular(25),
        child: AspectRatio(aspectRatio: narrow ? 362 / 290 : 2.25, child: PetPortrait(pet: pet, mood: 'happy')),
      ),
      const Gap(24),
      H2(species.isEmpty ? str(pet['name']) : species, size: 27),
      const Gap(6),
      Muted([age, if (owner.isNotEmpty) 'Cared for by $owner', if (pet['archived'] == true) 'Archived']
        .where((s) => s.isNotEmpty).join(' · ')),
      if (str(pet['traits']).isNotEmpty) ...[const Gap(8), Muted(str(pet['traits']))],
      const Gap(20),
      DesignRow('weight', 'Weight history',
        detail: latest == null ? 'No measurements yet' : 'Latest measurement · ${formatWeight(latest.kg)}',
        onTap: pet['archived'] == true ? null : () => context.push('/weight?pet=${Uri.encodeQueryComponent(id)}')),
      const Gap(10),
      DesignRow('calendar', 'Next appointment', tone: 'butter',
        detail: nextBooking == null ? 'No upcoming bookings' : '${nextBooking['service']} · ${formatDate(nextBooking['date'] as String, 'short')}',
        onTap: nextBooking == null ? () => context.go('/bookings') : () => context.push('/booking/${Uri.encodeComponent(nextBooking['id'] as String)}')),
      const Gap(10),
      DesignRow('camera', '${pet['name']}’s moments', tone: 'blue', detail: plural(memories, 'memory', 'memories'),
        onTap: pet['archived'] == true ? null : () => context.push('/moments?pet=${Uri.encodeQueryComponent(id)}')),
      const Gap(16),
      Wrap(spacing: 10, runSpacing: 10, children: [
        Btn('Edit profile', icon: 'edit', style: BtnStyle.primary, onPressed: () => editPet(context, pet)),
        Btn('All pets', onPressed: () => context.go('/pets')),
        if (pet['archived'] == true)
          Btn('Restore', icon: 'restore', onPressed: () => state.restorePet(id))
        else if (pet['id'] != data['activePetId'])
          Btn('Make active', onPressed: () => state.activatePet(id)),
      ]),
      const Gap(24),
    ]);
    Widget panel(String title, List<Widget> children) => RuledPanel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [H2(title), const Gap(10), ...children]),
        );
    final panels = [
      panel('About', [
        if (facts.isEmpty) const Muted('Add a birthday, colour and more in the profile.') else FactsList(facts),
        if (str(pet['favorites']).isNotEmpty) ...[const Gap(10), const H3('Favourite things'), const Gap(4), Text(pet['favorites'] as String)],
      ]),
      panel('Health information', [if (health.isEmpty) const Muted('No allergies, medical notes or microchip number saved.') else FactsList(health)]),
      panel('Care at a glance', [
        Glance([(reminders.length, 'active reminder', 'active reminders'), (entries, 'journal entry', 'journal entries'), (memories, 'memory', 'memories')]),
        if (milestones.isNotEmpty) ...[
          const Gap(10),
          Row(children: [
            PawIcon(milestones.first.icon, size: 18),
            const Gap(6),
            Expanded(child: Text('${milestones.first.title} is ${relativeDay(milestones.first.date, today)}.', style: sansStyle(13.8))),
          ]),
        ],
      ]),
      panel('Routine', [
        if (reminders.isEmpty)
          const Muted('No reminders yet.')
        else
          for (final item in reminders)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item['title'] as String, style: sansStyle(16, weight: FontWeight.w700)),
                Muted(describeSchedule(item)),
              ]),
            ),
      ]),
      panel('Archive or delete', [
        Muted('Archiving hides ${pet['name']} from daily care and keeps every record. Deleting removes ${pet['name']} and all reminders, journal entries, memories, photos and expenses for good.'),
        const Gap(14),
        Wrap(spacing: 10, runSpacing: 10, children: [
          if (pet['archived'] != true) Btn('Archive', icon: 'archive', onPressed: () => archivePet(context, id)),
          Btn('Delete permanently', icon: 'trash', style: BtnStyle.danger, onPressed: () => deletePetForever(context, id)),
        ]),
      ]),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      hero,
      width > 899 ? Grid(columns: 2, gap: 32, runGap: 26, children: panels) : Column(children: [for (final (i, panel) in panels.indexed) ...[if (i > 0) const Gap(26), panel]]),
    ]);
  }
}
