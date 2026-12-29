import 'package:material_ui/material_ui.dart';

/// 远程运维面板内的高密度紧凑操作按钮（30dp 高度，确保常用操作单行排列）
class RemoteOpsCompactAction extends StatelessWidget {
  /// 构造紧凑操作按钮
  const RemoteOpsCompactAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.tonal = false,
    this.subtle = false,
    this.foregroundColor,
    this.loading = false,
  });

  /// 按钮图标
  final IconData icon;

  /// 按钮文本
  final String label;

  /// 点击回调（为 `null` 时呈禁用态）
  final VoidCallback? onPressed;

  /// 是否使用强调浅底样式
  final bool tonal;

  /// 是否使用柔和次级样式
  final bool subtle;

  /// 自定义前景强调色（未指定时按样式自动推导）
  final Color? foregroundColor;

  /// 是否展示加载中指示器替代图标
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool disabled = onPressed == null;
    final Color defaultFgColor = tonal
        ? colorScheme.onSecondaryContainer
        : (subtle ? colorScheme.onSurfaceVariant : colorScheme.onSurface);
    final Color fgColor = disabled
        ? (foregroundColor ?? colorScheme.onSurface).withValues(alpha: 0.38)
        : (foregroundColor ?? defaultFgColor);
    final Color bgColor = tonal
        ? (disabled
              ? colorScheme.onSurface.withValues(alpha: 0.08)
              : colorScheme.secondaryContainer)
        : (subtle
              ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.45)
              : Colors.transparent);
    final Color borderColor = foregroundColor != null
        ? foregroundColor!.withValues(alpha: disabled ? 0.25 : 0.45)
        : colorScheme.outlineVariant.withValues(alpha: disabled ? 0.45 : 0.85);
    final BorderSide borderSide = (tonal || subtle)
        ? BorderSide.none
        : BorderSide(color: borderColor, width: 0.9);

    return Material(
      color: bgColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: borderSide,
      ),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          height: 30,
          child: Padding(
            // Material 图标字形四周自带留白，左侧收窄 3dp 做视觉居中补偿
            padding: const EdgeInsets.fromLTRB(7, 0, 10, 0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                if (loading)
                  SizedBox(
                    width: 13,
                    height: 13,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      color: fgColor,
                    ),
                  )
                else
                  Icon(icon, size: 14, color: fgColor),
                const SizedBox(width: 3.5),
                Text(
                  label,
                  style: TextStyle(
                    color: fgColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1.0,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
