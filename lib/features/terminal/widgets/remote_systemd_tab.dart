import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/di_providers.dart';
import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/reorderable_helpers.dart';
import '../../../core/utils/format_utils.dart';
import '../data/remote_systemd_service.dart';
import '../models/remote_ops_models.dart';
import '../terminal_session.dart';
import 'remote_ops_compact_action.dart';

/// 远程运维页「Systemd 服务」标签视图
///
/// 负责维护按主机持久化的关注服务列表、服务启停重载、扫描发现添加以及联动查看 `journalctl` 日志。
class RemoteSystemdTab extends ConsumerStatefulWidget {
  /// 构造 Systemd 服务管理子页
  const RemoteSystemdTab({
    super.key,
    required this.hostId,
    required this.session,
    required this.useSudo,
    required this.refreshVersion,
    required this.onOpenUnitLogs,
  });

  /// 目标 SSH 主机 ID（用于读写该主机的关注服务列表）
  final String hostId;

  /// 当前活跃 SSH 会话
  final TerminalSession? session;

  /// 是否启用 `sudo -n` 执行远程命令
  final bool useSudo;

  /// 外部刷新递增版本号
  final int refreshVersion;

  /// 打开指定服务 `journalctl` 日志页的回调
  final Future<void> Function(String unitName, String shortName) onOpenUnitLogs;

  @override
  ConsumerState<RemoteSystemdTab> createState() => _RemoteSystemdTabState();
}

