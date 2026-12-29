import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/widgets/app_popup_menu.dart';
import '../../../core/widgets/category_badge.dart';
import '../../../core/widgets/reorderable_helpers.dart';
import '../../../data/models/auth_session_state.dart';
import '../../../data/models/probe_result.dart';
import '../../../data/models/server_category.dart';
import '../../../data/models/service_item.dart';
import 'service_item_tile.dart';

/// 单个服务器分类卡片（含分类头、登录会话状态徽章与支持类内/跨类拖拽的服务列表）
class CategorySectionCard extends StatefulWidget {
  /// 构造分类卡片
  const CategorySectionCard({
    super.key,
    required this.category,
    required this.categoryIndex,
    required this.services,
    required this.allowReordering,
    required this.probeMap,
    required this.authState,
    required this.onToggleCollapsed,
    required this.onAddService,
    required this.onEditCategory,
    required this.onDeleteCategory,
    required this.onProbeCategory,
    required this.onOpenAuthPortal,
    required this.onManageAuthSession,
    required this.onLogoutAuthPortal,
    required this.onTapService,
    required this.onEditService,
    required this.onDeleteService,
    required this.onTogglePinService,
    required this.onProbeService,
    required this.onMoveServiceTo,
    required this.onServiceDragUpdate,
    required this.onServiceDragEnd,
  });

  /// 当前分类对象
  final ServerCategory category;

  /// 当前分类在全量列表中的下标（供外层 `ReorderableListView` 延迟拖拽监听器绑定）
  final int categoryIndex;

  /// 展示的服务列表
  final List<ServiceItem> services;

  /// 是否允许拖拽排序（搜索过滤态应关闭）
  final bool allowReordering;

  /// 测活结果表
  final Map<String, ProbeResult> probeMap;

  /// 本分类登录会话状态
  final AuthSessionState? authState;

  /// 切换折叠回调
  final VoidCallback onToggleCollapsed;

  /// 新增服务回调
  final VoidCallback onAddService;

  /// 编辑分类回调
  final VoidCallback onEditCategory;

  /// 删除分类回调
  final VoidCallback onDeleteCategory;

  /// 测活本分类回调
  final VoidCallback onProbeCategory;

  /// 打开分类认证门户回调
  final VoidCallback onOpenAuthPortal;

  /// 管理已登录分类会话回调
  final VoidCallback onManageAuthSession;

  /// 注销分类认证门户会话回调
  final VoidCallback onLogoutAuthPortal;

  /// 点击服务回调
  final void Function(ServiceItem service) onTapService;

  /// 编辑服务回调
  final void Function(ServiceItem service) onEditService;

  /// 删除服务回调
  final void Function(ServiceItem service) onDeleteService;

  /// 置顶服务回调
  final void Function(ServiceItem service) onTogglePinService;

  /// 测活单条服务回调
  final void Function(ServiceItem service) onProbeService;

  /// 将被拖拽的服务落入本分类同组指定位置回调（`targetIndexInGroup` 为 `null` 时追加至同组末尾）
  final void Function(
    ServiceItem service,
    String targetCategoryId,
    int? targetIndexInGroup,
  )
  onMoveServiceTo;

  /// 服务拖拽过程中的全局坐标更新回调（用于驱动外层边缘自动滚动）
  final void Function(Offset globalPosition) onServiceDragUpdate;

  /// 服务拖拽结束回调（用于停止外层边缘自动滚动）
  final VoidCallback onServiceDragEnd;

  @override
  State<CategorySectionCard> createState() => _CategorySectionCardState();
}

/// 服务器分类卡片状态类（维护跨分类服务拖拽悬停高亮态）
class _CategorySectionCardState extends State<CategorySectionCard> {
  /// 当前处于悬停态的跨分类落点区域标识集合（避免相邻落点切换时误清高亮）
  final Set<String> _activeCategoryDropZones = <String>{};

  /// 当前是否存在激活的跨分类落点悬停区域
  bool get _isCategoryDropHovering => _activeCategoryDropZones.isNotEmpty;

  /// 判断当前悬停的外部服务是否应高亮整个分类卡片作为跨分类落点
  bool _canAcceptIntoCategory(ServiceItem dragged) {
    return widget.allowReordering && dragged.categoryId != widget.category.id;
  }

