import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/utils/url_utils.dart';
import '../../data/models/app_settings.dart';
import '../../data/models/auth_session_state.dart';
import '../../data/models/beszel_system.dart';
import '../../data/models/server_category.dart';
import '../../data/repositories/beszel_repository.dart';
import '../../data/repositories/catalog_repository.dart';
import '../auth/authelia_login_sheet.dart';
import '../../app/profile_import_helper.dart';
import '../../data/models/ssh_host.dart';
import 'monitor_system_detail_page.dart';
import 'widgets/beszel_config_sheet.dart';
import 'widgets/beszel_system_card.dart';
import 'widgets/monitor_auto_refresh_controller.dart';
import 'widgets/monitor_compact_actions.dart';
import 'widgets/monitor_ssh_launcher.dart';

/// 一级页面：服务器资源监控看板（接入 Beszel Hub）
///
/// 通过复用对应登录会话拉取 Beszel 汇总指标并原生展示各服务器状态与资源使用率。
class MonitorPage extends ConsumerStatefulWidget {
  /// 构造监控页面
  const MonitorPage({super.key});

  @override
  ConsumerState<MonitorPage> createState() => _MonitorPageState();
}

/// 监控页面状态类
class _MonitorPageState extends ConsumerState<MonitorPage>
    with WidgetsBindingObserver {
  /// 列表页注册实时流订阅的作用域标识
  static const String _realtimeScopeId = 'monitor_page_list';

  /// 是否已完成首次进入自动拉取
  bool _initialLoaded = false;

  /// 页内自动轮询定时器管理器
  final MonitorAutoRefreshController _autoRefresh =
      MonitorAutoRefreshController();

  /// 缓存的监控状态控制器句柄，供销毁阶段安全注销实时作用域
  late final BeszelMonitorNotifier _monitorNotifier;

  /// 应用当前是否处于前台可见态
  bool _appResumed = true;

  /// 最近一次已同步给控制器的实时作用域签名，避免重复注册
  String _lastRealtimeScopeSignature = '';

  @override
  void initState() {
    super.initState();
    _monitorNotifier = ref.read(beszelMonitorProvider.notifier);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autoRefresh.dispose();
    _monitorNotifier.removeRealtimeScope(_realtimeScopeId);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final bool resumed = state == AppLifecycleState.resumed;
    if (_appResumed != resumed) {
      _appResumed = resumed;
      final BeszelMonitorState monitor = ref.read(beszelMonitorProvider);
      final AppSettings settings =
          ref.read(settingsProvider).value ?? const AppSettings();
      final bool isTabVisible =
          ref.read(navigationIndexProvider) == AppTabIndex.monitor &&
          !ref.read(workbenchProvider).isVisible;
      final bool isRouteCurrent = ModalRoute.of(context)?.isCurrent ?? true;
      final bool isAppLocked = ref.read(appLockProvider).isLocked;
      _syncAutoRefreshTimer(
        intervalSeconds: monitor.autoRefreshSeconds,
        isTabVisible: isTabVisible,
        isRouteCurrent: isRouteCurrent,
        isAppLocked: isAppLocked,
      );
      _syncRealtimeScope(
        monitor: monitor,
        hubUrl: settings.beszelHubUrl,
        isTabVisible: isTabVisible,
        isRouteCurrent: isRouteCurrent,
        isAppLocked: isAppLocked,
      );
    }
  }

  /// 根据当前可见性、锁屏状态与刷新模式同步列表页 SSE 实时订阅作用域
  void _syncRealtimeScope({
    required BeszelMonitorState monitor,
    required String hubUrl,
    required bool isTabVisible,
    required bool isRouteCurrent,
    required bool isAppLocked,
  }) {
    // 仅在前台、未锁屏、监控页可见且处于实时流模式时激活订阅
    final bool shouldStream =
        _appResumed &&
        !isAppLocked &&
        isTabVisible &&
        isRouteCurrent &&
        monitor.autoRefreshSeconds == AppSettings.monitorRealtimeSeconds &&
        hubUrl.trim().isNotEmpty &&
        monitor.status != BeszelFetchStatus.authRequired &&
        monitor.status != BeszelFetchStatus.unconfigured;

    final List<String> realtimeIds = <String>[];
    if (shouldStream) {
      for (final BeszelSystem item in monitor.systems) {
        if (item.supportsRealtimeMetrics) {
          realtimeIds.add(item.id);
          if (realtimeIds.length >=
              BeszelMonitorNotifier.maxListRealtimeSystems) {
            break;
          }
        }
      }
    }

    final String signature = shouldStream
        ? 'on:${hubUrl.trim()}:${realtimeIds.join(',')}'
        : 'off';
    if (signature == _lastRealtimeScopeSignature) {
      return;
    }

    _lastRealtimeScopeSignature = signature;
    if (shouldStream) {
      _monitorNotifier.setRealtimeScope(
        scopeId: _realtimeScopeId,
        subscribeSystemsWildcard: true,
        realtimeSystemIds: realtimeIds.toSet(),
      );
    } else {
      _monitorNotifier.removeRealtimeScope(_realtimeScopeId);
    }
  }

  /// 根据轮询配置、Tab 可见性、路由栈顶状态、锁屏状态与前后台状态同步自动刷新定时器
  void _syncAutoRefreshTimer({
    required int intervalSeconds,
    required bool isTabVisible,
    required bool isRouteCurrent,
    required bool isAppLocked,
  }) {
    // 实时流模式下由 SSE 推送驱动，停止定时 HTTP 轮询
    final bool isPollingMode =
        intervalSeconds > AppSettings.monitorRealtimeSeconds;
    final int desired =
        (_appResumed &&
            !isAppLocked &&
            isTabVisible &&
            isRouteCurrent &&
            isPollingMode)
        ? intervalSeconds
        : 0;
    _autoRefresh.sync(
      desiredSeconds: desired,
      onTick: () {
        if (!mounted) {
          return;
        }

        final BeszelMonitorState cur = ref.read(beszelMonitorProvider);
        if (!cur.isLoading && cur.status != BeszelFetchStatus.authRequired) {
          ref.read(beszelMonitorProvider.notifier).refresh();
        }
      },
    );
  }

  /// 从监控卡片直接跳转至对应服务器的 SSH 终端、SFTP 或容器服务面板
  Future<void> _launchNodeTool({
    required BeszelSystem system,
    required SshHost? matchedHost,
    required List<SshHost> allHosts,
    required String tool,
  }) {
    final MonitorSshToolKind kind;
    if (tool == 'ssh') {
      kind = MonitorSshToolKind.ssh;
    } else if (tool == 'sftp') {
      kind = MonitorSshToolKind.sftp;
    } else {
      kind = MonitorSshToolKind.remoteOps;
    }

    return MonitorSshLauncher.launchTool(
      context: context,
      ref: ref,
      system: system,
      matchedHost: matchedHost,
      allHosts: allHosts,
      tool: kind,
      pickerTitle: context.l10n.monitorPickSshHost(system.name),
    );
  }

  /// 在当前服务目录中匹配与 Beszel 认证门户同源的服务器分类
  ServerCategory? _findMatchingAuthCategory(
    CatalogData? catalog,
    AppSettings settings,
  ) {
    if (catalog == null) {
      return null;
    }

    for (final ServerCategory cat in catalog.categories) {
      if (UrlUtils.isSameOrigin(cat.authPortalUrl, settings.beszelAuthPortalUrl)) {
        return cat;
      }
    }

    return null;
  }

  /// 弹出登录弹窗，登录成功后自动刷新监控指标
  Future<void> _openAuthLogin(AppSettings settings) async {
    final CatalogData? catalog = ref.read(catalogProvider).value;
    final ServerCategory? matched = _findMatchingAuthCategory(
      catalog,
      settings,
    );
    final String authHost = UrlUtils.extractDisplayHost(
      settings.beszelAuthPortalUrl,
    );

    final ServerCategory target =
        matched ??
        ServerCategory(
          id: 'cat_monitor_auth',
          name: authHost,
          badge: 'AUTH',
          colorValue: 0xFF0F766E,
          order: 0,
          authPortalUrl: settings.beszelAuthPortalUrl,
        );

    await AutheliaLoginSheet.show(
      context,
      category: target,
      portalUrl: settings.beszelAuthPortalUrl,
    );
  }

  /// 弹窗编辑 Beszel 监控源与登录门户地址并在保存后立即刷新指标
  Future<void> _editBeszelConfig(AppSettings current) async {
    final BeszelConfigResult? result = await BeszelConfigSheet.show(
      context,
      initialHubUrl: current.beszelHubUrl,
      initialAuthPortalUrl: current.beszelAuthPortalUrl,
    );
    if (result == null) {
      return;
    }

    await ref
        .read(settingsProvider.notifier)
        .updateSettings(
          current.copyWith(
            beszelHubUrl: result.hubUrl,
            beszelAuthPortalUrl: result.authPortalUrl,
          ),
        );
    ref.read(beszelMonitorProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final BeszelMonitorState monitor = ref.watch(beszelMonitorProvider);
    final AppSettings settings =
        ref.watch(settingsProvider).value ?? const AppSettings();
    final CatalogData? catalog = ref.watch(catalogProvider).value;
    final List<SshHost> sshHosts =
        ref.watch(sshHostsProvider).value ?? const <SshHost>[];
    final int currentNavIndex = ref.watch(navigationIndexProvider);
    final bool isWorkbenchVisible = ref.watch(
      workbenchProvider.select((WorkbenchState state) => state.isVisible),
    );
    final bool isMonitorVisible =
        currentNavIndex == AppTabIndex.monitor && !isWorkbenchVisible;
    final Map<String, AuthSessionState> authMap = ref.watch(
      authSessionsProvider,
    );
    final ServerCategory? authCategory = _findMatchingAuthCategory(
      catalog,
      settings,
    );
    final String authDisplayLabel =
        authCategory?.name ??
        UrlUtils.extractDisplayHost(settings.beszelAuthPortalUrl);

    // 切回监控页时若先前处于待登录态但对应门户现已登录，立即自动刷新
    final bool portalNowAuthenticated =
        authCategory != null &&
        authMap[authCategory.id]?.status == AuthSessionStatus.authenticated;
    if (isMonitorVisible &&
        portalNowAuthenticated &&
        !monitor.isLoading &&
        monitor.status == BeszelFetchStatus.authRequired) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(beszelMonitorProvider.notifier).refresh();
        }
      });
    }

    final bool isAppLocked = ref.watch(
      appLockProvider.select((AppLockState lockState) => lockState.isLocked),
    );
    final bool isRouteCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    _syncAutoRefreshTimer(
      intervalSeconds: monitor.autoRefreshSeconds,
      isTabVisible: isMonitorVisible,
      isRouteCurrent: isRouteCurrent,
      isAppLocked: isAppLocked,
    );
    _syncRealtimeScope(
      monitor: monitor,
      hubUrl: settings.beszelHubUrl,
      isTabVisible: isMonitorVisible,
      isRouteCurrent: isRouteCurrent,
      isAppLocked: isAppLocked,
    );

    if (!_initialLoaded) {
      _initialLoaded = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(beszelMonitorProvider.notifier).refresh();
      });
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.navMonitor),
        actions: <Widget>[
          MonitorAutoRefreshMenuButton(
            autoRefreshSeconds: monitor.autoRefreshSeconds,
            onSelected: (int seconds) {
              ref
                  .read(beszelMonitorProvider.notifier)
                  .setAutoRefreshSeconds(seconds);
            },
          ),
          IconButton(
            tooltip: context.l10n.monitorRefreshTooltip,
            icon: monitor.isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded, size: 23),
            onPressed: monitor.isLoading
                ? null
                : () {
                    final BeszelMonitorNotifier notifier = ref.read(
                      beszelMonitorProvider.notifier,
                    );
                    notifier.refresh();
                    if (monitor.autoRefreshSeconds ==
                        AppSettings.monitorRealtimeSeconds) {
                      notifier.reconnectRealtime();
                    }
                  },
          ),
          IconButton(
            tooltip: context.l10n.monitorSettingsTooltip,
            icon: const Icon(Icons.settings_outlined, size: 21),
            onPressed: () => _editBeszelConfig(settings),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(beszelMonitorProvider.notifier).refresh(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
          children: <Widget>[
            _MonitorSummaryBanner(
              state: monitor,
              hubUrl: settings.beszelHubUrl,
            ),
            const SizedBox(height: 10),
            if (monitor.status == BeszelFetchStatus.unconfigured ||
                settings.beszelHubUrl.trim().isEmpty) ...<Widget>[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Icon(
                            Icons.monitor_heart_outlined,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            context.l10n.monitorUnconfiguredTitle,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(context.l10n.monitorUnconfiguredDesc),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: <Widget>[
                          FilledButton.icon(
                            onPressed: () => ProfileImportHelper
                                .importFromPaste(context, ref),
                            icon: const Icon(Icons.paste_rounded, size: 18),
                            label: Text(context.l10n.commonPasteProfileImport),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _editBeszelConfig(settings),
                            icon: const Icon(Icons.settings_outlined, size: 18),
                            label: Text(context.l10n.monitorManualConfig),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ] else if (monitor.status == BeszelFetchStatus.authRequired) ...<Widget>[
              _AuthPromptCard(
                authLabel: authDisplayLabel,
                message: monitor.message,
                onLogin: () => _openAuthLogin(settings),
              ),
              const SizedBox(height: 12),
            ] else if (monitor.status == BeszelFetchStatus.error) ...<Widget>[
              _ErrorNoticeCard(
                message: monitor.message,
                onRetry: () {
                  ref.read(beszelMonitorProvider.notifier).refresh();
                },
              ),
              const SizedBox(height: 12),
            ],
            if (monitor.systems.isEmpty &&
                !monitor.isLoading &&
                settings.beszelHubUrl.trim().isNotEmpty &&
                monitor.status != BeszelFetchStatus.unconfigured &&
                monitor.status != BeszelFetchStatus.authRequired &&
                monitor.status != BeszelFetchStatus.error)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: <Widget>[
                      Text(context.l10n.monitorNoData),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () {
                          ref.read(beszelMonitorProvider.notifier).refresh();
                        },
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(context.l10n.monitorRefetch),
                      ),
                    ],
                  ),
                ),
              ),
            for (final BeszelSystem system in monitor.systems)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: BeszelSystemCard(
                  system: system,
                  matchedHost: MonitorNodeMatcher.matchSshHost(
                    system: system,
                    hosts: sshHosts,
                    manualBindings: monitor.hostBindings,
                  ),
                  onOpenDetail: () =>
                      MonitorSystemDetailPage.open(context, system),
                  onLaunchTool: (String tool) => _launchNodeTool(
                    system: system,
                    matchedHost: MonitorNodeMatcher.matchSshHost(
                      system: system,
                      hosts: sshHosts,
                      manualBindings: monitor.hostBindings,
                    ),
                    allHosts: sshHosts,
                    tool: tool,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 顶部服务器状态汇总横幅
class _MonitorSummaryBanner extends StatelessWidget {
  /// 构造汇总横幅
  const _MonitorSummaryBanner({required this.state, required this.hubUrl});

  /// 当前监控状态
  final BeszelMonitorState state;

  /// Beszel Hub 地址
  final String hubUrl;

  @override
  Widget build(BuildContext context) {
    final int total = state.systems.length;
    final int online = state.systems.where((BeszelSystem s) => s.isUp).length;
    final DateTime? updated = state.lastUpdatedAt;
    final String updatedText = updated == null
        ? context.l10n.monitorNotSynced
        : '${updated.hour.toString().padLeft(2, '0')}:'
              '${updated.minute.toString().padLeft(2, '0')}:'
              '${updated.second.toString().padLeft(2, '0')}';

    final String displaySource = hubUrl.trim().isEmpty
        ? context.l10n.monitorNotConfigured
        : UrlUtils.extractDisplayHost(hubUrl);

    final bool showLiveBadge =
        state.autoRefreshSeconds == AppSettings.monitorRealtimeSeconds &&
        state.isRealtimeConnected &&
        updated != null;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: <Widget>[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                Icons.monitor_heart_rounded,
                size: 22,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          total > 0
                              ? context.l10n.monitorOnlineCount(online, total)
                              : context.l10n.monitorServerTitle,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: showLiveBadge
                              ? AppTheme.statusOnline.withValues(alpha: 0.12)
                              : Theme.of(
                                  context,
                                ).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            if (showLiveBadge) ...<Widget>[
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  color: AppTheme.statusOnline,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                            ],
                            Text(
                              updated == null
                                  ? context.l10n.monitorNotSynced
                                  : showLiveBadge
                                  ? context.l10n.monitorLiveSyncedAt(
                                      updatedText,
                                    )
                                  : context.l10n.monitorSyncedAt(updatedText),
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: showLiveBadge
                                        ? AppTheme.statusOnline
                                        : Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: const <FontFeature>[
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    context.l10n.monitorDataSource(displaySource),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 登录会话未就绪时的引导卡片
class _AuthPromptCard extends StatelessWidget {
  /// 构造认证引导卡片
  const _AuthPromptCard({
    required this.authLabel,
    required this.message,
    required this.onLogin,
  });

  /// 关联认证源展示名称
  final String authLabel;

  /// 提示文案
  final String message;

  /// 一键登录回调
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  Icons.lock_clock_rounded,
                  color: AppTheme.statusWarning,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.l10n.monitorLoginRequiredTitle(authLabel),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              message.isNotEmpty
                  ? message
                  : context.l10n.monitorLoginRequiredFallback,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onLogin,
              icon: const Icon(Icons.login_rounded, size: 18),
              label: Text(context.l10n.monitorOneTapLogin),
            ),
          ],
        ),
      ),
    );
  }
}

/// 接口异常提示卡片
class _ErrorNoticeCard extends StatelessWidget {
  /// 构造异常提示卡片
  const _ErrorNoticeCard({required this.message, required this.onRetry});

  /// 错误详情
  final String message;

  /// 重试回调
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  Icons.error_outline_rounded,
                  color: AppTheme.statusError,
                ),
                const SizedBox(width: 8),
                Text(
                  context.l10n.monitorFetchFailedTitle,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(message, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed: onRetry,
              child: Text(context.l10n.commonRetry),
            ),
          ],
        ),
      ),
    );
  }
}
