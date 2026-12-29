import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/app/providers.dart';
import 'package:pi_cloud_app/core/storage/app_storage.dart';
import 'package:pi_cloud_app/data/models/registered_domain.dart';
import 'package:pi_cloud_app/data/repositories/domain_repository.dart';

/// 构造挂载临时存储的域名控制器测试容器
({ProviderContainer container, DomainRepository repo}) _createDomainContainer() {
  final Directory tempDir = Directory.systemTemp.createTempSync(
    'picloud_domains_ctrl_',
  );
  addTearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  final AppStorage storage = AppStorage(
    directoryProvider: () async => tempDir,
  );
  final DomainRepository repo = DomainRepository(storage: storage);
  final ProviderContainer container = ProviderContainer(
    overrides: [appStorageProvider.overrideWithValue(storage)],
  );
  addTearDown(container.dispose);

  return (container: container, repo: repo);
}

void main() {
  group('DomainsNotifier 增删改排、批量去重与并发串行化', () {
    test('应规范化域名、拒绝非法或重名条目并正确重排删除序号', () async {
      final ({ProviderContainer container, DomainRepository repo}) env =
          _createDomainContainer();
      final DomainsNotifier notifier = env.container.read(
        domainsProvider.notifier,
      );

      // 新增两条合法域名并拒绝重复与非法输入
      expect(
        await notifier.addDomain(
          domain: 'https://Example.COM/path',
          note: '  Main site  ',
          registrar: 'Registrar A',
        ),
        isTrue,
      );
      expect(await notifier.addDomain(domain: 'example.com'), isFalse);
      expect(await notifier.addDomain(domain: 'not a domain'), isFalse);
      expect(await notifier.addDomain(domain: 'second.org'), isTrue);

      List<RegisteredDomain> list = await env.container.read(
        domainsProvider.future,
      );
      expect(list.length, 2);
      expect(list[0].domain, 'example.com');
      expect(list[0].note, 'Main site');
      expect(list[1].domain, 'second.org');

      // 更新时若与其他域名冲突则拒绝
      expect(
        await notifier.updateDomain(list[1].copyWith(domain: 'EXAMPLE.COM')),
        isFalse,
      );
      expect(
        await notifier.updateDomain(
          list[1].copyWith(dnsProvider: 'Cloudflare'),
        ),
        isTrue,
      );

      // 拖拽排序与越界保护
      await notifier.reorderDomains(1, 0);
      await notifier.reorderDomains(0, 0);
      await notifier.reorderDomains(5, 0);
      list = await env.container.read(domainsProvider.future);
      expect(
        list.map((RegisteredDomain item) => item.domain).toList(),
        <String>['second.org', 'example.com'],
      );
      expect(list[0].order, 0);
      expect(list[1].order, 1);

      // 删除后重排剩余序号并落盘一致
      await notifier.deleteDomain(list[0].id);
      list = await env.container.read(domainsProvider.future);
      expect(list.length, 1);
      expect(list.first.domain, 'example.com');
      expect(list.first.order, 0);

      final List<RegisteredDomain> persisted = await env.repo.loadDomains();
      expect(persisted.length, 1);
      expect(persisted.first.domain, 'example.com');
    });

    test('批量新增应自动去重跳过非法项，并发写入不应互相覆盖丢数据', () async {
      final ({ProviderContainer container, DomainRepository repo}) env =
          _createDomainContainer();
      final DomainsNotifier notifier = env.container.read(
        domainsProvider.notifier,
      );

      final int batchAdded = await notifier.addDomainsBatch(<String>[
        'alpha.io',
        'ALPHA.IO',
        'invalid_host',
        'beta.dev',
      ]);
      expect(batchAdded, 2);

      // 并发派发多条写入，校验内部 _enqueueMutation 串行化不丢失任何记录
      final List<bool> results = await Future.wait<bool>(<Future<bool>>[
        notifier.addDomain(domain: 'gamma.net'),
        notifier.addDomain(domain: 'delta.org'),
        notifier.addDomain(domain: 'epsilon.com'),
        notifier.addDomain(domain: 'gamma.net'),
      ]);
      expect(results.where((bool ok) => ok).length, 3);

      final List<RegisteredDomain> loaded = await env.repo.loadDomains();
      expect(
        loaded.map((RegisteredDomain d) => d.domain).toSet(),
        <String>{
          'alpha.io',
          'beta.dev',
          'gamma.net',
          'delta.org',
          'epsilon.com',
        },
      );
    });

    test('DomainsRefreshingIdsNotifier 应准确维护并发刷新标记集合', () {
      final ({ProviderContainer container, DomainRepository repo}) env =
          _createDomainContainer();
      final DomainsRefreshingIdsNotifier notifier = env.container.read(
        domainsRefreshingIdsProvider.notifier,
      );

      expect(env.container.read(domainsRefreshingIdsProvider), isEmpty);

      notifier.markAll(<String>['d1', 'd2']);
      expect(
        env.container.read(domainsRefreshingIdsProvider),
        <String>{'d1', 'd2'},
      );

      notifier.unmark('d1');
      expect(env.container.read(domainsRefreshingIdsProvider), <String>{'d2'});

      notifier.unmark('nonexistent');
      expect(env.container.read(domainsRefreshingIdsProvider), <String>{'d2'});
    });
  });
}
