// Design tokens from the web app (styles.css): colours, type, radii and motion.
import 'package:material_ui/material_ui.dart';

@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.dark,
    required this.ground,
    required this.paper,
    required this.sand,
    required this.ink,
    required this.ink2,
    required this.line,
    required this.lineStrong,
    required this.pine,
    required this.forest,
    required this.onPine,
    required this.mint,
    required this.peach,
    required this.apricot,
    required this.lilac,
    required this.butter,
    required this.mintInk,
    required this.peachInk,
    required this.lilacInk,
    required this.butterInk,
    required this.overdue,
    required this.error,
    required this.errorBg,
    required this.leash,
    required this.leashAhead,
  });

  final bool dark;
  final Color ground, paper, sand, ink, ink2, line, lineStrong, pine, forest, onPine;
  final Color mint, peach, apricot, lilac, butter, mintInk, peachInk, lilacInk, butterInk;
  final Color overdue, error, errorBg, leash, leashAhead;

  static const light = Palette(
    dark: false,
    ground: Color(0xFFFAF9F3),
    paper: Color(0xFFFFFFFF),
    sand: Color(0xFFF0F1E9),
    ink: Color(0xFF122F26),
    ink2: Color(0xFF52665D),
    line: Color(0xFFE6EAE2),
    lineStrong: Color(0xFFA8B9AE),
    pine: Color(0xFF113F31),
    forest: Color(0xFF245844),
    onPine: Color(0xFFFFFFFF),
    mint: Color(0xFFDFF1DA),
    peach: Color(0xFFFFD8BD),
    apricot: Color(0xFFFFC79F),
    lilac: Color(0xFFEDE4FF),
    butter: Color(0xFFFFE18C),
    mintInk: Color(0xFF113F31),
    peachInk: Color(0xFF6B3110),
    lilacInk: Color(0xFF332A5C),
    butterInk: Color(0xFF4F3D00),
    overdue: Color(0xFF9A4612),
    error: Color(0xFFA12D31),
    errorBg: Color(0xFFFFEDEB),
    leash: Color(0xFF245844),
    leashAhead: Color(0xFFCDC4B2),
  );

  static const darkPalette = Palette(
    dark: true,
    ground: Color(0xFF1A1C19),
    paper: Color(0xFF23261F),
    sand: Color(0xFF2A2D26),
    ink: Color(0xFFF2EDE3),
    ink2: Color(0xFFB4B8AD),
    line: Color(0xFF373A33),
    lineStrong: Color(0xFF50544B),
    pine: Color(0xFFA4DCC1),
    forest: Color(0xFF86C9AA),
    onPine: Color(0xFF0F241D),
    mint: Color(0xFF213A30),
    peach: Color(0xFF43301F),
    apricot: Color(0xFF57391F),
    lilac: Color(0xFF302B44),
    butter: Color(0xFF3A3520),
    mintInk: Color(0xFFCDEEDD),
    peachInk: Color(0xFFFFD2B3),
    lilacInk: Color(0xFFDDD4FF),
    butterInk: Color(0xFFF5E6A6),
    overdue: Color(0xFFFFB37F),
    error: Color(0xFFFF9D95),
    errorBg: Color(0xFF3E2220),
    leash: Color(0xFF8FD1B3),
    leashAhead: Color(0xFF4B4F46),
  );

  /// Background and foreground for a named tone (mint, peach, lilac, butter, paper).
  (Color, Color) tone(String name) => switch (name) {
        'mint' => (mint, mintInk),
        'peach' => (peach, peachInk),
        'lilac' => (lilac, lilacInk),
        'butter' => (butter, butterInk),
        _ => (sand, ink2),
      };

  @override
  Palette copyWith() => this;

  // Every colour blends, so switching light and dark fades instead of jumping.
  @override
  Palette lerp(Palette? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return Palette(
      dark: t < .5 ? dark : other.dark,
      ground: c(ground, other.ground),
      paper: c(paper, other.paper),
      sand: c(sand, other.sand),
      ink: c(ink, other.ink),
      ink2: c(ink2, other.ink2),
      line: c(line, other.line),
      lineStrong: c(lineStrong, other.lineStrong),
      pine: c(pine, other.pine),
      forest: c(forest, other.forest),
      onPine: c(onPine, other.onPine),
      mint: c(mint, other.mint),
      peach: c(peach, other.peach),
      apricot: c(apricot, other.apricot),
      lilac: c(lilac, other.lilac),
      butter: c(butter, other.butter),
      mintInk: c(mintInk, other.mintInk),
      peachInk: c(peachInk, other.peachInk),
      lilacInk: c(lilacInk, other.lilacInk),
      butterInk: c(butterInk, other.butterInk),
      overdue: c(overdue, other.overdue),
      error: c(error, other.error),
      errorBg: c(errorBg, other.errorBg),
      leash: c(leash, other.leash),
      leashAhead: c(leashAhead, other.leashAhead),
    );
  }
}

