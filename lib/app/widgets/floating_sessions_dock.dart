import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../features/terminal/widgets/terminal_session_tile.dart';
import '../../features/workbench/widgets/workbench_tab_tile.dart';
import '../providers.dart';
import '../theme.dart';

/// 悬浮于主界面之上的后台活跃会话贴边胶囊与垂直列表
///
/// 统一承载后台保活的工作台网页标签与 SSH 终端会话：支持自由拖拽并自动吸附左右屏幕边缘，
/// 点击胶囊后原地垂直展开全部活跃项，可单条直达、单条关闭/断开或按类别批量清理。
class FloatingSessionsDock extends ConsumerStatefulWidget {
  /// 构造悬浮后台活跃会话入口组件
  const FloatingSessionsDock({super.key});

  /// 判断当前主壳状态下是否应展示悬浮后台会话胶囊
  ///
  /// 当工作台浮层展开、终端处于交互视图全屏态、不存在任何保活项，或正处于终端交互视图且无后台网页标签时返回 `false`。
  static bool shouldShow({
    required int tabCount,
    required int sessionCount,
    required bool isWorkbenchVisible,
    required int currentTabIndex,
    required bool terminalShowHostList,
    required bool terminalIsFullscreen,
  }) {
    if (isWorkbenchVisible) {
      return false;
    }

    if (tabCount == 0 && sessionCount == 0) {
      return false;
    }

    final bool inTerminalInteractiveView =
        currentTabIndex == AppTabIndex.terminal && !terminalShowHostList;
    if (inTerminalInteractiveView && sessionCount > 0 && terminalIsFullscreen) {
      return false;
    }

    if (inTerminalInteractiveView && tabCount == 0) {
      return false;
    }

    return true;
  }

  @override
  ConsumerState<FloatingSessionsDock> createState() =>
      _FloatingSessionsDockState();
}

/// 悬浮后台活跃会话入口状态类
class _FloatingSessionsDockState extends ConsumerState<FloatingSessionsDock> {
  /// 胶囊距离屏幕左右边缘的安全留白
  static const double _edgeMargin = 12.0;

  /// 悬浮胶囊固定高度
  static const double _capsuleHeight = 42.0;

  /// 悬浮胶囊固定宽度（保证左/右贴边对齐与拖拽平滑吸附一致）
  static const double _capsuleWidth = 68.0;

  /// 胶囊与垂直列表浮层之间的间距
  static const double _popoverGap = 10.0;

  /// 胶囊当前是否吸附在屏幕右侧
  bool _dockedRight = true;

  /// 胶囊在纵向可用区间内的相对位置比例（`0.0` 贴顶，`1.0` 贴底）
  double _verticalFraction = 0.92;

  /// 当前是否正处于拖拽手势中
  bool _isDragging = false;

  /// 拖拽过程中的实时左偏移
  double _dragLeft = 0.0;

  /// 拖拽过程中的实时顶偏移
  double _dragTop = 0.0;

  /// 收起悬浮垂直菜单
  void _closeMenu() {
    ref.read(floatingDockMenuOpenProvider.notifier).setOpen(false);
  }

  /// 切换到目标网页标签并展开工作台
  void _openWorkbenchTab(String tabId) {
    _closeMenu();
    ref.read(workbenchProvider.notifier).selectTab(tabId);
  }

  /// 关闭单个网页标签并在无剩余展示项时自动收起菜单
  void _closeWorkbenchTab(String tabId) {
    ref.read(workbenchProvider.notifier).closeTab(tabId);
    _syncMenuVisibilityAfterMutation();
  }

  /// 关闭全部网页标签并在无剩余展示项时自动收起菜单
  void _closeAllWorkbenchTabs() {
    ref.read(workbenchProvider.notifier).closeAllTabs();
    _syncMenuVisibilityAfterMutation();
  }

  /// 切换到目标终端会话并跳转至终端一级页
  void _openTerminalSession(String sessionId) {
    _closeMenu();
    ref.read(terminalWorkspaceProvider.notifier).selectSession(sessionId);
    ref.read(navigationIndexProvider.notifier).setIndex(AppTabIndex.terminal);
  }

  /// 断开并关闭单个终端会话
  void _closeTerminalSession(String sessionId) {
    unawaited(
      ref.read(terminalWorkspaceProvider.notifier).closeSession(sessionId),
    );
    _syncMenuVisibilityAfterMutation();
  }