  /// 更新指定落点区域的跨分类悬停状态
  void _setCategoryDropZoneHovering(String zoneId, bool hovering) {
    final bool wasHovering = _isCategoryDropHovering;
    if (hovering) {
      _activeCategoryDropZones.add(zoneId);
    } else {
      _activeCategoryDropZones.remove(zoneId);
    }

    if (wasHovering != _isCategoryDropHovering) {
      setState(() {});
    }
  }

  /// 计算 [rowService] 在去除 [dragged] 后的同组（置顶或普通）列表中的下标
  int _computeIndexInGroupWithoutDragged({
    required ServiceItem rowService,
    required ServiceItem dragged,
  }) {
    int index = 0;
    for (final ServiceItem item in widget.services) {
      if (item.pinned != dragged.pinned || item.id == dragged.id) {
        continue;
      }

      if (item.id == rowService.id) {
        return index;
      }

      index += 1;
    }

    return index;
  }

  /// 构建分类头部交互条（支持点击折叠、长按整卡拖拽排序以及承接跨分类服务落点）
  Widget _buildCategoryHeader(BuildContext context, bool hasAuthPortal) {
    final bool isAuthenticated =
        widget.authState?.status == AuthSessionStatus.authenticated;
    // 头部按压遮罩由外层 Card 的 Clip.antiAlias 统一裁切，避免切换折叠态时残留旧圆角
    final Widget headerContent = InkWell(
      onTap: widget.onToggleCollapsed,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        child: Row(
          children: <Widget>[
            CategoryBadge(
              label: widget.category.badge,
              colorValue: widget.category.colorValue,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          widget.category.name,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '(${widget.services.length})',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  if (widget.category.note.isNotEmpty)
                    Text(
                      widget.category.note,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            if (hasAuthPortal)
              _AuthSessionChip(
                state: widget.authState,
                onTap: isAuthenticated
                    ? widget.onManageAuthSession
                    : widget.onOpenAuthPortal,
              ),
            Icon(
              widget.category.collapsed
                  ? Icons.expand_more_rounded
                  : Icons.expand_less_rounded,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            PopupMenuButton<String>(
              onSelected: (String action) {
                if (action == 'add') {
                  widget.onAddService();
                } else if (action == 'probe') {
                  widget.onProbeCategory();
                } else if (action == 'auth') {
                  widget.onOpenAuthPortal();
                } else if (action == 'logout') {
                  widget.onLogoutAuthPortal();
                } else if (action == 'edit') {
                  widget.onEditCategory();
                } else if (action == 'delete') {
                  widget.onDeleteCategory();
                }
              },
              itemBuilder: (BuildContext context) {
                return <PopupMenuEntry<String>>[
                  buildAppPopupMenuItem<String>(
                    value: 'edit',
                    icon: Icons.edit_outlined,
                    label: context.l10n.categoryEditMenu,
                  ),
                  buildAppPopupMenuItem<String>(
                    value: 'add',
                    icon: Icons.add_link_rounded,
                    label: context.l10n.categoryAddServiceMenu,
                  ),
                  buildAppPopupMenuItem<String>(
                    value: 'probe',
                    icon: Icons.radar_rounded,
                    label: context.l10n.categoryProbeMenu,
                  ),
                  if (hasAuthPortal)
                    buildAppPopupMenuItem<String>(
                      value: 'auth',
                      icon: Icons.login_rounded,
                      label: context.l10n.categoryAuthPortalMenu,
                    ),
                  if (hasAuthPortal && isAuthenticated)
                    buildAppPopupMenuItem<String>(
                      value: 'logout',
                      icon: Icons.logout_rounded,
                      label: context.l10n.authLogoutTooltip,
                      destructive: true,
                    ),
                  const PopupMenuDivider(),
                  buildAppPopupMenuItem<String>(
                    value: 'delete',
                    icon: Icons.delete_outline_rounded,
                    label: context.l10n.categoryDeleteMenu,
                    destructive: true,
                  ),
                ];
              },
            ),
          ],
        ),
      ),
    );

    // 仅分类头绑定外层分类拖拽监听器，避免与分类内服务拖拽手势冲突
    final Widget draggableHeader = ReorderableDelayedDragStartListener(
      index: widget.categoryIndex,
      enabled: widget.allowReordering,
      child: headerContent,
    );

    return DragTarget<ServiceItem>(
      onWillAcceptWithDetails: (DragTargetDetails<ServiceItem> details) {
        final bool accept = _canAcceptIntoCategory(details.data);
        if (accept) {
          _setCategoryDropZoneHovering('header', true);
        }
        return accept;
      },
      onLeave: (_) => _setCategoryDropZoneHovering('header', false),
      onAcceptWithDetails: (DragTargetDetails<ServiceItem> details) {
        _setCategoryDropZoneHovering('header', false);
        widget.onMoveServiceTo(details.data, widget.category.id, null);
      },
      builder:
          (
            BuildContext context,
            List<ServiceItem?> candidateData,
            List<dynamic> rejectedData,
          ) {
            return draggableHeader;
          },
    );
  }

  /// 构建空分类占位区（同时支持作为跨分类服务拖拽的落点）
  Widget _buildEmptyBody(BuildContext context) {
    final Widget emptyRow = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              context.l10n.categoryEmptyServices,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: widget.onAddService,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(context.l10n.commonAdd),
          ),
        ],
      ),
    );

    return DragTarget<ServiceItem>(
      onWillAcceptWithDetails: (DragTargetDetails<ServiceItem> details) {
        final bool accept = _canAcceptIntoCategory(details.data);
        if (accept) {
          _setCategoryDropZoneHovering('empty', true);
        }
        return accept;
      },
      onLeave: (_) => _setCategoryDropZoneHovering('empty', false),
      onAcceptWithDetails: (DragTargetDetails<ServiceItem> details) {
        _setCategoryDropZoneHovering('empty', false);
        widget.onMoveServiceTo(details.data, widget.category.id, 0);
      },
      builder:
          (
            BuildContext context,
            List<ServiceItem?> candidateData,
            List<dynamic> rejectedData,
          ) {
            return emptyRow;
          },
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color accentColor = Color(widget.category.colorValue);
    final bool hasAuthPortal =
        widget.category.authPortalUrl != null &&
        widget.category.authPortalUrl!.isNotEmpty;
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color serviceDividerColor = colorScheme.outlineVariant.withValues(
      alpha: isDark ? 0.3 : 0.4,
    );
    final ShapeBorder? highlightShape = _isCategoryDropHovering
        ? RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: colorScheme.primary, width: 2),
          )
        : null;

    return Card(
      shape: highlightShape,
      child: Column(
        children: <Widget>[
          _buildCategoryHeader(context, hasAuthPortal),
          if (!widget.category.collapsed) ...<Widget>[
            const Divider(height: 1),
            if (widget.services.isEmpty)
              _buildEmptyBody(context)
            else
              for (int i = 0; i < widget.services.length; i += 1) ...<Widget>[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 0.8,
                    indent: 62,
                    color: serviceDividerColor,
                  ),
                _DraggableServiceRow(
                  key: ValueKey<String>('svc_row_${widget.services[i].id}'),
                  service: widget.services[i],
                  categoryId: widget.category.id,
                  accentColor: accentColor,
                  probeResult: widget.probeMap[widget.services[i].id],
                  allowReordering: widget.allowReordering,
                  onTap: () => widget.onTapService(widget.services[i]),
                  onEdit: () => widget.onEditService(widget.services[i]),
                  onDelete: () => widget.onDeleteService(widget.services[i]),
                  onTogglePin: () =>
                      widget.onTogglePinService(widget.services[i]),
                  onProbe: () => widget.onProbeService(widget.services[i]),
                  onDragUpdate: widget.onServiceDragUpdate,
                  onDragEnd: widget.onServiceDragEnd,
                  onCrossGroupHoverChanged: (bool hovering) {
                    _setCategoryDropZoneHovering(
                      'row_${widget.services[i].id}',
                      hovering,
                    );
                  },
                  onAcceptService: (ServiceItem dragged, bool insertAfter) {
                    // 跨置顶分组的跨分类落入：普通服务置普通组首，置顶服务置置顶组尾
                    if (dragged.pinned != widget.services[i].pinned) {
                      final int? targetIndex = dragged.pinned ? null : 0;
                      widget.onMoveServiceTo(
                        dragged,
                        widget.category.id,
                        targetIndex,
                      );
                      return;
                    }

                    // 同组精确插入：基于去除被拖项后的同组序列计算最终下标
                    final int baseIndex = _computeIndexInGroupWithoutDragged(
                      rowService: widget.services[i],
                      dragged: dragged,
                    );
                    final int targetIndex = insertAfter
                        ? baseIndex + 1
                        : baseIndex;
                    widget.onMoveServiceTo(
                      dragged,
                      widget.category.id,
                      targetIndex,
                    );
                  },
                ),
              ],
          ],
        ],
      ),
    );
  }
}

