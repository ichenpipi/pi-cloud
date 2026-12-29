import 'package:material_ui/material_ui.dart';

/// 单个可选颜色项描述
class ColorSwatchOption {
  /// 构造颜色项
  const ColorSwatchOption({required this.colorValue, this.tooltip});

  /// 颜色 ARGB 值
  final int colorValue;

  /// 可选长按/悬停提示名称
  final String? tooltip;
}

/// 圆形主题色板选择器
///
/// 统一用于设置页主题色调、分类编辑标识色与 SSH 主机标识色选择。
class ColorSwatchPicker extends StatelessWidget {
  /// 构造色板选择器
  const ColorSwatchPicker({
    super.key,
    required this.options,
    required this.selectedColorValue,
    required this.onSelected,
    this.itemSize = 34,
  });

  /// 可选颜色项列表
  final List<ColorSwatchOption> options;

  /// 当前选中的颜色 ARGB 值
  final int selectedColorValue;

  /// 选中颜色回调
  final void Function(int colorValue) onSelected;

  /// 单个圆点直径
  final double itemSize;

  @override
  Widget build(BuildContext context) {
    final Color ringColor = Theme.of(context).colorScheme.onSurface;

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: options.map((ColorSwatchOption option) {
        final bool selected = option.colorValue == selectedColorValue;
        final Widget circle = InkWell(
          borderRadius: BorderRadius.circular(itemSize),
          onTap: () => onSelected(option.colorValue),
          child: Container(
            width: itemSize,
            height: itemSize,
            decoration: BoxDecoration(
              color: Color(option.colorValue),
              shape: BoxShape.circle,
              border: selected
                  ? Border.all(color: ringColor, width: 2.5)
                  : null,
            ),
            child: selected
                ? Icon(
                    Icons.check_rounded,
                    size: itemSize * 0.52,
                    color: Colors.white,
                  )
                : null,
          ),
        );

        final String? tip = option.tooltip;
        if (tip != null && tip.isNotEmpty) {
          return Tooltip(message: tip, child: circle);
        }

        return circle;
      }).toList(),
    );
  }
}
