import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/utils/format_utils.dart';
import '../models/remote_system_info.dart';
import 'remote_ops_compact_action.dart';

/// 远程进程列表排序方式枚举
enum RemoteProcessSortBy {
  /// 按 CPU 占用率降序
  cpu,

  /// 按常驻内存占用降序
  memory,
}

/// 远程主机高占用进程子视图
class RemoteSystemProcessesView extends StatelessWidget {
  /// 构造运行进程子视图
  const RemoteSystemProcessesView({
    super.key,
    required this.processes,
    required this.errorText,
    required this.loading,
    required this.searchQuery,
    required this.sortBy,
    required this.expandedPids,
    required this.killingPids,
    required this.onSearchChanged,
    required this.onSortChanged,
    required this.onToggleExpandedPid,
    required this.onKillProcess,
  });

  /// 远程主机运行进程列表
  final List<ProcessInfo> processes;

  /// 进程列表拉取错误信息
  final String errorText;

  /// 是否正在全量刷新
  final bool loading;

  /// 当前搜索关键词
  final String searchQuery;

  /// 当前排序方式
  final RemoteProcessSortBy sortBy;

  /// 当前展开查看完整命令行与操作的 PID 集合
  final Set<int> expandedPids;

  /// 正在发送终止信号的 PID 集合
  final Set<int> killingPids;

  /// 搜索词变更回调
  final ValueChanged<String> onSearchChanged;

  /// 排序方式切换回调
  final ValueChanged<RemoteProcessSortBy> onSortChanged;

  /// 展开或折叠单个进程详情的回调
  final ValueChanged<int> onToggleExpandedPid;

  /// 触发进程终止（`SIGTERM` 或 `SIGKILL`）的回调
  final Future<void> Function(ProcessInfo proc, {required bool force})
  onKillProcess;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final String query = searchQuery.trim().toLowerCase();

    // 过滤、排序并截断至前 50 条高占用进程
    final List<ProcessInfo> filtered = processes.where((ProcessInfo p) {
      if (query.isEmpty) {
        return true;
      }

      return p.command.toLowerCase().contains(query) ||
          p.args.toLowerCase().contains(query) ||
          p.user.toLowerCase().contains(query) ||
          p.pid.toString().contains(query);
    }).toList();

    filtered.sort((ProcessInfo a, ProcessInfo b) {
      if (sortBy == RemoteProcessSortBy.memory) {
        final int byRss = b.rssBytes.compareTo(a.rssBytes);
        if (byRss != 0) {
          return byRss;
        }

        return b.cpuPercent.compareTo(a.cpuPercent);
      }

      final int byCpu = b.cpuPercent.compareTo(a.cpuPercent);
      if (byCpu != 0) {
        return byCpu;
      }

      return b.rssBytes.compareTo(a.rssBytes);
    });

    final List<ProcessInfo> visible = filtered.length > 50
        ? filtered.sublist(0, 50)
        : filtered;

    const VisualDensity chipDensity = VisualDensity(
      horizontal: -2,
      vertical: -3,
    );
    const TextStyle chipTextStyle = TextStyle(fontSize: 12);

    final List<Widget> children = <Widget>[
      TextField(
        style: const TextStyle(fontSize: 13.5),
        decoration: InputDecoration(
          hintText: context.l10n.opsSystemSearchProcessesHint,
          prefixIcon: const Icon(Icons.search_rounded, size: 18),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 36,
            minHeight: 36,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 8,
          ),
          isDense: true,
        ),
        onChanged: onSearchChanged,
      ),
      const SizedBox(height: 6),
      Row(
        children: <Widget>[
          ChoiceChip(
            label: Text(
              context.l10n.opsSystemSortByCpu,
              style: chipTextStyle,
            ),
            selected: sortBy == RemoteProcessSortBy.cpu,
            showCheckmark: false,
            visualDensity: chipDensity,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            onSelected: (_) => onSortChanged(RemoteProcessSortBy.cpu),
          ),
          const SizedBox(width: 6),
          ChoiceChip(
            label: Text(
              context.l10n.opsSystemSortByMemory,
              style: chipTextStyle,
            ),
            selected: sortBy == RemoteProcessSortBy.memory,
            showCheckmark: false,
            visualDensity: chipDensity,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            onSelected: (_) => onSortChanged(RemoteProcessSortBy.memory),
          ),
          const Spacer(),
          Text(
            context.l10n.opsSystemShowingProcesses(
              visible.length,
              filtered.length,
            ),
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
      const SizedBox(height: 6),
    ];

    // 优先展示错误或空态提示
    if (errorText.isNotEmpty) {
      children.add(
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              context.l10n.opsSystemProcessesFailed(errorText),
              style: const TextStyle(
                color: AppTheme.statusError,
                fontSize: 12.5,
              ),
            ),
          ),
        ),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      );
    }

    if (visible.isEmpty && !loading) {
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: Center(
            child: Text(
              context.l10n.opsSystemNoMatchingProcesses,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      );
    }

    // 渲染高占用进程卡片，支持点击展开命令行与终止操作
    for (final ProcessInfo proc in visible) {
      final bool expanded = expandedPids.contains(proc.pid);
      final bool killing = killingPids.contains(proc.pid);
      final Color cpuColor = proc.cpuPercent >= 80
          ? AppTheme.statusError
          : (proc.cpuPercent >= 40 ? AppTheme.statusWarning : scheme.primary);

      children.add(
        Card(
          margin: const EdgeInsets.only(bottom: 6),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => onToggleExpandedPid(proc.pid),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          proc.command,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'CPU ${proc.cpuPercent.toStringAsFixed(1)}%',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: cpuColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'PID ${proc.pid} (${proc.user})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Text(
                        '${FormatUtils.formatBytes(proc.rssBytes)} (${proc.memPercent.toStringAsFixed(1)}%)',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  if (expanded) ...<Widget>[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest.withValues(
                          alpha: 0.6,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: SelectableText(
                        proc.args,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          height: 1.35,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        RemoteOpsCompactAction(
                          icon: Icons.copy_rounded,
                          label: context.l10n.opsSystemCopyCommand,
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: proc.args),
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    context.l10n.opsSystemCommandCopied,
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                        if (proc.pid > 1) ...<Widget>[
                          RemoteOpsCompactAction(
                            icon: Icons.stop_circle_outlined,
                            label: context.l10n.opsSystemTerminateButton,
                            foregroundColor: AppTheme.statusWarning,
                            loading: killing,
                            onPressed: killing
                                ? null
                                : () => onKillProcess(proc, force: false),
                          ),
                          RemoteOpsCompactAction(
                            icon: Icons.dangerous_outlined,
                            label: context.l10n.opsSystemForceKillButton,
                            foregroundColor: AppTheme.statusError,
                            loading: killing,
                            onPressed: killing
                                ? null
                                : () => onKillProcess(proc, force: true),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}
