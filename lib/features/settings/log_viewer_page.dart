import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/logging/app_logger.dart';
import '../../core/platform/document_picker_channel.dart';
import '../../core/widgets/saved_file_snackbar.dart';

/// 应用内脱敏诊断日志查看与导出页面
///
/// 展示内存环形缓冲中保留的近期运行日志，支持按级别筛选、关键词过滤、
/// 复制文本、分享导出 `.log` 文件与一键清空。
class LogViewerPage extends StatefulWidget {
  /// 构造诊断日志查看页面
  const LogViewerPage({super.key});

  /// 打开诊断日志查看页面
  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (BuildContext _) => const LogViewerPage()),
    );
  }

  @override
  State<LogViewerPage> createState() => _LogViewerPageState();
}

/// 诊断日志查看页面状态类
class _LogViewerPageState extends State<LogViewerPage> {
  /// 当前筛选的日志级别（`null` 表示显示全部级别）
  AppLogLevel? _levelFilter;

  /// 搜索关键词
  String _searchQuery = '';

  /// 搜索框控制器
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// 按当前级别与关键词筛选日志条目（最新日志排在顶部）
  List<AppLogEntry> _filteredEntries() {
    final List<AppLogEntry> all = AppLogger.entries();
    final List<AppLogEntry> result = <AppLogEntry>[];
    final String keyword = _searchQuery.trim().toLowerCase();

    for (int i = all.length - 1; i >= 0; i -= 1) {
      final AppLogEntry item = all[i];
      if (_levelFilter != null && item.level != _levelFilter) {
        continue;
      }

      if (keyword.isNotEmpty) {
        final String full = item.toExportLine().toLowerCase();
        if (!full.contains(keyword)) {
          continue;
        }
      }

      result.add(item);
    }

    return result;
  }

  /// 复制当前筛选结果至系统剪贴板
  Future<void> _copyLogs() async {
    final List<AppLogEntry> visible = _filteredEntries();
    if (visible.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.logViewerNoCopy)));
      return;
    }

    final String text = AppLogger.exportPlainText(
      entries: visible.reversed,
    ).trimRight();
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.logViewerCopied(visible.length))),
      );
    }
  }

  /// 导出当前筛选日志为 `.log` 文件并保存至 `Download/PiCloud`
  Future<void> _exportLogs() async {
    final List<AppLogEntry> visible = _filteredEntries();
    if (visible.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.logViewerNoExport)));
      return;
    }

    try {
      final DateTime now = DateTime.now();
      final String stamp =
          '${now.year}${now.month.toString().padLeft(2, '0')}'
          '${now.day.toString().padLeft(2, '0')}_'
          '${now.hour.toString().padLeft(2, '0')}'
          '${now.minute.toString().padLeft(2, '0')}';
      final String text = AppLogger.exportPlainText(
        entries: visible.reversed,
      ).trimRight();
      final SavedDownloadFile? saved =
          await DocumentPickerChannel.saveTextToDownloads(
            fileName: 'pi-cloud-diag-$stamp.log',
            content: text,
          );
      if (saved != null && mounted) {
        showSavedDownloadSnackBar(
          context: context,
          saved: saved,
          shareText: AppL10n.current.logViewerShareText,
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.logViewerExportFailed('$error'))),
        );
      }
    }
  }

  /// 返回不同日志级别对应的强调颜色
  Color _levelColor(BuildContext context, AppLogLevel level) {
    if (level == AppLogLevel.error) {
      return AppTheme.statusError;
    }

    if (level == AppLogLevel.warn) {
      return AppTheme.statusWarning;
    }

    return Theme.of(context).colorScheme.primary;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.logViewerTitle),
        actions: <Widget>[
          IconButton(
            tooltip: context.l10n.logViewerCopyTooltip,
            icon: const Icon(Icons.copy_all_rounded),
            onPressed: _copyLogs,
          ),
          IconButton(
            tooltip: context.l10n.logViewerExportTooltip,
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: _exportLogs,
          ),
          IconButton(
            tooltip: context.l10n.logViewerClearTooltip,
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () {
              AppLogger.clear();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(context.l10n.logViewerCleared)),
              );
            },
          ),
        ],
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: AppLogger.revision,
        builder: (BuildContext context, int _, Widget? _) {
          final List<AppLogEntry> visible = _filteredEntries();

          return Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Column(
                  children: <Widget>[
                    TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: context.l10n.logViewerFilterHint,
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {
                                    _searchQuery = '';
                                  });
                                },
                              )
                            : null,
                        isDense: true,
                      ),
                      onChanged: (String value) {
                        setState(() {
                          _searchQuery = value;
                        });
                      },
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: <Widget>[
                          _FilterChipItem(
                            label: context.l10n.commonAllCount(
                              AppLogger.entries().length,
                            ),
                            selected: _levelFilter == null,
                            onSelected: () {
                              setState(() {
                                _levelFilter = null;
                              });
                            },
                          ),
                          const SizedBox(width: 8),
                          _FilterChipItem(
                            label: 'INFO',
                            selected: _levelFilter == AppLogLevel.info,
                            onSelected: () {
                              setState(() {
                                _levelFilter = AppLogLevel.info;
                              });
                            },
                          ),
                          const SizedBox(width: 8),
                          _FilterChipItem(
                            label: 'WARN',
                            selected: _levelFilter == AppLogLevel.warn,
                            onSelected: () {
                              setState(() {
                                _levelFilter = AppLogLevel.warn;
                              });
                            },
                          ),
                          const SizedBox(width: 8),
                          _FilterChipItem(
                            label: 'ERROR',
                            selected: _levelFilter == AppLogLevel.error,
                            onSelected: () {
                              setState(() {
                                _levelFilter = AppLogLevel.error;
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: visible.isEmpty
                    ? Center(
                        child: Text(
                          context.l10n.logViewerEmpty,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                        itemCount: visible.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (BuildContext context, int index) {
                          final AppLogEntry item = visible[index];
                          final Color badgeColor = _levelColor(
                            context,
                            item.level,
                          );
                          final String timeText =
                              '${item.timestamp.hour.toString().padLeft(2, '0')}:'
                              '${item.timestamp.minute.toString().padLeft(2, '0')}:'
                              '${item.timestamp.second.toString().padLeft(2, '0')}';

                          return Card(
                            margin: EdgeInsets.zero,
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: badgeColor.withValues(
                                            alpha: 0.14,
                                          ),
                                          borderRadius: BorderRadius.circular(5),
                                        ),
                                        child: Text(
                                          item.levelLabel,
                                          style: TextStyle(
                                            color: badgeColor,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        timeText,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              fontFamily: 'monospace',
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  SelectableText(
                                    item.formattedLine,
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 11.5,
                                      height: 1.35,
                                    ),
                                  ),
                                  if (item.errorText != null &&
                                      item.errorText!.isNotEmpty) ...<Widget>[
                                    const SizedBox(height: 4),
                                    SelectableText(
                                      item.errorText!,
                                      style: const TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 11,
                                        color: AppTheme.statusError,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 日志级别筛选胶囊组件
class _FilterChipItem extends StatelessWidget {
  /// 构造级别筛选胶囊
  const _FilterChipItem({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  /// 胶囊标题
  final String label;

  /// 是否选中
  final bool selected;

  /// 点击回调
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
    );
  }
}
