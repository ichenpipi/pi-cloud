import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/web/webview_user_agent.dart';
import '../settings/settings_controller.dart';
import '../../data/models/network_target_filter.dart';

/// 在线工具标签页绑定的目标快捷选择配置
class WorkbenchToolTargetConfig {
  /// 构造在线工具目标选择配置
  const WorkbenchToolTargetConfig({
    required this.targetUrlBuilder,
    this.targetKinds = NetworkTargetFilterPresets.all,
  });

  /// 根据选中主机与端口构造跳转 URL 的回调函数
  final String Function(String host, int port) targetUrlBuilder;

  /// 该在线工具接受的目标类型组合
  final Set<NetworkTargetKind> targetKinds;
}

/// 复用已有工作台标签并要求跳转到新地址时发出的一次性导航请求
class WorkbenchNavigationRequest {
  /// 构造工作台标签导航请求
  const WorkbenchNavigationRequest({
    required this.tabId,
    required this.url,
    required this.revision,
  });

  /// 目标标签 ID
  final String tabId;

  /// 目标跳转地址
  final String url;

  /// 递增版本号，用于区分连续发出的相同地址导航请求
  final int revision;
}

/// 工作台标签超出保活上限并淘汰旧页面时发出的一次性提示事件
class WorkbenchTabEvictedEvent {
  /// 构造工作台旧标签淘汰提示事件
  const WorkbenchTabEvictedEvent({
    required this.evictedTitle,
    required this.evictedCount,
    required this.maxTabs,
    required this.revision,
  });

  /// 被关闭的最旧标签标题
  final String evictedTitle;

  /// 本次共被自动关闭的旧标签数量
  final int evictedCount;

  /// 当前生效的最大同时保活标签数上限
  final int maxTabs;

  /// 递增版本号，确保连续发生淘汰时每次均能触发提示
  final int revision;
}

/// 内置工作台单个标签页模型
class WorkbenchTab {
  /// 构造工作台标签模型
  const WorkbenchTab({
    required this.id,
    required this.title,
    required this.initialUrl,
    required this.currentUrl,
    this.homeUrl,
    this.serviceId,
    this.authCategoryId,
    this.toolTargetConfig,
    this.isDesktopMode = false,
    this.forceDarkMode = false,
    this.userAgentPresetOverride,
    this.userAgentCustomOverride = '',
    this.canGoBack = false,
    this.canGoForward = false,
    required this.lastAccessedAt,
  });

  /// 标签唯一 ID
  final String id;

  /// 标签展示标题
  final String title;

  /// 初始加载地址
  final String initialUrl;

  /// 当前网页地址
  final String currentUrl;

  /// 可选首页地址（用于工具标签带入目标启动时，点击「回到首页」仍返回工具首页）
  final String? homeUrl;

  /// 关联的服务或工具条目 ID（用于去重复用已有标签）
  final String? serviceId;

  /// 若打开的是认证门户，关联其所属分类 ID（登录完成后自动刷新会话状态）
  final String? authCategoryId;

  /// 可选在线工具目标快捷选择配置（非空时顶栏显示「选择目标」胶囊按钮）
  final WorkbenchToolTargetConfig? toolTargetConfig;

  /// 实际生效的首页地址（未单独指定时回落 [initialUrl]）
  String get effectiveHomeUrl => homeUrl ?? initialUrl;

  /// 是否为在线诊断工具标签
  bool get isToolTab => homeUrl != null || toolTargetConfig != null;

  /// 是否启用桌面版模式
  final bool isDesktopMode;

  /// 是否强制启用网页暗色渲染
  final bool forceDarkMode;

  /// 单标签临时覆盖的 User-Agent 预设标识（`null` 表示跟随全局设置）
  final String? userAgentPresetOverride;

  /// 单标签临时覆盖的自定义 User-Agent 文本（仅预设为 `custom` 时生效）
  final String userAgentCustomOverride;

  /// 当前标签是否启用了单标签临时 User-Agent 覆盖
  bool get hasUserAgentOverride => userAgentPresetOverride != null;

  /// WebView 是否可后退
  final bool canGoBack;

  /// WebView 是否可前进
  final bool canGoForward;

  /// 最近访问时间（用于超出上限时 LRU 淘汰）
  final DateTime lastAccessedAt;

