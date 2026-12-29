import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quick_actions/quick_actions.dart';

import '../../app/di_providers.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/logging/app_logger.dart';
import '../../core/utils/id_generator.dart';
import '../../core/widgets/reorderable_helpers.dart';
import '../../data/models/probe_result.dart';
import '../../data/models/server_category.dart';
import '../../data/models/service_item.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/catalog_repository.dart';

/// 服务器分类与服务目录状态控制器
class CatalogNotifier extends AsyncNotifier<CatalogData> {
  /// 串行变更队列尾指针，避免快速连续操作读取旧快照互相覆盖
  Future<void> _mutationQueue = Future<void>.value();

  /// 将目录修改操作接入串行队列，保证读改写严格按序执行
  Future<T> _enqueueMutation<T>(Future<T> Function() action) {
    final Completer<T> completer = Completer<T>();
    _mutationQueue = _mutationQueue.then((_) async {
      try {
        final T result = await action();
        completer.complete(result);
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  @override
  Future<CatalogData> build() async {
    final CatalogRepository repo = ref.read(catalogRepositoryProvider);
    final CatalogData data = await repo.loadOrInitialize();
    await _syncQuickActions(data);
    return data;
  }

  /// 校验分类名称在现有分类中唯一（去首尾空白且忽略大小写）
  void _assertUniqueCategoryName(
    List<ServerCategory> existing,
    String candidateName, {
    String? excludeId,
  }) {
    final String normalized = candidateName.trim().toLowerCase();
    final bool duplicate = existing.any(
      (ServerCategory item) =>
          item.id != excludeId && item.name.trim().toLowerCase() == normalized,
    );
    if (duplicate) {
      throw FormatException(AppL10n.current.categoryNameDuplicate);
    }
  }

  /// 新增服务器分类
  Future<void> addCategory({
    required String name,
    required String badge,
    required int colorValue,
    String? authPortalUrl,
    String note = '',
  }) {
    return _enqueueMutation<void>(() async {
      final CatalogData current = await future;
      final String trimmedName = name.trim();
      _assertUniqueCategoryName(current.categories, trimmedName);

      final String id = IdGenerator.uuidV4();
      final ServerCategory created = ServerCategory(
        id: id,
        name: trimmedName,
        badge: badge.trim().toUpperCase(),
        colorValue: colorValue,
        order: current.categories.length,
        authPortalUrl: (authPortalUrl == null || authPortalUrl.trim().isEmpty)
            ? null
            : authPortalUrl.trim(),
        note: note.trim(),
      );

      final CatalogData next = CatalogData(
        categories: <ServerCategory>[...current.categories, created],
        services: current.services,
      );
      await _commit(next);
    });
  }

  /// 更新已有分类信息；认证门户变更时由认证状态控制器监听目录变化自动清理旧会话缓存
  Future<void> updateCategory(ServerCategory updated) {
    return _enqueueMutation<void>(() async {
      final CatalogData current = await future;
      _assertUniqueCategoryName(
        current.categories,
        updated.name,
        excludeId: updated.id,
      );

      final List<ServerCategory> categories = current.categories.map((
        ServerCategory item,
      ) {
        if (item.id == updated.id) {
          return updated.copyWith(
            name: updated.name.trim(),
            badge: updated.badge.trim().toUpperCase(),
            note: updated.note.trim(),
          );
        }

        return item;
      }).toList();

      await _commit(
        CatalogData(categories: categories, services: current.services),
      );
    });
  }

  /// 删除分类及其下属全部服务，并清理关联测活与会话缓存
  Future<void> deleteCategory(String categoryId) {
    return _enqueueMutation<void>(() async {
      final CatalogData current = await future;
      final List<ServerCategory> remainingCategories = current.categories
          .where((ServerCategory item) => item.id != categoryId)
          .toList();
      final List<ServerCategory> reindexed = _reindexCategories(
        remainingCategories,
      );
      final List<ServiceItem> remainingServices = current.services
          .where((ServiceItem item) => item.categoryId != categoryId)
          .toList();

      await _commit(
        CatalogData(categories: reindexed, services: remainingServices),
        pruneDerivedState: true,
      );
    });
  }

  /// 切换分类折叠状态
  Future<void> toggleCategoryCollapsed(String categoryId) {
    return _enqueueMutation<void>(() async {
      final CatalogData current = await future;
      final List<ServerCategory> updated = current.categories.map((
        ServerCategory item,
      ) {
        if (item.id == categoryId) {
          return item.copyWith(collapsed: !item.collapsed);
        }

        return item;
      }).toList();
      await _commit(
        CatalogData(categories: updated, services: current.services),
      );
    });
  }

  /// 按拖拽起止下标重排分类顺序并持久化
  Future<void> reorderCategories(int oldIndex, int newIndex) {
    return _enqueueMutation<void>(() async {
      // 读取当前分类并按展示序号排序
      final CatalogData current = await future;
      final List<ServerCategory> ordered = List<ServerCategory>.from(
        current.categories,
      )..sort((ServerCategory a, ServerCategory b) => a.order.compareTo(b.order));

      // 计算重排结果，未发生有效位移时直接返回
      final List<ServerCategory>? reordered = reorderListItem<ServerCategory>(
        ordered,
        oldIndex,
        newIndex,
      );
      if (reordered == null) {
        return;
      }

      // 重新连续编号分类序号并持久化
      await _commit(
        CatalogData(
          categories: _reindexCategories(reordered),
          services: current.services,
        ),
      );
    });
  }

  /// 在指定分类下新增服务条目并重排分类内序号
  Future<void> addService({
    required String categoryId,
    required String name,
    required String url,
    String note = '',
    String iconKey = 'public',
    bool pinned = false,
    ServiceOpenMode openMode = ServiceOpenMode.inApp,
    bool preferDesktopMode = false,
  }) {
    return _enqueueMutation<void>(() async {
      final CatalogData current = await future;
      final int nextOrder = current.servicesInCategory(categoryId).length;
      final ServiceItem created = ServiceItem(
        id: IdGenerator.uuidV4(),
        categoryId: categoryId,
        name: name.trim(),
        url: CatalogRepository.normalizeUrl(url),
        order: nextOrder,
        note: note.trim(),
        iconKey: iconKey,
        pinned: pinned,
        openMode: openMode,
        preferDesktopMode: preferDesktopMode,
      );

      final List<ServiceItem> normalized = _normalizeCategoryOrders(
        <ServiceItem>[...current.services, created],
        <String>{categoryId},
      );
      await _commit(
        CatalogData(categories: current.categories, services: normalized),
      );
    });
  }

  /// 更新已有服务条目并重排受影响分类的序号
  Future<void> updateService(ServiceItem updated) {
    return _enqueueMutation<void>(() async {
      final CatalogData current = await future;
      final Set<String> affectedCategoryIds = <String>{updated.categoryId};
      final List<ServiceItem> services = current.services.map((
        ServiceItem item,
      ) {
        if (item.id == updated.id) {
          affectedCategoryIds.add(item.categoryId);
          return updated;
        }

        return item;
      }).toList();

      final List<ServiceItem> normalized = _normalizeCategoryOrders(
        services,
        affectedCategoryIds,
      );
      await _commit(
        CatalogData(categories: current.categories, services: normalized),
      );
    });
  }

  /// 删除单条服务并重排所属分类顺序，同时清理对应测活缓存
  Future<void> deleteService(String serviceId) {
    return _enqueueMutation<void>(() async {
      final CatalogData current = await future;
      String? affectedCategoryId;
      final List<ServiceItem> remaining = <ServiceItem>[];
      for (final ServiceItem item in current.services) {
        if (item.id == serviceId) {
          affectedCategoryId = item.categoryId;
        } else {
          remaining.add(item);
        }
      }

      if (affectedCategoryId == null) {
        return;
      }

      final List<ServiceItem> normalized = _normalizeCategoryOrders(
        remaining,
        <String>{affectedCategoryId},
      );
      await _commit(
        CatalogData(categories: current.categories, services: normalized),
        pruneDerivedState: true,
      );
    });
  }

  /// 切换服务置顶收藏状态并同步重排分类内序号
  Future<void> togglePinService(String serviceId) {
    return _enqueueMutation<void>(() async {
      final CatalogData current = await future;
      String? targetCategoryId;
      final List<ServiceItem> toggled = current.services.map((
        ServiceItem item,
      ) {
        if (item.id == serviceId) {
          targetCategoryId = item.categoryId;
          return item.copyWith(pinned: !item.pinned);
        }

        return item;
      }).toList();

      if (targetCategoryId == null) {
        return;
      }

      final List<ServiceItem> normalized = _normalizeCategoryOrders(
        toggled,
        <String>{targetCategoryId!},
      );
      await _commit(
        CatalogData(categories: current.categories, services: normalized),
      );
    });
  }

  /// 将指定服务移动到目标分类同组（置顶组或普通组）的指定位置
  ///
  /// 同时支持同分类内重排与跨分类拖拽移动；移动过程中保持服务原有的 [ServiceItem.pinned] 状态。
  /// [targetIndexInGroup] 为移入后在目标同组内的期望 0 基下标（超出范围或传 `null` 时追加到同组末尾）。
  /// 实际产生分类或顺序变化时返回 `true`，无变化或目标无效时返回 `false`。
  Future<bool> moveServiceToPosition({
    required String serviceId,
    required String targetCategoryId,
    int? targetIndexInGroup,
  }) {
    return _enqueueMutation<bool>(() async {
      // 定位待移动服务并校验目标分类存在
      final CatalogData current = await future;
      ServiceItem? target;
      for (final ServiceItem item in current.services) {
        if (item.id == serviceId) {
          target = item;
          break;
        }
      }

      final bool categoryExists = current.categories.any(
        (ServerCategory cat) => cat.id == targetCategoryId,
      );
      if (target == null || !categoryExists) {
        return false;
      }

      // 区分同分类重排与跨分类移动并计算新排序序列
      final String sourceCategoryId = target.categoryId;
      final bool sameCategory = sourceCategoryId == targetCategoryId;
      final List<ServiceItem> targetAll = current.servicesInCategory(
        targetCategoryId,
      );
      final List<ServiceItem> targetPinned = targetAll
          .where((ServiceItem s) => s.pinned && s.id != serviceId)
          .toList();
      final List<ServiceItem> targetNormal = targetAll
          .where((ServiceItem s) => !s.pinned && s.id != serviceId)
          .toList();

      final List<ServiceItem> destinationGroup = target.pinned
          ? targetPinned
          : targetNormal;
      final int insertIndex = targetIndexInGroup == null
          ? destinationGroup.length
          : targetIndexInGroup.clamp(0, destinationGroup.length);

      // 同分类场景下若最终位置与原位置一致则跳过落盘
      if (sameCategory) {
        final List<ServiceItem> previousGroup = targetAll
            .where((ServiceItem s) => s.pinned == target!.pinned)
            .toList();
        final int previousIndex = previousGroup.indexWhere(
          (ServiceItem s) => s.id == serviceId,
        );
        if (previousIndex == insertIndex) {
          return false;
        }
      }

      // 将服务插入目标组并汇总受影响分类的连续序号映射
      final ServiceItem movedService = sameCategory
          ? target
          : target.copyWith(categoryId: targetCategoryId);
      destinationGroup.insert(insertIndex, movedService);
      final List<ServiceItem> targetCombined = <ServiceItem>[
        ...targetPinned,
        ...targetNormal,
      ];

      final Map<String, int> orderMap = <String, int>{};
      for (int i = 0; i < targetCombined.length; i += 1) {
        orderMap[targetCombined[i].id] = i;
      }

      if (!sameCategory) {
        final List<ServiceItem> sourceRemaining = current
            .servicesInCategory(sourceCategoryId)
            .where((ServiceItem s) => s.id != serviceId)
            .toList();
        for (int i = 0; i < sourceRemaining.length; i += 1) {
          orderMap[sourceRemaining[i].id] = i;
        }
      }

      // 回写更新后的分类归属与连续序号并提交持久化
      final List<ServiceItem> updatedServices = current.services.map((
        ServiceItem item,
      ) {
        final ServiceItem resolved = item.id == serviceId ? movedService : item;
        final int? nextOrder = orderMap[resolved.id];
        if (nextOrder != null && nextOrder != resolved.order) {
          return resolved.copyWith(order: nextOrder);
        }

        return resolved;
      }).toList();

      await _commit(
        CatalogData(categories: current.categories, services: updatedServices),
      );
      return true;
    });
  }

  /// 清空全部分类与服务配置，重置为空列表并清理关联缓存
  Future<void> clearCatalog() {
    return _enqueueMutation<void>(() async {
      await _commit(
        const CatalogData(
          categories: <ServerCategory>[],
          services: <ServiceItem>[],
        ),
        pruneDerivedState: true,
      );
    });
  }

  /// 持久化目录状态、同步桌面快捷方式，并按需剪枝关联缓存
  Future<void> _commit(
    CatalogData next, {
    bool pruneDerivedState = false,
  }) async {
    await ref.read(catalogRepositoryProvider).save(next);
    state = AsyncData<CatalogData>(next);
    await _syncQuickActions(next);

    if (pruneDerivedState) {
      final Set<String> validServiceIds = next.services
          .map((ServiceItem s) => s.id)
          .toSet();
      ref.read(probeResultsProvider.notifier).retainValidServices(validServiceIds);
    }
  }

  /// 按“置顶优先、同组升序”重排指定分类集合内的服务连续序号
  List<ServiceItem> _normalizeCategoryOrders(
    List<ServiceItem> services,
    Set<String> categoryIds,
  ) {
    final Map<String, int> orderMap = <String, int>{};
    final CatalogData draft = CatalogData(
      categories: const <ServerCategory>[],
      services: services,
    );

    for (final String categoryId in categoryIds) {
      final List<ServiceItem> ordered = draft.servicesInCategory(categoryId);
      for (int i = 0; i < ordered.length; i += 1) {
        orderMap[ordered[i].id] = i;
      }
    }

    return services.map((ServiceItem item) {
      final int? nextOrder = orderMap[item.id];
      if (nextOrder != null && nextOrder != item.order) {
        return item.copyWith(order: nextOrder);
      }

      return item;
    }).toList();
  }

  /// 重新连续编号分类顺序
  List<ServerCategory> _reindexCategories(List<ServerCategory> input) {
    final List<ServerCategory> result = <ServerCategory>[];
    for (int i = 0; i < input.length; i += 1) {
      result.add(input[i].copyWith(order: i));
    }
    return result;
  }

  /// 将最多 4 个置顶服务同步为 Android 桌面图标长按快捷方式
  Future<void> _syncQuickActions(CatalogData data) async {
    if (!Platform.isAndroid) {
      return;
    }

    try {
      const QuickActions quickActions = QuickActions();
      final List<ServiceItem> candidates = data.pinnedServices.isNotEmpty
          ? data.pinnedServices
          : data.services;
      final List<ShortcutItem> items = candidates
          .take(4)
          .map(
            (ServiceItem service) => ShortcutItem(
              type: 'service:${service.id}',
              localizedTitle: service.name,
              icon: 'ic_launcher',
            ),
          )
          .toList();
      await quickActions.setShortcutItems(items);
    } catch (error) {
      AppLogger.warn(
        modulePath: 'features/services',
        className: 'CatalogNotifier',
        methodName: '_syncQuickActions',
        message: 'Failed to sync Android app shortcuts.',
        params: <String, Object?>{'error': error.toString()},
      );
    }
  }
}

/// 服务器分类与服务目录 Provider
final AsyncNotifierProvider<CatalogNotifier, CatalogData> catalogProvider =
    AsyncNotifierProvider<CatalogNotifier, CatalogData>(CatalogNotifier.new);

/// 服务测活与 TLS 证书结果状态控制器
class ProbeNotifier extends Notifier<Map<String, ProbeResult>> {
  @override
  Map<String, ProbeResult> build() {
    return const <String, ProbeResult>{};
  }

  /// 校验服务 ID 在当前已加载目录中是否仍存在，避免在途测活回写已删除服务
  bool _isServiceStillInCatalog(String serviceId) {
    final CatalogData? catalog = ref.read(catalogProvider).value;
    if (catalog == null) {
      return true;
    }

    return catalog.services.any((ServiceItem item) => item.id == serviceId);
  }

  /// 探测单条服务
  Future<void> probeSingle(ServiceItem service) async {
    state = <String, ProbeResult>{
      ...state,
      service.id: ProbeResult.probing(service.id),
    };

    final AuthRepository authRepo = ref.read(authRepositoryProvider);
    final ProbeResult result = await ref
        .read(serviceProbeClientProvider)
        .probeService(service, cookieProvider: authRepo.buildCookieHeaderForUri);

    if (!ref.mounted || !_isServiceStillInCatalog(service.id)) {
      return;
    }

    state = <String, ProbeResult>{...state, service.id: result};
  }

  /// 并发探测多条服务并实时增量更新界面状态
  Future<void> probeMany(List<ServiceItem> services) async {
    if (services.isEmpty) {
      return;
    }

    final Map<String, ProbeResult> loadingMap = <String, ProbeResult>{...state};
    for (final ServiceItem service in services) {
      loadingMap[service.id] = ProbeResult.probing(service.id);
    }
    state = loadingMap;

    final AuthRepository authRepo = ref.read(authRepositoryProvider);
    await ref
        .read(serviceProbeClientProvider)
        .probeMany(
          services,
          cookieProvider: authRepo.buildCookieHeaderForUri,
          onSingleCompleted: (ProbeResult result) {
            if (!ref.mounted || !_isServiceStillInCatalog(result.serviceId)) {
              return;
            }

            state = <String, ProbeResult>{...state, result.serviceId: result};
          },
        );
  }

  /// 仅保留有效服务 ID 对应的探测缓存，清理已删服务的残留结果
  void retainValidServices(Set<String> validServiceIds) {
    final Map<String, ProbeResult> next = <String, ProbeResult>{
      for (final MapEntry<String, ProbeResult> entry in state.entries)
        if (validServiceIds.contains(entry.key)) entry.key: entry.value,
    };
    if (next.length != state.length) {
      state = next;
    }
  }
}

/// 服务探测结果映射 Provider（`serviceId -> ProbeResult`）
final NotifierProvider<ProbeNotifier, Map<String, ProbeResult>>
probeResultsProvider =
    NotifierProvider<ProbeNotifier, Map<String, ProbeResult>>(
      ProbeNotifier.new,
    );
