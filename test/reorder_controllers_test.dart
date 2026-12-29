import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/app/providers.dart';
import 'package:pi_cloud_app/core/storage/app_storage.dart';
import 'package:pi_cloud_app/core/widgets/reorderable_helpers.dart';
import 'package:pi_cloud_app/data/models/server_category.dart';
import 'package:pi_cloud_app/data/models/service_item.dart';
import 'package:pi_cloud_app/data/models/ssh_host.dart';
import 'package:pi_cloud_app/data/models/ssh_tunnel_rule.dart';
import 'package:pi_cloud_app/data/models/terminal_snippet.dart';
import 'package:pi_cloud_app/data/repositories/beszel_repository.dart';
import 'package:pi_cloud_app/data/repositories/catalog_repository.dart';
import 'package:pi_cloud_app/data/repositories/terminal_repository.dart';

/// 构造挂载临时存储目录的隔离 Riverpod 容器
({ProviderContainer container, AppStorage storage}) _createTempContainer(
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
  group('reorderListItem 通用拖拽索引换算', () {
    test('应正确处理向下拖动、向上拖动及无效越界输入', () {
      const List<String> items = <String>['a', 'b', 'c', 'd'];

      // 遵循 onReorderItem 语义，newIndex 直接为最终 0..length-1 下标
      expect(reorderListItem<String>(items, 0, 3), <String>[
        'b',
        'c',
        'd',
        'a',
      ]);
      expect(reorderListItem<String>(items, 1, 2), <String>[
        'a',
        'c',
        'b',
        'd',
      ]);
      expect(reorderListItem<String>(items, 3, 1), <String>[
        'a',
        'd',
        'b',
        'c',
      ]);

      // 原位拖动或越界输入返回 null 且不修改原列表
      expect(reorderListItem<String>(items, 1, 1), isNull);
      expect(reorderListItem<String>(items, -1, 2), isNull);
      expect(reorderListItem<String>(items, 0, 4), isNull);
      expect(items, <String>['a', 'b', 'c', 'd']);
    });
  });

  group('CatalogNotifier 分类拖拽与服务类内/跨类移动', () {
    test('应支持分类重排、同分类同组排序、置顶状态保持及跨分类落位持久化', () async {
      final ({ProviderContainer container, AppStorage storage}) env =
          _createTempContainer('picloud_catalog_reorder_');
      final CatalogRepository repo = CatalogRepository(storage: env.storage);

      // 预置两个分类（含置顶与普通服务）并写入本地存储
      final CatalogData seed = CatalogData(
        categories: const <ServerCategory>[
          ServerCategory(
            id: 'cat_a',
            name: 'Cluster A',
            badge: 'A',
            colorValue: 0xFF0F766E,
            order: 0,
          ),
          ServerCategory(
            id: 'cat_b',
            name: 'Cluster B',
            badge: 'B',
            colorValue: 0xFF2563EB,
            order: 1,
          ),
          ServerCategory(
            id: 'cat_c',
            name: 'Cluster C',
            badge: 'C',
            colorValue: 0xFF7C3AED,
            order: 2,
          ),
        ],
        services: const <ServiceItem>[
          ServiceItem(
            id: 'svc_a_pin1',
            categoryId: 'cat_a',
            name: 'Pin 1',
            url: 'https://pin1.example.com',
            order: 0,
            pinned: true,
          ),
          ServiceItem(
            id: 'svc_a_pin2',
            categoryId: 'cat_a',
            name: 'Pin 2',
            url: 'https://pin2.example.com',
            order: 1,
            pinned: true,
          ),
          ServiceItem(
            id: 'svc_a_n1',
            categoryId: 'cat_a',
            name: 'Normal 1',
            url: 'https://n1.example.com',
            order: 2,
          ),
          ServiceItem(
            id: 'svc_a_n2',
            categoryId: 'cat_a',
            name: 'Normal 2',
            url: 'https://n2.example.com',
            order: 3,
          ),
          ServiceItem(
            id: 'svc_b_pin1',
            categoryId: 'cat_b',
            name: 'B Pin 1',
            url: 'https://bp1.example.com',
            order: 0,
            pinned: true,
          ),
          ServiceItem(
            id: 'svc_b_n1',
            categoryId: 'cat_b',
            name: 'B Normal 1',
            url: 'https://bn1.example.com',
            order: 1,
          ),
        ],
      );
      await repo.save(seed);

      final CatalogNotifier notifier = env.container.read(
        catalogProvider.notifier,
      );
      await env.container.read(catalogProvider.future);

      // 分类拖拽重排：将 Cluster C 拖到最前
      await notifier.reorderCategories(2, 0);
      CatalogData data = await env.container.read(catalogProvider.future);
      expect(
        data.categories.map((ServerCategory c) => c.id).toList(),
        <String>['cat_c', 'cat_a', 'cat_b'],
      );
      expect(
        data.categories.map((ServerCategory c) => c.order).toList(),
        <int>[0, 1, 2],
      );

      // 同分类普通组重排：将 Normal 2 移到 Normal 1 之前，置顶组顺序保持不变
      final bool sameCatChanged = await notifier.moveServiceToPosition(
        serviceId: 'svc_a_n2',
        targetCategoryId: 'cat_a',
        targetIndexInGroup: 0,
      );
      expect(sameCatChanged, isTrue);

      // 再次移动至相同位置应返回 false 不做冗余写盘
      final bool noOpChanged = await notifier.moveServiceToPosition(
        serviceId: 'svc_a_n2',
        targetCategoryId: 'cat_a',
        targetIndexInGroup: 0,
      );
      expect(noOpChanged, isFalse);

      data = await env.container.read(catalogProvider.future);
      expect(
        data.servicesInCategory('cat_a').map((ServiceItem s) => s.id).toList(),
        <String>['svc_a_pin1', 'svc_a_pin2', 'svc_a_n2', 'svc_a_n1'],
      );

      // 跨分类拖拽普通服务：将 Normal 1 移入 Cluster B 普通组首位，并同步重排源分类序号
      final bool crossNormalChanged = await notifier.moveServiceToPosition(
        serviceId: 'svc_a_n1',
        targetCategoryId: 'cat_b',
        targetIndexInGroup: 0,
      );
      expect(crossNormalChanged, isTrue);

      // 跨分类拖拽置顶服务：将 Pin 2 移入 Cluster B 置顶组末尾，保留 pinned = true
      final bool crossPinnedChanged = await notifier.moveServiceToPosition(
        serviceId: 'svc_a_pin2',
        targetCategoryId: 'cat_b',
        targetIndexInGroup: null,
      );
      expect(crossPinnedChanged, isTrue);

      // 无效目标分类或服务 ID 应被拒绝
      expect(
        await notifier.moveServiceToPosition(
          serviceId: 'missing_svc',
          targetCategoryId: 'cat_b',
          targetIndexInGroup: 0,
        ),
        isFalse,
      );
      expect(
        await notifier.moveServiceToPosition(
          serviceId: 'svc_a_n2',
          targetCategoryId: 'missing_cat',
          targetIndexInGroup: 0,
        ),
        isFalse,
      );

      // 核对落盘后源分类与目标分类服务列表、置顶标记与连续序号
      final CatalogData persisted = await repo.loadOrInitialize();
      final List<ServiceItem> catAServices = persisted.servicesInCategory(
        'cat_a',
      );
      final List<ServiceItem> catBServices = persisted.servicesInCategory(
        'cat_b',
      );
      expect(
        catAServices.map((ServiceItem s) => s.id).toList(),
        <String>['svc_a_pin1', 'svc_a_n2'],
      );
      expect(catAServices.map((ServiceItem s) => s.order).toList(), <int>[
        0,
        1,
      ]);
      expect(
        catBServices.map((ServiceItem s) => s.id).toList(),
        <String>['svc_b_pin1', 'svc_a_pin2', 'svc_a_n1', 'svc_b_n1'],
      );
      expect(
        catBServices.map((ServiceItem s) => s.order).toList(),
        <int>[0, 1, 2, 3],
      );
      expect(catBServices[1].pinned, isTrue);
      expect(catBServices[2].pinned, isFalse);
    });
  });

  group('终端主机、常用指令与端口转发规则拖拽排序', () {
    test('SshHostsNotifier.reorderHosts 应连续重编 order 并持久化', () async {
      final ({ProviderContainer container, AppStorage storage}) env =
          _createTempContainer('picloud_hosts_reorder_');
      final TerminalRepository repo = TerminalRepository(storage: env.storage);
      await repo.saveHosts(const <SshHost>[
        SshHost(
          id: 'h1',
          name: 'Host 1',
          badge: 'H1',
          colorValue: 0xFF0F766E,
          host: '10.0.0.1',
          username: 'root',
          order: 0,
        ),
        SshHost(
          id: 'h2',
          name: 'Host 2',
          badge: 'H2',
          colorValue: 0xFF2563EB,
          host: '10.0.0.2',
          username: 'root',
          order: 1,
        ),
        SshHost(
          id: 'h3',
          name: 'Host 3',
          badge: 'H3',
          colorValue: 0xFF7C3AED,
          host: '10.0.0.3',
          username: 'root',
          order: 2,
        ),
      ]);

      final SshHostsNotifier notifier = env.container.read(
        sshHostsProvider.notifier,
      );
      await env.container.read(sshHostsProvider.future);
      await notifier.reorderHosts(0, 2);

      final List<SshHost> persisted = await repo.loadHosts();
      expect(
        persisted.map((SshHost h) => h.id).toList(),
        <String>['h2', 'h3', 'h1'],
      );
      expect(persisted.map((SshHost h) => h.order).toList(), <int>[0, 1, 2]);
    });

    test('TerminalSnippetsNotifier.reorderSnippets 应按拖拽结果持久化顺序', () async {
      final ({ProviderContainer container, AppStorage storage}) env =
          _createTempContainer('picloud_snippets_reorder_');
      final TerminalRepository repo = TerminalRepository(storage: env.storage);
      await repo.saveSnippets(const <TerminalSnippet>[
        TerminalSnippet(id: 's1', title: 'One', command: 'echo 1'),
        TerminalSnippet(id: 's2', title: 'Two', command: 'echo 2'),
        TerminalSnippet(id: 's3', title: 'Three', command: 'echo 3'),
      ]);

      final TerminalSnippetsNotifier notifier = env.container.read(
        terminalSnippetsProvider.notifier,
      );
      await env.container.read(terminalSnippetsProvider.future);
      await notifier.reorderSnippets(2, 0);

      final List<TerminalSnippet> persisted = await repo.loadSnippets();
      expect(
        persisted.map((TerminalSnippet s) => s.id).toList(),
        <String>['s3', 's1', 's2'],
      );
    });

    test(
      'SshTunnelManagerNotifier.reorderRules 应支持全量重排与按主机筛选重排',
      () async {
        final ({ProviderContainer container, AppStorage storage}) env =
            _createTempContainer('picloud_tunnels_reorder_');
        final TerminalRepository repo = TerminalRepository(
          storage: env.storage,
        );
        final SshTunnelManagerNotifier notifier = env.container.read(
          sshTunnelsProvider.notifier,
        );

        // 依赖控制器内置初始化屏障，无需额外定时等待即可直接写入混合主机的 4 条规则
        await notifier.addRule(
          const SshTunnelRule(
            id: 'r1',
            hostId: 'h1',
            name: 'H1-A',
            localPort: 18001,
            remotePort: 8001,
          ),
        );
        await notifier.addRule(
          const SshTunnelRule(
            id: 'r2',
            hostId: 'h2',
            name: 'H2-A',
            localPort: 18002,
            remotePort: 8002,
          ),
        );
        await notifier.addRule(
          const SshTunnelRule(
            id: 'r3',
            hostId: 'h1',
            name: 'H1-B',
            localPort: 18003,
            remotePort: 8003,
          ),
        );
        await notifier.addRule(
          const SshTunnelRule(
            id: 'r4',
            hostId: 'h2',
            name: 'H2-B',
            localPort: 18004,
            remotePort: 8004,
          ),
        );

        // 仅筛选 h1 并将 H1-B 移到 H1-A 前，应只交换槽位 0 与槽位 2，保持 h2 位置不动
        await notifier.reorderRules(
          oldIndex: 1,
          newIndex: 0,
          filterHostId: 'h1',
        );
        expect(
          env.container
              .read(sshTunnelsProvider)
              .rules
              .map((SshTunnelRule r) => r.id)
              .toList(),
          <String>['r3', 'r2', 'r1', 'r4'],
        );

        // 全量视图将末尾 r4 移到首位并校验持久化一致
        await notifier.reorderRules(oldIndex: 3, newIndex: 0);
        final List<SshTunnelRule> persisted = await repo.loadTunnelRules();
        expect(
          persisted.map((SshTunnelRule r) => r.id).toList(),
          <String>['r4', 'r3', 'r2', 'r1'],
        );
      },
    );

    test('CatalogNotifier 并发连续折叠两个分类时应串行保序不丢写', () async {
      final ({ProviderContainer container, AppStorage storage}) env =
          _createTempContainer('picloud_catalog_concurrent_');
      final CatalogRepository repo = CatalogRepository(storage: env.storage);
      await repo.save(
        const CatalogData(
          categories: <ServerCategory>[
            ServerCategory(
              id: 'c1',
              name: 'Prod',
              badge: 'P',
              colorValue: 0xFF0F766E,
              order: 0,
            ),
            ServerCategory(
              id: 'c2',
              name: 'Edge',
              badge: 'E',
              colorValue: 0xFF2563EB,
              order: 1,
            ),
          ],
          services: <ServiceItem>[],
        ),
      );
      await env.container.read(catalogProvider.future);
      final CatalogNotifier notifier = env.container.read(
        catalogProvider.notifier,
      );

      await Future.wait(<Future<void>>[
        notifier.toggleCategoryCollapsed('c1'),
        notifier.toggleCategoryCollapsed('c2'),
      ]);

      final CatalogData after = await env.container.read(catalogProvider.future);
      expect(after.categories.every((ServerCategory c) => c.collapsed), isTrue);
    });

    test('删除 SSH 主机应级联清理关联隧道规则、书签、关注服务与监控绑定', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      FlutterSecureStorage.setMockInitialValues(<String, String>{});

      final ({ProviderContainer container, AppStorage storage}) env =
          _createTempContainer('picloud_host_cascade_delete_');
      final TerminalRepository repo = TerminalRepository(storage: env.storage);
      await repo.saveHosts(const <SshHost>[
        SshHost(
          id: 'h_del',
          name: 'Temp Host',
          badge: 'TMP',
          colorValue: 0xFF0F766E,
          host: '10.0.9.9',
          port: 22,
          username: 'ops',
        ),
      ]);
      await repo.saveSftpBookmarks('h_del', <String>['/var/log']);
      await repo.saveTrackedSystemdServices('h_del', <String>['nginx']);
      await repo.saveTunnelRules(const <SshTunnelRule>[
        SshTunnelRule(
          id: 'r_del',
          hostId: 'h_del',
          name: 'Temp Tunnel',
          localPort: 18888,
          remotePort: 8888,
        ),
      ]);
      await BeszelRepository.saveHostBindings(env.storage, <String, String>{
        'sys_del': 'h_del',
      });

      await env.container.read(sshHostsProvider.future);
      env.container.read(sshTunnelsProvider);
      env.container.read(beszelMonitorProvider);

      await env.container.read(sshHostsProvider.notifier).deleteHost('h_del');

      expect(await repo.loadHosts(), isEmpty);
      expect(await repo.loadTunnelRules(), isEmpty);
      expect(await repo.loadAllSftpBookmarks(), isEmpty);
      expect(await repo.loadAllTrackedSystemdServices(), isEmpty);
      expect(await BeszelRepository.loadHostBindings(env.storage), isEmpty);
    });
  });
}
