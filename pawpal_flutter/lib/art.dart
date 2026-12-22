// Original artwork, ported from the web app: icons, the pet companion, portraits and the PawPath leash line.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import 'browser/browser.dart';
import 'logic/care.dart';
import 'state.dart';
import 'theme.dart';
import 'motion.dart';

const _paths = {
  'today': '<circle cx="12" cy="12" r="4"/><path d="M12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5.3 5.3l1.4 1.4M17.3 17.3l1.4 1.4M5.3 18.7l1.4-1.4M17.3 6.7l1.4-1.4"/>',
  'calendar': '<rect x="3.5" y="5" width="17" height="15.5" rx="3"/><path d="M8 3v4M16 3v4M3.5 10h17"/><path d="M8 14h.01M12 14h.01M16 14h.01M8 17h.01M12 17h.01"/>',
  'wellness': '<path d="M12 20.5s-7.5-4.4-7.5-10.2A4.3 4.3 0 0 1 12 7.6a4.3 4.3 0 0 1 7.5 2.7c0 5.8-7.5 10.2-7.5 10.2z"/><path d="M7.5 12.5h2.2l1.3-2.2 2 4 1.2-1.8h2.3"/>',
  'paw': '<ellipse cx="6.6" cy="10.4" rx="1.7" ry="2.1"/><ellipse cx="10" cy="6.6" rx="1.7" ry="2.2"/><ellipse cx="14" cy="6.6" rx="1.7" ry="2.2"/><ellipse cx="17.4" cy="10.4" rx="1.7" ry="2.1"/><path d="M8.3 17.4c0-2.7 1.7-5 3.7-5s3.7 2.3 3.7 5c0 1.7-1.6 2.6-3.7 2.6s-3.7-.9-3.7-2.6z"/>',
  'memories': '<rect x="3.5" y="4.5" width="17" height="15" rx="3"/><path d="M3.5 16l4.6-4.4a1.5 1.5 0 0 1 2 0l3.4 3.2 2.1-1.9a1.5 1.5 0 0 1 2 0l2.9 2.7"/><circle cx="15.5" cy="9" r="1.6"/>',
  'insights': '<path d="M4 20h16"/><path d="M6.5 16.5v-4M11 16.5v-9M15.5 16.5v-6M20 16.5V5"/>',
  'expenses': '<path d="M4 7.5A2.5 2.5 0 0 1 6.5 5H18v3"/><rect x="4" y="7.5" width="16.5" height="12" rx="2.5"/><path d="M16 13.5h1.5"/>',
  'bell': '<path d="M6 16.5v-5.2a6 6 0 0 1 12 0v5.2l1.5 1.8h-15z"/><path d="M10 20.5a2.2 2.2 0 0 0 4 0"/>',
  'settings': '<path d="M4 7h9M17 7h3M4 17h3M11 17h9"/><circle cx="15" cy="7" r="2"/><circle cx="9" cy="17" r="2"/>',
  'search': '<circle cx="11" cy="11" r="6"/><path d="M15.5 15.5l4.5 4.5"/>',
  'plus': '<path d="M12 5v14M5 12h14"/>',
  'check': '<path d="M5.5 12.5l4 4 9-9.5"/>',
  'snooze': '<circle cx="12" cy="13" r="7"/><path d="M12 9.5V13l2.3 1.6M4.5 5.5l2-2M19.5 5.5l-2-2"/>',
  'edit': '<path d="M4 20h4.2L19 9.2a2.1 2.1 0 0 0 0-3l-1.2-1.2a2.1 2.1 0 0 0-3 0L4 15.8z"/><path d="M13.5 6.5l4 4"/>',
  'trash': '<path d="M4.5 7h15M10 11v6M14 11v6M6.5 7l.8 12a1.5 1.5 0 0 0 1.5 1.4h6.4a1.5 1.5 0 0 0 1.5-1.4l.8-12M9 7V4.5h6V7"/>',
  'left': '<path d="M14.5 5.5L8 12l6.5 6.5"/>',
  'right': '<path d="M9.5 5.5L16 12l-6.5 6.5"/>',
  'down': '<path d="M5.5 9.5L12 16l6.5-6.5"/>',
  'close': '<path d="M6.5 6.5l11 11M17.5 6.5l-11 11"/>',
  'more': '<rect x="4" y="4" width="6.5" height="6.5" rx="2"/><rect x="13.5" y="4" width="6.5" height="6.5" rx="2"/><rect x="4" y="13.5" width="6.5" height="6.5" rx="2"/><rect x="13.5" y="13.5" width="6.5" height="6.5" rx="2"/>',
  'meal': '<path d="M3.5 12.5h17c0 4-3.8 6.5-8.5 6.5s-8.5-2.5-8.5-6.5z"/><path d="M9 9.5h.01M12 8.5h.01M15 9.5h.01M7 21h10"/>',
  'water': '<path d="M12 3.5s6 6.4 6 10.8a6 6 0 0 1-12 0C6 9.9 12 3.5 12 3.5z"/><path d="M9.5 15a2.6 2.6 0 0 0 2.5 2.4"/>',
  'walk': '<path d="M4 20.5c3.6-.8 5-3.6 6-7.2 1-3.4 2.6-6.4 6.6-7"/><circle cx="18.5" cy="5.5" r="2"/><path d="M3 19l2.5 3"/>',
  'exercise': '<circle cx="12" cy="12" r="8"/><path d="M6.4 6.3c2.8 3 2.8 8.4 0 11.4M17.6 6.3c-2.8 3-2.8 8.4 0 11.4"/>',
  'grooming': '<path d="M4 9.5h16v3H4z"/><path d="M6 12.5V18M9 12.5V18M12 12.5V18M15 12.5V18M18 12.5V18M8 9.5V6.5a1.5 1.5 0 0 1 1.5-1.5h5A1.5 1.5 0 0 1 16 6.5v3"/>',
  'medication': '<path d="M4.8 19.2a4.4 4.4 0 0 1 0-6.2l8.2-8.2a4.4 4.4 0 0 1 6.2 6.2L11 19.2a4.4 4.4 0 0 1-6.2 0z"/><path d="M8.9 8.9l6.2 6.2"/>',
  'vaccine': '<path d="M17 3.5l3.5 3.5M18.7 5.3l-3.4 3.4M14 6l4 4M15.5 7.5l-8.6 8.6-2.4.6.6-2.4 8.6-8.6M8.5 11.5l1.5 1.5M11 9l1.5 1.5M4.3 19.7l2-2"/>',
  'vet': '<path d="M9.5 4h5v5.5H20v5h-5.5V20h-5v-5.5H4v-5h5.5z"/>',
  'training': '<circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="4.2"/><circle cx="12" cy="12" r=".6"/>',
  'play': '<path d="M7.2 9.6a2.4 2.4 0 1 1 2.4-2.4l5.2 5.2a2.4 2.4 0 1 1 1.8 4.2 2.4 2.4 0 1 1-4.2 1.8L7.2 13.2a2.4 2.4 0 1 1 0-3.6z" transform="rotate(-8 12 12)"/>',
  'health': '<path d="M12 20.5s-7.5-4.4-7.5-10.2A4.3 4.3 0 0 1 12 7.6a4.3 4.3 0 0 1 7.5 2.7c0 5.8-7.5 10.2-7.5 10.2z"/>',
  'heart': '<path d="M12 20.5s-7.5-4.4-7.5-10.2A4.3 4.3 0 0 1 12 7.6a4.3 4.3 0 0 1 7.5 2.7c0 5.8-7.5 10.2-7.5 10.2z"/>',
  'other': '<circle cx="6.5" cy="12" r="1.3"/><circle cx="12" cy="12" r="1.3"/><circle cx="17.5" cy="12" r="1.3"/>',
  'weight': '<rect x="4" y="4" width="16" height="16" rx="4.5"/><path d="M8.3 10a4.6 4.6 0 0 1 7.4 0M12 10.5l1.6-2"/>',
  'note': '<path d="M6 3.5h8.5l4 4V20a.5.5 0 0 1-.5.5H6a.5.5 0 0 1-.5-.5V4a.5.5 0 0 1 .5-.5z"/><path d="M14 3.5V8h4.5M9 12.5h6M9 16h4"/>',
  'mood': '<circle cx="12" cy="12" r="8.5"/><path d="M8.5 14.2c1.8 1.9 5.2 1.9 7 0M9 9.7h.01M15 9.7h.01"/>',
  'appetite': '<path d="M3.5 13h17c0 3.8-3.8 6.5-8.5 6.5S3.5 16.8 3.5 13z"/><path d="M9.5 4c-1 1.2 1 2.3 0 3.6M14.5 4c-1 1.2 1 2.3 0 3.6"/>',
  'camera': '<path d="M4 8.5h3l1.8-2.7h6.4L17 8.5h3v10.5H4z"/><circle cx="12" cy="13.5" r="3.3"/>',
  'download': '<path d="M12 4v11M7.5 10.5L12 15l4.5-4.5M5 20h14"/>',
  'upload': '<path d="M12 15V4M7.5 8.5L12 4l4.5 4.5M5 20h14"/>',
  'archive': '<rect x="3.5" y="4.5" width="17" height="4" rx="1"/><path d="M5 8.5v10a1.5 1.5 0 0 0 1.5 1.5h11a1.5 1.5 0 0 0 1.5-1.5v-10M10 12.5h4"/>',
  'restore': '<path d="M4.5 12a7.5 7.5 0 1 0 2.2-5.3M4.5 4.5v4h4"/>',
  'skip': '<path d="M6 5.5l9 6.5-9 6.5zM18 5.5v13"/>',
  'move': '<rect x="3.5" y="5" width="12" height="13" rx="2.5"/><path d="M3.5 9.5h12M7 3v3.5M12 3v3.5M14 14.5h7M18 11.5l3 3-3 3"/>',
  'copy': '<rect x="8.5" y="8.5" width="11.5" height="11.5" rx="2.5"/><path d="M15.5 8.5V6A2 2 0 0 0 13.5 4H6a2 2 0 0 0-2 2v7.5a2 2 0 0 0 2 2h2.5"/>',
  'sun': '<circle cx="12" cy="12" r="4"/><path d="M12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5.3 5.3l1.4 1.4M17.3 17.3l1.4 1.4M5.3 18.7l1.4-1.4M17.3 6.7l1.4-1.4"/>',
  'moon': '<path d="M19.5 14.6A8 8 0 0 1 9.4 4.5a8 8 0 1 0 10.1 10.1z"/>',
  'print': '<path d="M7 9V3.5h10V9M7 17H4.5v-7.5a.5.5 0 0 1 .5-.5h14a.5.5 0 0 1 .5.5V17H17"/><path d="M7 14h10v6.5H7z"/>',
  'star': '<path d="M12 3.8l2.4 5.1 5.6.6-4.2 3.8 1.2 5.5L12 16l-5 2.8 1.2-5.5L4 9.5l5.6-.6z"/>',
  'gift': '<rect x="4.5" y="10.5" width="15" height="10" rx="1.5"/><path d="M3.5 7.5h17v3h-17zM12 7.5v13M12 7.5S10 3.5 7.8 4.6C6 5.6 8.2 7.5 12 7.5zM12 7.5s2-4 4.2-2.9c1.8 1-.4 2.9-4.2 2.9z"/>',
  'clock': '<circle cx="12" cy="12" r="8.5"/><path d="M12 7.5V12l3 2"/>',
  'info': '<circle cx="12" cy="12" r="8.5"/><path d="M12 11v5.5M12 7.8h.01"/>',
  'warning': '<path d="M12 4l9 16H3z"/><path d="M12 10v4.5M12 17.3h.01"/>',
  'filter': '<path d="M4 5.5h16l-6.2 7.2v5.8l-3.6 1.8v-7.6z"/>',
  'user': '<circle cx="12" cy="8.5" r="4"/><path d="M4.5 20.5c1.2-3.8 4-5.8 7.5-5.8s6.3 2 7.5 5.8"/>',
  'drop': '<path d="M12 3.5s6 6.4 6 10.8a6 6 0 0 1-12 0C6 9.9 12 3.5 12 3.5z"/>',
  'sparkle': '<path d="M12 3.5c.6 4.4 2.5 6.4 7 7-4.5.6-6.4 2.6-7 7-.6-4.4-2.5-6.4-7-7 4.5-.6 6.4-2.6 7-7z"/>',
  'menu': '<path d="M4 7h16M4 12h16M4 17h10"/>',
  'database': '<ellipse cx="12" cy="6" rx="7.5" ry="2.8"/><path d="M4.5 6v12c0 1.5 3.4 2.8 7.5 2.8s7.5-1.3 7.5-2.8V6M4.5 12c0 1.5 3.4 2.8 7.5 2.8s7.5-1.3 7.5-2.8"/>',
  'services': '<path d="M3.5 9.5l1.6-4.6A1.5 1.5 0 0 1 6.5 4h11a1.5 1.5 0 0 1 1.4.9l1.6 4.6"/><path d="M3.5 9.5c0 1.5 1.2 2.6 2.8 2.6s2.8-1.1 2.8-2.6c0 1.5 1.2 2.6 2.9 2.6s2.9-1.1 2.9-2.6c0 1.5 1.2 2.6 2.8 2.6s2.8-1.1 2.8-2.6"/><path d="M5 12v7.5h14V12M10 19.5v-4.5h4v4.5"/>',
  'bookmark': '<path d="M6.5 4.5h11v15.5L12 16.3 6.5 20z"/>',
  'bookmarked': '<path d="M6.5 4.5h11v15.5L12 16.3 6.5 20z" fill="#000"/>',
  'share': '<path d="M12 15V3.5M8 7.5l4-4 4 4"/><path d="M8.5 10.5H6.5A1.5 1.5 0 0 0 5 12v7a1.5 1.5 0 0 0 1.5 1.5h11A1.5 1.5 0 0 0 19 19v-7a1.5 1.5 0 0 0-1.5-1.5h-2"/>',
  'phone': '<path d="M7.2 3.8l2.2 4.4-1.7 1.6a11 11 0 0 0 6.5 6.5l1.6-1.7 4.4 2.2-.9 3a2 2 0 0 1-2 1.4C10.4 20.6 3.4 13.6 2.8 6.7a2 2 0 0 1 1.4-2z"/>',
  'globe': '<circle cx="12" cy="12" r="8.5"/><path d="M3.5 12h17M12 3.5c2.4 2.6 3.5 5.4 3.5 8.5s-1.1 5.9-3.5 8.5c-2.4-2.6-3.5-5.4-3.5-8.5S9.6 6.1 12 3.5z"/>',
  'pin': '<path d="M12 21s-6.5-6.1-6.5-11.2a6.5 6.5 0 0 1 13 0C18.5 14.9 12 21 12 21z"/><circle cx="12" cy="9.8" r="2.4"/>',
  'tag': '<path d="M3.5 12.4V4.5a1 1 0 0 1 1-1h7.9l8.1 8.1a1.5 1.5 0 0 1 0 2.1l-6.8 6.8a1.5 1.5 0 0 1-2.1 0z"/><circle cx="8" cy="8" r="1.4"/>',
  'file': '<path d="M13.5 3.5H7A1.5 1.5 0 0 0 5.5 5v14A1.5 1.5 0 0 0 7 20.5h10a1.5 1.5 0 0 0 1.5-1.5V8.5z"/><path d="M13.5 3.5v5h5M9 13h6M9 16.5h4"/>',
  'clip': '<path d="M20 11.5l-7.8 7.8a5 5 0 0 1-7.1-7.1l8.5-8.5a3.3 3.3 0 0 1 4.7 4.7l-8.4 8.4a1.7 1.7 0 0 1-2.4-2.4l7.7-7.7"/>',
  'offline': '<path d="M3.5 3.5l17 17"/><path d="M8.7 6.2A6 6 0 0 1 17.5 10a4.5 4.5 0 0 1 2.3 7.6M16.5 19.5H7a4.5 4.5 0 0 1-1.5-8.7"/>',
  'bell-off': '<path d="M3.5 3.5l17 17"/><path d="M8.3 5.4A5.5 5.5 0 0 1 17.5 9.5c0 3.2.8 5.2 1.6 6.5M16 17.5H4.9c.9-1.3 1.6-3.3 1.6-7.5M10 20.5a2.2 2.2 0 0 0 4 0"/>',
  'history': '<path d="M4 12a8 8 0 1 0 2.4-5.7L4 8.7"/><path d="M4 4v4.7h4.7M12 8v4.5l3 2"/>',
  'link': '<path d="M10 14a4 4 0 0 0 5.7 0l3.1-3.1a4 4 0 0 0-5.7-5.7l-1.2 1.2"/><path d="M14 10a4 4 0 0 0-5.7 0l-3.1 3.1a4 4 0 0 0 5.7 5.7l1.2-1.2"/>',
  'list': '<path d="M9 6.5h11M9 12h11M9 17.5h11"/><circle cx="4.8" cy="6.5" r=".9"/><circle cx="4.8" cy="12" r=".9"/><circle cx="4.8" cy="17.5" r=".9"/>',
  'records': '<rect x="4.5" y="3.5" width="15" height="17" rx="2"/><path d="M9 3.5v2.5h6V3.5M8.5 11h7M8.5 14.5h7M8.5 18h4"/>',
};

