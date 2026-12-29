import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/logging/app_logger.dart';
import '../../core/platform/profile_crypto_channel.dart';
import '../../core/storage/app_storage.dart';
import '../../core/utils/id_generator.dart';
import '../../core/web/webview_ad_blocker.dart';
import '../../core/web/webview_user_agent.dart';
import '../../l10n/generated/app_localizations.dart';
import '../models/app_settings.dart';
import '../models/registered_domain.dart';
import '../models/server_category.dart';
import '../models/ssh_host.dart';
import '../models/ssh_tunnel_rule.dart';
import '../models/terminal_snippet.dart';
import '../models/tools_config.dart';
import '../models/wol_device.dart';
import 'auth_repository.dart';
import 'beszel_repository.dart';
import 'catalog_repository.dart';
import 'domain_repository.dart';
import 'settings_repository.dart';
import 'terminal_repository.dart';
import 'tools_repository.dart';
import 'wol_repository.dart';

/// 统一配置包凭据段预检结果
class ProfileCredentialsInspection {
  /// 构造凭据预检结果
  const ProfileCredentialsInspection({
    required this.hasCredentials,
    required this.isEncrypted,
  });

  /// 配置包内是否包含敏感凭据块
  final bool hasCredentials;

  /// 敏感凭据块是否经过口令加密封装
  final bool isEncrypted;
}

/// 统一配置包导入结果统计摘要
class UnifiedProfileImportSummary {
  /// 构造统一配置导入摘要
  const UnifiedProfileImportSummary({
    this.addedCategories = 0,
    this.addedServices = 0,
    this.skippedServices = 0,
    this.addedDomains = 0,
    this.skippedDomains = 0,
    this.addedSshHosts = 0,
    this.skippedSshHosts = 0,
    this.addedSnippets = 0,
    this.addedTunnels = 0,
    this.addedCustomTools = 0,
    this.addedWolDevices = 0,
    this.skippedWolDevices = 0,
    this.importedCredentials = 0,
    this.updatedTools = false,
    this.updatedMonitor = false,
    this.updatedSettings = false,
  });

  /// 新增或替换的分类数量
  final int addedCategories;

  /// 新增或替换的服务数量
  final int addedServices;

  /// 合并模式下因 URL 重复跳过的服务数量
  final int skippedServices;

  /// 新增或替换的已登记域名数量
  final int addedDomains;

  /// 合并模式下因域名重复跳过的条目数量
  final int skippedDomains;

  /// 新增或替换的 SSH 主机数量
  final int addedSshHosts;

  /// 合并模式下因连接目标重复跳过的 SSH 主机数量
  final int skippedSshHosts;

  /// 新增或替换的常用指令数量
  final int addedSnippets;

  /// 新增或替换的本地端口转发规则数量
  final int addedTunnels;

  /// 新增或替换的自定义在线工具数量
  final int addedCustomTools;

  /// 新增或替换的局域网唤醒设备数量
  final int addedWolDevices;

  /// 合并模式下因重复跳过的局域网唤醒设备数量
  final int skippedWolDevices;

  /// 导入或补齐的敏感凭据条目数量（SSH 凭据、认证门户凭据与 SecureON 密码）
  final int importedCredentials;

  /// 是否同步了工具箱排序或启用配置
  final bool updatedTools;

  /// 是否更新了 Beszel 监控配置
  final bool updatedMonitor;

  /// 是否更新了通用外观与终端偏好设置
  final bool updatedSettings;

  /// 生成用于界面 SnackBar 展示的简洁本地化摘要
  String toReadableMessage([AppLocalizations? l10n]) {
    final AppLocalizations strings = l10n ?? AppL10n.current;
    final List<String> parts = <String>[];
    if (addedCategories > 0 || addedServices > 0) {
      parts.add(strings.profileSummaryCatalog(addedCategories, addedServices));
    }
    if (addedDomains > 0) {
      parts.add(strings.profileSummaryDomains(addedDomains));
    }
    if (addedSshHosts > 0) {
      parts.add(strings.profileSummarySshHosts(addedSshHosts));
    }
    if (addedSnippets > 0) {
      parts.add(strings.profileSummarySnippets(addedSnippets));
    }
    if (addedTunnels > 0) {
      parts.add(strings.profileSummaryTunnels(addedTunnels));
    }
    if (addedCustomTools > 0) {
      parts.add(strings.profileSummaryCustomTools(addedCustomTools));
    } else if (updatedTools) {
      parts.add(strings.profileSummaryToolsSynced);
    }
    if (addedWolDevices > 0) {
      parts.add(strings.profileSummaryWolDevices(addedWolDevices));
    }
    if (importedCredentials > 0) {
      parts.add(strings.profileSummaryCredentials(importedCredentials));
    }
    if (updatedMonitor) {
      parts.add(strings.profileSummaryMonitorUpdated);
    }
    if (updatedSettings) {
      parts.add(strings.profileSummarySettingsSynced);
    }

    final int totalSkipped =
        skippedServices + skippedDomains + skippedSshHosts + skippedWolDevices;
    if (parts.isEmpty) {
      return totalSkipped > 0
          ? strings.profileSummaryAllSkipped(totalSkipped)
          : strings.profileSummaryNoChanges;
    }

    final String suffix = totalSkipped > 0
        ? strings.profileSummarySkippedSuffix(totalSkipped)
        : '';
    return strings.profileSummaryImported(
      parts.join(strings.localeName == 'zh' ? '、' : ', '),
      suffix,
    );
  }
}

/// 平台无关的统一配置包（Schema v1）导出与导入服务
///
/// 汇总服务目录、已登记域名、SSH 主机配置、常用指令、端口转发、SFTP 书签、Systemd 关注列表、
/// 诊断工具箱、局域网唤醒设备、Beszel 监控源与通用外观偏好；默认不含任何密码与私钥，
/// 支持按需导出可选凭据块（支持明文或 PBKDF2-HMAC-SHA256 + AES-256-GCM 口令加密）。
class UnifiedProfileService {
  /// 构造统一配置包服务
  UnifiedProfileService({
    required this._storage,
    required this._catalogRepository,
    required this._domainRepository,
    required this._terminalRepository,
    required this._settingsRepository,
    AuthRepository? authRepository,
    ToolsRepository? toolsRepository,
    WolRepository? wolRepository,
  }) : _authRepository = authRepository ?? AuthRepository(),
       _toolsRepository =
           toolsRepository ?? ToolsRepository(storage: _storage),
       _wolRepository = wolRepository ?? WolRepository(storage: _storage);

  /// 当前统一配置包 Schema 版本号
  static const int currentSchemaVersion = 1;

  /// 监控服务器与 SSH 主机绑定持久化文件名
  static const String monitorBindingsFileName =
      BeszelRepository.hostBindingsFileName;

  /// 底层本地存储
  final AppStorage _storage;

  /// 服务目录仓库
  final CatalogRepository _catalogRepository;

