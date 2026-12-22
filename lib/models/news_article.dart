import 'dart:ui' show Color;

import '../localization.dart';

/// One deduplicated story in a Prism edition.
class NewsArticle {
  const NewsArticle({
    required this.id,
    required this.title,
    required this.summary,
    required this.url,
    required this.sourceId,
    required this.sourceName,
    required this.sourceUrl,
    required this.sourceAccent,
    required this.category,
    required this.categoryLabel,
    required this.publishedAt,
    required this.language,
    this.imageUrl = '',
    this.author = '',
    this.tags = const [],
    this.coverageCount = 1,
    this.relatedSources = const [],
    this.alsoCoveredBy = const [],
    this.qualityScore = 0,
    this.trendingScore = 0,
    this.titleZh = '',
    this.summaryZh = '',
    this.keyPointsZh = const [],
    this.sourceNameZh = '',
  });

  final String id;
  final String title;
  final String summary;
  final String url;
  final String sourceId;
  final String sourceName;
  final String sourceUrl;
  final String sourceAccent;
  final String category;
  final String categoryLabel;
  final DateTime publishedAt;
  final String language;
  final String imageUrl;
  final String author;
  final List<String> tags;
  final int coverageCount;
  final List<String> relatedSources;
  final List<RelatedCoverage> alsoCoveredBy;
  final double qualityScore;
  final double trendingScore;
  final String titleZh;
  final String summaryZh;
  final List<String> keyPointsZh;
  final String sourceNameZh;

  bool get hasChineseTitle => titleZh.trim().isNotEmpty || hasCjk(title);

  /// Chinese headline shown in the app; falls back to the original if a brand
  /// new story could not be translated yet.
  String get displayTitle => titleZh.trim().isNotEmpty ? titleZh : title;

  String get displaySummary {
    if (summaryZh.trim().isNotEmpty) return summaryZh.trim();
    return summary.trim();
  }

  /// Plain-language key points. Chinese stories derive them from summary when
  /// the feed gave only one sentence.
  List<String> get displayPoints {
    final out = <String>[];
    for (final p in keyPointsZh) {
      final clean = p.trim();
      if (clean.isNotEmpty && !out.contains(clean)) out.add(clean);
    }
    if (out.isEmpty && displaySummary.isNotEmpty) {
      final parts = displaySummary
          .split(RegExp(r'(?<=[。！？.!?])\s*'))
          .map((e) => e.trim())
          .where((e) => e.length >= 8);
      out.addAll(parts.take(3));
    }
    return out.take(3).toList(growable: false);
  }

  String get displaySourceName => localizedSourceName(sourceName, zh: sourceNameZh);

  String get displayCategoryLabel => localizedCategoryLabel(category, categoryLabel);

  String get displayAuthor => localizedAuthor(author);

  /// Every story is presented in Chinese after pipeline localization.
  String get readingLanguage => hasCjk(displayTitle) ? '中文' : (language == 'zh' ? '中文' : '英文原文');

  List<String> get displayTags => tags.map(localizedTag).toList(growable: false);

  Color get accentColor {
    final hex = sourceAccent.replaceFirst('#', '');
    final value = int.tryParse(hex.length == 6 ? 'FF$hex' : hex, radix: 16);
    return Color(value ?? 0xFF8B7CFF);
  }

