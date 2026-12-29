import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/core/web/webview_ad_blocker.dart';
import 'package:pi_cloud_app/data/models/app_settings.dart';

/// 按 `ContentBlocker` 触发规则模拟评估目标请求在指定顶层页面下是否命中拦截
bool _matchesContentBlockers({
  required List<ContentBlocker> blockers,
  required String requestUrl,
  String topLevelUrl = '',
}) {
  if (blockers.isEmpty || requestUrl.isEmpty) {
    return false;
  }

  for (final ContentBlocker blocker in blockers) {
    final ContentBlockerTrigger trigger = blocker.trigger;
    final List<String> unlessTopUrl = trigger.unlessTopUrl;
    if (topLevelUrl.isNotEmpty && unlessTopUrl.isNotEmpty) {
      final bool exempted = unlessTopUrl.any(
        (String prefix) =>
            topLevelUrl.toLowerCase().startsWith(prefix.toLowerCase()),
      );
      if (exempted) {
        continue;
      }
    }

    final RegExp regex = RegExp(
      trigger.urlFilter,
      caseSensitive: trigger.urlFilterIsCaseSensitive,
    );
    if (regex.hasMatch(requestUrl)) {
      return true;
    }
  }

  return false;
}

void main() {
  group('WebViewAdBlocker 规则匹配与白名单', () {
    test('精准拦截全球与国内广告及追踪请求，且不误杀常规自建面板地址', () {
      final List<ContentBlocker> blockers =
          WebViewAdBlocker.buildContentBlockers(enabled: true);
      expect(blockers.length, 4);

      const List<String> adUrls = <String>[
        'https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js',
        'https://googleads.g.doubleclick.net/pagead/ads?client=ca-pub-123',
        'https://pos.baidu.com/auto_dup?di=u123',
        'https://cpro.baidustatic.com/cpro/ui/cm.js',
        'https://hm.baidu.com/hm.js?abcdef',
        'https://www.googletagmanager.com/gtag/js?id=G-12345',
        'https://cdn.example.net/static/pagead/js/adsbygoogle.js?v=1',
        'https://www.itdog.cn/media/uploads/ads/slots/top_t1/2026/10/banner.gif',
      ];
      for (final String url in adUrls) {
        expect(
          _matchesContentBlockers(blockers: blockers, requestUrl: url),
          isTrue,
          reason: 'Expected ad/tracker URL to be blocked: $url',
        );
      }

      const List<String> safeUrls = <String>[
        'https://panel.example.com/admin/dashboard',
        'https://beszel.example.com/api/collections/systems/records',
        'https://www.itdog.cn/ping/',
        'https://www.itdog.cn/media/uploads/avatar/user.png',
        'https://example.com/address/download',
        'https://doubleclick-helper.example.org/app.js',
        'https://mybaidu.com/index.html',
      ];
      for (final String url in safeUrls) {
        expect(
          _matchesContentBlockers(blockers: blockers, requestUrl: url),
          isFalse,
          reason: 'Expected regular URL not to be blocked: $url',
        );
      }
    });

    test('总开关关闭或顶层站点在白名单中时不拦截请求', () {
      const String adUrl = 'https://pos.baidu.com/s?id=1';

      final List<ContentBlocker> disabledBlockers =
          WebViewAdBlocker.buildContentBlockers(enabled: false);
      expect(disabledBlockers, isEmpty);
      expect(
        _matchesContentBlockers(blockers: disabledBlockers, requestUrl: adUrl),
        isFalse,
      );

      final List<ContentBlocker> allowlistedBlockers =
          WebViewAdBlocker.buildContentBlockers(
            enabled: true,
            allowlistHosts: const <String>['itdog.cn'],
          );
      expect(
        _matchesContentBlockers(
          blockers: allowlistedBlockers,
          requestUrl: adUrl,
          topLevelUrl: 'https://www.itdog.cn/ping/',
        ),
        isFalse,
      );
      expect(
        _matchesContentBlockers(
          blockers: allowlistedBlockers,
          requestUrl: adUrl,
          topLevelUrl: 'https://ping.pe/',
        ),
        isTrue,
      );
    });

    test('白名单域名规范化、去重切换与 ContentBlocker 规则构建', () {
      final List<String> added = WebViewAdBlocker.toggleAllowlistHost(
        const <String>[],
        'https://WWW.ITDOG.CN/ping/',
      );
      expect(added, const <String>['itdog.cn']);
      expect(
        WebViewAdBlocker.isUrlAllowlisted('https://sub.itdog.cn/test', added),
        isTrue,
      );

      final List<String> removed = WebViewAdBlocker.toggleAllowlistHost(
        added,
        'www.itdog.cn',
      );
      expect(removed, isEmpty);

      expect(
        WebViewAdBlocker.buildContentBlockers(enabled: false),
        isEmpty,
      );

      final List<ContentBlocker> noAllowlistRules =
          WebViewAdBlocker.buildContentBlockers(enabled: true);
      expect(noAllowlistRules.length, 4);
      expect(noAllowlistRules.first.trigger.unlessTopUrl, isEmpty);

      final List<ContentBlocker> withAllowlistRules =
          WebViewAdBlocker.buildContentBlockers(
            enabled: true,
            allowlistHosts: const <String>['www.itdog.cn'],
          );
      expect(
        withAllowlistRules.first.trigger.unlessTopUrl,
        containsAll(<String>['https://itdog.cn', 'https://www.itdog.cn']),
      );
    });

    test('AppSettings 缺省反序列化默认开启广告屏蔽并正确读写白名单', () {
      final AppSettings legacy = AppSettings.fromJson(const <String, dynamic>{});
      expect(legacy.adBlockEnabled, isTrue);
      expect(legacy.adBlockAllowlist, isEmpty);

      final AppSettings configured = legacy.copyWith(
        adBlockEnabled: false,
        adBlockAllowlist: const <String>['WWW.Example.com', 'example.com', ''],
      );
      final AppSettings restored = AppSettings.fromJson(configured.toJson());
      expect(restored.adBlockEnabled, isFalse);
      expect(restored.adBlockAllowlist, const <String>['example.com']);
    });
  });
}
