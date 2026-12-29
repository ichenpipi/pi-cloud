import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/di_providers.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/utils/url_utils.dart';
import '../../data/models/app_settings.dart';
import '../../data/models/beszel_system.dart';
import '../../data/models/server_category.dart';
import '../../data/models/ssh_host.dart';
import '../../data/network/beszel_realtime_client.dart';
import '../../data/repositories/beszel_repository.dart';
import '../auth/auth_sessions_controller.dart';
import '../settings/settings_controller.dart';

/// 单个页面注册的实时流订阅作用域描述
class _RealtimeSubscriptionScope {
  /// 构造实时订阅作用域
  const _RealtimeSubscriptionScope({
    required this.subscribeSystemsWildcard,
    required this.realtimeSystemIds,
  });

  /// 是否订阅 `systems/*` 集合状态变更
  final bool subscribeSystemsWildcard;

  /// 需要订阅 `rt_metrics` 秒级流的服务器 ID 集合
  final Set<String> realtimeSystemIds;
}

/// Beszel 监控页面状态模型
class BeszelMonitorState {
  /// 构造监控状态
  const BeszelMonitorState({
    this.isLoading = false,
    this.status,
    this.systems = const <BeszelSystem>[],
    this.message = '',
    this.lastUpdatedAt,
    this.autoRefreshSeconds = AppSettings.monitorRealtimeSeconds,
    this.hostBindings = const <String, String>{},
    this.isRealtimeConnected = false,
    this.livePointsBySystem = const <String, List<BeszelStatPoint>>{},
    this.liveContainersBySystem = const <String, List<BeszelContainerMetric>>{},
  });

  /// 是否正在拉取最新指标
  final bool isLoading;

  /// 最近一次拉取结果状态
  final BeszelFetchStatus? status;

  /// 已获取到的服务器列表
  final List<BeszelSystem> systems;

  /// 错误或认证引导信息
  final String message;

  /// 最近成功刷新或收到实时推送的时间
  final DateTime? lastUpdatedAt;

  /// 页内自动刷新策略（`0` 表示关闭，`1` 表示 1 秒实时流，`10` / `30` / `60` 表示 HTTP 轮询秒数）
  final int autoRefreshSeconds;

  /// 手动绑定的监控服务器到 SSH 主机映射表（`beszelSystemId -> sshHostId`）
  final Map<String, String> hostBindings;

  /// 当前 `/api/realtime` SSE 实时流是否已建立并完成订阅
  final bool isRealtimeConnected;

  /// 按服务器 ID 缓存的最近 60 个秒级实时采样点滑窗
  final Map<String, List<BeszelStatPoint>> livePointsBySystem;

  /// 按服务器 ID 缓存的最新实时容器资源指标列表
  final Map<String, List<BeszelContainerMetric>> liveContainersBySystem;

  /// 返回修改指定字段后的副本
  BeszelMonitorState copyWith({
    bool? isLoading,
    BeszelFetchStatus? status,
    List<BeszelSystem>? systems,
    String? message,
    DateTime? lastUpdatedAt,
    int? autoRefreshSeconds,
    Map<String, String>? hostBindings,
    bool? isRealtimeConnected,
    Map<String, List<BeszelStatPoint>>? livePointsBySystem,
    Map<String, List<BeszelContainerMetric>>? liveContainersBySystem,
  }) {
    return BeszelMonitorState(
      isLoading: isLoading ?? this.isLoading,
      status: status ?? this.status,
      systems: systems ?? this.systems,
      message: message ?? this.message,
      lastUpdatedAt: lastUpdatedAt ?? this.lastUpdatedAt,
      autoRefreshSeconds: autoRefreshSeconds ?? this.autoRefreshSeconds,
      hostBindings: hostBindings ?? this.hostBindings,
      isRealtimeConnected: isRealtimeConnected ?? this.isRealtimeConnected,
      livePointsBySystem: livePointsBySystem ?? this.livePointsBySystem,
      liveContainersBySystem:
          liveContainersBySystem ?? this.liveContainersBySystem,
    );
  }
}

/// Beszel 监控服务器与 SSH 主机/服务分类的通用匹配工具
final class MonitorNodeMatcher {
  /// 禁止实例化
  MonitorNodeMatcher._();