  /// 返回修改指定字段后的副本
  WorkbenchTab copyWith({
    String? title,
    String? currentUrl,
    String? homeUrl,
    WorkbenchToolTargetConfig? toolTargetConfig,
    bool? isDesktopMode,
    bool? forceDarkMode,
    String? userAgentPresetOverride,
    bool clearUserAgentOverride = false,
    String? userAgentCustomOverride,
    bool? canGoBack,
    bool? canGoForward,
    DateTime? lastAccessedAt,
  }) {
    return WorkbenchTab(
      id: id,
      title: title ?? this.title,
      initialUrl: initialUrl,
      currentUrl: currentUrl ?? this.currentUrl,
      homeUrl: homeUrl ?? this.homeUrl,
      serviceId: serviceId,
      authCategoryId: authCategoryId,
      toolTargetConfig: toolTargetConfig ?? this.toolTargetConfig,
      isDesktopMode: isDesktopMode ?? this.isDesktopMode,
      forceDarkMode: forceDarkMode ?? this.forceDarkMode,
      userAgentPresetOverride: clearUserAgentOverride
          ? null
          : (userAgentPresetOverride ?? this.userAgentPresetOverride),
      userAgentCustomOverride: clearUserAgentOverride
          ? ''
          : (userAgentCustomOverride ?? this.userAgentCustomOverride),
      canGoBack: canGoBack ?? this.canGoBack,
      canGoForward: canGoForward ?? this.canGoForward,
      lastAccessedAt: lastAccessedAt ?? this.lastAccessedAt,
    );
  }
}

/// 内置多标签工作台整体状态
class WorkbenchState {
  /// 构造工作台状态
  const WorkbenchState({
    this.tabs = const <WorkbenchTab>[],
    this.activeTabId,
    this.isOpen = false,
    this.isFullscreen = false,
    this.pendingNavigation,
    this.lastEvictedEvent,
  });

  /// 当前保活的标签列表
  final List<WorkbenchTab> tabs;

  /// 当前激活的标签 ID
  final String? activeTabId;

  /// 工作台浮层当前是否处于展开展示态（收起后通过悬浮入口在后台保活）
  final bool isOpen;

  /// 是否处于沉浸全屏模式（隐藏顶部紧凑栏与底部导航栏）
  final bool isFullscreen;

  /// 最近一次要求既有标签加载新地址的导航请求
  final WorkbenchNavigationRequest? pendingNavigation;

  /// 最近一次因超出最大页面数而自动关闭旧页面的提示事件
  final WorkbenchTabEvictedEvent? lastEvictedEvent;

  /// 工作台浮层当前是否实际可见（已展开且至少存在一个打开的标签）
  bool get isVisible => isOpen && tabs.isNotEmpty;

  /// 返回当前激活标签在 [tabs] 中的索引；无匹配返回 `-1`
  int get activeIndex {
    if (activeTabId == null) {
      return -1;
    }

    return tabs.indexWhere((WorkbenchTab item) => item.id == activeTabId);
  }

  /// 返回当前激活的标签对象
  WorkbenchTab? get activeTab {
    final int idx = activeIndex;
    if (idx < 0 || idx >= tabs.length) {
      return null;
    }

    return tabs[idx];
  }

  /// 按 ID 查找标签对象
  WorkbenchTab? findTabById(String tabId) {
    for (final WorkbenchTab tab in tabs) {
      if (tab.id == tabId) {
        return tab;
      }
    }

    return null;
  }

  /// 返回修改指定字段后的副本
  WorkbenchState copyWith({
    List<WorkbenchTab>? tabs,
    String? activeTabId,
    bool clearActiveTabId = false,
    bool? isOpen,
    bool? isFullscreen,
    WorkbenchNavigationRequest? pendingNavigation,
    WorkbenchTabEvictedEvent? lastEvictedEvent,
  }) {
    return WorkbenchState(
      tabs: tabs ?? this.tabs,
      activeTabId: clearActiveTabId ? null : (activeTabId ?? this.activeTabId),
      isOpen: isOpen ?? this.isOpen,
      isFullscreen: isFullscreen ?? this.isFullscreen,
      pendingNavigation: pendingNavigation ?? this.pendingNavigation,
      lastEvictedEvent: lastEvictedEvent ?? this.lastEvictedEvent,
    );
  }
}

/// 工作台多标签状态控制器
class WorkbenchNotifier extends Notifier<WorkbenchState> {
  /// 标签 ID 递增防撞序号
  int _idSequence = 0;

  @override
  WorkbenchState build() {
    return const WorkbenchState();
  }

  /// 展开已打开的工作台浮层（若当前无任何标签则忽略）
  void open() {
    if (state.tabs.isEmpty) {
      return;
    }

    state = state.copyWith(isOpen: true);
  }

  /// 将工作台收起至后台保活状态
  void minimize() {
    if (!state.isOpen && !state.isFullscreen) {
      return;
    }

    state = state.copyWith(isOpen: false, isFullscreen: false);
  }

