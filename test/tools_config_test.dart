import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/app/providers.dart';
import 'package:pi_cloud_app/core/storage/app_storage.dart';
import 'package:pi_cloud_app/data/models/tools_config.dart';
import 'package:pi_cloud_app/data/repositories/catalog_repository.dart';
import 'package:pi_cloud_app/data/repositories/domain_repository.dart';
import 'package:pi_cloud_app/data/repositories/settings_repository.dart';
import 'package:pi_cloud_app/data/repositories/terminal_repository.dart';
import 'package:pi_cloud_app/data/repositories/tools_repository.dart';
import 'package:pi_cloud_app/data/repositories/unified_profile_service.dart';

/// 构造挂载临时存储目录的工具箱测试环境
({ProviderContainer container, AppStorage storage, ToolsRepository repo})
_createToolsEnv(String prefix) {
  final Directory tempDir = Directory.systemTemp.createTempSync(prefix);
  addTearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  final AppStorage storage = AppStorage(
    directoryProvider: () async => tempDir,
  );
  final ToolsRepository repo = ToolsRepository(storage: storage);
  final ProviderContainer container = ProviderContainer(
    overrides: [appStorageProvider.overrideWithValue(storage)],
  );
  addTearDown(container.dispose);
  return (container: container, storage: storage, repo: repo);
}