  /// 词元分隔符匹配模式
  static final RegExp _tokenSeparator = RegExp(r'[\s_\-\./:]+');

  /// 将服务器名称或标识拆分为小写词元集合，用于通用徽章匹配
  static Set<String> _extractTokens(String input) {
    final Set<String> tokens = <String>{};
    for (final String part in input.trim().toLowerCase().split(
      _tokenSeparator,
    )) {
      if (part.isNotEmpty) {
        tokens.add(part);
      }
    }

    return tokens;
  }

  /// 为指定 Beszel 监控服务器查找最匹配的 SSH 主机（优先手工绑定，其次地址、名称与徽章词元匹配）
  static SshHost? matchSshHost({
    required BeszelSystem system,
    required List<SshHost> hosts,
    Map<String, String> manualBindings = const <String, String>{},
  }) {
    final String? boundId = manualBindings[system.id];
    if (boundId != null && boundId.isNotEmpty) {
      for (final SshHost host in hosts) {
        if (host.id == boundId) {
          return host;
        }
      }
    }

    final String sysHost = system.host.trim().toLowerCase();
    final String sysName = system.name.trim().toLowerCase();

    // 第一优先级：IP 或域名精确一致
    for (final SshHost host in hosts) {
      if (sysHost.isNotEmpty && host.host.trim().toLowerCase() == sysHost) {
        return host;
      }
    }

    // 第二优先级：备注或名称直接包含服务器名
    for (final SshHost host in hosts) {
      final String combined = '${host.name} ${host.note}'.toLowerCase();
      if (sysName.isNotEmpty && combined.contains(sysName)) {
        return host;
      }
    }

    // 第三优先级：按徽章词元与服务器名词元精确匹配（如 `prod-01` ↔ `PROD`）
    final Set<String> nameTokens = _extractTokens(sysName);
    if (nameTokens.isNotEmpty) {
      for (final SshHost host in hosts) {
        final String badgeKey = host.badge.trim().toLowerCase();
        if (badgeKey.length >= 2 && nameTokens.contains(badgeKey)) {
          return host;
        }
      }
    }

    return null;
  }

  /// 为指定 Beszel 监控服务器查找归属的服务器分类（用于展示同服务器 Web 服务）
  static ServerCategory? matchCategory({
    required BeszelSystem system,
    required List<ServerCategory> categories,
    SshHost? matchedHost,
  }) {
    if (matchedHost != null) {
      final String targetBadge = matchedHost.badge.trim().toLowerCase();
      for (final ServerCategory cat in categories) {
        if (cat.badge.trim().toLowerCase() == targetBadge) {
          return cat;
        }
      }
    }

    final String sysName = system.name.trim().toLowerCase();
    if (sysName.isEmpty) {
      return null;
    }

    // 优先匹配名称存在包含关系的分类
    for (final ServerCategory cat in categories) {
      final String catName = cat.name.trim().toLowerCase();
      if (catName.isNotEmpty &&
          (sysName.contains(catName) || catName.contains(sysName))) {
        return cat;
      }
    }

    // 其次按分类徽章与服务器名词元精确匹配
    final Set<String> nameTokens = _extractTokens(sysName);
    for (final ServerCategory cat in categories) {
      final String badgeKey = cat.badge.trim().toLowerCase();
      if (badgeKey.length >= 2 && nameTokens.contains(badgeKey)) {
        return cat;
      }
    }

    return null;
  }
}

/// Beszel 服务器监控状态控制器
class BeszelMonitorNotifier extends Notifier<BeszelMonitorState> {
  /// 监控列表页同时订阅秒级 `rt_metrics` 的最大服务器数量上限
  static const int maxListRealtimeSystems = 10;

  /// 全部页面作用域退出后的断流防抖时长，避免列表与详情切换期间反复重建 TLS/SSE
  static const Duration _disconnectDebounce = Duration(milliseconds: 150);

  /// 初始磁盘绑定加载任务句柄（用于写前同步，避免读盘未完成时写盘丢弃既有绑定）
  Future<void>? _loadBindingsFuture;

  /// 监控模块共享的单条 SSE 实时流客户端（仅在存在活跃视图作用域时按需创建）
  BeszelRealtimeClient? _realtimeClient;

