import '../../core/logging/app_logger.dart';
import '../../core/storage/app_storage.dart';
import '../../core/utils/id_generator.dart';
import '../models/registered_domain.dart';

/// 已登记域名本地持久化仓库
///
/// 负责独立读写 `domains_v1.json`，首次启动默认返回空列表，不内嵌任何个人域名预设。
class DomainRepository {
  /// 构造域名仓库
  DomainRepository({required this._storage});

  /// 本地持久化文件名
  static const String storageFileName = 'domains_v1.json';

  /// 当前本地存储 Schema 版本号
  static const int currentSchemaVersion = 1;

  /// 底层原子存储实例
  final AppStorage _storage;

  /// 加载全部已登记域名（按 `order` 升序排列）
  Future<List<RegisteredDomain>> loadDomains() async {
    final Map<String, dynamic>? stored = await _storage.readJsonObject(
      storageFileName,
    );
    if (stored == null || stored['domains'] is! List<dynamic>) {
      return const <RegisteredDomain>[];
    }

    final List<dynamic> rawList = stored['domains'] as List<dynamic>;
    final List<RegisteredDomain> result = <RegisteredDomain>[];
    final Set<String> seenDomains = <String>{};

    // 解析并过滤无效或重复条目，确保内存状态始终干净可用
    for (int i = 0; i < rawList.length; i += 1) {
      final Object? entry = rawList[i];
      if (entry is! Map<String, dynamic>) {
        continue;
      }

      try {
        final RegisteredDomain item = RegisteredDomain.fromJson(entry);
        if (!RegisteredDomain.isValidDomain(item.domain) ||
            seenDomains.contains(item.domain)) {
          continue;
        }

        final String resolvedId = item.id.isNotEmpty
            ? item.id
            : IdGenerator.uuidV4();
        result.add(item.copyWith(id: resolvedId));
        seenDomains.add(item.domain);
      } catch (error) {
        AppLogger.warn(
          modulePath: 'data/repositories',
          className: 'DomainRepository',
          methodName: 'loadDomains',
          message: 'Skipped malformed domain entry during load.',
          params: <String, Object?>{'index': i, 'error': error.toString()},
        );
      }
    }

    result.sort((RegisteredDomain a, RegisteredDomain b) {
      return a.order.compareTo(b.order);
    });
    return result;
  }

  /// 原子持久化已登记域名列表（自动规范化连续顺序）
  Future<void> saveDomains(List<RegisteredDomain> domains) async {
    final List<Map<String, dynamic>> serialized = <Map<String, dynamic>>[
      for (int i = 0; i < domains.length; i += 1)
        domains[i].copyWith(order: i).toJson(),
    ];

    await _storage.writeJsonObject(storageFileName, <String, dynamic>{
      'schemaVersion': currentSchemaVersion,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
      'domains': serialized,
    });
  }
}
