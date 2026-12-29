import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_l10n.dart';

/// 粘贴配置文本导入底部弹窗
///
/// 与应用内其余表单保持一致的底部抽屉样式，并支持一键填入剪贴板内容。
class PasteJsonSheet extends StatefulWidget {
  /// 构造粘贴配置底部弹窗
  const PasteJsonSheet({super.key});

  /// 弹出粘贴配置底部表单，取消时返回 `null`
  static Future<String?> show(BuildContext context) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (BuildContext _) {
        return const PasteJsonSheet();
      },
    );
  }

  @override
  State<PasteJsonSheet> createState() => _PasteJsonSheetState();
}

/// 粘贴配置底部弹窗状态类
class _PasteJsonSheetState extends State<PasteJsonSheet> {
  /// 配置文本输入控制器
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 一键读取剪贴板文本填入输入框
  Future<void> _pasteFromClipboard() async {
    final ClipboardData? clip = await Clipboard.getData(Clipboard.kTextPlain);
    final String text = clip?.text?.trim() ?? '';
    if (text.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.commonClipboardEmpty)),
        );
      }
      return;
    }

    setState(() {
      _controller.text = text;
    });
  }

  /// 提交输入的配置文本
  void _submit() {
    final String trimmed = _controller.text.trim();
    if (trimmed.isEmpty) {
      return;
    }

    Navigator.of(context).pop(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final double bottomPadding = bottomInset > 0
        ? 20
        : 20 + MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, bottomPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    context.l10n.pasteJsonTitle,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                TextButton.icon(
                  onPressed: _pasteFromClipboard,
                  icon: const Icon(Icons.content_paste_rounded, size: 16),
                  label: Text(context.l10n.pasteJsonFromClipboard),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              maxLines: 8,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
              decoration: InputDecoration(
                hintText: context.l10n.pasteJsonHint,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _submit,
                child: Text(context.l10n.commonNext),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
