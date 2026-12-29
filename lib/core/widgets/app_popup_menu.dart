import 'package:material_ui/material_ui.dart';

import '../theme/app_status_colors.dart';

/// 全应用弹出菜单统一宽度约束（最小宽度对齐 3 个 Material 56dp 网格步长）
const BoxConstraints appPopupMenuConstraints = BoxConstraints(
  minWidth: 168,
  maxWidth: 280,
);

/// 菜单项内容区最小宽度（含左右 16dp 内边距后按 56dp 步进对齐至 168dp）
const double _kMenuItemMinContentWidth = 132;

/// 构造统一留白、最小宽度与图标间距的紧凑型弹出菜单项
///
/// 采用 `Row` + 显式内边距替代 `ListTile(dense: true)`，避免左右留白归零及图标与文本间距过大；
/// 同时通过最小内容宽度约束确保短文案菜单保持与全局一致的 168dp 最小宽度。
PopupMenuItem<T> buildAppPopupMenuItem<T>({
  required T value,
  required IconData icon,
  required String label,
  bool enabled = true,
  bool destructive = false,
  Color? iconColor,
  Color? textColor,
  Widget? trailing,
}) {
  final Color? effectiveIconColor = destructive
      ? AppStatusColors.error
      : iconColor;
  final TextStyle? textStyle;
  if (destructive) {
    textStyle = const TextStyle(color: AppStatusColors.error);
  } else if (textColor != null) {
    textStyle = TextStyle(color: textColor, fontWeight: FontWeight.w600);
  } else {
    textStyle = null;
  }

  return PopupMenuItem<T>(
    value: value,
    enabled: enabled,
    height: 44,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minWidth: _kMenuItemMinContentWidth),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 19, color: effectiveIconColor),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textStyle,
            ),
          ),
          if (trailing != null) ...<Widget>[
            const SizedBox(width: 8),
            trailing,
          ],
        ],
      ),
    ),
  );
}
