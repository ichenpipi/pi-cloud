import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quick_actions/quick_actions.dart';

import '../core/l10n/app_l10n.dart';
import '../core/logging/app_logger.dart';
import '../core/platform/keepalive_channel.dart';
import '../data/models/app_settings.dart';
import '../data/models/server_category.dart';
import '../data/models/service_item.dart';
import '../data/repositories/catalog_repository.dart';
import '../features/monitor/monitor_page.dart';
import '../features/services/services_page.dart';
import '../features/settings/settings_page.dart';
import '../features/terminal/terminal_page.dart';
import '../features/workbench/workbench_page.dart';
import 'providers.dart';
import 'service_launch_helper.dart';
import 'widgets/floating_sessions_dock.dart';

/// 应用主导航壳组件
///
/// 托管 4 个一级页面保活容器（服务、终端、监控、设置）及独立保活的悬浮工作台浮层，
/// 并统一处理生物识别前后台锁屏与 Android 桌面长按快捷方式跳转。
class HomeShell extends ConsumerStatefulWidget {
  /// 构造应用主导航壳
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

/// 应用主导航壳状态类
class _HomeShellState extends ConsumerState<HomeShell>
    with WidgetsBindingObserver {
  /// 是否已完成冷启动锁屏状态初始化
  bool _initialLockChecked = false;

  /// 最近一次退到后台的时间戳
  DateTime? _backgroundedAt;

  /// 主界面最近一次按返回键的时间戳（用于 2 秒内二次返回退出判定）
  DateTime? _lastBackPressedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initSystemIntegrations();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(terminalWorkspaceProvider.notifier).checkConnectionsOnResume();
    }

