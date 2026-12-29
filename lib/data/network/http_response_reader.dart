import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// 带体积上限与超时保护的 HTTP 响应体读取工具
final class HttpResponseReader {
  /// 禁止实例化
  HttpResponseReader._();

  /// 默认单次文本响应体最大允许字节数（2 MB）
  static const int defaultMaxBytes = 2 * 1024 * 1024;

  /// 流式读取 [HttpClientResponse] 正文并解码为 UTF-8 字符串，超出 [maxBytes] 时立即中止并抛错
  static Future<String> readUtf8Body(
    HttpClientResponse response, {
    required Duration timeout,
    int maxBytes = defaultMaxBytes,
    bool allowMalformed = false,
  }) async {
    final List<int> bytes = <int>[];

    // 逐块读取响应流并执行严格字节上限保护
    await for (final List<int> chunk in response.timeout(timeout)) {
      if (bytes.length + chunk.length > maxBytes) {
        throw const FormatException('HTTP response payload exceeds size limit');
      }

      bytes.addAll(chunk);
    }

    return utf8.decode(bytes, allowMalformed: allowMalformed);
  }
}