/// Systemd 服务管理子页状态类
class _RemoteSystemdTabState extends ConsumerState<RemoteSystemdTab>
    with AutomaticKeepAliveClientMixin<RemoteSystemdTab> {
  /// 是否正在刷新服务状态
  bool _loading = false;

  /// 服务拉取错误文案
  String _error = '';

  /// 当前主机关注的服务短名清单
  List<String> _trackedUnits = const <String>[];

  /// 拉取到的服务状态列表
  List<SystemdUnitInfo> _units = const <SystemdUnitInfo>[];

  /// 正在执行启停操作的服务单元名集合
  final Set<String> _busyUnits = <String>{};

  /// 异步刷新递增序号（用于丢弃过期响应）
  int _requestSeq = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _initAndRefresh();
  }

  @override
  void didUpdateWidget(covariant RemoteSystemdTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hostId != widget.hostId) {
      _initAndRefresh();
    } else if (oldWidget.session != widget.session ||
        oldWidget.useSudo != widget.useSudo ||
        oldWidget.refreshVersion != widget.refreshVersion) {
      _refresh();
    }
  }

  /// 加载当前主机持久化的关注清单并拉取远端服务状态
  Future<void> _initAndRefresh() async {
    final List<String> savedUnits = await ref
        .read(terminalRepositoryProvider)
        .loadTrackedSystemdServices(widget.hostId);
    if (!mounted) {
      return;
    }

    setState(() {
      _trackedUnits = savedUnits;
    });
    await _refresh();
  }

  /// 刷新当前关注 Systemd 服务状态列表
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
      final List<SystemdUnitInfo> list =
          await RemoteSystemdService.listTrackedSystemdUnits(
            session: session,
            unitNames: _trackedUnits,
            useSudo: widget.useSudo,
          );
      if (!mounted || requestSeq != _requestSeq) {
        return;
      }

      setState(() {
        _units = list;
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

  /// 添加一个关注服务短名并立即触发远端状态刷新
  Future<void> _addTrackedUnit(String rawName) async {
    final String clean = rawName.trim().replaceAll('.service', '');
    if (clean.isEmpty || _trackedUnits.contains(clean)) {
      return;
    }

    final List<String> next = <String>[..._trackedUnits, clean];
    await ref
        .read(terminalRepositoryProvider)
        .saveTrackedSystemdServices(widget.hostId, next);
    if (!mounted) {
      return;
    }

    setState(() {
      _trackedUnits = next;
    });
    unawaited(_refresh());
  }

  /// 从关注清单移除某个 Systemd 服务
  Future<void> _removeTrackedUnit(String shortName) async {
    final List<String> next = _trackedUnits
        .where((String u) => u != shortName && u != '$shortName.service')
        .toList();
    await ref
        .read(terminalRepositoryProvider)
        .saveTrackedSystemdServices(widget.hostId, next);
    if (mounted) {
      setState(() {
        _trackedUnits = next;
        _units = _units
            .where((SystemdUnitInfo u) => u.shortName != shortName)
            .toList();
      });
    }
  }

  /// 按拖拽起止下标重排关注 Systemd 服务顺序并持久化
  Future<void> _reorderTrackedUnits(int oldIndex, int newIndex) async {
    // 重排当前已加载的展示列表
    final List<SystemdUnitInfo>? reorderedUnits =
        reorderListItem<SystemdUnitInfo>(_units, oldIndex, newIndex);
    if (reorderedUnits == null) {
      return;
    }

    // 同步推导持久化清单顺序并保留未被远端返回的其余关注项
    final List<String> reorderedNames = reorderedUnits
        .map((SystemdUnitInfo unit) => unit.shortName)
        .toList();
    final Set<String> seenNames = reorderedNames.toSet();
    final List<String> nextTracked = <String>[
      ...reorderedNames,
      for (final String tracked in _trackedUnits)
        if (!seenNames.contains(tracked.replaceAll('.service', ''))) tracked,
    ];

    setState(() {
      _units = reorderedUnits;
      _trackedUnits = nextTracked;
    });
    await ref
        .read(terminalRepositoryProvider)
        .saveTrackedSystemdServices(widget.hostId, nextTracked);
  }

  /// 执行 Systemd 服务控制操作
  Future<void> _handleAction(SystemdUnitInfo unit, String action) async {
    final TerminalSession? session = widget.session;
    if (session == null || !session.isConnected) {
      return;
    }

    // 停止与重启属于破坏性操作，执行前二次确认
    if (action == 'stop' || action == 'restart') {
      final bool confirmed = await showDestructiveConfirmDialog(
        context: context,
        title: action == 'stop'
            ? context.l10n.opsStopServiceTitle
            : context.l10n.opsRestartServiceTitle,
        content: context.l10n.opsServiceActionConfirm(unit.shortName, action),
        confirmLabel: action == 'stop'
            ? context.l10n.commonStop
            : context.l10n.commonRestart,
      );
      if (!confirmed || !mounted) {
        return;
      }
    }

    setState(() {
      _busyUnits.add(unit.unitName);
    });

    try {
      await RemoteSystemdService.runSystemdAction(
        session: session,
        unitName: unit.unitName,
        action: action,
        useSudo: widget.useSudo,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.opsActionExecuted(unit.shortName, action),
            ),
          ),
        );
      }
      await _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.opsExecFailed('$error'))),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busyUnits.remove(unit.unitName);
        });
      }
    }
  }

  /// 弹出添加或扫描关注 Systemd 服务的底部抽屉
  Future<void> _openAddUnitSheet() async {
    final TerminalSession? session = widget.session;
    if (session == null || !session.isConnected) {
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (BuildContext _) {
        return _AddTrackedSystemdSheet(
          session: session,
          useSudo: widget.useSudo,
          trackedUnitsProvider: () => _trackedUnits,
          onAddUnit: _addTrackedUnit,
        );
      },
    );
  }

  /// 构建单个 Systemd 服务高密度状态卡片
  Widget _buildUnitCard(BuildContext context, SystemdUnitInfo unit) {
    final bool busy = _busyUnits.contains(unit.unitName);
    final Color statusColor = unit.isActive
        ? AppTheme.statusOnline
        : (unit.isFailed ? AppTheme.statusError : AppTheme.statusNeutral);
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 9, 10, 10),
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
                    unit.shortName,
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
                      '${unit.activeState} (${unit.subState})',
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: context.l10n.opsRemoveTrackedTooltip,
                  constraints: const BoxConstraints.tightFor(
                    width: 26,
                    height: 26,
                  ),
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  iconSize: 16,
                  color: colorScheme.onSurfaceVariant,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => _removeTrackedUnit(unit.shortName),
                ),
              ],
            ),
            if (unit.description.isNotEmpty) ...<Widget>[
              const SizedBox(height: 2),
              Text(
                unit.description,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 11.5,
                  color: colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: 2),
            Text(
              '${context.l10n.opsUnitAutoStart(unit.unitFileState.isEmpty ? '-' : unit.unitFileState)}'
              '${unit.memoryBytes != null ? context.l10n.opsUnitMemorySuffix(FormatUtils.formatBytes(unit.memoryBytes)) : ''}',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontSize: 11.5,
                color: colorScheme.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                if (unit.isActive) ...<Widget>[
                  RemoteOpsCompactAction(
                    tonal: true,
                    icon: Icons.restart_alt_rounded,
                    label: context.l10n.commonRestart,
                    onPressed: busy
                        ? null
                        : () => _handleAction(unit, 'restart'),
                  ),
                  RemoteOpsCompactAction(
                    icon: Icons.sync_rounded,
                    label: context.l10n.commonReload,
                    onPressed: busy
                        ? null
                        : () => _handleAction(unit, 'reload'),
                  ),
                  RemoteOpsCompactAction(
                    icon: Icons.stop_rounded,
                    label: context.l10n.commonStop,
                    onPressed: busy ? null : () => _handleAction(unit, 'stop'),
                  ),
                ] else
                  RemoteOpsCompactAction(
                    tonal: true,
                    icon: Icons.play_arrow_rounded,
                    label: context.l10n.commonStart,
                    onPressed: busy ? null : () => _handleAction(unit, 'start'),
                  ),
                RemoteOpsCompactAction(
                  subtle: true,
                  icon: Icons.article_outlined,
                  label: context.l10n.commonLogs,
                  onPressed: () =>
                      widget.onOpenUnitLogs(unit.unitName, unit.shortName),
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

    final Widget header = Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: <Widget>[
          Text(
            context.l10n.opsTrackedUnitsHeader(_trackedUnits.length),
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          RemoteOpsCompactAction(
            tonal: true,
            icon: Icons.add_rounded,
            label: context.l10n.opsAddScanUnitsButton,
            onPressed: _openAddUnitSheet,
          ),
        ],
      ),
    );

    final bool showReorderableList =
        _error.isEmpty && !(_loading && _units.isEmpty) && _units.isNotEmpty;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: showReorderableList
          ? ReorderableListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
              buildDefaultDragHandles: false,
              proxyDecorator: buildAppReorderProxyDecorator,
              onReorderStart: (_) => triggerReorderHaptic(),
              onReorderItem: _reorderTrackedUnits,
              header: header,
              itemCount: _units.length,
              itemBuilder: (BuildContext itemContext, int index) {
                final SystemdUnitInfo unit = _units[index];
                return ReorderableDelayedDragStartListener(
                  key: ValueKey<String>('systemd_${unit.unitName}'),
                  index: index,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _buildUnitCard(itemContext, unit),
                  ),
                );
              },
            )
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
              children: <Widget>[
                header,
                if (_error.isNotEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        context.l10n.opsFetchSystemdFailed(_error),
                        style: const TextStyle(color: AppTheme.statusError),
                      ),
                    ),
                  )
                else if (_loading && _units.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Center(child: Text(context.l10n.opsNoTrackedUnits)),
                  ),
              ],
            ),
    );
  }
}

