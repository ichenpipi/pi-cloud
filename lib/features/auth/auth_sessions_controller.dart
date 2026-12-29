import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/di_providers.dart';
import '../../core/utils/url_utils.dart';
import '../../data/models/auth_session_state.dart';
import '../../data/models/probe_result.dart';
import '../../data/models/server_category.dart';
import '../../data/models/service_item.dart';
import '../../data/repositories/catalog_repository.dart';
import '../services/catalog_controller.dart';

/// 最近一次门户登录成功事件（用于通知工作台等跨页组件立即刷新）
class AuthAuthenticatedEvent {
  /// 构造登录成功事件
  const AuthAuthenticatedEvent({
    required this.revision,
    required this.portalUrl,
  });

  /// 单调递增事件版本号
  final int revision;

  /// 完成登录的认证门户地址
  final String portalUrl;
}

/// 跨页登录成功事件通知控制器
class AuthAuthenticatedEventNotifier extends Notifier<AuthAuthenticatedEvent?> {
  @override
  AuthAuthenticatedEvent? build() {
    return null;
  }

  /// 广播某认证门户刚刚登录成功
  void emit(String portalUrl) {
    final int nextRev = (state?.revision ?? 0) + 1;
    state = AuthAuthenticatedEvent(revision: nextRev, portalUrl: portalUrl);
  }
}

/// 门户会话注销或全部清空事件（供监控等跨页模块自动重置待认证状态）
class AuthSessionClearedEvent {
  /// 构造会话清理事件
  const AuthSessionClearedEvent({
    required this.revision,
    this.portalUrl,
    this.clearAll = false,
  });

  /// 单调递增事件版本号
  final int revision;

  /// 注销的目标认证门户地址（清空全部会话时为 `null`）
  final String? portalUrl;

  /// 是否属于全局清空全部网页登录态操作
  final bool clearAll;
}

/// 跨页会话注销与清空事件通知控制器
class AuthSessionClearedEventNotifier
    extends Notifier<AuthSessionClearedEvent?> {
  @override
  AuthSessionClearedEvent? build() {
    return null;
  }

  /// 广播单个认证门户已注销
  void emitPortalLogout(String portalUrl) {
    final int nextRev = (state?.revision ?? 0) + 1;
    state = AuthSessionClearedEvent(revision: nextRev, portalUrl: portalUrl);
  }

  /// 广播全部认证门户会话已清空
  void emitClearAll() {
    final int nextRev = (state?.revision ?? 0) + 1;
    state = AuthSessionClearedEvent(revision: nextRev, clearAll: true);
  }
}

/// 登录会话状态控制器
class AuthSessionsNotifier extends Notifier<Map<String, AuthSessionState>> {
  /// 全局会话代次号（清空全部会话时递增，用于使在途检测结果失效）
  int _sessionEpoch = 0;

  /// 按分类维护的状态变更序号（检测、登录、注销或目录裁剪时递增，防止旧请求覆盖新态）
  final Map<String, int> _categorySeq = <String, int>{};

  @override
  Map<String, AuthSessionState> build() {
    ref.listen<AsyncValue<CatalogData>>(
      catalogProvider,
      (AsyncValue<CatalogData>? previous, AsyncValue<CatalogData> next) {
        final CatalogData? data = next.value;
        if (data == null) {
          return;
        }

        _syncWithCatalog(data);
      },
    );
    return const <String, AuthSessionState>{};
  }

  /// 递增并返回指定分类的状态序号
  int _bumpCategorySeq(String categoryId) {
    final int next = (_categorySeq[categoryId] ?? 0) + 1;
    _categorySeq[categoryId] = next;
    return next;
  }

  /// 按最新服务目录裁剪已删除、已解绑门户或门户源发生变更的分类会话缓存
  void _syncWithCatalog(CatalogData catalog) {
    final Map<String, String> activePortals = <String, String>{};
    for (final ServerCategory category in catalog.categories) {
      final String? portalUrl = category.authPortalUrl;
      if (portalUrl != null && portalUrl.isNotEmpty) {
        activePortals[category.id] = portalUrl;
      }
    }

    // 使被删除或门户源已变更的分类在途检测立即失效
    final Set<String> knownIds = <String>{...state.keys, ..._categorySeq.keys};
    for (final String categoryId in knownIds) {
      final String? currentPortal = activePortals[categoryId];
      final AuthSessionState? cached = state[categoryId];
      if (currentPortal == null ||
          (cached != null &&
              !UrlUtils.isSameOrigin(cached.portalUrl, currentPortal))) {
        _bumpCategorySeq(categoryId);
      }
    }

    if (state.isEmpty) {
      return;
    }

    final Map<String, AuthSessionState> next = <String, AuthSessionState>{};
    bool changed = false;
    for (final MapEntry<String, AuthSessionState> entry in state.entries) {
      final String? currentPortal = activePortals[entry.key];
      if (currentPortal == null ||
          !UrlUtils.isSameOrigin(entry.value.portalUrl, currentPortal)) {
        changed = true;
        continue;
      }

      next[entry.key] = entry.value;
    }

    if (changed) {
      state = next;
    }
  }

