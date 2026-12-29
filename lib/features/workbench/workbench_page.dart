import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/logging/app_logger.dart';
import '../../core/platform/document_picker_channel.dart';
import '../../core/platform/ime_insets_channel.dart';
import '../../core/utils/url_utils.dart';
import '../../core/web/user_agent_picker_sheet.dart';
import '../../core/web/webview_ad_blocker.dart';
import '../../core/web/webview_force_dark.dart';
import '../../core/web/webview_user_agent.dart';
import '../../core/widgets/fullscreen_mini_capsule.dart';
import '../../core/widgets/saved_file_snackbar.dart';
import '../../core/widgets/saved_target_picker_sheet.dart';
import '../../data/models/app_settings.dart';
import '../../data/models/server_category.dart';
import 'widgets/tab_switcher_sheet.dart';
import 'widgets/workbench_bottom_bar.dart';
import 'widgets/workbench_find_bar.dart';
import 'widgets/workbench_menu_sheet.dart';
import 'widgets/workbench_top_bar.dart';
import 'workbench_download_service.dart';

/// 一级页面：增强型内置多标签 WebView 工作台
///
/// 采用极简单行 `44dp` 顶部栏与底部弹出式标签抽屉最大化网页可视区域，
/// 并支持一键沉浸全屏（同时隐藏顶部栏与底部主导航栏）、Android 返回手势联动网页后退、
/// 多标签保活、全局共享跨子域 Cookie、桌面版切换及文件下载导出。
class WorkbenchPage extends ConsumerStatefulWidget {
  /// 构造内置工作台页面
  const WorkbenchPage({super.key});

  @override
  ConsumerState<WorkbenchPage> createState() => _WorkbenchPageState();
}

/// 内置工作台页面状态类
class _WorkbenchPageState extends ConsumerState<WorkbenchPage> {
  /// 活动标签对应的 WebView 控制器映射表（`tabId -> controller`）
  final Map<String, InAppWebViewController> _controllers =
      <String, InAppWebViewController>{};

  /// 标签对应的原生 WebView 保活句柄映射表（`tabId -> keepAlive`）
  final Map<String, InAppWebViewKeepAlive> _keepAlives =
      <String, InAppWebViewKeepAlive>{};

  /// 标签离屏保活期间暂存的待执行跳转地址（`tabId -> url`），切回挂载后立即加载
  final Map<String, String> _pendingNavigationUrls = <String, String>{};

  /// 标签离屏保活期间待补同步全局浏览器配置的标签 ID 集合
  final Set<String> _pendingSettingsSyncTabs = <String>{};

  /// 活动标签对应的页内查找控制器映射表（`tabId -> findController`）
  final Map<String, FindInteractionController> _findControllers =
      <String, FindInteractionController>{};

  /// 活动标签对应的加载进度局部通知器（仅驱动 2px 进度条重绘，避免整页重建）
  final Map<String, ValueNotifier<double>> _progressNotifiers =
      <String, ValueNotifier<double>>{};

  /// 是否正在执行文件下载
  bool _isDownloading = false;

  /// 是否正在顶部地址栏原地编辑 URL
  bool _isEditingUrl = false;

  /// 当前顶部地址栏对应的标签 ID（切标签时自动收起）
  String? _editingTabId;

  /// 顶部原地地址栏输入框控制器
  final TextEditingController _urlController = TextEditingController();

  /// 顶部原地地址栏焦点节点
  final FocusNode _urlFocusNode = FocusNode();

  /// 是否显示页内查找栏
  bool _isFinding = false;

  /// 页内查找输入框控制器
  final TextEditingController _findController = TextEditingController();

  /// 当前命中索引（从 0 开始）
  int _activeMatchOrdinal = 0;

  /// 页内查找当前总命中数
  int _totalMatches = 0;

  @override
  void initState() {
    super.initState();
    unawaited(ImeInsetsChannel.ensureInitialized());
  }

  @override
  void dispose() {
    // 释放全部原生保活 WebView 句柄并清空运行期缓存，避免退出或锁屏时泄漏原生实例
    final List<InAppWebViewKeepAlive> keepAlivesToDispose = _keepAlives.values
        .toList();
    _keepAlives.clear();
    _controllers.clear();
    _findControllers.clear();
    _pendingNavigationUrls.clear();
    _pendingSettingsSyncTabs.clear();
    for (final InAppWebViewKeepAlive keepAlive in keepAlivesToDispose) {
      _disposeKeepAliveSafely(keepAlive);
    }

    for (final ValueNotifier<double> notifier in _progressNotifiers.values) {
      notifier.dispose();
    }
    _progressNotifiers.clear();
    _urlController.dispose();
    _urlFocusNode.dispose();
    _findController.dispose();
    super.dispose();
  }

  /// 获取或懒创建指定标签的局部加载进度通知器
  ValueNotifier<double> _ensureProgressNotifier(String tabId) {
    return _progressNotifiers.putIfAbsent(
      tabId,
      () => ValueNotifier<double>(0.0),
    );
  }

  /// 获取或懒创建指定标签对应的原生 WebView 保活句柄
  InAppWebViewKeepAlive _ensureKeepAlive(String tabId) {
    return _keepAlives.putIfAbsent(tabId, InAppWebViewKeepAlive.new);
  }

  /// 异步销毁单个原生保活 WebView 实例并兜底记录异常
  void _disposeKeepAliveSafely(InAppWebViewKeepAlive keepAlive) {
    unawaited(
      InAppWebViewController.disposeKeepAlive(keepAlive).catchError((
        Object error,
      ) {
        AppLogger.warn(
          modulePath: 'features/workbench',
          className: '_WorkbenchPageState',
          methodName: '_disposeKeepAliveSafely',
          message: 'Failed to dispose keep-alive WebView instance.',
          params: <String, Object?>{'error': error.toString()},
        );
      }),
    );
  }

