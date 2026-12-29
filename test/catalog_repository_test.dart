import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/core/storage/app_storage.dart';
import 'package:pi_cloud_app/data/models/server_category.dart';
import 'package:pi_cloud_app/data/models/service_item.dart';
import 'package:pi_cloud_app/data/repositories/catalog_repository.dart';

void main() {
  late Directory tempDir;
  late CatalogRepository repository;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pi_cloud_catalog_test_');
    final AppStorage storage = AppStorage(
      directoryProvider: () async => tempDir,
    );
    repository = CatalogRepository(storage: storage);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('首次加载应初始化为空目录，并支持置顶服务排在非置顶服务之前', () async {
    final CatalogData firstLoad = await repository.loadOrInitialize();
    expect(firstLoad.categories, isEmpty);
    expect(firstLoad.services, isEmpty);

    const CatalogData sample = CatalogData(
      categories: <ServerCategory>[
        ServerCategory(
          id: 'cat_main',
          name: '生产环境',
          badge: 'MAIN',
          colorValue: 0xFF0F766E,
          order: 0,
        ),
      ],
      services: <ServiceItem>[
        ServiceItem(
          id: 'svc_a',
          categoryId: 'cat_main',
          name: 'Portal',
          url: 'https://portal.example.com/',
          order: 0,
          pinned: false,
        ),
        ServiceItem(
          id: 'svc_b',
          categoryId: 'cat_main',
          name: 'Monitor',
          url: 'https://monitor.example.com/',
          order: 1,
          pinned: true,
        ),
      ],
    );
    await repository.save(sample);

    final CatalogData reloaded = await repository.loadOrInitialize();
    expect(reloaded.categories.length, 1);
    final List<ServiceItem> ordered = reloaded.servicesInCategory('cat_main');
    expect(ordered.first.id, 'svc_b');
    expect(ordered.first.pinned, isTrue);
    expect(ordered.last.pinned, isFalse);
  });

  test('JSON 合并导入应按 URL 去重且仅追加新服务与新分类', () async {
    const CatalogData current = CatalogData(
      categories: <ServerCategory>[
        ServerCategory(
          id: 'cat_a',
          name: '生产环境',
          badge: 'A',
          colorValue: 0xFF0F766E,
          order: 0,
        ),
      ],
      services: <ServiceItem>[
        ServiceItem(
          id: 'svc_1',
          categoryId: 'cat_a',
          name: 'Monitor',
          url: 'https://monitor.example.com/',
          order: 0,
        ),
      ],
    );

    const CatalogData incoming = CatalogData(
      categories: <ServerCategory>[
        ServerCategory(
          id: 'incoming_a',
          name: '生产环境',
          badge: 'A',
          colorValue: 0xFF0F766E,
          order: 0,
        ),
        ServerCategory(
          id: 'incoming_b',
          name: '备用环境',
          badge: 'B',
          colorValue: 0xFF7C3AED,
          order: 1,
        ),
      ],
      services: <ServiceItem>[
        ServiceItem(
          id: 'dup_monitor',
          categoryId: 'incoming_a',
          name: 'Monitor 重复',
          url: 'https://monitor.example.com/',
          order: 0,
        ),
        ServiceItem(
          id: 'new_b_panel',
          categoryId: 'incoming_b',
          name: '备用面板',
          url: 'https://panel.backup.example.com/',
          order: 0,
          openMode: ServiceOpenMode.externalBrowser,
        ),
      ],
    );

    final String rawJson = repository.exportToJsonString(incoming);
    final (CatalogData merged, CatalogImportSummary summary) = repository
        .importFromJsonString(
          rawJson: rawJson,
          currentData: current,
          mode: CatalogImportMode.merge,
        );

    expect(summary.addedCategories, 1);
    expect(summary.addedServices, 1);
    expect(summary.skippedServices, 1);
    expect(merged.categories.length, 2);
    expect(merged.services.length, 2);
    final ServiceItem importedPanel = merged.services.firstWhere(
      (ServiceItem s) => s.url == 'https://panel.backup.example.com/',
    );
    expect(importedPanel.openMode, ServiceOpenMode.externalBrowser);
  });

  test('导入包含非法协议 URL 或不支持 Schema 版本时应拒绝并抛出 FormatException', () async {
    final CatalogData current = await repository.loadOrInitialize();

    const String invalidUrlJson = '''
{
  "schemaVersion": 1,
  "categories": [
    {"id": "c1", "name": "Test", "badge": "TS", "colorValue": 4278190080, "order": 0}
  ],
  "services": [
    {"id": "s1", "categoryId": "c1", "name": "Bad", "url": "javascript:alert(1)", "order": 0}
  ]
}
''';

    expect(
      () => repository.importFromJsonString(
        rawJson: invalidUrlJson,
        currentData: current,
        mode: CatalogImportMode.replace,
      ),
      throwsA(isA<FormatException>()),
    );

    const String badSchemaJson =
        '{"schemaVersion": 99, "categories": [], "services": []}';
    expect(
      () => repository.importFromJsonString(
        rawJson: badSchemaJson,
        currentData: current,
        mode: CatalogImportMode.replace,
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('导入包含重复分类名称时应拒绝，允许不同分类共用相同简写徽章', () async {
    final CatalogData current = await repository.loadOrInitialize();

    // 同名分类（忽略首尾空白与大小写）应被拒绝
    const String duplicateNameJson = '''
{
  "schemaVersion": 1,
  "categories": [
    {"id": "c1", "name": "HomeLab", "badge": "HOME", "colorValue": 4278190080, "order": 0},
    {"id": "c2", "name": " homelab ", "badge": "HL", "colorValue": 4278190080, "order": 1}
  ],
  "services": []
}
''';
    expect(
      () => repository.importFromJsonString(
        rawJson: duplicateNameJson,
        currentData: current,
        mode: CatalogImportMode.replace,
      ),
      throwsA(isA<FormatException>()),
    );

    // 名称不同但简写徽章相同时应允许正常导入
    const String sharedBadgeJson = '''
{
  "schemaVersion": 1,
  "categories": [
    {"id": "c1", "name": "Cluster A", "badge": "CL", "colorValue": 4278190080, "order": 0},
    {"id": "c2", "name": "Cluster B", "badge": "CL", "colorValue": 4278190080, "order": 1}
  ],
  "services": []
}
''';
    final (CatalogData imported, CatalogImportSummary summary) = repository
        .importFromJsonString(
          rawJson: sharedBadgeJson,
          currentData: current,
          mode: CatalogImportMode.replace,
        );
    expect(summary.addedCategories, 2);
    expect(imported.categories.length, 2);
  });
}