String _svg(String name, double stroke) =>
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><g fill="none" stroke="#000" stroke-width="$stroke" '
    'stroke-linecap="round" stroke-linejoin="round">${_paths[name] ?? _paths['other']}</g></svg>';

/// A line icon in the current text colour, or [color].
class PawIcon extends StatelessWidget {
  const PawIcon(this.name, {super.key, this.size = 22, this.color, this.stroke = 1.75});
  final String name;
  final double size, stroke;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? DefaultTextStyle.of(context).style.color ?? context.pal.ink;
    return ExcludeSemantics(
      child: SvgPicture.string(_svg(name, stroke),
          width: size, height: size, colorFilter: ColorFilter.mode(tint, BlendMode.srcIn)),
    );
  }
}

// ---------- companion ----------

String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

final _furs = [
  (RegExp('black|ebony|charcoal', caseSensitive: false), 0xFF3B3633, 0xFF57504B),
  (RegExp('white|cream|ivory', caseSensitive: false), 0xFFF4ECE0, 0xFFE2D6C4),
  (RegExp('gr[ae]y|silver|blue', caseSensitive: false), 0xFFA9A8A3, 0xFF8F8E89),
  (RegExp('brown|chocolate|liver', caseSensitive: false), 0xFF8A5A3C, 0xFFA9714D),
  (RegExp('orange|ginger|red', caseSensitive: false), 0xFFE39A5B, 0xFFF0B47D),
  (RegExp('gold|yellow|tan|fawn|honey', caseSensitive: false), 0xFFE7B46F, 0xFFF3CD92),
];

