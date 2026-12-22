// Shared pieces for the newer screens: filter pills, a search box, status chips and a back link.
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'art.dart';
import 'motion.dart';
import 'theme.dart';
import 'widgets.dart';

/// A toggle pill for filters ("Vets", "Saved"). Announced as a toggle button.
class FilterPill extends StatelessWidget {
  const FilterPill(this.label, {super.key, required this.selected, required this.onTap, this.icon, this.count});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? icon;
  final int? count;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final (accent, accentInk) = Accent.of(context);
    final fg = selected ? accentInk : p.ink;
    return Semantics(
      button: true,
      toggled: selected,
      label: count != null ? '$label, $count' : label,
      excludeSemantics: true,
      onTap: onTap,
      child: PressScale(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(99),
          child: AnimatedContainer(
            duration: Motion.micro,
            constraints: const BoxConstraints(minHeight: 40),
            padding: EdgeInsets.fromLTRB(icon != null ? 10 : 14, 0, 14, 0),
            decoration: BoxDecoration(
              color: selected ? accent : p.paper,
              border: Border.all(color: selected ? Color.lerp(accent, accentInk, .25)! : p.line),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[PawIcon(icon!, size: 18, color: fg), const Gap(6)],
              Text(label, style: sansStyle(14.4, weight: FontWeight.w600, color: fg)),
              if (count != null) ...[const Gap(6), Text('$count', style: sansStyle(13, weight: FontWeight.w700, color: selected ? accentInk : p.ink2))],
            ]),
          ),
        ),
      ),
    );
  }
}

/// A row of pills that scrolls sideways on small screens instead of wrapping into a tall block.
class PillRow extends StatelessWidget {
  const PillRow({super.key, required this.children, this.label});
  final List<Widget> children;
  final String? label;
  @override
  Widget build(BuildContext context) {
    final row = Wrap(spacing: 8, runSpacing: 8, children: children);
    final body = isNarrow(context)
        ? SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(children: [for (final (i, child) in children.indexed) ...[if (i > 0) const Gap(8), child]]),
          )
        : row;
    return label == null ? body : Semantics(container: true, label: label, child: body);
  }
}

class SearchBox extends StatelessWidget {
  const SearchBox({super.key, required this.controller, required this.label, required this.onChanged, this.hint, this.glyph});
  final TextEditingController controller;
  final String label;
  final String? hint;
  final Widget? glyph;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: sansStyle(16),
      decoration: InputDecoration(
        hintText: hint ?? label,
        labelText: null,
        prefixIcon: Padding(padding: const EdgeInsets.only(left: 12, right: 6), child: glyph ?? PawIcon('search', size: 20, color: p.ink2)),
        prefixIconConstraints: const BoxConstraints(minWidth: 40),
        enabledBorder: glyph == null ? null : OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
                icon: PawIcon('close', size: 18, color: p.ink2),
              ),
      ),
    );
  }
}


/// A small coloured label: "Confirmed", "Canceled".
class StatusChip extends StatelessWidget {
  const StatusChip(this.label, {super.key, this.tone = 'mint', this.icon});
  final String label, tone;
  final String? icon;
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = context.pal.tone(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[PawIcon(icon!, size: 14, color: fg, stroke: 2.2), const Gap(4)],
        Text(label, style: sansStyle(12.8, weight: FontWeight.w700, color: fg)),
      ]),
    );
  }
}

/// "← Services" above a detail page.
class BackLink extends StatelessWidget {
  const BackLink(this.label, this.route, {super.key});
  final String label, route;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Align(alignment: Alignment.centerLeft, child: LinkBtn(label, icon: 'left', underline: false, onPressed: () => context.go(route))),
      );
}

/// A bookmark toggle that springs when turned on.
class SaveToggle extends StatelessWidget {
  const SaveToggle({super.key, required this.saved, required this.label, required this.onPressed, this.size = 44});
  final bool saved;
  final String label;
  final VoidCallback onPressed;
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(
        toggled: saved,
        child: Pop(
          active: saved,
          child: IconBtn(saved ? 'bookmarked' : 'bookmark', label: saved ? 'Remove $label from saved' : 'Save $label', quiet: !saved, current: saved, size: size, onPressed: onPressed),
        ),
      );
}
