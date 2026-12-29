import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/l10n/app_l10n.dart';
import 'data/sftp_transfer_service.dart';
import 'terminal_session.dart';

/// SFTP 远程文本文件预览与在线编辑页面
///
/// 默认以只读预览模式打开防止误触修改，点击「编辑」切入可写态，
/// 支持行号显示、页内查找替换、脏状态退出确认与保存前可选生成 `.bak` 备份。
class SftpTextEditorPage extends StatefulWidget {
  /// 构造远程文本预览/编辑页
  const SftpTextEditorPage({
    super.key,
    required this.session,
    required this.remotePath,
    required this.fileName,
    required this.initialContent,
  });

  /// 活跃 SSH 会话
  final TerminalSession session;

  /// 远程文件绝对路径
  final String remotePath;

  /// 文件名
  final String fileName;

  /// 初始读取到的文本内容
  final String initialContent;

  /// 打开远程文本预览/编辑页，返回 `true` 表示已保存过改动
  static Future<bool?> open(
    BuildContext context, {
    required TerminalSession session,
    required String remotePath,
    required String fileName,
    required String initialContent,
  }) {
    return Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (BuildContext _) => SftpTextEditorPage(
          session: session,
          remotePath: remotePath,
          fileName: fileName,
          initialContent: initialContent,
        ),
      ),
    );
  }

  @override
  State<SftpTextEditorPage> createState() => _SftpTextEditorPageState();
}

/// 远程文本编辑页面状态类
class _SftpTextEditorPageState extends State<SftpTextEditorPage> {
  /// 文本内容控制器
  late final TextEditingController _contentController;

  /// 查找关键词控制器
  final TextEditingController _findController = TextEditingController();

  /// 替换内容控制器
  final TextEditingController _replaceController = TextEditingController();

  /// 垂直滚动控制器
  final ScrollController _scrollController = ScrollController();

  /// 当前是否处于可编辑模式（默认只读）
  bool _isEditing = false;

  /// 是否展开查找/替换工具条
  bool _showFindBar = false;

  /// 是否正在保存回写
  bool _isSaving = false;

  /// 是否发生过保存成功（用于通知 SFTP 列表刷新）
  bool _savedOnce = false;

  /// 保存前是否自动写入 `.bak` 备份
  bool _createBackup = true;

  /// 当前文本是否相对最后保存态有未保存改动
  bool _isDirty = false;

  /// 最近一次已保存基线内容
  late String _savedBaseline;

  @override
  void initState() {
    super.initState();
    _savedBaseline = widget.initialContent;
    _contentController = TextEditingController(text: widget.initialContent);
    _contentController.addListener(_onContentChanged);
  }

