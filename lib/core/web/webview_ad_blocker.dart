import 'dart:convert';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// 内置浏览器轻量广告与追踪屏蔽引擎
///
/// 基于 `flutter_inappwebview` 原生 `ContentBlocker` 分组合并正则实现低开销请求拦截，
/// 并配合页面加载完成后的轻量样式注入隐藏常见空白广告位；支持按站点域名放行白名单。
final class WebViewAdBlocker {
  /// 禁止实例化
  WebViewAdBlocker._();

  /// 注入页面内的广告位隐藏 `<style>` 元素唯一 ID
  static const String cosmeticStyleId = '__picloud_adblock_css__';

  /// 全球高频广告联盟与弹窗网络域名列表
  static const List<String> _globalAdDomains = <String>[
    'doubleclick.net',
    'googlesyndication.com',
    'googleadservices.com',
    'googletagservices.com',
    'adservice.google.com',
    'ads.google.com',
    'pagead2.googlesyndication.com',
    'tpc.googlesyndication.com',
    'amazon-adsystem.com',
    'criteo.com',
    'criteo.net',
    'taboola.com',
    'outbrain.com',
    'pubmatic.com',
    'openx.net',
    'rubiconproject.com',
    'adnxs.com',
    'adsrvr.org',
    'casalemedia.com',
    'adroll.com',
    'media.net',
    'mgid.com',
    'revcontent.com',
    'propellerads.com',
    'popads.net',
    'popcash.net',
    'exoclick.com',
    'adsterra.com',
    'smartadserver.com',
    'yieldmo.com',
    'sharethrough.com',
    '33across.com',
    'bidswitch.net',
    'lijit.com',
    'indexww.com',
    'moatads.com',
    'serving-sys.com',
    'carbonads.com',
    'carbonads.net',
    'buysellads.com',
    'ethicalads.io',
    'adsafeprotected.com',
    'advertising.com',
    'adform.net',
    'adcolony.com',
    'applovin.com',
    'unityads.unity3d.com',
    'vungle.com',
  ];

  /// 国内高频广告联盟与推广域名列表
  static const List<String> _cnAdDomains = <String>[
    'pos.baidu.com',
    'cpro.baidu.com',
    'cpro.baidustatic.com',
    'dup.baidustatic.com',
    'cbjs.baidu.com',
    'eclick.baidu.com',
    'union.baidu.com',
    'nsclick.baidu.com',
    'als.baidu.com',
    'mobads.baidu.com',
    'alimama.com',
    'tanx.com',
    'mmstat.com',
    'gdt.qq.com',
    'e.qq.com',
    'l.qq.com',
    'mi.gdt.qq.com',
    'pangle-global.com',
    'pangolin-sdk-toutiao.com',
    'pangolin-sdk-toutiao-b.com',
    'ad.toutiao.com',
    'mediav.com',
    'lu.sogou.com',
    'inte.sogoucdn.com',
    'theta.sogoucdn.com',
    'jddebug.com',
    'ads.weibo.com',
    'biz.weibo.com',
    'ad.360in.com',
    'lianmeng.360.cn',
  ];

  /// 常见第三方统计分析与追踪脚本域名列表
  static const List<String> _trackerDomains = <String>[
    'google-analytics.com',
    'analytics.google.com',
    'googletagmanager.com',
    'hotjar.com',
    'hotjar.io',
    'clarity.ms',
    'mixpanel.com',
    'segment.io',
    'segment.com',
    'scorecardresearch.com',
    'quantserve.com',
    'demdex.net',
    'krxd.net',
    'omtrdc.net',
    'bluekai.com',
    'tapad.com',
    'hm.baidu.com',
    'hmcdn.baidu.com',
    'umeng.com',
    'cnzz.com',
    '51.la',
    '51yes.com',
    'tongji.linezing.com',
    'beacon.qq.com',
    'pingjs.qq.com',
    'tajs.qq.com',
    'sensorsdata.cn',
    'growingio.com',
    'matomo.cloud',
    'fullstory.com',
    'mouseflow.com',
    'crazyegg.com',
    'clarity.microsoft.com',
  ];