  /// 已登记域名仓库
  final DomainRepository _domainRepository;

  /// 终端与主机仓库
  final TerminalRepository _terminalRepository;

  /// 全局设置仓库
  final SettingsRepository _settingsRepository;

  /// 认证门户会话与凭据仓库
  final AuthRepository _authRepository;

  /// 网络诊断工具箱配置仓库
  final ToolsRepository _toolsRepository;

  /// 局域网唤醒设备仓库
  final WolRepository _wolRepository;

  /// 预检统一配置包 JSON 的格式、版本号与凭据加密状态
  ///
  /// JSON 结构非法或版本不等于 [currentSchemaVersion] 时抛出 [FormatException]。
  static ProfileCredentialsInspection inspectProfileJson(String rawJson) {
    final Map<String, dynamic> decoded = _decodeAndValidateRoot(rawJson);
    final Object? rawCredentials = decoded['credentials'];
    if (rawCredentials is! Map<String, dynamic> || rawCredentials.isEmpty) {
      return const ProfileCredentialsInspection(
        hasCredentials: false,
        isEncrypted: false,
      );
    }

    return ProfileCredentialsInspection(
      hasCredentials: true,
      isEncrypted: rawCredentials['encrypted'] == true,
    );
  }

  /// 解码配置包 JSON 并校验根节点与 Schema 版本号
  static Map<String, dynamic> _decodeAndValidateRoot(String rawJson) {
    final Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } on FormatException {
      throw FormatException(AppL10n.current.profileJsonInvalid);
    }

    if (decoded is! Map<String, dynamic>) {
      throw FormatException(AppL10n.current.profileRootMustBeObject);
    }

    final Object? rawSchema = decoded['schemaVersion'];
    if (rawSchema != currentSchemaVersion) {
      throw FormatException(
        AppL10n.current.profileUnsupportedVersion('$rawSchema'),
      );
    }