  /// 当前已注册的页面实时订阅作用域映射（`scopeId -> scope`）
  final Map<String, _RealtimeSubscriptionScope> _realtimeScopes =
      <String, _RealtimeSubscriptionScope>{};

  /// 无活跃作用域时延迟关闭 SSE 连接的防抖定时器
  Timer? _disconnectDebounceTimer;

  /// 记录每台服务器最近收到 `rt_metrics` 实时帧的时间，用于避免 60 秒落库事件冲掉瞬时方向网速
  final Map<String, DateTime> _lastRealtimeFrameAt = <String, DateTime>{};

  /// 上一次已绑定的 Beszel Hub 地址（用于检测配置切换并重置连接）
  String _activeHubUrl = '';

  @override
  BeszelMonitorState build() {
    _loadBindingsFuture = _loadBindings();
    final AppSettings? initialSettings = ref.read(settingsProvider).value;
    _activeHubUrl = initialSettings?.beszelHubUrl.trim() ?? '';
    final int initialAutoRefresh =
        initialSettings?.monitorAutoRefreshSeconds ??
        AppSettings.monitorRealtimeSeconds;

    ref.onDispose(_disposeRealtimeResources);

    ref.listen<AsyncValue<AppSettings>>(settingsProvider, (
      AsyncValue<AppSettings>? prev,
      AsyncValue<AppSettings> next,
    ) {
      final AppSettings? nextSettings = next.value;
      if (nextSettings == null) {
        return;
      }

      final int saved = nextSettings.monitorAutoRefreshSeconds;
      if (saved != state.autoRefreshSeconds) {
        state = state.copyWith(autoRefreshSeconds: saved);
      }

      final String nextHubUrl = nextSettings.beszelHubUrl.trim();
      if (nextHubUrl != _activeHubUrl) {
        _activeHubUrl = nextHubUrl;
        _resetRealtimeForHubChange();
      }
    });
    ref.listen<AuthAuthenticatedEvent?>(authAuthenticatedEventProvider, (
      AuthAuthenticatedEvent? prev,
      AuthAuthenticatedEvent? next,
    ) {
      if (next == null || next.revision == prev?.revision) {
        return;
      }

      final AppSettings settings =
          ref.read(settingsProvider).value ?? const AppSettings();
      if (UrlUtils.isSameOrigin(next.portalUrl, settings.beszelAuthPortalUrl)) {
        ref.read(beszelRepositoryProvider).invalidateTokenCache();
        unawaited(refresh());
      }
    });
    ref.listen<AuthSessionClearedEvent?>(authSessionClearedEventProvider, (
      AuthSessionClearedEvent? prev,
      AuthSessionClearedEvent? next,
    ) {
      if (next == null || next.revision == prev?.revision) {
        return;
      }

      if (next.clearAll) {
        resetOnSessionCleared();
        return;
      }

      final AppSettings settings =
          ref.read(settingsProvider).value ?? const AppSettings();
      if (UrlUtils.isSameOrigin(next.portalUrl, settings.beszelAuthPortalUrl)) {
        resetOnSessionCleared();
      }
    });
    return BeszelMonitorState(autoRefreshSeconds: initialAutoRefresh);
  }

  /// 注册或更新指定页面的实时流订阅作用域
  void setRealtimeScope({
    required String scopeId,
    required bool subscribeSystemsWildcard,
    required Set<String> realtimeSystemIds,
  }) {
    if (!ref.mounted) {
      return;
    }

    if (!subscribeSystemsWildcard && realtimeSystemIds.isEmpty) {
      removeRealtimeScope(scopeId);
      return;
    }

    _realtimeScopes[scopeId] = _RealtimeSubscriptionScope(
      subscribeSystemsWildcard: subscribeSystemsWildcard,
      realtimeSystemIds: Set<String>.unmodifiable(realtimeSystemIds),
    );
    _syncRealtimeTopics();
  }

  /// 移除指定页面的实时流订阅作用域，无任何活跃作用域时自动防抖断开 SSE 连接
  void removeRealtimeScope(String scopeId) {
    if (_realtimeScopes.remove(scopeId) == null) {
      return;
    }

    _syncRealtimeTopics();
  }

