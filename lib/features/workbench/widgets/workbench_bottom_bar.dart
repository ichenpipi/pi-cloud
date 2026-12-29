import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_l10n.dart';
import '../../../core/widgets/tab_count_badge.dart';
import '../workbench_controller.dart';

/// 内置浏览器底部固定 5 图标导航栏
///
/// 按移动端单手握持习惯均分排列「后退 / 前进 / 工具面板 / 标签管理 / 首页」五枚纯图标按钮，
/// 并自动承接底部系统手势安全区。
class WorkbenchBottomBar extends StatelessWidget {
  /// 构造内置浏览器底部固定导航栏
  const WorkbenchBottomBar({
    super.key,
    required this.tabCount,
    required this.activeTab,
    required this.onBack,
    required this.onForward,
    required this.onOpenMenu,
    required this.onOpenTabSwitcher,
    required this.onHome,
  });

  /// 底部导航栏内容区固定高度（不含底部系统手势安全区）
  static const double barHeight = 48.0;

  /// 当前已打开标签数量
  final int tabCount;

  /// 当前激活标签
  final WorkbenchTab activeTab;

  /// 网页历史后退回调
  final VoidCallback onBack;

  /// 网页历史前进回调
  final VoidCallback onForward;

  /// 弹出底部工具面板回调
  final VoidCallback onOpenMenu;

  /// 弹出多标签切换抽屉回调
  final VoidCallback onOpenTabSwitcher;

  /// 返回当前服务或工具初始首页回调
  final VoidCallback onHome;

  /// 构建单个均分图标按钮
  Widget _buildSlot(
    BuildContext context, {
    required String tooltip,
    required Widget icon,
    required VoidCallback? onTap,
  }) {
    return Expanded(
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(height: barHeight, child: Center(child: icon)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color activeColor = colorScheme.onSurface;
    final Color disabledColor = colorScheme.onSurface.withValues(alpha: 0.34);
    final double bottomSafeInset = MediaQuery.viewPaddingOf(context).bottom;

    return Material(
      color: colorScheme.surface,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: colorScheme.outlineVariant.withValues(alpha: 0.45),
              width: 0.6,
            ),
          ),
        ),
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomSafeInset),
          child: SizedBox(
            height: barHeight,
            child: Row(
              children: <Widget>[
                _buildSlot(
                  context,
                  tooltip: context.l10n.workbenchMenuBack,
                  icon: Icon(
                    Icons.arrow_back_rounded,
                    size: 22,
                    color: activeTab.canGoBack ? activeColor : disabledColor,
                  ),
                  onTap: activeTab.canGoBack ? onBack : null,
                ),
                _buildSlot(
                  context,
                  tooltip: context.l10n.workbenchMenuForward,
                  icon: Icon(
                    Icons.arrow_forward_rounded,
                    size: 22,
                    color: activeTab.canGoForward ? activeColor : disabledColor,
                  ),
                  onTap: activeTab.canGoForward ? onForward : null,
                ),
                _buildSlot(
                  context,
                  tooltip: context.l10n.workbenchMoreTooltip,
                  icon: Icon(Icons.menu_rounded, size: 23, color: activeColor),
                  onTap: onOpenMenu,
                ),
                _buildSlot(
                  context,
                  tooltip: context.l10n.workbenchTabsTooltip,
                  icon: TabCountBadge(count: tabCount),
                  onTap: onOpenTabSwitcher,
                ),
                _buildSlot(
                  context,
                  tooltip: activeTab.isToolTab
                      ? context.l10n.toolsWebHomeTooltip
                      : context.l10n.workbenchMenuHome,
                  icon: Icon(Icons.home_outlined, size: 23, color: activeColor),
                  onTap: onHome,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
