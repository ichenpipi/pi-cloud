import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/core/web/webview_user_agent.dart';
import 'package:pi_cloud_app/features/workbench/workbench_controller.dart';

void main() {
  group('WebViewUserAgent 预设规范化与文本清洗', () {
    test('合法预设保持原样，空值或未知取值安全回退 system', () {
      for (final String preset in WebViewUserAgent.supportedPresets) {
        expect(WebViewUserAgent.normalizePreset(preset), preset);
      }

      expect(
        WebViewUserAgent.normalizePreset('  chrome_mobile  '),
        WebViewUserAgent.presetChromeMobile,
      );
      expect(
        WebViewUserAgent.normalizePreset(null),
        WebViewUserAgent.presetSystem,
      );
      expect(
        WebViewUserAgent.normalizePreset('unknown_browser'),
        WebViewUserAgent.presetSystem,
      );
    });

    test('自定义 UA 会剔除换行与控制字符并截断超长文本', () {
      expect(
        WebViewUserAgent.sanitizeCustomUserAgent(
          '  MyBrowser/1.0\r\nX-Injected: 1\t\x00  ',
        ),
        'MyBrowser/1.0 X-Injected: 1',
      );

      final String oversized = 'A' * 600;
      final String sanitized = WebViewUserAgent.sanitizeCustomUserAgent(
        oversized,
      );
      expect(sanitized.length, WebViewUserAgent.maxCustomLength);
    });
  });

  group('WebViewUserAgent 优先级与桌面版协同解析', () {
    test('系统默认预设在移动/桌面模式下分别回落空 UA 与桌面 Chrome', () {
      final ResolvedBrowserUserAgent mobile = WebViewUserAgent.resolve(
        globalPreset: WebViewUserAgent.presetSystem,
        globalCustomUserAgent: '',
        desktopMode: false,
      );
      expect(mobile.userAgent, isEmpty);
      expect(mobile.preferDesktopContentMode, isFalse);
      expect(mobile.effectivePreset, WebViewUserAgent.presetSystem);
      expect(mobile.isOverriddenByTab, isFalse);

      final ResolvedBrowserUserAgent desktop = WebViewUserAgent.resolve(
        globalPreset: WebViewUserAgent.presetSystem,
        globalCustomUserAgent: '',
        desktopMode: true,
      );
      expect(desktop.userAgent, WebViewUserAgent.chromeDesktopUserAgent);
      expect(desktop.preferDesktopContentMode, isTrue);
      expect(desktop.effectivePreset, WebViewUserAgent.presetChromeDesktop);
    });

    test('全局 Chrome 移动版去除 wv 标识，但标签开启桌面版时仍切换为桌面 Chrome', () {
      final ResolvedBrowserUserAgent mobile = WebViewUserAgent.resolve(
        globalPreset: WebViewUserAgent.presetChromeMobile,
        globalCustomUserAgent: '',
        desktopMode: false,
      );
      expect(mobile.userAgent, WebViewUserAgent.chromeMobileUserAgent);
      expect(mobile.userAgent.contains('; wv'), isFalse);
      expect(mobile.preferDesktopContentMode, isFalse);

      final ResolvedBrowserUserAgent desktop = WebViewUserAgent.resolve(
        globalPreset: WebViewUserAgent.presetChromeMobile,
        globalCustomUserAgent: '',
        desktopMode: true,
      );
      expect(desktop.userAgent, WebViewUserAgent.chromeDesktopUserAgent);
      expect(desktop.preferDesktopContentMode, isTrue);
    });

    test('全局桌面预设自动启用桌面内容模式', () {
      final ResolvedBrowserUserAgent resolved = WebViewUserAgent.resolve(
        globalPreset: WebViewUserAgent.presetSafariMacos,
        globalCustomUserAgent: '',
        desktopMode: false,
      );
      expect(resolved.userAgent, WebViewUserAgent.safariMacosUserAgent);
      expect(resolved.preferDesktopContentMode, isTrue);
      expect(resolved.effectivePreset, WebViewUserAgent.presetSafariMacos);
    });

    test('全局自定义 UA 非空时在移动/桌面模式下均保留，空字符串时回退系统默认', () {
      const String customUa = 'PiCloudCustom/2.0 (Ops)';
      final ResolvedBrowserUserAgent active = WebViewUserAgent.resolve(
        globalPreset: WebViewUserAgent.presetCustom,
        globalCustomUserAgent: customUa,
        desktopMode: true,
      );
      expect(active.userAgent, customUa);
      expect(active.preferDesktopContentMode, isTrue);
      expect(active.effectivePreset, WebViewUserAgent.presetCustom);

      final ResolvedBrowserUserAgent emptyFallback = WebViewUserAgent.resolve(
        globalPreset: WebViewUserAgent.presetCustom,
        globalCustomUserAgent: '   ',
        desktopMode: false,
      );
      expect(emptyFallback.userAgent, isEmpty);
      expect(emptyFallback.effectivePreset, WebViewUserAgent.presetSystem);
    });

    test('单标签覆盖优先于全局设置，且固定移动预设可覆盖桌面模式', () {
      final ResolvedBrowserUserAgent overrideIos = WebViewUserAgent.resolve(
        globalPreset: WebViewUserAgent.presetCustom,
        globalCustomUserAgent: 'GlobalCustom/1.0',
        tabPresetOverride: WebViewUserAgent.presetSafariIos,
        tabCustomUserAgentOverride: '',
        desktopMode: true,
      );
      expect(overrideIos.userAgent, WebViewUserAgent.safariIosUserAgent);
      expect(overrideIos.preferDesktopContentMode, isFalse);
      expect(overrideIos.isOverriddenByTab, isTrue);

      final ResolvedBrowserUserAgent overrideCustom = WebViewUserAgent.resolve(
        globalPreset: WebViewUserAgent.presetChromeMobile,
        globalCustomUserAgent: '',
        tabPresetOverride: WebViewUserAgent.presetCustom,
        tabCustomUserAgentOverride: 'TabCustom/9.9',
        desktopMode: false,
      );
      expect(overrideCustom.userAgent, 'TabCustom/9.9');
      expect(overrideCustom.preferDesktopContentMode, isFalse);
      expect(overrideCustom.isOverriddenByTab, isTrue);
    });
  });

  group('WorkbenchTab 单标签 UA 覆盖状态转换', () {
    test('copyWith 支持设置与显式清除单标签覆盖', () {
      final WorkbenchTab tab = WorkbenchTab(
        id: 'tab_1',
        title: 'Demo',
        initialUrl: 'https://example.com',
        currentUrl: 'https://example.com',
        lastAccessedAt: DateTime(2026, 12, 8),
      );
      expect(tab.hasUserAgentOverride, isFalse);

      final WorkbenchTab overridden = tab.copyWith(
        userAgentPresetOverride: WebViewUserAgent.presetCustom,
        userAgentCustomOverride: 'CustomAgent/1.0',
      );
      expect(overridden.hasUserAgentOverride, isTrue);
      expect(overridden.userAgentCustomOverride, 'CustomAgent/1.0');

      final WorkbenchTab restored = overridden.copyWith(
        clearUserAgentOverride: true,
      );
      expect(restored.hasUserAgentOverride, isFalse);
      expect(restored.userAgentPresetOverride, isNull);
      expect(restored.userAgentCustomOverride, isEmpty);
    });
  });
}
