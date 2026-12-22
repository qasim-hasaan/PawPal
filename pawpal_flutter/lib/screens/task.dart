import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../art.dart';
import '../editors.dart';
import '../logic/care.dart';
import '../logic/format.dart';
import '../pawpal_design.dart';
import '../state.dart';
import '../widgets.dart';

void showTaskDetail(BuildContext context, CareRow row, String viewDay) =>
    context.push(
      '/task/${Uri.encodeComponent(row.id)}/${row.originalDay}/$viewDay',
    );

class TaskDetailScreen extends StatelessWidget {
  const TaskDetailScreen({
    super.key,
    required this.id,
    required this.day,
    required this.viewDay,
  });
  final String id, day, viewDay;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final reminder = state.reminder(id);
    final row = reminder == null || !isDateKey(day) || !isDateKey(viewDay)
        ? null
        : careForDay(state.data!, reminder['petId'] as String, viewDay)
              .where((item) => item.id == id && item.originalDay == day)
              .firstOrNull;
    if (row == null || reminder == null) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DesignBack('Today', '/today'),
          H1('Task unavailable'),
          Muted('This occurrence is no longer on the schedule.'),
        ],
      );
    }
    final pet = state.petById(reminder['petId'] as String?);
    final category = categories[reminder['category']] ?? categories['other']!;
    final title = reminder['title'] as String;
    final notes = str(reminder['notes']);
    final status = rowStatus(row, viewDay, state.now);
    void actions() => openTask(context, id, day, viewDay);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const DesignBack('Today', '/today'),
        DesignHeader(title),
        ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: AspectRatio(
            aspectRatio: 362 / 224,
            child: pet?['sample'] == true && reminder['category'] == 'walk'
                ? Image.asset(
                    'assets/images/pawpal-02-5078507089bed85d.png',
                    fit: BoxFit.cover,
                    semanticLabel: 'Milo in the snow',
                  )
                : PetPortrait(pet: pet, mood: 'happy'),
          ),
        ),
        const Gap(26),
        H2(formatDate(viewDay, 'long')),
        const Gap(18),
        DesignRow(
          'clock',
          formatTime(row.time),
          detail: describeSchedule(reminder),
          tone: 'butter',
          onTap: actions,
        ),
        const Gap(12),
        DesignRow(
          category.icon,
          [
            category.label,
            str(pet?['name']),
          ].where((s) => s.isNotEmpty).join(' with '),
          detail: switch (status) {
            'done' => 'Done',
            'skipped' => 'Skipped',
            'overdue' => 'Overdue',
            _ => row.snoozed ? 'Snoozed' : 'Scheduled',
          },
          onTap: actions,
        ),
        if (notes.isNotEmpty) ...[
          const Gap(28),
          const H3('Care note'),
          const Gap(6),
          Muted(notes),
        ],
        const Gap(24),
        Align(
          alignment: Alignment.centerLeft,
          child: Btn('Task actions', onPressed: actions),
        ),
        const Gap(24),
        Btn(
          'Back to today’s plan',
          style: BtnStyle.primary,
          large: true,
          onPressed: () => context.go('/today'),
        ),
      ],
    );
  }
}
