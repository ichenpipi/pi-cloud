import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../logging/app_logger.dart';

/// 内置 WebView 轻量强制暗色 CSS 注入工具
///
/// 通过滤镜反相并还原媒体元素色相，补足不响应系统暗色算法的传统管理面板。
final class WebViewForceDark {
  /// 禁止实例化
  WebViewForceDark._();

  /// 注入样式表节点 DOM ID
  static const String _styleId = '__picloud_force_dark__';

  /// 注入或移除强制暗色样式，吞吐页面跳转期间瞬态 JS 评估异常并记录告警日志
  static Future<void> apply(
    InAppWebViewController controller, {
    required bool enabled,
  }) async {
    final String script = enabled
        ? '''
(function() {
  var el = document.getElementById('$_styleId');
  if (!el) {
    el = document.createElement('style');
    el.id = '$_styleId';
    el.textContent = 'html { filter: invert(0.92) hue-rotate(180deg) !important; background: #111 !important; } img, video, picture, canvas, svg { filter: invert(1) hue-rotate(180deg) !important; }';
    (document.head || document.documentElement).appendChild(el);
  }
})();
'''
        : '''
(function() {
  var el = document.getElementById('$_styleId');
  if (el && el.parentNode) {
    el.parentNode.removeChild(el);
  }
})();
''';

    try {
      await controller.evaluateJavascript(source: script);
    } catch (error) {
      AppLogger.warn(
        modulePath: 'core/web',
        className: 'WebViewForceDark',
        methodName: 'apply',
        message: 'Failed to inject force-dark CSS into WebView.',
        params: <String, Object?>{
          'enabled': enabled,
          'error': error.toString(),
        },
      );
    }
  }
}
