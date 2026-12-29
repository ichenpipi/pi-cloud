import 'dart:io';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/logging/app_logger.dart';
import '../../core/platform/document_picker_channel.dart';
import '../../data/repositories/auth_repository.dart';

/// 工作台 WebView 文件下载与本地保存服务
///
/// 复用 WebView 共享 Cookie 拉取受保护文件并写入默认下载目录 `Download/PiCloud/`。
class WorkbenchDownloadService {
  /// 构造工作台下载服务
  WorkbenchDownloadService({
    required this._authRepository,
    this.timeout = const Duration(seconds: 15),
  });

  /// 认证仓库（用于读取同域会话 Cookie）
  final AuthRepository _authRepository;

  /// 连接超时时间
  final Duration timeout;

  /// 执行文件下载并保存至 `Download/PiCloud/`，返回已落盘文件描述（取消时返回 `null`）
  Future<SavedDownloadFile?> downloadToLocal(
    DownloadStartRequest request, {
    String? userAgent,
  }) async {
    final Uri targetUri = request.url;
    final HttpClient client = HttpClient();
    client.connectionTimeout = timeout;
    File? tempFile;

    try {
      // 1. 携带同域 WebView 会话 Cookie 发起下载请求
      final String cookieHeader = await _authRepository.buildCookieHeaderForUri(
        targetUri,
      );
      final HttpClientRequest httpReq = await client.getUrl(targetUri);
      if (cookieHeader.isNotEmpty) {
        httpReq.headers.set(HttpHeaders.cookieHeader, cookieHeader);
      }
      if (userAgent != null && userAgent.isNotEmpty) {
        httpReq.headers.set(HttpHeaders.userAgentHeader, userAgent);
      }

      final HttpClientResponse response = await httpReq.close().timeout(
        const Duration(seconds: 20),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('HTTP ${response.statusCode}', uri: targetUri);
      }

      // 2. 先流式落盘到临时缓存，再写入系统 Download/PiCloud 目录
      final Directory tempDir = await getTemporaryDirectory();
      final String rawName =
          request.suggestedFilename ??
          (targetUri.pathSegments.isNotEmpty
              ? targetUri.pathSegments.last
              : 'download_${DateTime.now().millisecondsSinceEpoch}');
      final String safeName = rawName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      tempFile = File(
        '${tempDir.path}${Platform.pathSeparator}web_${DateTime.now().microsecondsSinceEpoch}_$safeName',
      );
      final IOSink sink = tempFile.openWrite();
      try {
        await response.pipe(sink);
      } catch (_) {
        await sink.close();
        rethrow;
      }

      final String? requestMime = request.mimeType?.trim();
      final String resolvedMime =
          (requestMime != null && requestMime.isNotEmpty)
          ? requestMime
          : DocumentPickerChannel.inferMimeType(safeName);
      final SavedDownloadFile? saved =
          await DocumentPickerChannel.saveFileToDownloads(
            sourcePath: tempFile.path,
            fileName: safeName,
            mimeType: resolvedMime,
          );

      AppLogger.info(
        modulePath: 'features/workbench',
        className: 'WorkbenchDownloadService',
        methodName: 'downloadToLocal',
        message: 'Downloaded file from WebView.',
        params: <String, Object?>{
          'file': saved?.displayName ?? safeName,
          'savedPath': saved?.relativePath ?? '',
        },
      );
      return saved;
    } finally {
      client.close(force: true);
      if (tempFile != null && await tempFile.exists()) {
        await tempFile.delete();
      }
    }
  }
}
