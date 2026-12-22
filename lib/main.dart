import 'dart:async';

import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
    ),
  );

  // Loads shaders; on Android warm-up is deferred so the first frame stays fast.
  await LiquidGlassWidgets.initialize();

  final prefs = await SharedPreferences.getInstance();
  final state = AppState(prefs: prefs);
  await state.bootstrap();

  runApp(PrismApp(state: state));

  // Pull the latest daily edition in the background right after the first
  // frame; offline launches keep showing the bundled/cached edition.
  unawaited(state.refresh());
}