import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/news_repository.dart';
import '../models/news_article.dart';

enum AppTab { today, saved, sources }

class AppState extends ChangeNotifier {
  AppState({
    SharedPreferences? prefs,
    NewsRepository? repository,
    NewsIssue? initialIssue,
    DateTime Function()? clock,
  })  : _prefs = prefs,
        repository = repository ?? NewsRepository(),
        _issue = initialIssue,
        _clock = clock ?? DateTime.now {
    final storedSaved = _prefs?.getStringList(_savedKey);
    if (storedSaved != null) _savedIds.addAll(storedSaved);
    _isDark = _prefs?.getBool(_darkKey) ?? true;
  }

  static const _savedKey = 'prism.savedIds.v1';
  static const _darkKey = 'prism.darkMode.v1';

  final SharedPreferences? _prefs;
  final NewsRepository repository;
  final DateTime Function() _clock;
  final Set<String> _savedIds = <String>{};

  NewsIssue? _issue;
  bool _booting = false;
  bool _refreshing = false;
  bool _isDark = true;
  String? _error;
  String _category = 'all';
  String _query = '';
  AppTab _tab = AppTab.today;
  String _qualityLabel = 'premium';
  String _toast = '';
  Timer? _toastTimer;

  NewsIssue? get issue => _issue;
  bool get booting => _booting;
  bool get refreshing => _refreshing;
  bool get isDark => _isDark;
  String? get error => _error;
  String get category => _category;
  String get query => _query;
  AppTab get tab => _tab;
  String get qualityLabel => _qualityLabel;
  String get toast => _toast;
  bool get hasToast => _toast.isNotEmpty;
  DateTime get now => _clock();
  ThemeMode get themeMode => _isDark ? ThemeMode.dark : ThemeMode.light;
  List<NewsArticle> get allArticles => _issue?.articles ?? const [];

  bool isSaved(String id) => _savedIds.contains(id);

  List<NewsArticle> get savedArticles =>
      allArticles.where((a) => _savedIds.contains(a.id)).toList(growable: false);

  /// Categories present in the current edition, in editorial order.
  List<({String key, String label, int count})> get categories {
    const order = [
      ('models', '模型与研究'),
      ('product', '产品与工具'),
      ('chips', '芯片与算力'),
      ('policy', '政策与社会'),
      ('robotics', '机器人'),
      ('open_source', '开源'),
      ('industry', '产业'),
    ];
    final counts = <String, int>{};
    for (final a in allArticles) {
      counts[a.category] = (counts[a.category] ?? 0) + 1;
    }
    final out = <({String key, String label, int count})>[
      (key: 'all', label: '全部', count: allArticles.length),
    ];
    for (final (key, label) in order) {
      if ((counts[key] ?? 0) > 0) {
        out.add((key: key, label: label, count: counts[key]!));
      }
    }
    return out;
  }

  List<NewsArticle> get todayArticles {
    if (_category == 'all') return allArticles;
    return allArticles.where((a) => a.category == _category).toList(growable: false);
  }

  List<NewsArticle> search(String value) {
    final q = value.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final terms = q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    return allArticles.where((a) {
      final haystack = [
        a.title,
        a.titleZh,
        a.summary,
        a.summaryZh,
        a.keyPointsZh.join(' '),
        a.sourceName,
        a.displaySourceName,
        a.categoryLabel,
        a.displayCategoryLabel,
        a.tags.join(' '),
        a.displayTags.join(' '),
      ].join(' ').toLowerCase();
      return terms.every(haystack.contains);
    }).toList(growable: false);
  }

  List<NewsArticle> get queryResults => search(_query);

  Future<void> bootstrap() async {
    if (_issue != null || _booting) return;
    _booting = true;
    notifyListeners();
    try {
      _issue = await repository.loadInitial(_prefs);
      _error = null;
    } catch (e) {
      _error = '简报载入失败，请检查内置资源';
    } finally {
      _booting = false;
      notifyListeners();
    }
  }

  Future<bool> refresh() async {
    final current = _issue;
    if (_refreshing) return false;
    _refreshing = true;
    notifyListeners();
    try {
      if (current == null) {
        _issue = await repository.loadInitial(_prefs);
        showToast('已载入简报');
        return true;
      }
      final result = await repository.refresh(_prefs, current: current);
      _issue = result.issue;
      _error = null;
      if (_category != 'all' && !todayArticles.any((a) => a.category == _category)) {
        _category = 'all';
      }
      showToast(result.message);
      return true;
    } catch (e) {
      _error = '刷新失败：$e';
      showToast(repository.hasRemote ? '刷新失败，继续显示本地简报' : '暂时无法读取简报');
      return false;
    } finally {
      _refreshing = false;
      notifyListeners();
    }
  }

  void setTab(AppTab tab) {
    if (_tab == tab) return;
    _tab = tab;
    notifyListeners();
  }

  void setCategory(String category) {
    if (_category == category) return;
    _category = category;
    notifyListeners();
  }

  void setQuery(String value) {
    if (_query == value) return;
    _query = value;
    notifyListeners();
  }

  void clearQuery() {
    if (_query.isEmpty) return;
    _query = '';
    notifyListeners();
  }

  /// Updated from the glass engine's quality callback; intentionally does not
  /// notify listeners because it can fire while the glass scope is building.
  void setGlassQualityLabel(String label) {
    _qualityLabel = label;
  }

  void toggleTheme() {
    _isDark = !_isDark;
    _prefs?.setBool(_darkKey, _isDark);
    notifyListeners();
  }

  void toggleSaved(String id) {
    if (_savedIds.contains(id)) {
      _savedIds.remove(id);
      showToast('已从收藏移除');
    } else {
      _savedIds.add(id);
      showToast('已收藏');
    }
    _prefs?.setStringList(_savedKey, _savedIds.toList());
    notifyListeners();
  }

  void showToast(String message) {
    _toast = message;
    _toastTimer?.cancel();
    _toastTimer = Timer(const Duration(milliseconds: 2200), () {
      _toast = '';
      notifyListeners();
    });
    notifyListeners();
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    super.dispose();
  }
}

/// Lightweight dependency scope for screens.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope is missing above this widget');
    return scope!.notifier!;
  }

  static AppState read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope is missing above this widget');
    return scope!.notifier!;
  }
}