  /// 检测单个分类绑定的登录会话状态；若刚由未登录变为已登录，自动联动刷新跨页状态
  Future<void> checkCategory(ServerCategory category) async {
    final String? portalUrl = category.authPortalUrl;
    if (portalUrl == null || portalUrl.isEmpty) {
      return;
    }

    final int epoch = _sessionEpoch;
    final int seq = _bumpCategorySeq(category.id);
    final AuthSessionStatus? previousStatus = state[category.id]?.status;

    state = <String, AuthSessionState>{
      ...state,
      category.id: AuthSessionState(
        categoryId: category.id,
        portalUrl: portalUrl,
        status: AuthSessionStatus.checking,
        checkedAt: DateTime.now(),
      ),
    };

    final AuthSessionState result = await ref
        .read(authRepositoryProvider)
        .checkSession(categoryId: category.id, portalUrl: portalUrl);

    // 若等待网络返回期间发生了清空会话、注销、目录变更或新检测，则丢弃过期结果
    if (!ref.mounted ||
        epoch != _sessionEpoch ||
        _categorySeq[category.id] != seq) {
      return;
    }

    // 目录已就绪时再次核对分类与门户归属，避免把已删除分类重新写回缓存
    final CatalogData? latestCatalog = ref.read(catalogProvider).value;
    if (latestCatalog != null) {
      final ServerCategory? matched = latestCatalog.categories
          .where((ServerCategory c) => c.id == category.id)
          .firstOrNull;
      if (matched == null ||
          !UrlUtils.isSameOrigin(matched.authPortalUrl, portalUrl)) {
        return;
      }
    }

    state = <String, AuthSessionState>{...state, category.id: result};

    if (result.status == AuthSessionStatus.authenticated &&
        previousStatus != AuthSessionStatus.authenticated) {
      _propagateAuthenticatedPortal(portalUrl, sourceCategoryId: category.id);
    }
  }

  /// 原生登录成功后立即标记同源分类为已登录并联动刷新监控、工作台与服务探测态
  Future<void> markPortalAuthenticated({
    required ServerCategory primaryCategory,
    required String portalUrl,
    String username = '',
  }) async {
    final DateTime now = DateTime.now();
    final CatalogData? catalog = ref.read(catalogProvider).value;
    final Map<String, AuthSessionState> next =
        Map<String, AuthSessionState>.from(state);

    _bumpCategorySeq(primaryCategory.id);
    next[primaryCategory.id] = AuthSessionState(
      categoryId: primaryCategory.id,
      portalUrl: portalUrl,
      status: AuthSessionStatus.authenticated,
      checkedAt: now,
      username: username,
      authenticationLevel: 1,
    );

    if (catalog != null) {
      for (final ServerCategory cat in catalog.categories) {
        if (UrlUtils.isSameOrigin(cat.authPortalUrl, portalUrl)) {
          _bumpCategorySeq(cat.id);
          next[cat.id] = AuthSessionState(
            categoryId: cat.id,
            portalUrl: cat.authPortalUrl!,
            status: AuthSessionStatus.authenticated,
            checkedAt: now,
            username: username,
            authenticationLevel: 1,
          );
        }
      }
    }

    state = next;
    _propagateAuthenticatedPortal(portalUrl, sourceCategoryId: primaryCategory.id);
  }

  /// 将某认证门户已登录事件联动同步到同源分类、Beszel 监控、服务探测徽章与工作台标签
  void _propagateAuthenticatedPortal(
    String portalUrl, {
    required String sourceCategoryId,
  }) {
    // 1. 广播登录成功事件，通知工作台与监控等跨页模块按需刷新
    ref.read(authAuthenticatedEventProvider.notifier).emit(portalUrl);

    // 2. 合并更新共享同一认证门户的其他分类，并重测该门户下先前标记为“需登录”的服务
    final CatalogData? catalog = ref.read(catalogProvider).value;
    if (catalog == null) {
      return;
    }

    final Map<String, ProbeResult> probeMap = ref.read(probeResultsProvider);
    final List<ServiceItem> servicesToReprobe = <ServiceItem>[];
    final Map<String, AuthSessionState> nextSessions =
        Map<String, AuthSessionState>.from(state);
    bool sessionsChanged = false;
    final DateTime now = DateTime.now();

    for (final ServerCategory cat in catalog.categories) {
      if (!UrlUtils.isSameOrigin(cat.authPortalUrl, portalUrl)) {
        continue;
      }

      if (cat.id != sourceCategoryId &&
          nextSessions[cat.id]?.status != AuthSessionStatus.authenticated) {
        _bumpCategorySeq(cat.id);
        nextSessions[cat.id] = AuthSessionState(
          categoryId: cat.id,
          portalUrl: cat.authPortalUrl!,
          status: AuthSessionStatus.authenticated,
          checkedAt: now,
          authenticationLevel: 1,
        );
        sessionsChanged = true;
      }

      for (final ServiceItem svc in catalog.servicesInCategory(cat.id)) {
        final ProbeResult? prev = probeMap[svc.id];
        if (prev != null && prev.healthStatus == ProbeHealthStatus.authRequired) {
          servicesToReprobe.add(svc);
        }
      }
    }

    if (sessionsChanged) {
      state = nextSessions;
    }

    if (servicesToReprobe.isNotEmpty) {
      unawaited(
        ref.read(probeResultsProvider.notifier).probeMany(servicesToReprobe),
      );
    }
  }

