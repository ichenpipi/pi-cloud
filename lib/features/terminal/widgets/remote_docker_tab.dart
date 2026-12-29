import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../data/remote_docker_service.dart';
import '../models/remote_ops_models.dart';
import '../terminal_session.dart';
import 'remote_log_viewer_page.dart';
import 'remote_ops_compact_action.dart';

/// 远程运维页「Docker 容器」标签视图
///
/// 独立维护容器列表拉取、运行态筛选、名称/镜像搜索、资源统计开关与容器启停/日志/进入终端操作。
class RemoteDockerTab extends StatefulWidget {
  /// 构造 Docker 容器管理子页
  const RemoteDockerTab({
    super.key,
    required this.session,
    required this.useSudo,
    required this.refreshVersion,
    required this.onExecInTerminal,
  });

  /// 当前活跃 SSH 会话
  final TerminalSession? session;

  /// 是否启用 `sudo -n` 执行远程命令
  final bool useSudo;

  /// 外部刷新递增版本号（顶栏刷新或切换 sudo 时触发重拉）
  final int refreshVersion;

  /// 一键向终端发送 `docker exec` 进入容器回调
  final void Function(DockerContainerInfo container) onExecInTerminal;

  @override
  State<RemoteDockerTab> createState() => _RemoteDockerTabState();
}

