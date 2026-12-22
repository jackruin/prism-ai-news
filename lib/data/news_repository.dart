import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/news_article.dart';

class NewsRefreshResult {
  const NewsRefreshResult({
    required this.issue,
    required this.fromRemote,
    required this.changed,
    this.message = '',
  });

  final NewsIssue issue;
  final bool fromRemote;
  final bool changed;
  final String message;
}

/// Loads the bundled edition, keeps a local JSON cache and optionally refreshes
/// from a static URL (for example a GitHub raw URL) supplied at build time.
class NewsRepository {
  NewsRepository({http.Client? client, this.remoteUrl = _configuredRemoteUrl})
      : _client = client ?? http.Client();

  static const String _configuredRemoteUrl =
      String.fromEnvironment(
    'NEWS_URL',
    defaultValue:
        'https://raw.githubusercontent.com/jackruin/prism-ai-news/main/assets/data/news.json',
  );
  static const String _cacheKey = 'prism.news.cache.v1';
  static const String _cacheSavedAtKey = 'prism.news.cache.savedAt.v1';
  static const String assetPath = 'assets/data/news.json';

  final http.Client _client;
  final String remoteUrl;

  bool get hasRemote => remoteUrl.trim().isNotEmpty;

  Future<NewsIssue> loadBundled() async {
    final raw = await rootBundle.loadString(assetPath);
    return parseIssue(raw);
  }

  NewsIssue parseIssue(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const FormatException('news.json root must be an object');
    }
    final issue = NewsIssue.fromJson(Map<String, dynamic>.from(decoded));
    if (issue.articles.isEmpty) {
      throw const FormatException('news.json contains no usable articles');
    }
    return issue;
  }

  Future<NewsIssue?> readCache(SharedPreferences prefs) async {
    final raw = prefs.getString(_cacheKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return parseIssue(raw);
    } catch (_) {
      await prefs.remove(_cacheKey);
      await prefs.remove(_cacheSavedAtKey);
      return null;
    }
  }

  Future<NewsIssue> loadInitial(SharedPreferences? prefs) async {
    final bundled = await loadBundled();
    if (prefs == null) return bundled;
    final cached = await readCache(prefs);
    if (cached != null && cached.generatedAt.isAfter(bundled.generatedAt)) {
      return cached;
    }
    return bundled;
  }

  Future<NewsRefreshResult> refresh(
    SharedPreferences? prefs, {
    required NewsIssue current,
  }) async {
    if (!hasRemote) {
      final bundled = await loadBundled();
      return NewsRefreshResult(
        issue: bundled,
        fromRemote: false,
        changed: bundled.generatedAt.isAfter(current.generatedAt),
        message: '已载入内置简报',
      );
    }

    final uri = Uri.tryParse(remoteUrl.trim());
    if (uri == null || !uri.isScheme('https')) {
      throw const FormatException('NEWS_URL 必须是 https 地址');
    }
    final response = await _client.get(
      uri,
      headers: const {'Accept': 'application/json', 'Cache-Control': 'no-cache'},
    ).timeout(const Duration(seconds: 12));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('远端简报返回 ${response.statusCode}');
    }
    final issue = parseIssue(utf8.decode(response.bodyBytes));
    if (issue.articles.length < 5) {
      throw const FormatException('远端简报条数异常，保留本地版本');
    }
    final changed = issue.generatedAt.isAfter(current.generatedAt);
    if (prefs != null) {
      await prefs.setString(_cacheKey, jsonEncode(issue.toJson()));
      await prefs.setInt(_cacheSavedAtKey, DateTime.now().millisecondsSinceEpoch);
    }
    return NewsRefreshResult(
      issue: issue,
      fromRemote: true,
      changed: changed,
      message: changed ? '已更新至最新简报' : '已经是最新简报',
    );
  }

  void dispose() => _client.close();
}