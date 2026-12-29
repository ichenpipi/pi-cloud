import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/app/providers.dart';
import 'package:pi_cloud_app/core/storage/app_storage.dart';
import 'package:pi_cloud_app/data/models/server_category.dart';
import 'package:pi_cloud_app/data/models/ssh_host.dart';
import 'package:pi_cloud_app/data/repositories/catalog_repository.dart';

/// 创建带隔离临时目录的 Riverpod 测试容器
({ProviderContainer container, AppStorage storage}) _createContainer(
  String prefix,
) {
  final Directory tempDir = Directory.systemTemp.createTempSync(prefix);
  addTearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  final AppStorage storage = AppStorage(
    directoryProvider: () async => tempDir,
  );
  final ProviderContainer container = ProviderContainer(
    overrides: [appStorageProvider.overrideWithValue(storage)],
  );
  addTearDown(container.dispose);

  return (container: container, storage: storage);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  group('分类与 SSH 主机名称唯一性（简写徽章允许重复）', () {
    test('CatalogNotifier 新增与编辑分类应校验名称唯一且允许重复简写', () async {
      final ({ProviderContainer container, AppStorage storage}) env =
          _createContainer('picloud_cat_unique_');
      final CatalogNotifier notifier = env.container.read(
        catalogProvider.notifier,
      );
      await env.container.read(catalogProvider.future);

      // 新增两条名称不同但简写相同的分类应成功
      await notifier.addCategory(
        name: 'HomeLab',
        badge: 'HOME',
        colorValue: 0xFF0F766E,
      );
      await notifier.addCategory(
        name: 'Home Backup',
        badge: 'HOME',
        colorValue: 0xFF2563EB,
      );

      // 新增同名分类（忽略空白与大小写）应抛出 FormatException
      await expectLater(
        notifier.addCategory(
          name: ' homelab ',
          badge: 'NEW',
          colorValue: 0xFF7C3AED,
        ),
        throwsA(isA<FormatException>()),
      );

      final CatalogData current = await env.container.read(
        catalogProvider.future,
      );
      expect(current.categories.length, 2);

      // 编辑自身仅改大小写或简写应允许
      final ServerCategory first = current.categories.first;
      await notifier.updateCategory(
        first.copyWith(name: 'homelab', badge: 'HOME'),
      );

      // 编辑成其他已有分类名称应被拒绝
      await expectLater(
        notifier.updateCategory(first.copyWith(name: 'HOME BACKUP')),
        throwsA(isA<FormatException>()),
      );
    });

    test('SshHostsNotifier 新增与编辑主机应校验别名唯一且允许重复徽章', () async {
      final ({ProviderContainer container, AppStorage storage}) env =
          _createContainer('picloud_host_unique_');
      final SshHostsNotifier notifier = env.container.read(
        sshHostsProvider.notifier,
      );
      await env.container.read(sshHostsProvider.future);

      // 新增两台别名不同但徽章相同的主机应成功
      final SshHost router = await notifier.addHost(
        name: 'Router-01',
        badge: 'HOME',
        colorValue: 0xFF0F766E,
        host: '192.0.2.1',
        port: 22,
        username: 'root',
        authType: SshAuthType.password,
        credential: const SshHostCredential(password: 'p1'),
      );
      await notifier.addHost(
        name: 'Home NAS',
        badge: 'HOME',
        colorValue: 0xFF2563EB,
        host: '192.0.2.2',
        port: 22,
        username: 'root',
        authType: SshAuthType.password,
        credential: const SshHostCredential(password: 'p2'),
      );

      // 新增重名主机（忽略空白与大小写）应被拒绝且不增加列表项
      await expectLater(
        notifier.addHost(
          name: ' router-01 ',
          badge: 'EDGE',
          colorValue: 0xFF7C3AED,
          host: '198.51.100.1',
          port: 22,
          username: 'root',
          authType: SshAuthType.password,
          credential: const SshHostCredential(password: 'p3'),
        ),
        throwsA(isA<FormatException>()),
      );
      expect((await env.container.read(sshHostsProvider.future)).length, 2);

      // 编辑自身保持原名（或仅调大小写）应允许
      await notifier.updateHost(
        updated: router.copyWith(name: 'router-01', badge: 'HOME'),
      );

      // 编辑成其他已有主机别名应被拒绝
      await expectLater(
        notifier.updateHost(updated: router.copyWith(name: 'HOME NAS')),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
