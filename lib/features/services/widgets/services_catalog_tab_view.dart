import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/profile_import_helper.dart';
import '../../../app/providers.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/widgets/reorderable_helpers.dart';
import '../../../data/models/auth_session_state.dart';
import '../../../data/models/probe_result.dart';
import '../../../data/models/server_category.dart';
import '../../../data/models/service_item.dart';
import '../../../data/presets/default_catalog.dart';
import '../../../data/repositories/catalog_repository.dart';
import 'category_section_card.dart';

/// 服务页「服务」标签内容主体（分类目录、置顶快捷横条、搜索过滤与拖拽排序）
class ServicesCatalogTabView extends ConsumerStatefulWidget {
  /// 构造服务目录标签视图
  const ServicesCatalogTabView({
    super.key,
    required this.catalogAsync,
    required this.probeMap,
    required this.authMap,
    required this.searchQuery,
    required this.onRefreshAll,
    required this.onAddCategory,
    required this.onEditCategory,
    required this.onDeleteCategory,
    required this.onAddService,
    required this.onEditService,
    required this.onDeleteService,
    required this.onOpenService,
    required this.onOpenAuthPortal,
    required this.onManageAuthSession,
    required this.onLogoutAuthPortal,
  });

  /// 异步服务目录快照
  final AsyncValue<CatalogData> catalogAsync;

  /// 服务可用性探测结果映射
  final Map<String, ProbeResult> probeMap;

  /// 分类认证会话状态映射
  final Map<String, AuthSessionState> authMap;

  /// 当前顶栏搜索词（可含首尾空白与大写字母，内部自动规范化）
  final String searchQuery;

  /// 下拉刷新全部服务探测与登录态的回调
  final Future<void> Function(CatalogData data) onRefreshAll;

  /// 新建分类回调
  final VoidCallback onAddCategory;

  /// 编辑分类回调
  final ValueChanged<ServerCategory> onEditCategory;

  /// 删除分类回调
  final ValueChanged<ServerCategory> onDeleteCategory;

  /// 新建服务回调
  final void Function(List<ServerCategory> categories, {String? presetCategoryId})
  onAddService;

  /// 编辑服务回调
  final void Function(List<ServerCategory> categories, ServiceItem service)
  onEditService;

  /// 删除服务回调
  final ValueChanged<ServiceItem> onDeleteService;

  /// 点击服务打开回调
  final void Function(ServiceItem service, ServerCategory category)
  onOpenService;

  /// 打开分类认证登录页回调
  final ValueChanged<ServerCategory> onOpenAuthPortal;

  /// 管理分类登录会话回调
  final ValueChanged<ServerCategory> onManageAuthSession;

  /// 注销分类登录会话回调
  final ValueChanged<ServerCategory> onLogoutAuthPortal;

  @override
  ConsumerState<ServicesCatalogTabView> createState() =>
      _ServicesCatalogTabViewState();
}

