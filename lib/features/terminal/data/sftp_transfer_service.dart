import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/l10n/app_l10n.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/platform/document_picker_channel.dart';
import '../terminal_session.dart';

/// SFTP 远程文件传输、目录列举与路径格式化服务
///
/// 封装底层 SFTP IO 操作，并在 SFTP 子通道意外中断但 SSH 仍存活时自动重建子通道重试一次。
final class SftpTransferService {
  /// 禁止实例化
  SftpTransferService._();

  /// 轻量文本文件预览大小上限（512 KB）
  static const int maxPreviewBytes = 512 * 1024;

  /// 执行 SFTP 操作；若 SFTP 子通道中断而 SSH 连接仍活跃，则重置子通道自动重试一次
  static Future<T> runWithRecovery<T>(
    TerminalSession session,
    Future<T> Function(SftpClient sftp) action,
  ) async {
    try {
      final SftpClient sftp = await session.openSftp();
      return await action(sftp);
    } on SftpAbortError {
      if (!session.isConnected) {
        rethrow;
      }

      session.resetSftp();
      final SftpClient rebuilt = await session.openSftp();
      return action(rebuilt);
    }
  }

  /// 列举并排序指定远程目录（目录优先，同组按名称忽略大小写升序）
  static Future<List<SftpName>> listDirectorySorted(
    TerminalSession session,
    String targetPath,
  ) {
    return runWithRecovery<List<SftpName>>(session, (SftpClient sftp) async {
      final List<SftpName> raw = await sftp.listdir(targetPath);
      final List<SftpName> filtered = raw
          .where((SftpName item) => item.filename != '.' && item.filename != '..')
          .toList();

      filtered.sort((SftpName a, SftpName b) {
        final bool aDir = a.attr.isDirectory;
        final bool bDir = b.attr.isDirectory;
        if (aDir != bDir) {
          return aDir ? -1 : 1;
        }

        return a.filename.toLowerCase().compareTo(b.filename.toLowerCase());
      });
      return filtered;
    });
  }

  /// 判断符号链接是否指向远程目录
  static Future<bool> isSymlinkDirectory(
    TerminalSession session,
    String remotePath,
  ) async {
    try {
      return await runWithRecovery<bool>(session, (SftpClient sftp) async {
        final SftpFileAttrs attrs = await sftp.stat(
          remotePath,
          followLink: true,
        );
        return attrs.isDirectory;
      });
    } catch (_) {
      return false;
    }
  }

  /// 流式上传本地文件到指定远程路径
  static Future<void> uploadFile({
    required TerminalSession session,
    required File localFile,
    required String remotePath,
    required int totalSize,
    void Function(double progress)? onProgress,
  }) async {
    await runWithRecovery<void>(session, (SftpClient sftp) async {
      final SftpFile remoteFile = await sftp.open(
        remotePath,
        mode:
            SftpFileOpenMode.create |
            SftpFileOpenMode.write |
            SftpFileOpenMode.truncate,
      );
      try {
        final Stream<Uint8List> inputStream = localFile.openRead().map(
          (List<int> chunk) =>
              chunk is Uint8List ? chunk : Uint8List.fromList(chunk),
        );
        final SftpFileWriter writer = remoteFile.write(
          inputStream,
          onProgress: (int uploaded) {
            if (onProgress != null && totalSize > 0) {
              onProgress((uploaded / totalSize).clamp(0.0, 1.0));
            }
          },
        );
        await writer.done;
      } finally {
        await remoteFile.close();
      }
    });

    AppLogger.info(
      modulePath: 'features/terminal/data',
      className: 'SftpTransferService',
      methodName: 'uploadFile',
      message: 'Uploaded file over SFTP.',
      params: <String, Object?>{'remotePath': remotePath, 'bytes': totalSize},
    );
  }

  /// 流式下载远程文件并保存至默认下载目录 `Download/PiCloud`（自动清理缓存副本）
  static Future<SavedDownloadFile?> downloadToLocal({
    required TerminalSession session,
    required String remotePath,
    required String fileName,
    required int totalSize,
    void Function(double progress)? onProgress,
  }) async {
    final Directory tempDir = await getTemporaryDirectory();
    final String safeName = fileName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final File tempFile = File(
      '${tempDir.path}${Platform.pathSeparator}sftp_${DateTime.now().microsecondsSinceEpoch}_$safeName',
    );

    try {
      await runWithRecovery<void>(session, (SftpClient sftp) async {
        final IOSink sink = tempFile.openWrite();
        try {
          await sftp.download(
            remotePath,
            sink,
            onProgress: (int bytesRead) {
              if (onProgress != null && totalSize > 0) {
                onProgress((bytesRead / totalSize).clamp(0.0, 1.0));
              }
            },
          );
        } finally {
          await sink.close();
        }
      });

      final SavedDownloadFile? saved =
          await DocumentPickerChannel.saveFileToDownloads(
            sourcePath: tempFile.path,
            fileName: safeName,
            mimeType: DocumentPickerChannel.inferMimeType(safeName),
          );

      AppLogger.info(
        modulePath: 'features/terminal/data',
        className: 'SftpTransferService',
        methodName: 'downloadToLocal',
        message: 'Downloaded file over SFTP.',
        params: <String, Object?>{
          'remotePath': remotePath,
          'savedPath': saved?.relativePath ?? '',
        },
      );
      return saved;
    } finally {
      if (await tempFile.exists()) {
        await tempFile.delete();
      }
    }
  }

  /// 读取远程轻量文本文件内容（上限 [maxPreviewBytes]）
  static Future<String> readTextPreview({
    required TerminalSession session,
    required String remotePath,
  }) {
    return runWithRecovery<String>(session, (SftpClient sftp) async {
      final SftpFile remoteFile = await sftp.open(
        remotePath,
        mode: SftpFileOpenMode.read,
      );
      final Uint8List bytes;
      try {
        bytes = await remoteFile.readBytes(length: maxPreviewBytes);
      } finally {
        await remoteFile.close();
      }

      return utf8.decode(bytes, allowMalformed: true);
    });
  }