/// Section accent colours, by page.
String accentFor(String page) => switch (page) {
      'calendar' => 'peach',
      'wellness' || 'summary' || 'insights' || 'records' || 'weight' => 'lilac',
      'pets' || 'pet' || 'memories' || 'moments' || 'moment' || 'expenses' => 'butter',
      'services' || 'provider' || 'bookings' => 'peach',
      _ => 'mint',
    };

class Motion {
  static const micro = Duration(milliseconds: 120);
  static const press = Duration(milliseconds: 160);
  static const content = Duration(milliseconds: 240);
  static const sheet = Duration(milliseconds: 300);
  static const page = Duration(milliseconds: 340);
  static const progress = Duration(milliseconds: 600);
  static const celebrate = Duration(milliseconds: 900);
  static const easeOut = Cubic(.2, 0, 0, 1);
  static const easeIn = Cubic(.3, 0, 1, 1);
  static const spring = Cubic(.34, 1.56, .64, 1);
}
// Motion that answers a touch uses material_ui's Material 3 Expressive springs (Springs.expressive*),
// which keep the finger's speed and settle with a small overshoot.

const serif = 'Fraunces';
const sans = 'DMSans';

// Variable fonts: the weight axis is set explicitly so the renderer does not synthesise bold.
TextStyle serifStyle(double size, {Color? color, double height = 1.15, double spacing = -.015}) => TextStyle(
      fontFamily: serif,
      fontSize: size,
      height: height,
      fontWeight: FontWeight.w600,
      fontVariations: const [FontVariation('wght', 600)],
      letterSpacing: size * spacing,
      color: color,
    );

TextStyle sansStyle(double size, {FontWeight weight = FontWeight.w400, Color? color, double height = 1.45}) => TextStyle(
      fontFamily: sans,
      fontSize: size,
      height: height,
      fontWeight: weight,
      fontVariations: [FontVariation('wght', weight.value.toDouble())],
      color: color,
    );

TextStyle designTitleStyle(double size, {required Color color}) =>
    sansStyle(size, weight: FontWeight.w700, color: color, height: 1.1)
        .copyWith(letterSpacing: -size * .045);

ThemeData buildTheme(Palette p) {
  final scheme = ColorScheme(
    brightness: p.dark ? Brightness.dark : Brightness.light,
    primary: p.pine,
    onPrimary: p.onPine,
    secondary: p.forest,
    onSecondary: p.onPine,
    error: p.error,
    onError: p.errorBg,
    surface: p.ground,
    onSurface: p.ink,
    surfaceContainerHighest: p.sand,
    outline: p.lineStrong,
    outlineVariant: p.line,
  );
  final body = sansStyle(16, color: p.ink);
  final border = OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: p.lineStrong));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: sans,
    scaffoldBackgroundColor: p.ground,
    canvasColor: p.ground,
    splashFactory: NoSplash.splashFactory,
    extensions: [p],
    textTheme: TextTheme(
      bodyLarge: body,
      bodyMedium: body,
      bodySmall: sansStyle(14, color: p.ink2),
      labelLarge: sansStyle(15, weight: FontWeight.w600, color: p.ink),
      titleMedium: sansStyle(16, weight: FontWeight.w600, color: p.ink),
    ),
    focusColor: p.forest.withValues(alpha: .18),
    hoverColor: Colors.transparent,
    textSelectionTheme: TextSelectionThemeData(cursorColor: p.forest, selectionColor: p.forest.withValues(alpha: .25)),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: p.paper,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(borderSide: BorderSide(color: p.forest, width: 2.5)),
      errorBorder: border.copyWith(borderSide: BorderSide(color: p.error)),
      hintStyle: sansStyle(15, color: p.ink2),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.forest : p.paper),
      checkColor: WidgetStatePropertyAll(p.onPine),
      side: BorderSide(color: p.lineStrong, width: 2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    ),
    radioTheme: RadioThemeData(fillColor: WidgetStatePropertyAll(p.forest)),
    sliderTheme: SliderThemeData(activeTrackColor: p.forest, thumbColor: p.forest, inactiveTrackColor: p.line, overlayShape: SliderComponentShape.noOverlay),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.forest : p.lineStrong),
      thumbColor: WidgetStatePropertyAll(p.paper),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    dividerTheme: DividerThemeData(color: p.line, thickness: 1, space: 1),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: p.ink, borderRadius: BorderRadius.circular(10)),
      textStyle: sansStyle(13, weight: FontWeight.w600, color: p.ground),
    ),
    popupMenuTheme: PopupMenuThemeData(color: p.paper, textStyle: body),
    dropdownMenuTheme: DropdownMenuThemeData(textStyle: body),
  );
}

extension PaletteOf on BuildContext {
  Palette get pal => Theme.of(this).extension<Palette>()!;
}