  /// 高置信度广告脚本与素材目录匹配模式（避免宽泛关键词误杀业务页面）
  static const String _adPathPattern =
      r'^https?://[^/]+/(.*/)?((pagead/js/adsbygoogle\.js|pagead/show_ads\.js|tag/js/gpt\.js)([/?#].*)?|(adsense/domains/|adservice/google/|uploads/ads/).*)$';

  /// 常见第三方与自托管广告容器的轻量 CSS 隐藏规则
  static const String _cosmeticHideCss =
      'ins.adsbygoogle,'
      '.adsbygoogle,'
      '.google-auto-placed,'
      '[id^="google_ads_iframe"],'
      '[id^="div-gpt-ad"],'
      '[data-ad-slot],'
      '[data-ad-client],'
      'iframe[src*="doubleclick.net"],'
      'iframe[src*="googlesyndication.com"],'
      'iframe[src*="googleadservices.com"],'
      'iframe[src*="pos.baidu.com"],'
      'iframe[src*="cpro.baidu.com"],'
      'iframe[src*="cpro.baidustatic.com"],'
      'iframe[src*="tanx.com"],'
      'iframe[src*="gdt.qq.com"],'
      '.gg_link,'
      '.ad_tip,'
      'a:has(> .ad_tip),'
      '.top-ad-skeleton,'
      '.lantern_left,'
      '.lantern_right,'
      '[class*="-ad-card"],'
      '[class*="-ad-slot"],'
      '[class*="-ad-grid"],'
      '[class*="-ad-wrap"],'
      '[class*="-ad-banner"],'
      '[class*="-ad-box"],'
      '[class*="ad_box"],'
      '[class*="ad_wrap"],'
      '[class*="ad-slot"],'
      'a[target\$="_blank"]:has(> img[src*="/uploads/ads/"]),'
      '.ad-banner,'
      '.ad-container,'
      '.ad-wrapper,'
      '.adsbox,'
      '#ad_box,'
      '#ads_wrapper'
      ' { display: none !important; visibility: hidden !important; height: 0 !important; min-height: 0 !important; margin: 0 !important; padding: 0 !important; }';

  /// 内部规则构建复用的完整 URL 拦截正则列表
  static final List<String> _urlFilterPatterns = <String>[
    _buildDomainGroupPattern(_globalAdDomains),
    _buildDomainGroupPattern(_cnAdDomains),
    _buildDomainGroupPattern(_trackerDomains),
    _adPathPattern,
  ];

  /// 将一组域名拼装为适配 Java `Matcher.matches()` 的全字符串分组正则
  static String _buildDomainGroupPattern(List<String> domains) {
    final String escaped = domains.map(RegExp.escape).join('|');
    return '^https?://([a-z0-9-]+\\.)*($escaped)(:[0-9]+)?(/.*)?\$';
  }

  /// 从 URL 提取规范化后的小写主机名（仅支持 `http`/`https`，无效时返回空串）
  static String extractHost(String rawUrl) {
    final Uri? uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return '';
    }

