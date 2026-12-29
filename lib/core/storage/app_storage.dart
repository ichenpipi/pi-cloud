import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../logging/app_logger.dart';

/// 本地 JSON 原子文件存储接口
///
/// 负责按文件名读写应用私有目录下的 JSON 数据，按文件名串行化写入并通过
/// 唯一临时文件原子替换目标文件，防止并发写冲突或异常中断导致文件损坏。
class AppStorage {
  /// 构造本地存储实例，[directoryProvider] 允许外部指定根目录
  AppStorage({Future<Directory> Function()? directoryProvider})
    : _directoryProvider =
          directoryProvider ?? getApplicationDocumentsDirectory;

  /// 存储根目录获取函数
  final Future<Directory> Function() _directoryProvider;

  /// 按文件名维护的串行读写队列，确保同一文件的并发读写按顺序执行且不撞上替换窗口
  final Map<String, Future<void>> _fileQueues = <String, Future<void>>{};

  /// 临时文件递增序号，避免同微秒并发写碰撞临时文件路径
  int _tempFileSequence = 0;

  /// 将指定文件的单次异步读写任务接入按文件名串行的执行队列
  Future<T> _enqueueFileOp<T>(
    String fileName,
    Future<T> Function() action,
  ) {
    final Future<void> previous =
        _fileQueues[fileName] ?? Future<void>.value();
    final Future<T> current = previous.then((_) => action());
    final Future<void> tracked = current.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    _fileQueues[fileName] = tracked;
    tracked.whenComplete(() {
      if (identical(_fileQueues[fileName], tracked)) {
        _fileQueues.remove(fileName);
      }
    });
    return current;
  }

  /// 读取指定 JSON 文件并解析为映射表
  ///
  /// 读取操作会与同文件写入串行排队，保证同文件读己所写并避免替换窗口冲突；
  /// 文件不存在时返回 `null`，损坏或非对象时抛出 [FormatException]。
  Future<Map<String, dynamic>?> readJsonObject(String fileName) {
    return _enqueueFileOp<Map<String, dynamic>?>(
      fileName,
      () => _readJsonObjectNow(fileName),
    );
  }

  /// 立即执行单次 JSON 文件读取与顶层对象解析
  Future<Map<String, dynamic>?> _readJsonObjectNow(String fileName) async {
    // 检查目标文件存在性并读取原文
    final File targetFile = await _resolveFile(fileName);
    if (!await targetFile.exists()) {
      return null;
    }

    final String rawText = await targetFile.readAsString();
    if (rawText.trim().isEmpty) {
      return null;
    }

    // 校验顶层结构必须为 JSON 对象
    final Object? decoded = jsonDecode(rawText);
    if (decoded is! Map<String, dynamic>) {
      throw FormatException('Expected JSON object in $fileName');
    }

    return decoded;
  }

  /// 将 JSON 对象按文件名串行并原子写入指定文件
  Future<void> writeJsonObject(
    String fileName,
    Map<String, dynamic> data,
  ) {
    return _enqueueFileOp<void>(
      fileName,
      () => _writeJsonObjectNow(fileName, data),
    );
  }

  /// 立即执行单次临时文件落盘与原子替换
  Future<void> _writeJsonObjectNow(
    String fileName,
    Map<String, dynamic> data,
  ) async {
    final File targetFile = await _resolveFile(fileName);
    final Directory parentDir = targetFile.parent;
    if (!await parentDir.exists()) {
      await parentDir.create(recursive: true);
    }

    _tempFileSequence += 1;
    final File tempFile = File(
      '${targetFile.path}.${DateTime.now().microsecondsSinceEpoch}.$_tempFileSequence.tmp',
    );
    final String encoded = const JsonEncoder.withIndent('  ').convert(data);

    try {
      await tempFile.writeAsString(encoded, flush: true);
      await _replaceFileAtomically(tempFile: tempFile, targetFile: targetFile);
    } catch (_) {
      if (await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
      rethrow;
    }

    AppLogger.info(
      modulePath: 'core/storage',
      className: 'AppStorage',
      methodName: 'writeJsonObject',
      message: 'Persisted JSON file.',
      params: <String, Object?>{'file': fileName, 'bytes': encoded.length},
    );
  }

  /// 使用临时文件替换目标文件（POSIX/Android 直接原子重命名，Windows 必要时回退覆盖）
  Future<void> _replaceFileAtomically({
    required File tempFile,
    required File targetFile,
  }) async {
    try {
      await tempFile.rename(targetFile.path);
    } on FileSystemException {
      if (Platform.isWindows && await targetFile.exists()) {
        await targetFile.delete();
        await tempFile.rename(targetFile.path);
        return;
      }

      rethrow;
    }
  }

  /// 解析应用私有数据目录下的目标文件对象
  Future<File> _resolveFile(String fileName) async {
    final Directory baseDir = await _directoryProvider();
    final Directory dataDir = Directory(
      '${baseDir.path}${Platform.pathSeparator}pi_cloud_data',
    );
    return File('${dataDir.path}${Platform.pathSeparator}$fileName');
  }
}