/// 添加或扫描远端 Systemd 服务的底部抽屉组件（独立托管输入控制器生命周期）
class _AddTrackedSystemdSheet extends StatefulWidget {
  /// 构造添加关注服务抽屉
  const _AddTrackedSystemdSheet({
    required this.session,
    required this.useSudo,
    required this.trackedUnitsProvider,
    required this.onAddUnit,
  });

  /// 当前活跃 SSH 会话
  final TerminalSession session;

  /// 是否使用 sudo 执行扫描
  final bool useSudo;

  /// 获取最新已关注服务列表的回调
  final List<String> Function() trackedUnitsProvider;

  /// 添加关注服务回调
  final Future<void> Function(String name) onAddUnit;

  @override
  State<_AddTrackedSystemdSheet> createState() =>
      _AddTrackedSystemdSheetState();
}

/// 添加关注服务抽屉状态类
class _AddTrackedSystemdSheetState extends State<_AddTrackedSystemdSheet> {
  /// 手动输入服务名控制器
  final TextEditingController _manualController = TextEditingController();

  /// 扫描发现的远端服务列表
  List<DiscoveredSystemdUnit> _discovered = const <DiscoveredSystemdUnit>[];

  /// 是否正在扫描主机全部服务
  bool _scanning = false;

  /// 扫描错误信息
  String _scanError = '';