  /// 在存在活跃订阅作用域时强制重建实时流连接
  void reconnectRealtime() {
    if (!ref.mounted || _realtimeScopes.isEmpty) {
      return;
    }

    final Set<String> topics = _collectMergedTopics();
    if (topics.isEmpty) {
      return;
    }

    final BeszelRealtimeClient client = _ensureRealtimeClient();
    client.updateTopics(topics);
    client.reconnect();
  }

  /// 合并全部活跃作用域的目标主题集合
  Set<String> _collectMergedTopics() {
    final Set<String> topics = <String>{};
    for (final _RealtimeSubscriptionScope scope in _realtimeScopes.values) {
      if (scope.subscribeSystemsWildcard) {
        topics.add(BeszelRealtimeClient.systemsWildcardTopic);
      }

      for (final String systemId in scope.realtimeSystemIds) {
        if (systemId.isNotEmpty) {
          topics.add(BeszelRealtimeClient.buildRealtimeMetricsTopic(systemId));
        }
      }
    }

    return topics;
  }

  /// 根据当前活跃作用域同步 SSE 客户端连接与订阅集
  void _syncRealtimeTopics() {
    final String hubUrl =
        (ref.read(settingsProvider).value?.beszelHubUrl ?? _activeHubUrl)
            .trim();
    final Set<String> topics = hubUrl.isEmpty
        ? const <String>{}
        : _collectMergedTopics();

    if (topics.isEmpty) {
      if (_realtimeClient == null) {
        return;
      }

      // 延迟 150ms 复核，避免列表页推入详情页瞬间误断连接
      _disconnectDebounceTimer?.cancel();
      _disconnectDebounceTimer = Timer(_disconnectDebounce, () {
        _disconnectDebounceTimer = null;
        if (!ref.mounted) {
          return;
        }

        if (_collectMergedTopics().isEmpty) {
          _realtimeClient?.updateTopics(const <String>{});
        }
      });
      return;
    }

    _disconnectDebounceTimer?.cancel();
    _disconnectDebounceTimer = null;
    _ensureRealtimeClient().updateTopics(topics);
  }

  /// 懒加载创建监控模块共享的 SSE 客户端实例
  BeszelRealtimeClient _ensureRealtimeClient() {
    final BeszelRealtimeClient? existing = _realtimeClient;
    if (existing != null) {
      return existing;
    }

    final BeszelRealtimeClient created = ref
        .read(beszelRepositoryProvider)
        .createRealtimeClient(
          hubUrlProvider: () {
            if (!ref.mounted) {
              return '';
            }

            return (ref.read(settingsProvider).value?.beszelHubUrl ??
                    _activeHubUrl)
                .trim();
          },
          onEvent: _handleRealtimeEvent,
          onConnectionChanged: (bool connected) {
            if (!ref.mounted || state.isRealtimeConnected == connected) {
              return;
            }

            state = state.copyWith(isRealtimeConnected: connected);
          },
          onAuthRequired: () {
            if (!ref.mounted) {
              return;
            }

            ref.read(beszelRepositoryProvider).invalidateTokenCache();
            state = state.copyWith(
              isLoading: false,
              isRealtimeConnected: false,
              status: BeszelFetchStatus.authRequired,
              message: AppL10n.current.monitorSessionExpiredRefresh,
            );
          },
          onSubscriptionRejected: () {
            if (!ref.mounted || state.isLoading) {
              return;
            }

            unawaited(refresh());
          },
        );
    _realtimeClient = created;
    return created;
  }

  /// 分派处理来自 `/api/realtime` SSE 的 `rt_metrics` 与 `systems/*` 事件
  void _handleRealtimeEvent(BeszelSseEvent event) {
    if (!ref.mounted) {
      return;
    }

    // 处理单台服务器的 1 秒级 rt_metrics 推送
    final String? rtSystemId =
        BeszelRealtimeClient.extractRealtimeMetricsSystemId(event.event);
    if (rtSystemId != null) {
      _applyRealtimeMetricsPayload(rtSystemId, event.data);
      return;
    }

    // 处理 systems/* 集合增删改推送
    if (event.event == BeszelRealtimeClient.systemsWildcardTopic ||
        event.event.startsWith('systems/')) {
      _applySystemRecordEvent(event.data);
    }
  }

