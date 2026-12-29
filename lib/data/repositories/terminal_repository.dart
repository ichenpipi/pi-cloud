import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/logging/app_logger.dart';
import '../../core/storage/app_storage.dart';
import '../models/ssh_host.dart';
import '../models/ssh_tunnel_rule.dart';
import '../models/terminal_snippet.dart';

/// SSH 主机清单、常用指令与加密凭据持久化仓库
///
/// 主机元数据与常用指令写入应用私有 JSON 文件；密码与私钥仅保存在 Android Keystore。
class TerminalRepository {
  /// 构造终端仓储
  TerminalRepository({
    required this._storage,
    FlutterSecureStorage? secureStorage,
  }) : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  /// SSH 主机清单文件名
  static const String hostsFileName = 'ssh_hosts_v1.json';

  /// 常用指令文件名
  static const String snippetsFileName = 'terminal_snippets_v1.json';

  /// SFTP 快捷目录书签文件名
  static const String sftpBookmarksFileName = 'sftp_bookmarks_v1.json';

  /// SSH 本地端口转发规则文件名
  static const String tunnelsFileName = 'ssh_tunnels_v1.json';

  /// 主机关注 Systemd 服务清单文件名
  static const String trackedServicesFileName = 'systemd_tracked_v1.json';

  /// 当前本地存储 Schema 版本号
  static const int currentSchemaVersion = 1;

  /// 底层原子存储实例
  final AppStorage _storage;

  /// 系统安全存储（Android Keystore 加密）
  final FlutterSecureStorage _secureStorage;

  /// 加载全部已保存的 SSH 主机配置（按 `order` 升序）；首次无记录时写入默认主机元数据
  Future<List<SshHost>> loadHosts() async {
    final Map<String, dynamic>? stored = await _storage.readJsonObject(
      hostsFileName,
    );
    if (stored == null) {
      final List<SshHost> defaults = SshHost.defaultPresets();
      await saveHosts(defaults);
      AppLogger.info(
        modulePath: 'data/repositories',
        className: 'TerminalRepository',
        methodName: 'loadHosts',
        message: 'Initialized default SSH host presets.',
        params: <String, Object?>{'count': defaults.length},
      );
      return defaults;
    }

    final Object? rawList = stored['hosts'];
    if (rawList is! List<dynamic>) {
      return const <SshHost>[];
    }

    final List<SshHost> hosts = <SshHost>[];
    for (final Object? entry in rawList) {
      if (entry is Map<String, dynamic>) {
        try {
          hosts.add(SshHost.fromJson(entry));
        } catch (error) {
          AppLogger.warn(
            modulePath: 'data/repositories',
            className: 'TerminalRepository',
            methodName: 'loadHosts',
            message: 'Skipped malformed SSH host entry.',
            params: <String, Object?>{'error': error.toString()},
          );
        }
      }
    }
    hosts.sort((SshHost a, SshHost b) => a.order.compareTo(b.order));
    return hosts;
  }

  /// 持久化 SSH 主机配置列表
  Future<void> saveHosts(List<SshHost> hosts) async {
    final Map<String, dynamic> payload = <String, dynamic>{
      'schemaVersion': currentSchemaVersion,
      'hosts': hosts.map((SshHost item) => item.toJson()).toList(),
    };
    await _storage.writeJsonObject(hostsFileName, payload);
  }

