import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../theme/app_status_colors.dart';

/// 通用内联提示条语义色调枚举
enum AppNoticeTone {
  /// 常规信息提示（主题主色）
  info,

  /// 成功或在线状态
  success,

  /// 警告或需注意状态
  warning,

  /// 错误或失败状态
  error,

  /// 中性提示（离线或普通说明）
  neutral,
}

/// 统一视觉规范的轻量内联提示条组件
///
/// 统一圆角（`10dp`）、淡底色与描边、左右对称留白（`12dp`）、紧凑关闭按钮（避免 Material 3
/// 默认 `48dp` 触控盒撑高单行提示条），并支持加载态前置组件、右侧附加操作与底部可展开详情区。
class AppNoticeBanner extends StatelessWidget {
  /// 构造通用内联提示条
  const AppNoticeBanner({
    super.key,
    required this.message,
    this.tone = AppNoticeTone.info,
    this.icon,
    this.leading,
    this.textColor,
    this.fontWeight = FontWeight.w500,
    this.trailing,
    this.onDismiss,
    this.dismissTooltip,
    this.dismissIconColor,
    this.expandedContent,
    this.margin = EdgeInsets.zero,
  });

  /// 统一容器圆角半径
  static const double borderRadius = 10;

  /// 统一默认前置图标尺寸
  static const double iconSize = 16;

  /// 统一背景淡色透明度
  static const double backgroundAlpha = 0.1;

  /// 统一描边透明度
  static const double borderAlpha = 0.22;

  /// 主提示文案
  final String message;

  /// 语义色调（决定背景、边框与默认图标/文字颜色）
  final AppNoticeTone tone;

  /// 可选前置图标（当 [leading] 未提供时生效）
  final IconData? icon;

  /// 可选自定义前置组件（如小型加载指示器，优先级高于 [icon]）
  final Widget? leading;

  /// 可选主文案颜色覆盖；为空时默认使用对应语义主色
  final Color? textColor;

  /// 主文案字重
  final FontWeight fontWeight;

  /// 可选右侧附加交互组件（位于关闭按钮之前）
  final Widget? trailing;

  /// 可选关闭回调；非空时在右侧渲染紧凑关闭按钮
  final VoidCallback? onDismiss;

  /// 关闭按钮无障碍提示文案
  final String? dismissTooltip;

  /// 可选关闭按钮图标颜色覆盖
  final Color? dismissIconColor;

  /// 可选底部展开内容区（渲染在细分隔线下方）
  final Widget? expandedContent;

  /// 外边距
  final EdgeInsetsGeometry margin;

  /// 根据语义色调解析对应的强调色
  static Color resolveToneColor(BuildContext context, AppNoticeTone tone) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    switch (tone) {
      case AppNoticeTone.info:
        return colorScheme.primary;
      case AppNoticeTone.success:
        return AppTheme.statusOnline;
      case AppNoticeTone.warning:
        return AppStatusColors.warning;
      case AppNoticeTone.error:
        return AppTheme.statusError;
      case AppNoticeTone.neutral:
        return colorScheme.onSurfaceVariant;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Color accentColor = resolveToneColor(context, tone);
    final Color resolvedTextColor = textColor ?? accentColor;
    final Color resolvedDismissColor =
        dismissIconColor ?? colorScheme.onSurfaceVariant;
    final bool hasDismiss = onDismiss != null;

    // 1. 构建前置图标或自定义前置状态组件
    final Widget? resolvedLeading;
    if (leading != null) {
      resolvedLeading = leading;
    } else if (icon != null) {
      resolvedLeading = Icon(icon, size: iconSize, color: accentColor);
    } else {
      resolvedLeading = null;
    }

    // 2. 使用统一内边距与紧凑关闭按钮渲染容器，确保单行与多行提示条留白一致
    return Container(
      width: double.infinity,
      margin: margin,
      padding: EdgeInsets.fromLTRB(12, 8, hasDismiss ? 8 : 12, 8),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: backgroundAlpha),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: accentColor.withValues(alpha: borderAlpha)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (resolvedLeading != null) ...<Widget>[
                resolvedLeading,
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  message,
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    fontWeight: fontWeight,
                    color: resolvedTextColor,
                    height: 1.35,
                  ),
                ),
              ),
              if (trailing != null) ...<Widget>[
                const SizedBox(width: 6),
                trailing!,
              ],
              if (hasDismiss) ...<Widget>[
                const SizedBox(width: 4),
                IconButton(
                  tooltip: dismissTooltip,
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: resolvedDismissColor,
                  ),
                  padding: const EdgeInsets.all(4),
                  constraints: const BoxConstraints.tightFor(
                    width: 24,
                    height: 24,
                  ),
                  onPressed: onDismiss,
                ),
              ],
            ],
          ),
          if (expandedContent != null) ...<Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Divider(
                height: 1,
                color: accentColor.withValues(alpha: 0.18),
              ),
            ),
            const SizedBox(height: 6),
            expandedContent!,
          ],
        ],
      ),
    );
  }
}