  /// 解析并应用单台服务器的 `rt_metrics` 实时帧，更新快照与 60 点滑窗缓存
  void _applyRealtimeMetricsPayload(String systemId, String rawJson) {
    final BeszelRealtimeFrame frame;
    try {
      final Object? decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        return;
      }

      frame = BeszelRealtimeFrame.fromJson(decoded);
    } catch (_) {
      return;
    }

    // 记录最新实时帧到达时间并原地更新对应服务器快照
    _lastRealtimeFrameAt[systemId] = frame.point.timestamp;
    final List<BeszelSystem> nextSystems = <BeszelSystem>[
      for (final BeszelSystem item in state.systems)
        if (item.id == systemId) frame.applyToSystem(item) else item,
    ];

    // 追加到该服务器的 60 点秒级滑窗缓存
    final List<BeszelStatPoint> existingPoints =
        state.livePointsBySystem[systemId] ?? const <BeszelStatPoint>[];
    final List<BeszelStatPoint> updatedPoints =
        BeszelRealtimeFrame.appendSlidingPoint(existingPoints, frame.point);
    final Map<String, List<BeszelStatPoint>> nextLivePoints =
        Map<String, List<BeszelStatPoint>>.from(state.livePointsBySystem)
          ..[systemId] = updatedPoints;

    // 同步更新该服务器的实时容器占用列表
    Map<String, List<BeszelContainerMetric>> nextLiveContainers =
        state.liveContainersBySystem;
    if (frame.point.containers.isNotEmpty ||
        !state.liveContainersBySystem.containsKey(systemId)) {
      nextLiveContainers = Map<String, List<BeszelContainerMetric>>.from(
        state.liveContainersBySystem,
      )..[systemId] = frame.point.containers;
    }