/// 服务目录标签视图状态类
class _ServicesCatalogTabViewState
    extends ConsumerState<ServicesCatalogTabView> {
  /// 是否已触发过首屏登录会话检测
  bool _initialAuthChecked = false;

  /// 服务目录列表滚动控制器（用于跨分类拖拽时的边缘自动滚动）
  final ScrollController _catalogScrollController = ScrollController();

  /// 服务目录滚动容器定位键（用于读取视口上下边界）
  final GlobalKey _catalogListKey = GlobalKey();

  /// 跨分类拖拽边缘自动滚动控制器
  late final ReorderEdgeAutoScroller _edgeAutoScroller;

  @override
  void initState() {
    super.initState();
    _edgeAutoScroller = ReorderEdgeAutoScroller(
      scrollController: _catalogScrollController,
      viewportKey: _catalogListKey,
      edgeThreshold: 76,
    );
  }

  @override
  void dispose() {
    _edgeAutoScroller.dispose();
    _catalogScrollController.dispose();
    super.dispose();
  }

  /// 按规范化搜索词过滤服务条目
  List<ServiceItem> _filterServices(List<ServiceItem> input, String query) {
    if (query.isEmpty) {
      return input;
    }

    return input.where((ServiceItem item) {
      return item.name.toLowerCase().contains(query) ||
          item.url.toLowerCase().contains(query) ||
          item.note.toLowerCase().contains(query);
    }).toList();
  }

  /// 处理服务条目在分类内或跨分类拖拽落入目标位置
  Future<void> _handleMoveServiceTo({
    required ServiceItem service,
    required ServerCategory targetCategory,
    required int? targetIndexInGroup,
  }) async {
    final bool crossCategory = service.categoryId != targetCategory.id;
    final bool changed = await ref
        .read(catalogProvider.notifier)
        .moveServiceToPosition(
          serviceId: service.id,
          targetCategoryId: targetCategory.id,
          targetIndexInGroup: targetIndexInGroup,
        );
    if (changed && crossCategory && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.serviceMovedToCategory(targetCategory.name),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final String activeQuery = widget.searchQuery.trim().toLowerCase();

    return widget.catalogAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (Object error, StackTrace _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(context.l10n.servicesLoadFailed('$error')),
        ),
      ),
      data: (CatalogData data) {
        // 首次数据就绪后自动轻检各分类登录会话状态
        if (!_initialAuthChecked) {
          _initialAuthChecked = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              ref.read(authSessionsProvider.notifier).checkAll(data.categories);
            }
          });
        }

        if (data.categories.isEmpty) {
          return _EmptyCatalogView(
            onCreateCategory: widget.onAddCategory,
            onImportPaste: () =>
                ProfileImportHelper.importFromPaste(context, ref),
          );
        }

        // 建立分类索引并按搜索态筛选可见分组
        final Map<String, ServerCategory> categoryById =
            <String, ServerCategory>{
              for (final ServerCategory c in data.categories) c.id: c,
            };
        final List<ServiceItem> pinnedServices = data.pinnedServices;
        final bool isFiltering = activeQuery.isNotEmpty;

        final List<
          ({ServerCategory category, int index, List<ServiceItem> items})
        >
        visibleSections =
            <({ServerCategory category, int index, List<ServiceItem> items})>[];
        for (int i = 0; i < data.categories.length; i += 1) {
          final ServerCategory cat = data.categories[i];
          final List<ServiceItem> filtered = isFiltering
              ? _filterServices(data.servicesInCategory(cat.id), activeQuery)
              : data.servicesInCategory(cat.id);
          if (!isFiltering || filtered.isNotEmpty) {
            visibleSections.add((
              category: cat,
              index: i,
              items: filtered,
            ));
          }
        }

        if (isFiltering && visibleSections.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.search_off_rounded,
                    size: 48,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    context.l10n.servicesNoMatch,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
            ),
          );
        }

        return RefreshIndicator(
          key: _catalogListKey,
          onRefresh: () => widget.onRefreshAll(data),
          child: ReorderableListView.builder(
            scrollController: _catalogScrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            buildDefaultDragHandles: false,
            proxyDecorator: buildAppReorderProxyDecorator,
            onReorderStart: (_) => triggerReorderHaptic(),
            onReorderItem: (int oldIndex, int newIndex) {
              if (isFiltering) {
                return;
              }

              ref
                  .read(catalogProvider.notifier)
                  .reorderCategories(oldIndex, newIndex);
            },
            header: pinnedServices.isNotEmpty && !isFiltering
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _PinnedQuickBar(
                      services: pinnedServices,
                      categoryById: categoryById,
                      onTapService: widget.onOpenService,
                    ),
                  )
                : null,
            itemCount: visibleSections.length,
            itemBuilder: (BuildContext _, int idx) {
              final section = visibleSections[idx];
              return Padding(
                key: ValueKey<String>('cat_section_${section.category.id}'),
                padding: const EdgeInsets.only(bottom: 12),
                child: CategorySectionCard(
                  category: section.category,
                  categoryIndex: idx,
                  services: section.items,
                  allowReordering: !isFiltering,
                  probeMap: widget.probeMap,
                  authState: widget.authMap[section.category.id],
                  onToggleCollapsed: () {
                    ref
                        .read(catalogProvider.notifier)
                        .toggleCategoryCollapsed(section.category.id);
                  },
                  onAddService: () {
                    widget.onAddService(
                      data.categories,
                      presetCategoryId: section.category.id,
                    );
                  },
                  onEditCategory: () {
                    widget.onEditCategory(section.category);
                  },
                  onDeleteCategory: () {
                    widget.onDeleteCategory(section.category);
                  },
                  onProbeCategory: () {
                    final List<ServiceItem> list = data.servicesInCategory(
                      section.category.id,
                    );
                    ref.read(probeResultsProvider.notifier).probeMany(list);
                    ref
                        .read(authSessionsProvider.notifier)
                        .checkCategory(section.category);
                  },
                  onOpenAuthPortal: () {
                    widget.onOpenAuthPortal(section.category);
                  },
                  onManageAuthSession: () {
                    widget.onManageAuthSession(section.category);
                  },
                  onLogoutAuthPortal: () {
                    widget.onLogoutAuthPortal(section.category);
                  },
                  onTapService: (ServiceItem service) {
                    widget.onOpenService(service, section.category);
                  },
                  onEditService: (ServiceItem service) {
                    widget.onEditService(data.categories, service);
                  },
                  onDeleteService: widget.onDeleteService,
                  onTogglePinService: (ServiceItem service) {
                    ref
                        .read(catalogProvider.notifier)
                        .togglePinService(service.id);
                  },
                  onProbeService: (ServiceItem service) {
                    ref
                        .read(probeResultsProvider.notifier)
                        .probeSingle(service);
                  },
                  onMoveServiceTo:
                      (
                        ServiceItem service,
                        String targetCategoryId,
                        int? targetIndexInGroup,
                      ) {
                        final ServerCategory? targetCat =
                            categoryById[targetCategoryId];
                        if (targetCat == null) {
                          return;
                        }

                        _handleMoveServiceTo(
                          service: service,
                          targetCategory: targetCat,
                          targetIndexInGroup: targetIndexInGroup,
                        );
                      },
                  onServiceDragUpdate: _edgeAutoScroller.handleGlobalPosition,
                  onServiceDragEnd: _edgeAutoScroller.stop,
                ),
              );
            },
          ),
        );
      },
    );
  }
}

