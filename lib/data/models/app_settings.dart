import 'package:material_ui/material_ui.dart';

import '../../core/web/webview_ad_blocker.dart';
import '../../core/web/webview_user_agent.dart';

/// 应用全局设置模型
///
/// 保存安全锁策略、监控 Hub 地址、防偷窥开关、内置浏览器广告屏蔽与 User-Agent、语言、主题偏好与终端显示设置。
class AppSettings {
  /// 构造应用设置对象
  const AppSettings({
    this.biometricLockEnabled = false,
    this.lockTimeoutSeconds = 60,
    this.privacyScreenEnabled = false,
    this.beszelHubUrl = '',
    this.beszelAuthPortalUrl = '',
    this.themeMode = ThemeMode.system,
    this.themeSeedColor = 0xFF0F766E,
    this.maxActiveTabs = 6,
    this.terminalThemeId = 'obsidian',
    this.sshKeepAliveEnabled = false,
    this.localeCode = 'system',
    this.reduceMotion = false,
    this.monitorAutoRefreshSeconds = monitorRealtimeSeconds,
    this.adBlockEnabled = true,
    this.adBlockAllowlist = const <String>[],
    this.browserUserAgentPreset = WebViewUserAgent.presetSystem,
    this.browserCustomUserAgent = '',
  });

  /// 监控实时流模式标识值（单位：秒，表示通过 SSE 订阅 1 秒级实时推送）
  static const int monitorRealtimeSeconds = 1;

  /// 监控自动刷新允许的间隔集合（单位：秒，`0` 表示关闭，`1` 表示 1 秒级实时流）
  static const Set<int> supportedMonitorAutoRefreshSeconds = <int>{
    0,
    monitorRealtimeSeconds,
    10,
    30,
    60,
  };

  /// 规范化监控自动刷新间隔（非预设取值回退为 [fallback]）
  static int normalizeMonitorAutoRefreshSeconds(
    int? rawSeconds, {
    int fallback = monitorRealtimeSeconds,
  }) {
    if (rawSeconds != null &&
        supportedMonitorAutoRefreshSeconds.contains(rawSeconds)) {
      return rawSeconds;
    }

    return fallback;
  }

  /// 从 JSON 映射表反序列化应用设置
  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final String rawTheme = (json['themeMode'] as String?) ?? 'system';
    final ThemeMode parsedTheme;
    if (rawTheme == 'light') {
      parsedTheme = ThemeMode.light;
    } else if (rawTheme == 'dark') {
      parsedTheme = ThemeMode.dark;
    } else {
      parsedTheme = ThemeMode.system;
    }

    final String rawLocale = (json['localeCode'] as String?) ?? 'system';
    final String parsedLocale;
    if (rawLocale == 'zh' || rawLocale == 'en') {
      parsedLocale = rawLocale;
    } else {
      parsedLocale = 'system';
    }

    final Object? rawAllowlist = json['adBlockAllowlist'];
    final List<String> parsedAllowlist = rawAllowlist is List<dynamic>
        ? WebViewAdBlocker.normalizeAllowlist(
            rawAllowlist.whereType<String>(),
          )
        : const <String>[];
    final String parsedUaPreset = WebViewUserAgent.normalizePreset(
      json['browserUserAgentPreset'] as String?,
    );
    final String parsedCustomUa = WebViewUserAgent.sanitizeCustomUserAgent(
      json['browserCustomUserAgent'] as String?,
    );

    final int resolvedMonitorRefresh = normalizeMonitorAutoRefreshSeconds(
      json['monitorAutoRefreshSeconds'] as int?,
    );