    state = state.copyWith(
      status: BeszelFetchStatus.success,
      systems: nextSystems,
      lastUpdatedAt: frame.point.timestamp,
      message: '',
      livePointsBySystem: nextLivePoints,
      liveContainersBySystem: nextLiveContainers,
    );
  }

  /// 解析并应用 `systems/*` 集合记录推送事件
  void _applySystemRecordEvent(String rawJson) {
    final BeszelSystemRealtimeEvent? parsed =
        BeszelRepository.parseSystemRecordEventJson(rawJson);
    if (parsed == null) {
      return;
    }

    final BeszelSystem incoming = parsed.system;
    if (parsed.action == 'delete') {
      final List<BeszelSystem> remaining = state.systems
          .where((BeszelSystem item) => item.id != incoming.id)
          .toList();
      final Map<String, List<BeszelStatPoint>> nextPoints =
          Map<String, List<BeszelStatPoint>>.from(state.livePointsBySystem)
            ..remove(incoming.id);
      final Map<String, List<BeszelContainerMetric>> nextContainers =
          Map<String, List<BeszelContainerMetric>>.from(
            state.liveContainersBySystem,
          )..remove(incoming.id);
      _lastRealtimeFrameAt.remove(incoming.id);
      state = state.copyWith(
        systems: remaining,
        lastUpdatedAt: DateTime.now(),
        livePointsBySystem: nextPoints,
        liveContainersBySystem: nextContainers,
      );
      return;
    }

    // 合并新增或更新记录；若近 3 秒内刚收到实时帧则保留实时方向速率避免卡片闪烁
    final DateTime now = DateTime.now();
    bool replaced = false;
    final List<BeszelSystem> nextSystems = <BeszelSystem>[];
    for (final BeszelSystem item in state.systems) {
      if (item.id == incoming.id) {
        replaced = true;
        final DateTime? lastRt = _lastRealtimeFrameAt[incoming.id];
        final bool keepDirectional =
            incoming.isUp &&
            item.hasDirectionalBandwidth &&
            lastRt != null &&
            now.difference(lastRt) <= const Duration(seconds: 3);
        if (keepDirectional) {
          nextSystems.add(
            incoming.copyWith(
              cpuPercent: item.cpuPercent,
              memoryPercent: item.memoryPercent,
              diskPercent: item.diskPercent,
              bandwidthMbps: item.bandwidthMbps,
              sentBytesPerSec: item.sentBytesPerSec,
              recvBytesPerSec: item.recvBytesPerSec,
              hasDirectionalBandwidth: true,
              cores: incoming.cores > 0 ? incoming.cores : item.cores,
            ),
          );
        } else {
          nextSystems.add(
            incoming.copyWith(
              cores: incoming.cores > 0 ? incoming.cores : item.cores,
            ),
          );
        }
      } else {
        nextSystems.add(item);
      }
    }

    if (!replaced) {
      nextSystems.add(incoming);
      nextSystems.sort(
        (BeszelSystem a, BeszelSystem b) =>
            a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
    }

    state = state.copyWith(
      status: BeszelFetchStatus.success,
      systems: nextSystems,
      lastUpdatedAt: now,
      message: '',
    );
  }

  /// 在 Beszel Hub 地址变更时断开旧实时连接并清空滑窗缓存
  void _resetRealtimeForHubChange() {
    ref.read(beszelRepositoryProvider).invalidateTokenCache();
    _disconnectDebounceTimer?.cancel();
    _disconnectDebounceTimer = null;
    _realtimeClient?.dispose();
    _realtimeClient = null;
    _lastRealtimeFrameAt.clear();
    if (ref.mounted) {
      state = state.copyWith(
        isRealtimeConnected: false,
        livePointsBySystem: const <String, List<BeszelStatPoint>>{},
        liveContainersBySystem: const <String, List<BeszelContainerMetric>>{},
      );
    }
    _syncRealtimeTopics();
  }

  /// 释放实时流客户端与防抖定时器资源
  void _disposeRealtimeResources() {
    _disconnectDebounceTimer?.cancel();
    _disconnectDebounceTimer = null;
    _realtimeScopes.clear();
    _lastRealtimeFrameAt.clear();
    _realtimeClient?.dispose();
    _realtimeClient = null;
  }

  /// 加载本地已保存的监控服务器与 SSH 主机绑定映射
  Future<void> _loadBindings() async {
    final Map<String, String> parsed = await BeszelRepository.loadHostBindings(
      ref.read(appStorageProvider),
    );
    if (!ref.mounted || parsed.isEmpty) {
      return;
    }

    // 合并磁盘映射与当前内存绑定，保留读盘期间已保存的新手工绑定
    final Map<String, String> merged = <String, String>{
      ...parsed,
      ...state.hostBindings,
    };
    state = state.copyWith(hostBindings: merged);
  }

  /// 手动绑定某个 Beszel 服务器对应的 SSH 主机并持久化
  Future<void> bindSshHost({
    required String systemId,
    required String sshHostId,
  }) async {
    // 等待初始磁盘绑定加载完毕再合并写入，防止丢失其他服务器已保存的绑定
    final Future<void>? pendingLoad = _loadBindingsFuture;
    if (pendingLoad != null) {
      await pendingLoad;
      if (!ref.mounted) {
        return;
      }
    }

    final Map<String, String> next = Map<String, String>.from(
      state.hostBindings,
    );
    next[systemId] = sshHostId;
    state = state.copyWith(hostBindings: next);
    await BeszelRepository.saveHostBindings(ref.read(appStorageProvider), next);
  }

  /// 解除指向已删除 SSH 主机的全部监控绑定关系并落盘
  Future<void> unbindSshHost(String sshHostId) async {
    final Future<void>? pendingLoad = _loadBindingsFuture;
    if (pendingLoad != null) {
      await pendingLoad;
      if (!ref.mounted) {
        return;
      }
    }

    final Map<String, String> next = <String, String>{
      for (final MapEntry<String, String> entry in state.hostBindings.entries)
        if (entry.value != sshHostId) entry.key: entry.value,
    };
    if (next.length == state.hostBindings.length) {
      return;
    }

    state = state.copyWith(hostBindings: next);
    await BeszelRepository.saveHostBindings(ref.read(appStorageProvider), next);
  }

  /// 设置监控页内自动轮询刷新间隔（秒，`0` 表示关闭）并持久化到全局设置
  Future<void> setAutoRefreshSeconds(int seconds) async {
    final int normalized = AppSettings.normalizeMonitorAutoRefreshSeconds(
      seconds,
    );
    state = state.copyWith(autoRefreshSeconds: normalized);

    final AppSettings current = await ref.read(settingsProvider.future);
    if (!ref.mounted || current.monitorAutoRefreshSeconds == normalized) {
      return;
    }

    await ref
        .read(settingsProvider.notifier)
        .updateSettings(
          current.copyWith(monitorAutoRefreshSeconds: normalized),
        );
  }

  /// 从配置的 Beszel Hub 拉取最新服务器监控指标
  Future<void> refresh() async {
    final AppSettings settings = await ref.read(settingsProvider.future);
    if (!ref.mounted) {
      return;
    }

    if (settings.beszelHubUrl.trim().isEmpty) {
      state = state.copyWith(
        isLoading: false,
        status: BeszelFetchStatus.unconfigured,
        systems: const <BeszelSystem>[],
        message: AppL10n.current.monitorUnconfiguredMsg,
      );
      return;
    }

    state = state.copyWith(isLoading: true, message: '');
    final BeszelFetchResult result = await ref
        .read(beszelRepositoryProvider)
        .fetchSystems(settings.beszelHubUrl);
    if (!ref.mounted) {
      return;
    }

    if (result.status == BeszelFetchStatus.success) {
      // 保留近 3 秒内刚由实时流更新的方向速率，防止手动刷新造成卡片短暂回退
      final DateTime now = DateTime.now();
      final Map<String, BeszelSystem> existingById = <String, BeszelSystem>{
        for (final BeszelSystem item in state.systems) item.id: item,
      };
      final List<BeszelSystem> mergedSystems = <BeszelSystem>[
        for (final BeszelSystem incoming in result.systems)
          _mergeFetchedWithRecentRealtime(
            incoming: incoming,
            existing: existingById[incoming.id],
            now: now,
          ),
      ];

      state = state.copyWith(
        isLoading: false,
        status: result.status,
        systems: mergedSystems,
        lastUpdatedAt: result.fetchedAt,
        message: '',
      );
    } else {
      state = state.copyWith(
        isLoading: false,
        status: result.status,
        message: result.message,
      );
    }
  }

  /// 合并 HTTP 列表快照与近 3 秒内的实时流瞬时方向速率
  BeszelSystem _mergeFetchedWithRecentRealtime({
    required BeszelSystem incoming,
    required BeszelSystem? existing,
    required DateTime now,
  }) {
    final DateTime? lastRt = _lastRealtimeFrameAt[incoming.id];
    if (existing != null &&
        incoming.isUp &&
        existing.hasDirectionalBandwidth &&
        lastRt != null &&
        now.difference(lastRt) <= const Duration(seconds: 3)) {
      return incoming.copyWith(
        cpuPercent: existing.cpuPercent,
        memoryPercent: existing.memoryPercent,
        diskPercent: existing.diskPercent,
        bandwidthMbps: existing.bandwidthMbps,
        sentBytesPerSec: existing.sentBytesPerSec,
        recvBytesPerSec: existing.recvBytesPerSec,
        hasDirectionalBandwidth: true,
        cores: incoming.cores > 0 ? incoming.cores : existing.cores,
      );
    }

    return incoming;
  }

  /// 清空会话后重置监控页为待认证初始态并关闭实时流
  void resetOnSessionCleared() {
    ref.read(beszelRepositoryProvider).invalidateTokenCache();
    _disconnectDebounceTimer?.cancel();
    _disconnectDebounceTimer = null;
    _realtimeClient?.updateTopics(const <String>{});
    _lastRealtimeFrameAt.clear();
    state = BeszelMonitorState(
      status: BeszelFetchStatus.authRequired,
      message: AppL10n.current.monitorSessionClearedMsg,
      autoRefreshSeconds: state.autoRefreshSeconds,
      hostBindings: state.hostBindings,
    );
  }
}

/// Beszel 监控状态 Provider
final NotifierProvider<BeszelMonitorNotifier, BeszelMonitorState>
beszelMonitorProvider =
    NotifierProvider<BeszelMonitorNotifier, BeszelMonitorState>(
      BeszelMonitorNotifier.new,
    );
