import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_l10n.dart';
import '../../../core/utils/url_utils.dart';
import '../workbench_controller.dart';

/// 解析工作台标签在列表与浮层中的语义图标
IconData resolveWorkbenchTabIcon(WorkbenchTab tab) {
  if (tab.isDesktopMode) {
    return Icons.desktop_windows_rounded;
  }
  if (tab.isToolTab) {
    return Icons.build_outlined;
  }

  return Icons.web_asset_rounded;
}

/// 供悬浮垂直列表与底部标签抽屉复用的工作台标签行组件
class WorkbenchTabTile extends StatelessWidget {
  /// 构造工作台标签行
  const WorkbenchTabTile({
    super.key,
    required this.tab,
    required this.isActive,
    required this.onTap,
    required this.onClose,
    this.borderRadius,
    this.backgroundColor,
    this.padding = const EdgeInsets.fromLTRB(14, 11, 8, 11),
  });

  /// 当前渲染的工作台标签数据
  final WorkbenchTab tab;

  /// 是否为当前激活标签
  final bool isActive;

  /// 点击切换到该标签并展开工作台回调
  final VoidCallback onTap;

  /// 点击关闭该标签回调
  final VoidCallback onClose;

  /// 可选外层圆角（卡片式抽屉传入圆角，分隔列表可留空）
  final BorderRadius? borderRadius;

  /// 可选自定义背景色（未传时按 [isActive] 自动配色）
  final Color? backgroundColor;

  /// 行内边距
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Color resolvedBg =
        backgroundColor ??
        (isActive
            ? colorScheme.primaryContainer.withValues(alpha: 0.42)
            : Colors.transparent);

    return Material(
      color: resolvedBg,
      borderRadius: borderRadius,
      clipBehavior: borderRadius != null ? Clip.antiAlias : Clip.none,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: padding,
          child: Row(
            children: <Widget>[
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isActive
                      ? colorScheme.primaryContainer
                      : colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  resolveWorkbenchTabIcon(tab),
                  size: 18,
                  color: isActive
                      ? colorScheme.onPrimaryContainer
                      : colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      tab.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium?.copyWith(
                        fontSize: 14,
                        fontWeight: isActive
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      UrlUtils.stripSchemeAndTrailingSlash(tab.currentUrl),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 36,
                height: 36,
                child: IconButton(
                  tooltip: context.l10n.tabSwitcherCloseTooltip,
                  padding: EdgeInsets.zero,
                  iconSize: 18,
                  color: colorScheme.onSurfaceVariant,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: onClose,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
