import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_l10n.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../data/remote_system_service.dart';
import '../models/remote_ops_models.dart';
import '../terminal_session.dart';
import 'remote_system_disks_view.dart';
import 'remote_system_overview_card.dart';
import 'remote_system_ports_view.dart';
import 'remote_system_processes_view.dart';

/// 系统快览内部子视图枚举
enum _SystemSection {
  /// 磁盘分区与大目录占用
  disks,

  /// 网络监听端口
  ports,

  /// 运行进程列表
  processes,
}

/// 远程主机系统快览标签页（主机概览、磁盘占用、监听端口与高占用进程）
///
/// 通过既有 [TerminalSession] 按需并发采集系统指标，零服务端侵入。
class RemoteSystemTab extends StatefulWidget {
  /// 构造远程主机系统快览标签页
  const RemoteSystemTab({
    super.key,
    required this.session,
    required this.useSudo,
    required this.refreshVersion,
    required this.onOpenSftpPath,
  });

  /// 当前活跃的 SSH 会话
  final TerminalSession? session;

  /// 是否在需要提权的命令前附加 `sudo -n`
  final bool useSudo;

  /// 外部触发刷新的递增版本号
  final int refreshVersion;

  /// 点击挂载点或子目录后在 SFTP 中打开指定路径的回调
  final Future<void> Function(String path) onOpenSftpPath;

  @override
  State<RemoteSystemTab> createState() => _RemoteSystemTabState();
}