    final AppSettings? settings = ref.read(settingsProvider).value;
    if (settings == null || !settings.biometricLockEnabled) {
      return;
    }

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _backgroundedAt ??= DateTime.now();
      if (settings.lockTimeoutSeconds == 0) {
        ref.read(appLockProvider.notifier).lock();
      }
      return;
    }

    if (state == AppLifecycleState.resumed) {
      final DateTime? pausedAt = _backgroundedAt;
      _backgroundedAt = null;
      if (pausedAt == null) {
        return;
      }

      final int elapsedSeconds = DateTime.now().difference(pausedAt).inSeconds;
      if (elapsedSeconds >= settings.lockTimeoutSeconds &&
          !ref.read(appLockProvider).isLocked) {
        ref.read(appLockProvider.notifier).lock();
      }
    }
  }

  /// 初始化 Android 桌面图标长按快捷方式监听与保活通知断开回调
  Future<void> _initSystemIntegrations() async {
    if (!Platform.isAndroid) {
      return;
    }

    KeepAliveChannel.registerDisconnectAllHandler(() async {
      await ref.read(terminalWorkspaceProvider.notifier).closeAllSessions();
    });

    // 监听桌面图标长按快捷方式回调
    try {
      const QuickActions quickActions = QuickActions();
      await quickActions.initialize((String shortcutType) {
        _handleShortcutAction(shortcutType);
      });
    } catch (error) {
      AppLogger.warn(
        modulePath: 'app',
        className: '_HomeShellState',
        methodName: '_initSystemIntegrations',
        message: 'Failed to initialize QuickActions listener.',
        params: <String, Object?>{'error': error.toString()},
      );
    }
  }

  /// 处理长按快捷方式点击并直达对应服务工作台标签
  Future<void> _handleShortcutAction(String shortcutType) async {
    if (!shortcutType.startsWith('service:')) {
      return;
    }

    if (ref.read(appLockProvider).isLocked) {
      ref.read(appLockProvider.notifier).setPendingShortcut(shortcutType);
      return;
    }

    final String serviceId = shortcutType.substring('service:'.length);
    final CatalogData catalog = await ref.read(catalogProvider.future);
    if (!mounted) {
      return;
    }

    ServiceItem? targetService;
    for (final ServiceItem item in catalog.services) {
      if (item.id == serviceId) {
        targetService = item;
        break;
      }
    }

    if (targetService == null) {
      return;
    }

    ServerCategory? targetCategory;
    for (final ServerCategory cat in catalog.categories) {
      if (cat.id == targetService.categoryId) {
        targetCategory = cat;
        break;
      }
    }

    await ServiceLaunchHelper.openService(
      context,
      ref,
      service: targetService,
      category: targetCategory,
    );
  }

  /// 处理主界面顶层系统返回：首次弹出提示，2 秒内再次触发才退出应用
  void _handleRootBackPressed() {
    final DateTime now = DateTime.now();
    final DateTime? previous = _lastBackPressedAt;
    if (previous != null &&
        now.difference(previous) <= const Duration(seconds: 2)) {
      _lastBackPressedAt = null;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      SystemNavigator.pop();
      return;
    }

    _lastBackPressedAt = now;
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(context.l10n.homePressBackAgainToExit),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<WorkbenchTabEvictedEvent?>(
      workbenchProvider.select(
        (WorkbenchState state) => state.lastEvictedEvent,
      ),
      (WorkbenchTabEvictedEvent? prev, WorkbenchTabEvictedEvent? next) {
        if (next == null || next.revision == prev?.revision || !mounted) {
          return;
        }

        final String message = next.evictedCount == 1
            ? context.l10n.workbenchTabEvictedSingle(
                next.maxTabs,
                next.evictedTitle,
              )
            : context.l10n.workbenchTabEvictedMultiple(
                next.maxTabs,
                next.evictedCount,
              );
        final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            content: Text(message),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      },
    );

    // 监听全局解锁完成事件，补发锁屏期间暂存的桌面快捷方式动作
    ref.listen<bool>(
      appLockProvider.select((AppLockState lockState) => lockState.isLocked),
      (bool? prev, bool next) {
        if (prev == true && !next) {
          final String? pendingShortcut = ref
              .read(appLockProvider.notifier)
              .consumePendingShortcut();
          if (pendingShortcut != null) {
            _handleShortcutAction(pendingShortcut);
          }
        }
      },
    );

    // 工作台展开时同步收起悬浮后台会话菜单，避免收起工作台后残留展开态
    ref.listen<bool>(
      workbenchProvider.select((WorkbenchState state) => state.isVisible),
      (bool? prev, bool next) {
        if (next && ref.read(floatingDockMenuOpenProvider)) {
          ref.read(floatingDockMenuOpenProvider.notifier).setOpen(false);
        }
      },
    );

    final ({bool hasSettings, bool biometricLockEnabled}) lockConfig = ref.watch(
      settingsProvider.select(
        (AsyncValue<AppSettings> async) => (
          hasSettings: async.hasValue,
          biometricLockEnabled: async.value?.biometricLockEnabled ?? false,
        ),
      ),
    );
    final int currentIndex = ref.watch(navigationIndexProvider);
    final bool isFloatingMenuOpen = ref.watch(floatingDockMenuOpenProvider);
    final ({int tabCount, bool isOpen}) workbenchUi = ref.watch(
      workbenchProvider.select(
        (WorkbenchState state) => (
          tabCount: state.tabs.length,
          isOpen: state.isOpen,
        ),
      ),
    );
    final ({int sessionCount, bool isFullscreen, bool showHostList})
    terminalUi = ref.watch(
      terminalWorkspaceProvider.select(
        (TerminalWorkspaceState state) => (
          sessionCount: state.sessions.length,
          isFullscreen: state.isFullscreen,
          showHostList: state.showHostList,
        ),
      ),
    );
    final int openTabCount = workbenchUi.tabCount;
    final int openTerminalCount = terminalUi.sessionCount;

    final bool isWorkbenchVisible = workbenchUi.isOpen && openTabCount > 0;
    final bool terminalFullscreen =
        !isWorkbenchVisible &&
        currentIndex == AppTabIndex.terminal &&
        terminalUi.isFullscreen &&
        !terminalUi.showHostList &&
        openTerminalCount > 0;
    final bool showFloatingDock = FloatingSessionsDock.shouldShow(
      tabCount: openTabCount,
      sessionCount: openTerminalCount,
      isWorkbenchVisible: isWorkbenchVisible,
      currentTabIndex: currentIndex,
      terminalShowHostList: terminalUi.showHostList,
      terminalIsFullscreen: terminalUi.isFullscreen,
    );

    // 悬浮入口隐藏时在帧后复位展开状态，避免重新出现时菜单直接弹出
    if (!showFloatingDock && isFloatingMenuOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ref.read(floatingDockMenuOpenProvider)) {
          ref.read(floatingDockMenuOpenProvider.notifier).setOpen(false);
        }
      });
    }

    // 冷启动加载完设置后决定是否立即拉起全局生物识别锁屏遮罩
    if (!_initialLockChecked && lockConfig.hasSettings) {
      _initialLockChecked = true;
      if (lockConfig.biometricLockEnabled) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            ref.read(appLockProvider.notifier).lock();
          }
        });
      }
    }

    // 顶部有模态弹窗/抽屉或工作台浮层覆盖时，禁止底层主脚手架随键盘重排
    final bool isCurrentRoute = ModalRoute.of(context)?.isCurrent ?? true;
    final bool servicesSearching = ref.watch(servicesSearchActiveProvider);

    // 当子页面存在更高优先级的返回消费状态（工作台展开、搜索展开、终端会话页打开）时，由子页优先处理
    final bool childHandlesBack =
        isWorkbenchVisible ||
        (currentIndex == AppTabIndex.services && servicesSearching) ||
        (currentIndex == AppTabIndex.terminal &&
            openTerminalCount > 0 &&
            !terminalUi.showHostList);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (didPop) {
          return;
        }

        if (isFloatingMenuOpen) {
          _lastBackPressedAt = null;
          ref.read(floatingDockMenuOpenProvider.notifier).setOpen(false);
          return;
        }

        if (childHandlesBack) {
          _lastBackPressedAt = null;
          return;
        }

        _handleRootBackPressed();
      },
      child: Stack(
        children: <Widget>[
          Scaffold(
            resizeToAvoidBottomInset: isCurrentRoute && !isWorkbenchVisible,
            body: Stack(
              children: <Widget>[
                IndexedStack(
                  index: currentIndex,
                  children: const <Widget>[
                    ServicesPage(),
                    TerminalPage(),
                    MonitorPage(),
                    SettingsPage(),
                  ],
                ),
                if (showFloatingDock)
                  const Positioned.fill(child: FloatingSessionsDock()),
              ],
            ),
            bottomNavigationBar: terminalFullscreen
                ? null
                : NavigationBar(
                    height: 64,
                    selectedIndex: currentIndex,
                    onDestinationSelected: (int index) {
                      _lastBackPressedAt = null;
                      if (isFloatingMenuOpen) {
                        ref
                            .read(floatingDockMenuOpenProvider.notifier)
                            .setOpen(false);
                      }
                      ref
                          .read(navigationIndexProvider.notifier)
                          .setIndex(index);
                    },
                    destinations: <NavigationDestination>[
                      NavigationDestination(
                        icon: const Icon(Icons.dns_outlined),
                        selectedIcon: const Icon(Icons.dns_rounded),
                        label: context.l10n.navServices,
                      ),
                      NavigationDestination(
                        icon: Badge(
                          isLabelVisible: openTerminalCount > 0,
                          label: Text('$openTerminalCount'),
                          child: const Icon(Icons.terminal_outlined),
                        ),
                        selectedIcon: Badge(
                          isLabelVisible: openTerminalCount > 0,
                          label: Text('$openTerminalCount'),
                          child: const Icon(Icons.terminal_rounded),
                        ),
                        label: context.l10n.navTerminal,
                      ),
                      NavigationDestination(
                        icon: const Icon(Icons.monitor_heart_outlined),
                        selectedIcon: const Icon(Icons.monitor_heart_rounded),
                        label: context.l10n.navMonitor,
                      ),
                      NavigationDestination(
                        icon: const Icon(Icons.tune_outlined),
                        selectedIcon: const Icon(Icons.tune_rounded),
                        label: context.l10n.navSettings,
                      ),
                    ],
                  ),
          ),
          // 置于外层 Stack，避免随底部导航栏显隐发生 64dp 高度跳变
          Offstage(
            offstage: !isWorkbenchVisible,
            child: const WorkbenchPage(),
          ),
        ],
      ),
    );
  }
}
