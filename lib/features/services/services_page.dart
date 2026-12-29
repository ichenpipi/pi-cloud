import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/service_launch_helper.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/widgets/app_popup_menu.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../data/models/auth_session_state.dart';
import '../../data/models/probe_result.dart';
import '../../data/models/registered_domain.dart';
import '../../data/models/server_category.dart';
import '../../data/models/service_item.dart';
import '../../data/repositories/catalog_repository.dart';
import '../auth/auth_category_session_sheet.dart';
import '../auth/authelia_login_sheet.dart';
import '../domains/domain_editor_sheet.dart';
import '../domains/domains_tab_view.dart';
import '../tools/network_tools_page.dart';
import '../tools/widgets/tools_manage_sheet.dart';
import 'category_editor_sheet.dart';
import 'service_editor_sheet.dart';
import 'widgets/services_catalog_tab_view.dart';

/// 一级主页面：服务器分类、域名资产与网络诊断工具总览
///
/// 顶部提供「服务」「域名」「工具」三标签切换与统一顶栏实时搜索：服务标签提供分类自定义、
/// 服务增删改排、快捷置顶、并发检测、TLS 证书剩余天数提示与登录会话管理；域名标签独立维护
/// 域名资产；工具标签集中承载本地与在线网络诊断工具箱。
class ServicesPage extends ConsumerStatefulWidget {
  /// 构造服务、域名与工具主页面
  const ServicesPage({super.key});

  @override
  ConsumerState<ServicesPage> createState() => _ServicesPageState();
}

