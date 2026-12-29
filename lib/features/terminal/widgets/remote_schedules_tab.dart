import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../data/remote_schedules_service.dart';
import '../models/remote_ops_models.dart';
import '../terminal_session.dart';

/// 定时任务来源筛选枚举
enum _ScheduleFilter {
  /// 同时展示 Systemd Timers 与 Crontab 任务
  all,

  /// 仅展示 Systemd Timers
  systemd,

  /// 仅展示 Crontab 任务
  cron,
}

/// 远程主机定时任务查看标签页（Systemd Timers 与 Crontab）
///
/// 复用既有 [TerminalSession] 按需拉取目标主机的 Systemd 定时器与用户/系统 Crontab 配置，
/// 支持关键词筛选、一键复制 Cron 命令及联动查看 Timer 关联服务的 `journalctl` 日志。
class RemoteSchedulesTab extends StatefulWidget {
  /// 构造远程主机定时任务查看标签页
  const RemoteSchedulesTab({
    super.key,
    required this.session,
    required this.useSudo,
    required this.refreshVersion,
    required this.onOpenUnitLogs,
  });

  /// 当前活跃的 SSH 会话
  final TerminalSession? session;

  /// 是否在需要提权的命令前附加 `sudo -n`
  final bool useSudo;

  /// 外部触发刷新的递增版本号
  final int refreshVersion;

  /// 打开指定 Systemd 目标服务日志页的回调
  final Future<void> Function(String unitName, String shortName) onOpenUnitLogs;

  @override
  State<RemoteSchedulesTab> createState() => _RemoteSchedulesTabState();
}