  /// 打开指定服务或 URL 到工作台标签并展开工作台浮层
  ///
  /// 若同一 `serviceId` 或相同初始 URL 已打开，则直接复用对应保活标签；
  /// 当 [navigateOnReuse] 为 `true` 时，复用标签后同步下发跳转指令加载新 [url]。
  void openTab({
    required String title,
    required String url,
    String? homeUrl,
    String? serviceId,
    String? authCategoryId,
    WorkbenchToolTargetConfig? toolTargetConfig,
    bool desktopMode = false,
    bool openWorkbench = true,
    bool navigateOnReuse = false,
  }) {
    final DateTime now = DateTime.now();
    final List<WorkbenchTab> currentTabs = List<WorkbenchTab>.from(state.tabs);

    // 优先复用已打开的同服务或同工具标签，保持面板状态与连接不中断
    final int existingIndex = currentTabs.indexWhere((WorkbenchTab tab) {
      if (serviceId != null && tab.serviceId == serviceId) {
        return true;
      }

      return tab.initialUrl == url;
    });

    if (existingIndex >= 0) {
      final WorkbenchTab existing = currentTabs[existingIndex].copyWith(
        homeUrl: homeUrl,
        toolTargetConfig: toolTargetConfig,
        currentUrl: navigateOnReuse ? url : null,
        lastAccessedAt: now,
      );
      currentTabs[existingIndex] = existing;
      final WorkbenchNavigationRequest? nextNavigation = navigateOnReuse
          ? WorkbenchNavigationRequest(
              tabId: existing.id,
              url: url,
              revision: (state.pendingNavigation?.revision ?? 0) + 1,
            )
          : state.pendingNavigation;
      state = state.copyWith(
        tabs: currentTabs,
        activeTabId: existing.id,
        isOpen: openWorkbench ? true : state.isOpen,
        pendingNavigation: nextNavigation,
      );
      return;
    }

    // 超出最大保活数量时淘汰最久未访问标签，并记录事件供界面弹出提示
    final int configuredMax =
        ref.read(settingsProvider).value?.maxActiveTabs ?? 6;
    final int maxTabs = configuredMax < 1 ? 1 : configuredMax;
    final List<WorkbenchTab> evictedTabs = <WorkbenchTab>[];
    while (currentTabs.length >= maxTabs && currentTabs.isNotEmpty) {
      int oldestIndex = 0;
      for (int i = 1; i < currentTabs.length; i += 1) {
        if (currentTabs[i].lastAccessedAt.isBefore(
          currentTabs[oldestIndex].lastAccessedAt,
        )) {
          oldestIndex = i;
        }
      }
      evictedTabs.add(currentTabs.removeAt(oldestIndex));
    }

    final WorkbenchTabEvictedEvent? nextEvictedEvent = evictedTabs.isNotEmpty
        ? WorkbenchTabEvictedEvent(
            evictedTitle: evictedTabs.first.title,
            evictedCount: evictedTabs.length,
            maxTabs: maxTabs,
            revision: (state.lastEvictedEvent?.revision ?? 0) + 1,
          )
        : state.lastEvictedEvent;

    _idSequence += 1;
    final String tabId = 'tab_${now.microsecondsSinceEpoch}_$_idSequence';
    final WorkbenchTab created = WorkbenchTab(
      id: tabId,
      title: title,
      initialUrl: url,
      currentUrl: url,
      homeUrl: homeUrl,
      serviceId: serviceId,
      authCategoryId: authCategoryId,
      toolTargetConfig: toolTargetConfig,
      isDesktopMode: desktopMode,
      lastAccessedAt: now,
    );

    currentTabs.add(created);
    state = state.copyWith(
      tabs: currentTabs,
      activeTabId: tabId,
      isOpen: openWorkbench ? true : state.isOpen,
      lastEvictedEvent: nextEvictedEvent,
    );
  }

  /// 切换当前激活标签；默认同步展开工作台浮层
  void selectTab(String tabId, {bool openWorkbench = true}) {
    final DateTime now = DateTime.now();
    final List<WorkbenchTab> updated = state.tabs.map((WorkbenchTab tab) {
      if (tab.id == tabId) {
        return tab.copyWith(lastAccessedAt: now);
      }

      return tab;
    }).toList();
    state = state.copyWith(
      tabs: updated,
      activeTabId: tabId,
      isOpen: openWorkbench ? true : state.isOpen,
    );
  }