  /// 暂停即将离屏标签的原生 WebView 渲染并移除其活动控制器引用
  void _pauseAndDetachController(String tabId) {
    final InAppWebViewController? controller = _controllers.remove(tabId);
    if (controller == null) {
      return;
    }

    // 在 PlatformView 卸载前调用 onPause()，停止离屏标签的 Chromium 合成器与动画调度
    unawaited(
      controller.pause().catchError((Object error) {
        AppLogger.warn(
          modulePath: 'features/workbench',
          className: '_WorkbenchPageState',
          methodName: '_pauseAndDetachController',
          message: 'Failed to pause detached WebView controller.',
          params: <String, Object?>{
            'tabId': tabId,
            'error': error.toString(),
          },
        );
      }),
    );
  }

  /// 绑定新挂载或保活复用的标签控制器，恢复渲染并执行离屏期间积压的操作
  void _handleWebViewCreated(
    String tabId,
    InAppWebViewController controller,
  ) {
    final WorkbenchState state = ref.read(workbenchProvider);
    final bool isStillActiveVisible =
        state.isVisible && state.activeTabId == tabId;
    if (!isStillActiveVisible) {
      unawaited(controller.pause());
      return;
    }

    _controllers[tabId] = controller;
    unawaited(controller.resume());
    unawaited(_flushPendingTabActions(tabId, controller));
  }

  /// 补执行标签离屏保活期间积压的配置同步与跳转请求
  Future<void> _flushPendingTabActions(
    String tabId,
    InAppWebViewController controller,
  ) async {
    final bool needsSettingsSync = _pendingSettingsSyncTabs.remove(tabId);
    final String? pendingUrl = _pendingNavigationUrls.remove(tabId);
    if (!needsSettingsSync && pendingUrl == null) {
      return;
    }

    // 同步最新的全局广告屏蔽与 User-Agent 配置
    if (needsSettingsSync) {
      final WorkbenchTab? tab = ref
          .read(workbenchProvider)
          .findTabById(tabId);
      if (tab != null) {
        final AppSettings settings =
            ref.read(settingsProvider).value ?? const AppSettings();
        await controller.setSettings(
          settings: _buildWebViewSettings(
            tab: tab,
            settingsOverride: settings,
          ),
        );
        await WebViewAdBlocker.applyCosmeticCss(
          controller,
          enabled: settings.adBlockEnabled,
          currentUrl: tab.currentUrl,
          allowlistHosts: settings.adBlockAllowlist,
        );
      }
    }

    // 执行认证回跳或复用导航积压的目标地址加载
    if (pendingUrl != null && _controllers[tabId] == controller) {
      await controller.loadUrl(
        urlRequest: URLRequest(url: WebUri(pendingUrl)),
      );
    }
  }

  /// 获取或懒创建指定标签的页内查找控制器
  FindInteractionController _ensureFindController(String tabId) {
    final FindInteractionController? existing = _findControllers[tabId];
    if (existing != null) {
      return existing;
    }

    final FindInteractionController created = FindInteractionController(
      onFindResultReceived: (
        _,
        int activeMatchOrdinal,
        int numberOfMatches,
        bool _,
      ) {
        if (mounted && ref.read(workbenchProvider).activeTabId == tabId) {
          setState(() {
            _activeMatchOrdinal = activeMatchOrdinal;
            _totalMatches = numberOfMatches;
          });
        }
      },
    );
    _findControllers[tabId] = created;
    return created;
  }

  /// 获取当前激活标签的控制器
  InAppWebViewController? _activeController(WorkbenchState state) {
    final String? activeId = state.activeTabId;
    if (activeId == null) {
      return null;
    }

    return _controllers[activeId];
  }

  /// 切换指定标签的桌面版模式并重载页面
  Future<void> _toggleDesktopMode(WorkbenchTab tab) async {
    ref.read(workbenchProvider.notifier).toggleDesktopMode(tab.id);
    final WorkbenchTab? updatedTab = ref
        .read(workbenchProvider)
        .findTabById(tab.id);
    final InAppWebViewController? controller = _controllers[tab.id];
    if (controller == null || updatedTab == null) {
      return;
    }

    await controller.setSettings(
      settings: _buildWebViewSettings(tab: updatedTab),
    );
    await controller.reload();
  }

  /// 切换指定标签的强制暗色网页渲染模式
  Future<void> _toggleForceDarkMode(WorkbenchTab tab) async {
    ref.read(workbenchProvider.notifier).toggleForceDarkMode(tab.id);
    final WorkbenchTab? updatedTab = ref
        .read(workbenchProvider)
        .findTabById(tab.id);
    final InAppWebViewController? controller = _controllers[tab.id];
    if (controller == null || updatedTab == null) {
      return;
    }

    await controller.setSettings(
      settings: _buildWebViewSettings(tab: updatedTab),
    );
    await WebViewForceDark.apply(
      controller,
      enabled: updatedTab.forceDarkMode,
    );
  }