/// 支持长按拖拽与精确插入指示线的单条服务行包装器
class _DraggableServiceRow extends StatefulWidget {
  /// 构造可拖拽服务行
  const _DraggableServiceRow({
    super.key,
    required this.service,
    required this.categoryId,
    required this.accentColor,
    required this.probeResult,
    required this.allowReordering,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    required this.onTogglePin,
    required this.onProbe,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onCrossGroupHoverChanged,
    required this.onAcceptService,
  });

  /// 当前服务对象
  final ServiceItem service;

  /// 所属分类 ID
  final String categoryId;

  /// 分类强调色
  final Color accentColor;

  /// 测活结果
  final ProbeResult? probeResult;

  /// 是否启用长按拖拽
  final bool allowReordering;

  /// 点击打开回调
  final VoidCallback onTap;

  /// 编辑回调
  final VoidCallback onEdit;

  /// 删除回调
  final VoidCallback onDelete;

  /// 置顶切换回调
  final VoidCallback onTogglePin;

  /// 单条测活回调
  final VoidCallback onProbe;

  /// 拖拽位移全局坐标回调
  final void Function(Offset globalPosition) onDragUpdate;

  /// 拖拽结束回调
  final VoidCallback onDragEnd;

  /// 外部服务悬停在异置顶组行上时通知父分类切换整卡边框高亮
  final void Function(bool hovering) onCrossGroupHoverChanged;