void main() {
  group('ToolsConfig 与 CustomOnlineTool 校验与顺序补齐', () {
    test('自定义工具 URL 与目标模板渲染应正确校验并替换占位符', () {
      expect(CustomOnlineTool.isValidHttpUrl('https://ssllabs.com/'), isTrue);
      expect(CustomOnlineTool.isValidHttpUrl('javascript:alert(1)'), isFalse);
      expect(
        CustomOnlineTool.isValidTargetTemplate(
          'https://example.com/?h={{host}}&p={{port}}',
        ),
        isTrue,
      );
      expect(CustomOnlineTool.isValidTargetTemplate('ftp://{{host}}'), isFalse);

      const CustomOnlineTool tool = CustomOnlineTool(
        id: 't1',
        name: 'SSL Labs',
        url: 'https://www.ssllabs.com/ssltest/',
        targetUrlTemplate:
            'https://www.ssllabs.com/ssltest/analyze.html?d={{host}}&p={{port}}',
        targetKindPreset: CustomToolTargetPreset.domainOnly,
      );
      expect(tool.hasTargetTemplate, isTrue);
      expect(tool.displayHost, 'www.ssllabs.com');
      expect(
        tool.renderTargetUrl(host: 'example.com', port: 443),
        'https://www.ssllabs.com/ssltest/analyze.html?d=example.com&p=443',
      );
      expect(
        tool.renderTargetUrl(host: '   ', port: 443),
        'https://www.ssllabs.com/ssltest/',
      );
    });

    test('resolveOrderedLocalIds 与 resolveOrderedOnlineIds 应保留顺序并补齐缺省项', () {
      const ToolsConfig config = ToolsConfig(
        localOrder: <String>[
          BuiltInToolIds.localRdap,
          'unknown_local',
          BuiltInToolIds.localRdap,
        ],
        onlineOrder: <String>['custom_1', BuiltInToolIds.onlineIpLeak],
        customOnlineTools: <CustomOnlineTool>[
          CustomOnlineTool(
            id: 'custom_1',
            name: 'Custom One',
            url: 'https://one.example.com/',
          ),
          CustomOnlineTool(
            id: 'custom_2',
            name: 'Custom Two',
            url: 'https://two.example.com/',
          ),
        ],
      );

      final List<String> localIds = config.resolveOrderedLocalIds();
      expect(localIds.first, BuiltInToolIds.localRdap);
      expect(localIds.length, BuiltInToolIds.defaultLocalOrder.length);

      final List<String> onlineIds = config.resolveOrderedOnlineIds();
      expect(onlineIds[0], 'custom_1');
      expect(onlineIds[1], BuiltInToolIds.onlineIpLeak);
      expect(onlineIds.last, 'custom_2');
      expect(
        onlineIds.length,
        BuiltInToolIds.defaultOnlineOrder.length + 2,
      );
    });
  });

  group('ToolsConfigNotifier 拖拽排序、禁启用、自定义增删改与恢复默认', () {
    test('应支持本地/在线重排、内置禁用但拒绝删除、自定义全生命周期管理与恢复默认', () async {
      final ({
        ProviderContainer container,
        AppStorage storage,
        ToolsRepository repo,
      })
      env = _createToolsEnv('picloud_tools_ctrl_');
      final ToolsConfigNotifier notifier = env.container.read(
        toolsConfigProvider.notifier,
      );

      // 本地工具拖拽重排：将 RDAP 移到 TCPing 位置
      expect(
        await notifier.reorderLocalTools(
          draggedId: BuiltInToolIds.localRdap,
          targetId: BuiltInToolIds.localTcping,
        ),
        isTrue,
      );
      await notifier.setLocalToolEnabled(BuiltInToolIds.localLan, false);

      // 新增自定义在线工具，并与内置在线工具混排
      final CustomOnlineTool? created = await notifier.addCustomOnlineTool(
        name: 'SSL Labs',
        url: 'https://www.ssllabs.com/ssltest/',
        subtitle: 'TLS 评级',
        iconKey: 'shield',
        targetUrlTemplate:
            'https://www.ssllabs.com/ssltest/analyze.html?d={{host}}',
        targetKindPreset: CustomToolTargetPreset.domainOnly,
      );
      expect(created, isNotNull);

      expect(
        await notifier.reorderOnlineTools(
          draggedId: created!.id,
          targetId: BuiltInToolIds.onlineIpCoffee,
        ),
        isTrue,
      );

      // 禁用内置在线工具并验证拒绝删除内置工具
      await notifier.setOnlineToolEnabled(BuiltInToolIds.onlineIpLeak, false);
      expect(
        await notifier.deleteCustomOnlineTool(BuiltInToolIds.onlineIpLeak),
        isFalse,
      );
      expect(
        await notifier.deleteCustomOnlineTool(BuiltInToolIds.localTcping),
        isFalse,
      );

      // 禁用并编辑自定义工具
      await notifier.setOnlineToolEnabled(created.id, false);
      expect(
        await notifier.updateCustomOnlineTool(
          created.copyWith(name: 'SSL Labs Pro'),
        ),
        isTrue,
      );

      ToolsConfig persisted = await env.repo.loadConfig();
      expect(
        persisted.resolveOrderedLocalIds().first,
        BuiltInToolIds.localRdap,
      );
      expect(persisted.isLocalToolEnabled(BuiltInToolIds.localLan), isFalse);
      expect(persisted.resolveOrderedOnlineIds().first, created.id);
      expect(persisted.isOnlineToolEnabled(BuiltInToolIds.onlineIpLeak), isFalse);
      expect(persisted.isOnlineToolEnabled(created.id), isFalse);
      expect(persisted.customOnlineTools.single.name, 'SSL Labs Pro');

      // 恢复内置默认：内置顺序与启用态恢复，保留自定义工具及其禁用态
      await notifier.resetBuiltInDefaults();
      persisted = await env.repo.loadConfig();
      expect(persisted.localOrder, isEmpty);
      expect(persisted.disabledLocalIds, isEmpty);
      expect(persisted.isOnlineToolEnabled(BuiltInToolIds.onlineIpLeak), isTrue);
      expect(persisted.customOnlineTools.length, 1);
      expect(persisted.isOnlineToolEnabled(created.id), isFalse);

      // 删除自定义工具并同步清理禁用残留
      expect(await notifier.deleteCustomOnlineTool(created.id), isTrue);
      persisted = await env.repo.loadConfig();
      expect(persisted.customOnlineTools, isEmpty);
      expect(persisted.disabledOnlineIds, isEmpty);
    });
  });

  group('UnifiedProfileService 工具箱配置备份与恢复', () {
    test('应导出并合并/覆盖恢复工具箱自定义排序、禁用与自定义在线工具', () async {
      final ({
        ProviderContainer container,
        AppStorage storage,
        ToolsRepository repo,
      })
      env = _createToolsEnv('picloud_tools_profile_');

      final UnifiedProfileService profileService = UnifiedProfileService(
        storage: env.storage,
        catalogRepository: CatalogRepository(storage: env.storage),
        domainRepository: DomainRepository(storage: env.storage),
        terminalRepository: TerminalRepository(storage: env.storage),
        settingsRepository: SettingsRepository(storage: env.storage),
        toolsRepository: env.repo,
      );

      // 写入工具配置并导出统一配置包 JSON
      await env.repo.saveConfig(
        const ToolsConfig(
          localOrder: <String>[
            BuiltInToolIds.localDns,
            BuiltInToolIds.localTcping,
          ],
          disabledLocalIds: <String>{BuiltInToolIds.localLan},
          onlineOrder: <String>['custom_a', BuiltInToolIds.onlineIpCoffee],
          disabledOnlineIds: <String>{BuiltInToolIds.onlineIpLeak},
          customOnlineTools: <CustomOnlineTool>[
            CustomOnlineTool(
              id: 'custom_a',
              name: 'My Check',
              url: 'https://check.example.com/',
              subtitle: 'Custom probe',
            ),
          ],
        ),
      );

      final String exported = await profileService.exportProfileJson();
      final Map<String, dynamic> decoded =
          jsonDecode(exported) as Map<String, dynamic>;
      expect(decoded['tools'], isA<Map<String, dynamic>>());

      // 切到另一份干净存储执行合并导入与覆盖导入
      final ({
        ProviderContainer container,
        AppStorage storage,
        ToolsRepository repo,
      })
      targetEnv = _createToolsEnv('picloud_tools_profile_target_');
      final UnifiedProfileService targetService = UnifiedProfileService(
        storage: targetEnv.storage,
        catalogRepository: CatalogRepository(storage: targetEnv.storage),
        domainRepository: DomainRepository(storage: targetEnv.storage),
        terminalRepository: TerminalRepository(storage: targetEnv.storage),
        settingsRepository: SettingsRepository(storage: targetEnv.storage),
        toolsRepository: targetEnv.repo,
      );

      final UnifiedProfileImportSummary mergeSummary = await targetService
          .importProfileJson(rawJson: exported, mode: CatalogImportMode.merge);
      expect(mergeSummary.addedCustomTools, 1);
      expect(mergeSummary.updatedTools, isTrue);

      // 重复合并导入相同 URL 的自定义工具应自动去重
      final UnifiedProfileImportSummary duplicateMerge = await targetService
          .importProfileJson(rawJson: exported, mode: CatalogImportMode.merge);
      expect(duplicateMerge.addedCustomTools, 0);

      final ToolsConfig loaded = await targetEnv.repo.loadConfig();
      expect(loaded.customOnlineTools.length, 1);
      expect(loaded.isLocalToolEnabled(BuiltInToolIds.localLan), isFalse);
      expect(loaded.isOnlineToolEnabled(BuiltInToolIds.onlineIpLeak), isFalse);
      expect(loaded.resolveOrderedLocalIds().first, BuiltInToolIds.localDns);
    });
  });
}