  /// 关闭指定标签；若关闭当前激活标签则自动切回最近访问的上一标签，无剩余标签时自动收起工作台
  void closeTab(String tabId) {
    final List<WorkbenchTab> remaining = state.tabs
        .where((WorkbenchTab tab) => tab.id != tabId)
        .toList();
    String? nextActive = state.activeTabId;
    if (nextActive == tabId) {
      if (remaining.isEmpty) {
        nextActive = null;
      } else {
        WorkbenchTab mostRecent = remaining.first;
        for (int i = 1; i < remaining.length; i += 1) {
          if (remaining[i].lastAccessedAt.isAfter(mostRecent.lastAccessedAt)) {
            mostRecent = remaining[i];
          }
        }
        nextActive = mostRecent.id;
      }
    }

    final bool hasRemaining = remaining.isNotEmpty;
    state = state.copyWith(
      tabs: remaining,
      activeTabId: nextActive,
      clearActiveTabId: nextActive == null,
      isOpen: hasRemaining ? state.isOpen : false,
      isFullscreen: hasRemaining ? state.isFullscreen : false,
    );
  }

  /// 关闭全部已打开标签并退出全屏模式
  void closeAllTabs() {
    state = const WorkbenchState();
  }

  /// 切换工作台沉浸全屏模式
  void toggleFullscreen() {
    if (state.tabs.isEmpty) {
      return;
    }

    state = state.copyWith(isFullscreen: !state.isFullscreen);
  }

  /// 显式设置沉浸全屏模式开关
  void setFullscreen(bool enabled) {
    final bool resolved = state.tabs.isEmpty ? false : enabled;
    if (state.isFullscreen == resolved) {
      return;
    }

    state = state.copyWith(isFullscreen: resolved);
  }

  /// 更新单个标签的实时标题、URL 与前进后退状态
  void updateTabMeta({
    required String tabId,
    String? title,
    String? currentUrl,
    bool? canGoBack,
    bool? canGoForward,
  }) {
    final List<WorkbenchTab> updated = state.tabs.map((WorkbenchTab tab) {
      if (tab.id == tabId) {
        return tab.copyWith(
          title: title,
          currentUrl: currentUrl,
          canGoBack: canGoBack,
          canGoForward: canGoForward,
        );
      }

      return tab;
    }).toList();
    state = state.copyWith(tabs: updated);
  }

  /// 切换单个标签的桌面版状态；若存在固定移动/桌面预设覆盖则同步清除以免冲突
  void toggleDesktopMode(String tabId) {
    final List<WorkbenchTab> updated = state.tabs.map((WorkbenchTab tab) {
      if (tab.id == tabId) {
        final String? currentOverride = tab.userAgentPresetOverride;
        final bool clearFixedPreset =
            currentOverride != null &&
            WebViewUserAgent.isFixedBrowserPreset(currentOverride);
        return tab.copyWith(
          isDesktopMode: !tab.isDesktopMode,
          clearUserAgentOverride: clearFixedPreset,
        );
      }

      return tab;
    }).toList();
    state = state.copyWith(tabs: updated);
  }

  /// 设置或清除单个标签的临时 User-Agent 覆盖，并按固定预设方向同步桌面版标记
  void setTabUserAgentOverride(
    String tabId, {
    required bool followGlobal,
    required String preset,
    required String customUserAgent,
  }) {
    final String normalizedPreset = WebViewUserAgent.normalizePreset(preset);
    final String sanitizedCustom = WebViewUserAgent.sanitizeCustomUserAgent(
      customUserAgent,
    );
    final List<WorkbenchTab> updated = state.tabs.map((WorkbenchTab tab) {
      if (tab.id != tabId) {
        return tab;
      }

      if (followGlobal) {
        return tab.copyWith(clearUserAgentOverride: true);
      }

      // 切换为固定桌面/移动浏览器预设时同步更新桌面版状态，保持顶栏与菜单指示一致
      final bool nextDesktopMode =
          WebViewUserAgent.isFixedBrowserPreset(normalizedPreset)
          ? WebViewUserAgent.isDesktopPreset(normalizedPreset)
          : tab.isDesktopMode;
      return tab.copyWith(
        isDesktopMode: nextDesktopMode,
        userAgentPresetOverride: normalizedPreset,
        userAgentCustomOverride: sanitizedCustom,
      );
    }).toList();
    state = state.copyWith(tabs: updated);
  }

  /// 切换单个标签的强制暗色网页状态
  void toggleForceDarkMode(String tabId) {
    final List<WorkbenchTab> updated = state.tabs.map((WorkbenchTab tab) {
      if (tab.id == tabId) {
        return tab.copyWith(forceDarkMode: !tab.forceDarkMode);
      }

      return tab;
    }).toList();
    state = state.copyWith(tabs: updated);
  }
}

/// 内置多标签工作台状态 Provider
final NotifierProvider<WorkbenchNotifier, WorkbenchState> workbenchProvider =
    NotifierProvider<WorkbenchNotifier, WorkbenchState>(WorkbenchNotifier.new);
