import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';

/// 应用全局本地化访问助手
///
/// 统一封装 `BuildContext` 读取与无上下文仓库/控制层回退访问，
/// 在应用切换语言时同步更新当前生效的 [AppLocalizations] 实例。
final class AppL10n {
  /// 禁止实例化
  AppL10n._();

  /// 跟随系统语言编码
  static const String localeSystem = 'system';

  /// 简体中文语言编码
  static const String localeZh = 'zh';

  /// 英语语言编码
  static const String localeEn = 'en';

  /// 当前生效的本地化实例，供无 BuildContext 层读取
  static AppLocalizations _current = lookupAppLocalizations(const Locale('zh'));

  /// 获取当前生效的本地化文案对象
  static AppLocalizations get current => _current;

  /// 规范化配置中的语言编码，非法值回退为跟随系统
  static String normalizeLocaleCode(String? raw) {
    if (raw == localeZh || raw == localeEn) {
      return raw!;
    }

    return localeSystem;
  }

  /// 将语言设置编码转换为 `MaterialApp.locale`（跟随系统返回 `null`）
  static Locale? resolveAppLocale(String localeCode) {
    if (localeCode == localeZh) {
      return const Locale('zh');
    }
    if (localeCode == localeEn) {
      return const Locale('en');
    }

    return null;
  }

  /// 按语言编码与系统语言主动刷新无上下文层使用的本地化实例
  static void syncFromLocaleCode(String localeCode, {Locale? platformLocale}) {
    final Locale? explicit = resolveAppLocale(localeCode);
    if (explicit != null) {
      _current = lookupAppLocalizations(explicit);
      return;
    }

    final Locale effective =
        platformLocale ?? PlatformDispatcher.instance.locale;
    if (effective.languageCode == 'zh') {
      _current = lookupAppLocalizations(const Locale('zh'));
      return;
    }

    _current = lookupAppLocalizations(const Locale('en'));
  }

  /// 从组件上下文读取本地化文案并同步全局缓存
  static AppLocalizations of(BuildContext context) {
    final AppLocalizations? localized = Localizations.of<AppLocalizations>(
      context,
      AppLocalizations,
    );
    if (localized != null) {
      _current = localized;
      return localized;
    }

    return _current;
  }
}

/// 组件上下文快速访问本地化文案扩展
extension AppL10nContext on BuildContext {
  /// 获取当前上下文对应的 [AppLocalizations]
  AppLocalizations get l10n => AppL10n.of(this);
}