(Color, Color) _fur(Json? pet) {
  for (final (pattern, main, light) in _furs) {
    if (pattern.hasMatch(str(pet?['color']))) return (Color(main), Color(light));
  }
  return switch (pet?['species']) {
    'Cat' => (const Color(0xFFC99A6E), const Color(0xFFE2BB93)),
    'Rabbit' => (const Color(0xFFC8B8A6), const Color(0xFFE3D6C8)),
    'Bird' => (const Color(0xFF8FC7B0), const Color(0xFFC2E3D3)),
    _ => (const Color(0xFFE2AD6F), const Color(0xFFF2C993)),
  };
}

class _Layers {
  const _Layers(this.tail, this.body, this.head, this.eyes, this.tailOrigin, this.headOrigin, this.eyesOrigin, {this.tailAnimates = false});
  final String tail, body, head, eyes;
  final Offset tailOrigin, headOrigin, eyesOrigin;
  final bool tailAnimates;
}

_Layers _layers(String species, String mood, Color fur, Color light, Palette p) {
  final f = _hex(fur), l = _hex(light);
  final ear = _hex(Color.lerp(fur, const Color(0xFF3A2A1E), .3)!);
  const line = 'fill="none" stroke="#2a221d" stroke-width="1.7" stroke-linecap="round"';
  String eyes(double left, double right, double y) => mood == 'sleep'
      ? '<path $line d="M${left - 3.5} ${y}q3.5 3 7 0M${right - 3.5} ${y}q3.5 3 7 0"/>'
      : '<g fill="#1f1a16"><ellipse cx="$left" cy="$y" rx="2.6" ry="3.2"/><ellipse cx="$right" cy="$y" rx="2.6" ry="3.2"/></g>'
          '<g fill="#fff"><circle cx="${left + .9}" cy="${y - 1.2}" r=".9"/><circle cx="${right + .9}" cy="${y - 1.2}" r=".9"/></g>';
  final collar = _hex(p.forest);
  switch (species) {
    case 'Dog':
      return _Layers(
        '<path fill="none" stroke="$f" stroke-width="7" stroke-linecap="round" d="M86 84c10-2 16-10 17-20"/>',
        '<path fill="$f" d="M34 104c-4-22 6-38 26-38s30 16 26 38z"/><path fill="$l" d="M48 104c-1-12 4-20 12-20s13 8 12 20z"/>',
        '<path fill="$ear" d="M37 36c-9 2-13 16-9 28 4 3 9 0 11-5z"/><path fill="$ear" d="M83 36c9 2 13 16 9 28-4 3-9 0-11-5z"/>'
            '<ellipse fill="$f" cx="60" cy="48" rx="24" ry="22"/><ellipse fill="$l" cx="60" cy="58" rx="13" ry="10"/>'
            '<ellipse fill="#2a221d" cx="60" cy="54.5" rx="4" ry="3"/><path $line d="M60 57.5v3m-4 1.5c2 2 6 2 8 0"/>'
            '<path fill="none" stroke="$collar" stroke-width="4" stroke-linecap="round" d="M42 67c11 6 25 6 36 0"/><circle fill="#efbf4a" cx="60" cy="72" r="2.6"/>',
        eyes(51, 69, 46),
        const Offset(86, 84), const Offset(60, 70), const Offset(60, 46),
        tailAnimates: true,
      );
    case 'Cat':
      return _Layers(
        '<path fill="none" stroke="$f" stroke-width="7" stroke-linecap="round" d="M84 100c14 0 20-12 14-26-3-7 0-12 4-14"/>',
        '<path fill="$f" d="M36 104c-3-22 6-36 24-36s27 14 24 36z"/><path fill="$l" d="M49 104c0-11 4-18 11-18s11 7 11 18z"/>',
        '<path fill="$f" d="M38 40l-2-20 16 10zM82 40l2-20-16 10z"/><path fill="#f3b8a8" d="M40 34l-1-9 7 5zM80 34l1-9-7 5z"/>'
            '<ellipse fill="$f" cx="60" cy="48" rx="24" ry="20"/>'
            '<path fill="#2a221d" d="M57.5 53h5l-2.5 3z"/><path $line d="M60 56v2m-3.5 1c1.5 1.4 5.5 1.4 7 0"/>'
            '<path fill="none" stroke="#2a221d" stroke-width="1.1" stroke-linecap="round" stroke-opacity=".55" d="M44 54l-10-2M44 57l-10 1M76 54l10-2M76 57l10 1"/>',
        eyes(51, 69, 46),
        const Offset(84, 100), const Offset(60, 64), const Offset(60, 46),
        tailAnimates: true,
      );
    case 'Rabbit':
      return _Layers(
        '<circle fill="$l" cx="86" cy="96" r="6"/>',
        '<path fill="$f" d="M36 104c-3-22 6-36 24-36s27 14 24 36z"/>',
        '<path fill="$f" d="M48 34c-6-14-6-26 0-28 6 0 8 14 6 28zM72 34c6-14 6-26 0-28-6 0-8 14-6 28z"/>'
            '<path fill="#f3b8a8" d="M50 30c-3-9-3-17 0-19 3 1 4 10 3 19zM70 30c3-9 3-17 0-19-3 1-4 10-3 19z"/>'
            '<ellipse fill="$f" cx="60" cy="50" rx="22" ry="19"/>'
            '<ellipse fill="#2a221d" cx="60" cy="55" rx="2.6" ry="2"/><path $line d="M60 57v2m-3 .5c1.3 1.3 4.7 1.3 6 0"/>',
        eyes(51, 69, 48),
        const Offset(86, 96), const Offset(60, 64), const Offset(60, 48),
      );
    case 'Bird':
      return _Layers(
        '<path fill="$f" d="M80 88l18 8-16 4z"/>',
        '<ellipse fill="$f" cx="60" cy="80" rx="26" ry="24"/><path fill="$l" d="M44 76c6-6 18-4 22 6-6 8-18 8-22-6z"/>'
            '<path fill="none" stroke="#c98a3a" stroke-width="3" stroke-linecap="round" d="M52 103v5M68 103v5"/>',
        '<circle fill="$f" cx="60" cy="46" r="20"/><path fill="$f" d="M58 27c-2-6 2-10 6-8-2 3-1 5-2 8z"/>'
            '<path fill="#f0a13c" d="M55 51h10l-5 7z"/>',
        eyes(52, 68, 44),
        const Offset(80, 100), const Offset(60, 62), const Offset(60, 44),
      );
    default:
      return _Layers(
        '',
        '<path fill="$f" d="M30 100c0-28 12-46 30-46s30 18 30 46z"/>',
        '<circle fill="$f" cx="42" cy="58" r="7"/><circle fill="$f" cx="78" cy="58" r="7"/>'
            '<ellipse fill="#2a221d" cx="60" cy="81" rx="3" ry="2.2"/><path $line d="M56 85c2 2 6 2 8 0"/>',
        eyes(51, 69, 74),
        const Offset(60, 100), const Offset(60, 90), const Offset(60, 74),
      );
  }
}

