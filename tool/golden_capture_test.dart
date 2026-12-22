import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_ai_news/app.dart';
import 'package:prism_ai_news/models/news_article.dart';
import 'package:prism_ai_news/state/app_state.dart';
import 'package:prism_ai_news/widgets/news_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)));
  await loader.load();
}

NewsIssue _loadIssue() {
  final raw = File('assets/data/news.json').readAsStringSync();
  return NewsIssue.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
}

Future<AppState> _pump(WidgetTester tester, {bool dark = true}) async {
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({'prism.darkMode.v1': dark});
  final prefs = await SharedPreferences.getInstance();
  final state = AppState(prefs: prefs, initialIssue: _loadIssue());
  await tester.pumpWidget(PrismApp(state: state));
  await tester.pump(const Duration(milliseconds: 700));
  await tester.pump(const Duration(milliseconds: 500));
  return state;
}

Future<void> _shot(WidgetTester tester, String name) async {
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('../docs/screenshots/$name'),
  );
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    debugDisableShadows = false;
    await _loadFont('Manrope', 'assets/fonts/Manrope-Variable.ttf');
    await _loadFont('Noto Sans CJK SC', '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc');
    await _loadFont('MaterialIcons', '/home/user/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    await LiquidGlassWidgets.initialize();
  });

  setUp(() {
    final view = binding.platformDispatcher.views.first;
    view.physicalSize = const Size(1179, 2619);
    view.devicePixelRatio = 3.0;
    view.padding = const FakeViewPadding(top: 96, bottom: 48);
    view.viewPadding = const FakeViewPadding(top: 96, bottom: 48);
  });

  tearDown(() {
    final view = binding.platformDispatcher.views.first;
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
    view.resetPadding();
    view.resetViewPadding();
  });

  testWidgets('capture prism screens', (tester) async {
    final state = await _pump(tester);
    await _shot(tester, 'home_dark.png');

    // Scroll to show the compact glass masthead + story cards.
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -520));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 700));
    await _shot(tester, 'feed_dark.png');

    // Back to top, light theme.
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, 900));
    await tester.pump(const Duration(milliseconds: 500));
    state.toggleTheme();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await _shot(tester, 'home_light.png');

    // Sources tab in dark theme.
    state.toggleTheme();
    state.setTab(AppTab.sources);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await _shot(tester, 'sources_dark.png');

    // Detail page.
    state.setTab(AppTab.today);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byType(HeroStoryCard));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 500));
    await _shot(tester, 'detail_dark.png');
    debugDisableShadows = true;
  });
}