  /// 将 UTF-8 文本写回远程文件，可选在覆写前备份原文件为 `.bak`
  static Future<void> writeTextFile({
    required TerminalSession session,
    required String remotePath,
    required String content,
    bool createBackup = false,
  }) async {
    final Uint8List encoded = Uint8List.fromList(utf8.encode(content));
    await runWithRecovery<void>(session, (SftpClient sftp) async {
      if (createBackup) {
        // 先读取原文件完整内容并写入 .bak 备份；仅当原文件尚不存在时允许跳过
        Uint8List? oldBytes;
        try {
          final SftpFile original = await sftp.open(
            remotePath,
            mode: SftpFileOpenMode.read,
          );
          try {
            oldBytes = await original.readBytes();
          } finally {
            await original.close();
          }
        } on SftpStatusError catch (error) {
          if (error.code != SftpStatusCode.noSuchFile) {
            rethrow;
          }
        }

        if (oldBytes != null) {
          final SftpFile bakFile = await sftp.open(
            '$remotePath.bak',
            mode:
                SftpFileOpenMode.create |
                SftpFileOpenMode.write |
                SftpFileOpenMode.truncate,
          );
          try {
            await bakFile.writeBytes(oldBytes);
          } finally {
            await bakFile.close();
          }
        }
      }

      final SftpFile target = await sftp.open(
        remotePath,
        mode:
            SftpFileOpenMode.create |
            SftpFileOpenMode.write |
            SftpFileOpenMode.truncate,
      );
      try {
        await target.writeBytes(encoded);
      } finally {
        await target.close();
      }
    });

    AppLogger.info(
      modulePath: 'features/terminal/data',
      className: 'SftpTransferService',
      methodName: 'writeTextFile',
      message: 'Saved edited remote text file over SFTP.',
      params: <String, Object?>{
        'remotePath': remotePath,
        'bytes': encoded.length,
        'backup': createBackup,
      },
    );
  }

  /// 修改远程文件或目录的 Unix 权限位（如 `0x1ED` 对应 `0755`）
  static Future<void> changePermissions({
    required TerminalSession session,
    required String remotePath,
    required int modeBits,
  }) async {
    await runWithRecovery<void>(session, (SftpClient sftp) async {
      await sftp.setStat(
        remotePath,
        SftpFileAttrs(mode: SftpFileMode.value(modeBits & 0x1FF)),
      );
    });

    AppLogger.info(
      modulePath: 'features/terminal/data',
      className: 'SftpTransferService',
      methodName: 'changePermissions',
      message: 'Updated remote file permissions.',
      params: <String, Object?>{
        'remotePath': remotePath,
        'modeOctal': (modeBits & 0x1FF).toRadixString(8).padLeft(3, '0'),
      },
    );
  }

  /// 递归删除远程文件或非空目录（安全跳过 `.` / `..`，符号链接直接按文件移除而不跟随进入）
  static Future<int> deleteRecursive({
    required TerminalSession session,
    required String remotePath,
    required bool isDirectory,
  }) async {
    if (remotePath == '/' || remotePath.trim().isEmpty) {
      throw StateError(AppL10n.current.sftpForbidDeleteRoot);
    }

    int deletedCount = 0;
    await runWithRecovery<void>(session, (SftpClient sftp) async {
      Future<void> removeNode(String path, bool asDirectory) async {
        if (!asDirectory) {
          await sftp.remove(path);
          deletedCount += 1;
          return;
        }

        final List<SftpName> children = await sftp.listdir(path);
        for (final SftpName child in children) {
          if (child.filename == '.' || child.filename == '..') {
            continue;
          }

          final String childPath = joinPath(path, child.filename);
          final bool childIsDir =
              child.attr.isDirectory && !child.attr.isSymbolicLink;
          await removeNode(childPath, childIsDir);
        }
        await sftp.rmdir(path);
        deletedCount += 1;
      }

      await removeNode(remotePath, isDirectory);
    });

    AppLogger.info(
      modulePath: 'features/terminal/data',
      className: 'SftpTransferService',
      methodName: 'deleteRecursive',
      message: 'Deleted remote SFTP entry recursively.',
      params: <String, Object?>{
        'remotePath': remotePath,
        'deletedCount': deletedCount,
      },
    );
    return deletedCount;
  }

  /// 将文件权限位格式化为三位八进制字符串（如 `644`、`755`）
  static String formatOctalMode(SftpFileMode? mode) {
    if (mode == null) {
      return '---';
    }

    return (mode.value & 0x1FF).toRadixString(8).padLeft(3, '0');
  }

  /// 拼接远程子路径
  static String joinPath(String parent, String child) {
    if (parent == '/') {
      return '/$child';
    }

    return '$parent/$child';
  }

  /// 计算远程路径的父目录
  static String parentPath(String path) {
    if (path == '/' || path.isEmpty) {
      return '/';
    }

    final String trimmed = path.endsWith('/')
        ? path.substring(0, path.length - 1)
        : path;
    final int slashIdx = trimmed.lastIndexOf('/');
    if (slashIdx <= 0) {
      return '/';
    }

    return trimmed.substring(0, slashIdx);
  }

  /// 格式化 Unix 修改时间戳
  static String formatModifyTime(int? epochSeconds) {
    if (epochSeconds == null) {
      return '';
    }

    final DateTime dt = DateTime.fromMillisecondsSinceEpoch(
      epochSeconds * 1000,
    );
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-'
        '${dt.day.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}';
  }
}
