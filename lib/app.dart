import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/home_shell.dart';
import 'state/app_state.dart';
import 'theme/prism_theme.dart';

class PrismApp extends StatelessWidget {
  const PrismApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return LiquidGlassWidgets.wrap(
      // iOS 27 optics are the closest match to a deep, refractive liquid-glass
      // look and are explicitly NOT the adaptive_liquid_glass package that
      // falls back to flat Material 3 on Android.
      theme: const GlassThemeData.ios27(),
      brightnessResolver: Theme.maybeBrightnessOf,
      adaptiveQuality: true,
      adaptiveConfig: GlassAdaptiveScopeConfig(
        // Android enters at maxQuality = premium. If sustained frame times go
        // over budget, the engine steps standard -> minimal, but never below
        // minimal (BackdropFilter blur + rim highlight), so cards never become
        // flat Material surfaces.
        minQuality: GlassQuality.minimal,
        maxQuality: GlassQuality.premium,
        targetFrameMs: 16,
        adaptToDisplayRefreshRate: false,
        // Once the engine drops a tier it stays there for this session, so a
        // busy moment cannot cause repeated up/down switches while scrolling.
        allowStepUp: false,
        warmupPremiumThresholdMs: 18,
        warmupStandardThresholdMs: 26,
        minimalOpacity: 0.68,
        onQualityChanged: (from, to) => state.setGlassQualityLabel(to.name),
      ),
      child: AppScope(
        state: state,
        child: AnimatedBuilder(
          animation: state,
          builder: (context, _) {
            return MaterialApp(
              title: 'Prism · AI 信号',
              debugShowCheckedModeBanner: false,
              theme: buildPrismTheme(dark: false),
              darkTheme: buildPrismTheme(dark: true),
              themeMode: state.themeMode,
              scrollBehavior: const PrismScrollBehavior(),
              builder: (context, child) {
                return Material(
                  type: MaterialType.transparency,
                  child: child ?? const SizedBox.shrink(),
                );
              },
              home: const HomeShell(),
            );
          },
        ),
      ),
    );
  }
}

class PrismScrollBehavior extends MaterialScrollBehavior {
  const PrismScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => const BouncingScrollPhysics();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}