/// 服务、域名与工具主页面状态类
class _ServicesPageState extends ConsumerState<ServicesPage>
    with SingleTickerProviderStateMixin {
  /// 顶部分段标签控制器（`0`: 服务目录，`1`: 域名资产，`2`: 网络诊断工具）
  late final TabController _tabController;

  /// 搜索框文本控制器
  final TextEditingController _searchController = TextEditingController();

  /// 当前激活的顶部标签索引
  int _activeTabIndex = 0;

  /// 搜索关键词
  String _searchQuery = '';

  /// 是否展开顶部搜索框
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(_syncActiveTabIndex);
    _tabController.animation?.addListener(_syncActiveTabIndex);
  }

  @override
  void dispose() {
    _tabController.animation?.removeListener(_syncActiveTabIndex);
    _tabController.removeListener(_syncActiveTabIndex);
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  /// 同步顶部「服务 / 域名 / 工具」激活索引并清理跨标签搜索词
  ///
  /// 点击页签时直接响应目标索引（避免跨页点击途中闪烁中间页），水平滑动时跟随
  /// `TabController.animation` 过半阈值即时刷新标题与顶栏操作，不等翻页动画完全停稳。
  void _syncActiveTabIndex() {
    // 计算点击跳转或手势滑动过半后的目标标签索引
    final Animation<double>? animation = _tabController.animation;
    final int nextIndex =
        (_tabController.indexIsChanging || animation == null)
        ? _tabController.index
        : animation.value.round().clamp(0, _tabController.length - 1);
    if (nextIndex == _activeTabIndex) {
      return;
    }

    // 切换激活标签并清空跨标签残留的搜索输入
    setState(() {
      _activeTabIndex = nextIndex;
      if (_searchQuery.isNotEmpty || _searchController.text.isNotEmpty) {
        _searchQuery = '';
        _searchController.clear();
      }
    });
  }

  /// 弹出登记域名抽屉并落盘
  Future<void> _handleAddDomain() async {
    final List<RegisteredDomain> existing =
        ref.read(domainsProvider).value ?? const <RegisteredDomain>[];
    final Set<String> existingSet = existing
        .map((RegisteredDomain item) => item.domain)
        .toSet();
    final DomainFormResult? result = await DomainEditorSheet.show(
      context,
      existingDomains: existingSet,
    );
    if (result == null) {
      return;
    }

    final bool added = await ref
        .read(domainsProvider.notifier)
        .addDomain(
          domain: result.domain,
          note: result.note,
          registrar: result.registrar,
          dnsProvider: result.dnsProvider,
          expiresAt: result.expiresAt,
        );
    if (!added && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.domainsDuplicateExists)),
      );
    }
  }

  /// 批量查询并更新全部已登记域名的注册商、DNS 服务商与到期日期
  Future<void> _handleRefreshAllDomains() async {
    final DomainBatchRefreshResult result = await ref
        .read(domainsProvider.notifier)
        .refreshAllFromRdap();
    if (!mounted || result.total == 0) {
      return;
    }

    final String message;
    if (result.failed == 0) {
      message = context.l10n.domainsRefreshAllSuccess(result.succeeded);
    } else if (result.succeeded == 0) {
      message = context.l10n.domainsRefreshAllFailed(result.failed);
    } else {
      message = context.l10n.domainsRefreshAllPartial(
        result.succeeded,
        result.failed,
      );
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  /// 打开服务（根据条目偏好路由到内置工作台或外部浏览器）
  Future<void> _openService(
    ServiceItem service,
    ServerCategory category,
  ) {
    return ServiceLaunchHelper.openService(
      context,
      ref,
      service: service,
      category: category,
    );
  }

  /// 弹出指定分类的原生登录与指纹续期弹窗
  Future<void> _openAuthPortal(ServerCategory category) async {
    final String? portalUrl = category.authPortalUrl;
    if (portalUrl == null || portalUrl.isEmpty) {
      return;
    }

    await AutheliaLoginSheet.show(
      context,
      category: category,
      portalUrl: portalUrl,
    );
  }

  /// 弹出指定分类的登录会话详情与操作抽屉
  Future<void> _openCategorySessionSheet(ServerCategory category) async {
    final String? portalUrl = category.authPortalUrl;
    if (portalUrl == null || portalUrl.isEmpty) {
      return;
    }

    final AuthCategorySessionAction? action =
        await AuthCategorySessionSheet.show(
          context,
          category: category,
          portalUrl: portalUrl,
        );
    if (!mounted || action == null) {
      return;
    }

    if (action == AuthCategorySessionAction.relogin) {
      await _openAuthPortal(category);
    } else if (action == AuthCategorySessionAction.logout) {
      await _logoutAuthPortal(category);
    }
  }

  /// 注销指定分类的登录会话
  Future<void> _logoutAuthPortal(ServerCategory category) async {
    final String? portalUrl = category.authPortalUrl;
    if (portalUrl == null || portalUrl.isEmpty) {
      return;
    }

    await ref.read(authSessionsProvider.notifier).logoutCategory(category);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.authLoggedOutCategory(category.name)),
        ),
      );
    }
  }

  /// 弹出新建分类弹窗并落盘
  Future<void> _handleAddCategory() async {
    final List<ServerCategory> existingCategories =
        ref.read(catalogProvider).value?.categories ?? const <ServerCategory>[];
    final CategoryFormResult? result = await CategoryEditorSheet.show(
      context,
      existingCategories: existingCategories,
    );
    if (result == null) {
      return;
    }

    try {
      await ref
          .read(catalogProvider.notifier)
          .addCategory(
            name: result.name,
            badge: result.badge,
            colorValue: result.colorValue,
            authPortalUrl: result.authPortalUrl,
            note: result.note,
          );
    } on FormatException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  /// 弹出编辑分类弹窗并更新
  Future<void> _handleEditCategory(ServerCategory category) async {
    final List<ServerCategory> existingCategories =
        ref.read(catalogProvider).value?.categories ?? const <ServerCategory>[];
    final CategoryFormResult? result = await CategoryEditorSheet.show(
      context,
      initial: category,
      existingCategories: existingCategories,
    );
    if (result == null) {
      return;
    }

    try {
      await ref
          .read(catalogProvider.notifier)
          .updateCategory(
            category.copyWith(
              name: result.name,
              badge: result.badge,
              colorValue: result.colorValue,
              authPortalUrl: result.authPortalUrl,
              clearAuthPortalUrl: result.authPortalUrl == null,
              note: result.note,
            ),
          );
    } on FormatException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  /// 二次确认后删除分类及其全部服务
  Future<void> _handleDeleteCategory(ServerCategory category) async {
    final bool confirmed = await showDestructiveConfirmDialog(
      context: context,
      title: context.l10n.servicesDeleteCategoryTitle,
      content: context.l10n.servicesDeleteCategoryContent(category.name),
      confirmLabel: context.l10n.commonDelete,
    );
    if (confirmed) {
      await ref.read(catalogProvider.notifier).deleteCategory(category.id);
    }
  }

  /// 二次确认后删除单条服务
  Future<void> _handleDeleteService(ServiceItem service) async {
    final bool confirmed = await showDestructiveConfirmDialog(
      context: context,
      title: context.l10n.servicesDeleteServiceTitle,
      content: context.l10n.servicesDeleteServiceContent(service.name),
      confirmLabel: context.l10n.commonDelete,
    );
    if (confirmed) {
      await ref.read(catalogProvider.notifier).deleteService(service.id);
    }
  }

  /// 弹出新建服务弹窗
  Future<void> _handleAddService(
    List<ServerCategory> categories, {
    String? presetCategoryId,
  }) async {
    if (categories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.servicesCreateCategoryFirst)),
      );
      return;
    }

    final ServiceFormResult? result = await ServiceEditorSheet.show(
      context,
      categories: categories,
      initialCategoryId: presetCategoryId,
    );
    if (result == null) {
      return;
    }

    await ref
        .read(catalogProvider.notifier)
        .addService(
          categoryId: result.categoryId,
          name: result.name,
          url: result.url,
          note: result.note,
          iconKey: result.iconKey,
          pinned: result.pinned,
          openMode: result.openMode,
          preferDesktopMode: result.preferDesktopMode,
        );
  }

  /// 弹出编辑服务弹窗
  Future<void> _handleEditService(
    List<ServerCategory> categories,
    ServiceItem service,
  ) async {
    final ServiceFormResult? result = await ServiceEditorSheet.show(
      context,
      categories: categories,
      initialService: service,
    );
    if (result == null) {
      return;
    }

    await ref
        .read(catalogProvider.notifier)
        .updateService(
          service.copyWith(
            categoryId: result.categoryId,
            name: result.name,
            url: result.url,
            note: result.note,
            iconKey: result.iconKey,
            pinned: result.pinned,
            openMode: result.openMode,
            preferDesktopMode: result.preferDesktopMode,
          ),
        );
  }

  /// 下拉或点击按钮时并发执行全部服务检测与登录会话刷新
  Future<void> _refreshAll(CatalogData data) async {
    await Future.wait<void>(<Future<void>>[
      ref.read(probeResultsProvider.notifier).probeMany(data.services),
      ref.read(authSessionsProvider.notifier).checkAll(data.categories),
    ]);
  }

  /// 根据当前激活标签返回顶栏搜索输入框占位提示文本
  String _resolveSearchHint(BuildContext context) {
    if (_activeTabIndex == 0) {
      return context.l10n.servicesSearchHint;
    }
    if (_activeTabIndex == 1) {
      return context.l10n.domainsSearchHint;
    }

    return context.l10n.toolsSearchHint;
  }

  /// 根据当前激活标签返回顶栏搜索按钮悬浮提示文本
  String _resolveSearchTooltip(BuildContext context) {
    if (_activeTabIndex == 0) {
      return context.l10n.servicesSearchTooltip;
    }
    if (_activeTabIndex == 1) {
      return context.l10n.domainsSearchTooltip;
    }

    return context.l10n.toolsSearchTooltip;
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<CatalogData> catalogAsync = ref.watch(catalogProvider);
    final AsyncValue<List<RegisteredDomain>> domainsAsync = ref.watch(
      domainsProvider,
    );
    final Set<String> refreshingDomainIds = ref.watch(
      domainsRefreshingIdsProvider,
    );
    final Map<String, ProbeResult> probeMap = ref.watch(probeResultsProvider);
    final Map<String, AuthSessionState> authMap = ref.watch(
      authSessionsProvider,
    );

    final int currentNavIndex = ref.watch(navigationIndexProvider);
    final bool isWorkbenchVisible = ref.watch(
      workbenchProvider.select((WorkbenchState state) => state.isVisible),
    );
    final bool anyProbing = probeMap.values.any(
      (ProbeResult item) => item.healthStatus == ProbeHealthStatus.probing,
    );
    final bool hasDomains =
        (domainsAsync.value ?? const <RegisteredDomain>[]).isNotEmpty;
    final bool anyDomainRefreshing = refreshingDomainIds.isNotEmpty;
    final bool isFloatingMenuOpen = ref.watch(floatingDockMenuOpenProvider);
    final bool interceptBack =
        !isWorkbenchVisible &&
        !isFloatingMenuOpen &&
        currentNavIndex == AppTabIndex.services &&
        _isSearching;

    return PopScope(
      canPop: !interceptBack,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop && interceptBack) {
          ref.read(servicesSearchActiveProvider.notifier).setActive(false);
          _searchController.clear();
          setState(() {
            _isSearching = false;
            _searchQuery = '';
          });
        }
      },
      child: Scaffold(
      appBar: AppBar(
        title: _isSearching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: _resolveSearchHint(context),
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
                onChanged: (String value) {
                  setState(() {
                    _searchQuery = value.trim().toLowerCase();
                  });
                },
              )
            : Text(
                _activeTabIndex == 0
                    ? context.l10n.navServices
                    : (_activeTabIndex == 1
                          ? context.l10n.domainsTabTitle
                          : context.l10n.servicesTabTools),
              ),
        actions: <Widget>[
          IconButton(
            tooltip: _isSearching
                ? context.l10n.servicesCloseSearch
                : _resolveSearchTooltip(context),
            icon: Icon(
              _isSearching ? Icons.close_rounded : Icons.search_rounded,
              size: 23,
            ),
            onPressed: () {
              final bool nextSearching = !_isSearching;
              ref
                  .read(servicesSearchActiveProvider.notifier)
                  .setActive(nextSearching);
              setState(() {
                _isSearching = nextSearching;
                if (!nextSearching) {
                  _searchQuery = '';
                  _searchController.clear();
                }
              });
            },
          ),
          if (_activeTabIndex == 1)
            IconButton(
              tooltip: context.l10n.domainsRefreshAllTooltip,
              icon: anyDomainRefreshing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync_rounded, size: 22),
              onPressed: (anyDomainRefreshing || !hasDomains)
                  ? null
                  : _handleRefreshAllDomains,
            ),
          if (_activeTabIndex == 0)
            IconButton(
              tooltip: context.l10n.servicesProbeAllTooltip,
              icon: anyProbing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.radar_rounded, size: 21),
              onPressed: anyProbing
                  ? null
                  : () {
                      final CatalogData? data = catalogAsync.value;
                      if (data != null) {
                        _refreshAll(data);
                      }
                    },
            ),
          if (_activeTabIndex == 0)
            PopupMenuButton<String>(
              tooltip: context.l10n.commonAdd,
              icon: const Icon(Icons.add_circle_outline_rounded, size: 22),
              onSelected: (String action) {
                if (action == 'category') {
                  _handleAddCategory();
                } else if (action == 'service') {
                  final CatalogData? data = catalogAsync.value;
                  if (data != null) {
                    _handleAddService(data.categories);
                  }
                }
              },
              itemBuilder: (BuildContext menuContext) {
                return <PopupMenuEntry<String>>[
                  buildAppPopupMenuItem<String>(
                    value: 'category',
                    icon: Icons.create_new_folder_outlined,
                    label: menuContext.l10n.servicesNewCategory,
                  ),
                  buildAppPopupMenuItem<String>(
                    value: 'service',
                    icon: Icons.add_link_rounded,
                    label: menuContext.l10n.servicesAddService,
                  ),
                ];
              },
            )
          else if (_activeTabIndex == 1)
            IconButton(
              tooltip: context.l10n.domainsAddButton,
              icon: const Icon(Icons.add_circle_outline_rounded, size: 22),
              onPressed: _handleAddDomain,
            )
          else if (_activeTabIndex == 2) ...<Widget>[
            IconButton(
              tooltip: context.l10n.toolsManageTooltip,
              icon: const Icon(Icons.tune_rounded, size: 22),
              onPressed: () => ToolsManageSheet.show(context),
            ),
            IconButton(
              tooltip: context.l10n.toolsAddCustomTooltip,
              icon: const Icon(Icons.add_circle_outline_rounded, size: 22),
              onPressed: () => showAddCustomToolFlow(context, ref),
            ),
          ],
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(40),
          child: TabBar(
            controller: _tabController,
            dividerColor: Theme.of(
              context,
            ).colorScheme.outlineVariant.withValues(alpha: 0.45),
            tabs: <Widget>[
              Tab(height: 38, text: context.l10n.navServices),
              Tab(height: 38, text: context.l10n.domainsTabTitle),
              Tab(height: 38, text: context.l10n.servicesTabTools),
            ],
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: <Widget>[
          ServicesCatalogTabView(
            catalogAsync: catalogAsync,
            probeMap: probeMap,
            authMap: authMap,
            searchQuery: _activeTabIndex == 0 ? _searchQuery : '',
            onRefreshAll: _refreshAll,
            onAddCategory: _handleAddCategory,
            onEditCategory: _handleEditCategory,
            onDeleteCategory: _handleDeleteCategory,
            onAddService: _handleAddService,
            onEditService: _handleEditService,
            onDeleteService: _handleDeleteService,
            onOpenService: _openService,
            onOpenAuthPortal: _openAuthPortal,
            onManageAuthSession: _openCategorySessionSheet,
            onLogoutAuthPortal: _logoutAuthPortal,
          ),
          DomainsTabView(
            searchQuery: _activeTabIndex == 1 ? _searchQuery : '',
            onAddDomain: _handleAddDomain,
            onExtractDomains: () => showExtractDomainsSheet(context, ref),
          ),
          NetworkToolsTabView(
            searchQuery: _activeTabIndex == 2 ? _searchQuery : '',
          ),
        ],
      ),
      ),
    );
  }
}
