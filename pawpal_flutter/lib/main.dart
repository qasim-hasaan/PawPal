import 'package:material_ui/material_ui.dart';

import 'browser/browser.dart';
import 'shell.dart';
import 'state.dart';
import 'theme.dart';

void main() {
  final state = AppState(Browser());
  runApp(PawPalApp(state: state));
}

class PawPalApp extends StatefulWidget {
  const PawPalApp({super.key, required this.state});
  final AppState state;
  @override
  State<PawPalApp> createState() => _PawPalAppState();
}

class _PawPalAppState extends State<PawPalApp> {
  late final router = buildRouter(widget.state);

  @override
  void dispose() {
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppScope(
        state: widget.state,
        child: ListenableBuilder(
          listenable: widget.state,
          builder: (context, _) {
            final dark = widget.state.dark;
            widget.state.browser.setThemeColor(dark ? '#1b1d1a' : '#fffaf2');
            return MaterialApp.router(
              title: 'PawPal',
              debugShowCheckedModeBanner: false,
              theme: buildTheme(Palette.light),
              darkTheme: buildTheme(Palette.darkPalette),
              themeMode: dark ? ThemeMode.dark : ThemeMode.light,
              themeAnimationDuration: widget.state.reducedMotion ? Duration.zero : const Duration(milliseconds: 200),
              routerConfig: router,
              builder: (context, child) => ToastLayer(child: child ?? const SizedBox.shrink()),
            );
          },
        ),
      );
}