    return AppSettings(
      biometricLockEnabled: (json['biometricLockEnabled'] as bool?) ?? false,
      lockTimeoutSeconds: (json['lockTimeoutSeconds'] as int?) ?? 60,
      privacyScreenEnabled: (json['privacyScreenEnabled'] as bool?) ?? false,
      beszelHubUrl: (json['beszelHubUrl'] as String?) ?? '',
      beszelAuthPortalUrl: (json['beszelAuthPortalUrl'] as String?) ?? '',
      themeMode: parsedTheme,
      themeSeedColor: (json['themeSeedColor'] as int?) ?? 0xFF0F766E,
      maxActiveTabs: (json['maxActiveTabs'] as int?) ?? 6,
      terminalThemeId: (json['terminalThemeId'] as String?) ?? 'obsidian',
      sshKeepAliveEnabled: (json['sshKeepAliveEnabled'] as bool?) ?? false,
      localeCode: parsedLocale,
      reduceMotion: (json['reduceMotion'] as bool?) ?? false,
      monitorAutoRefreshSeconds: resolvedMonitorRefresh,
      adBlockEnabled: (json['adBlockEnabled'] as bool?) ?? true,
      adBlockAllowlist: parsedAllowlist,
      browserUserAgentPreset: parsedUaPreset,
      browserCustomUserAgent: parsedCustomUa,
    );
  }

  /// 是否启用指纹/面容或设备锁屏保护
  final bool biometricLockEnabled;

  /// 退至后台超过该秒数后重新触发锁定（0 表示切后台即锁定）
  final int lockTimeoutSeconds;

  /// 是否启用 Android `FLAG_SECURE` 防截屏与多任务隐私保护
  final bool privacyScreenEnabled;

  /// Beszel 监控中心根地址
  final String beszelHubUrl;

  /// Beszel 对应的登录门户地址
  final String beszelAuthPortalUrl;

  /// 应用浅色/深色主题模式
  final ThemeMode themeMode;

  /// 应用主题种子色 ARGB 值
  final int themeSeedColor;

  /// 工作台允许同时保活的最大标签数量
  final int maxActiveTabs;

  /// 终端配色预设标识
  final String terminalThemeId;

  /// 是否启用 Android 前台常驻通知保持 SSH 活跃连接
  final bool sshKeepAliveEnabled;

  /// 应用界面语言编码（`system` 跟随系统、`zh` 简体中文、`en` 英语）
  final String localeCode;

  /// 是否关闭页面转场与界面过渡动画以提升响应速度
  final bool reduceMotion;

  /// 监控页自动刷新策略（`0` 表示关闭，`1` 表示 1 秒实时流，`10` / `30` / `60` 表示 HTTP 轮询秒数）
  final int monitorAutoRefreshSeconds;

  /// 是否启用内置浏览器广告与追踪屏蔽
  final bool adBlockEnabled;

  /// 内置浏览器广告屏蔽放行站点域名白名单（已规范化小写去重）
  final List<String> adBlockAllowlist;

  /// 内置浏览器全局 User-Agent 预设标识（取值见 [WebViewUserAgent.supportedPresets]）
  final String browserUserAgentPreset;

  /// 内置浏览器全局自定义 User-Agent 文本（仅在预设为 [WebViewUserAgent.presetCustom] 时生效）
  final String browserCustomUserAgent;

  /// 序列化为 JSON 映射表
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'biometricLockEnabled': biometricLockEnabled,
      'lockTimeoutSeconds': lockTimeoutSeconds,
      'privacyScreenEnabled': privacyScreenEnabled,
      'beszelHubUrl': beszelHubUrl,
      'beszelAuthPortalUrl': beszelAuthPortalUrl,
      'themeMode': themeMode.name,
      'themeSeedColor': themeSeedColor,
      'maxActiveTabs': maxActiveTabs,
      'terminalThemeId': terminalThemeId,
      'sshKeepAliveEnabled': sshKeepAliveEnabled,
      'localeCode': localeCode,
      'reduceMotion': reduceMotion,
      'monitorAutoRefreshSeconds': monitorAutoRefreshSeconds,
      'adBlockEnabled': adBlockEnabled,
      'adBlockAllowlist': adBlockAllowlist,
      'browserUserAgentPreset': browserUserAgentPreset,
      'browserCustomUserAgent': browserCustomUserAgent,
    };
  }

  /// 返回修改指定字段后的副本
  AppSettings copyWith({
    bool? biometricLockEnabled,
    int? lockTimeoutSeconds,
    bool? privacyScreenEnabled,
    String? beszelHubUrl,
    String? beszelAuthPortalUrl,
    ThemeMode? themeMode,
    int? themeSeedColor,
    int? maxActiveTabs,
    String? terminalThemeId,
    bool? sshKeepAliveEnabled,
    String? localeCode,
    bool? reduceMotion,
    int? monitorAutoRefreshSeconds,
    bool? adBlockEnabled,
    List<String>? adBlockAllowlist,
    String? browserUserAgentPreset,
    String? browserCustomUserAgent,
  }) {
    return AppSettings(
      biometricLockEnabled: biometricLockEnabled ?? this.biometricLockEnabled,
      lockTimeoutSeconds: lockTimeoutSeconds ?? this.lockTimeoutSeconds,
      privacyScreenEnabled: privacyScreenEnabled ?? this.privacyScreenEnabled,
      beszelHubUrl: beszelHubUrl ?? this.beszelHubUrl,
      beszelAuthPortalUrl: beszelAuthPortalUrl ?? this.beszelAuthPortalUrl,
      themeMode: themeMode ?? this.themeMode,
      themeSeedColor: themeSeedColor ?? this.themeSeedColor,
      maxActiveTabs: maxActiveTabs ?? this.maxActiveTabs,
      terminalThemeId: terminalThemeId ?? this.terminalThemeId,
      sshKeepAliveEnabled: sshKeepAliveEnabled ?? this.sshKeepAliveEnabled,
      localeCode: localeCode ?? this.localeCode,
      reduceMotion: reduceMotion ?? this.reduceMotion,
      monitorAutoRefreshSeconds:
          monitorAutoRefreshSeconds ?? this.monitorAutoRefreshSeconds,
      adBlockEnabled: adBlockEnabled ?? this.adBlockEnabled,
      adBlockAllowlist: adBlockAllowlist != null
          ? WebViewAdBlocker.normalizeAllowlist(adBlockAllowlist)
          : this.adBlockAllowlist,
      browserUserAgentPreset: browserUserAgentPreset != null
          ? WebViewUserAgent.normalizePreset(browserUserAgentPreset)
          : this.browserUserAgentPreset,
      browserCustomUserAgent: browserCustomUserAgent != null
          ? WebViewUserAgent.sanitizeCustomUserAgent(browserCustomUserAgent)
          : this.browserCustomUserAgent,
    );
  }
}
