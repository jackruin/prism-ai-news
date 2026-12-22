import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../state/app_state.dart';
import '../theme/prism_theme.dart';
import '../widgets/aurora_background.dart';
import '../widgets/prism_chrome.dart';
import 'saved_page.dart';
import 'search_page.dart';
import 'sources_page.dart';
import 'today_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final ScrollController _feedScroll = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  bool _searching = false;
  bool _collapsed = false;

  @override
  void initState() {
    super.initState();
    _feedScroll.addListener(_onFeedScroll);
    _searchFocus.addListener(_onSearchFocus);
  }

  @override
  void dispose() {
    _feedScroll.removeListener(_onFeedScroll);
    _feedScroll.dispose();
    _searchFocus.removeListener(_onSearchFocus);
    _searchFocus.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onFeedScroll() {
    if (!_feedScroll.hasClients) return;
    final collapsed = _feedScroll.offset > 78;
    if (collapsed != _collapsed && mounted) {
      setState(() => _collapsed = collapsed);
    }
  }

  void _onSearchFocus() {
    if (mounted) setState(() {});
  }

  void _onTabSelected(int index) {
    final state = AppScope.read(context);
    if (_searching) _closeSearch();
    FocusManager.instance.primaryFocus?.unfocus();
    final next = AppTab.values[index];
    if (next == state.tab && next == AppTab.today && _feedScroll.hasClients) {
      // Tapping Today while already there returns to the top like Apple News.
      _feedScroll.animateTo(0, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
      return;
    }
    state.setTab(next);
    HapticFeedback.selectionClick();
  }

  void _openSearch() {
    setState(() => _searching = true);
    final state = AppScope.read(context);
    _searchController.clear();
    state.clearQuery();
  }

  void _closeSearch() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _searching = false);
    final state = AppScope.read(context);
    _searchController.clear();
    state.clearQuery();
  }

  void _onSearchToggle(bool active) {
    if (active) {
      _openSearch();
    } else {
      _closeSearch();
    }
    HapticFeedback.selectionClick();
  }

  void _pickQuery(String value) {
    _searchController.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
    AppScope.read(context).setQuery(value);
    if (value.isNotEmpty) {
      _searchFocus.requestFocus();
      SystemChannels.textInput.invokeMethod<void>('TextInput.show');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = prismPalette(context);
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;

    final Widget page;
    if (_searching) {
      page = SearchPage(key: const ValueKey('search'), onPickQuery: _pickQuery);
    } else {
      switch (state.tab) {
        case AppTab.today:
          page = TodayPage(key: const ValueKey('today'), controller: _feedScroll);
          break;
        case AppTab.saved:
          page = SavedPage(
            key: const ValueKey('saved'),
            onExplore: () => state.setTab(AppTab.today),
          );
          break;
        case AppTab.sources:
          page = const SourcesPage(key: ValueKey('sources'));
          break;
      }
    }

    return PopScope(
      canPop: !_searching && state.tab == AppTab.today,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_searching) {
          _closeSearch();
        } else if (state.tab != AppTab.today) {
          state.setTab(AppTab.today);
        }
      },
      child: GlassScaffold(
        background: const AuroraBackground(),
        backgroundColor: p.bgTop,
        statusBarStyle: p.isDark ? GlassStatusBarStyle.light : GlassStatusBarStyle.dark,
        edgeToEdge: true,
        // The body glass panels already blur their own backdrops. Extra
        // full-width edge BackdropFilters resampled every scrolling frame and
        // were a major source of Android jank, so keep them off.
        topEdgeFade: false,
        bottomEdgeFade: false,
        resizeToAvoidBottomInset: false,
        body: AdaptiveLiquidGlassLayer(
          quality: GlassQuality.premium,
          blendAmount: 18,
          clipBehavior: Clip.none,
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    layoutBuilder: (current, previous) => Stack(
                      alignment: Alignment.topLeft,
                      children: [
                        ...previous,
                        if (current != null) Positioned.fill(child: current),
                      ],
                    ),
                    transitionBuilder: (child, animation) {
                      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
                      return FadeTransition(
                        opacity: curved,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, 0.015),
                            end: Offset.zero,
                          ).animate(curved),
                          child: child,
                        ),
                      );
                    },
                    child: page,
                  ),
                ),
              ),
              if (!_searching && state.tab == AppTab.today)
                Positioned(
                  left: 16,
                  top: topInset + 8,
                  child: IgnorePointer(
                    ignoring: !_collapsed,
                    child: AnimatedSlide(
                      duration: const Duration(milliseconds: 320),
                      curve: Curves.easeOutBack,
                      offset: _collapsed ? Offset.zero : const Offset(0, -0.35),
                      child: AnimatedOpacity(
                        key: const ValueKey('compact-pill-opacity'),
                        duration: const Duration(milliseconds: 200),
                        opacity: _collapsed ? 1 : 0,
                        child: CompactTopPill(
                          dateLabel: '${state.now.month}月${state.now.day}日 · ${state.allArticles.length} 条',
                        ),
                      ),
                    ),
                  ),
                ),
              if (!_searching)
                Positioned(
                  right: 16,
                  top: topInset + 8,
                  child: GlassCircleButton(
                    key: const ValueKey('theme-toggle'),
                    icon: state.isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                    iconSize: 19,
                    semanticLabel: state.isDark ? '切换到浅色模式' : '切换到深色模式',
                    onTap: state.toggleTheme,
                  ),
                ),
              Positioned(
                left: 24,
                right: 24,
                bottom: keyboard > 0 ? keyboard + 88 : bottomInset + 102,
                child: IgnorePointer(
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(begin: const Offset(0, 0.25), end: Offset.zero)
                              .animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
                          child: child,
                        ),
                      ),
                      child: state.hasToast
                          ? GlassContainer(
                              key: ValueKey('toast-${state.toast}'),
                              shape: const LiquidRoundedSuperellipse(borderRadius: 999),
                              padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 11),
                              quality: GlassQuality.premium,
                              clipBehavior: Clip.antiAlias,
                              child: Text(
                                state.toast,
                                style: prismText(context, size: 12.5, weight: FontWeight.w700, height: 1.2),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomBar: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: GlassTabBar.searchable(
            tabs: const [
              GlassTab(
                icon: Icon(Icons.blur_on_outlined),
                activeIcon: Icon(Icons.blur_on_rounded),
                label: '今日',
              ),
              GlassTab(
                icon: Icon(Icons.bookmark_border_rounded),
                activeIcon: Icon(Icons.bookmark_rounded),
                label: '收藏',
              ),
              GlassTab(
                icon: Icon(Icons.radar_outlined),
                activeIcon: Icon(Icons.radar_rounded),
                label: '信源',
              ),
            ],
            selectedIndex: AppTab.values.indexOf(state.tab),
            isSearchActive: _searching,
            onTabSelected: _onTabSelected,
            quality: GlassQuality.premium,
            interactionBehavior: GlassInteractionBehavior.full,
            iconSize: 24,
            labelFontSize: 10.5,
            iconLabelSpacing: 2,
            magnification: 1.12,
            selectedIconColor: state.isDark ? const Color(0xFFB9ACFF) : p.accent,
            unselectedIconColor: p.textSecondary,
            selectedLabelColor: p.textPrimary,
            unselectedLabelColor: p.textSecondary,
            selectedLabelStyle: prismText(context, size: 10.5, weight: FontWeight.w700, height: 1.0),
            unselectedLabelStyle: prismText(context, size: 10.5, weight: FontWeight.w600, color: p.textSecondary, height: 1.0),
            searchConfig: GlassSearchBarConfig(
              hintText: '搜索 AI 信号、来源或主题',
              onSearchToggle: _onSearchToggle,
              controller: _searchController,
              focusNode: _searchFocus,
              onChanged: state.setQuery,
              onSubmitted: (_) => FocusManager.instance.primaryFocus?.unfocus(),
              onCancelTap: () {
                _searchController.clear();
                AppScope.read(context).clearQuery();
              },
              autoFocusOnExpand: true,
              showsCancelButton: true,
              textInputAction: TextInputAction.search,
              keyboardType: TextInputType.text,
              searchIcon: Icon(Icons.search_rounded, size: 21, color: p.textSecondary),
              hintStyle: prismText(context, size: 14, weight: FontWeight.w500, color: p.textTertiary, height: 1.2),
              textColor: p.textPrimary,
              cursorColor: p.accent,
              searchIconColor: p.textSecondary,
              cancelButtonColor: p.textSecondary,
              clearButtonSemanticLabel: '清空搜索',
              cancelButtonSemanticLabel: '取消搜索',
            ),
          ),
        ),
      ),
    );
  }
}