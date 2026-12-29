import 'package:material_ui/material_ui.dart';

/// 服务器分类圆角正方形徽章组件
///
/// 统一用于服务列表分类头部、认证门户会话行、终端主机卡片与登录页。
class CategoryBadge extends StatelessWidget {
  /// 构造分类徽章
  const CategoryBadge({
    super.key,
    required this.label,
    required this.colorValue,
    this.size = 36,
  });

  /// 简短徽章文字（如 `PROD`、`DEV`、`APP`）
  final String label;

  /// 主题色 ARGB 值
  final int colorValue;

  /// 正方形边长（默认 `36`）
  final double size;

  @override
  Widget build(BuildContext context) {
    final Color accentColor = Color(colorValue);

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          maxLines: 1,
          style: TextStyle(
            color: accentColor,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}
