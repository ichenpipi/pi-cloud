import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/core/storage/app_storage.dart';

void main() {
  group('AppStorage 串行原子写入与容错读取', () {
    test('并发写入同一文件应按序串行落盘且不残留临时文件', () async {
      final Directory tempDir = await Directory.systemTemp.createTemp(
        'picloud_storage_concurrency_',
      );
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final AppStorage storage = AppStorage(
        directoryProvider: () async => tempDir,
      );
      const int totalWrites = 20;

      // 并发派发多次写入同一目标文件，校验队列串行化与原子替换
      await Future.wait<void>(
        List<Future<void>>.generate(totalWrites, (int index) {
          return storage.writeJsonObject(
            'concurrent_state.json',
            <String, dynamic>{
              'sequence': index,
              'payload': 'entry_$index',
            },
          );
        }),
      );

      final Map<String, dynamic>? loaded = await storage.readJsonObject(
        'concurrent_state.json',
      );
      expect(loaded, isNotNull);
      expect(loaded!['sequence'], totalWrites - 1);
      expect(loaded['payload'], 'entry_${totalWrites - 1}');

      final Directory dataDir = Directory(
        '${tempDir.path}${Platform.pathSeparator}pi_cloud_data',
      );
      expect(dataDir.existsSync(), isTrue);
      final List<FileSystemEntity> files = dataDir.listSync();
      final Iterable<FileSystemEntity> leftoverTmp = files.where(
        (FileSystemEntity entity) => entity.path.contains('.tmp'),
      );
      expect(leftoverTmp, isEmpty);
    });

    test('缺失或空文件返回 null，损坏 JSON 抛出 FormatException', () async {
      final Directory tempDir = await Directory.systemTemp.createTemp(
        'picloud_storage_fallback_',
      );
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final AppStorage storage = AppStorage(
        directoryProvider: () async => tempDir,
      );
      expect(await storage.readJsonObject('missing.json'), isNull);

      final Directory dataDir = Directory(
        '${tempDir.path}${Platform.pathSeparator}pi_cloud_data',
      );
      await dataDir.create(recursive: true);

      final File emptyFile = File(
        '${dataDir.path}${Platform.pathSeparator}empty.json',
      );
      await emptyFile.writeAsString('   ');
      expect(await storage.readJsonObject('empty.json'), isNull);

      final File corruptFile = File(
        '${dataDir.path}${Platform.pathSeparator}corrupt.json',
      );
      await corruptFile.writeAsString('{broken json');
      await expectLater(
        storage.readJsonObject('corrupt.json'),
        throwsFormatException,
      );

      final File nonObjectFile = File(
        '${dataDir.path}${Platform.pathSeparator}array.json',
      );
      await nonObjectFile.writeAsString('[1, 2, 3]');
      await expectLater(
        storage.readJsonObject('array.json'),
        throwsFormatException,
      );
    });

    test('并发交错写入与读取同一文件应等待在途写入并始终读到合法状态', () async {
      final Directory tempDir = await Directory.systemTemp.createTemp(
        'picloud_storage_rw_',
      );
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final AppStorage storage = AppStorage(
        directoryProvider: () async => tempDir,
      );

      // 连续派发异步写入并在每次写入后立刻并发读取，验证不命中替换空窗
      final List<Future<void>> writes = <Future<void>>[];
      final List<Future<Map<String, dynamic>?>> reads =
          <Future<Map<String, dynamic>?>>[];
      const int iterations = 15;
      for (int i = 0; i < iterations; i += 1) {
        writes.add(
          storage.writeJsonObject('interleaved.json', <String, dynamic>{
            'step': i,
          }),
        );
        reads.add(storage.readJsonObject('interleaved.json'));
      }

      await Future.wait(writes);
      final List<Map<String, dynamic>?> results = await Future.wait(reads);
      for (final Map<String, dynamic>? snapshot in results) {
        expect(snapshot, isNotNull);
        expect(snapshot!['step'], isA<int>());
      }

      final Map<String, dynamic>? finalState = await storage.readJsonObject(
        'interleaved.json',
      );
      expect(finalState, isNotNull);
      expect(finalState!['step'], iterations - 1);
    });
  });
}