String _wrap(String body) => '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 120">$body</svg>';

/// A soft background for the active pet: the page's mint, warmed by the pet's own fur colour.
Color petTint(Palette p, Json? pet) => Color.lerp(p.mint, _fur(pet).$1, p.dark ? .14 : .2)!;

/// The companion illustration. mood: idle, happy, sleep or curious. [celebrate] plays a short hop,
/// and so does every change of [poke] (a pat).
class Companion extends StatefulWidget {
  const Companion({super.key, this.pet, this.mood = 'idle', this.label, this.size = 120, this.celebrate = false, this.poke = 0});
  final Json? pet;
  final String mood;
  final String? label;
  final double size;
  final bool celebrate;
  final int poke;

  @override
  State<Companion> createState() => _CompanionState();
}

class _CompanionState extends State<Companion> with SingleTickerProviderStateMixin {
  Ticker? _ticker;
  Duration _elapsed = Duration.zero;
  Duration? _hopFrom;

  bool get _still => AppScope.maybeReduced(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_still) {
      _ticker?.dispose();
      _ticker = null;
    } else if (_ticker == null) {
      _ticker = createTicker((elapsed) => setState(() => _elapsed = elapsed))..start();
      if (widget.mood == 'happy') _hopFrom = Duration.zero;
    }
  }

  @override
  void didUpdateWidget(Companion old) {
    super.didUpdateWidget(old);
    if (widget.celebrate && !old.celebrate || widget.mood == 'happy' && old.mood != 'happy' || widget.poke != old.poke) _hopFrom = _elapsed;
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final species = const ['Dog', 'Cat', 'Rabbit', 'Bird'].contains(widget.pet?['species']) ? widget.pet!['species'] as String : 'Other';
    final (fur, light) = _fur(widget.pet);
    final layers = _layers(species, widget.mood, fur, light, p);
    final s = widget.size / 120;
    final t = _elapsed.inMicroseconds / 1e6;
    final moving = _ticker != null;

    double tail = 0, head = 0, blink = 1, hop = 0, breathe = 1;
    if (moving) {
      final hopT = _hopFrom == null ? null : t - _hopFrom!.inMicroseconds / 1e6;
      final hopping = hopT != null && hopT < 1.8;
      if (layers.tailAnimates) {
        tail = hopping
            ? (-14 + 30 * ((math.sin(hopT * math.pi / .18) + 1) / 2)) * math.pi / 180
            : (1 - 5 * math.cos(t * 2 * math.pi / (species == 'Dog' ? 3.2 : 4.5))) * math.pi / 180;
      }
      if (hopT != null && hopT < 1.4) {
        final phase = (hopT % .7) / .7;
        hop = -8 * (phase < .4 ? Curves.easeOut.transform(phase / .4) : 1 - Curves.easeIn.transform((phase - .4) / .6));
      }
      if (widget.mood != 'sleep') {
        final phase = (t % 6) / 6;
        blink = phase > .94 && phase < 1 ? 1 - .9 * math.sin((phase - .94) / .06 * math.pi) : 1;
      }
      if (widget.mood == 'curious') {
        final phase = (t % 5) / 5;
        head = phase > .7 ? -7 * math.sin((phase - .7) / .3 * math.pi) * math.pi / 180 : 0;
      }
      if (widget.mood == 'sleep') breathe = 1 + .0125 * (1 - math.cos(t * 2 * math.pi / 4));
    }

    Widget svg(String body) => SvgPicture.string(_wrap(body), width: widget.size, height: widget.size);
    Widget rotate(double angle, Offset origin, Widget child) =>
        angle == 0 ? child : Transform.rotate(angle: angle, origin: Offset((origin.dx - 60) * s, (origin.dy - 60) * s), child: child);

    final shadow = '<ellipse fill="${_hex(p.ink)}" fill-opacity=".08" cx="60" cy="108" rx="34" ry="5"/>';
    Widget figure = Stack(children: [
      svg(shadow),
      if (layers.tail.isNotEmpty) rotate(tail, layers.tailOrigin, svg(layers.tail)),
      svg(layers.body),
      rotate(head, layers.headOrigin, Stack(children: [
        svg(layers.head),
        Transform(
          transform: Matrix4.diagonal3Values(1, blink, 1),
          origin: Offset(layers.eyesOrigin.dx * s, layers.eyesOrigin.dy * s),
          child: svg(layers.eyes),
        ),
      ])),
      if (widget.mood == 'sleep') ..._zzz(t, s, moving, p.ink2),
    ]);
    if (hop != 0) figure = Transform.translate(offset: Offset(0, hop * s), child: figure);
    if (breathe != 1) figure = Transform.scale(scale: breathe, alignment: Alignment.bottomCenter, child: figure);
    final sized = SizedBox.square(dimension: widget.size, child: figure);
    return widget.label == null ? ExcludeSemantics(child: sized) : Semantics(label: widget.label, image: true, child: ExcludeSemantics(child: sized));
  }

  List<Widget> _zzz(double t, double s, bool moving, Color color) => [
        for (final (x, y, delay) in [(88.0, 30.0, 0.0), (97.0, 20.0, 1.2)])
          Builder(builder: (_) {
            final phase = moving ? ((t - delay) % 3) / 3 : .3;
            final opacity = !moving ? 1.0 : phase < .3 ? phase / .3 : 1 - (phase - .3) / .7;
            return Positioned(
              left: (x + 4 * phase) * s,
              top: (y - 15 - (moving ? 14 * phase - 4 : 0)) * s,
              child: Opacity(opacity: opacity.clamp(0, 1), child: Text('z', style: serifStyle(15 * s, color: color))),
            );
          }),
      ];
}