  /// 经二次确认后关闭全部 SSH 终端会话
  Future<void> _confirmCloseAllTerminals(int sessionCount) async {
    _closeMenu();
    final bool confirmed = await showDestructiveConfirmDialog(
      context: context,
      title: context.l10n.floatingDockCloseAllTerminalsTitle,
      content: context.l10n.floatingDockCloseAllTerminalsContent(sessionCount),
      confirmLabel: context.l10n.tabSwitcherCloseAll,
    );
    if (!confirmed || !mounted) {
      return;
    }

    await ref.read(terminalWorkspaceProvider.notifier).closeAllSessions();
  }

  /// 在列表项变更后检查当前是否仍可展示胶囊，不可展示时同步收起菜单
  void _syncMenuVisibilityAfterMutation() {
    final WorkbenchState workbench = ref.read(workbenchProvider);
    final TerminalWorkspaceState terminal = ref.read(terminalWorkspaceProvider);
    final int currentTabIndex = ref.read(navigationIndexProvider);
    final bool visible = FloatingSessionsDock.shouldShow(
      tabCount: workbench.tabs.length,
      sessionCount: terminal.sessions.length,
      isWorkbenchVisible: workbench.isVisible,
      currentTabIndex: currentTabIndex,
      terminalShowHostList: terminal.showHostList,
      terminalIsFullscreen: terminal.isFullscreen,
    );
    if (!visible) {
      _closeMenu();
    }
  }

  /// 解析当前聚合内容对应的胶囊收起态图标
  IconData _resolveCapsuleIcon({
    required bool hasTabs,
    required bool hasSessions,
  }) {
    if (hasTabs && hasSessions) {
      return Icons.layers_rounded;
    }

    if (hasSessions) {
      return Icons.terminal_rounded;
    }

    return Icons.web_asset_rounded;
  }

  /// 解析当前聚合内容对应的胶囊无障碍提示文案
  String _resolveCapsuleTooltip({
    required BuildContext context,
    required bool hasTabs,
    required bool hasSessions,
  }) {
    if (hasTabs && hasSessions) {
      return context.l10n.floatingDockTooltipAll;
    }

    if (hasSessions) {
      return context.l10n.floatingDockTooltipTerminals;
    }

    return context.l10n.workbenchFloatingTooltip;
  }

  /// 分组卡片列表项圆角（与外层 20dp 圆角和 8dp 内边距保持同心）
  static const double _itemCornerRadius = 12.0;

