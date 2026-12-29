import 'dart:io';

import 'package:flutter/services.dart';

import '../logging/app_logger.dart';

/// 原生文件选择器拷贝到临时缓存后的本地文件描述
class PickedCacheFile {
  /// 构造缓存文件描述
  const PickedCacheFile({
    required this.path,
    required this.name,
    required this.size,
  });

  /// 应用缓存目录下的临时文件绝对路径（调用方上传完毕后应删除）
  final String path;

  /// 原始文件展示名（已过滤非法路径字符）
  final String name;

  /// 文件字节大小
  final int size;
}

/// 已写入系统下载目录（默认 `Download/PiCloud`）的导出或下载文件描述
class SavedDownloadFile {
  /// 构造已保存下载文件描述
  const SavedDownloadFile({
    required this.displayName,
    required this.relativePath,
    required this.uri,
    required this.mimeType,
  });

  /// 最终落盘展示文件名（系统自动去重后的实际名称）
  final String displayName;

  /// 面向用户展示的相对保存路径（如 `Download/PiCloud/pi-cloud-profile.json`）
  final String relativePath;

  /// 系统内容提供者 URI（`content://...`，可直接用于系统分享）
  final String uri;

  /// 文件 MIME 类型
  final String mimeType;
}

/// Android 原生文档选择与默认下载目录（`Download/PiCloud`）保存通道
///
/// 通过系统 Storage Access Framework（`ACTION_OPEN_DOCUMENT`）读取 JSON 备份、SSH 私钥
/// 或流式拷贝 SFTP 上传文件，并通过 `MediaStore.Downloads`（Android 10+）与 SAF 回退
/// 将应用下载与导出文件统一保存至 `Download/PiCloud/`。
final class DocumentPickerChannel {
  /// 禁止实例化
  DocumentPickerChannel._();

  /// 应用默认下载与导出子目录相对路径
  static const String defaultDownloadsSubdir = 'Download/PiCloud';

  /// 与 Android 原生层约定的文档选择与保存 MethodChannel 名称
  static const MethodChannel _channel = MethodChannel(
    'com.ichenpipi.picloud/document_picker',
  );

  /// 常见扩展名与 MIME 类型映射表（仅收录与系统扩展名一一对应的类型，避免 MediaStore 自动追加 `.txt`）
  static const Map<String, String> _extensionMimeTypes = <String, String>{
    '.json': 'application/json',
    '.txt': 'text/plain',
    '.csv': 'text/csv',
    '.pdf': 'application/pdf',
    '.png': 'image/png',
    '.jpg': 'image/jpeg',
    '.jpeg': 'image/jpeg',
    '.webp': 'image/webp',
    '.gif': 'image/gif',
    '.zip': 'application/zip',
    '.gz': 'application/gzip',
    '.tar': 'application/x-tar',
    '.apk': 'application/vnd.android.package-archive',
  };

  /// 根据文件名扩展名推断 MIME 类型，未命中时回退 `application/octet-stream`
  static String inferMimeType(String fileName) {
    final String lower = fileName.trim().toLowerCase();
    final int dotIndex = lower.lastIndexOf('.');
    if (dotIndex < 0 || dotIndex >= lower.length - 1) {
      return 'application/octet-stream';
    }

    final String ext = lower.substring(dotIndex);
    return _extensionMimeTypes[ext] ?? 'application/octet-stream';
  }

  /// 唤起系统文件选择器读取 UTF-8 JSON 文本（优先定位至 `Download/PiCloud`）；取消返回 `null`
  static Future<String?> pickJsonFileContent() async {
    return _invokeTextPicker('pickJsonFile', 'pickJsonFileContent');
  }

  /// 唤起系统文件选择器读取任意 UTF-8 文本文件（如 SSH 私钥）；用户取消时返回 `null`
  static Future<String?> pickTextFileContent() async {
    return _invokeTextPicker('pickTextFile', 'pickTextFileContent');
  }

  /// 将 UTF-8 文本文件保存至 `Download/PiCloud/`；Android 7-9 用户取消 SAF 对话框时返回 `null`
  static Future<SavedDownloadFile?> saveTextToDownloads({
    required String fileName,
    required String content,
    String? mimeType,
  }) async {
    if (!Platform.isAndroid) {
      return null;
    }

    final String resolvedMime = mimeType != null && mimeType.trim().isNotEmpty
        ? mimeType.trim()
        : inferMimeType(fileName);
    try {
      final Map<Object?, Object?>? raw = await _channel
          .invokeMapMethod<Object?, Object?>('saveTextToDownloads', <String, Object>{
            'fileName': fileName,
            'content': content,
            'mimeType': resolvedMime,
          });
      return _parseSavedDownloadFile(raw, fallbackMimeType: resolvedMime);
    } on PlatformException catch (error) {
      AppLogger.warn(
        modulePath: 'core/platform',
        className: 'DocumentPickerChannel',
        methodName: 'saveTextToDownloads',
        message: 'Native download text save failed.',
        params: <String, Object?>{'code': error.code, 'detail': error.message},
      );
      rethrow;
    }
  }