/// 空目录引导视图
class _EmptyCatalogView extends StatelessWidget {
  /// 构造空目录引导视图
  const _EmptyCatalogView({
    required this.onCreateCategory,
    required this.onImportPaste,
  });

  /// 新建分类回调
  final VoidCallback onCreateCategory;

  /// 粘贴统一配置导入回调
  final VoidCallback onImportPaste;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.dns_outlined,
              size: 56,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 12),
            Text(
              context.l10n.servicesEmptyTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              context.l10n.servicesEmptySubtitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: <Widget>[
                FilledButton.icon(
                  onPressed: onImportPaste,
                  icon: const Icon(Icons.paste_rounded),
                  label: Text(context.l10n.commonPasteProfileImport),
                ),
                OutlinedButton.icon(
                  onPressed: onCreateCategory,
                  icon: const Icon(Icons.create_new_folder_outlined),
                  label: Text(context.l10n.servicesNewCategory),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 首页置顶服务快捷横条
class _PinnedQuickBar extends StatelessWidget {
  /// 构造快捷横条
  const _PinnedQuickBar({
    required this.services,
    required this.categoryById,
    required this.onTapService,
  });

  /// 置顶服务列表
  final List<ServiceItem> services;

  /// 分类索引表
  final Map<String, ServerCategory> categoryById;

  /// 点击服务回调
  final void Function(ServiceItem service, ServerCategory category) onTapService;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            context.l10n.servicesPinnedTitle,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: services.map((ServiceItem item) {
              final ServerCategory? cat = categoryById[item.categoryId];
              if (cat == null) {
                return const SizedBox.shrink();
              }

              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ActionChip(
                  avatar: Icon(
                    ServiceIconRegistry.resolveIcon(item.iconKey),
                    size: 16,
                    color: Color(cat.colorValue),
                  ),
                  label: Text(
                    cat.badge.isEmpty ||
                            item.name.toUpperCase().startsWith(
                              cat.badge.toUpperCase(),
                            )
                        ? item.name
                        : '${cat.badge} ${item.name}',
                  ),
                  onPressed: () => onTapService(item, cat),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}
