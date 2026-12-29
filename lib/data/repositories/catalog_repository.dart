import 'dart:convert';

import '../../core/l10n/app_l10n.dart';
import '../../core/logging/app_logger.dart';
import '../../core/storage/app_storage.dart';
import '../../core/utils/id_generator.dart';
import '../../core/utils/url_utils.dart';
import '../models/server_category.dart';
import '../models/service_item.dart';
import '../presets/default_catalog.dart';

/// 配置 JSON 导入模式枚举
enum CatalogImportMode {
  /// 合并导入：按分类名与服务 URL 去重，仅追加不存在的新项
  merge,
  /// 覆盖替换：用导入文件完整替换现有分类与服务清单
  replace,
}

/// 服务目录内存快照
class CatalogData {
  /// 构造服务目录快照
  const CatalogData({
    required this.categories,
    required this.services,
  });

  /// 当前分类列表（按 `order` 升序）
  final List<ServerCategory> categories;

  /// 当前服务列表
  final List<ServiceItem> services;

  /// 获取指定分类下的服务（置顶服务排在最前，同组内按 `order` 升序排列）
  List<ServiceItem> servicesInCategory(String categoryId) {
    final List<ServiceItem> filtered = services
        .where((ServiceItem item) => item.categoryId == categoryId)
        .toList();
    filtered.sort((ServiceItem a, ServiceItem b) {
      if (a.pinned != b.pinned) {
        return a.pinned ? -1 : 1;
      }

      return a.order.compareTo(b.order);
    });
    return filtered;
  }

  /// 获取置顶收藏服务列表
  List<ServiceItem> get pinnedServices {
    final List<ServiceItem> pinned = services
        .where((ServiceItem item) => item.pinned)
        .toList();
    pinned.sort((ServiceItem a, ServiceItem b) => a.order.compareTo(b.order));
    return pinned;
  }
}

/// 导入操作统计摘要
class CatalogImportSummary {
  /// 构造导入结果摘要
  const CatalogImportSummary({
    required this.addedCategories,
    required this.addedServices,
    required this.skippedServices,
  });

  /// 本次新增或导入的分类数
  final int addedCategories;

  /// 本次新增或导入的服务数
  final int addedServices;

  /// 合并模式下因重复而跳过的服务数
  final int skippedServices;
}

/// 服务器分类与服务 URL 持久化仓库
///
/// 负责目录数据的读取、保存、预置初始化以及带 Schema 校验的 JSON 导入导出。
class CatalogRepository {
  /// 构造目录仓库
  CatalogRepository({required this._storage});

  /// 本地持久化文件名
  static const String storageFileName = 'catalog_v1.json';

  /// 当前备份 JSON Schema 版本号
  static const int currentSchemaVersion = 1;

  /// 底层原子存储实例
  final AppStorage _storage;

  /// 校验 URL 是否为合法的 `http` 或 `https` 地址
  static bool isValidHttpUrl(String rawUrl) {
    return UrlUtils.isValidHttpUrl(rawUrl);
  }

  /// 规范化 URL 字符串（去除首尾空白）
  static String normalizeUrl(String rawUrl) {
    return rawUrl.trim();
  }

  /// 加载本地目录数据；首次启动无记录时写入并返回默认预置模板
  Future<CatalogData> loadOrInitialize() async {
    final Map<String, dynamic>? stored = await _storage.readJsonObject(
      storageFileName,
    );
    if (stored == null) {
      final DefaultCatalogSnapshot preset = DefaultCatalog.build();
      final CatalogData initialData = CatalogData(
        categories: preset.categories,
        services: preset.services,
      );
      await save(initialData);
      AppLogger.info(
        modulePath: 'data/repositories',
        className: 'CatalogRepository',
        methodName: 'loadOrInitialize',
        message: 'Initialized default preset catalog.',
        params: <String, Object?>{
          'categories': initialData.categories.length,
          'services': initialData.services.length,
        },
      );
      return initialData;
    }

    return _parseCatalogMap(stored, tolerateMalformed: true);
  }

  /// 将目录数据持久化到本地 JSON 文件
  Future<void> save(CatalogData data) async {
    final Map<String, dynamic> payload = _encodeCatalogMap(data);
    await _storage.writeJsonObject(storageFileName, payload);
  }

