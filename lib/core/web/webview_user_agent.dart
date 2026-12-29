import '../../l10n/generated/app_localizations.dart';

/// 经优先级与桌面模式协同解析后的最终浏览器 User-Agent 结果
class ResolvedBrowserUserAgent {
  /// 构造解析结果
  const ResolvedBrowserUserAgent({
    required this.userAgent,
    required this.preferDesktopContentMode,
    required this.effectivePreset,
    required this.isOverriddenByTab,
  });

  /// 最终传入 `InAppWebViewSettings.userAgent` 的请求头字符串（空字符串表示跟随系统 WebView 默认值）
  final String userAgent;

  /// 是否应启用桌面版内容渲染模式（对应 `UserPreferredContentMode.DESKTOP`）
  final bool preferDesktopContentMode;

  /// 实际生效的预设标识（空自定义回退时为 [WebViewUserAgent.presetSystem]）
  final String effectivePreset;

  /// 本次结果是否来源于工作台单标签临时覆盖
  final bool isOverriddenByTab;
}

/// 内置浏览器 User-Agent 预设管理、输入清洗与解析工具
///
/// 统一维护内置浏览器的常见 UA 预设与优先级规则，供工作台、设置页与下载服务共享，
/// 确保渲染与请求头行为一致。
abstract final class WebViewUserAgent {
  /// 预设标识：跟随系统默认（移动模式使用系统 WebView 默认 UA，桌面模式使用桌面 Chrome）
  static const String presetSystem = 'system';

  /// 预设标识：Android Chrome 移动版（不含 `wv` 标识）
  static const String presetChromeMobile = 'chrome_mobile';

  /// 预设标识：桌面版 Chrome
  static const String presetChromeDesktop = 'chrome_desktop';

  /// 预设标识：iPhone Safari 移动版
  static const String presetSafariIos = 'safari_ios';

  /// 预设标识：macOS Safari 桌面版
  static const String presetSafariMacos = 'safari_macos';

  /// 预设标识：自定义 User-Agent 字符串
  static const String presetCustom = 'custom';

  /// 允许配置的自定义 User-Agent 最大字符长度
  static const int maxCustomLength = 512;

  /// 按界面展示顺序排列的全部支持预设标识
  static const List<String> supportedPresets = <String>[
    presetSystem,
    presetChromeMobile,
    presetChromeDesktop,
    presetSafariIos,
    presetSafariMacos,
    presetCustom,
  ];

  /// Android Chrome 移动版标准 User-Agent
  static const String chromeMobileUserAgent =
      'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36';

  /// 桌面版 Chrome 标准 User-Agent
  static const String chromeDesktopUserAgent =
      'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

  /// iPhone Safari 移动版标准 User-Agent
  static const String safariIosUserAgent =
      'Mozilla/5.0 (iPhone; CPU iPhone OS 18_1 like Mac OS X) '
      'AppleWebKit/605.1.15 (KHTML, like Gecko) '
      'Version/18.1 Mobile/15E148 Safari/604.1';

  /// macOS Safari 桌面版标准 User-Agent
  static const String safariMacosUserAgent =
      'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) '
      'AppleWebKit/605.1.15 (KHTML, like Gecko) '
      'Version/18.1 Safari/605.1.15';

  /// 匹配 ASCII 控制字符（含 CR/LF 与 DEL），用于清洗非法 HTTP 头字符
  static final RegExp _controlCharsPattern = RegExp(r'[\x00-\x1F\x7F]+');

  /// 规范化预设标识；未知取值或空值统一回退为 [presetSystem]
  static String normalizePreset(String? rawPreset) {
    if (rawPreset == null) {
      return presetSystem;
    }

    final String trimmed = rawPreset.trim();
    if (supportedPresets.contains(trimmed)) {
      return trimmed;
    }

    return presetSystem;
  }

  /// 清洗自定义 User-Agent 文本，移除控制字符、收尾空白并截断超长内容
  static String sanitizeCustomUserAgent(String? rawUserAgent) {
    if (rawUserAgent == null) {
      return '';
    }

    // 去除换行与控制字符，避免写入非法 HTTP Header
    final String cleaned = rawUserAgent
        .replaceAll(_controlCharsPattern, ' ')
        .trim();
    if (cleaned.length <= maxCustomLength) {
      return cleaned;
    }

    return cleaned.substring(0, maxCustomLength).trimRight();
  }

  /// 返回指定内置预设对应的标准 User-Agent 模板；`system` 与 `custom` 返回空字符串
  static String presetTemplate(String preset) {
    switch (normalizePreset(preset)) {
      case presetChromeMobile:
        return chromeMobileUserAgent;
      case presetChromeDesktop:
        return chromeDesktopUserAgent;
      case presetSafariIos:
        return safariIosUserAgent;
      case presetSafariMacos:
        return safariMacosUserAgent;
      case presetSystem:
      case presetCustom:
      default:
        return '';
    }
  }

  /// 判断指定预设是否属于桌面端浏览器标识
  static bool isDesktopPreset(String preset) {
    final String normalized = normalizePreset(preset);
    return normalized == presetChromeDesktop ||
        normalized == presetSafariMacos;
  }

  /// 判断指定预设是否为固定内置浏览器预设（不含 `system` 与 `custom`）
  static bool isFixedBrowserPreset(String preset) {
    final String normalized = normalizePreset(preset);
    return normalized == presetChromeMobile ||
        normalized == presetChromeDesktop ||
        normalized == presetSafariIos ||
        normalized == presetSafariMacos;
  }

