import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'art.dart';
import 'logic/format.dart';
import 'logic/insights.dart';
import 'theme.dart';
import 'widgets.dart';

const designForest = Color(0xFF113F31);
const designLime = Color(0xFFBFF36C);
const designGold = Color(0xFFFFE18C);
const designBlue = Color(0xFFDDEDFE);

class DesignGlyph extends StatelessWidget {
  const DesignGlyph(this.name, {super.key, this.color, this.selected = false});
  final String name;
  final Color? color;
  final bool selected;

  static const _files = {
    'today': '4e0e381199126514',
    'wellness': '465db0032068ebbb',
    'memories': '9c90283b588c449f',
    'services': '20d0ecde531f7ac8',
    'user': 'eadbff8cb717eb16',
    'brand': 'b639748f6eec40c4',
    'bell': '94c045e8c9cbfb6d',
    'walk': '71936d1d22ba4ce3',
    'check': '3971077725ec5097',
    'weight': '07f96e63461e73f6',
    'vet': '98bf17982fdab5a0',
    'right': '6e4ff55a3efa0cc7',
    'vaccine': '478723a2b1d7d470',
    'records': '89d3be17435ae229',
    'calendar': '3575bcc7fa37cf76',
    'pin': 'a2f91768121d62c9',
    'settings': 'b1e273789a025051',
    'bookmark': '03802f6911573d80',
    'insights': 'abb2386ddb2b5376',
    'clock': '54ef034812f33278',
    'paw': 'e669457425787776',
    'camera': '8df0d3d75f9ba0ca',
    'grooming': '3a90119293f2e598',
    'today-selected': '006c697e59e232b6',
    'wellness-selected': 'bbbb4c019fadec74',
    'services-selected': 'd279bfcf9f8db5ee',
    'user-selected': 'dd9502becf72cd45',
  };

  @override
  Widget build(BuildContext context) {
    final file = (selected ? _files['$name-selected'] : null) ?? _files[name];
    final ink = color ?? context.pal.pine;
    return file == null
        ? PawIcon(name, size: 18, color: ink)
        : SvgPicture.asset(
            'assets/images/pawpal-02-$file.svg',
            colorFilter: ColorFilter.mode(ink, BlendMode.srcIn),
            excludeFromSemantics: true,
          );
  }
}

class DesignHeader extends StatelessWidget {
  const DesignHeader(this.title, {super.key, this.contextLabel, this.action});
  final String title;
  final String? contextLabel;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (contextLabel != null) ...[
                Text(
                  contextLabel!.toUpperCase(),
                  style: sansStyle(
                    12,
                    weight: FontWeight.w600,
                    color: context.pal.ink2,
                  ),
                ),
                const Gap(4),
              ],
              H1(title, size: 38),
            ],
          ),
        ),
        if (action != null) ...[const Gap(8), action!],
      ],
    ),
  );
}

class DesignBack extends StatelessWidget {
  const DesignBack(this.label, this.route, {super.key});
  final String label, route;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Btn(
        label,
        icon: 'left',
        onPressed: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go(route);
          }
        },
      ),
    ),
  );
}

class DesignRow extends StatelessWidget {
  const DesignRow(
    this.icon,
    this.title, {
    super.key,
    this.detail,
    this.tone = 'mint',
    this.onTap,
    this.trailing,
  });
  final String icon, title, tone;
  final String? detail;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final (background, ink) = tone == 'blue'
        ? (p.dark ? p.lilac : designBlue, p.pine)
        : tone == 'lime'
        ? (designLime, designForest)
        : p.tone(tone);
    return Material(
      color: p.paper,
      borderRadius: BorderRadius.circular(19),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: background,
                  ),
                  child: DesignGlyph(icon, color: ink),
                ),
                const Gap(13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: sansStyle(
                          16,
                          weight: FontWeight.w700,
                          color: p.ink,
                        ),
                      ),
                      if (detail != null && detail!.isNotEmpty)
                        Muted(detail!, size: 13),
                    ],
                  ),
                ),
                if (trailing != null || onTap != null) ...[
                  const Gap(8),
                  trailing ?? const DesignGlyph('right'),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class DesignWeightCard extends StatelessWidget {
  const DesignWeightCard({
    super.key,
    required this.points,
    required this.title,
    this.range,
    this.onSelect,
  });
  final List<WeightPoint> points;
  final String title;
  final Widget? range;
  final ValueChanged<WeightPoint>? onSelect;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.mint,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(child: H3('Weight trend')),
              ?range,
            ],
          ),
          const Gap(6),
          if (points.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Muted('No weights recorded in this range.'),
            )
          else ...[
            Wrap(
              spacing: 24,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  formatWeight(points.last.kg),
                  style: designTitleStyle(38, color: p.ink),
                ),
                if (points.length > 1)
                  Text(
                    '${formatWeightChange(points.last.kg - points.first.kg)} since ${formatDate(points.first.date, 'short')}',
                    style: sansStyle(
                      14,
                      weight: FontWeight.w600,
                      color: p.mintInk,
                    ),
                  ),
              ],
            ),
            const Gap(18),
            WeightChart(
              points: points,
              unit: prefs.unit,
              title: title,
              onSelect: onSelect,
              compact: true,
            ),
            if (points.length > 1)
              Text('Drag across the chart to compare logs', textAlign: TextAlign.center,
                style: sansStyle(12, weight: FontWeight.w600, color: p.mintInk)),
            const Gap(4),
          ],
        ],
      ),
    );
  }
}