  /// 将当前目录导出为带元信息与缩进的 JSON 文本
  String exportToJsonString(CatalogData data) {
    final Map<String, dynamic> payload = _encodeCatalogMap(data);
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// 解析并校验导入的 JSON 文本，返回合并或替换后的新目录与统计摘要
  ///
  /// JSON 结构不合法、Schema 版本不支持或存在非法服务 URL 时抛出 [FormatException]。
  (CatalogData, CatalogImportSummary) importFromJsonString({
    required String rawJson,
    required CatalogData currentData,
    required CatalogImportMode mode,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } on FormatException {
      throw FormatException(AppL10n.current.catalogJsonInvalid);
    }

    if (decoded is! Map<String, dynamic>) {
      throw FormatException(AppL10n.current.catalogRootMustBeObject);
    }

    final Object? rawSchema = decoded['schemaVersion'];
    if (rawSchema is! int || rawSchema != currentSchemaVersion) {
      throw FormatException(
        AppL10n.current.catalogUnsupportedVersion('$rawSchema'),
      );
    }

    final CatalogData incoming = _parseCatalogMap(decoded);

    // 校验导入分类名称唯一且所有门户 URL 均为合法 HTTP/HTTPS
    final Set<String> seenCategoryNames = <String>{};
    for (final ServerCategory category in incoming.categories) {
      final String normalizedName = category.name.trim().toLowerCase();
      if (!seenCategoryNames.add(normalizedName)) {
        throw FormatException(
          AppL10n.current.catalogDuplicateCategoryName(category.name.trim()),
        );
      }

      if (category.authPortalUrl != null &&
          !isValidHttpUrl(category.authPortalUrl!)) {
        throw FormatException(
          AppL10n.current.catalogInvalidPortalUrl(category.name),
        );
      }
    }

    for (final ServiceItem service in incoming.services) {
      if (!isValidHttpUrl(service.url)) {
        throw FormatException(
          AppL10n.current.catalogInvalidServiceUrl(service.name, service.url),
        );
      }
    }

    if (mode == CatalogImportMode.replace) {
      return (
        incoming,
        CatalogImportSummary(
          addedCategories: incoming.categories.length,
          addedServices: incoming.services.length,
          skippedServices: 0,
        ),
      );
    }

    // 合并模式：按名称匹配已有分类，按规范化 URL 去重服务
    final List<ServerCategory> mergedCategories = List<ServerCategory>.from(
      currentData.categories,
    );
    final List<ServiceItem> mergedServices = List<ServiceItem>.from(
      currentData.services,
    );

    final Map<String, String> incomingToMergedCategoryId = <String, String>{};
    int addedCategories = 0;

    for (final ServerCategory inCat in incoming.categories) {
      ServerCategory? existingMatch;
      for (final ServerCategory curCat in mergedCategories) {
        if (curCat.id == inCat.id ||
            curCat.name.trim().toLowerCase() ==
                inCat.name.trim().toLowerCase()) {
          existingMatch = curCat;
          break;
        }
      }

      if (existingMatch != null) {
        incomingToMergedCategoryId[inCat.id] = existingMatch.id;
      } else {
        String newId = inCat.id;
        while (newId.isEmpty || mergedCategories.any((c) => c.id == newId)) {
          newId = IdGenerator.uuidV4();
        }
        mergedCategories.add(
          inCat.copyWith(id: newId, order: mergedCategories.length),
        );
        incomingToMergedCategoryId[inCat.id] = newId;
        addedCategories += 1;
      }
    }

    final Set<String> existingUrls = mergedServices
        .map((ServiceItem s) => normalizeUrl(s.url).toLowerCase())
        .toSet();
    int addedServices = 0;
    int skippedServices = 0;

    for (final ServiceItem inSvc in incoming.services) {
      final String normalizedKey = normalizeUrl(inSvc.url).toLowerCase();
      if (existingUrls.contains(normalizedKey)) {
        skippedServices += 1;
        continue;
      }

      final String? mappedCategoryId =
          incomingToMergedCategoryId[inSvc.categoryId];
      if (mappedCategoryId == null) {
        skippedServices += 1;
        continue;
      }

      final int nextOrder = mergedServices
          .where((ServiceItem s) => s.categoryId == mappedCategoryId)
          .length;
      String newServiceId = inSvc.id;
      while (newServiceId.isEmpty ||
          mergedServices.any((s) => s.id == newServiceId)) {
        newServiceId = IdGenerator.uuidV4();
      }

      mergedServices.add(
        inSvc.copyWith(
          id: newServiceId,
          categoryId: mappedCategoryId,
          order: nextOrder,
        ),
      );
      existingUrls.add(normalizedKey);
      addedServices += 1;
    }

    return (
      CatalogData(
        categories: mergedCategories,
        services: mergedServices,
      ),
      CatalogImportSummary(
        addedCategories: addedCategories,
        addedServices: addedServices,
        skippedServices: skippedServices,
      ),
    );
  }

  /// 将目录数据编码为可持久化映射表
  Map<String, dynamic> _encodeCatalogMap(CatalogData data) {
    final List<ServerCategory> sortedCategories = List<ServerCategory>.from(
      data.categories,
    )..sort((ServerCategory a, ServerCategory b) => a.order.compareTo(b.order));

    return <String, dynamic>{
      'schemaVersion': currentSchemaVersion,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'categories': sortedCategories
          .map((ServerCategory item) => item.toJson())
          .toList(),
      'services': data.services
          .map((ServiceItem item) => item.toJson())
          .toList(),
    };
  }

  /// 从 JSON 映射表解析目录对象并排序
  ///
  /// [tolerateMalformed] 为 `true` 时用于本地磁盘加载，跳过单条损坏项并记告警日志；
  /// 外部配置导入传 `false` 保持严格校验并抛出 [FormatException]。
  CatalogData _parseCatalogMap(
    Map<String, dynamic> map, {
    bool tolerateMalformed = false,
  }) {
    final Object? rawCategories = map['categories'];
    final Object? rawServices = map['services'];
    if (rawCategories is! List<dynamic> || rawServices is! List<dynamic>) {
      throw FormatException(AppL10n.current.catalogMissingLists);
    }

    final List<ServerCategory> categories = <ServerCategory>[];
    for (final Object? entry in rawCategories) {
      if (entry is! Map<String, dynamic>) {
        if (tolerateMalformed) {
          AppLogger.warn(
            modulePath: 'data/repositories',
            className: 'CatalogRepository',
            methodName: '_parseCatalogMap',
            message: 'Skipped non-object category entry in local catalog.',
          );
          continue;
        }
        throw FormatException(AppL10n.current.catalogInvalidCategoryItem);
      }

      try {
        categories.add(ServerCategory.fromJson(entry));
      } catch (error) {
        if (!tolerateMalformed) {
          rethrow;
        }
        AppLogger.warn(
          modulePath: 'data/repositories',
          className: 'CatalogRepository',
          methodName: '_parseCatalogMap',
          message: 'Skipped malformed category entry in local catalog.',
          params: <String, Object?>{'error': error},
        );
      }
    }
    categories.sort(
      (ServerCategory a, ServerCategory b) => a.order.compareTo(b.order),
    );

    final List<ServiceItem> services = <ServiceItem>[];
    for (final Object? entry in rawServices) {
      if (entry is! Map<String, dynamic>) {
        if (tolerateMalformed) {
          AppLogger.warn(
            modulePath: 'data/repositories',
            className: 'CatalogRepository',
            methodName: '_parseCatalogMap',
            message: 'Skipped non-object service entry in local catalog.',
          );
          continue;
        }
        throw FormatException(AppL10n.current.catalogInvalidServiceItem);
      }

      try {
        services.add(ServiceItem.fromJson(entry));
      } catch (error) {
        if (!tolerateMalformed) {
          rethrow;
        }
        AppLogger.warn(
          modulePath: 'data/repositories',
          className: 'CatalogRepository',
          methodName: '_parseCatalogMap',
          message: 'Skipped malformed service entry in local catalog.',
          params: <String, Object?>{'error': error},
        );
      }
    }

    return CatalogData(categories: categories, services: services);
  }
}