  /// 扫描结果过滤词
  String _filter = '';

  @override
  void dispose() {
    _manualController.dispose();
    super.dispose();
  }

  /// 添加服务名称并刷新抽屉状态
  Future<void> _handleAdd(String rawName) async {
    await widget.onAddUnit(rawName);
    if (mounted) {
      setState(() {});
    }
  }

  /// 扫描远程主机全部 Systemd 服务
  Future<void> _scanAllUnits() async {
    setState(() {
      _scanning = true;
      _scanError = '';
    });

    try {
      final List<DiscoveredSystemdUnit> found =
          await RemoteSystemdService.discoverSystemdServices(
            session: widget.session,
            useSudo: widget.useSudo,
          );
      if (mounted) {
        setState(() {
          _discovered = found;
          _scanning = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _scanError = error.toString();
          _scanning = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<String> tracked = widget.trackedUnitsProvider();
    final List<DiscoveredSystemdUnit> filtered = _discovered.where((
      DiscoveredSystemdUnit item,
    ) {
      if (_filter.isEmpty) {
        return true;
      }

      return item.unitName.toLowerCase().contains(_filter) ||
          item.description.toLowerCase().contains(_filter);
    }).toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            context.l10n.opsAddTrackedUnitTitle,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _manualController,
                  decoration: InputDecoration(
                    hintText: context.l10n.opsUnitNameHint,
                    isDense: true,
                  ),
                  onSubmitted: (String value) async {
                    await _handleAdd(value);
                    _manualController.clear();
                  },
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () async {
                  await _handleAdd(_manualController.text);
                  _manualController.clear();
                },
                child: Text(context.l10n.commonAdd),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: _scanning ? null : _scanAllUnits,
                icon: _scanning
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.radar_rounded, size: 18),
                label: Text(context.l10n.opsScanAllUnits),
              ),
              if (_discovered.isNotEmpty) ...<Widget>[
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: context.l10n.opsFilterScanHint,
                      isDense: true,
                    ),
                    onChanged: (String v) {
                      setState(() {
                        _filter = v.trim().toLowerCase();
                      });
                    },
                  ),
                ),
              ],
            ],
          ),
          if (_scanError.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              _scanError,
              style: const TextStyle(color: AppTheme.statusError),
            ),
          ],
          if (filtered.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.4,
              child: ListView.builder(
                itemCount: filtered.length,
                itemBuilder: (BuildContext _, int idx) {
                  final DiscoveredSystemdUnit item = filtered[idx];
                  final bool added = tracked.contains(item.unitName);
                  return ListTile(
                    dense: true,
                    title: Text(item.unitName),
                    subtitle: Text(
                      item.description.trim().isEmpty
                          ? item.activeState
                          : '${item.activeState} - ${item.description}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: added
                        ? const Icon(
                            Icons.check_rounded,
                            color: AppTheme.statusOnline,
                          )
                        : IconButton(
                            icon: const Icon(Icons.add_circle_outline),
                            onPressed: () => _handleAdd(item.unitName),
                          ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
