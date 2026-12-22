import 'package:material_ui/material_ui.dart';

const List<String> kFontFallback = [
  'Noto Sans CJK SC',
  'Noto Sans SC',
  'PingFang SC',
  'Roboto',
  'sans-serif',
];

@immutable
class PrismPalette {
  const PrismPalette({
    required this.brightness,
    required this.bgTop,
    required this.bgMid,
    required this.bgBottom,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.accent,
    required this.accentAlt,
    required this.accentWarm,
    required this.divider,
    required this.success,
    required this.warning,
    required this.auroraA,
    required this.auroraB,
    required this.auroraC,
    required this.auroraD,
    required this.artDeep,
    required this.chipFill,
    required this.chipStroke,
  });

  final Brightness brightness;
  final Color bgTop;
  final Color bgMid;
  final Color bgBottom;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color accent;
  final Color accentAlt;
  final Color accentWarm;
  final Color divider;
  final Color success;
  final Color warning;
  final Color auroraA;
  final Color auroraB;
  final Color auroraC;
  final Color auroraD;
  final Color artDeep;
  final Color chipFill;
  final Color chipStroke;

  bool get isDark => brightness == Brightness.dark;

  static const dark = PrismPalette(
    brightness: Brightness.dark,
    bgTop: Color(0xFF05060D),
    bgMid: Color(0xFF0B1022),
    bgBottom: Color(0xFF170F2B),
    textPrimary: Color(0xFFF7F8FE),
    textSecondary: Color(0xB8E8ECFA),
    textTertiary: Color(0x80E8ECFA),
    accent: Color(0xFFA291FF),
    accentAlt: Color(0xFF5BE7FF),
    accentWarm: Color(0xFFFF7E9D),
    divider: Color(0x1FFFFFFF),
    success: Color(0xFF6FE8B4),
    warning: Color(0xFFFFC56B),
    auroraA: Color(0x99FF5D8F),
    auroraB: Color(0x996A5CFF),
    auroraC: Color(0x8830CFFF),
    auroraD: Color(0x77FF9F5A),
    artDeep: Color(0xFF090B18),
    chipFill: Color(0x16FFFFFF),
    chipStroke: Color(0x20FFFFFF),
  );

  static const light = PrismPalette(
    brightness: Brightness.light,
    bgTop: Color(0xFFF8F7FE),
    bgMid: Color(0xFFEDF3FF),
    bgBottom: Color(0xFFFFF2ED),
    textPrimary: Color(0xFF141627),
    textSecondary: Color(0xA0141627),
    textTertiary: Color(0x70141627),
    accent: Color(0xFF5B4BFF),
    accentAlt: Color(0xFF009ABD),
    accentWarm: Color(0xFFF95677),
    divider: Color(0x14141627),
    success: Color(0xFF149A6C),
    warning: Color(0xFFD98616),
    auroraA: Color(0x80FF7EA5),
    auroraB: Color(0x808C7BFF),
    auroraC: Color(0x7759D8FF),
    auroraD: Color(0x66FFB36B),
    artDeep: Color(0xFF191437),
    chipFill: Color(0x0F141627),
    chipStroke: Color(0x12141627),
  );
}

PrismPalette prismPalette(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? PrismPalette.dark : PrismPalette.light;

TextStyle prismText(
  BuildContext context, {
  double size = 14,
  FontWeight weight = FontWeight.w500,
  Color? color,
  double? height,
  double? letterSpacing,
  FontStyle? fontStyle,
  TextDecoration? decoration,
}) {
  final p = prismPalette(context);
  return TextStyle(
    fontFamily: 'Manrope',
    fontFamilyFallback: kFontFallback,
    fontSize: size,
    fontWeight: weight,
    color: color ?? p.textPrimary,
    height: height ?? 1.35,
    letterSpacing: letterSpacing,
    fontStyle: fontStyle,
    decoration: decoration,
    leadingDistribution: TextLeadingDistribution.even,
  );
}

Color categoryColor(String key) {
  switch (key) {
    case 'models':
      return const Color(0xFF9B88FF);
    case 'product':
      return const Color(0xFF2ED3BE);
    case 'chips':
      return const Color(0xFFFFB454);
    case 'policy':
      return const Color(0xFFFF7595);
    case 'robotics':
      return const Color(0xFF58BEFF);
    case 'open_source':
      return const Color(0xFF92DE70);
    default:
      return const Color(0xFFA3ADC9);
  }
}

ThemeData buildPrismTheme({required bool dark}) {
  final p = dark ? PrismPalette.dark : PrismPalette.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: p.accent,
    brightness: p.brightness,
    primary: p.accent,
    secondary: p.accentAlt,
    surface: dark ? const Color(0xFF0B1022) : const Color(0xFFF8F7FE),
  );
  return ThemeData(
    useMaterial3: true,
    brightness: p.brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: Colors.transparent,
    fontFamily: 'Manrope',
    fontFamilyFallback: kFontFallback,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: Colors.transparent,
    dividerColor: p.divider,
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.accent,
      selectionColor: p.accent.withValues(alpha: 0.28),
      selectionHandleColor: p.accent,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: _SoftPageTransitionsBuilder(),
        TargetPlatform.iOS: _SoftPageTransitionsBuilder(),
      },
    ),
  );
}

class _SoftPageTransitionsBuilder extends PageTransitionsBuilder {
  const _SoftPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.035), end: Offset.zero).animate(curved),
        child: child,
      ),
    );
  }
}

String formatRelative(DateTime value, DateTime now) {
  final diff = now.difference(value);
  if (diff.isNegative || diff.inMinutes < 1) return '刚刚';
  if (diff.inMinutes < 60) return '${diff.inMinutes} 分钟前';
  if (diff.inHours < 24) return '${diff.inHours} 小时前';
  if (diff.inDays < 7) return '${diff.inDays} 天前';
  return '${value.month}月${value.day}日';
}

String formatLongDate(DateTime date) {
  const weekdays = ['星期一', '星期二', '星期三', '星期四', '星期五', '星期六', '星期日'];
  final d = date.toLocal();
  return '${d.month}月${d.day}日 · ${weekdays[d.weekday - 1]}';
}

String formatEditionTime(DateTime date) {
  final d = date.toLocal();
  final hh = d.hour.toString().padLeft(2, '0');
  final mm = d.minute.toString().padLeft(2, '0');
  return '${d.month}月${d.day}日 $hh:$mm';
}

String formatPercent(double value) => '${(value.clamp(0.0, 1.0) * 100).round()}%';

String sourceMonogram(String sourceName) {
  final clean = sourceName.split('·').first.trim();
  if (clean.isEmpty) return 'P';
  // Prefer the brand's Latin initial when the display name starts with a
  // Chinese descriptor (e.g. "美国科技媒体 The Verge" -> T).
  final latin = RegExp(r'[A-Za-z]').firstMatch(clean);
  if (latin != null) return latin.group(0)!.toUpperCase();
  return String.fromCharCode(clean.runes.first);
}

String languageLabel(String language) => language == 'zh' ? '中文' : '英文';

String humanizeRetiredReason(String reason) {
  if (reason.isEmpty) return '已停用';
  if (reason.contains('no_fresh_update')) return '连续多日无有效更新';
  if (reason.contains('consecutive_fetch_failures')) return '连续抓取失败';
  if (reason.contains('rolling_quality')) return '近期内容质量偏低';
  if (reason.contains('trial_quality')) return '试用期质量未达标';
  if (reason.contains('trial_fetch_failed')) return '试用期无法稳定抓取';
  if (reason.contains('candidate_')) return '候选探测未通过';
  return reason;
}