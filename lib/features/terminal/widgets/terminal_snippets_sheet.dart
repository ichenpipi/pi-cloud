import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/widgets/reorderable_helpers.dart';
import '../../../data/models/terminal_snippet.dart';
import '../terminal_controller.dart';

/// 终端常用指令抽屉
///
/// 支持点击一键发送或执行运维指令，并支持自定义新增与删除常用指令。
class TerminalSnippetsSheet extends ConsumerWidget {
  /// 构造常用指令抽屉
  const TerminalSnippetsSheet({super.key, required this.onExecuteCommand});

  /// 选中并发送最终指令回调（若含模板变量则传入替换后的命令文本）
  final void Function(String command, bool autoExecute) onExecuteCommand;

  /// 弹出常用指令抽屉
  static Future<void> show(
    BuildContext context, {
    required void Function(String command, bool autoExecute) onExecuteCommand,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (BuildContext _) {
        return TerminalSnippetsSheet(onExecuteCommand: onExecuteCommand);
      },
    );
  }

  /// 点击单条指令：若含模板变量则先弹窗填空并预览，否则直接发送
  Future<void> _handleTapSnippet(
    BuildContext context,
    TerminalSnippet item,
  ) async {
    if (!item.hasVariables) {
      Navigator.of(context).pop();
      onExecuteCommand(item.command, item.autoExecute);
      return;
    }

    final ({String command, bool autoExecute})? filled =
        await _SnippetVariableFillDialog.show(context, snippet: item);
    if (filled == null || !context.mounted) {
      return;
    }

    Navigator.of(context).pop();
    onExecuteCommand(filled.command, filled.autoExecute);
  }
  /// 弹出新建常用指令底部表单并保存
  Future<void> _handleAddSnippet(BuildContext context, WidgetRef ref) async {
    final ({String title, String command, bool autoExecute})? created =
        await _AddSnippetSheet.show(context);
    if (created == null) {
      return;
    }

    await ref
        .read(terminalSnippetsProvider.notifier)
        .addSnippet(
          title: created.title,
          command: created.command,
          autoExecute: created.autoExecute,
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<TerminalSnippet>> snippetsAsync = ref.watch(
      terminalSnippetsProvider,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                context.l10n.snippetsTitle,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => _handleAddSnippet(context, ref),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(context.l10n.snippetsAddButton),
              ),
            ],
          ),
          const SizedBox(height: 8),
          snippetsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
            error: (Object err, StackTrace _) => Padding(
              padding: const EdgeInsets.all(16),
              child: Text(context.l10n.snippetsLoadFailed('$err')),
            ),
            data: (List<TerminalSnippet> snippets) {
              if (snippets.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(context.l10n.snippetsEmpty),
                );
              }