  /// 将本地缓存文件流式保存至 `Download/PiCloud/`；Android 7-9 用户取消时返回 `null`
  static Future<SavedDownloadFile?> saveFileToDownloads({
    required String sourcePath,
    required String fileName,
    String? mimeType,
  }) async {
    if (!Platform.isAndroid) {
      return null;
    }

    final String resolvedMime = mimeType != null && mimeType.trim().isNotEmpty
        ? mimeType.trim()
        : inferMimeType(fileName);
    try {
      final Map<Object?, Object?>? raw = await _channel
          .invokeMapMethod<Object?, Object?>('saveFileToDownloads', <String, Object>{
            'sourcePath': sourcePath,
            'fileName': fileName,
            'mimeType': resolvedMime,
          });
      return _parseSavedDownloadFile(raw, fallbackMimeType: resolvedMime);
    } on PlatformException catch (error) {
      AppLogger.warn(
        modulePath: 'core/platform',
        className: 'DocumentPickerChannel',
        methodName: 'saveFileToDownloads',
        message: 'Native download file save failed.',
        params: <String, Object?>{'code': error.code, 'detail': error.message},
      );
      rethrow;
    }
  }

  /// 通过系统分享面板分享已落盘的 [SavedDownloadFile]
  static Future<void> shareSavedFile({
    required SavedDownloadFile file,
    String? text,
  }) async {
    if (!Platform.isAndroid) {
      return;
    }

    try {
      await _channel.invokeMethod<void>('shareContentUri', <String, Object?>{
        'uri': file.uri,
        'mimeType': file.mimeType,
        'text': text,
      });
    } on PlatformException catch (error) {
      AppLogger.warn(
        modulePath: 'core/platform',
        className: 'DocumentPickerChannel',
        methodName: 'shareSavedFile',
        message: 'Native content URI share failed.',
        params: <String, Object?>{'code': error.code, 'detail': error.message},
      );
      rethrow;
    }
  }

  /// 唤起系统文件选择器并将选中文件流式拷贝到应用临时缓存，供 SFTP 上传使用
  static Future<PickedCacheFile?> pickFileToCache() async {
    if (!Platform.isAndroid) {
      return null;
    }

    try {
      final Map<Object?, Object?>? raw = await _channel
          .invokeMapMethod<Object?, Object?>('pickFileToCache');
      if (raw == null) {
        return null;
      }

      final String? path = raw['path'] as String?;
      final String? name = raw['name'] as String?;
      final int size = (raw['size'] as num?)?.toInt() ?? 0;
      if (path == null || path.isEmpty || name == null || name.isEmpty) {
        return null;
      }

      return PickedCacheFile(path: path, name: name, size: size);
    } on PlatformException catch (error) {
      AppLogger.warn(
        modulePath: 'core/platform',
        className: 'DocumentPickerChannel',
        methodName: 'pickFileToCache',
        message: 'Native SAF file cache picker failed.',
        params: <String, Object?>{'code': error.code, 'detail': error.message},
      );
      rethrow;
    }
  }

  /// 解析原生层返回的已保存文件元信息
  static SavedDownloadFile? _parseSavedDownloadFile(
    Map<Object?, Object?>? raw, {
    required String fallbackMimeType,
  }) {
    if (raw == null) {
      return null;
    }

    final String? displayName = raw['displayName'] as String?;
    final String? relativePath = raw['relativePath'] as String?;
    final String? uri = raw['uri'] as String?;
    final String mimeType = (raw['mimeType'] as String?) ?? fallbackMimeType;
    if (displayName == null ||
        displayName.isEmpty ||
        relativePath == null ||
        relativePath.isEmpty ||
        uri == null ||
        uri.isEmpty) {
      return null;
    }

    return SavedDownloadFile(
      displayName: displayName,
      relativePath: relativePath,
      uri: uri,
      mimeType: mimeType,
    );
  }

  /// 内部通用文本文件选择调用
  static Future<String?> _invokeTextPicker(
    String channelMethod,
    String logMethod,
  ) async {
    if (!Platform.isAndroid) {
      return null;
    }

    try {
      final String? content = await _channel.invokeMethod<String>(
        channelMethod,
      );
      return content;
    } on PlatformException catch (error) {
      AppLogger.warn(
        modulePath: 'core/platform',
        className: 'DocumentPickerChannel',
        methodName: logMethod,
        message: 'Native SAF document picker failed.',
        params: <String, Object?>{'code': error.code, 'detail': error.message},
      );
      rethrow;
    }
  }
}