/// A pet's picture: the stored photo over the illustration, which stays visible until the photo loads.
class PetPortrait extends StatelessWidget {
  const PetPortrait({super.key, required this.pet, this.mood = 'idle', this.background, this.celebrate = false, this.poke = 0, this.illustrationInset = const EdgeInsets.fromLTRB(.06, .08, .06, 0)});
  final Json? pet;
  final String mood;
  final Color? background;
  final bool celebrate;
  final int poke;

  /// Fractions of the frame around the illustration.
  final EdgeInsets illustrationInset;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final photoId = pet?['photoId'] as String?;
    return ColoredBox(
      color: background ?? p.sand,
      child: LayoutBuilder(builder: (context, box) {
        if (pet?['sample'] == true && photoId == null) {
          return Image.asset('assets/images/pawpal-02-af212c98f7c50308.png', fit: BoxFit.cover, width: box.maxWidth, height: box.maxHeight, excludeFromSemantics: true);
        }
        final i = illustrationInset;
        final w = box.maxWidth * (1 - i.left - i.right), h = box.maxHeight * (1 - i.top - i.bottom);
        return Stack(fit: StackFit.expand, children: [
          Positioned(
            left: box.maxWidth * i.left,
            top: box.maxHeight * i.top,
            width: w,
            height: h,
            child: FittedBox(child: Companion(pet: pet, mood: mood, celebrate: celebrate, poke: poke)),
          ),
          if (photoId != null) StoredPhoto(id: photoId),
        ]);
      }),
    );
  }
}