/// 远程主机定时任务查看标签页状态类
class _RemoteSchedulesTabState extends State<RemoteSchedulesTab>
    with AutomaticKeepAliveClientMixin<RemoteSchedulesTab> {
  /// 是否正在加载定时任务数据
  bool _loading = false;

  /// 加载错误信息
  String _error = '';

  /// 最近一次采集到的定时任务快照
  ScheduledTasksSnapshot? _snapshot;

  /// 当前筛选分类
  _ScheduleFilter _filter = _ScheduleFilter.all;

  /// 搜索关键词
  String _search = '';

  /// 异步刷新递增序号（用于丢弃过期响应）
  int _requestSeq = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadSchedules();
  }

  @override
  void didUpdateWidget(covariant RemoteSchedulesTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshVersion != widget.refreshVersion ||
        oldWidget.useSudo != widget.useSudo ||
        oldWidget.session?.id != widget.session?.id) {
      _loadSchedules();
    }
  }

  /// 采集远程主机 Systemd Timers 与 Crontab 定时任务
  Future<void> _loadSchedules() async {
    final TerminalSession? session = widget.session;
    if (session == null || !session.isConnected) {
      return;
    }

    final int requestSeq = ++_requestSeq;
    setState(() {
      _loading = true;
      _error = '';
    });

    try {
      final ScheduledTasksSnapshot data =
          await RemoteSchedulesService.fetchScheduledTasks(
            session: session,
            useSudo: widget.useSudo,
          );
      if (!mounted || requestSeq != _requestSeq) {
        return;
      }

      setState(() {
        _snapshot = data;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || requestSeq != _requestSeq) {
        return;
      }

      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  /// 复制 Cron 命令到剪贴板并弹出轻提示
  Future<void> _copyCommand(String command) async {
    await Clipboard.setData(ClipboardData(text: command));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.opsScheduleCommandCopied)),
      );
    }
  }

  /// 构建单个 Systemd Timer 展示卡片
  Widget _buildTimerCard(BuildContext context, SystemdTimerInfo timer) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Color statusColor = timer.isScheduled
        ? AppTheme.statusOnline
        : colorScheme.onSurfaceVariant;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    timer.shortName,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    timer.isScheduled
                        ? context.l10n.opsScheduleActiveBadge
                        : context.l10n.opsScheduleInactiveBadge,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
            if (timer.activates.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                context.l10n.opsScheduleActivates(timer.activates),
                style: textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                  color: colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: 6),
            _buildMetaRow(
              context: context,
              label: context.l10n.opsScheduleNextRun,
              value: timer.leftText != '-'
                  ? '${timer.nextRun}  (${timer.leftText})'
                  : timer.nextRun,
            ),
            const SizedBox(height: 2),
            _buildMetaRow(
              context: context,
              label: context.l10n.opsScheduleLastRun,
              value: timer.passedText != '-'
                  ? '${timer.lastRun}  (${timer.passedText})'
                  : timer.lastRun,
            ),
            if (timer.activates.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    minimumSize: const Size(0, 30),
                  ),
                  icon: const Icon(Icons.article_outlined, size: 15),
                  label: Text(
                    context.l10n.opsScheduleViewUnitLogs,
                    style: const TextStyle(fontSize: 12),
                  ),
                  onPressed: () {
                    widget.onOpenUnitLogs(
                      timer.activates,
                      timer.activatesShortName,
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 构建单条定时时间键值行
  Widget _buildMetaRow({
    required BuildContext context,
    required String label,
    required String value,
  }) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 48,
          child: Text(
            label,
            style: textTheme.bodySmall?.copyWith(
              fontSize: 11.5,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: textTheme.bodySmall?.copyWith(
              fontFamily: 'monospace',
              fontSize: 11.5,
            ),
          ),
        ),
      ],
    );
  }

  /// 构建单条 Crontab 定时任务卡片
  Widget _buildCronCard(BuildContext context, CronJobEntry job) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer.withValues(
                            alpha: 0.75,
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          job.schedule,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          job.source,
                          style: TextStyle(
                            fontSize: 11,
                            color: colorScheme.onSecondaryContainer,
                          ),
                        ),
                      ),
                      if (job.user.isNotEmpty)
                        Text(
                          job.user,
                          style: textTheme.bodySmall?.copyWith(
                            fontFamily: 'monospace',
                            fontSize: 11.5,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.opsSystemCopyCommand,
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 30,
                    height: 30,
                  ),
                  padding: EdgeInsets.zero,
                  iconSize: 16,
                  icon: const Icon(Icons.copy_rounded),
                  onPressed: () => _copyCommand(job.command),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.5,
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(
                job.command,
                style: textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ScheduledTasksSnapshot? snapshot = _snapshot;

    if (_loading && snapshot == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const CircularProgressIndicator(),
            const SizedBox(height: 12),
            Text(context.l10n.opsScheduleLoading),
          ],
        ),
      );
    }

    final List<SystemdTimerInfo> allTimers =
        snapshot?.timers ?? const <SystemdTimerInfo>[];
    final List<CronJobEntry> allCron =
        snapshot?.cronJobs ?? const <CronJobEntry>[];
    final String query = _search.toLowerCase();

    final List<SystemdTimerInfo> filteredTimers = allTimers.where((
      SystemdTimerInfo item,
    ) {
      if (query.isEmpty) {
        return true;
      }

      return item.unit.toLowerCase().contains(query) ||
          item.activates.toLowerCase().contains(query);
    }).toList();

    final List<CronJobEntry> filteredCron = allCron.where((CronJobEntry item) {
      if (query.isEmpty) {
        return true;
      }

      return item.command.toLowerCase().contains(query) ||
          item.schedule.toLowerCase().contains(query) ||
          item.source.toLowerCase().contains(query) ||
          item.user.toLowerCase().contains(query);
    }).toList();

    final bool showTimers =
        _filter == _ScheduleFilter.all || _filter == _ScheduleFilter.systemd;
    final bool showCron =
        _filter == _ScheduleFilter.all || _filter == _ScheduleFilter.cron;
    final bool isRootUser =
        widget.session?.host.username.trim().toLowerCase() == 'root';

    const VisualDensity chipDensity = VisualDensity(
      horizontal: -2,
      vertical: -3,
    );
    const TextStyle chipTextStyle = TextStyle(fontSize: 12);
    const EdgeInsets chipPadding = EdgeInsets.symmetric(
      horizontal: 4,
      vertical: 8,
    );
    const EdgeInsets chipLabelPadding = EdgeInsets.symmetric(horizontal: 4);

    return RefreshIndicator(
      onRefresh: _loadSchedules,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: <Widget>[
          TextField(
            style: const TextStyle(fontSize: 13.5),
            decoration: InputDecoration(
              hintText: context.l10n.opsScheduleSearchHint,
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
            onChanged: (String value) {
              setState(() {
                _search = value.trim();
              });
            },
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                ChoiceChip(
                  label: Text(
                    context.l10n.commonAllCount(
                      allTimers.length + allCron.length,
                    ),
                    style: chipTextStyle,
                  ),
                  selected: _filter == _ScheduleFilter.all,
                  showCheckmark: false,
                  visualDensity: chipDensity,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: chipPadding,
                  labelPadding: chipLabelPadding,
                  onSelected: (_) {
                    setState(() {
                      _filter = _ScheduleFilter.all;
                    });
                  },
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: Text(
                    context.l10n.opsScheduleSystemdCount(allTimers.length),
                    style: chipTextStyle,
                  ),
                  selected: _filter == _ScheduleFilter.systemd,
                  showCheckmark: false,
                  visualDensity: chipDensity,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: chipPadding,
                  labelPadding: chipLabelPadding,
                  onSelected: (_) {
                    setState(() {
                      _filter = _ScheduleFilter.systemd;
                    });
                  },
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: Text(
                    context.l10n.opsScheduleCronCount(allCron.length),
                    style: chipTextStyle,
                  ),
                  selected: _filter == _ScheduleFilter.cron,
                  showCheckmark: false,
                  visualDensity: chipDensity,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: chipPadding,
                  labelPadding: chipLabelPadding,
                  onSelected: (_) {
                    setState(() {
                      _filter = _ScheduleFilter.cron;
                    });
                  },
                ),
              ],
            ),
          ),
          if (!isRootUser && !widget.useSudo) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              context.l10n.opsScheduleSudoHint,
              style: textTheme.bodySmall?.copyWith(
                fontSize: 11.5,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          if (_loading) ...<Widget>[
            const SizedBox(height: 8),
            const LinearProgressIndicator(minHeight: 2),
          ],
          if (_error.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  context.l10n.opsScheduleFetchFailed(_error),
                  style: const TextStyle(color: AppTheme.statusError),
                ),
              ),
            ),
          ],

          if (showTimers) ...<Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
              child: Text(
                context.l10n.opsScheduleSystemdHeader(filteredTimers.length),
                style: textTheme.labelLarge?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (snapshot != null && !snapshot.systemdAvailable)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    context.l10n.opsScheduleSystemdUnavailable,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else if (filteredTimers.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    context.l10n.opsScheduleNoTimers,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else
              for (final SystemdTimerInfo timer in filteredTimers)
                _buildTimerCard(context, timer),
          ],

          if (showCron) ...<Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
              child: Text(
                context.l10n.opsScheduleCronHeader(filteredCron.length),
                style: textTheme.labelLarge?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (filteredCron.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    context.l10n.opsScheduleNoCron,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else
              for (final CronJobEntry job in filteredCron)
                _buildCronCard(context, job),
          ],
        ],
      ),
    );
  }
}