/// 远程主机系统快览标签页状态类
class _RemoteSystemTabState extends State<RemoteSystemTab>
    with AutomaticKeepAliveClientMixin<RemoteSystemTab> {
  /// 当前选中的内部子视图
  _SystemSection _section = _SystemSection.disks;

  /// 是否正在全量刷新系统快览
  bool _loading = false;

  /// 异步刷新递增序号（用于丢弃过期响应）
  int _requestSeq = 0;

  /// 顶部系统概览快照
  SystemOverviewSnapshot? _overview;

  /// 概览拉取错误
  String _overviewError = '';

  /// 磁盘挂载点列表
  List<DiskUsageInfo> _disks = const <DiskUsageInfo>[];

  /// 磁盘拉取错误
  String _disksError = '';

  /// 是否显示虚拟或临时文件系统挂载
  bool _showVirtualDisks = false;

  /// 正在按需扫描一级子目录占用的挂载点集合
  final Set<String> _scanningMounts = <String>{};

  /// 已扫描出的各挂载点 Top 子目录映射
  final Map<String, List<DirectoryUsageEntry>> _topDirsByMount =
      <String, List<DirectoryUsageEntry>>{};

  /// 挂载点目录扫描错误信息映射
  final Map<String, String> _scanErrorByMount = <String, String>{};

  /// 监听端口列表
  List<ListeningPortInfo> _ports = const <ListeningPortInfo>[];

  /// 监听端口拉取错误
  String _portsError = '';

  /// 监听端口搜索词
  String _portSearch = '';

  /// 是否仅展示公开监听（非回环地址）的端口
  bool _onlyPublicPorts = false;

  /// 进程列表
  List<ProcessInfo> _processes = const <ProcessInfo>[];

  /// 进程列表拉取错误
  String _processesError = '';

  /// 进程搜索词
  String _processSearch = '';

  /// 当前进程排序字段
  RemoteProcessSortBy _processSortBy = RemoteProcessSortBy.cpu;

  /// 当前展开查看完整命令行与操作的进程 PID 集合
  final Set<int> _expandedPids = <int>{};

  /// 正在执行终止操作的进程 PID 集合
  final Set<int> _killingPids = <int>{};

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    unawaited(_refreshAll());
  }

  @override
  void didUpdateWidget(covariant RemoteSystemTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool sessionChanged = oldWidget.session != widget.session;
    final bool refreshRequested =
        oldWidget.refreshVersion != widget.refreshVersion;
    final bool sudoChanged = oldWidget.useSudo != widget.useSudo;
    if (sessionChanged || refreshRequested || sudoChanged) {
      unawaited(_refreshAll());
    }
  }

  /// 并发刷新主机概览、磁盘、监听端口与进程列表
  Future<void> _refreshAll() async {
    final TerminalSession? session = widget.session;
    if (session == null || !session.isConnected) {
      return;
    }

    final int requestSeq = ++_requestSeq;
    setState(() {
      _loading = true;
    });

    await Future.wait<void>(<Future<void>>[
      _loadOverview(session, requestSeq),
      _loadDisks(session, requestSeq),
      _loadPorts(session, requestSeq),
      _loadProcesses(session, requestSeq),
    ]);

    if (!mounted || requestSeq != _requestSeq) {
      return;
    }

    setState(() {
      _loading = false;
    });
  }

  /// 加载顶部主机概览快照
  Future<void> _loadOverview(TerminalSession session, int requestSeq) async {
    try {
      final SystemOverviewSnapshot snapshot =
          await RemoteSystemService.fetchSystemOverview(session: session);
      if (!mounted || requestSeq != _requestSeq) {
        return;
      }

      setState(() {
        _overview = snapshot;
        _overviewError = '';
      });
    } catch (error) {
      if (!mounted || requestSeq != _requestSeq) {
        return;
      }

      setState(() {
        _overviewError = error.toString();
      });
    }
  }

  /// 加载磁盘分区占用列表
  Future<void> _loadDisks(TerminalSession session, int requestSeq) async {
    try {
      final List<DiskUsageInfo> list = await RemoteSystemService.listDiskUsage(
        session: session,
      );
      if (!mounted || requestSeq != _requestSeq) {
        return;
      }

      setState(() {
        _disks = list;
        _disksError = '';
      });
    } catch (error) {
      if (!mounted || requestSeq != _requestSeq) {
        return;
      }

      setState(() {
        _disksError = error.toString();
      });
    }
  }

  /// 加载网络监听端口列表
  Future<void> _loadPorts(TerminalSession session, int requestSeq) async {
    try {
      final List<ListeningPortInfo> list =
          await RemoteSystemService.listListeningPorts(
            session: session,
            useSudo: widget.useSudo,
          );
      if (!mounted || requestSeq != _requestSeq) {
        return;
      }

      setState(() {
        _ports = list;
        _portsError = '';
      });
    } catch (error) {
      if (!mounted || requestSeq != _requestSeq) {
        return;
      }

      setState(() {
        _portsError = error.toString();
      });
    }
  }

  /// 加载运行进程列表
  Future<void> _loadProcesses(TerminalSession session, int requestSeq) async {
    try {
      final List<ProcessInfo> list = await RemoteSystemService.listProcesses(
        session: session,
      );
      if (!mounted || requestSeq != _requestSeq) {
        return;
      }

      setState(() {
        _processes = list;
        _processesError = '';
      });
    } catch (error) {
      if (!mounted || requestSeq != _requestSeq) {
        return;
      }

      setState(() {
        _processesError = error.toString();
      });
    }
  }

  /// 按需扫描指定挂载点下占用空间前 10 的一级子目录
  Future<void> _scanMountTopDirs(String mountPoint) async {
    final TerminalSession? session = widget.session;
    if (session == null ||
        !session.isConnected ||
        _scanningMounts.contains(mountPoint)) {
      return;
    }

    final int requestSeq = _requestSeq;
    setState(() {
      _scanningMounts.add(mountPoint);
      _scanErrorByMount.remove(mountPoint);
    });

    try {
      final List<DirectoryUsageEntry> dirs =
          await RemoteSystemService.scanTopDirectories(
            session: session,
            mountPoint: mountPoint,
            useSudo: widget.useSudo,
          );
      if (!mounted) {
        return;
      }

      setState(() {
        if (requestSeq == _requestSeq) {
          _topDirsByMount[mountPoint] = dirs;
        }
        _scanningMounts.remove(mountPoint);
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        if (requestSeq == _requestSeq) {
          _scanErrorByMount[mountPoint] = error.toString();
        }
        _scanningMounts.remove(mountPoint);
      });
    }
  }

  /// 经二次确认后向指定远程进程发送终止信号
  Future<void> _confirmAndKillProcess(
    ProcessInfo proc, {
    required bool force,
  }) async {
    final TerminalSession? session = widget.session;
    if (session == null || !session.isConnected || proc.pid <= 1) {
      return;
    }

    // 二次确认破坏性终止操作
    final String signalLabel = force ? 'SIGKILL' : 'SIGTERM';
    final bool confirmed = await showDestructiveConfirmDialog(
      context: context,
      title: force
          ? context.l10n.opsSystemForceKillTitle
          : context.l10n.opsSystemTerminateTitle,
      content: context.l10n.opsSystemKillConfirm(
        proc.command,
        proc.pid,
        signalLabel,
      ),
      confirmLabel: force
          ? context.l10n.opsSystemForceKillButton
          : context.l10n.opsSystemTerminateButton,
    );
    if (!confirmed || !mounted) {
      return;
    }

    setState(() {
      _killingPids.add(proc.pid);
    });

    // 发送终止信号并在成功后刷新进程列表
    try {
      await RemoteSystemService.killProcess(
        session: session,
        pid: proc.pid,
        force: force,
        useSudo: widget.useSudo,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.opsSystemKillSent(proc.pid, signalLabel),
            ),
          ),
        );
      }
      await _loadProcesses(session, _requestSeq);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.opsActionFailed('$error'))),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _killingPids.remove(proc.pid);
        });
      }
    }
  }

  /// 构建磁盘 / 端口 / 进程三段子视图切换条
  Widget _buildSectionSelector(BuildContext context) {
    final int visibleDiskCount = _showVirtualDisks
        ? _disks.length
        : _disks.where((DiskUsageInfo d) => !d.isVirtual).length;
    const VisualDensity chipDensity = VisualDensity(
      horizontal: -2,
      vertical: -3,
    );
    const TextStyle chipTextStyle = TextStyle(fontSize: 12);
    const EdgeInsets chipPadding = EdgeInsets.symmetric(
      horizontal: 6,
      vertical: 8,
    );
    const EdgeInsets chipLabelPadding = EdgeInsets.symmetric(horizontal: 4);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          ChoiceChip(
            avatar: const Icon(Icons.storage_rounded, size: 15),
            label: Text(
              context.l10n.opsSystemSectionDisks(visibleDiskCount),
              style: chipTextStyle,
            ),
            selected: _section == _SystemSection.disks,
            showCheckmark: false,
            visualDensity: chipDensity,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: chipPadding,
            labelPadding: chipLabelPadding,
            onSelected: (_) {
              setState(() {
                _section = _SystemSection.disks;
              });
            },
          ),
          const SizedBox(width: 6),
          ChoiceChip(
            avatar: const Icon(Icons.lan_outlined, size: 15),
            label: Text(
              context.l10n.opsSystemSectionPorts(_ports.length),
              style: chipTextStyle,
            ),
            selected: _section == _SystemSection.ports,
            showCheckmark: false,
            visualDensity: chipDensity,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: chipPadding,
            labelPadding: chipLabelPadding,
            onSelected: (_) {
              setState(() {
                _section = _SystemSection.ports;
              });
            },
          ),
          const SizedBox(width: 6),
          ChoiceChip(
            avatar: const Icon(Icons.developer_board_rounded, size: 15),
            label: Text(
              context.l10n.opsSystemSectionProcesses(_processes.length),
              style: chipTextStyle,
            ),
            selected: _section == _SystemSection.processes,
            showCheckmark: false,
            visualDensity: chipDensity,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: chipPadding,
            labelPadding: chipLabelPadding,
            onSelected: (_) {
              setState(() {
                _section = _SystemSection.processes;
              });
            },
          ),
        ],
      ),
    );
  }

  /// 根据当前选中分区构建对应的子视图组件
  Widget _buildActiveSectionView() {
    switch (_section) {
      case _SystemSection.disks:
        return RemoteSystemDisksView(
          disks: _disks,
          errorText: _disksError,
          loading: _loading,
          showVirtualDisks: _showVirtualDisks,
          scanningMounts: _scanningMounts,
          topDirsByMount: _topDirsByMount,
          scanErrorByMount: _scanErrorByMount,
          onToggleVirtualDisks: (bool val) {
            setState(() {
              _showVirtualDisks = val;
            });
          },
          onScanMountTopDirs: _scanMountTopDirs,
          onOpenSftpPath: widget.onOpenSftpPath,
        );
      case _SystemSection.ports:
        return RemoteSystemPortsView(
          ports: _ports,
          errorText: _portsError,
          loading: _loading,
          useSudo: widget.useSudo,
          searchQuery: _portSearch,
          onlyPublicPorts: _onlyPublicPorts,
          onSearchChanged: (String value) {
            setState(() {
              _portSearch = value;
            });
          },
          onToggleOnlyPublicPorts: (bool val) {
            setState(() {
              _onlyPublicPorts = val;
            });
          },
        );
      case _SystemSection.processes:
        return RemoteSystemProcessesView(
          processes: _processes,
          errorText: _processesError,
          loading: _loading,
          searchQuery: _processSearch,
          sortBy: _processSortBy,
          expandedPids: _expandedPids,
          killingPids: _killingPids,
          onSearchChanged: (String value) {
            setState(() {
              _processSearch = value;
            });
          },
          onSortChanged: (RemoteProcessSortBy sortBy) {
            setState(() {
              _processSortBy = sortBy;
            });
          },
          onToggleExpandedPid: (int pid) {
            setState(() {
              if (_expandedPids.contains(pid)) {
                _expandedPids.remove(pid);
              } else {
                _expandedPids.add(pid);
              }
            });
          },
          onKillProcess: _confirmAndKillProcess,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: <Widget>[
          RemoteSystemOverviewCard(
            overview: _overview,
            errorText: _overviewError,
          ),
          const SizedBox(height: 8),
          _buildSectionSelector(context),
          const SizedBox(height: 8),
          if (_loading &&
              _disks.isEmpty &&
              _ports.isEmpty &&
              _processes.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            _buildActiveSectionView(),
        ],
      ),
    );
  }
}
