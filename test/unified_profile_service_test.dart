import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pi_cloud_app/core/l10n/app_l10n.dart';
import 'package:pi_cloud_app/core/platform/profile_crypto_channel.dart';
import 'package:pi_cloud_app/core/storage/app_storage.dart';
import 'package:pi_cloud_app/core/utils/id_generator.dart';
import 'package:pi_cloud_app/core/web/webview_user_agent.dart';
import 'package:pi_cloud_app/data/models/app_settings.dart';
import 'package:pi_cloud_app/data/models/registered_domain.dart';
import 'package:pi_cloud_app/data/models/server_category.dart';
import 'package:pi_cloud_app/data/models/service_item.dart';
import 'package:pi_cloud_app/data/models/ssh_host.dart';
import 'package:pi_cloud_app/data/models/ssh_tunnel_rule.dart';
import 'package:pi_cloud_app/data/models/terminal_snippet.dart';
import 'package:pi_cloud_app/data/models/tools_config.dart';
import 'package:pi_cloud_app/data/models/wol_device.dart';
import 'package:pi_cloud_app/data/repositories/auth_repository.dart';
import 'package:pi_cloud_app/data/repositories/beszel_repository.dart';
import 'package:pi_cloud_app/data/repositories/catalog_repository.dart';
import 'package:pi_cloud_app/data/repositories/domain_repository.dart';
import 'package:pi_cloud_app/data/repositories/settings_repository.dart';
import 'package:pi_cloud_app/data/repositories/terminal_repository.dart';
import 'package:pi_cloud_app/data/repositories/tools_repository.dart';
import 'package:pi_cloud_app/data/repositories/unified_profile_service.dart';
import 'package:pi_cloud_app/data/repositories/wol_repository.dart';