  /// 构建分组头部（左侧分组标题与数量，右侧同类清空操作）
  Widget _buildSectionHeader({
    required BuildContext context,
    required String title,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 2, 2, 6),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              minimumSize: Size.zero,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            ),
            onPressed: onAction,
            child: Text(
              actionLabel,
              style: textTheme.labelMedium?.copyWith(
                color: AppTheme.statusError,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建展开列表主体内容子项（每个非空分类均附带分组标题栏与同心圆角列表项）
  List<Widget> _buildMenuListChildren({
    required BuildContext context,
    required WorkbenchState workbenchState,
    required TerminalWorkspaceState terminalState,
  }) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final List<WorkbenchTab> tabs = workbenchState.tabs;
    final List<TerminalSession> sessions = terminalState.sessions;
    final bool hasBoth = tabs.isNotEmpty && sessions.isNotEmpty;
    final BorderRadius itemRadius = BorderRadius.circular(_itemCornerRadius);
    const EdgeInsets itemPadding = EdgeInsets.fromLTRB(10, 9, 4, 9);
    final List<Widget> children = <Widget>[];

    // 拼接工作台网页标签区块与分组标题栏
    if (tabs.isNotEmpty) {
      children.add(
        _buildSectionHeader(
          context: context,
          title: context.l10n.floatingDockSectionWeb(tabs.length),
          actionLabel: context.l10n.tabSwitcherCloseAll,
          onAction: _closeAllWorkbenchTabs,
        ),
      );

      for (int i = 0; i < tabs.length; i += 1) {
        if (i > 0) {
          children.add(const SizedBox(height: 4));
        }

        final WorkbenchTab tab = tabs[i];
        children.add(
          WorkbenchTabTile(
            tab: tab,
            isActive: tab.id == workbenchState.activeTabId,
            borderRadius: itemRadius,
            padding: itemPadding,
            onTap: () => _openWorkbenchTab(tab.id),
            onClose: () => _closeWorkbenchTab(tab.id),
          ),
        );
      }
    }

    // 两类共存时在组间增加内缩分割线
    if (hasBoth) {
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          child: Divider(
            height: 1,
            thickness: 1,
            color: colorScheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
      );
    }

    // 拼接 SSH 终端会话区块与分组标题栏
    if (sessions.isNotEmpty) {
      children.add(
        _buildSectionHeader(
          context: context,
          title: context.l10n.floatingDockSectionTerminal(sessions.length),
          actionLabel: context.l10n.tabSwitcherCloseAll,
          onAction: () => _confirmCloseAllTerminals(sessions.length),
        ),
      );

      for (int i = 0; i < sessions.length; i += 1) {
        if (i > 0) {
          children.add(const SizedBox(height: 4));
        }

        final TerminalSession session = sessions[i];
        final bool isActive =
            !terminalState.showHostList &&
            session.id == terminalState.activeSessionId;
        children.add(
          TerminalSessionTile(
            session: session,
            isActive: isActive,
            borderRadius: itemRadius,
            padding: itemPadding,
            onTap: () => _openTerminalSession(session.id),
            onClose: () => _closeTerminalSession(session.id),
          ),
        );
      }
    }

    return children;
  }

  /// 构建两类共存时的底部总汇总栏
  Widget _buildMenuFooter({
    required BuildContext context,
    required int totalCount,
  }) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        border: Border(
          top: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
      ),
      child: Text(
        context.l10n.floatingDockSummaryAll(totalCount),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.labelMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  /// 构建垂直展开的活跃会话浮层卡片
  Widget _buildVerticalMenu({
    required BuildContext context,
    required WorkbenchState workbenchState,
    required TerminalWorkspaceState terminalState,
    required double maxWidth,
    required double maxHeight,
  }) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool hasBoth =
        workbenchState.tabs.isNotEmpty && terminalState.sessions.isNotEmpty;
    final List<Widget> listChildren = _buildMenuListChildren(
      context: context,
      workbenchState: workbenchState,
      terminalState: terminalState,
    );

    return SizedBox(
      width: maxWidth,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Material(
          color: colorScheme.surface,
          elevation: 8,
          shadowColor: Colors.black.withValues(alpha: 0.22),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: colorScheme.outlineVariant.withValues(alpha: 0.65),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Flexible(
                child: ListView(
                  padding: const EdgeInsets.all(8),
                  shrinkWrap: true,
                  children: listChildren,
                ),
              ),
              if (hasBoth)
                _buildMenuFooter(
                  context: context,
                  totalCount:
                      workbenchState.tabs.length +
                      terminalState.sessions.length,
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// 构建可点击与可拖拽的悬浮胶囊按钮主体
  ///
  /// 始终展示当前内容对应的类别图标，并通过实心主色与描边反色区分收起态与展开态。
  Widget _buildCapsuleButton({
    required BuildContext context,
    required int totalCount,
    required bool hasTabs,
    required bool hasSessions,
    required bool menuOpen,
  }) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final IconData iconData = _resolveCapsuleIcon(
      hasTabs: hasTabs,
      hasSessions: hasSessions,
    );
    final String tooltip = _resolveCapsuleTooltip(
      context: context,
      hasTabs: hasTabs,
      hasSessions: hasSessions,
    );
    final Color backgroundColor = menuOpen
        ? colorScheme.surface
        : colorScheme.primary;
    final Color foregroundColor = menuOpen
        ? colorScheme.primary
        : colorScheme.onPrimary;
    final Color badgeBackground = menuOpen
        ? colorScheme.primary
        : colorScheme.onPrimary;
    final Color badgeForeground = menuOpen
        ? colorScheme.onPrimary
        : colorScheme.primary;
    final BorderSide borderSide = menuOpen
        ? BorderSide(color: colorScheme.primary, width: 1.6)
        : BorderSide(color: colorScheme.onPrimary.withValues(alpha: 0.22));

    return Tooltip(
      message: tooltip,
      child: Material(
        color: backgroundColor,
        elevation: 6,
        shadowColor: Colors.black.withValues(alpha: 0.24),
        shape: StadiumBorder(side: borderSide),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            ref.read(floatingDockMenuOpenProvider.notifier).toggle();
          },
          child: SizedBox(
            width: _capsuleWidth,
            height: _capsuleHeight,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(iconData, size: 19, color: foregroundColor),
                const SizedBox(width: 6),
                Container(
                  height: 20,
                  constraints: const BoxConstraints(minWidth: 20),
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: badgeBackground,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$totalCount',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: badgeForeground,
                      height: 1.0,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 订阅工作台、终端与当前导航索引并统一校验显隐条件
    final WorkbenchState workbenchState = ref.watch(workbenchProvider);
    final TerminalWorkspaceState terminalState = ref.watch(
      terminalWorkspaceProvider,
    );
    final int currentTabIndex = ref.watch(navigationIndexProvider);
    final bool visible = FloatingSessionsDock.shouldShow(
      tabCount: workbenchState.tabs.length,
      sessionCount: terminalState.sessions.length,
      isWorkbenchVisible: workbenchState.isVisible,
      currentTabIndex: currentTabIndex,
      terminalShowHostList: terminalState.showHostList,
      terminalIsFullscreen: terminalState.isFullscreen,
    );
    if (!visible) {
      return const SizedBox.shrink();
    }

    // 软键盘弹出时在悬浮组件内部局部隐藏，避免主壳订阅 viewInsets 触发整树逐帧重建
    if (MediaQuery.viewInsetsOf(context).bottom > 0) {
      return const SizedBox.shrink();
    }

    // 汇总当前展示元数据与安全区边距
    final bool menuOpen = ref.watch(floatingDockMenuOpenProvider);
    final bool hasTabs = workbenchState.tabs.isNotEmpty;
    final bool hasSessions = terminalState.sessions.isNotEmpty;
    final int totalCount =
        workbenchState.tabs.length + terminalState.sessions.length;
    final double safeTop = MediaQuery.paddingOf(context).top;

    // 计算贴边吸附位置、展开方向与遮罩交互层
    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints constraints) {
        final double maxWidth = constraints.maxWidth;
        final double maxHeight = constraints.maxHeight;
        final double topMin = safeTop + 60.0;
        final double topMax = (maxHeight - _capsuleHeight - 14.0).clamp(
          topMin,
          maxHeight,
        );
        final double snappedTop =
            topMin + (topMax - topMin) * _verticalFraction;
        final double activeTop = _isDragging ? _dragTop : snappedTop;

        final double maxLeft = (maxWidth - _capsuleWidth - _edgeMargin).clamp(
          _edgeMargin,
          maxWidth,
        );
        final double snappedLeft = _dockedRight ? maxLeft : _edgeMargin;

        final double spaceAbove = activeTop - safeTop - 16.0;
        final double spaceBelow =
            maxHeight - (activeTop + _capsuleHeight) - 16.0;
        final bool openUpward = spaceAbove >= spaceBelow;
        final double popoverMaxHeight = (openUpward ? spaceAbove : spaceBelow)
            .clamp(140.0, 440.0);
        final double popoverWidth = (maxWidth - _edgeMargin * 2).clamp(
          260.0,
          340.0,
        );

        final Widget capsule = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (DragStartDetails _) {
            if (menuOpen) {
              _closeMenu();
            }

            setState(() {
              _isDragging = true;
              _dragLeft = snappedLeft;
              _dragTop = snappedTop;
            });
          },
          onPanUpdate: (DragUpdateDetails details) {
            setState(() {
              _dragLeft = (_dragLeft + details.delta.dx).clamp(
                _edgeMargin,
                maxLeft,
              );
              _dragTop = (_dragTop + details.delta.dy).clamp(topMin, topMax);
            });
          },
          onPanEnd: (DragEndDetails _) {
            final bool nextRight =
                (_dragLeft + _capsuleWidth / 2.0) >= (maxWidth / 2.0);
            final double nextFraction = topMax > topMin
                ? ((_dragTop - topMin) / (topMax - topMin)).clamp(0.0, 1.0)
                : 1.0;
            setState(() {
              _dockedRight = nextRight;
              _verticalFraction = nextFraction;
              _isDragging = false;
            });
          },
          onPanCancel: () {
            if (_isDragging) {
              setState(() {
                _isDragging = false;
              });
            }
          },
          child: _buildCapsuleButton(
            context: context,
            totalCount: totalCount,
            hasTabs: hasTabs,
            hasSessions: hasSessions,
            menuOpen: menuOpen,
          ),
        );

        return Stack(
          children: <Widget>[
            if (menuOpen)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _closeMenu,
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: 0.14),
                  ),
                ),
              ),
            if (menuOpen && !_isDragging)
              Positioned(
                left: _dockedRight ? null : _edgeMargin,
                right: _dockedRight ? _edgeMargin : null,
                top: openUpward
                    ? null
                    : activeTop + _capsuleHeight + _popoverGap,
                bottom: openUpward
                    ? (maxHeight - activeTop) + _popoverGap
                    : null,
                child: _buildVerticalMenu(
                  context: context,
                  workbenchState: workbenchState,
                  terminalState: terminalState,
                  maxWidth: popoverWidth,
                  maxHeight: popoverMaxHeight,
                ),
              ),
            AnimatedPositioned(
              duration: _isDragging
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              left: _isDragging ? _dragLeft : snappedLeft,
              top: activeTop,
              child: capsule,
            ),
          ],
        );
      },
    );
  }
}