  /// 按优先级与桌面模式解析最终生效的 User-Agent 与内容渲染模式
  ///
  /// 规则：
  /// 1. 若存在单标签覆盖 [tabPresetOverride]，优先按该覆盖解析（空自定义自动回退为系统默认）；
  /// 2. 否则按全局配置解析：全局为有效自定义 UA 时始终保留该 UA；全局为桌面预设时自动启用桌面渲染；
  ///    全局为系统默认或移动预设且 [desktopMode] 为真时，临时切换为桌面 Chrome UA 以确保桌面视图生效。
  static ResolvedBrowserUserAgent resolve({
    required String globalPreset,
    required String globalCustomUserAgent,
    String? tabPresetOverride,
    String? tabCustomUserAgentOverride,
    required bool desktopMode,
  }) {
    if (tabPresetOverride != null) {
      return _resolveTabOverride(
        tabPresetOverride: tabPresetOverride,
        tabCustomUserAgentOverride: tabCustomUserAgentOverride,
        desktopMode: desktopMode,
      );
    }

    final String preset = normalizePreset(globalPreset);
    final String customUa = sanitizeCustomUserAgent(globalCustomUserAgent);

    if (preset == presetCustom && customUa.isNotEmpty) {
      return ResolvedBrowserUserAgent(
        userAgent: customUa,
        preferDesktopContentMode: desktopMode,
        effectivePreset: presetCustom,
        isOverriddenByTab: false,
      );
    }

    // 全局未锁定自定义 UA 时，开启桌面版模式需保证发送到桌面级 UA
    if (desktopMode) {
      if (isDesktopPreset(preset)) {
        return ResolvedBrowserUserAgent(
          userAgent: presetTemplate(preset),
          preferDesktopContentMode: true,
          effectivePreset: preset,
          isOverriddenByTab: false,
        );
      }

      return const ResolvedBrowserUserAgent(
        userAgent: chromeDesktopUserAgent,
        preferDesktopContentMode: true,
        effectivePreset: presetChromeDesktop,
        isOverriddenByTab: false,
      );
    }

    if (preset == presetSystem || preset == presetCustom) {
      return const ResolvedBrowserUserAgent(
        userAgent: '',
        preferDesktopContentMode: false,
        effectivePreset: presetSystem,
        isOverriddenByTab: false,
      );
    }

    return ResolvedBrowserUserAgent(
      userAgent: presetTemplate(preset),
      preferDesktopContentMode: isDesktopPreset(preset),
      effectivePreset: preset,
      isOverriddenByTab: false,
    );
  }

  /// 解析工作台单标签显式设置的临时 UA 覆盖
  static ResolvedBrowserUserAgent _resolveTabOverride({
    required String tabPresetOverride,
    required String? tabCustomUserAgentOverride,
    required bool desktopMode,
  }) {
    final String preset = normalizePreset(tabPresetOverride);
    final String customUa = sanitizeCustomUserAgent(tabCustomUserAgentOverride);

    if (preset == presetCustom) {
      if (customUa.isNotEmpty) {
        return ResolvedBrowserUserAgent(
          userAgent: customUa,
          preferDesktopContentMode: desktopMode,
          effectivePreset: presetCustom,
          isOverriddenByTab: true,
        );
      }

      return ResolvedBrowserUserAgent(
        userAgent: desktopMode ? chromeDesktopUserAgent : '',
        preferDesktopContentMode: desktopMode,
        effectivePreset: presetSystem,
        isOverriddenByTab: true,
      );
    }

    if (preset == presetSystem) {
      return ResolvedBrowserUserAgent(
        userAgent: desktopMode ? chromeDesktopUserAgent : '',
        preferDesktopContentMode: desktopMode,
        effectivePreset: presetSystem,
        isOverriddenByTab: true,
      );
    }

    return ResolvedBrowserUserAgent(
      userAgent: presetTemplate(preset),
      preferDesktopContentMode: isDesktopPreset(preset),
      effectivePreset: preset,
      isOverriddenByTab: true,
    );
  }

  /// 返回预设对应的本地化展示名称
  static String resolvePresetLabel(String preset, AppLocalizations l10n) {
    switch (normalizePreset(preset)) {
      case presetChromeMobile:
        return l10n.browserUaPresetChromeMobile;
      case presetChromeDesktop:
        return l10n.browserUaPresetChromeDesktop;
      case presetSafariIos:
        return l10n.browserUaPresetSafariIos;
      case presetSafariMacos:
        return l10n.browserUaPresetSafariMacos;
      case presetCustom:
        return l10n.browserUaPresetCustom;
      case presetSystem:
      default:
        return l10n.browserUaPresetSystem;
    }
  }

  /// 返回预设对应的本地化说明或 UA 摘要文案
  static String resolvePresetDescription(
    String preset,
    AppLocalizations l10n,
  ) {
    switch (normalizePreset(preset)) {
      case presetChromeMobile:
        return l10n.browserUaPresetChromeMobileDesc;
      case presetChromeDesktop:
        return l10n.browserUaPresetChromeDesktopDesc;
      case presetSafariIos:
        return l10n.browserUaPresetSafariIosDesc;
      case presetSafariMacos:
        return l10n.browserUaPresetSafariMacosDesc;
      case presetCustom:
        return l10n.browserUaPresetCustomDesc;
      case presetSystem:
      default:
        return l10n.browserUaPresetSystemDesc;
    }
  }
}