/// Docker 容器管理子页状态类
class _RemoteDockerTabState extends State<RemoteDockerTab>
    with AutomaticKeepAliveClientMixin<RemoteDockerTab> {
  /// 是否正在刷新 Docker 容器
  bool _loading = false;

  /// 是否同时拉取容器 CPU/内存统计
  bool _includeStats = false;

  /// 容器列表拉取错误文案
  String _error = '';

  /// 容器状态筛选：`all` / `running` / `stopped`
  String _filter = 'all';

  /// 容器名称或镜像搜索词
  String _search = '';

  /// 已拉取的容器列表
  List<DockerContainerInfo> _containers = const <DockerContainerInfo>[];

  /// 正在执行启停操作的容器名集合
  final Set<String> _busyNames = <String>{};

  /// 异步刷新递增序号（用于丢弃过期响应）
  int _requestSeq = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void didUpdateWidget(covariant RemoteDockerTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session ||
        oldWidget.useSudo != widget.useSudo ||
        oldWidget.refreshVersion != widget.refreshVersion) {
      _refresh();
    }
  }

  /// 刷新 Docker 容器列表
  Future<void> _refresh() async {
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
      final List<DockerContainerInfo> list =
          await RemoteDockerService.listDockerContainers(
            session: session,
            useSudo: widget.useSudo,
            includeStats: _includeStats,
          );
      if (!mounted || requestSeq != _requestSeq) {
        return;
      }

      setState(() {
        _containers = list;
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

  /// 执行容器启停或重启（停止与重启前二次确认）
  Future<void> _handleAction(
    DockerContainerInfo container,
    String action,
  ) async {
    final TerminalSession? session = widget.session;
    if (session == null || !session.isConnected) {
      return;
    }

    // 停止与重启属于破坏性操作，执行前二次确认
    if (action == 'stop' || action == 'restart') {
      final bool confirmed = await showDestructiveConfirmDialog(
        context: context,
        title: action == 'stop'
            ? context.l10n.opsStopContainerTitle
            : context.l10n.opsRestartContainerTitle,
        content: context.l10n.opsContainerActionConfirm(container.name, action),
        confirmLabel: action == 'stop'
            ? context.l10n.commonStop
            : context.l10n.commonRestart,
      );
      if (!confirmed || !mounted) {
        return;
      }
    }

    setState(() {
      _busyNames.add(container.name);
    });

    try {
      await RemoteDockerService.runDockerAction(
        session: session,
        containerName: container.name,
        action: action,
        useSudo: widget.useSudo,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.opsActionExecuted(container.name, action),
            ),
          ),
        );
      }
      await _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.opsActionFailed('$error'))),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busyNames.remove(container.name);
        });
      }
    }
  }

  /// 打开指定容器的实时/快照日志查看页
  Future<void> _openLogs(DockerContainerInfo container) async {
    final TerminalSession? session = widget.session;
    if (session == null || !session.isConnected) {
      return;
    }

    await RemoteLogViewerPage.open(
      context,
      title: context.l10n.opsContainerLogsTitle(container.name),
      fetchSnapshot: (int tailLines) => RemoteDockerService.fetchDockerLogs(
        session: session,
        containerName: container.name,
        tailLines: tailLines,
        useSudo: widget.useSudo,
      ),
      openLiveStream: () => RemoteDockerService.openDockerLogStream(
        session: session,
        containerName: container.name,
        tailLines: 80,
        useSudo: widget.useSudo,
      ),
    );
  }

  /// 构建单个 Docker 容器高密度卡片
  Widget _buildContainerCard(
    BuildContext context,
    DockerContainerInfo container,
  ) {
    final bool busy = _busyNames.contains(container.name);
    final Color statusColor = container.isRunning
        ? AppTheme.statusOnline
        : AppTheme.statusNeutral;
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool hasStats =
        container.cpuPercent.isNotEmpty || container.memoryUsage.isNotEmpty;

    return Card(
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
                    shape: BoxShape.circle,
                    color: statusColor,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    container.name,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 6),
                if (busy)
                  const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      container.state,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              container.image,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: 11.5,
                fontFamily: 'monospace',
                color: colorScheme.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  TextSpan(
                    text: container.statusText,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(fontSize: 11.5),
                  ),
                  if (hasStats)
                    TextSpan(
                      text:
                          '  ${context.l10n.opsContainerStats(container.cpuPercent, container.memoryUsage)}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 11.5,
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (container.ports.isNotEmpty) ...<Widget>[
              const SizedBox(height: 2),
              Text(
                context.l10n.opsContainerPorts(container.ports),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontSize: 11,
                  fontFamily: 'monospace',
                  color: colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                if (container.isRunning) ...<Widget>[
                  RemoteOpsCompactAction(
                    tonal: true,
                    icon: Icons.restart_alt_rounded,
                    label: context.l10n.commonRestart,
                    onPressed: busy
                        ? null
                        : () => _handleAction(container, 'restart'),
                  ),
                  RemoteOpsCompactAction(
                    icon: Icons.stop_rounded,
                    label: context.l10n.commonStop,
                    onPressed: busy
                        ? null
                        : () => _handleAction(container, 'stop'),
                  ),
                  RemoteOpsCompactAction(
                    icon: Icons.terminal_rounded,
                    label: context.l10n.commonTerminal,
                    onPressed: () => widget.onExecInTerminal(container),
                  ),
                ] else
                  RemoteOpsCompactAction(
                    tonal: true,
                    icon: Icons.play_arrow_rounded,
                    label: context.l10n.commonStart,
                    onPressed: busy
                        ? null
                        : () => _handleAction(container, 'start'),
                  ),
                RemoteOpsCompactAction(
                  subtle: true,
                  icon: Icons.article_outlined,
                  label: context.l10n.commonLogs,
                  onPressed: () => _openLogs(container),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    // 按状态与搜索关键字过滤可见容器
    final List<DockerContainerInfo> filtered = _containers.where((
      DockerContainerInfo item,
    ) {
      if (_filter == 'running' && !item.isRunning) {
        return false;
      }

      if (_filter == 'stopped' && item.isRunning) {
        return false;
      }

      if (_search.isNotEmpty) {
        final String q = _search.toLowerCase();
        return item.name.toLowerCase().contains(q) ||
            item.image.toLowerCase().contains(q);
      }

      return true;
    }).toList();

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
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: <Widget>[
          TextField(
            style: const TextStyle(fontSize: 13.5),
            decoration: InputDecoration(
              hintText: context.l10n.opsSearchContainerHint,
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
            onChanged: (String v) {
              setState(() {
                _search = v.trim();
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
                    context.l10n.commonAllCount(_containers.length),
                    style: chipTextStyle,
                  ),
                  selected: _filter == 'all',
                  showCheckmark: false,
                  visualDensity: chipDensity,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: chipPadding,
                  labelPadding: chipLabelPadding,
                  onSelected: (_) => setState(() => _filter = 'all'),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: Text(
                    context.l10n.commonRunningCount(
                      _containers
                          .where((DockerContainerInfo c) => c.isRunning)
                          .length,
                    ),
                    style: chipTextStyle,
                  ),
                  selected: _filter == 'running',
                  showCheckmark: false,
                  visualDensity: chipDensity,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: chipPadding,
                  labelPadding: chipLabelPadding,
                  onSelected: (_) => setState(() => _filter = 'running'),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: Text(
                    context.l10n.commonStoppedCount(
                      _containers
                          .where((DockerContainerInfo c) => !c.isRunning)
                          .length,
                    ),
                    style: chipTextStyle,
                  ),
                  selected: _filter == 'stopped',
                  showCheckmark: false,
                  visualDensity: chipDensity,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: chipPadding,
                  labelPadding: chipLabelPadding,
                  onSelected: (_) => setState(() => _filter = 'stopped'),
                ),
                const SizedBox(width: 6),
                FilterChip(
                  label: Text(
                    context.l10n.opsFetchCpuMem,
                    style: chipTextStyle,
                  ),
                  selected: _includeStats,
                  showCheckmark: false,
                  visualDensity: chipDensity,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: chipPadding,
                  labelPadding: chipLabelPadding,
                  onSelected: (bool val) {
                    setState(() {
                      _includeStats = val;
                    });
                    _refresh();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (_error.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      context.l10n.opsFetchContainersFailed,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: AppTheme.statusError,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(_error, style: const TextStyle(fontSize: 12)),
                    const SizedBox(height: 6),
                    Text(
                      context.l10n.opsDockerSudoHint,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            )
          else if (_loading && _containers.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Text(context.l10n.opsNoMatchingContainers),
              ),
            )
          else
            for (final DockerContainerInfo item in filtered) ...<Widget>[
              _buildContainerCard(context, item),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}