/// A photo from IndexedDB that fades in. Shows nothing when it is missing.
class StoredPhoto extends StatelessWidget {
  const StoredPhoto({super.key, required this.id, this.semanticLabel});
  final String id;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => FutureBuilder<Photo?>(
        future: AppScope.read(context).photo(id),
        builder: (context, snapshot) {
          final photo = snapshot.data;
          return AnimatedOpacity(
            opacity: photo == null && snapshot.connectionState == ConnectionState.done ? 0 : 1,
            duration: Motion.content,
            child: photo == null
                ? (snapshot.connectionState == ConnectionState.done ? const SizedBox.expand() : const Shimmer())
                : Image.memory(photo.bytes, fit: BoxFit.cover, gaplessPlayback: true, semanticLabel: semanticLabel, excludeFromSemantics: semanticLabel == null),
          );
        },
      );
}

/// Round avatar of a pet.
class Avatar extends StatelessWidget {
  const Avatar(this.pet, {super.key, this.size = 40});
  final Json? pet;
  final double size;

  @override
  Widget build(BuildContext context) => ClipOval(
        child: SizedBox.square(
          dimension: size,
          child: PetPortrait(pet: pet, illustrationInset: const EdgeInsets.fromLTRB(.04, .12, .04, -.06)),
        ),
      );
}