  /// 读取指定主机在 Keystore 中的加密凭据
  Future<SshHostCredential?> readCredential(String hostId) async {
    try {
      final String? raw = await _secureStorage.read(
        key: _credentialKey(hostId),
      );
      if (raw == null || raw.trim().isEmpty) {
        return null;
      }

      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }

      return SshHostCredential.fromJson(decoded);
    } catch (error) {
      AppLogger.warn(
        modulePath: 'data/repositories',
        className: 'TerminalRepository',
        methodName: 'readCredential',
        message: 'Failed to read SSH credential from secure storage.',
        params: <String, Object?>{'hostId': hostId, 'error': error.toString()},
      );
      return null;
    }
  }

  /// 将指定主机的敏感凭据加密写入 Keystore
  Future<void> saveCredential(
    String hostId,
    SshHostCredential credential,
  ) async {
    await _secureStorage.write(
      key: _credentialKey(hostId),
      value: jsonEncode(credential.toJson()),
    );
    AppLogger.info(
      modulePath: 'data/repositories',
      className: 'TerminalRepository',
      methodName: 'saveCredential',
      message: 'Saved SSH credential into secure storage.',
      params: <String, Object?>{'hostId': hostId},
    );
  }

  /// 删除指定主机在 Keystore 中的加密凭据
  Future<void> deleteCredential(String hostId) async {
    await _secureStorage.delete(key: _credentialKey(hostId));
    AppLogger.info(
      modulePath: 'data/repositories',
      className: 'TerminalRepository',
      methodName: 'deleteCredential',
      message: 'Deleted SSH credential from secure storage.',
      params: <String, Object?>{'hostId': hostId},
    );
  }

  /// 加载常用指令；首次无文件时写入默认运维指令
  Future<List<TerminalSnippet>> loadSnippets() async {
    final Map<String, dynamic>? stored = await _storage.readJsonObject(
      snippetsFileName,
    );
    if (stored == null) {
      final List<TerminalSnippet> defaults = TerminalSnippet.defaultPresets();
      await saveSnippets(defaults);
      return defaults;
    }

    final Object? rawList = stored['snippets'];
    if (rawList is! List<dynamic>) {
      return TerminalSnippet.defaultPresets();
    }

    final List<TerminalSnippet> snippets = <TerminalSnippet>[];
    for (final Object? entry in rawList) {
      if (entry is Map<String, dynamic>) {
        try {
          snippets.add(TerminalSnippet.fromJson(entry));
        } catch (error) {
          AppLogger.warn(
            modulePath: 'data/repositories',
            className: 'TerminalRepository',
            methodName: 'loadSnippets',
            message: 'Skipped malformed terminal snippet entry.',
            params: <String, Object?>{'error': error.toString()},
          );
        }
      }
    }
    return snippets;
  }

  /// 持久化常用指令列表
  Future<void> saveSnippets(List<TerminalSnippet> snippets) async {
    final Map<String, dynamic> payload = <String, dynamic>{
      'schemaVersion': currentSchemaVersion,
      'snippets': snippets
          .map((TerminalSnippet item) => item.toJson())
          .toList(),
    };
    await _storage.writeJsonObject(snippetsFileName, payload);
  }

  /// 按文件名维护的 `byHost` 映射串行读改写队列，防止并发更新不同主机相互覆盖
  final Map<String, Future<void>> _byHostQueues = <String, Future<void>>{};

  /// 在指定每主机映射文件上串行执行读改写操作
  Future<void> _enqueueByHostMutation(
    String fileName,
    Future<void> Function() action,
  ) {
    final Future<void> previous =
        _byHostQueues[fileName] ?? Future<void>.value();
    final Future<void> current = previous.then((_) => action());
    final Future<void> tracked = current.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    _byHostQueues[fileName] = tracked;
    tracked.whenComplete(() {
      if (identical(_byHostQueues[fileName], tracked)) {
        _byHostQueues.remove(fileName);
      }
    });
    return current;
  }

  /// 全量读取指定每主机映射文件中的 `hostId -> List<String>` 字典
  Future<Map<String, List<String>>> _loadAllHostStringLists(
    String fileName,
  ) async {
    final Map<String, dynamic>? stored = await _storage.readJsonObject(
      fileName,
    );
    if (stored == null || stored['byHost'] is! Map<String, dynamic>) {
      return const <String, List<String>>{};
    }

    final Map<String, dynamic> rawMap =
        stored['byHost'] as Map<String, dynamic>;
    final Map<String, List<String>> result = <String, List<String>>{};
    for (final MapEntry<String, dynamic> entry in rawMap.entries) {
      if (entry.value is List<dynamic>) {
        result[entry.key] = (entry.value as List<dynamic>)
            .whereType<String>()
            .toList();
      }
    }

    return result;
  }

  /// 全量写入指定每主机映射文件
  Future<void> _saveAllHostStringLists(
    String fileName,
    Map<String, List<String>> byHost,
  ) {
    return _enqueueByHostMutation(fileName, () async {
      await _storage.writeJsonObject(fileName, <String, dynamic>{
        'schemaVersion': currentSchemaVersion,
        'byHost': byHost,
      });
    });
  }

  /// 按主机 ID 串行更新或移除指定映射文件内的单项列表
  Future<void> _updateHostStringList(
    String fileName,
    String hostId,
    List<String>? values,
  ) {
    return _enqueueByHostMutation(fileName, () async {
      final Map<String, dynamic> existing =
          await _storage.readJsonObject(fileName) ?? <String, dynamic>{};
      final Map<String, dynamic> byHost =
          existing['byHost'] is Map<String, dynamic>
          ? Map<String, dynamic>.from(
              existing['byHost'] as Map<String, dynamic>,
            )
          : <String, dynamic>{};
      if (values == null) {
        if (!byHost.containsKey(hostId)) {
          return;
        }
        byHost.remove(hostId);
      } else {
        byHost[hostId] = values;
      }

      await _storage.writeJsonObject(fileName, <String, dynamic>{
        'schemaVersion': currentSchemaVersion,
        'byHost': byHost,
      });
    });
  }

  /// 读取全部主机的 SFTP 快捷目录书签映射表（`hostId -> paths`）
  Future<Map<String, List<String>>> loadAllSftpBookmarks() {
    return _loadAllHostStringLists(sftpBookmarksFileName);
  }

  /// 全量持久化 SFTP 快捷目录书签映射表
  Future<void> saveAllSftpBookmarks(Map<String, List<String>> byHost) {
    return _saveAllHostStringLists(sftpBookmarksFileName, byHost);
  }

  /// 读取指定主机的 SFTP 快捷目录书签列表
  Future<List<String>> loadSftpBookmarks(String hostId) async {
    final Map<String, List<String>> all = await _loadAllHostStringLists(
      sftpBookmarksFileName,
    );
    return all[hostId] ?? const <String>['/etc/nginx', '/opt', '/var/log'];
  }

  /// 保存指定主机的 SFTP 快捷目录书签列表
  Future<void> saveSftpBookmarks(String hostId, List<String> paths) {
    return _updateHostStringList(sftpBookmarksFileName, hostId, paths);
  }

  /// 加载全部 SSH 本地端口转发规则
  Future<List<SshTunnelRule>> loadTunnelRules() async {
    final Map<String, dynamic>? stored = await _storage.readJsonObject(
      tunnelsFileName,
    );
    if (stored == null) {
      return const <SshTunnelRule>[];
    }

    final Object? rawList = stored['rules'];
    if (rawList is! List<dynamic>) {
      return const <SshTunnelRule>[];
    }

    final List<SshTunnelRule> rules = <SshTunnelRule>[];
    for (final Object? entry in rawList) {
      if (entry is Map<String, dynamic>) {
        try {
          rules.add(SshTunnelRule.fromJson(entry));
        } catch (error) {
          AppLogger.warn(
            modulePath: 'data/repositories',
            className: 'TerminalRepository',
            methodName: 'loadTunnelRules',
            message: 'Skipped malformed SSH tunnel rule.',
            params: <String, Object?>{'error': error.toString()},
          );
        }
      }
    }

    return rules;
  }

  /// 持久化全部 SSH 本地端口转发规则
  Future<void> saveTunnelRules(List<SshTunnelRule> rules) async {
    await _storage.writeJsonObject(tunnelsFileName, <String, dynamic>{
      'schemaVersion': currentSchemaVersion,
      'rules': rules.map((SshTunnelRule item) => item.toJson()).toList(),
    });
  }

  /// 读取全部主机的关注 Systemd 服务映射表（`hostId -> units`）
  Future<Map<String, List<String>>> loadAllTrackedSystemdServices() {
    return _loadAllHostStringLists(trackedServicesFileName);
  }

  /// 全量持久化关注 Systemd 服务映射表
  Future<void> saveAllTrackedSystemdServices(
    Map<String, List<String>> byHost,
  ) {
    return _saveAllHostStringLists(trackedServicesFileName, byHost);
  }

  /// 读取指定主机的关注 Systemd 服务名称列表
  Future<List<String>> loadTrackedSystemdServices(String hostId) async {
    const List<String> defaults = <String>[
      'nginx',
      'docker',
      'sshd',
      'authelia',
      'beszel-agent',
    ];
    final Map<String, List<String>> all = await _loadAllHostStringLists(
      trackedServicesFileName,
    );
    return all[hostId] ?? defaults;
  }

  /// 保存指定主机的关注 Systemd 服务名称列表
  Future<void> saveTrackedSystemdServices(
    String hostId,
    List<String> units,
  ) {
    return _updateHostStringList(trackedServicesFileName, hostId, units);
  }

  /// 清理已删除 SSH 主机关联的 SFTP 书签与关注 Systemd 服务配置
  Future<void> deleteHostConfigs(String hostId) async {
    await _updateHostStringList(sftpBookmarksFileName, hostId, null);
    await _updateHostStringList(trackedServicesFileName, hostId, null);
  }

  /// 生成 Keystore 凭据唯一键名
  String _credentialKey(String hostId) {
    return 'pi_cloud_ssh_cred_$hostId';
  }
}