  factory NewsArticle.fromJson(Map<String, dynamic> json) {
    return NewsArticle(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString().trim(),
      summary: (json['summary'] ?? '').toString().trim(),
      url: (json['url'] ?? '').toString(),
      sourceId: (json['source_id'] ?? '').toString(),
      sourceName: (json['source_name'] ?? '').toString(),
      sourceUrl: (json['source_url'] ?? '').toString(),
      sourceAccent: (json['source_accent'] ?? '#8B7CFF').toString(),
      category: (json['category'] ?? 'industry').toString(),
      categoryLabel: (json['category_label'] ?? 'Industry').toString(),
      publishedAt: DateTime.tryParse((json['published_at'] ?? '').toString())?.toLocal() ??
          DateTime.now(),
      language: (json['language'] ?? 'en').toString(),
      imageUrl: (json['image_url'] ?? '').toString(),
      author: (json['author'] ?? '').toString(),
      tags: ((json['tags'] as List?) ?? const []).map((e) => e.toString()).toList(),
      coverageCount: (json['coverage_count'] as num?)?.toInt() ?? 1,
      relatedSources:
          ((json['related_sources'] as List?) ?? const []).map((e) => e.toString()).toList(),
      alsoCoveredBy: ((json['also_covered_by'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => RelatedCoverage.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      qualityScore: (json['quality_score'] as num?)?.toDouble() ?? 0,
      trendingScore: (json['trending_score'] as num?)?.toDouble() ?? 0,
      titleZh: (json['title_zh'] ?? '').toString().trim(),
      summaryZh: (json['summary_zh'] ?? '').toString().trim(),
      keyPointsZh: ((json['key_points_zh'] as List?) ?? const [])
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false),
      sourceNameZh: (json['source_name_zh'] ?? '').toString().trim(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'summary': summary,
        'url': url,
        'source_id': sourceId,
        'source_name': sourceName,
        'source_url': sourceUrl,
        'source_accent': sourceAccent,
        'category': category,
        'category_label': categoryLabel,
        'published_at': publishedAt.toUtc().toIso8601String(),
        'language': language,
        'image_url': imageUrl,
        'author': author,
        'tags': tags,
        'coverage_count': coverageCount,
        'related_sources': relatedSources,
        'also_covered_by': alsoCoveredBy.map((e) => e.toJson()).toList(),
        'quality_score': qualityScore,
        'trending_score': trendingScore,
        'title_zh': titleZh,
        'summary_zh': summaryZh,
        'key_points_zh': keyPointsZh,
        'source_name_zh': sourceNameZh,
      };
}

class RelatedCoverage {
  const RelatedCoverage({
    required this.sourceId,
    required this.sourceName,
    required this.url,
    this.sourceNameZh = '',
  });

  final String sourceId;
  final String sourceName;
  final String url;
  final String sourceNameZh;

  String get displaySourceName => localizedSourceName(sourceName, zh: sourceNameZh);

  factory RelatedCoverage.fromJson(Map<String, dynamic> json) => RelatedCoverage(
        sourceId: (json['source_id'] ?? '').toString(),
        sourceName: (json['source_name'] ?? '').toString(),
        url: (json['url'] ?? '').toString(),
        sourceNameZh: (json['source_name_zh'] ?? '').toString().trim(),
      );

  Map<String, dynamic> toJson() => {
        'source_id': sourceId,
        'source_name': sourceName,
        'url': url,
        'source_name_zh': sourceNameZh,
      };
}

/// A source in the self-maintaining registry, including retired ones.
class NewsSource {
  const NewsSource({
    required this.id,
    required this.name,
    required this.siteUrl,
    required this.feedUrl,
    required this.language,
    required this.accent,
    required this.status,
    required this.qualityScore,
    this.trust = 0.75,
    this.lastItemAt,
    this.retiredReason = '',
    this.trialRuns = 0,
    this.nameZh = '',
  });

  final String id;
  final String name;
  final String siteUrl;
  final String feedUrl;
  final String language;
  final String accent;
  final String status;
  final double qualityScore;
  final double trust;
  final DateTime? lastItemAt;
  final String retiredReason;
  final int trialRuns;
  final String nameZh;

  String get displayName => localizedSourceName(name, zh: nameZh);

  Color get accentColor {
    final hex = accent.replaceFirst('#', '');
    final value = int.tryParse(hex.length == 6 ? 'FF$hex' : hex, radix: 16);
    return Color(value ?? 0xFF8B7CFF);
  }

  bool get isActive => status == 'active' || status == 'trial';

  factory NewsSource.fromJson(Map<String, dynamic> json) => NewsSource(
        id: (json['id'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        siteUrl: (json['site_url'] ?? '').toString(),
        feedUrl: (json['feed_url'] ?? '').toString(),
        language: (json['language'] ?? 'en').toString(),
        accent: (json['accent'] ?? '#8B7CFF').toString(),
        status: (json['status'] ?? 'active').toString(),
        qualityScore: (json['quality_score'] as num?)?.toDouble() ?? 0,
        trust: (json['trust'] as num?)?.toDouble() ?? 0.75,
        lastItemAt: DateTime.tryParse((json['last_item_at'] ?? '').toString())?.toLocal(),
        retiredReason: (json['retired_reason'] ?? '').toString(),
        trialRuns: (json['trial_runs'] as num?)?.toInt() ?? 0,
        nameZh: (json['name_zh'] ?? '').toString().trim(),
      );
}

class NewsStats {
  const NewsStats({
    required this.fetched,
    required this.published,
    required this.totalDuplicatesRemoved,
    required this.clustersWithMultipleSources,
    required this.offTopicRemoved,
    required this.sourcesOk,
    required this.sourcesChecked,
    required this.sourcesActive,
    required this.sourcesTrial,
    required this.sourcesRetiredTotal,
    required this.candidatesWaiting,
    required this.candidatesDiscovered,
    required this.candidatesPromoted,
    required this.distinctSources,
  });

  final int fetched;
  final int published;
  final int totalDuplicatesRemoved;
  final int clustersWithMultipleSources;
  final int offTopicRemoved;
  final int sourcesOk;
  final int sourcesChecked;
  final int sourcesActive;
  final int sourcesTrial;
  final int sourcesRetiredTotal;
  final int candidatesWaiting;
  final int candidatesDiscovered;
  final int candidatesPromoted;
  final int distinctSources;

  factory NewsStats.fromJson(Map<String, dynamic> j) => NewsStats(
        fetched: (j['fetched'] as num?)?.toInt() ?? 0,
        published: (j['published'] as num?)?.toInt() ?? (j['after_title_dedupe'] as num?)?.toInt() ?? 0,
        totalDuplicatesRemoved: (j['total_duplicates_removed'] as num?)?.toInt() ?? 0,
        clustersWithMultipleSources: (j['clusters_with_multiple_sources'] as num?)?.toInt() ?? 0,
        offTopicRemoved: (j['off_topic_removed'] as num?)?.toInt() ?? 0,
        sourcesOk: (j['sources_ok'] as num?)?.toInt() ?? 0,
        sourcesChecked: (j['sources_checked'] as num?)?.toInt() ?? 0,
        sourcesActive: (j['sources_active'] as num?)?.toInt() ?? 0,
        sourcesTrial: (j['sources_trial'] as num?)?.toInt() ?? 0,
        sourcesRetiredTotal: (j['sources_retired_total'] as num?)?.toInt() ?? 0,
        candidatesWaiting: (j['candidates_waiting'] as num?)?.toInt() ?? 0,
        candidatesDiscovered: (j['candidates_discovered'] as num?)?.toInt() ?? 0,
        candidatesPromoted: (j['candidates_promoted'] as num?)?.toInt() ?? 0,
        distinctSources: (j['distinct_published_sources'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'fetched': fetched,
        'published': published,
        'total_duplicates_removed': totalDuplicatesRemoved,
        'clusters_with_multiple_sources': clustersWithMultipleSources,
        'off_topic_removed': offTopicRemoved,
        'sources_ok': sourcesOk,
        'sources_checked': sourcesChecked,
        'sources_active': sourcesActive,
        'sources_trial': sourcesTrial,
        'sources_retired_total': sourcesRetiredTotal,
        'candidates_waiting': candidatesWaiting,
        'candidates_discovered': candidatesDiscovered,
        'candidates_promoted': candidatesPromoted,
        'distinct_published_sources': distinctSources,
      };
}

class NewsIssue {
  const NewsIssue({
    required this.generatedAt,
    required this.edition,
    required this.articles,
    required this.sources,
    required this.stats,
    this.schemaVersion = 1,
  });

  final DateTime generatedAt;
  final String edition;
  final List<NewsArticle> articles;
  final List<NewsSource> sources;
  final NewsStats stats;
  final int schemaVersion;

  int get distinctSourceCount => articles.map((a) => a.sourceId).toSet().length;

  factory NewsIssue.fromJson(Map<String, dynamic> json) {
    if (json['articles'] is! List) {
      throw const FormatException('news.json is missing an articles list');
    }
    return NewsIssue(
      generatedAt: DateTime.tryParse((json['generated_at'] ?? '').toString())?.toLocal() ??
          DateTime.now(),
      edition: (json['edition'] ?? 'Daily Signal').toString(),
      schemaVersion: (json['schema_version'] as num?)?.toInt() ?? 1,
      articles: (json['articles'] as List)
          .whereType<Map>()
          .map((e) => NewsArticle.fromJson(Map<String, dynamic>.from(e)))
          .where((a) => a.title.isNotEmpty && a.url.startsWith('http'))
          .toList(growable: false),
      sources: ((json['sources'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => NewsSource.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false),
      stats: NewsStats.fromJson(
        Map<String, dynamic>.from((json['stats'] as Map?) ?? const {}),
      ),
    );
  }

  Map<String, dynamic> toJson() => {
        'schema_version': schemaVersion,
        'generated_at': generatedAt.toUtc().toIso8601String(),
        'edition': edition,
        'count': articles.length,
        'source_count': distinctSourceCount,
        'stats': stats.toJson(),
        'sources': sources
            .map((s) => {
                  'id': s.id,
                  'name': s.name,
                  'site_url': s.siteUrl,
                  'feed_url': s.feedUrl,
                  'language': s.language,
                  'accent': s.accent,
                  'status': s.status,
                  'quality_score': s.qualityScore,
                  'trust': s.trust,
                  'last_item_at': s.lastItemAt?.toUtc().toIso8601String(),
                  'retired_reason': s.retiredReason,
                  'trial_runs': s.trialRuns,
                  'name_zh': s.nameZh,
                })
            .toList(),
        'articles': articles.map((a) => a.toJson()).toList(),
      };
}