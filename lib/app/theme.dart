import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_l10n.dart';
import '../core/theme/app_status_colors.dart';
import '../l10n/generated/app_localizations.dart';

/// 应用内置主题色调预设项
class ThemeColorPreset {
  /// 构造主题色调预设
  const ThemeColorPreset({required this.id, required this.colorValue});

  /// 色调预设标识
  final String id;

  /// 种子色 ARGB 值
  final int colorValue;

  /// 获取当前语言下的色调展示名称
  String localizedName(AppLocalizations l10n) {
    if (id == 'pine_green') {
      return l10n.themeColorPineGreen;
    }
    if (id == 'bay_blue') {
      return l10n.themeColorBayBlue;
    }
    if (id == 'indigo_blue') {
      return l10n.themeColorIndigoBlue;
    }
    if (id == 'deep_purple') {
      return l10n.themeColorDeepPurple;
    }
    if (id == 'coral_orange') {
      return l10n.themeColorCoralOrange;
    }
    if (id == 'amber_gold') {
      return l10n.themeColorAmberGold;
    }
    if (id == 'crimson_berry') {
      return l10n.themeColorCrimsonBerry;
    }
    if (id == 'slate_gray') {
      return l10n.themeColorSlateGray;
    }

    return l10n.themeColorCustom;
  }
}

/// 应用全局设计系统与 Material 3 主题配置
///
/// 基于种子色动态生成浅色与深色 Material 3 色阶，并定义统一的语义状态色。
final class AppTheme {
  /// 禁止实例化
  AppTheme._();

  /// 默认主品牌种子色值（青松绿）
  static const int defaultSeedColorValue = 0xFF0F766E;

  /// 默认主品牌种子色
  static const Color seedColor = Color(defaultSeedColorValue);

  /// 可选主题色调预设列表
  static const List<ThemeColorPreset> colorPresets = <ThemeColorPreset>[
    ThemeColorPreset(id: 'pine_green', colorValue: 0xFF0F766E),
    ThemeColorPreset(id: 'bay_blue', colorValue: 0xFF2563EB),
    ThemeColorPreset(id: 'indigo_blue', colorValue: 0xFF4F46E5),
    ThemeColorPreset(id: 'deep_purple', colorValue: 0xFF7C3AED),
    ThemeColorPreset(id: 'coral_orange', colorValue: 0xFFEA580C),
    ThemeColorPreset(id: 'amber_gold', colorValue: 0xFFD97706),
    ThemeColorPreset(id: 'crimson_berry', colorValue: 0xFFE11D48),
    ThemeColorPreset(id: 'slate_gray', colorValue: 0xFF475569),
  ];

  /// 正常在线状态色
  static const Color statusOnline = AppStatusColors.online;

  /// 需登录或待鉴权状态色
  static const Color statusAuthRequired = AppStatusColors.authRequired;

  /// 预警状态色（如 TLS 证书不足 14 天、资源高负载）
  static const Color statusWarning = AppStatusColors.warning;

  /// 异常错误状态色
  static const Color statusError = AppStatusColors.error;

  /// 中性未知状态色
  static const Color statusNeutral = AppStatusColors.neutral;

  /// 根据色值查找预设本地化名称；未命中时返回默认自定义名称
  static String resolvePresetName(int colorValue, [AppLocalizations? l10n]) {
    final AppLocalizations strings = l10n ?? AppL10n.current;
    for (final ThemeColorPreset preset in colorPresets) {
      if (preset.colorValue == colorValue) {
        return preset.localizedName(strings);
      }
    }

    return strings.themeColorCustom;
  }

  /// 浅色模式脚手架与顶栏统一底色
  static const Color _lightScaffoldBackground = Color(0xFFF6F8FA);

  /// 深色模式脚手架与顶栏统一底色
  static const Color _darkScaffoldBackground = Color(0xFF0E1318);

  /// 关闭页面动画时使用的零延迟直切转场配置
  static const PageTransitionsTheme _noAnimationPageTransitions =
      PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: _NoAnimationPageTransitionsBuilder(),
          TargetPlatform.iOS: _NoAnimationPageTransitionsBuilder(),
          TargetPlatform.macOS: _NoAnimationPageTransitionsBuilder(),
          TargetPlatform.windows: _NoAnimationPageTransitionsBuilder(),
          TargetPlatform.linux: _NoAnimationPageTransitionsBuilder(),
          TargetPlatform.fuchsia: _NoAnimationPageTransitionsBuilder(),
        },
      );

  /// 构建开启页面动画时的全屏路由转场配置，底色对齐当前主题脚手架防止交叉淡化露底
  static PageTransitionsTheme _buildStandardPageTransitions(
    Color backgroundColor,
  ) {
    return PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(
          backgroundColor: backgroundColor,
        ),
        TargetPlatform.windows: ZoomPageTransitionsBuilder(
          backgroundColor: backgroundColor,
        ),
        TargetPlatform.linux: ZoomPageTransitionsBuilder(
          backgroundColor: backgroundColor,
        ),
        TargetPlatform.fuchsia: ZoomPageTransitionsBuilder(
          backgroundColor: backgroundColor,
        ),
      },
    );
  }

  /// 构建浅色 Material 3 主题
  static ThemeData light({
    Color seedColor = AppTheme.seedColor,
    bool reduceMotion = false,
  }) {
    final ColorScheme colorScheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      pageTransitionsTheme: reduceMotion
          ? _noAnimationPageTransitions
          : _buildStandardPageTransitions(_lightScaffoldBackground),
      scaffoldBackgroundColor: _lightScaffoldBackground,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 1,
        backgroundColor: _lightScaffoldBackground,
        foregroundColor: colorScheme.onSurface,
        iconTheme: IconThemeData(color: colorScheme.onSurface, size: 22),
        actionsIconTheme: IconThemeData(color: colorScheme.onSurface, size: 22),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.55),
          ),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerLowest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppTheme.statusError),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppTheme.statusError, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        elevation: 2,
        indicatorColor: colorScheme.primaryContainer,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: colorScheme.shadow.withValues(alpha: 0.18),
        position: PopupMenuPosition.under,
        menuPadding: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
      ),
    );
  }

  /// 构建深色 Material 3 主题
  static ThemeData dark({
    Color seedColor = AppTheme.seedColor,
    bool reduceMotion = false,
  }) {
    final ColorScheme colorScheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: Brightness.dark,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      pageTransitionsTheme: reduceMotion
          ? _noAnimationPageTransitions
          : _buildStandardPageTransitions(_darkScaffoldBackground),
      scaffoldBackgroundColor: _darkScaffoldBackground,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 1,
        backgroundColor: _darkScaffoldBackground,
        foregroundColor: colorScheme.onSurface,
        iconTheme: IconThemeData(color: colorScheme.onSurface, size: 22),
        actionsIconTheme: IconThemeData(color: colorScheme.onSurface, size: 22),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: const Color(0xFF161D24),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerLow,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.7),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.7),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppTheme.statusError),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppTheme.statusError, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF12181F),
        elevation: 2,
        indicatorColor: colorScheme.primaryContainer,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: const Color(0xFF1C252F),
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: colorScheme.shadow.withValues(alpha: 0.45),
        position: PopupMenuPosition.under,
        menuPadding: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
      ),
    );
  }
}

/// 关闭页面动画时直接渲染目标页面的零延迟转场构造器
class _NoAnimationPageTransitionsBuilder extends PageTransitionsBuilder {
  /// 构造零延迟路由转场构造器
  const _NoAnimationPageTransitionsBuilder();

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => Duration.zero;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return child;
  }
}