    return decoded;
  }

  /// 将当前设备统一配置导出为平台无关的格式化 JSON 文本
  ///
  /// [includeSecrets] 为 `true` 时附加 `credentials` 块（含 SSH 密码/私钥/口令、认证门户凭据与
  /// WoL SecureON 密码）；若同时提供非空 [encryptionPassphrase]，将对 `credentials` 块执行加密。
  Future<String> exportProfileJson({
    bool includeSecrets = false,
    String? encryptionPassphrase,
  }) async {
    final CatalogData catalog = await _catalogRepository.loadOrInitialize();
    final List<RegisteredDomain> domains = await _domainRepository
        .loadDomains();
    final List<SshHost> hosts = await _terminalRepository.loadHosts();
    final List<TerminalSnippet> snippets = await _terminalRepository
        .loadSnippets();
    final List<SshTunnelRule> tunnels = await _terminalRepository
        .loadTunnelRules();
    final Map<String, List<String>> bookmarks = await _terminalRepository
        .loadAllSftpBookmarks();
    final Map<String, List<String>> trackedServices = await _terminalRepository
        .loadAllTrackedSystemdServices();
    final AppSettings settings = await _settingsRepository.load();
    final ToolsConfig toolsConfig = await _toolsRepository.loadConfig();
    final List<WolDevice> wolDevices = await _wolRepository.loadDevices();
    final Map<String, String> hostBindings = await _loadMonitorHostBindings();

    // 导出 SSH 主机时剥离本机已信任公钥指纹，保持跨设备导入干净
    final List<Map<String, dynamic>> cleanHosts = hosts.map((SshHost item) {
      final Map<String, dynamic> map = item.toJson();
      map.remove('trustedHostKeyType');
      map.remove('trustedFingerprint');
      return map;
    }).toList();

    final Map<String, dynamic> payload = <String, dynamic>{
      'schemaVersion': currentSchemaVersion,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'catalog': <String, dynamic>{
        'categories': catalog.categories.map((c) => c.toJson()).toList(),
        'services': catalog.services.map((s) => s.toJson()).toList(),
      },
      'domains': domains.map((RegisteredDomain d) => d.toJson()).toList(),
      'sshHosts': cleanHosts,
      'terminalSnippets': snippets.map((s) => s.toJson()).toList(),
      'sshTunnels': tunnels.map((t) => t.toJson()).toList(),
      'sftpBookmarks': bookmarks,
      'trackedSystemdServices': trackedServices,
      if (toolsConfig.hasCustomizations) 'tools': toolsConfig.toJson(),
      if (wolDevices.isNotEmpty)
        'wolDevices': wolDevices
            .map((WolDevice d) => d.toJson(includeLocalRuntime: false))
            .toList(),
      'monitor': <String, dynamic>{
        'beszelHubUrl': settings.beszelHubUrl,
        'beszelAuthPortalUrl': settings.beszelAuthPortalUrl,
        'hostBindings': hostBindings,
      },
      'settings': <String, dynamic>{
        'themeMode': settings.themeMode.name,
        'themeSeedColor': settings.themeSeedColor,
        'terminalThemeId': settings.terminalThemeId,
        'maxActiveTabs': settings.maxActiveTabs,
        'localeCode': settings.localeCode,
        'reduceMotion': settings.reduceMotion,
        'monitorAutoRefreshSeconds': settings.monitorAutoRefreshSeconds,
        'adBlockEnabled': settings.adBlockEnabled,
        if (settings.adBlockAllowlist.isNotEmpty)
          'adBlockAllowlist': settings.adBlockAllowlist,
        if (settings.browserUserAgentPreset != WebViewUserAgent.presetSystem)
          'browserUserAgentPreset': settings.browserUserAgentPreset,
        if (settings.browserCustomUserAgent.isNotEmpty)
          'browserCustomUserAgent': settings.browserCustomUserAgent,
      },
    };

    // 按需采集本地安全存储中的敏感凭据，并在指定口令时加密封装
    if (includeSecrets) {
      final Map<String, dynamic> rawCredentials =
          await _collectCredentialsPayload(
            catalog: catalog,
            hosts: hosts,
            wolDevices: wolDevices,
            settings: settings,
          );
      if (rawCredentials.isNotEmpty) {
        if (encryptionPassphrase != null && encryptionPassphrase.isNotEmpty) {
          payload['credentials'] =
              await ProfileCryptoChannel.encryptCredentials(
                credentials: rawCredentials,
                passphrase: encryptionPassphrase,
              );
        } else {
          payload['credentials'] = rawCredentials;
        }
      }
    }

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// 解析并按所选模式导入统一配置包 JSON（`schemaVersion: 1`）
  ///
  /// 若配置包包含加密凭据，会在写入任何本地数据前先用 [decryptionPassphrase] 完成校验与解密。
  Future<UnifiedProfileImportSummary> importProfileJson({
    required String rawJson,
    required CatalogImportMode mode,
    String? decryptionPassphrase,
  }) async {
    final Map<String, dynamic> decoded = _decodeAndValidateRoot(rawJson);

    // 写盘前先校验并解密可选凭据块，防止口令错误导致本地配置半写入
    final Map<String, dynamic>? decryptedCredentials =
        await _resolveIncomingCredentials(
          decoded['credentials'],
          decryptionPassphrase: decryptionPassphrase,
        );

    int addedCategories = 0;
    int addedServices = 0;
    int skippedServices = 0;
    int addedDomains = 0;
    int skippedDomains = 0;
    int addedSshHosts = 0;
    int skippedSshHosts = 0;
    int addedSnippets = 0;
    int addedTunnels = 0;
    int addedCustomTools = 0;
    int addedWolDevices = 0;
    int skippedWolDevices = 0;
    int importedCredentials = 0;
    bool updatedTools = false;
    bool updatedMonitor = false;
    bool updatedSettings = false;

    // 1. 导入服务目录（若 JSON 包含 catalog 字段）
    final Object? rawCatalog = decoded['catalog'];
    if (rawCatalog is Map<String, dynamic>) {
      final String wrappedV1 = jsonEncode(<String, dynamic>{
        'schemaVersion': 1,
        'categories': rawCatalog['categories'] ?? const <dynamic>[],
        'services': rawCatalog['services'] ?? const <dynamic>[],
      });
      final CatalogData currentCatalog = await _catalogRepository
          .loadOrInitialize();
      final (CatalogData nextCatalog, CatalogImportSummary catSummary) =
          _catalogRepository.importFromJsonString(
            rawJson: wrappedV1,
            currentData: currentCatalog,
            mode: mode,
          );
      await _catalogRepository.save(nextCatalog);
      addedCategories = catSummary.addedCategories;
      addedServices = catSummary.addedServices;
      skippedServices = catSummary.skippedServices;
    }

    // 1.5 导入已登记域名资产（若 JSON 包含 domains 字段，按规范化小写域名去重）
    final Object? rawDomains = decoded['domains'];
    if (rawDomains is List<dynamic>) {
      final List<RegisteredDomain> incomingDomains = _parseIncomingDomains(
        rawDomains,
      );
      if (mode == CatalogImportMode.replace) {
        final List<RegisteredDomain> reordered = <RegisteredDomain>[
          for (int i = 0; i < incomingDomains.length; i += 1)
            incomingDomains[i].copyWith(order: i),
        ];
        await _domainRepository.saveDomains(reordered);
        addedDomains = reordered.length;
      } else {
        final List<RegisteredDomain> currentDomains = await _domainRepository
            .loadDomains();
        final Set<String> existingDomainNames = currentDomains
            .map((RegisteredDomain d) => d.domain)
            .toSet();
        final Set<String> existingDomainIds = currentDomains
            .map((RegisteredDomain d) => d.id)
            .toSet();
        final List<RegisteredDomain> merged = List<RegisteredDomain>.from(
          currentDomains,
        );

        for (int i = 0; i < incomingDomains.length; i += 1) {
          final RegisteredDomain item = incomingDomains[i];
          if (existingDomainNames.contains(item.domain)) {
            skippedDomains += 1;
            continue;
          }

          String resolvedId = item.id;
          while (resolvedId.isEmpty || existingDomainIds.contains(resolvedId)) {
            resolvedId = IdGenerator.uuidV4();
          }
          merged.add(item.copyWith(id: resolvedId, order: merged.length));
          existingDomainNames.add(item.domain);
          existingDomainIds.add(resolvedId);
          addedDomains += 1;
        }
        await _domainRepository.saveDomains(merged);
      }
    }

    // 2. 导入 SSH 主机配置（按 user@host:port 合并去重，并维护 hostId 映射供后续模块复用）
    final Object? rawHosts = decoded['sshHosts'];
    final Map<String, String> hostIdMap = <String, String>{};
    Set<String>? validHostIds;
    List<SshHost> previousHosts = const <SshHost>[];
    if (rawHosts is List<dynamic>) {
      final List<SshHost> incomingHosts = _parseIncomingSshHosts(rawHosts);
      final List<SshHost> currentHosts = await _terminalRepository.loadHosts();
      previousHosts = currentHosts;
      if (mode == CatalogImportMode.replace) {
        final List<SshHost> reordered = <SshHost>[
          for (int i = 0; i < incomingHosts.length; i += 1)
            incomingHosts[i].copyWith(order: i),
        ];
        await _terminalRepository.saveHosts(reordered);
        addedSshHosts = reordered.length;
        validHostIds = reordered.map((SshHost h) => h.id).toSet();
      } else {
        final Map<String, String> existingKeyToId = <String, String>{
          for (final SshHost h in currentHosts)
            '${h.username.toLowerCase()}@${h.host.toLowerCase()}:${h.port}':
                h.id,
        };
        final Set<String> existingNames = currentHosts
            .map((SshHost h) => h.name.trim().toLowerCase())
            .toSet();
        final Set<String> existingIds = currentHosts
            .map((SshHost h) => h.id)
            .toSet();
        final List<SshHost> merged = List<SshHost>.from(currentHosts);

        for (final SshHost item in incomingHosts) {
          final String endpointKey =
              '${item.username.toLowerCase()}@${item.host.toLowerCase()}:${item.port}';
          final String? existingHostId = existingKeyToId[endpointKey];
          if (existingHostId != null) {
            hostIdMap[item.id] = existingHostId;
            skippedSshHosts += 1;
            continue;
          }

          final String normalizedName = item.name.trim().toLowerCase();
          if (existingNames.contains(normalizedName)) {
            throw FormatException(
              AppL10n.current.profileDuplicateSshHostName(item.name.trim()),
            );
          }

          String resolvedId = item.id;
          while (resolvedId.isEmpty || existingIds.contains(resolvedId)) {
            resolvedId = IdGenerator.uuidV4();
          }
          hostIdMap[item.id] = resolvedId;
          merged.add(item.copyWith(id: resolvedId, order: merged.length));
          existingKeyToId[endpointKey] = resolvedId;
          existingNames.add(normalizedName);
          existingIds.add(resolvedId);
          addedSshHosts += 1;
        }

        // 二轮重映射新增主机的跳板主机 ID，避免指向合并前的旧 ID 或形成自环
        final List<SshHost> remappedMerged = <SshHost>[
          for (int i = 0; i < merged.length; i += 1)
            if (i >= currentHosts.length && merged[i].hasJumpHost)
              (() {
                final SshHost hostItem = merged[i];
                final String rawJump = hostItem.jumpHostId!;
                final String mappedJump = hostIdMap[rawJump] ?? rawJump;
                final bool validJump =
                    mappedJump != hostItem.id && existingIds.contains(mappedJump);
                return hostItem.copyWith(
                  jumpHostId: validJump ? mappedJump : null,
                  clearJumpHostId: !validJump,
                );
              })()
            else
              merged[i],
        ];
        await _terminalRepository.saveHosts(remappedMerged);
        validHostIds = remappedMerged.map((SshHost h) => h.id).toSet();
      }
    }

    // 3. 导入常用指令
    final Object? rawSnippets = decoded['terminalSnippets'];
    if (rawSnippets is List<dynamic>) {
      final List<TerminalSnippet> incoming = rawSnippets
          .whereType<Map<String, dynamic>>()
          .map(TerminalSnippet.fromJson)
          .toList();
      if (mode == CatalogImportMode.replace) {
        await _terminalRepository.saveSnippets(incoming);
        addedSnippets = incoming.length;
      } else {
        final List<TerminalSnippet> current = await _terminalRepository
            .loadSnippets();
        final Set<String> existingCommands = current
            .map((TerminalSnippet s) => s.command.trim())
            .toSet();
        final List<TerminalSnippet> merged = List<TerminalSnippet>.from(
          current,
        );
        for (final TerminalSnippet item in incoming) {
          if (existingCommands.contains(item.command.trim())) {
            continue;
          }

          merged.add(item);
          existingCommands.add(item.command.trim());
          addedSnippets += 1;
        }
        await _terminalRepository.saveSnippets(merged);
      }
    }

    // 4. 导入本地端口转发规则（合并模式同步重映射 SSH hostId）
    final Object? rawTunnels = decoded['sshTunnels'];
    if (rawTunnels is List<dynamic>) {
      final List<SshTunnelRule> incoming = rawTunnels
          .whereType<Map<String, dynamic>>()
          .map(SshTunnelRule.fromJson)
          .map((SshTunnelRule rule) {
            final String mappedHostId = hostIdMap[rule.hostId] ?? rule.hostId;
            return mappedHostId == rule.hostId
                ? rule
                : rule.copyWith(hostId: mappedHostId);
          })
          .toList();
      for (final SshTunnelRule rule in incoming) {
        if (rule.localPort < 1024 ||
            rule.localPort > 65535 ||
            rule.remotePort < 1 ||
            rule.remotePort > 65535) {
          throw FormatException(
            AppL10n.current.profileInvalidTunnelPort(rule.name),
          );
        }
      }

      if (mode == CatalogImportMode.replace) {
        await _terminalRepository.saveTunnelRules(incoming);
        addedTunnels = incoming.length;
      } else {
        final List<SshTunnelRule> current = await _terminalRepository
            .loadTunnelRules();
        final Set<String> existingKeys = current
            .map(
              (SshTunnelRule r) =>
                  '${r.hostId}:${r.localPort}->${r.remoteHost}:${r.remotePort}',
            )
            .toSet();
        final List<SshTunnelRule> merged = List<SshTunnelRule>.from(current);
        for (final SshTunnelRule item in incoming) {
          final String key =
              '${item.hostId}:${item.localPort}->${item.remoteHost}:${item.remotePort}';
          if (existingKeys.contains(key)) {
            continue;
          }

          merged.add(item);
          existingKeys.add(key);
          addedTunnels += 1;
        }
        await _terminalRepository.saveTunnelRules(merged);
      }
    }

    // 5. 导入 SFTP 目录书签与关注 Systemd 服务（支持 hostId 重映射与 replace 缺省复位）
    final Object? rawBookmarks = decoded['sftpBookmarks'];
    if (rawBookmarks is Map<String, dynamic>) {
      final Map<String, List<String>> incoming = _remapHostListMap(
        _parseStringListMap(rawBookmarks),
        hostIdMap,
      );
      if (mode == CatalogImportMode.replace) {
        await _terminalRepository.saveAllSftpBookmarks(incoming);
      } else {
        final Map<String, List<String>> current = await _terminalRepository
            .loadAllSftpBookmarks();
        final Map<String, List<String>> merged = _mergeStringListMap(
          current,
          incoming,
        );
        await _terminalRepository.saveAllSftpBookmarks(merged);
      }
    } else if (mode == CatalogImportMode.replace) {
      await _terminalRepository.saveAllSftpBookmarks(
        const <String, List<String>>{},
      );
    }

    final Object? rawTracked = decoded['trackedSystemdServices'];
    if (rawTracked is Map<String, dynamic>) {
      final Map<String, List<String>> incoming = _remapHostListMap(
        _parseStringListMap(rawTracked),
        hostIdMap,
      );
      if (mode == CatalogImportMode.replace) {
        await _terminalRepository.saveAllTrackedSystemdServices(incoming);
      } else {
        final Map<String, List<String>> current = await _terminalRepository
            .loadAllTrackedSystemdServices();
        final Map<String, List<String>> merged = _mergeStringListMap(
          current,
          incoming,
        );
        await _terminalRepository.saveAllTrackedSystemdServices(merged);
      }
    } else if (mode == CatalogImportMode.replace) {
      await _terminalRepository.saveAllTrackedSystemdServices(
        const <String, List<String>>{},
      );
    }

    // 6. 导入监控源配置与通用外观偏好（不覆盖本机锁屏与防截屏安全策略）
    AppSettings nextSettings = await _settingsRepository.load();
    final Object? rawMonitor = decoded['monitor'];
    if (rawMonitor is Map<String, dynamic>) {
      final String? hubUrl = (rawMonitor['beszelHubUrl'] as String?)?.trim();
      final String? authUrl = (rawMonitor['beszelAuthPortalUrl'] as String?)
          ?.trim();
      if (hubUrl != null &&
          hubUrl.isNotEmpty &&
          !CatalogRepository.isValidHttpUrl(hubUrl)) {
        throw FormatException(
          AppL10n.current.profileInvalidMonitorHubUrl(hubUrl),
        );
      }
      if (authUrl != null &&
          authUrl.isNotEmpty &&
          !CatalogRepository.isValidHttpUrl(authUrl)) {
        throw FormatException(
          AppL10n.current.profileInvalidMonitorAuthUrl(authUrl),
        );
      }

      if (hubUrl != null &&
          (mode == CatalogImportMode.replace || hubUrl.isNotEmpty)) {
        nextSettings = nextSettings.copyWith(beszelHubUrl: hubUrl);
        updatedMonitor = true;
      }
      if (authUrl != null &&
          (mode == CatalogImportMode.replace || authUrl.isNotEmpty)) {
        nextSettings = nextSettings.copyWith(beszelAuthPortalUrl: authUrl);
        updatedMonitor = true;
      }

      final Object? rawBindings = rawMonitor['hostBindings'];
      if (rawBindings is Map<String, dynamic>) {
        final Map<String, String> incomingBindings = <String, String>{
          for (final MapEntry<String, dynamic> entry in rawBindings.entries)
            if (entry.value is String && (entry.value as String).isNotEmpty)
              entry.key:
                  hostIdMap[entry.value as String] ?? (entry.value as String),
        };
        final Map<String, String> mergedBindings =
            mode == CatalogImportMode.replace
            ? incomingBindings
            : <String, String>{
                ...await _loadMonitorHostBindings(),
                ...incomingBindings,
              };
        await BeszelRepository.saveHostBindings(_storage, mergedBindings);
        updatedMonitor = true;
      } else if (mode == CatalogImportMode.replace) {
        await BeszelRepository.saveHostBindings(
          _storage,
          const <String, String>{},
        );
      }
    } else if (mode == CatalogImportMode.replace) {
      await BeszelRepository.saveHostBindings(
        _storage,
        const <String, String>{},
      );
    }

    final Object? rawSettings = decoded['settings'];
    if (rawSettings is Map<String, dynamic>) {
      final String? rawThemeMode = rawSettings['themeMode'] as String?;
      ThemeMode? parsedTheme;
      if (rawThemeMode == 'light') {
        parsedTheme = ThemeMode.light;
      } else if (rawThemeMode == 'dark') {
        parsedTheme = ThemeMode.dark;
      } else if (rawThemeMode == 'system') {
        parsedTheme = ThemeMode.system;
      }

      final int? seedColor = rawSettings['themeSeedColor'] is int
          ? rawSettings['themeSeedColor'] as int
          : null;
      final String? terminalThemeId = rawSettings['terminalThemeId'] as String?;
      final int? maxTabs = rawSettings['maxActiveTabs'] is int
          ? (rawSettings['maxActiveTabs'] as int).clamp(1, 12)
          : null;
      final String? rawLocale = rawSettings['localeCode'] as String?;
      final String? parsedLocale = rawLocale != null
          ? AppL10n.normalizeLocaleCode(rawLocale)
          : null;
      final bool? reduceMotion = rawSettings['reduceMotion'] is bool
          ? rawSettings['reduceMotion'] as bool
          : null;
      final int? monitorAutoRefreshSeconds =
          rawSettings['monitorAutoRefreshSeconds'] is int
          ? AppSettings.normalizeMonitorAutoRefreshSeconds(
              rawSettings['monitorAutoRefreshSeconds'] as int,
            )
          : null;
      final bool? adBlockEnabled = rawSettings['adBlockEnabled'] is bool
          ? rawSettings['adBlockEnabled'] as bool
          : null;
      final Object? rawAdBlockAllowlist = rawSettings['adBlockAllowlist'];
      List<String>? adBlockAllowlist;
      if (rawAdBlockAllowlist is List<dynamic>) {
        final List<String> incomingAllowlist =
            WebViewAdBlocker.normalizeAllowlist(
              rawAdBlockAllowlist.whereType<String>(),
            );
        adBlockAllowlist = mode == CatalogImportMode.replace
            ? incomingAllowlist
            : WebViewAdBlocker.normalizeAllowlist(<String>[
                ...nextSettings.adBlockAllowlist,
                ...incomingAllowlist,
              ]);
      }

      final String? rawUaPreset = rawSettings['browserUserAgentPreset'] is String
          ? rawSettings['browserUserAgentPreset'] as String
          : null;
      final String? browserUserAgentPreset = rawUaPreset != null
          ? WebViewUserAgent.normalizePreset(rawUaPreset)
          : (mode == CatalogImportMode.replace
                ? WebViewUserAgent.presetSystem
                : null);
      final String? rawCustomUa = rawSettings['browserCustomUserAgent'] is String
          ? rawSettings['browserCustomUserAgent'] as String
          : null;
      final String? browserCustomUserAgent = rawCustomUa != null
          ? WebViewUserAgent.sanitizeCustomUserAgent(rawCustomUa)
          : (mode == CatalogImportMode.replace ? '' : null);

      nextSettings = nextSettings.copyWith(
        themeMode: parsedTheme,
        themeSeedColor: seedColor,
        terminalThemeId: terminalThemeId,
        maxActiveTabs: maxTabs,
        localeCode: parsedLocale,
        reduceMotion: reduceMotion,
        monitorAutoRefreshSeconds: monitorAutoRefreshSeconds,
        adBlockEnabled: adBlockEnabled,
        adBlockAllowlist: adBlockAllowlist,
        browserUserAgentPreset: browserUserAgentPreset,
        browserCustomUserAgent: browserCustomUserAgent,
      );
      updatedSettings = true;
    }

    if (updatedMonitor || updatedSettings) {
      await _settingsRepository.save(nextSettings);
    }

    // 7. 导入工具箱自定义排序、禁用状态与自定义在线工具（replace 模式缺省复位为默认）
    final Object? rawTools = decoded['tools'];
    if (rawTools is Map<String, dynamic>) {
      final ToolsConfig incomingTools = ToolsConfig.fromJson(rawTools);
      if (mode == CatalogImportMode.replace) {
        await _toolsRepository.saveConfig(incomingTools);
        addedCustomTools = incomingTools.customOnlineTools.length;
        updatedTools = true;
      } else {
        final ToolsConfig currentTools = await _toolsRepository.loadConfig();
        final Set<String> existingUrls = currentTools.customOnlineTools
            .map((CustomOnlineTool item) => item.url.trim().toLowerCase())
            .toSet();
        final Set<String> existingIds = currentTools.customOnlineTools
            .map((CustomOnlineTool item) => item.id)
            .toSet();
        final List<CustomOnlineTool> mergedCustom = List<CustomOnlineTool>.from(
          currentTools.customOnlineTools,
        );
        final Map<String, String> importedIdAlias = <String, String>{};

        for (final CustomOnlineTool candidate in incomingTools.customOnlineTools) {
          final String urlKey = candidate.url.trim().toLowerCase();
          if (existingUrls.contains(urlKey)) {
            continue;
          }

          String resolvedId = candidate.id;
          while (resolvedId.isEmpty || existingIds.contains(resolvedId)) {
            resolvedId = IdGenerator.uuidV4();
          }
          existingUrls.add(urlKey);
          existingIds.add(resolvedId);
          importedIdAlias[candidate.id] = resolvedId;
          mergedCustom.add(candidate.copyWith(id: resolvedId));
          addedCustomTools += 1;
        }

        final Set<String> validOnlineIds = <String>{
          ...BuiltInToolIds.onlineIdSet,
          ...mergedCustom.map((CustomOnlineTool item) => item.id),
        };
        final List<String> mergedLocalOrder =
            currentTools.localOrder.isNotEmpty
            ? currentTools.localOrder
            : incomingTools.localOrder;
        final List<String> mergedOnlineOrder = <String>[
          ...currentTools.onlineOrder,
          for (final String rawId in incomingTools.onlineOrder)
            if (validOnlineIds.contains(importedIdAlias[rawId] ?? rawId) &&
                !currentTools.onlineOrder.contains(
                  importedIdAlias[rawId] ?? rawId,
                ))
              (importedIdAlias[rawId] ?? rawId),
        ];
        final Set<String> mergedDisabledLocal = <String>{
          ...currentTools.disabledLocalIds,
          ...incomingTools.disabledLocalIds,
        };
        final Set<String> mergedDisabledOnline = <String>{
          ...currentTools.disabledOnlineIds,
          for (final String rawId in incomingTools.disabledOnlineIds)
            if (validOnlineIds.contains(importedIdAlias[rawId] ?? rawId))
              (importedIdAlias[rawId] ?? rawId),
        };

        await _toolsRepository.saveConfig(
          ToolsConfig(
            localOrder: mergedLocalOrder,
            disabledLocalIds: mergedDisabledLocal,
            onlineOrder: mergedOnlineOrder,
            disabledOnlineIds: mergedDisabledOnline,
            customOnlineTools: mergedCustom,
          ),
        );
        updatedTools = true;
      }
    } else if (mode == CatalogImportMode.replace) {
      await _toolsRepository.saveConfig(const ToolsConfig());
    }

    // 8. 导入局域网唤醒设备清单（合并模式同步重映射 SSH 中继 hostId 与设备 ID 映射）
    final Object? rawWolDevices = decoded['wolDevices'];
    final Map<String, String> wolIdMap = <String, String>{};
    Set<String>? validWolIds;
    final List<WolDevice> previousWolDevices = await _wolRepository
        .loadDevices();
    if (rawWolDevices is List<dynamic>) {
      final List<WolDevice> incomingWol = _parseIncomingWolDevices(
        rawWolDevices,
        hostIdMap,
      );
      if (mode == CatalogImportMode.replace) {
        final List<WolDevice> reindexed = <WolDevice>[
          for (int i = 0; i < incomingWol.length; i += 1)
            incomingWol[i].copyWith(order: i, clearLastWokenAt: true),
        ];
        await _wolRepository.saveDevices(reindexed);
        addedWolDevices = reindexed.length;
        validWolIds = reindexed.map((WolDevice d) => d.id).toSet();
      } else {
        final List<WolDevice> currentWol = previousWolDevices;
        final Map<String, String> existingKeyToId = <String, String>{
          for (final WolDevice item in currentWol) _wolMergeKey(item): item.id,
        };
        final Set<String> existingIds = currentWol
            .map((WolDevice item) => item.id)
            .toSet();
        final List<WolDevice> merged = List<WolDevice>.from(currentWol);

        for (int i = 0; i < incomingWol.length; i += 1) {
          final WolDevice item = incomingWol[i];
          final String mergeKey = _wolMergeKey(item);
          final String? existingDeviceId = existingKeyToId[mergeKey];
          if (existingDeviceId != null) {
            wolIdMap[item.id] = existingDeviceId;
            skippedWolDevices += 1;
            continue;
          }

          String resolvedId = item.id;
          while (resolvedId.isEmpty || existingIds.contains(resolvedId)) {
            resolvedId = IdGenerator.uuidV4();
          }
          wolIdMap[item.id] = resolvedId;
          merged.add(
            item.copyWith(
              id: resolvedId,
              order: merged.length,
              clearLastWokenAt: true,
            ),
          );
          existingKeyToId[mergeKey] = resolvedId;
          existingIds.add(resolvedId);
          addedWolDevices += 1;
        }
        await _wolRepository.saveDevices(merged);
        validWolIds = merged.map((WolDevice d) => d.id).toSet();
      }
    } else if (mode == CatalogImportMode.replace) {
      await _wolRepository.saveDevices(const <WolDevice>[]);
      validWolIds = const <String>{};
    }

    // 9. 导入可选敏感凭据至本地安全存储（replace 覆盖写入并清理已移除主机的孤儿凭据，merge 仅补齐缺失项）
    if (decryptedCredentials != null) {
      final Set<String> resolvedHostIds =
          validHostIds ??
          (await _terminalRepository.loadHosts())
              .map((SshHost h) => h.id)
              .toSet();
      final Set<String> resolvedWolIds =
          validWolIds ??
          (await _wolRepository.loadDevices())
              .map((WolDevice d) => d.id)
              .toSet();
      importedCredentials = await _importCredentialsPayload(
        credentials: decryptedCredentials,
        mode: mode,
        hostIdMap: hostIdMap,
        validHostIds: resolvedHostIds,
        wolIdMap: wolIdMap,
        validWolIds: resolvedWolIds,
      );
      if (mode == CatalogImportMode.replace) {
        for (final SshHost oldHost in previousHosts) {
          if (!resolvedHostIds.contains(oldHost.id)) {
            await _terminalRepository.deleteCredential(oldHost.id);
          }
        }
        for (final WolDevice oldDevice in previousWolDevices) {
          if (!resolvedWolIds.contains(oldDevice.id)) {
            await _wolRepository.deleteSecureOnPassword(oldDevice.id);
          }
        }
      }
    }

    AppLogger.info(
      modulePath: 'data/repositories',
      className: 'UnifiedProfileService',
      methodName: 'importProfileJson',
      message: 'Imported unified profile JSON.',
      params: <String, Object?>{
        'mode': mode.name,
        'categories': addedCategories,
        'services': addedServices,
        'domains': addedDomains,
        'sshHosts': addedSshHosts,
        'snippets': addedSnippets,
        'tunnels': addedTunnels,
        'wolDevices': addedWolDevices,
        'importedCredentialCount': importedCredentials,
      },
    );

    return UnifiedProfileImportSummary(
      addedCategories: addedCategories,
      addedServices: addedServices,
      skippedServices: skippedServices,
      addedDomains: addedDomains,
      skippedDomains: skippedDomains,
      addedSshHosts: addedSshHosts,
      skippedSshHosts: skippedSshHosts,
      addedSnippets: addedSnippets,
      addedTunnels: addedTunnels,
      addedCustomTools: addedCustomTools,
      addedWolDevices: addedWolDevices,
      skippedWolDevices: skippedWolDevices,
      importedCredentials: importedCredentials,
      updatedTools: updatedTools,
      updatedMonitor: updatedMonitor,
      updatedSettings: updatedSettings,
    );
  }

  /// 采集当前设备全部可导出的敏感凭据映射表（SSH、认证门户、WoL SecureON）
  Future<Map<String, dynamic>> _collectCredentialsPayload({
    required CatalogData catalog,
    required List<SshHost> hosts,
    required List<WolDevice> wolDevices,
    required AppSettings settings,
  }) async {
    // 1. 采集已配置凭据的 SSH 主机密码、私钥与私钥口令
    final Map<String, dynamic> sshCreds = <String, dynamic>{};
    for (final SshHost host in hosts) {
      final SshHostCredential? cred = await _terminalRepository.readCredential(
        host.id,
      );
      if (cred == null ||
          (!cred.hasPassword &&
              !cred.hasPrivateKey &&
              cred.passphrase.isEmpty)) {
        continue;
      }

      sshCreds[host.id] = <String, dynamic>{
        if (cred.hasPassword) 'password': cred.password,
        if (cred.hasPrivateKey) 'privateKeyPem': cred.privateKeyPem,
        if (cred.passphrase.isNotEmpty) 'passphrase': cred.passphrase,
      };
    }

    // 2. 采集目录分类与监控配置引用的 Authelia 认证门户凭据（按主机名去重）
    final Map<String, String> portalUrlByHost = <String, String>{};
    for (final ServerCategory category in catalog.categories) {
      final String? rawUrl = category.authPortalUrl?.trim();
      if (rawUrl == null || rawUrl.isEmpty) {
        continue;
      }

      final Uri? uri = Uri.tryParse(rawUrl);
      if (uri != null && uri.host.isNotEmpty) {
        portalUrlByHost.putIfAbsent(uri.host.toLowerCase(), () => rawUrl);
      }
    }
    final String monitorPortalUrl = settings.beszelAuthPortalUrl.trim();
    if (monitorPortalUrl.isNotEmpty) {
      final Uri? uri = Uri.tryParse(monitorPortalUrl);
      if (uri != null && uri.host.isNotEmpty) {
        portalUrlByHost.putIfAbsent(
          uri.host.toLowerCase(),
          () => monitorPortalUrl,
        );
      }
    }

    final Map<String, dynamic> portalCreds = <String, dynamic>{};
    for (final String portalUrl in portalUrlByHost.values) {
      final SavedAutheliaCredential? cred = await _authRepository
          .readSavedCredential(portalUrl);
      if (cred == null ||
          (cred.username.trim().isEmpty && cred.password.isEmpty)) {
        continue;
      }

      portalCreds[portalUrl] = cred.toJson();
    }

    // 3. 采集已配置 SecureON 密码的局域网唤醒设备凭据
    final Map<String, dynamic> wolCreds = <String, dynamic>{};
    for (final WolDevice device in wolDevices) {
      final String? password = await _wolRepository.readSecureOnPassword(
        device.id,
      );
      if (password == null || password.isEmpty) {
        continue;
      }

      wolCreds[device.id] = <String, dynamic>{'secureOnPassword': password};
    }

    return <String, dynamic>{
      if (sshCreds.isNotEmpty) 'sshHosts': sshCreds,
      if (portalCreds.isNotEmpty) 'authPortals': portalCreds,
      if (wolCreds.isNotEmpty) 'wolDevices': wolCreds,
    };
  }

  /// 解析并按需解密导入配置包中的可选 `credentials` 块
  Future<Map<String, dynamic>?> _resolveIncomingCredentials(
    Object? rawCredentials, {
    required String? decryptionPassphrase,
  }) async {
    if (rawCredentials is! Map<String, dynamic> || rawCredentials.isEmpty) {
      return null;
    }

    if (rawCredentials['encrypted'] != true) {
      return rawCredentials;
    }

    if (decryptionPassphrase == null || decryptionPassphrase.isEmpty) {
      throw FormatException(AppL10n.current.profilePassphraseRequired);
    }

    try {
      return await ProfileCryptoChannel.decryptCredentials(
        envelope: rawCredentials,
        passphrase: decryptionPassphrase,
      );
    } on ProfilePassphraseInvalidException {
      throw FormatException(AppL10n.current.profilePassphraseInvalid);
    }
  }

  /// 将解密后的敏感凭据按导入模式写入本地 Keystore，返回成功导入的条目总数
  Future<int> _importCredentialsPayload({
    required Map<String, dynamic> credentials,
    required CatalogImportMode mode,
    required Map<String, String> hostIdMap,
    required Set<String> validHostIds,
    required Map<String, String> wolIdMap,
    required Set<String> validWolIds,
  }) async {
    int importedCount = 0;

    // 1. 导入 SSH 主机凭据（合并模式按 hostIdMap 重映射且仅补齐空凭据主机）
    final Object? rawSshCreds = credentials['sshHosts'];
    if (rawSshCreds is Map<String, dynamic>) {
      for (final MapEntry<String, dynamic> entry in rawSshCreds.entries) {
        if (entry.value is! Map<String, dynamic>) {
          continue;
        }

        final String targetHostId = mode == CatalogImportMode.replace
            ? entry.key
            : (hostIdMap[entry.key] ?? entry.key);
        if (!validHostIds.contains(targetHostId)) {
          continue;
        }

        final SshHostCredential incoming = SshHostCredential.fromJson(
          entry.value as Map<String, dynamic>,
        );
        if (!incoming.hasPassword &&
            !incoming.hasPrivateKey &&
            incoming.passphrase.isEmpty) {
          continue;
        }

        if (mode == CatalogImportMode.merge) {
          final SshHostCredential? existing = await _terminalRepository
              .readCredential(targetHostId);
          final bool hasExisting =
              existing != null &&
              (existing.hasPassword ||
                  existing.hasPrivateKey ||
                  existing.passphrase.isNotEmpty);
          if (hasExisting) {
            continue;
          }
        }

        await _terminalRepository.saveCredential(targetHostId, incoming);
        importedCount += 1;
      }
    }

    // 2. 导入认证门户凭据（按合法 HTTP/HTTPS 门户 URL 写入）
    final Object? rawPortalCreds = credentials['authPortals'];
    if (rawPortalCreds is Map<String, dynamic>) {
      for (final MapEntry<String, dynamic> entry in rawPortalCreds.entries) {
        final String portalUrl = entry.key.trim();
        if (entry.value is! Map<String, dynamic> ||
            !CatalogRepository.isValidHttpUrl(portalUrl)) {
          continue;
        }

        final SavedAutheliaCredential incoming =
            SavedAutheliaCredential.fromJson(
              entry.value as Map<String, dynamic>,
            );
        if (incoming.username.trim().isEmpty && incoming.password.isEmpty) {
          continue;
        }

        if (mode == CatalogImportMode.merge) {
          final SavedAutheliaCredential? existing = await _authRepository
              .readSavedCredential(portalUrl);
          final bool hasExisting =
              existing != null &&
              (existing.username.trim().isNotEmpty ||
                  existing.password.isNotEmpty);
          if (hasExisting) {
            continue;
          }
        }

        await _authRepository.saveCredential(
          portalUrl: portalUrl,
          credential: incoming,
        );
        importedCount += 1;
      }
    }

    // 3. 导入局域网唤醒设备 SecureON 密码（合并模式按 wolIdMap 重映射且仅补齐缺失项）
    final Object? rawWolCreds = credentials['wolDevices'];
    if (rawWolCreds is Map<String, dynamic>) {
      for (final MapEntry<String, dynamic> entry in rawWolCreds.entries) {
        if (entry.value is! Map<String, dynamic>) {
          continue;
        }

        final String targetDeviceId = mode == CatalogImportMode.replace
            ? entry.key
            : (wolIdMap[entry.key] ?? entry.key);
        if (!validWolIds.contains(targetDeviceId)) {
          continue;
        }

        final Map<String, dynamic> rawMap = entry.value as Map<String, dynamic>;
        final String password =
            (rawMap['secureOnPassword'] as String?)?.trim() ?? '';
        if (password.isEmpty) {
          continue;
        }

        if (mode == CatalogImportMode.merge) {
          final String? existing = await _wolRepository.readSecureOnPassword(
            targetDeviceId,
          );
          if (existing != null && existing.isNotEmpty) {
            continue;
          }
        }

        await _wolRepository.saveSecureOnPassword(targetDeviceId, password);
        importedCount += 1;
      }
    }

    return importedCount;
  }

  /// 解析并校验导入列表中的域名条目（自动按规范化域名去重）
  List<RegisteredDomain> _parseIncomingDomains(List<dynamic> rawList) {
    final List<RegisteredDomain> result = <RegisteredDomain>[];
    final Set<String> seen = <String>{};

    for (int i = 0; i < rawList.length; i += 1) {
      final Object? entry = rawList[i];
      if (entry is! Map<String, dynamic>) {
        continue;
      }

      final RegisteredDomain parsed = RegisteredDomain.fromJson(entry);
      if (!RegisteredDomain.isValidDomain(parsed.domain)) {
        final String rawDisplay = (entry['domain'] as String?)?.trim() ?? '';
        throw FormatException(
          AppL10n.current.profileInvalidDomainEntry(rawDisplay),
        );
      }

      if (seen.contains(parsed.domain)) {
        continue;
      }

      final String resolvedId = parsed.id.isNotEmpty
          ? parsed.id
          : IdGenerator.uuidV4();
      result.add(parsed.copyWith(id: resolvedId));
      seen.add(parsed.domain);
    }

    return result;
  }

  /// 解析并校验导入列表中的 SSH 主机条目（校验主机别名唯一）
  List<SshHost> _parseIncomingSshHosts(List<dynamic> rawList) {
    final List<SshHost> result = <SshHost>[];
    final Set<String> seenNames = <String>{};
    for (final Object? entry in rawList) {
      if (entry is! Map<String, dynamic>) {
        continue;
      }

      final SshHost host = SshHost.fromJson(entry);
      if (host.host.trim().isEmpty || host.username.trim().isEmpty) {
        throw FormatException(
          AppL10n.current.profileSshHostMissingField(host.name),
        );
      }
      if (host.port < 1 || host.port > 65535) {
        throw FormatException(
          AppL10n.current.profileSshHostInvalidPort(host.name, host.port),
        );
      }

      final String normalizedName = host.name.trim().toLowerCase();
      if (!seenNames.add(normalizedName)) {
        throw FormatException(
          AppL10n.current.profileDuplicateSshHostName(host.name.trim()),
        );
      }

      result.add(host.copyWith(clearTrustedHostKey: true));
    }

    return result;
  }

  /// 解析并校验导入列表中的局域网唤醒设备，并按 [hostIdMap] 重映射中继 SSH 主机标识
  List<WolDevice> _parseIncomingWolDevices(
    List<dynamic> rawList,
    Map<String, String> hostIdMap,
  ) {
    final List<WolDevice> result = <WolDevice>[];
    final Set<String> seenKeys = <String>{};

    for (int i = 0; i < rawList.length; i += 1) {
      final Object? entry = rawList[i];
      if (entry is! Map<String, dynamic>) {
        continue;
      }

      try {
        final WolDevice parsed = WolDevice.fromJson(entry);
        final String? normalizedMac = WolDevice.normalizeMacAddress(
          parsed.macAddress,
        );
        if (parsed.name.trim().isEmpty || normalizedMac == null) {
          continue;
        }

        final String? rawHostId = parsed.sshHostId;
        final String? mappedHostId = (rawHostId != null && rawHostId.isNotEmpty)
            ? (hostIdMap[rawHostId] ?? rawHostId)
            : null;
        final String? rawProbeHostId = parsed.probeSshHostId;
        final String? mappedProbeHostId =
            (rawProbeHostId != null && rawProbeHostId.isNotEmpty)
            ? (hostIdMap[rawProbeHostId] ?? rawProbeHostId)
            : null;
        final WolDevice normalized = parsed.copyWith(
          id: parsed.id.isNotEmpty ? parsed.id : IdGenerator.uuidV4(),
          name: parsed.name.trim(),
          macAddress: normalizedMac,
          sshHostId: mappedHostId,
          clearSshHostId: mappedHostId == null,
          probeSshHostId: mappedProbeHostId,
          clearProbeSshHostId: mappedProbeHostId == null,
          clearLastWokenAt: true,
        );
        final String mergeKey = _wolMergeKey(normalized);
        if (seenKeys.add(mergeKey)) {
          result.add(normalized);
        }
      } catch (_) {
        // 跳过字段缺失或格式异常的唤醒设备条目
      }
    }

    return result;
  }

  /// 生成局域网唤醒设备的合并去重键
  String _wolMergeKey(WolDevice device) {
    final String mac = device.macAddress.trim().toUpperCase();
    final String relayHost = (device.sshHostId ?? '').trim();
    final String target = device.mode == WolMode.sshRelay
        ? '$relayHost:${device.relayMethod.name}:${device.customCommand.trim()}'
        : '${device.broadcastAddress.trim().toLowerCase()}:${device.port}';
    return '$mac|${device.mode.name}|$target';
  }

  /// 读取本地监控服务器与 SSH 主机绑定映射
  Future<Map<String, String>> _loadMonitorHostBindings() {
    return BeszelRepository.loadHostBindings(_storage);
  }

  /// 按 SSH 主机 ID 映射表转换 `hostId -> List<String>` 字典的键
  Map<String, List<String>> _remapHostListMap(
    Map<String, List<String>> source,
    Map<String, String> hostIdMap,
  ) {
    if (hostIdMap.isEmpty) {
      return source;
    }

    final Map<String, List<String>> remapped = <String, List<String>>{};
    for (final MapEntry<String, List<String>> entry in source.entries) {
      final String targetKey = hostIdMap[entry.key] ?? entry.key;
      final List<String> bucket = remapped.putIfAbsent(
        targetKey,
        () => <String>[],
      );
      for (final String value in entry.value) {
        if (!bucket.contains(value)) {
          bucket.add(value);
        }
      }
    }

    return remapped;
  }

  /// 解析 `Map<String, List<String>>` 结构
  Map<String, List<String>> _parseStringListMap(Map<String, dynamic> raw) {
    final Map<String, List<String>> parsed = <String, List<String>>{};
    for (final MapEntry<String, dynamic> entry in raw.entries) {
      if (entry.value is List<dynamic>) {
        parsed[entry.key] = (entry.value as List<dynamic>)
            .whereType<String>()
            .toList();
      }
    }

    return parsed;
  }

  /// 按键合并去重两个 `Map<String, List<String>>`
  Map<String, List<String>> _mergeStringListMap(
    Map<String, List<String>> base,
    Map<String, List<String>> incoming,
  ) {
    final Map<String, List<String>> merged = <String, List<String>>{
      for (final MapEntry<String, List<String>> e in base.entries)
        e.key: List<String>.from(e.value),
    };
    for (final MapEntry<String, List<String>> e in incoming.entries) {
      final List<String> list = merged.putIfAbsent(e.key, () => <String>[]);
      for (final String value in e.value) {
        if (!list.contains(value)) {
          list.add(value);
        }
      }
    }

    return merged;
  }
}
