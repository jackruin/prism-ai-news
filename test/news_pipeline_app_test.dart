import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:prism_ai_news/data/news_repository.dart';
import 'package:prism_ai_news/localization.dart';
import 'package:prism_ai_news/models/news_article.dart';
import 'package:prism_ai_news/state/app_state.dart';
import 'package:prism_ai_news/theme/prism_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _rawIssue() =>
    Map<String, dynamic>.from(jsonDecode(File('assets/data/news.json').readAsStringSync()) as Map);

NewsIssue _issue() => NewsIssue.fromJson(_rawIssue());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('bundled edition', () {
    test('ships a valid, deduplicated edition from many AI sources', () {
      final issue = _issue();
      expect(issue.schemaVersion, 1);
      expect(issue.generatedAt.year, greaterThanOrEqualTo(2026));
      expect(issue.articles.length, greaterThanOrEqualTo(10));
      expect(issue.distinctSourceCount, greaterThanOrEqualTo(6));
      expect(issue.sources.where((s) => s.isActive).length, greaterThanOrEqualTo(6));

      final withSummary = issue.articles.where((a) => a.summary.trim().isNotEmpty).length;
      expect(withSummary / issue.articles.length, greaterThan(0.7));
      expect(issue.articles.every((a) => a.url.startsWith('http')), isTrue);
      // Chinese-first edition: every headline and summary must be readable in Chinese.
      expect(issue.articles.every((a) => hasCjk(a.displayTitle)), isTrue);
      expect(issue.articles.every((a) => a.displaySummary.isNotEmpty && hasCjk(a.displaySummary)), isTrue);
      expect(issue.articles.where((a) => a.displayPoints.isNotEmpty).length / issue.articles.length,
          greaterThan(0.8));
      expect(issue.articles.every((a) => hasCjk(a.displayCategoryLabel)), isTrue);
      expect(issue.articles.every((a) => hasCjk(a.displaySourceName)), isTrue);
      expect(issue.articles.every((a) => a.title.isNotEmpty && a.sourceName.isNotEmpty), isTrue);

      final merged = issue.articles.where((a) => a.coverageCount > 1).toList();
      expect(merged, isNotEmpty, reason: 'clustered stories should show coverage_count > 1');
      expect(merged.any((a) => a.alsoCoveredBy.isNotEmpty), isTrue);
      expect(issue.stats.totalDuplicatesRemoved, greaterThan(0));
      expect(issue.stats.totalDuplicatesRemoved, greaterThanOrEqualTo(merged.length));

      // No two published articles should be near-identical in title.
      const duplicates = <String>[];
      for (var i = 0; i < issue.articles.length; i++) {
        for (var j = i + 1; j < issue.articles.length; j++) {
          if (issue.articles[i].title.toLowerCase() == issue.articles[j].title.toLowerCase()) {
            duplicates.add(issue.articles[i].title);
          }
        }
      }
      expect(duplicates, isEmpty);
    });

    test('article round-trip preserves fields used by the UI', () {
      final issue = _issue();
      final again = NewsIssue.fromJson(issue.toJson());
      expect(again.articles.length, issue.articles.length);
      expect(again.distinctSourceCount, issue.distinctSourceCount);
      expect(again.articles.first.title, issue.articles.first.title);
      expect(again.articles.first.titleZh, issue.articles.first.titleZh);
      expect(again.articles.first.summaryZh, issue.articles.first.summaryZh);
      expect(again.articles.first.keyPointsZh, issue.articles.first.keyPointsZh);
      expect(again.articles.first.coverageCount, issue.articles.first.coverageCount);
      expect(again.sources.length, issue.sources.length);
    });
  });

  group('repository', () {
    test('refresh reads remote JSON and writes the local cache', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final current = _issue();
      final payload = _rawIssue();
      payload['generated_at'] = current.generatedAt
          .toUtc()
          .add(const Duration(hours: 2))
          .toIso8601String();
      final encoded = utf8.encode(jsonEncode(payload));
      final client = MockClient((request) async {
        expect(request.url.toString(), 'https://example.com/news.json');
        return http.Response.bytes(encoded, 200, headers: {'content-type': 'application/json'});
      });
      final repo = NewsRepository(client: client, remoteUrl: 'https://example.com/news.json');
      final result = await repo.refresh(prefs, current: current);
      expect(result.fromRemote, isTrue);
      expect(result.changed, isTrue);
      expect(result.issue.generatedAt.isAfter(current.generatedAt), isTrue);
      final cached = await repo.readCache(prefs);
      expect(cached, isNotNull);
      expect(cached!.articles.length, current.articles.length);
    });

    test('rejects non-https NEWS_URL values', () async {
      final repo = NewsRepository(remoteUrl: 'http://insecure.example/news.json');
      expect(
        () => repo.refresh(null, current: _issue()),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('app state', () {
    test('search, category filters and bookmarks behave deterministically', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final state = AppState(prefs: prefs, initialIssue: _issue());
      final first = state.allArticles.first;

      expect(state.categories.first.key, 'all');
      expect(state.categories.first.count, state.allArticles.length);
      expect(state.search('claude'), isNotEmpty);
      expect(state.search('openai'), isNotEmpty);
      expect(state.search('zzzz-not-a-topic-zzzz'), isEmpty);
      expect(state.search('   '), isEmpty);

      final category = state.categories[1].key;
      state.setCategory(category);
      expect(state.todayArticles.every((a) => a.category == category), isTrue);

      state.toggleSaved(first.id);
      expect(state.savedArticles.map((a) => a.id), contains(first.id));
      expect(prefs.getStringList('prism.savedIds.v1'), contains(first.id));
      state.toggleSaved(first.id);
      expect(state.isSaved(first.id), isFalse);

      state.toggleTheme();
      expect(state.isDark, isFalse);
      expect(prefs.getBool('prism.darkMode.v1'), isFalse);
      state.dispose();
    });

    test('failed refresh keeps the current edition and surfaces a toast', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final current = _issue();
      final client = MockClient((_) async => http.Response('nope', 503));
      final state = AppState(
        prefs: prefs,
        initialIssue: current,
        repository: NewsRepository(client: client, remoteUrl: 'https://example.com/news.json'),
      );
      final ok = await state.refresh();
      expect(ok, isFalse);
      expect(state.issue!.generatedAt, current.generatedAt);
      expect(state.hasToast, isTrue);
      expect(state.error, contains('503'));
      state.dispose();
    });

    test('relative time and source monogram helpers are stable', () {
      final now = DateTime(2026, 12, 22, 12);
      expect(formatRelative(now.subtract(const Duration(minutes: 5)), now), '5 分钟前');
      expect(formatRelative(now.subtract(const Duration(hours: 3)), now), '3 小时前');
      expect(formatRelative(now.subtract(const Duration(days: 2)), now), '2 天前');
      expect(formatRelative(now.subtract(const Duration(days: 12)), now), '12月10日');
      expect(sourceMonogram('量子位'), '量');
      expect(sourceMonogram('The Verge · AI'), 'T');
      expect(formatPercent(0.873), '87%');
    });
  });
}