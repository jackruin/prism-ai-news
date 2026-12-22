import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_ai_news/app.dart';
import 'package:prism_ai_news/models/news_article.dart';
import 'package:prism_ai_news/screens/article_detail_page.dart';
import 'package:prism_ai_news/screens/saved_page.dart';
import 'package:prism_ai_news/state/app_state.dart';
import 'package:prism_ai_news/widgets/news_card.dart';
import 'package:prism_ai_news/widgets/prism_chrome.dart';
import 'package:shared_preferences/shared_preferences.dart';

NewsIssue _loadIssue() {
  final raw = File('assets/data/news.json').readAsStringSync();
  return NewsIssue.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
}

Future<AppState> _pumpApp(WidgetTester tester, {bool dark = true}) async {
  SharedPreferences.setMockInitialValues({'prism.darkMode.v1': dark});
  final prefs = await SharedPreferences.getInstance();
  final state = AppState(prefs: prefs, initialIssue: _loadIssue());
  await tester.pumpWidget(PrismApp(state: state));
  await tester.pump(const Duration(milliseconds: 700));
  await tester.pump(const Duration(milliseconds: 350));
  return state;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await LiquidGlassWidgets.initialize();
  });

  setUp(() {
    // A typical modern Android phone: 393 x 873 logical pixels.
    final binding = TestWidgetsFlutterBinding.instance;
    binding.platformDispatcher.views.first.physicalSize = const Size(1179, 2619);
    binding.platformDispatcher.views.first.devicePixelRatio = 3.0;
  });

  tearDown(() {
    final binding = TestWidgetsFlutterBinding.instance;
    binding.platformDispatcher.views.first.resetPhysicalSize();
    binding.platformDispatcher.views.first.resetDevicePixelRatio();
  });

  testWidgets('renders the real edition with glass feed chrome', (tester) async {
    final state = await _pumpApp(tester);
    expect(state.allArticles.length, greaterThanOrEqualTo(10));
    expect(state.issue!.distinctSourceCount, greaterThanOrEqualTo(6));

    expect(find.byType(PrismWordmark), findsOneWidget);
    expect(find.byType(HeroStoryCard), findsOneWidget);
    expect(find.text('今日'), findsWidgets);
    expect(find.text('收藏'), findsWidgets);
    expect(find.text('信源'), findsWidgets);
    expect(find.textContaining('今日焦点'), findsWidgets);
    expect(find.textContaining('已合并'), findsWidgets);

    // Scroll the feed; the compact glass masthead should morph in.
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -480));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump(const Duration(milliseconds: 450));
    final opacity = tester.widget<AnimatedOpacity>(
      find.byKey(const ValueKey('compact-pill-opacity')),
    );
    expect(opacity.opacity, 1.0);
    expect(find.byType(CompactTopPill), findsOneWidget);
    expect(find.byType(NewsCard), findsWidgets);
  });

  testWidgets('bookmark, saved tab and theme toggle work', (tester) async {
    final state = await _pumpApp(tester);
    final first = state.allArticles.first;

    await tester.tap(find.byType(SaveButton).first);
    await tester.pump(const Duration(milliseconds: 350));
    expect(state.isSaved(first.id), isTrue);
    expect(state.savedArticles.length, 1);

    await tester.tap(find.text('收藏').last, warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(SavedPage), findsOneWidget);
    // The switcher may still be fading out TodayPage for one frame.
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(NewsCard), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('theme-toggle')), warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(state.isDark, isFalse);
    final context = tester.element(find.byType(SavedPage));
    expect(Theme.of(context).brightness, Brightness.light);
    // Let the bookmark toast timer elapse before the test binding checks timers.
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('search bar morphs and filters the feed', (tester) async {
    final state = await _pumpApp(tester);

    await tester.tap(find.byIcon(Icons.search_rounded).first);
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('寻找一束信号'), findsOneWidget);

    await tester.enterText(find.byType(EditableText).first, 'Claude');
    await tester.pump(const Duration(milliseconds: 350));
    expect(state.query, 'Claude');
    expect(find.text('搜索结果'), findsOneWidget);
    expect(find.byType(NewsCard), findsWidgets);
    expect(state.queryResults, isNotEmpty);
  });

  testWidgets('opens the article brief and returns', (tester) async {
    final state = await _pumpApp(tester);
    final first = state.allArticles.first;

    await tester.tap(find.byType(HeroStoryCard));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(ArticleDetailPage), findsOneWidget);
    expect(find.text('阅读原文'), findsOneWidget);
    expect(find.textContaining('核心概况'), findsOneWidget);
    expect(find.textContaining('重点看这几点'), findsOneWidget);
    expect(first.displayTitle, contains('Anthropic'));
    expect(find.text(first.displayTitle), findsWidgets);
    expect(first.keyPointsZh, isNotEmpty);
    expect(find.text(first.keyPointsZh.first), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.byType(ArticleDetailPage), findsNothing);
    expect(find.byType(HeroStoryCard), findsOneWidget);
  });
}