import 'package:material_ui/material_ui.dart';

/// 仿 Chrome 安卓版风格的圆角方框计数图标
///
/// 统一用于工作台多标签计数按钮与终端多会话计数按钮。
class TabCountBadge extends StatelessWidget {
  /// 构造计数图标
  const TabCountBadge({super.key, required this.count});

  /// 当前已打开标签或会话数量
  final int count;

  @override
  Widget build(BuildContext context) {
    final Color foreground = Theme.of(context).colorScheme.onSurface;

    return Container(
      width: 19,
      height: 19,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4.5),
        border: Border.all(color: foreground, width: 1.8),
      ),
      child: Text(
        '$count',
        style: TextStyle(
          fontSize: 10.5,
          height: 1.0,
          fontWeight: FontWeight.w700,
          color: foreground,
        ),
      ),
    );
  }
}