  @override
  void dispose() {
    _contentController.removeListener(_onContentChanged);
    _contentController.dispose();
    _findController.dispose();
    _replaceController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// 监听文本改动更新脏标记
  void _onContentChanged() {
    final bool dirty = _contentController.text != _savedBaseline;
    if (dirty != _isDirty) {
      setState(() {
        _isDirty = dirty;
      });
    }
  }

  /// 在正文中查找下一处匹配并选中高亮
  void _findNext() {
    final String query = _findController.text;
    if (query.isEmpty) {
      return;
    }

    final String fullText = _contentController.text;
    final int startFrom = _contentController.selection.end >= 0
        ? _contentController.selection.end
        : 0;
    int idx = fullText.indexOf(query, startFrom);
    if (idx < 0 && startFrom > 0) {
      idx = fullText.indexOf(query, 0);
    }

    if (idx < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.sftpEditorNoMatch)),
      );
      return;
    }

    _contentController.selection = TextSelection(
      baseOffset: idx,
      extentOffset: idx + query.length,
    );
  }

  /// 替换全部匹配项
  void _replaceAll() {
    final String query = _findController.text;
    if (query.isEmpty) {
      return;
    }

    final String current = _contentController.text;
    if (!current.contains(query)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.sftpEditorNoReplaceMatch)),
      );
      return;
    }

    final int count = query.allMatches(current).length;
    final String updated = current.replaceAll(query, _replaceController.text);
    _contentController.text = updated;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.sftpEditorReplacedCount(count))),
    );
  }

  /// 将修改写回远程文件
  Future<void> _handleSave() async {
    if (_isSaving) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final String text = _contentController.text;
      await SftpTransferService.writeTextFile(
        session: widget.session,
        remotePath: widget.remotePath,
        content: text,
        createBackup: _createBackup,
      );
      if (mounted) {
        setState(() {
          _savedBaseline = text;
          _isDirty = false;
          _savedOnce = true;
          _isSaving = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _createBackup
                  ? context.l10n.sftpEditorSavedWithBak(widget.fileName)
                  : context.l10n.sftpEditorSaved(widget.fileName),
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.sftpEditorSaveFailed('$error'))),
        );
      }
    }
  }

  /// 拦截返回：若存在未保存改动则弹出确认弹窗
  Future<void> _handleExitAttempt() async {
    if (!_isDirty) {
      Navigator.of(context).pop(_savedOnce);
      return;
    }

    final bool? discard = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(dialogContext.l10n.sftpEditorDiscardTitle),
          content: Text(
            dialogContext.l10n.sftpEditorDiscardContent(widget.fileName),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(dialogContext.l10n.sftpEditorContinueEditing),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.statusError,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(dialogContext.l10n.sftpEditorDiscardButton),
            ),
          ],
        );
      },
    );

    if (discard == true && mounted) {
      Navigator.of(context).pop(_savedOnce);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final List<String> lines = _contentController.text.split('\n');

    return PopScope(
      canPop: !_isDirty,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) {
          _handleExitAttempt();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: context.l10n.commonBack,
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: _handleExitAttempt,
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                _isDirty ? '${widget.fileName} *' : widget.fileName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                widget.remotePath,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
          actions: <Widget>[
            IconButton(
              tooltip: _showFindBar
                  ? context.l10n.sftpEditorCollapseFind
                  : context.l10n.sftpEditorFindReplace,
              icon: const Icon(Icons.find_replace_rounded),
              onPressed: () {
                setState(() {
                  _showFindBar = !_showFindBar;
                });
              },
            ),
            if (!_isEditing)
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: () {
                  setState(() {
                    _isEditing = true;
                  });
                },
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: Text(
                  context.l10n.commonEdit,
                  style: const TextStyle(fontSize: 13),
                ),
              )
            else
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: (_isSaving || !_isDirty) ? null : _handleSave,
                icon: _isSaving
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save_outlined, size: 16),
                label: Text(
                  context.l10n.commonSave,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            const SizedBox(width: 8),
          ],
        ),
        body: Column(
          children: <Widget>[
            if (_isEditing)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                color: colorScheme.surfaceContainerLow,
                child: Row(
                  children: <Widget>[
                    Text(
                      context.l10n.sftpEditorModeLines(lines.length),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const Spacer(),
                    Checkbox(
                      value: _createBackup,
                      visualDensity: VisualDensity.compact,
                      onChanged: (bool? val) {
                        setState(() {
                          _createBackup = val == true;
                        });
                      },
                    ),
                    Text(
                      context.l10n.sftpEditorBackupSwitch,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            if (_showFindBar)
              Container(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                color: colorScheme.surfaceContainerHigh,
                child: Column(
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: _findController,
                            decoration: InputDecoration(
                              hintText: context.l10n.sftpEditorFindHint,
                              isDense: true,
                            ),
                            onSubmitted: (_) => _findNext(),
                          ),
                        ),
                        const SizedBox(width: 6),
                        FilledButton.tonal(
                          onPressed: _findNext,
                          child: Text(context.l10n.workbenchFindNext),
                        ),
                      ],
                    ),
                    if (_isEditing) ...<Widget>[
                      const SizedBox(height: 6),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: TextField(
                              controller: _replaceController,
                              decoration: InputDecoration(
                                hintText: context.l10n.sftpEditorReplaceHint,
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          OutlinedButton(
                            onPressed: _replaceAll,
                            child: Text(context.l10n.sftpEditorReplaceAll),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            const Divider(height: 1),
            Expanded(
              child: _isEditing
                  ? Padding(
                      padding: const EdgeInsets.all(12),
                      child: TextField(
                        controller: _contentController,
                        scrollController: _scrollController,
                        maxLines: null,
                        expands: true,
                        textAlignVertical: TextAlignVertical.top,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12.5,
                          height: 1.45,
                        ),
                        decoration: InputDecoration(
                          contentPadding: EdgeInsets.zero,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          hintText: context.l10n.sftpEditorEmptyHint,
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                      itemCount: lines.length,
                      itemBuilder: (BuildContext context, int index) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            SizedBox(
                              width: 40,
                              child: Text(
                                '${index + 1}',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 11.5,
                                  height: 1.45,
                                  color: colorScheme.onSurfaceVariant
                                      .withValues(alpha: 0.65),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: SelectableText(
                                lines[index].isEmpty ? ' ' : lines[index],
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 12.5,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