    return normalizeHost(uri.host);
  }

  /// 规范化单个白名单域名（去首尾空白、协议头、尾部斜杠并转小写）
  static String normalizeHost(String rawHost) {
    String cleaned = rawHost.trim().toLowerCase();
    if (cleaned.isEmpty) {
      return '';
    }

    if (cleaned.contains('://')) {
      final Uri? parsed = Uri.tryParse(cleaned);
      cleaned = parsed?.host.trim().toLowerCase() ?? '';
    } else {
      final int slashIdx = cleaned.indexOf('/');
      if (slashIdx >= 0) {
        cleaned = cleaned.substring(0, slashIdx);
      }
      final int colonIdx = cleaned.indexOf(':');
      if (colonIdx >= 0) {
        cleaned = cleaned.substring(0, colonIdx);
      }
    }

    if (cleaned.startsWith('www.') && cleaned.length > 4) {
      cleaned = cleaned.substring(4);
    }

    return cleaned;
  }

  /// 规范化并去重排序站点白名单列表
  static List<String> normalizeAllowlist(Iterable<String> rawHosts) {
    final Set<String> normalized = <String>{};
    for (final String raw in rawHosts) {
      final String host = normalizeHost(raw);
      if (host.isNotEmpty) {
        normalized.add(host);
      }
    }

    final List<String> sorted = normalized.toList()..sort();
    return List<String>.unmodifiable(sorted);
  }

  /// 判断指定页面 URL 所属站点是否已加入广告屏蔽白名单
  static bool isUrlAllowlisted(String rawUrl, List<String> allowlistHosts) {
    final String host = extractHost(rawUrl);
    if (host.isEmpty || allowlistHosts.isEmpty) {
      return false;
    }

    for (final String rawAllowed in allowlistHosts) {
      final String allowed = normalizeHost(rawAllowed);
      if (allowed.isEmpty) {
        continue;
      }

      if (host == allowed || host.endsWith('.$allowed')) {
        return true;
      }
    }

    return false;
  }

  /// 切换指定主机在白名单中的放行状态并返回新的不可变列表
  static List<String> toggleAllowlistHost(
    List<String> currentAllowlist,
    String rawHost,
  ) {
    final String target = normalizeHost(rawHost);
    if (target.isEmpty) {
      return normalizeAllowlist(currentAllowlist);
    }

    final Set<String> next = <String>{
      for (final String item in currentAllowlist)
        if (normalizeHost(item).isNotEmpty) normalizeHost(item),
    };
    if (next.contains(target)) {
      next.remove(target);
    } else {
      next.add(target);
    }

    final List<String> sorted = next.toList()..sort();
    return List<String>.unmodifiable(sorted);
  }

  /// 为 `InAppWebViewSettings` 构建原生 `ContentBlocker` 规则列表
  ///
  /// 仅当 [allowlistHosts] 非空时附加 `unlessTopUrl`，避免空列表触发不必要的顶层 URL 同步查询。
  static List<ContentBlocker> buildContentBlockers({
    required bool enabled,
    List<String> allowlistHosts = const <String>[],
  }) {
    if (!enabled) {
      return const <ContentBlocker>[];
    }

    final List<String> normalizedHosts = normalizeAllowlist(allowlistHosts);
    final List<String> unlessTopUrls = normalizedHosts.isEmpty
        ? const <String>[]
        : <String>[
            for (final String host in normalizedHosts) ...<String>[
              'https://$host',
              'http://$host',
              'https://www.$host',
              'http://www.$host',
            ],
          ];

    return _urlFilterPatterns
        .map(
          (String pattern) => ContentBlocker(
            trigger: ContentBlockerTrigger(
              urlFilter: pattern,
              urlFilterIsCaseSensitive: false,
              unlessTopUrl: unlessTopUrls,
            ),
            action: ContentBlockerAction(type: ContentBlockerActionType.BLOCK),
          ),
        )
        .toList(growable: false);
  }

  /// 在页面加载完成后按开关与白名单状态注入或移除广告位隐藏样式
  static Future<void> applyCosmeticCss(
    InAppWebViewController controller, {
    required bool enabled,
    required String currentUrl,
    List<String> allowlistHosts = const <String>[],
  }) async {
    final bool shouldHide =
        enabled && !isUrlAllowlisted(currentUrl, allowlistHosts);

    try {
      if (shouldHide) {
        final String escapedCss = jsonEncode(_cosmeticHideCss);
        await controller.evaluateJavascript(
          source:
              '''
(function() {
  var root = document.documentElement || document.head;
  if (!root) {
    return;
  }
  var el = document.getElementById('$cosmeticStyleId');
  if (!el) {
    el = document.createElement('style');
    el.id = '$cosmeticStyleId';
    el.textContent = $escapedCss;
    root.appendChild(el);
  }
})();
''',
        );
      } else {
        await controller.evaluateJavascript(
          source:
              '''
(function() {
  var el = document.getElementById('$cosmeticStyleId');
  if (el && el.parentNode) {
    el.parentNode.removeChild(el);
  }
})();
''',
        );
      }
    } catch (_) {
      // 页面跳转中或非 HTML 文档（如纯文本/错误页）忽略样式注入异常
    }
  }
}