  /// 接收被拖拽服务落入本行前或后的回调
  final void Function(ServiceItem dragged, bool insertAfter) onAcceptService;

  @override
  State<_DraggableServiceRow> createState() => _DraggableServiceRowState();
}

/// 可拖拽服务行状态类
class _DraggableServiceRowState extends State<_DraggableServiceRow> {
  /// 当前悬停落点位置（`null` 表示无同组插入指示线，`false` 为行上方，`true` 为行下方）
  bool? _hoverInsertAfter;

  /// 当前是否正处于跨分类且异置顶组的悬停态
  bool _isCrossGroupHovering = false;

  /// 根据拖拽预览框相对当前行的偏移判定落点位于上半区还是下半区
  bool _resolveInsertAfter(Offset dragTopLeftGlobal) {
    final RenderObject? renderObject = context.findRenderObject();
    if (renderObject is! RenderBox) {
      return false;
    }

    final Offset localTopLeft = renderObject.globalToLocal(dragTopLeftGlobal);
    return localTopLeft.dy >= 0;
  }

  /// 清理本行的插入线与跨组高亮状态
  void _clearHoverState() {
    if (_isCrossGroupHovering) {
      _isCrossGroupHovering = false;
      widget.onCrossGroupHoverChanged(false);
    }

    if (_hoverInsertAfter != null) {
      setState(() {
        _hoverInsertAfter = null;
      });
    }
  }

  /// 构建服务行本体组件
  Widget _buildTile() {
    return ServiceItemTile(
      service: widget.service,
      accentColor: widget.accentColor,
      probeResult: widget.probeResult,
      onTap: widget.onTap,
      onEdit: widget.onEdit,
      onDelete: widget.onDelete,
      onTogglePin: widget.onTogglePin,
      onProbe: widget.onProbe,
    );
  }

