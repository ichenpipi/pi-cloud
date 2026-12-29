import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_l10n.dart';

/// 终端输出全文搜索底部抽屉
///
/// 独立持有并管理搜索框 [TextEditingController] 生命周期，支持实时关键词过滤与单行复制。
class TerminalOutputSearchSheet extends StatefulWidget {
  /// 构造终端输出搜索抽屉
  const TerminalOutputSearchSheet({super.key, required this.allLines});

  /// 终端缓冲区按行提取的原始输出文本
  final List<String> allLines;

  /// 弹出终端输出全文搜索抽屉
  static Future<void> show(
    BuildContext context, {
    required List<String> allLines,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (BuildContext _) {
        return TerminalOutputSearchSheet(allLines: allLines);
      },
    );
  }

  @override
  State<TerminalOutputSearchSheet> createState() =>
      _TerminalOutputSearchSheetState();
}

/// 终端输出搜索抽屉状态类
class _TerminalOutputSearchSheetState extends State<TerminalOutputSearchSheet> {
  /// 搜索关键词输入框控制器
  final TextEditingController _queryController = TextEditingController();

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  /// 复制单行终端输出并反馈提示
  Future<void> _copyLine(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.terminalLineCopied)),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 根据当前搜索词过滤非空输出行并按最新行倒序排列
    final String keyword = _queryController.text.trim().toLowerCase();
    final List<({int lineNo, String text})> hits =
        <({int lineNo, String text})>[];
    for (int i = 0; i < widget.allLines.length; i += 1) {
      final String line = widget.allLines[i];
      if (line.isEmpty) {
        continue;
      }

      if (keyword.isEmpty || line.toLowerCase().contains(keyword)) {
        hits.add((lineNo: i + 1, text: line));
      }
    }
    final List<({int lineNo, String text})> reversedHits = hits.reversed
        .toList(growable: false);

    // 渲染搜索栏与匹配结果列表
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                context.l10n.terminalSearchOutputTitle,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(
                context.l10n.terminalSearchMatches(reversedHits.length),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _queryController,
            autofocus: true,
            decoration: InputDecoration(
              hintText: context.l10n.terminalSearchHint,
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              isDense: true,
            ),
            onChanged: (_) {
              setState(() {});
            },
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.48,
            child: reversedHits.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(context.l10n.terminalSearchNoMatch),
                    ),
                  )
                : ListView.separated(
                    itemCount: reversedHits.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (BuildContext _, int idx) {
                      final ({int lineNo, String text}) row = reversedHits[idx];
                      return ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 4,
                        ),
                        leading: Text(
                          'L${row.lineNo}',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(fontFamily: 'monospace'),
                        ),
                        title: Text(
                          row.text,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                          ),
                        ),
                        trailing: IconButton(
                          tooltip: context.l10n.terminalCopyLineTooltip,
                          icon: const Icon(Icons.copy_rounded, size: 16),
                          onPressed: () => _copyLine(row.text),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