void main() {
  late Directory tempDir;
  late AppStorage storage;
  late CatalogRepository catalogRepo;
  late DomainRepository domainRepo;
  late TerminalRepository terminalRepo;
  late SettingsRepository settingsRepo;
  late UnifiedProfileService profileService;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('picloud_profile_test_');
    storage = AppStorage(directoryProvider: () async => tempDir);
    catalogRepo = CatalogRepository(storage: storage);
    domainRepo = DomainRepository(storage: storage);
    terminalRepo = TerminalRepository(storage: storage);
    settingsRepo = SettingsRepository(storage: storage);
    profileService = UnifiedProfileService(
      storage: storage,
      catalogRepository: catalogRepo,
      domainRepository: domainRepo,
      terminalRepository: terminalRepo,
      settingsRepository: settingsRepo,
    );
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('导入统一配置 JSON（v1）可完整还原各模块，二次合并导入自动去重', () async {
    const String sampleProfile = '''
{
  "schemaVersion": 1,
  "catalog": {
    "categories": [
      {
        "id": "cat_1",
        "name": "生产环境",
        "badge": "MAIN",
        "colorValue": 4279203438,
        "order": 0,
        "authPortalUrl": "https://auth.example.com/"
      }
    ],
    "services": [
      {
        "id": "svc_1",
        "categoryId": "cat_1",
        "name": "Monitor",
        "url": "https://monitor.example.com/",
        "order": 0,
        "iconKey": "monitor",
        "pinned": true
      }
    ]
  },
  "sshHosts": [
    {
      "id": "ssh_1",
      "name": "主服务器",
      "badge": "MAIN",
      "colorValue": 4279203438,
      "host": "192.0.2.10",
      "port": 22,
      "username": "ubuntu",
      "authType": "privateKey",
      "note": "main-server"
    }
  ],
  "sshTunnels": [
    {
      "id": "tun_1",
      "hostId": "ssh_1",
      "name": "内网面板",
      "localPort": 18080,
      "remoteHost": "127.0.0.1",
      "remotePort": 8080,
      "scheme": "http"
    }
  ],
  "monitor": {
    "beszelHubUrl": "https://monitor.example.com/",
    "beszelAuthPortalUrl": "https://auth.example.com/"
  },
  "settings": {
    "themeMode": "dark",
    "localeCode": "en",
    "reduceMotion": true,
    "terminalThemeId": "slate_blue",
    "maxActiveTabs": 8
  }
}
''';

    final UnifiedProfileImportSummary first = await profileService
        .importProfileJson(
          rawJson: sampleProfile,
          mode: CatalogImportMode.replace,
        );
    expect(first.addedCategories, 1);
    expect(first.addedServices, 1);
    expect(first.addedSshHosts, 1);
    expect(first.addedTunnels, 1);
    expect(first.updatedMonitor, isTrue);
    expect(first.updatedSettings, isTrue);

    final CatalogData catalog = await catalogRepo.loadOrInitialize();
    final List<SshHost> hosts = await terminalRepo.loadHosts();
    final List<SshTunnelRule> tunnels = await terminalRepo.loadTunnelRules();
    final AppSettings settings = await settingsRepo.load();
    expect(catalog.services.first.url, 'https://monitor.example.com/');
    expect(hosts.first.host, '192.0.2.10');
    expect(tunnels.first.localPort, 18080);
    expect(settings.beszelHubUrl, 'https://monitor.example.com/');
    expect(settings.themeMode, ThemeMode.dark);
    expect(settings.localeCode, AppL10n.localeEn);
    expect(settings.reduceMotion, isTrue);
    expect(settings.terminalThemeId, 'slate_blue');
    expect(settings.maxActiveTabs, 8);

    // 再次以 merge 模式导入同一份配置应全部识别为重复而跳过
    final UnifiedProfileImportSummary second = await profileService
        .importProfileJson(
          rawJson: sampleProfile,
          mode: CatalogImportMode.merge,
        );
    expect(second.addedServices, 0);
    expect(second.skippedServices, 1);
    expect(second.addedSshHosts, 0);
    expect(second.skippedSshHosts, 1);
    expect(second.addedTunnels, 0);

    // 导出的统一 JSON 应为 schemaVersion 1 且默认不含私钥或密码字段，同时保留语言偏好
    final String exported = await profileService.exportProfileJson();
    final Map<String, dynamic> exportedMap =
        jsonDecode(exported) as Map<String, dynamic>;
    expect(exportedMap['schemaVersion'], 1);
    final Map<String, dynamic> exportedSettings =
        exportedMap['settings'] as Map<String, dynamic>;
    expect(exportedSettings['localeCode'], AppL10n.localeEn);
    expect(exportedSettings['reduceMotion'], isTrue);
    expect(exportedMap.containsKey('credentials'), isFalse);
    expect(exported.contains('privateKeyPem'), isFalse);
    expect(exported.contains('password'), isFalse);
  });

  test('非 v1 版本配置 JSON 应被拒绝并抛出 FormatException', () async {
    const String unsupportedV2 = '''
{
  "schemaVersion": 2,
  "catalog": {"categories": [], "services": []}
}
''';

    expect(
      () => UnifiedProfileService.inspectProfileJson(unsupportedV2),
      throwsFormatException,
    );
    await expectLater(
      profileService.importProfileJson(
        rawJson: unsupportedV2,
        mode: CatalogImportMode.merge,
      ),
      throwsFormatException,
    );
  });

  test('标准通用 schemaVersion 1 完整配置包应能合法导入并汇总各模块数量', () async {
    const String sampleV1 = '''
{
  "schemaVersion": 1,
  "catalog": {
    "categories": [
      {"id": "c_prod", "name": "生产环境", "badge": "PROD", "colorValue": 4279203438, "order": 0},
      {"id": "c_edge", "name": "边缘网关", "badge": "EDGE", "colorValue": 4280640491, "order": 1}
    ],
    "services": [
      {"id": "s_1", "categoryId": "c_prod", "name": "Dashboard", "url": "https://dash.example.com/", "order": 0},
      {"id": "s_2", "categoryId": "c_prod", "name": "Metrics", "url": "https://metrics.example.com/", "order": 1},
      {"id": "s_3", "categoryId": "c_edge", "name": "Gateway", "url": "https://gw.example.com/", "order": 0}
    ]
  },
  "sshHosts": [
    {"id": "h_prod", "name": "Prod App", "badge": "PROD", "host": "10.0.1.10", "port": 22, "username": "ops", "authType": "password", "order": 0},
    {"id": "h_edge", "name": "Edge GW", "badge": "EDGE", "host": "10.0.2.10", "port": 22, "username": "ops", "authType": "privateKey", "order": 1}
  ],
  "monitor": {
    "beszelHubUrl": "https://beszel.example.com",
    "beszelAuthPortalUrl": "https://auth.example.com",
    "hostBindings": {"sys_1": "h_prod"}
  }
}
''';

    final UnifiedProfileImportSummary summary = await profileService
        .importProfileJson(rawJson: sampleV1, mode: CatalogImportMode.replace);
    expect(summary.addedCategories, 2);
    expect(summary.addedServices, 3);
    expect(summary.addedSshHosts, 2);
    expect(summary.updatedMonitor, isTrue);
  });

  group('AppSettings 与 AppL10n 多语言解析', () {
    tearDown(() {
      AppL10n.syncFromLocaleCode(AppL10n.localeZh);
    });

    test('AppSettings.localeCode 正确持久化并在非法值时回退 system', () {
      const AppSettings defaultSettings = AppSettings();
      expect(defaultSettings.localeCode, AppL10n.localeSystem);

      final AppSettings restoredEn = AppSettings.fromJson(<String, dynamic>{
        'localeCode': 'en',
      });
      expect(restoredEn.localeCode, AppL10n.localeEn);
      expect(restoredEn.toJson()['localeCode'], AppL10n.localeEn);

      final AppSettings restoredInvalid = AppSettings.fromJson(
        <String, dynamic>{'localeCode': 'fr_FR'},
      );
      expect(restoredInvalid.localeCode, AppL10n.localeSystem);
    });

    test('AppL10n 支持中英文切换、跟随系统解析以及无上下文文案输出', () {
      expect(AppL10n.resolveAppLocale(AppL10n.localeSystem), isNull);
      expect(AppL10n.resolveAppLocale(AppL10n.localeZh), const Locale('zh'));
      expect(AppL10n.resolveAppLocale(AppL10n.localeEn), const Locale('en'));

      AppL10n.syncFromLocaleCode(
        AppL10n.localeSystem,
        platformLocale: const Locale('en', 'US'),
      );
      expect(AppL10n.current.localeName, 'en');
      expect(AppL10n.current.navServices, 'Services');

      const UnifiedProfileImportSummary summary = UnifiedProfileImportSummary(
        addedCategories: 1,
        addedServices: 2,
        updatedSettings: true,
      );
      expect(summary.toReadableMessage(), contains('1 category'));
      expect(summary.toReadableMessage(), contains('2 services'));

      AppL10n.syncFromLocaleCode(
        AppL10n.localeSystem,
        platformLocale: const Locale('zh', 'CN'),
      );
      expect(AppL10n.current.localeName, 'zh');
      expect(AppL10n.current.navServices, '服务');
      expect(summary.toReadableMessage(), contains('分类 1'));
      expect(summary.toReadableMessage(), contains('服务 2'));
    });
    test('AppSettings 浏览器 UA 字段支持持久化与非法值回退', () {
      const AppSettings defaultSettings = AppSettings();
      expect(
        defaultSettings.browserUserAgentPreset,
        WebViewUserAgent.presetSystem,
      );
      expect(defaultSettings.browserCustomUserAgent, isEmpty);

      final AppSettings restored = AppSettings.fromJson(<String, dynamic>{
        'browserUserAgentPreset': WebViewUserAgent.presetCustom,
        'browserCustomUserAgent': 'PiCloudTest/1.0\r\nBadLine',
      });
      expect(restored.browserUserAgentPreset, WebViewUserAgent.presetCustom);
      expect(restored.browserCustomUserAgent, 'PiCloudTest/1.0 BadLine');
      expect(
        restored.toJson()['browserUserAgentPreset'],
        WebViewUserAgent.presetCustom,
      );

      final AppSettings invalidPreset = AppSettings.fromJson(<String, dynamic>{
        'browserUserAgentPreset': 'not_a_preset',
      });
      expect(
        invalidPreset.browserUserAgentPreset,
        WebViewUserAgent.presetSystem,
      );
    });

    test('统一配置包支持浏览器 UA 导出导入并在缺省时兼容旧配置', () async {
      await settingsRepo.save(
        const AppSettings(
          browserUserAgentPreset: WebViewUserAgent.presetCustom,
          browserCustomUserAgent: 'CustomOpsAgent/3.1',
        ),
      );

      final String exported = await profileService.exportProfileJson();
      final Map<String, dynamic> exportedMap =
          jsonDecode(exported) as Map<String, dynamic>;
      final Map<String, dynamic> exportedSettings =
          exportedMap['settings'] as Map<String, dynamic>;
      expect(
        exportedSettings['browserUserAgentPreset'],
        WebViewUserAgent.presetCustom,
      );
      expect(
        exportedSettings['browserCustomUserAgent'],
        'CustomOpsAgent/3.1',
      );

      // 重置为系统默认后重新导入，应完整恢复自定义 UA
      await settingsRepo.save(const AppSettings());
      await profileService.importProfileJson(
        rawJson: exported,
        mode: CatalogImportMode.replace,
      );
      final AppSettings restored = await settingsRepo.load();
      expect(restored.browserUserAgentPreset, WebViewUserAgent.presetCustom);
      expect(restored.browserCustomUserAgent, 'CustomOpsAgent/3.1');

      // 缺少 UA 字段的 v1 配置包以 replace 模式导入时应安全回退系统默认
      const String minimalV1WithoutUa = '''
{
  "schemaVersion": 1,
  "catalog": {"categories": [], "services": []},
  "settings": {"themeMode": "light"}
}
''';
      await profileService.importProfileJson(
        rawJson: minimalV1WithoutUa,
        mode: CatalogImportMode.replace,
      );
      final AppSettings resetSettings = await settingsRepo.load();
      expect(
        resetSettings.browserUserAgentPreset,
        WebViewUserAgent.presetSystem,
      );
      expect(resetSettings.browserCustomUserAgent, isEmpty);
    });

    test('统一配置包支持已登记域名导出、合并去重、覆盖替换与非法域名校验', () async {
      await domainRepo.saveDomains(<RegisteredDomain>[
        RegisteredDomain(
          id: 'dom_1',
          domain: 'example.com',
          order: 0,
          note: '主站域名',
          registrar: 'Cloudflare',
          dnsProvider: 'Cloudflare',
          expiresAt: DateTime.utc(2028, 6, 15, 23, 59, 59),
        ),
        const RegisteredDomain(
          id: 'dom_2',
          domain: 'example.org',
          order: 1,
          note: '邮箱域名',
          registrar: 'Porkbun',
          dnsProvider: 'DNSPod',
        ),
      ]);

      final String exported = await profileService.exportProfileJson();
      final Map<String, dynamic> exportedMap =
          jsonDecode(exported) as Map<String, dynamic>;
      final List<dynamic> exportedDomains =
          exportedMap['domains'] as List<dynamic>;
      expect(exportedDomains.length, 2);
      expect(
        (exportedDomains.first as Map<String, dynamic>)['domain'],
        'example.com',
      );

      // 合并导入包含 1 条重复（大小写不同）与 1 条新增域名的配置包
      const String mergePayload = '''
{
  "schemaVersion": 1,
  "domains": [
    {
      "id": "dom_dup",
      "domain": "EXAMPLE.COM",
      "note": "重复项"
    },
    {
      "id": "dom_3",
      "domain": "https://Sub.Example.Net/path",
      "note": "新增测试",
      "registrar": "Namecheap"
    }
  ]
}
''';
      final UnifiedProfileImportSummary mergeSummary = await profileService
          .importProfileJson(
            rawJson: mergePayload,
            mode: CatalogImportMode.merge,
          );
      expect(mergeSummary.addedDomains, 1);
      expect(mergeSummary.skippedDomains, 1);

      final List<RegisteredDomain> merged = await domainRepo.loadDomains();
      expect(merged.map((RegisteredDomain d) => d.domain).toList(), <String>[
        'example.com',
        'example.org',
        'sub.example.net',
      ]);
      expect(merged.first.registrar, 'Cloudflare');
      expect(merged.last.registrar, 'Namecheap');

      // 覆盖模式应完整替换原域名列表并恢复导出内容
      final UnifiedProfileImportSummary replaceSummary = await profileService
          .importProfileJson(
            rawJson: exported,
            mode: CatalogImportMode.replace,
          );
      expect(replaceSummary.addedDomains, 2);
      final List<RegisteredDomain> restored = await domainRepo.loadDomains();
      expect(restored.length, 2);
      expect(restored.first.expiresAt, DateTime.utc(2028, 6, 15, 23, 59, 59));

      // 包含纯 IP 等非法域名条目时应抛出 FormatException
      const String invalidPayload = '''
{
  "schemaVersion": 1,
  "domains": [
    { "domain": "192.168.1.1" }
  ]
}
''';
      expect(
        () => profileService.importProfileJson(
          rawJson: invalidPayload,
          mode: CatalogImportMode.merge,
        ),
        throwsFormatException,
      );
    });

    test('v1 覆盖模式缺省模块应清空旧残留，合并模式重映射 SSH hostId 外键', () async {
      final ToolsRepository toolsRepo = ToolsRepository(storage: storage);
      await terminalRepo.saveHosts(const <SshHost>[
        SshHost(
          id: 'local_h1',
          name: 'Local Prod',
          badge: 'PROD',
          colorValue: 0xFF0F766E,
          host: '10.0.1.10',
          port: 22,
          username: 'ops',
        ),
      ]);
      await terminalRepo.saveSftpBookmarks('local_h1', <String>['/srv/old']);
      await terminalRepo.saveTrackedSystemdServices('local_h1', <String>[
        'nginx',
      ]);
      await BeszelRepository.saveHostBindings(storage, <String, String>{
        'sys_old': 'local_h1',
      });
      await toolsRepo.saveConfig(
        const ToolsConfig(
          disabledLocalIds: <String>{BuiltInToolIds.localTcping},
        ),
      );

      // 合并模式导入同端点主机但来源 ID 不同，关联隧道/书签/监控绑定均应重映射至 local_h1
      const String mergeWithDifferentHostId = '''
{
  "schemaVersion": 1,
  "sshHosts": [
    {"id": "remote_h1", "name": "Prod Dup", "badge": "PROD", "host": "10.0.1.10", "port": 22, "username": "ops", "authType": "password"}
  ],
  "sshTunnels": [
    {"id": "t_1", "hostId": "remote_h1", "name": "Admin", "localPort": 18080, "remotePort": 8080}
  ],
  "sftpBookmarks": {
    "remote_h1": ["/etc/app"]
  },
  "trackedSystemdServices": {
    "remote_h1": ["docker"]
  },
  "monitor": {
    "beszelHubUrl": "https://beszel.example.com",
    "hostBindings": {"sys_new": "remote_h1"}
  }
}
''';
      await profileService.importProfileJson(
        rawJson: mergeWithDifferentHostId,
        mode: CatalogImportMode.merge,
      );

      final List<SshTunnelRule> tunnels = await terminalRepo.loadTunnelRules();
      expect(tunnels.single.hostId, 'local_h1');
      final List<String> mergedBookmarks = await terminalRepo.loadSftpBookmarks(
        'local_h1',
      );
      expect(mergedBookmarks, containsAll(<String>['/srv/old', '/etc/app']));
      final List<String> mergedUnits = await terminalRepo
          .loadTrackedSystemdServices('local_h1');
      expect(mergedUnits, containsAll(<String>['nginx', 'docker']));
      final Map<String, String> mergedBindings =
          await BeszelRepository.loadHostBindings(storage);
      expect(mergedBindings['sys_new'], 'local_h1');

      // 覆盖模式省略可选段时应清空旧书签、关注服务、监控绑定与工具箱自定义项
      const String minimalReplaceV1 = '''
{
  "schemaVersion": 1,
  "catalog": {"categories": [], "services": []},
  "sshHosts": []
}
''';
      await profileService.importProfileJson(
        rawJson: minimalReplaceV1,
        mode: CatalogImportMode.replace,
      );
      expect(await terminalRepo.loadAllSftpBookmarks(), isEmpty);
      expect(await terminalRepo.loadAllTrackedSystemdServices(), isEmpty);
      expect(await BeszelRepository.loadHostBindings(storage), isEmpty);
      expect((await toolsRepo.loadConfig()).hasCustomizations, isFalse);
    });

    test('模型 fromJson 缺失必填字段时抛出 FormatException 而非 TypeError', () {
      expect(
        () => ServerCategory.fromJson(const <String, dynamic>{'id': 'c1'}),
        throwsFormatException,
      );
      expect(
        () => ServiceItem.fromJson(const <String, dynamic>{'id': 's1'}),
        throwsFormatException,
      );
      expect(
        () => SshHost.fromJson(const <String, dynamic>{'id': 'h1'}),
        throwsFormatException,
      );
      expect(
        () => SshTunnelRule.fromJson(const <String, dynamic>{'id': 't1'}),
        throwsFormatException,
      );
      expect(
        () => TerminalSnippet.fromJson(const <String, dynamic>{'id': 'sn1'}),
        throwsFormatException,
      );
    });

    test('settings_v1.json 损坏时 SettingsRepository.load 仍从安全存储恢复生物识别锁开关', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      FlutterSecureStorage.setMockInitialValues(<String, String>{
        'pi_cloud_biometric_lock_enabled': 'true',
      });
      final Directory dataDir = Directory(
        '${tempDir.path}${Platform.pathSeparator}pi_cloud_data',
      );
      await dataDir.create(recursive: true);
      final File corruptedSettings = File(
        '${dataDir.path}${Platform.pathSeparator}${SettingsRepository.storageFileName}',
      );
      await corruptedSettings.writeAsString('{broken-json');

      final AppSettings recovered = await settingsRepo.load();
      expect(recovered.biometricLockEnabled, isTrue);
    });

    test('统一配置包支持 WoL 设备与 SSH jumpHostId 导出、合并重映射及覆盖替换', () async {
      final WolRepository wolRepo = WolRepository(storage: storage);
      await terminalRepo.saveHosts(const <SshHost>[
        SshHost(
          id: 'local_bastion',
          name: 'Bastion',
          badge: 'EDGE',
          colorValue: 0xFF0F766E,
          host: '198.51.100.10',
          port: 22,
          username: 'ops',
        ),
      ]);
      await wolRepo.saveDevices(const <WolDevice>[
        WolDevice(
          id: 'wol_local_1',
          name: 'NAS',
          macAddress: 'AA:BB:CC:DD:EE:01',
          mode: WolMode.localUdp,
          broadcastAddress: '192.168.1.255',
          port: 9,
          lastWokenAtIso: '2026-12-12T00:00:00Z',
        ),
      ]);

      // 导出时应包含 wolDevices 且剥离本机运行态 lastWokenAtIso
      final String exported = await profileService.exportProfileJson();
      final Map<String, dynamic> exportedMap =
          jsonDecode(exported) as Map<String, dynamic>;
      final List<dynamic> exportedWol =
          exportedMap['wolDevices'] as List<dynamic>;
      expect(exportedWol.length, 1);
      expect(
        (exportedWol.first as Map<String, dynamic>).containsKey(
          'lastWokenAtIso',
        ),
        isFalse,
      );

      // 合并模式导入：远端跳板主机与 local_bastion 同端点，应重映射下游 router.jumpHostId 与 WoL sshHostId
      const String mergePayload = '''
{
  "schemaVersion": 1,
  "sshHosts": [
    {"id": "remote_bastion", "name": "Bastion Copy", "badge": "EDGE", "host": "198.51.100.10", "port": 22, "username": "ops", "authType": "privateKey"},
    {"id": "remote_router", "name": "Home Router", "badge": "LAN", "host": "127.0.0.1", "port": 2222, "username": "root", "authType": "privateKey", "jumpHostId": "remote_bastion"}
  ],
  "wolDevices": [
    {"id": "w_dup", "name": "NAS Dup", "macAddress": "aa-bb-cc-dd-ee-01", "mode": "localUdp", "broadcastAddress": "192.168.1.255", "port": 9},
    {"id": "w_relay", "name": "Workstation", "macAddress": "00-00-5e-00-53-01", "mode": "sshRelay", "sshHostId": "remote_router", "relayMethod": "autoTool", "relayInterface": "br-lan"}
  ]
}
''';
      final UnifiedProfileImportSummary mergeSummary = await profileService
          .importProfileJson(
            rawJson: mergePayload,
            mode: CatalogImportMode.merge,
          );
      expect(mergeSummary.addedSshHosts, 1);
      expect(mergeSummary.skippedSshHosts, 1);
      expect(mergeSummary.addedWolDevices, 1);
      expect(mergeSummary.skippedWolDevices, 1);

      final List<SshHost> mergedHosts = await terminalRepo.loadHosts();
      final SshHost importedRouter = mergedHosts.firstWhere(
        (SshHost h) => h.id == 'remote_router',
      );
      expect(importedRouter.jumpHostId, 'local_bastion');

      final List<WolDevice> mergedWol = await wolRepo.loadDevices();
      expect(mergedWol.length, 2);
      expect(mergedWol.last.macAddress, '00:00:5E:00:53:01');
      expect(mergedWol.last.sshHostId, 'remote_router');

      // 覆盖模式缺省 wolDevices 时应清空旧设备
      const String emptyReplace = '''
{
  "schemaVersion": 1,
  "catalog": {"categories": [], "services": []},
  "sshHosts": []
}
''';
      await profileService.importProfileJson(
        rawJson: emptyReplace,
        mode: CatalogImportMode.replace,
      );
      expect(await wolRepo.loadDevices(), isEmpty);
    });

    test('统一配置包导入应校验 SSH 主机别名唯一，并允许不同主机共用相同徽章', () async {
      // 1. 同一份配置包内存在重复 SSH 主机别名（忽略大小写）应被拒绝
      const String duplicateInFile = '''
{
  "schemaVersion": 1,
  "sshHosts": [
    {"id": "h1", "name": "Edge-01", "badge": "EDGE", "host": "10.0.0.1", "port": 22, "username": "root", "authType": "password"},
    {"id": "h2", "name": " edge-01 ", "badge": "CORE", "host": "10.0.0.2", "port": 22, "username": "root", "authType": "password"}
  ]
}
''';
      await expectLater(
        profileService.importProfileJson(
          rawJson: duplicateInFile,
          mode: CatalogImportMode.replace,
        ),
        throwsA(isA<FormatException>()),
      );

      // 2. 名称不同但共用同一徽章时允许正常导入
      const String sharedBadgePayload = '''
{
  "schemaVersion": 1,
  "sshHosts": [
    {"id": "h1", "name": "Router", "badge": "HOME", "host": "192.168.1.1", "port": 22, "username": "root", "authType": "privateKey"},
    {"id": "h2", "name": "NAS", "badge": "HOME", "host": "192.168.1.2", "port": 22, "username": "root", "authType": "privateKey"}
  ]
}
''';
      final UnifiedProfileImportSummary replaceSummary = await profileService
          .importProfileJson(
            rawJson: sharedBadgePayload,
            mode: CatalogImportMode.replace,
          );
      expect(replaceSummary.addedSshHosts, 2);

      // 3. 合并导入时，不同连接地址却与本地已有主机同名的条目应被拒绝
      const String mergeNameConflict = '''
{
  "schemaVersion": 1,
  "sshHosts": [
    {"id": "h3", "name": "router", "badge": "EDGE", "host": "10.10.10.1", "port": 22, "username": "ops", "authType": "password"}
  ]
}
''';
      await expectLater(
        profileService.importProfileJson(
          rawJson: mergeNameConflict,
          mode: CatalogImportMode.merge,
        ),
        throwsA(isA<FormatException>()),
      );
      expect((await terminalRepo.loadHosts()).length, 2);
    });

    test('支持可选导出与恢复全部敏感凭据（明文模式与合并去重补齐）', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      FlutterSecureStorage.setMockInitialValues(<String, String>{});

      final AuthRepository authRepo = AuthRepository();
      final WolRepository wolRepo = WolRepository(storage: storage);
      final UnifiedProfileService secretsService = UnifiedProfileService(
        storage: storage,
        catalogRepository: catalogRepo,
        domainRepository: domainRepo,
        terminalRepository: terminalRepo,
        settingsRepository: settingsRepo,
        authRepository: authRepo,
        wolRepository: wolRepo,
      );

      // 准备本地分类门户、SSH 主机、WoL 设备与对应三类敏感凭据
      await catalogRepo.save(
        const CatalogData(
          categories: <ServerCategory>[
            ServerCategory(
              id: 'cat_auth',
              name: '生产环境',
              badge: 'PROD',
              colorValue: 0xFF0F766E,
              order: 0,
              authPortalUrl: 'https://auth.example.com/',
            ),
          ],
          services: <ServiceItem>[],
        ),
      );
      await terminalRepo.saveHosts(const <SshHost>[
        SshHost(
          id: 'h_ssh_1',
          name: 'Main',
          badge: 'PROD',
          colorValue: 0xFF0F766E,
          host: '192.0.2.20',
          port: 22,
          username: 'ops',
          authType: SshAuthType.privateKey,
        ),
      ]);
      await wolRepo.saveDevices(const <WolDevice>[
        WolDevice(
          id: 'wol_1',
          name: 'Workstation',
          macAddress: 'AA:BB:CC:DD:EE:FF',
          mode: WolMode.localUdp,
          broadcastAddress: '192.168.1.255',
          port: 9,
        ),
      ]);
      await terminalRepo.saveCredential(
        'h_ssh_1',
        const SshHostCredential(
          password: 'ssh-secret-password',
          privateKeyPem: '-----BEGIN OPENSSH PRIVATE KEY-----\nDEMO\n-----END OPENSSH PRIVATE KEY-----',
          passphrase: 'key-passphrase',
        ),
      );
      await authRepo.saveCredential(
        portalUrl: 'https://auth.example.com/',
        credential: const SavedAutheliaCredential(
          username: 'admin',
          password: 'portal-secret-password',
          keepMeLoggedIn: true,
        ),
      );
      await wolRepo.saveSecureOnPassword('wol_1', '11:22:33:44:55:66');

      // 默认导出不包含凭据
      final String sanitized = await secretsService.exportProfileJson();
      expect(
        UnifiedProfileService.inspectProfileJson(sanitized).hasCredentials,
        isFalse,
      );
      expect(sanitized.contains('ssh-secret-password'), isFalse);
      expect(sanitized.contains('portal-secret-password'), isFalse);
      expect(sanitized.contains('11:22:33:44:55:66'), isFalse);

      // 显式开启含凭据明文导出，应包含全部三类凭据
      final String withSecrets = await secretsService.exportProfileJson(
        includeSecrets: true,
      );
      final ProfileCredentialsInspection inspection =
          UnifiedProfileService.inspectProfileJson(withSecrets);
      expect(inspection.hasCredentials, isTrue);
      expect(inspection.isEncrypted, isFalse);

      // 清空 Keystore 后以 replace 模式导入，应完整恢复 3 项凭据
      FlutterSecureStorage.setMockInitialValues(<String, String>{});
      final UnifiedProfileImportSummary replaceSummary = await secretsService
          .importProfileJson(
            rawJson: withSecrets,
            mode: CatalogImportMode.replace,
          );
      expect(replaceSummary.importedCredentials, 3);
      final SshHostCredential? restoredSsh = await terminalRepo.readCredential(
        'h_ssh_1',
      );
      expect(restoredSsh?.password, 'ssh-secret-password');
      expect(restoredSsh?.passphrase, 'key-passphrase');
      expect(restoredSsh?.hasPrivateKey, isTrue);
      final SavedAutheliaCredential? restoredPortal = await authRepo
          .readSavedCredential('https://auth.example.com/');
      expect(restoredPortal?.username, 'admin');
      expect(restoredPortal?.password, 'portal-secret-password');
      expect(
        await wolRepo.readSecureOnPassword('wol_1'),
        '11:22:33:44:55:66',
      );

      // 合并模式导入：已存在本机凭据的主机保留原凭据，缺失凭据的设备按重映射 ID 补齐
      await terminalRepo.saveCredential(
        'h_ssh_1',
        const SshHostCredential(password: 'local-kept-password'),
      );
      await wolRepo.deleteSecureOnPassword('wol_1');
      final UnifiedProfileImportSummary mergeSummary = await secretsService
          .importProfileJson(
            rawJson: withSecrets,
            mode: CatalogImportMode.merge,
          );
      expect(mergeSummary.importedCredentials, 1);
      expect(
        (await terminalRepo.readCredential('h_ssh_1'))?.password,
        'local-kept-password',
      );
      expect(
        await wolRepo.readSecureOnPassword('wol_1'),
        '11:22:33:44:55:66',
      );
    });

    test('支持口令加密凭据导出、错误口令拒绝不脏写及正确口令完整解密恢复', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      FlutterSecureStorage.setMockInitialValues(<String, String>{});

      // 通过测试 BinaryMessenger 模拟原生加解密通道契约
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(ProfileCryptoChannel.channel, (
            MethodCall call,
          ) async {
            final Map<Object?, Object?> args =
                call.arguments as Map<Object?, Object?>;
            if (call.method == 'encryptJson') {
              final String plaintext = args['plaintext'] as String;
              final String passphrase = args['passphrase'] as String;
              final String encoded = base64Encode(
                utf8.encode('$passphrase::$plaintext'),
              );
              return <String, Object>{
                'encrypted': true,
                'kdf': ProfileCryptoChannel.kdfPbkdf2HmacSha256,
                'iterations': ProfileCryptoChannel.defaultIterations,
                'cipher': ProfileCryptoChannel.cipherAes256Gcm,
                'salt': base64Encode(utf8.encode('test-salt-16byte')),
                'iv': base64Encode(utf8.encode('test-iv-12by')),
                'ciphertext': encoded,
              };
            }
            if (call.method == 'decryptJson') {
              final String passphrase = args['passphrase'] as String;
              final String ciphertext = args['ciphertext'] as String;
              final String raw = utf8.decode(base64Decode(ciphertext));
              final String prefix = '$passphrase::';
              if (!raw.startsWith(prefix)) {
                throw PlatformException(code: 'INVALID_PASSPHRASE');
              }
              return raw.substring(prefix.length);
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(ProfileCryptoChannel.channel, null);
      });

      await terminalRepo.saveHosts(const <SshHost>[
        SshHost(
          id: 'h_enc_1',
          name: 'Encrypted Host',
          badge: 'SEC',
          colorValue: 0xFF0F766E,
          host: '198.51.100.20',
          port: 22,
          username: 'root',
        ),
      ]);
      await terminalRepo.saveCredential(
        'h_enc_1',
        const SshHostCredential(password: 'top-secret-pass'),
      );

      final String encryptedProfile = await profileService.exportProfileJson(
        includeSecrets: true,
        encryptionPassphrase: 'backup-pass-123',
      );
      expect(encryptedProfile.contains('top-secret-pass'), isFalse);
      final ProfileCredentialsInspection inspection =
          UnifiedProfileService.inspectProfileJson(encryptedProfile);
      expect(inspection.hasCredentials, isTrue);
      expect(inspection.isEncrypted, isTrue);

      // 本地改写数据后使用错误口令尝试 replace 导入：必须失败且不破坏已有本地主机
      await terminalRepo.saveHosts(const <SshHost>[
        SshHost(
          id: 'h_existing',
          name: 'Keep Me',
          badge: 'OLD',
          colorValue: 0xFF0F766E,
          host: '10.0.0.99',
          port: 22,
          username: 'ops',
        ),
      ]);
      FlutterSecureStorage.setMockInitialValues(<String, String>{});

      await expectLater(
        profileService.importProfileJson(
          rawJson: encryptedProfile,
          mode: CatalogImportMode.replace,
          decryptionPassphrase: 'wrong-pass',
        ),
        throwsFormatException,
      );
      expect((await terminalRepo.loadHosts()).single.id, 'h_existing');

      // 使用正确口令导入，应解密并完整还原主机与密码
      final UnifiedProfileImportSummary restoredSummary = await profileService
          .importProfileJson(
            rawJson: encryptedProfile,
            mode: CatalogImportMode.replace,
            decryptionPassphrase: 'backup-pass-123',
          );
      expect(restoredSummary.addedSshHosts, 1);
      expect(restoredSummary.importedCredentials, 1);
      expect(
        (await terminalRepo.readCredential('h_enc_1'))?.password,
        'top-secret-pass',
      );
    });

    test('IdGenerator 生成合规唯一 UUID v4，含凭据覆盖迁移自动清理旧 ID 孤儿凭据', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      FlutterSecureStorage.setMockInitialValues(<String, String>{});

      final Set<String> generated = <String>{};
      for (int i = 0; i < 100; i += 1) {
        final String id = IdGenerator.uuidV4();
        expect(IdGenerator.isUuidV4(id), isTrue);
        generated.add(id);
      }
      expect(generated.length, 100);

      // 准备旧语义化 ID 主机与凭据
      await terminalRepo.saveHosts(const <SshHost>[
        SshHost(
          id: 'ssh_old_legacy',
          name: 'Legacy Host',
          badge: 'OLD',
          colorValue: 0xFF0F766E,
          host: '198.51.100.30',
          port: 22,
          username: 'ops',
        ),
      ]);
      await terminalRepo.saveCredential(
        'ssh_old_legacy',
        const SshHostCredential(password: 'old-password'),
      );

      // 以含凭据的新 UUID 配置覆盖导入，旧 ID 孤儿凭据应自动清理，新 UUID 凭据正确写入
      final String newHostUuid = IdGenerator.uuidV4();
      final String migratedProfile = jsonEncode(<String, dynamic>{
        'schemaVersion': 1,
        'sshHosts': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': newHostUuid,
            'name': 'Legacy Host',
            'badge': 'OLD',
            'host': '198.51.100.30',
            'port': 22,
            'username': 'ops',
            'authType': 'password',
          },
        ],
        'domains': <Map<String, dynamic>>[
          <String, dynamic>{'id': '', 'domain': 'uuid-test.example.com'},
        ],
        'credentials': <String, dynamic>{
          'sshHosts': <String, dynamic>{
            newHostUuid: <String, dynamic>{'password': 'old-password'},
          },
        },
      });
      await profileService.importProfileJson(
        rawJson: migratedProfile,
        mode: CatalogImportMode.replace,
      );

      expect(await terminalRepo.readCredential('ssh_old_legacy'), isNull);
      expect(
        (await terminalRepo.readCredential(newHostUuid))?.password,
        'old-password',
      );
      final List<RegisteredDomain> importedDomains = await domainRepo
          .loadDomains();
      expect(IdGenerator.isUuidV4(importedDomains.single.id), isTrue);
    });

    test('docs/example-profile.json 脱敏示例配置应合法导入且不含凭据，并校验设置文件 schemaVersion', () async {
      final File exampleFile = File('docs/example-profile.json');
      expect(await exampleFile.exists(), isTrue);

      final String rawExample = await exampleFile.readAsString();
      final ProfileCredentialsInspection inspection =
          UnifiedProfileService.inspectProfileJson(rawExample);
      expect(inspection.hasCredentials, isFalse);
      expect(inspection.isEncrypted, isFalse);

      final ToolsRepository toolsRepo = ToolsRepository(storage: storage);
      final WolRepository wolRepo = WolRepository(storage: storage);
      final UnifiedProfileService fullProfileService = UnifiedProfileService(
        storage: storage,
        catalogRepository: catalogRepo,
        domainRepository: domainRepo,
        terminalRepository: terminalRepo,
        settingsRepository: settingsRepo,
        toolsRepository: toolsRepo,
        wolRepository: wolRepo,
      );

      final UnifiedProfileImportSummary summary = await fullProfileService
          .importProfileJson(
            rawJson: rawExample,
            mode: CatalogImportMode.replace,
          );
      expect(summary.addedCategories, 2);
      expect(summary.addedServices, 4);
      expect(summary.addedDomains, 2);
      expect(summary.addedSshHosts, 2);
      expect(summary.addedSnippets, 3);
      expect(summary.addedTunnels, 1);
      expect(summary.addedCustomTools, 1);
      expect(summary.addedWolDevices, 1);
      expect(summary.importedCredentials, 0);
      expect(summary.updatedMonitor, isTrue);
      expect(summary.updatedSettings, isTrue);

      final Map<String, dynamic>? savedSettings = await storage.readJsonObject(
        SettingsRepository.storageFileName,
      );
      expect(savedSettings, isNotNull);
      expect(
        savedSettings!['schemaVersion'],
        SettingsRepository.currentSchemaVersion,
      );
    });
  });
}