  /// 构建拖拽插入指示横线（左侧附小圆点提升落点辨识度）
  Widget _buildInsertionIndicator(Color primaryColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: <Widget>[
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: primaryColor,
              shape: BoxShape.circle,
            ),
          ),
          Expanded(
            child: Container(
              height: 2.5,
              decoration: BoxDecoration(
                color: primaryColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget tile = _buildTile();
    if (!widget.allowReordering) {
      return tile;
    }

    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final Color feedbackSurface =
        theme.cardTheme.color ?? colorScheme.surfaceContainerHigh;

    return DragTarget<ServiceItem>(
      onWillAcceptWithDetails: (DragTargetDetails<ServiceItem> details) {
        final ServiceItem dragged = details.data;
        if (dragged.id == widget.service.id) {
          return false;
        }

        // 同分类内仅允许在同置顶分组内落入；跨分类允许落入任意行并归入对应组
        final bool sameCategory = dragged.categoryId == widget.categoryId;
        final bool samePinGroup = dragged.pinned == widget.service.pinned;
        return !sameCategory || samePinGroup;
      },
      onMove: (DragTargetDetails<ServiceItem> details) {
        final ServiceItem dragged = details.data;
        if (dragged.id == widget.service.id) {
          return;
        }

        if (dragged.pinned != widget.service.pinned) {
          if (dragged.categoryId != widget.categoryId &&
              !_isCrossGroupHovering) {
            _isCrossGroupHovering = true;
            widget.onCrossGroupHoverChanged(true);
          }
          if (_hoverInsertAfter != null) {
            setState(() {
              _hoverInsertAfter = null;
            });
          }
          return;
        }

        final bool nextInsertAfter = _resolveInsertAfter(details.offset);
        if (_hoverInsertAfter != nextInsertAfter) {
          setState(() {
            _hoverInsertAfter = nextInsertAfter;
          });
        }
      },
      onLeave: (_) => _clearHoverState(),
      onAcceptWithDetails: (DragTargetDetails<ServiceItem> details) {
        final bool insertAfter =
            _hoverInsertAfter ?? _resolveInsertAfter(details.offset);
        _clearHoverState();
        widget.onAcceptService(details.data, insertAfter);
      },
      builder:
          (
            BuildContext context,
            List<ServiceItem?> candidateData,
            List<dynamic> rejectedData,
          ) {
            return LayoutBuilder(
              builder: (BuildContext _, BoxConstraints constraints) {
                final Widget draggable = LongPressDraggable<ServiceItem>(
                  data: widget.service,
                  axis: Axis.vertical,
                  onDragStarted: triggerReorderHaptic,
                  onDragUpdate: (DragUpdateDetails details) {
                    widget.onDragUpdate(details.globalPosition);
                  },
                  onDragEnd: (_) => widget.onDragEnd(),
                  onDraggableCanceled: (_, _) => widget.onDragEnd(),
                  feedback: SizedBox(
                    width: constraints.maxWidth,
                    child: Material(
                      color: feedbackSurface,
                      elevation: 8,
                      shadowColor: colorScheme.shadow.withValues(alpha: 0.34),
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: colorScheme.primary.withValues(alpha: 0.55),
                          width: 1.2,
                        ),
                      ),
                      child: IgnorePointer(child: tile),
                    ),
                  ),
                  childWhenDragging: Opacity(opacity: 0.25, child: tile),
                  child: tile,
                );

                return Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    draggable,
                    if (_hoverInsertAfter == false)
                      Positioned(
                        top: -3,
                        left: 0,
                        right: 0,
                        child: IgnorePointer(
                          child: _buildInsertionIndicator(colorScheme.primary),
                        ),
                      ),
                    if (_hoverInsertAfter == true)
                      Positioned(
                        bottom: -3,
                        left: 0,
                        right: 0,
                        child: IgnorePointer(
                          child: _buildInsertionIndicator(colorScheme.primary),
                        ),
                      ),
                  ],
                );
              },
            );
          },
    );
  }
}

/// 分类头部的登录会话状态胶囊
///
/// 在已登录、未登录、检测异常及未知状态下响应点击回调；
/// 检测中状态作为纯展示徽章，点击直接穿透给分类头用于折叠或展开。
class _AuthSessionChip extends StatelessWidget {
  /// 构造会话状态胶囊
  const _AuthSessionChip({required this.state, required this.onTap});

  /// 当前会话状态
  final AuthSessionState? state;

  /// 可交互状态下的点击回调，用于打开登录或会话管理抽屉
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AuthSessionStatus status =
        state?.status ?? AuthSessionStatus.unknown;
    final bool interactive = status != AuthSessionStatus.checking;
    final Color color;
    final String label;

    if (status == AuthSessionStatus.authenticated) {
      color = AppTheme.statusOnline;
      label = context.l10n.authStatusLoggedIn;
    } else if (status == AuthSessionStatus.checking) {
      color = AppTheme.statusNeutral;
      label = context.l10n.authStatusCheckingShort;
    } else if (status == AuthSessionStatus.unauthenticated) {
      color = AppTheme.statusWarning;
      label = context.l10n.authStatusRequired;
    } else if (status == AuthSessionStatus.error) {
      color = AppTheme.statusError;
      label = context.l10n.authStatusError;
    } else {
      color = AppTheme.statusNeutral;
      label = context.l10n.authLogin;
    }

    final Widget chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );

    if (!interactive) {
      return Padding(padding: const EdgeInsets.only(right: 8), child: chip);
    }

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: chip,
      ),
    );
  }
}