// ---------- the PawPath leash ----------

/// Splits [path] into dashes. Round caps on very short dashes draw dots.
Path dashed(Path path, double dash, double gap) {
  final out = Path();
  for (final metric in path.computeMetrics()) {
    for (var d = 0.0; d < metric.length; d += dash + gap) {
      out.addPath(metric.extractPath(d, math.min(d + dash, metric.length)), Offset.zero);
    }
  }
  return out;
}

/// Draws [fraction] of [path], for the drawing-in animation.
Path partial(Path path, double fraction) {
  if (fraction >= 1) return path;
  final out = Path();
  for (final metric in path.computeMetrics()) {
    out.addPath(metric.extractPath(0, metric.length * fraction), Offset.zero);
  }
  return out;
}

Paint strokePaint(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round;

/// A short wavy leash between evenly spaced nodes, used for onboarding and the week strip.
class PawPathLine extends StatelessWidget {
  const PawPathLine({super.key, required this.count, required this.reached, this.height = 28, this.nodes = true, this.label, this.nodeRadius = 5});
  final int count, reached;
  final double height, nodeRadius;
  final bool nodes;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final line = SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _LinePainter(count, reached, nodes, nodeRadius, p)),
    );
    return label == null ? ExcludeSemantics(child: line) : Semantics(label: label, image: true, child: ExcludeSemantics(child: line));
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.count, this.reached, this.nodes, this.radius, this.p);
  final int count, reached;
  final bool nodes;
  final double radius;
  final Palette p;

  @override
  void paint(Canvas canvas, Size size) {
    final step = count > 1 ? (size.width - 24) / (count - 1) : 0.0;
    final points = [for (var i = 0; i < count; i++) Offset(12 + i * step, size.height / 2 + (i.isOdd ? -4 : 4))];
    for (var i = 1; i < count; i++) {
      final a = points[i - 1], b = points[i];
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..cubicTo(a.dx + step * .45, a.dy, b.dx - step * .45, b.dy, b.dx, b.dy);
      if (i - 1 < reached - 1) {
        canvas.drawPath(path, strokePaint(p.leash, 2.5));
      } else {
        canvas.drawPath(dashed(path, .01, 7.5), strokePaint(p.leashAhead, 2.5));
      }
    }
    if (!nodes) return;
    for (var i = 0; i < count; i++) {
      final done = i < reached;
      canvas.drawCircle(points[i], radius, Paint()..color = done ? p.leash : p.ground);
      canvas.drawCircle(points[i], radius, strokePaint(done ? p.leash : p.leashAhead, 2.5));
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.count != count || old.reached != reached || old.p != p;
}

/// The dotted leash behind the Today hero.
class HeroLeash extends CustomPainter {
  HeroLeash(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 400, sy = size.height / 300;
    final path = Path()
      ..moveTo(-10 * sx, 250 * sy)
      ..cubicTo(80 * sx, 260 * sy, 120 * sx, 170 * sy, 190 * sx, 180 * sy)
      ..cubicTo(260 * sx, 190 * sy, 300 * sx, 270 * sy, 420 * sx, 200 * sy);
    canvas.drawPath(dashed(path, 2, 9), strokePaint(color, 3));
  }

  @override
  bool shouldRepaint(HeroLeash old) => old.color != color;
}

/// Decodes image bytes for a crop preview.
Future<ui.Image> decodeImage(List<int> bytes) async {
  final codec = await ui.instantiateImageCodec(Uint8List.fromList(bytes));
  return (await codec.getNextFrame()).image;
}