  /// 并发检测所有绑定了认证门户的分类会话状态
  Future<void> checkAll(List<ServerCategory> categories) async {
    final List<ServerCategory> targets = categories
        .where(
          (ServerCategory c) =>
              c.authPortalUrl != null && c.authPortalUrl!.isNotEmpty,
        )
        .toList();
    await Future.wait<void>(targets.map(checkCategory));
  }

  /// 注销单个分类的登录会话并同步将同源门户分类更新为未登录
  Future<void> logoutCategory(ServerCategory category) async {
    final String? portalUrl = category.authPortalUrl;
    if (portalUrl == null || portalUrl.isEmpty) {
      return;
    }

    // 递增序号并调用认证仓库清理门户会话
    final int seq = _bumpCategorySeq(category.id);
    await ref.read(authRepositoryProvider).logoutPortal(portalUrl);
    if (!ref.mounted || _categorySeq[category.id] != seq) {
      return;
    }

    // 同步将目标分类及共享同一认证门户源的分类标记为未登录
    final DateTime now = DateTime.now();
    final Map<String, AuthSessionState> next =
        Map<String, AuthSessionState>.from(state);
    next[category.id] = AuthSessionState(
      categoryId: category.id,
      portalUrl: portalUrl,
      status: AuthSessionStatus.unauthenticated,
      checkedAt: now,
    );

    final CatalogData? catalog = ref.read(catalogProvider).value;
    if (catalog != null) {
      for (final ServerCategory cat in catalog.categories) {
        if (cat.id == category.id ||
            !UrlUtils.isSameOrigin(cat.authPortalUrl, portalUrl)) {
          continue;
        }

        _bumpCategorySeq(cat.id);
        next[cat.id] = AuthSessionState(
          categoryId: cat.id,
          portalUrl: cat.authPortalUrl!,
          status: AuthSessionStatus.unauthenticated,
          checkedAt: now,
        );
      }
    }

    state = next;
    ref
        .read(authSessionClearedEventProvider.notifier)
        .emitPortalLogout(portalUrl);
  }

  /// 清空全部 WebView 会话 Cookie 并将各分类状态重置为未登录
  Future<void> clearAllSessions(List<ServerCategory> categories) async {
    final int epoch = ++_sessionEpoch;
    await ref.read(authRepositoryProvider).clearAllCookies();
    if (!ref.mounted || epoch != _sessionEpoch) {
      return;
    }

    final Map<String, AuthSessionState> next = <String, AuthSessionState>{};
    for (final ServerCategory category in categories) {
      if (category.authPortalUrl != null &&
          category.authPortalUrl!.isNotEmpty) {
        _bumpCategorySeq(category.id);
        next[category.id] = AuthSessionState(
          categoryId: category.id,
          portalUrl: category.authPortalUrl!,
          status: AuthSessionStatus.unauthenticated,
          checkedAt: DateTime.now(),
        );
      }
    }
    state = next;
    ref.read(authSessionClearedEventProvider.notifier).emitClearAll();
  }
}

/// 分类登录会话状态映射 Provider（`categoryId -> AuthSessionState`）
final NotifierProvider<AuthSessionsNotifier, Map<String, AuthSessionState>>
authSessionsProvider =
    NotifierProvider<AuthSessionsNotifier, Map<String, AuthSessionState>>(
      AuthSessionsNotifier.new,
    );

/// 跨页登录成功事件 Provider
final NotifierProvider<
  AuthAuthenticatedEventNotifier,
  AuthAuthenticatedEvent?
>
authAuthenticatedEventProvider =
    NotifierProvider<AuthAuthenticatedEventNotifier, AuthAuthenticatedEvent?>(
      AuthAuthenticatedEventNotifier.new,
    );

/// 跨页会话注销或清空事件 Provider
final NotifierProvider<
  AuthSessionClearedEventNotifier,
  AuthSessionClearedEvent?
>
authSessionClearedEventProvider =
    NotifierProvider<AuthSessionClearedEventNotifier, AuthSessionClearedEvent?>(
      AuthSessionClearedEventNotifier.new,
    );