  /// 弹出当前标签的 User-Agent 覆盖抽屉，应用后立即更新 WebView 设置并重载页面
  Future<void> _editCurrentTabUserAgent(WorkbenchTab activeTab) async {
    final AppSettings settings =
        ref.read(settingsProvider).value ?? const AppSettings();
    final String globalLabel = WebViewUserAgent.resolvePresetLabel(
      settings.browserUserAgentPreset,
      context.l10n,
    );
    final String initialCustom = activeTab.userAgentCustomOverride.isNotEmpty
        ? activeTab.userAgentCustomOverride
        : settings.browserCustomUserAgent;

    final UserAgentSelectionResult? result = await showUserAgentPickerSheet(
      context: context,
      title: context.l10n.browserUaTabSheetTitle,
      initialPreset: activeTab.userAgentPresetOverride,
      initialCustomUserAgent: initialCustom,
      allowFollowGlobal: true,
      globalPresetSummary: globalLabel,
    );
    if (result == null) {
      return;
    }

    ref
        .read(workbenchProvider.notifier)
        .setTabUserAgentOverride(
          activeTab.id,
          followGlobal: result.followGlobal,
          preset: result.preset,
          customUserAgent: result.customUserAgent,
        );

    final WorkbenchTab? updatedTab = ref
        .read(workbenchProvider)
        .findTabById(activeTab.id);
    final InAppWebViewController? controller = _controllers[activeTab.id];
    if (controller != null && updatedTab != null) {
      await controller.setSettings(
        settings: _buildWebViewSettings(
          tab: updatedTab,
          settingsOverride: settings,
        ),
      );
      await controller.reload();
    }

    if (mounted) {
      final String message = result.followGlobal
          ? context.l10n.workbenchUaRestoredGlobal
          : context.l10n.workbenchUaUpdated(
              WebViewUserAgent.resolvePresetLabel(result.preset, context.l10n),
            );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  /// 在顶部工作栏原地展开 URL 编辑栏（避免盖遮罩与键盘缩放底层 WebView）
  void _openAddressEditor(WorkbenchTab activeTab) {
    if (_isFinding) {
      _findControllers[activeTab.id]?.clearMatches();
      _findController.clear();
      _isFinding = false;
      _activeMatchOrdinal = 0;
      _totalMatches = 0;
    }

    final String initialUrl = activeTab.currentUrl;
    _urlController.value = TextEditingValue(
      text: initialUrl,
      selection: TextSelection(baseOffset: 0, extentOffset: initialUrl.length),
    );
    setState(() {
      _isEditingUrl = true;
      _editingTabId = activeTab.id;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _isEditingUrl) {
        _urlFocusNode.requestFocus();
      }
    });
  }

  /// 收起顶部原地 URL 编辑栏并释放输入焦点
  void _closeAddressEditor() {
    _urlFocusNode.unfocus();
    if (_isEditingUrl) {
      setState(() {
        _isEditingUrl = false;
        _editingTabId = null;
      });
    }
  }

  /// 校验顶部地址栏输入并令当前标签页跳转至目标 URL
  Future<void> _submitAddressEditor(WorkbenchState state) async {
    final String entered = _urlController.text.trim();
    if (entered.isEmpty) {
      _closeAddressEditor();
      return;
    }

    final String normalized = entered.contains('://')
        ? entered
        : 'https://$entered';
    final Uri? parsed = Uri.tryParse(normalized);
    if (parsed == null ||
        (parsed.scheme != 'http' && parsed.scheme != 'https') ||
        parsed.host.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.workbenchInvalidUrl)),
        );
      }
      return;
    }

    _closeAddressEditor();
    final InAppWebViewController? controller = _activeController(state);
    await controller?.loadUrl(
      urlRequest: URLRequest(url: WebUri(normalized)),
    );
  }

  /// 清除当前站点 Cookie 与 WebStorage，不影响其他域名会话
  Future<void> _clearCurrentSiteData(
    WorkbenchState state,
    WorkbenchTab activeTab,
  ) async {
    final Uri? parsed = Uri.tryParse(activeTab.currentUrl);
    if (parsed == null || parsed.host.isEmpty) {
      return;
    }

    final String origin = '${parsed.scheme}://${parsed.host}'
        '${parsed.hasPort ? ':${parsed.port}' : ''}';
    await CookieManager.instance().deleteCookies(url: WebUri(origin));
    await WebStorageManager.instance().deleteOrigin(origin: origin);

    final InAppWebViewController? controller = _activeController(state);
    await controller?.reload();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.workbenchSiteDataCleared(parsed.host)),
        ),
      );
    }
  }

  /// 关闭页内查找栏并清除高亮
  Future<void> _closeFindBar(String? activeTabId) async {
    if (activeTabId != null) {
      await _findControllers[activeTabId]?.clearMatches();
    }

    if (mounted) {
      setState(() {
        _isFinding = false;
        _activeMatchOrdinal = 0;
        _totalMatches = 0;
        _findController.clear();
      });
    }
  }

  /// 按全局设置与单标签覆盖解析最终生效的 User-Agent 与渲染模式
  ResolvedBrowserUserAgent _resolveTabUserAgent(
    WorkbenchTab tab,
    AppSettings settings,
  ) {
    return WebViewUserAgent.resolve(
      globalPreset: settings.browserUserAgentPreset,
      globalCustomUserAgent: settings.browserCustomUserAgent,
      tabPresetOverride: tab.userAgentPresetOverride,
      tabCustomUserAgentOverride: tab.userAgentCustomOverride,
      desktopMode: tab.isDesktopMode,
    );
  }

  /// 构建兼顾运维面板、跨子域认证、User-Agent 与轻量广告屏蔽的 WebView 设置
  InAppWebViewSettings _buildWebViewSettings({
    required WorkbenchTab tab,
    AppSettings? settingsOverride,
  }) {
    final AppSettings settings =
        settingsOverride ??
        ref.read(settingsProvider).value ??
        const AppSettings();
    final ResolvedBrowserUserAgent resolvedUa = _resolveTabUserAgent(
      tab,
      settings,
    );
    return InAppWebViewSettings(
      useHybridComposition: false,
      rendererPriorityPolicy: RendererPriorityPolicy(
        rendererRequestedPriority: RendererPriority.RENDERER_PRIORITY_IMPORTANT,
        waivedWhenNotVisible: true,
      ),
      javaScriptEnabled: true,
      domStorageEnabled: true,
      databaseEnabled: true,
      thirdPartyCookiesEnabled: true,
      useWideViewPort: true,
      loadWithOverviewMode: true,
      supportZoom: true,
      builtInZoomControls: true,
      displayZoomControls: false,
      allowFileAccess: false,
      useShouldOverrideUrlLoading: true,
      useOnDownloadStart: true,
      algorithmicDarkeningAllowed: tab.forceDarkMode,
      mixedContentMode: MixedContentMode.MIXED_CONTENT_COMPATIBILITY_MODE,
      preferredContentMode: resolvedUa.preferDesktopContentMode
          ? UserPreferredContentMode.DESKTOP
          : UserPreferredContentMode.MOBILE,
      userAgent: resolvedUa.userAgent,
      contentBlockers: WebViewAdBlocker.buildContentBlockers(
        enabled: settings.adBlockEnabled,
        allowlistHosts: settings.adBlockAllowlist,
      ),
    );
  }

  /// 将最新浏览器全局配置（广告屏蔽与 User-Agent）热同步到当前所有已打开标签页
  Future<void> _syncBrowserSettingsForOpenTabs(
    AppSettings settings, {
    required bool adBlockChanged,
  }) async {
    final WorkbenchState state = ref.read(workbenchProvider);
    for (final WorkbenchTab tab in state.tabs) {
      final InAppWebViewController? controller = _controllers[tab.id];
      if (controller == null) {
        _pendingSettingsSyncTabs.add(tab.id);
        continue;
      }

      await controller.setSettings(
        settings: _buildWebViewSettings(
          tab: tab,
          settingsOverride: settings,
        ),
      );
      if (adBlockChanged) {
        await WebViewAdBlocker.applyCosmeticCss(
          controller,
          enabled: settings.adBlockEnabled,
          currentUrl: tab.currentUrl,
          allowlistHosts: settings.adBlockAllowlist,
        );
      }
    }
  }

  /// 切换当前激活标签所属站点的广告屏蔽放行状态并重载页面
  Future<void> _toggleCurrentSiteAdBlock(WorkbenchTab activeTab) async {
    final String host = WebViewAdBlocker.extractHost(activeTab.currentUrl);
    if (host.isEmpty) {
      return;
    }

    final AppSettings current =
        ref.read(settingsProvider).value ?? const AppSettings();
    final List<String> nextAllowlist = WebViewAdBlocker.toggleAllowlistHost(
      current.adBlockAllowlist,
      host,
    );
    final bool nowAllowlisted = WebViewAdBlocker.isUrlAllowlisted(
      activeTab.currentUrl,
      nextAllowlist,
    );
    final AppSettings updated = current.copyWith(
      adBlockAllowlist: nextAllowlist,
    );

    await ref.read(settingsProvider.notifier).updateSettings(updated);
    final InAppWebViewController? controller = _controllers[activeTab.id];
    if (controller != null) {
      await controller.setSettings(
        settings: _buildWebViewSettings(
          tab: activeTab,
          settingsOverride: updated,
        ),
      );
      await controller.reload();
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nowAllowlisted
                ? context.l10n.workbenchAdBlockSitePaused(host)
                : context.l10n.workbenchAdBlockSiteResumed(host),
          ),
        ),
      );
    }
  }

  /// 处理面板内触发的文件下载（携带当前域 Cookie 与标签生效 UA 拉取后通过系统分享/保存导出）
  Future<void> _handleDownload(
    DownloadStartRequest request, {
    required String tabId,
  }) async {
    if (_isDownloading) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.workbenchDownloading)),
        );
      }
      return;
    }

    setState(() {
      _isDownloading = true;
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.workbenchDownloading)),
      );
    }

    try {
      final WorkbenchTab? currentTab = ref
          .read(workbenchProvider)
          .findTabById(tabId);
      final AppSettings settings =
          ref.read(settingsProvider).value ?? const AppSettings();
      final String? activeUserAgent = currentTab != null
          ? _resolveTabUserAgent(currentTab, settings).userAgent
          : null;
      final WorkbenchDownloadService service = WorkbenchDownloadService(
        authRepository: ref.read(authRepositoryProvider),
      );
      final SavedDownloadFile? saved = await service.downloadToLocal(
        request,
        userAgent: activeUserAgent,
      );
      if (saved != null && mounted) {
        showSavedDownloadSnackBar(
          context: context,
          saved: saved,
          shareText: AppL10n.current.workbenchExportShareText(
            saved.displayName,
          ),
        );
      }
    } catch (error) {
      AppLogger.warn(
        modulePath: 'features/workbench',
        className: '_WorkbenchPageState',
        methodName: '_handleDownload',
        message: 'WebView download failed.',
        params: <String, Object?>{'error': error.toString()},
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.workbenchDownloadFailed('$error')),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isDownloading = false;
        });
      }
    }
  }

  /// 页面加载完成后刷新标签元信息，若涉及认证门户则同步刷新会话状态
  Future<void> _onPageLoaded({
    required String tabId,
    required InAppWebViewController controller,
    required WebUri? url,
  }) async {
    final bool canBack = await controller.canGoBack();
    final bool canForward = await controller.canGoForward();
    final String? pageTitle = await controller.getTitle();
    if (!mounted) {
      return;
    }

    final WorkbenchTab? latestTab = ref
        .read(workbenchProvider)
        .findTabById(tabId);
    if (latestTab == null) {
      return;
    }

    ref
        .read(workbenchProvider.notifier)
        .updateTabMeta(
          tabId: tabId,
          title: (pageTitle != null && pageTitle.trim().isNotEmpty)
              ? pageTitle.trim()
              : latestTab.title,
          currentUrl: url?.toString() ?? latestTab.currentUrl,
          canGoBack: canBack,
          canGoForward: canForward,
        );

    if (latestTab.forceDarkMode) {
      await WebViewForceDark.apply(controller, enabled: true);
    }
    if (!mounted) {
      return;
    }

    final String loadedUrl = url?.toString() ?? latestTab.currentUrl;
    final AppSettings currentSettings =
        ref.read(settingsProvider).value ?? const AppSettings();
    await WebViewAdBlocker.applyCosmeticCss(
      controller,
      enabled: currentSettings.adBlockEnabled,
      currentUrl: loadedUrl,
      allowlistHosts: currentSettings.adBlockAllowlist,
    );
    if (!mounted) {
      return;
    }

    final List<ServerCategory>? categories = ref
        .read(catalogProvider)
        .value
        ?.categories;
    if (categories == null) {
      return;
    }

    // 登录认证页或完成回跳后刷新对应分类的会话状态
    for (final ServerCategory cat in categories) {
      final bool matchedCategory =
          cat.id == latestTab.authCategoryId ||
          UrlUtils.isSameOrigin(loadedUrl, cat.authPortalUrl);
      if (matchedCategory) {
        await ref.read(authSessionsProvider.notifier).checkCategory(cat);
        if (!mounted) {
          return;
        }
      }
    }
  }

  /// 更新指定标签的历史导航状态
  Future<void> _onVisitedHistoryUpdated({
    required String tabId,
    required InAppWebViewController controller,
    required WebUri? url,
  }) async {
    final bool canBack = await controller.canGoBack();
    final bool canForward = await controller.canGoForward();
    if (!mounted) {
      return;
    }

    final WorkbenchTab? latestTab = ref
        .read(workbenchProvider)
        .findTabById(tabId);
    if (latestTab == null) {
      return;
    }

    ref
        .read(workbenchProvider.notifier)
        .updateTabMeta(
          tabId: tabId,
          currentUrl: url?.toString() ?? latestTab.currentUrl,
          canGoBack: canBack,
          canGoForward: canForward,
        );
  }

  /// 处理系统返回手势：收起顶栏输入 → 网页历史后退 → 退出全屏 → 收起工作台至悬浮胶囊保活
  Future<void> _handleSystemBack(WorkbenchState state) async {
    if (_isEditingUrl) {
      _closeAddressEditor();
      return;
    }

    if (_isFinding) {
      await _closeFindBar(state.activeTabId);
      return;
    }

    final InAppWebViewController? controller = _activeController(state);
    if (controller != null && await controller.canGoBack()) {
      await controller.goBack();
      return;
    }

    if (state.isFullscreen) {
      ref.read(workbenchProvider.notifier).setFullscreen(false);
      return;
    }

    ref.read(workbenchProvider.notifier).minimize();
  }

  /// 弹出工具目标选择抽屉并在当前工作台标签内导航至目标诊断地址
  Future<void> _openToolTargetPicker(
    WorkbenchState state,
    WorkbenchTab activeTab,
  ) async {
    final WorkbenchToolTargetConfig? config = activeTab.toolTargetConfig;
    if (config == null) {
      return;
    }

    await showSavedNetworkTargetPicker(
      context,
      ref,
      allowedKinds: config.targetKinds,
      onSelected: (String host, int port) {
        final String targetUrl = config.targetUrlBuilder(host, port);
        final InAppWebViewController? controller = _controllers[activeTab.id];
        ref
            .read(workbenchProvider.notifier)
            .updateTabMeta(tabId: activeTab.id, currentUrl: targetUrl);
        controller?.loadUrl(
          urlRequest: URLRequest(url: WebUri(targetUrl)),
        );
      },
    );
  }

  /// 弹出内置浏览器底部工具面板并派发用户选择的操作
  Future<void> _openMenuSheet(
    WorkbenchState state,
    WorkbenchTab activeTab,
    AppSettings settings,
  ) async {
    final bool canToggleSiteAdBlock = WebViewAdBlocker.extractHost(
      activeTab.currentUrl,
    ).isNotEmpty;
    final bool isSiteAdBlockAllowlisted = WebViewAdBlocker.isUrlAllowlisted(
      activeTab.currentUrl,
      settings.adBlockAllowlist,
    );
    final String userAgentSummary = activeTab.hasUserAgentOverride
        ? WebViewUserAgent.resolvePresetLabel(
            activeTab.userAgentPresetOverride!,
            context.l10n,
          )
        : context.l10n.workbenchMenuUaDefaultShort;

    final String? action = await WorkbenchMenuSheet.show(
      context,
      activeTab: activeTab,
      userAgentSummary: userAgentSummary,
      showSiteAdBlock: settings.adBlockEnabled && canToggleSiteAdBlock,
      isSiteAdBlockAllowlisted: isSiteAdBlockAllowlisted,
    );
    if (action == null || !mounted) {
      return;
    }

    await _handleMenuAction(action, state, activeTab);
  }

  /// 处理底部工具面板项点击
  Future<void> _handleMenuAction(
    String action,
    WorkbenchState state,
    WorkbenchTab activeTab,
  ) async {
    if (action == 'fullscreen') {
      ref.read(workbenchProvider.notifier).toggleFullscreen();
    } else if (action == 'desktop') {
      await _toggleDesktopMode(activeTab);
    } else if (action == 'user_agent') {
      await _editCurrentTabUserAgent(activeTab);
    } else if (action == 'find') {
      setState(() {
        _isEditingUrl = false;
        _editingTabId = null;
        _isFinding = true;
      });
    } else if (action == 'force_dark') {
      await _toggleForceDarkMode(activeTab);
    } else if (action == 'toggle_adblock') {
      await _toggleCurrentSiteAdBlock(activeTab);
    } else if (action == 'copy') {
      await Clipboard.setData(ClipboardData(text: activeTab.currentUrl));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.workbenchUrlCopied)),
        );
      }
    } else if (action == 'external') {
      await UrlUtils.launchExternalUrl(context, activeTab.currentUrl);
    } else if (action == 'clear_site_data') {
      await _clearCurrentSiteData(state, activeTab);
    } else if (action == 'close_current') {
      ref.read(workbenchProvider.notifier).closeTab(activeTab.id);
    }
  }

  /// 收到认证门户登录成功广播时，自动重载仍停在认证拦截页的业务服务标签
  Future<void> _reloadAuthBlockedTabs(String portalUrl) async {
    final WorkbenchState state = ref.read(workbenchProvider);
    for (final WorkbenchTab tab in state.tabs) {
      final bool isPortalItself = UrlUtils.isSameOrigin(
        tab.initialUrl,
        portalUrl,
      );
      if (isPortalItself) {
        continue;
      }

      final bool stuckAtPortal = UrlUtils.isSameOrigin(
        tab.currentUrl,
        portalUrl,
      );
      if (!stuckAtPortal) {
        continue;
      }

      final InAppWebViewController? controller = _controllers[tab.id];
      if (controller != null) {
        await controller.loadUrl(
          urlRequest: URLRequest(url: WebUri(tab.initialUrl)),
        );
      } else {
        _pendingNavigationUrls[tab.id] = tab.initialUrl;
      }
    }
  }

  /// 清理已关闭标签对应的控制器映射并在帧末安全释放过期进度通知器与原生保活实例
  void _pruneClosedTabResources(List<WorkbenchTab> activeTabs) {
    final Set<String> aliveIds = activeTabs
        .map((WorkbenchTab t) => t.id)
        .toSet();
    _controllers.removeWhere((String key, _) => !aliveIds.contains(key));
    _findControllers.removeWhere((String key, _) => !aliveIds.contains(key));
    _pendingNavigationUrls.removeWhere(
      (String key, _) => !aliveIds.contains(key),
    );
    _pendingSettingsSyncTabs.removeWhere(
      (String key) => !aliveIds.contains(key),
    );

    // 先从映射表摘除过期进度通知器与保活句柄，待当前帧子树卸载完成后统一释放
    final List<ValueNotifier<double>> toDisposeNotifiers =
        <ValueNotifier<double>>[];
    final List<String> staleProgressIds = _progressNotifiers.keys
        .where((String key) => !aliveIds.contains(key))
        .toList();
    for (final String staleId in staleProgressIds) {
      final ValueNotifier<double>? removed = _progressNotifiers.remove(staleId);
      if (removed != null) {
        toDisposeNotifiers.add(removed);
      }
    }

    final List<InAppWebViewKeepAlive> toDisposeKeepAlives =
        <InAppWebViewKeepAlive>[];
    final List<String> staleKeepAliveIds = _keepAlives.keys
        .where((String key) => !aliveIds.contains(key))
        .toList();
    for (final String staleId in staleKeepAliveIds) {
      final InAppWebViewKeepAlive? removed = _keepAlives.remove(staleId);
      if (removed != null) {
        toDisposeKeepAlives.add(removed);
      }
    }

    if (toDisposeNotifiers.isNotEmpty || toDisposeKeepAlives.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final ValueNotifier<double> notifier in toDisposeNotifiers) {
          notifier.dispose();
        }
        for (final InAppWebViewKeepAlive keepAlive in toDisposeKeepAlives) {
          _disposeKeepAliveSafely(keepAlive);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthAuthenticatedEvent?>(authAuthenticatedEventProvider, (
      AuthAuthenticatedEvent? prev,
      AuthAuthenticatedEvent? next,
    ) {
      if (next != null && next.revision != prev?.revision) {
        _reloadAuthBlockedTabs(next.portalUrl);
      }
    });

    ref.listen<WorkbenchState>(workbenchProvider, (
      WorkbenchState? prev,
      WorkbenchState next,
    ) {
      final String? prevVisibleTabId = (prev != null && prev.isVisible)
          ? prev.activeTabId
          : null;
      final String? nextVisibleTabId = next.isVisible ? next.activeTabId : null;

      // 在离屏或切标签前先清理页内查找高亮，再暂停即将卸载的 WebView
      if (_isFinding &&
          (!next.isVisible || next.activeTabId != prev?.activeTabId)) {
        _closeFindBar(prev?.activeTabId);
      }
      if (prevVisibleTabId != null && prevVisibleTabId != nextVisibleTabId) {
        _pauseAndDetachController(prevVisibleTabId);
      }
      _pruneClosedTabResources(next.tabs);

      // 工作台收起、切入全屏或切换标签时复位顶栏地址编辑状态
      if (_isEditingUrl &&
          (!next.isVisible ||
              next.isFullscreen ||
              next.activeTabId != _editingTabId)) {
        _urlFocusNode.unfocus();
        setState(() {
          _isEditingUrl = false;
          _editingTabId = null;
        });
      }

      // 复用已有标签并跳转新地址时：活动态直接加载，离屏态暂存待挂载后执行
      final WorkbenchNavigationRequest? pendingNav = next.pendingNavigation;
      if (pendingNav != null &&
          pendingNav.revision != prev?.pendingNavigation?.revision) {
        final InAppWebViewController? activeController =
            pendingNav.tabId == nextVisibleTabId
            ? _controllers[pendingNav.tabId]
            : null;
        if (activeController != null) {
          activeController.loadUrl(
            urlRequest: URLRequest(url: WebUri(pendingNav.url)),
          );
        } else {
          _pendingNavigationUrls[pendingNav.tabId] = pendingNav.url;
        }
      }
    });

    ref.listen<AsyncValue<AppSettings>>(settingsProvider, (
      AsyncValue<AppSettings>? prev,
      AsyncValue<AppSettings> next,
    ) {
      final AppSettings? prevSettings = prev?.value;
      final AppSettings? nextSettings = next.value;
      if (nextSettings == null) {
        return;
      }

      final bool adBlockChanged =
          prevSettings == null ||
          prevSettings.adBlockEnabled != nextSettings.adBlockEnabled ||
          prevSettings.adBlockAllowlist.join(',') !=
              nextSettings.adBlockAllowlist.join(',');
      final bool userAgentChanged =
          prevSettings == null ||
          prevSettings.browserUserAgentPreset !=
              nextSettings.browserUserAgentPreset ||
          prevSettings.browserCustomUserAgent !=
              nextSettings.browserCustomUserAgent;
      if (adBlockChanged || userAgentChanged) {
        _syncBrowserSettingsForOpenTabs(
          nextSettings,
          adBlockChanged: adBlockChanged,
        );
      }
    });

    final WorkbenchState state = ref.watch(workbenchProvider);
    final AppSettings settings =
        ref.watch(settingsProvider).value ?? const AppSettings();
    final WorkbenchTab? activeTab = state.activeTab;

    if (!state.isVisible || activeTab == null) {
      return const SizedBox.shrink();
    }

    final String activeTabId = activeTab.id;

    // 工作台浮层展开时由工作台优先处理返回：依次退输入条、退网页历史、退全屏，最后收起至悬浮胶囊
    final bool interceptBack = state.isVisible;
    final bool isCurrentRoute = ModalRoute.of(context)?.isCurrent ?? true;
    final EdgeInsets viewPadding = MediaQuery.viewPaddingOf(context);
    final bool showBottomBar = !state.isFullscreen;
    final double baseBottomInset = showBottomBar
        ? WorkbenchBottomBar.barHeight + viewPadding.bottom
        : viewPadding.bottom;
    final bool avoidKeyboardForWebView =
        isCurrentRoute && !_isEditingUrl && !_isFinding;

    return PopScope(
      canPop: !interceptBack,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop && interceptBack) {
          _handleSystemBack(state);
        }
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: Padding(
          padding: EdgeInsets.only(
            top: viewPadding.top,
            left: viewPadding.left,
            right: viewPadding.right,
          ),
          child: Stack(
            children: <Widget>[
              Column(
                children: <Widget>[
                  if (!state.isFullscreen)
                    _isEditingUrl
                        ? WorkbenchAddressBar(
                            controller: _urlController,
                            focusNode: _urlFocusNode,
                            onCancel: _closeAddressEditor,
                            onSubmit: () => _submitAddressEditor(state),
                          )
                        : WorkbenchTopBar(
                            activeTab: activeTab,
                            onMinimize: () {
                              ref.read(workbenchProvider.notifier).minimize();
                            },
                            onEditUrl: () => _openAddressEditor(activeTab),
                            onReload: () => _activeController(state)?.reload(),
                            onPickTarget: activeTab.toolTargetConfig != null
                                ? () => _openToolTargetPicker(state, activeTab)
                                : null,
                          ),
                  if (_isFinding && !state.isFullscreen)
                    WorkbenchFindBar(
                      controller: _findController,
                      activeMatchOrdinal: _activeMatchOrdinal,
                      totalMatches: _totalMatches,
                      onQueryChanged: (String query) {
                        final FindInteractionController? finder =
                            _findControllers[activeTab.id];
                        if (query.isEmpty) {
                          finder?.clearMatches();
                          setState(() {
                            _activeMatchOrdinal = 0;
                            _totalMatches = 0;
                          });
                        } else {
                          finder?.findAll(find: query);
                        }
                      },
                      onFindPrevious: () {
                        _findControllers[activeTab.id]?.findNext(
                          forward: false,
                        );
                      },
                      onFindNext: () {
                        _findControllers[activeTab.id]?.findNext(forward: true);
                      },
                      onClose: () => _closeFindBar(activeTab.id),
                    ),
                  ValueListenableBuilder<double>(
                    valueListenable: _ensureProgressNotifier(activeTab.id),
                    builder: (BuildContext _, double progress, Widget? _) {
                      if (progress <= 0.0 || progress >= 1.0) {
                        return const SizedBox.shrink();
                      }

                      return LinearProgressIndicator(
                        value: progress,
                        minHeight: 2,
                      );
                    },
                  ),
                  Expanded(
                    child: _WorkbenchWebViewInsetFrame(
                      baseBottomInset: baseBottomInset,
                      avoidKeyboard: avoidKeyboardForWebView,
                      child: InAppWebView(
                        key: ValueKey<String>(activeTabId),
                        keepAlive: _ensureKeepAlive(activeTabId),
                        initialUrlRequest: URLRequest(
                          url: WebUri(activeTab.currentUrl),
                        ),
                        findInteractionController: _ensureFindController(
                          activeTabId,
                        ),
                        initialSettings: _buildWebViewSettings(tab: activeTab),
                        onWebViewCreated: (InAppWebViewController controller) {
                          _handleWebViewCreated(activeTabId, controller);
                        },
                        shouldOverrideUrlLoading:
                            (
                              InAppWebViewController controller,
                              NavigationAction navigationAction,
                            ) async {
                              final WebUri? targetUri =
                                  navigationAction.request.url;
                              if (targetUri == null) {
                                return NavigationActionPolicy.ALLOW;
                              }

                              final String scheme = targetUri.scheme
                                  .toLowerCase();
                              const Set<String> allowedWebSchemes = <String>{
                                'http',
                                'https',
                                'about',
                                'data',
                                'blob',
                              };
                              if (allowedWebSchemes.contains(scheme)) {
                                return NavigationActionPolicy.ALLOW;
                              }

                              if (navigationAction.isForMainFrame &&
                                  navigationAction.hasGesture != false &&
                                  mounted) {
                                await UrlUtils.launchExternalUrl(
                                  context,
                                  targetUri.toString(),
                                );
                              }

                              return NavigationActionPolicy.CANCEL;
                            },
                        onProgressChanged:
                            (InAppWebViewController controller, int progress) {
                              _ensureProgressNotifier(activeTabId).value =
                                  progress / 100.0;
                            },
                        onPageCommitVisible:
                            (InAppWebViewController controller, WebUri? url) {
                              final AppSettings latestSettings =
                                  ref.read(settingsProvider).value ??
                                  const AppSettings();
                              final WorkbenchTab? latestTab = ref
                                  .read(workbenchProvider)
                                  .findTabById(activeTabId);
                              WebViewAdBlocker.applyCosmeticCss(
                                controller,
                                enabled: latestSettings.adBlockEnabled,
                                currentUrl:
                                    url?.toString() ??
                                    latestTab?.currentUrl ??
                                    activeTab.currentUrl,
                                allowlistHosts: latestSettings.adBlockAllowlist,
                              );
                            },
                        onLoadStop:
                            (InAppWebViewController controller, WebUri? url) {
                              _ensureProgressNotifier(activeTabId).value = 1.0;
                              _onPageLoaded(
                                tabId: activeTabId,
                                controller: controller,
                                url: url,
                              );
                            },
                        onUpdateVisitedHistory:
                            (
                              InAppWebViewController controller,
                              WebUri? url,
                              bool? isReload,
                            ) {
                              _onVisitedHistoryUpdated(
                                tabId: activeTabId,
                                controller: controller,
                                url: url,
                              );
                            },
                        onDownloadStarting:
                            (
                              InAppWebViewController controller,
                              DownloadStartRequest downloadRequest,
                            ) async {
                              await _handleDownload(
                                downloadRequest,
                                tabId: activeTabId,
                              );
                              return null;
                            },
                      ),
                    ),
                  ),
                ],
              ),
              if (showBottomBar)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: WorkbenchBottomBar(
                    tabCount: state.tabs.length,
                    activeTab: activeTab,
                    onBack: () => _activeController(state)?.goBack(),
                    onForward: () => _activeController(state)?.goForward(),
                    onOpenMenu: () =>
                        _openMenuSheet(state, activeTab, settings),
                    onOpenTabSwitcher: () => TabSwitcherSheet.show(context),
                    onHome: () => _activeController(state)?.loadUrl(
                      urlRequest: URLRequest(
                        url: WebUri(activeTab.effectiveHomeUrl),
                      ),
                    ),
                  ),
                ),
              // 地址栏展开时拦截其下方任意区域点击，立即收起输入法并退出编辑态且避免误触网页内容
              if (_isEditingUrl && !state.isFullscreen)
                Positioned(
                  top: WorkbenchAddressBar.barHeight,
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (_) => _closeAddressEditor(),
                  ),
                ),
              if (state.isFullscreen)
                Positioned(
                  right: 12,
                  bottom: 12 + viewPadding.bottom,
                  child: _WorkbenchFullscreenCapsuleSlot(
                    tabCount: state.tabs.length,
                    onOpenSwitcher: () => TabSwitcherSheet.show(context),
                    onExitFullscreen: () {
                      ref.read(workbenchProvider.notifier).setFullscreen(false);
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 工作台 WebView 局部键盘避让容器
///
/// Android 11+ 上仅监听 [ImeInsetsChannel.committedInsetPx]，在输入法收起首帧与弹出到位时单次调整底边距，
/// 避免 TLHC `InAppWebView` 逐帧 `resize` 拖垮 120Hz 帧率；低版本 Android 或非 Android 平台回退至 `viewInsets`。
class _WorkbenchWebViewInsetFrame extends StatelessWidget {
  /// 构造工作台 WebView 局部键盘避让容器
  const _WorkbenchWebViewInsetFrame({
    required this.baseBottomInset,
    required this.avoidKeyboard,
    required this.child,
  });

  /// 无键盘时的基准底部预留高度（含底部导航栏或系统手势安全区）
  final double baseBottomInset;

  /// 是否避让网页内输入框对应的软键盘（顶栏输入或上层弹窗活跃时为 `false`）
  final bool avoidKeyboard;

  /// 承载当前激活标签页的 WebView 子树
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // 始终保持固定子树层级，避免 avoidKeyboard 或原生通道就绪状态切换时卸载重建 InAppWebView 闪白
    return ValueListenableBuilder<bool>(
      valueListenable: ImeInsetsChannel.supportsNativeAnimation,
      child: child,
      builder: (BuildContext outerContext, bool useNative, Widget? webView) {
        final double devicePixelRatio = MediaQuery.devicePixelRatioOf(
          outerContext,
        );
        return ValueListenableBuilder<double>(
          valueListenable: ImeInsetsChannel.committedInsetPx,
          child: webView,
          builder: (BuildContext innerContext, double insetPx, Widget? stable) {
            final double keyboardInset;
            if (!avoidKeyboard) {
              keyboardInset = 0.0;
            } else if (useNative) {
              keyboardInset = devicePixelRatio > 0
                  ? insetPx / devicePixelRatio
                  : 0.0;
            } else {
              keyboardInset = MediaQuery.viewInsetsOf(innerContext).bottom;
            }

            return Padding(
              padding: EdgeInsets.only(
                bottom: math.max(baseBottomInset, keyboardInset),
              ),
              child: stable,
            );
          },
        );
      },
    );
  }
}

/// 全屏模式悬浮胶囊键盘联动槽位
///
/// 在软键盘展开时局部隐藏胶囊，并复用原生非对称输入法提交态避免动画期间高频重建。
class _WorkbenchFullscreenCapsuleSlot extends StatelessWidget {
  /// 构造全屏模式悬浮胶囊键盘联动槽位
  const _WorkbenchFullscreenCapsuleSlot({
    required this.tabCount,
    required this.onOpenSwitcher,
    required this.onExitFullscreen,
  });

  /// 当前已打开标签数量
  final int tabCount;

  /// 弹出多标签切换抽屉回调
  final VoidCallback onOpenSwitcher;

  /// 退出沉浸全屏模式回调
  final VoidCallback onExitFullscreen;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ImeInsetsChannel.supportsNativeAnimation,
      builder: (BuildContext innerContext, bool useNative, Widget? _) {
        if (!useNative) {
          if (MediaQuery.viewInsetsOf(innerContext).bottom > 0) {
            return const SizedBox.shrink();
          }

          return FullscreenMiniCapsule(
            count: tabCount,
            onOpenSwitcher: onOpenSwitcher,
            onExitFullscreen: onExitFullscreen,
          );
        }

        return ValueListenableBuilder<double>(
          valueListenable: ImeInsetsChannel.committedInsetPx,
          builder: (BuildContext _, double insetPx, Widget? _) {
            if (insetPx > 0) {
              return const SizedBox.shrink();
            }

            return FullscreenMiniCapsule(
              count: tabCount,
              onOpenSwitcher: onOpenSwitcher,
              onExitFullscreen: onExitFullscreen,
            );
          },
        );
      },
    );
  }
}
