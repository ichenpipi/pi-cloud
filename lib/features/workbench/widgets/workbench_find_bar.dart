import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_l10n.dart';

/// 内置工作台顶部页内查找栏
class WorkbenchFindBar extends StatelessWidget {
  /// 构造页内查找栏
  const WorkbenchFindBar({
    super.key,
    required this.controller,
    required this.activeMatchOrdinal,
    required this.totalMatches,
    required this.onQueryChanged,
    required this.onFindPrevious,
    required this.onFindNext,
    required this.onClose,
  });

  /// 查找关键词输入控制器
  final TextEditingController controller;

  /// 当前高亮命中下标（从 0 开始）
  final int activeMatchOrdinal;

  /// 页面匹配总条数
  final int totalMatches;

  /// 输入关键词变更回调
  final ValueChanged<String> onQueryChanged;

  /// 跳转上一个匹配项回调
  final VoidCallback onFindPrevious;

  /// 跳转下一个匹配项回调
  final VoidCallback onFindNext;

  /// 关闭查找栏回调
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: TextField(
              controller: controller,
              autofocus: true,
              decoration: InputDecoration(
                hintText: context.l10n.workbenchFindHint,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
              ),
              onChanged: onQueryChanged,
            ),
          ),
          if (controller.text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                totalMatches > 0
                    ? '${activeMatchOrdinal + 1}/$totalMatches'
                    : '0/0',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          IconButton(
            tooltip: context.l10n.workbenchFindPrev,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 20),
            onPressed: totalMatches > 0 ? onFindPrevious : null,
          ),
          IconButton(
            tooltip: context.l10n.workbenchFindNext,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
            onPressed: totalMatches > 0 ? onFindNext : null,
          ),
          IconButton(
            tooltip: context.l10n.workbenchCloseFind,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close_rounded, size: 18),
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}
