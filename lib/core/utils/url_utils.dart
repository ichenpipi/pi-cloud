import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_l10n.dart';
import '../logging/app_logger.dart';

/// URL 比对与外部浏览器拉起工具
final class UrlUtils {
  /// 禁止实例化
  UrlUtils._();

  /// 判断两个 URL 是否指向同一协议、主机与端口
  ///
  /// 忽略大小写、末尾斜杠与路径差异，用于准确匹配认证门户与监控源。
  static bool isSameOrigin(String? a, String? b) {
    if (a == null || b == null) {
      return false;
    }

    final Uri? uriA = Uri.tryParse(a.trim());
    final Uri? uriB = Uri.tryParse(b.trim());
    if (uriA == null || uriB == null) {
      return false;
    }

    if (uriA.scheme.isEmpty || uriB.scheme.isEmpty) {
      return false;
    }

    if (uriA.host.isEmpty || uriB.host.isEmpty) {
      return false;
    }

    return uriA.scheme.toLowerCase() == uriB.scheme.toLowerCase() &&
        uriA.host.toLowerCase() == uriB.host.toLowerCase() &&
        uriA.port == uriB.port;
  }

  /// 提取用于界面展示的主机名；解析失败时回退原文本
  static String extractDisplayHost(String rawUrl) {
    final Uri? parsed = Uri.tryParse(rawUrl.trim());
    if (parsed != null && parsed.host.isNotEmpty) {
      return parsed.host;
    }

    return rawUrl.trim();
  }

  /// 移除协议前缀与尾部斜杠，返回适合标签副标题展示的紧凑地址文本
  static String stripSchemeAndTrailingSlash(String rawUrl) {
    final String stripped = rawUrl
        .trim()
        .replaceFirst(RegExp(r'^https?://'), '')
        .replaceAll(RegExp(r'/$'), '');
    return stripped.isEmpty ? rawUrl.trim() : stripped;
  }

  /// 校验文本是否为包含非空主机的合法 `http` 或 `https` 地址
  static bool isValidHttpUrl(String rawUrl) {
    final Uri? uri = Uri.tryParse(rawUrl.trim());
    if (uri == null) {
      return false;
    }

    final String scheme = uri.scheme.toLowerCase();
    return (scheme == 'http' || scheme == 'https') && uri.host.isNotEmpty;
  }

  /// 调用系统外部浏览器打开 URL，失败时通过 [SnackBar] 提示用户
  static Future<bool> launchExternalUrl(
    BuildContext context,
    String rawUrl,
  ) async {
    // 校验 URI 格式与协议头完整性
    final Uri? uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || !uri.hasScheme) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.urlInvalidFormat(rawUrl))),
        );
      }
      return false;
    }

    // 捕获平台通道异常并在失败时反馈可读提示
    bool launched = false;
    try {
      launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
    } catch (error) {
      AppLogger.warn(
        modulePath: 'core/utils',
        className: 'UrlUtils',
        methodName: 'launchExternalUrl',
        message: 'Failed to launch external URL.',
        params: <String, Object?>{'scheme': uri.scheme, 'error': error},
      );
      launched = false;
    }

    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.urlOpenExternalFailed(rawUrl))),
      );
    }

    return launched;
  }
}