              return ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.55,
                ),
                child: ReorderableListView.builder(
                  shrinkWrap: true,
                  buildDefaultDragHandles: false,
                  proxyDecorator:
                      (Widget child, int index, Animation<double> animation) {
                        return buildAppReorderProxyDecorator(
                          child,
                          index,
                          animation,
                          borderRadius: 12,
                        );
                      },
                  onReorderStart: (_) => triggerReorderHaptic(),
                  onReorderItem: (int oldIndex, int newIndex) {
                    ref
                        .read(terminalSnippetsProvider.notifier)
                        .reorderSnippets(oldIndex, newIndex);
                  },
                  itemCount: snippets.length,
                  itemBuilder: (BuildContext context, int index) {
                    final TerminalSnippet item = snippets[index];
                    return ReorderableDelayedDragStartListener(
                      key: ValueKey<String>('snippet_${item.id}'),
                      index: index,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Card(
                          color: Theme.of(
                            context,
                          ).colorScheme.surfaceContainerLow,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: ListTile(
                            dense: true,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            title: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    item.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (item.hasVariables) ...<Widget>[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.tertiaryContainer,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      context.l10n.snippetsTemplateBadge,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onTertiaryContainer,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    item.autoExecute
                                        ? context.l10n.snippetsAutoExecuteLabel
                                        : context.l10n.snippetsFillOnlyLabel,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onPrimaryContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text(
                                item.command,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            trailing: IconButton(
                              tooltip: context.l10n.snippetsDeleteTooltip,
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: AppTheme.statusError,
                              ),
                              onPressed: () {
                                ref
                                    .read(terminalSnippetsProvider.notifier)
                                    .deleteSnippet(item.id);
                              },
                            ),
                            onTap: () => _handleTapSnippet(context, item),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// 新增常用指令底部弹窗
class _AddSnippetSheet extends StatefulWidget {
  /// 构造底部弹窗
  const _AddSnippetSheet();

  /// 弹出新建常用指令底部表单
  static Future<({String title, String command, bool autoExecute})?> show(
    BuildContext context,
  ) {
    return showModalBottomSheet<
      ({String title, String command, bool autoExecute})
    >(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (BuildContext _) => const _AddSnippetSheet(),
    );
  }

  @override
  State<_AddSnippetSheet> createState() => _AddSnippetSheetState();
}

/// 新增常用指令底部弹窗状态类
class _AddSnippetSheetState extends State<_AddSnippetSheet> {
  /// 表单校验键
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  /// 标题控制器
  final TextEditingController _titleController = TextEditingController();

  /// 指令控制器
  final TextEditingController _commandController = TextEditingController();

  /// 是否自动回车执行
  bool _autoExecute = true;

  @override
  void dispose() {
    _titleController.dispose();
    _commandController.dispose();
    super.dispose();
  }

  /// 校验并提交新建指令
  void _submit() {
    final FormState? form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }

    Navigator.of(context).pop((
      title: _titleController.text.trim(),
      command: _commandController.text.trim(),
      autoExecute: _autoExecute,
    ));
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
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                context.l10n.snippetsNewTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _titleController,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: context.l10n.snippetsNameLabel,
                  hintText: context.l10n.snippetsNameHint,
                ),
                validator: (String? value) {
                  if (value == null || value.trim().isEmpty) {
                    return context.l10n.snippetsNameRequired;
                  }

                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _commandController,
                maxLines: 3,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                decoration: InputDecoration(
                  labelText: context.l10n.snippetsCommandLabel,
                  hintText: context.l10n.snippetsCommandHint,
                  helperText: context.l10n.snippetsCommandHelper,
                ),
                validator: (String? value) {
                  if (value == null || value.trim().isEmpty) {
                    return context.l10n.snippetsCommandRequired;
                  }

                  return null;
                },
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(context.l10n.snippetsAutoExecuteSwitch),
                value: _autoExecute,
                onChanged: (bool value) {
                  setState(() {
                    _autoExecute = value;
                  });
                },
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _submit,
                  child: Text(context.l10n.snippetsSaveButton),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 模板指令参数填写与预览弹窗
class _SnippetVariableFillDialog extends StatefulWidget {
  /// 构造参数填写弹窗
  const _SnippetVariableFillDialog({required this.snippet});

  /// 目标模板指令
  final TerminalSnippet snippet;

  /// 弹出参数填写对话框
  static Future<({String command, bool autoExecute})?> show(
    BuildContext context, {
    required TerminalSnippet snippet,
  }) {
    return showDialog<({String command, bool autoExecute})>(
      context: context,
      builder: (BuildContext _) => _SnippetVariableFillDialog(snippet: snippet),
    );
  }

  @override
  State<_SnippetVariableFillDialog> createState() =>
      _SnippetVariableFillDialogState();
}

/// 模板指令参数填写弹窗状态类
class _SnippetVariableFillDialogState
    extends State<_SnippetVariableFillDialog> {
  /// 表单校验键
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  /// 变量列表
  late final List<SnippetVariable> _variables;

  /// 变量名与输入控制器映射
  final Map<String, TextEditingController> _controllers =
      <String, TextEditingController>{};

  /// 是否自动回车执行
  late bool _autoExecute;

  @override
  void initState() {
    super.initState();
    _variables = widget.snippet.variables;
    _autoExecute = widget.snippet.autoExecute;
    for (final SnippetVariable item in _variables) {
      _controllers[item.name] = TextEditingController(text: item.defaultValue);
    }
  }

  @override
  void dispose() {
    for (final TextEditingController ctrl in _controllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  /// 生成实时命令预览文本
  String _buildPreview() {
    final Map<String, String> values = <String, String>{};
    for (final MapEntry<String, TextEditingController> entry
        in _controllers.entries) {
      values[entry.key] = entry.value.text.trim();
    }

    return TerminalSnippet.renderCommand(widget.snippet.command, values);
  }

  /// 校验输入并返回渲染后的最终命令
  void _submit() {
    final FormState? form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }

    Navigator.of(context).pop((
      command: _buildPreview(),
      autoExecute: _autoExecute,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final String preview = _buildPreview();

    return AlertDialog(
      title: Text(widget.snippet.title),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (final SnippetVariable item in _variables) ...<Widget>[
                TextFormField(
                  controller: _controllers[item.name],
                  decoration: InputDecoration(
                    labelText: item.name,
                    hintText: item.defaultValue.isNotEmpty
                        ? context.l10n.snippetsDefaultHint(item.defaultValue)
                        : context.l10n.snippetsInputParamHint(item.name),
                    isDense: true,
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (String? value) {
                    if (value == null || value.trim().isEmpty) {
                      return context.l10n.snippetsInputParamRequired(item.name);
                    }

                    return null;
                  },
                ),
                const SizedBox(height: 10),
              ],
              Text(
                context.l10n.snippetsCommandPreview,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SelectableText(
                  preview,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(context.l10n.snippetsAutoSendSwitch),
                value: _autoExecute,
                onChanged: (bool value) {
                  setState(() {
                    _autoExecute = value;
                  });
                },
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.commonCancel),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(
            _autoExecute
                ? context.l10n.snippetsRunNow
                : context.l10n.snippetsInsertToTerminal,
          ),
        ),
      ],
    );
  }
}
