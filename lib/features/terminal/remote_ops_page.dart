import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/l10n/app_l10n.dart';
import '../../data/models/ssh_host.dart';
import 'data/remote_docker_service.dart';
import 'data/remote_systemd_service.dart';
import 'models/remote_ops_models.dart';
import 'sftp_browser_page.dart';
import 'widgets/remote_docker_tab.dart';
import 'widgets/remote_log_viewer_page.dart';
import 'widgets/remote_schedules_tab.dart';
import 'widgets/remote_system_tab.dart';
import 'widgets/remote_systemd_tab.dart';

/// 基于活跃 SSH 会话的远程容器、Systemd 服务、定时任务与系统快览管理页面
///
/// 复用底层 `SSHClient` 非交互通道，零服务端侵入，负责托管 SSH 会话生命周期、sudo 开关、
/// 四标签壳与跨页面联动（日志查看、SFTP 路径跳转、容器终端 exec）。
class RemoteOpsPage extends ConsumerStatefulWidget {
  /// 构造容器与服务管理页
  const RemoteOpsPage({
    super.key,
    required this.host,
    this.initialSession,
    this.connectSession,
    this.onExecInTerminal,
  });

  /// 目标主机配置
  final SshHost host;

  /// 已建立的活跃 SSH 会话
  final TerminalSession? initialSession;

  /// 按需建立或重连 SSH 会话的回调
  final Future<TerminalSession> Function()? connectSession;

  /// 一键向该主机终端发送命令并切入终端界面的回调
  final void Function(TerminalSession session, String command)? onExecInTerminal;

  /// 从已有活跃终端会话打开容器与服务管理页
  static Future<void> open(
    BuildContext context, {
    required TerminalSession session,
    void Function(TerminalSession session, String command)? onExecInTerminal,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => RemoteOpsPage(
          host: session.host,
          initialSession: session,
          onExecInTerminal: onExecInTerminal,
        ),
      ),
    );
  }

  /// 从主机列表或监控卡片立即进入管理页并在页内异步建立 SSH 连接
  static Future<void> openForHost(
    BuildContext context, {
    required SshHost host,
    required Future<TerminalSession> Function() connectSession,
    void Function(TerminalSession session, String command)? onExecInTerminal,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => RemoteOpsPage(
          host: host,
          connectSession: connectSession,
          onExecInTerminal: onExecInTerminal,
        ),
      ),
    );
  }

  @override
  ConsumerState<RemoteOpsPage> createState() => _RemoteOpsPageState();
}

/// 容器与服务管理页状态类
class _RemoteOpsPageState extends ConsumerState<RemoteOpsPage>
    with SingleTickerProviderStateMixin {
  /// Docker / Systemd / 定时任务 / 系统顶部四标签控制器
  late final TabController _tabController;

  /// 通知 Docker 与 Systemd 标签执行刷新的递增版本号
  int _primaryRefreshVersion = 0;

  /// 是否已切换到定时任务标签（用于按需首次加载）
  bool _schedulesTabActivated = false;

  /// 通知定时任务标签执行刷新的递增版本号
  int _schedulesRefreshVersion = 0;

  /// 是否已切换到系统快览标签（用于按需首次加载）
  bool _systemTabActivated = false;

  /// 通知系统快览标签执行刷新的递增版本号
  int _systemRefreshVersion = 0;

  /// 当前绑定的 SSH 会话
  TerminalSession? _session;

  /// 是否使用 `sudo -n` 前缀（非 root 用户默认开启）
  late bool _useSudo;

  /// 是否正在连接 SSH
  bool _connecting = true;

  /// 连接错误文案
  String _connectError = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(_handleTabChange);
    _session = widget.initialSession;
    _useSudo = widget.host.username.trim().toLowerCase() != 'root';
    _initSession();
  }

  /// 首次切入「定时任务」或「系统」标签时标记激活以按需加载数据
  void _handleTabChange() {
    if (!mounted) {
      return;
    }

    if (_tabController.index == 2 && !_schedulesTabActivated) {
      setState(() {
        _schedulesTabActivated = true;
      });
    } else if (_tabController.index == 3 && !_systemTabActivated) {
      setState(() {
        _systemTabActivated = true;
      });
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabChange);
    _tabController.dispose();
    super.dispose();
  }

  /// 初始化或重连 SSH 会话，连接就绪后展示四标签面板
  Future<void> _initSession() async {
    setState(() {
      _connecting = true;
      _connectError = '';
    });

    try {
      if (_session == null || !_session!.isConnected) {
        final Future<TerminalSession> Function()? connector =
            widget.connectSession;
        if (connector == null) {
          throw StateError(AppL10n.current.terminalSessionNotConnected);
        }

        final TerminalSession connected = await connector();
        if (!mounted) {
          return;
        }

        _session = connected;
        if (!connected.isConnected) {
          throw StateError(connected.statusMessage);
        }
      }

      if (mounted) {
        setState(() {
          _connecting = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _connecting = false;
          _connectError = context.l10n.opsConnectHostFailed('$error');
        });
      }
    }
  }

  /// 一键向终端发送 `docker exec` 进入容器 Shell
  void _execIntoContainer(DockerContainerInfo container) {
    final TerminalSession? session = _session;
    if (session == null || !session.isConnected) {
      return;
    }

    final String cmd = RemoteDockerService.buildDockerExecCommand(
      container.name,
    );
    final String finalCmd = _useSudo ? 'sudo $cmd' : cmd;

    if (widget.onExecInTerminal != null) {
      Navigator.of(context).pop();
      widget.onExecInTerminal!(session, finalCmd);
      return;
    }

    ref.read(terminalWorkspaceProvider.notifier).selectSession(session.id);
    ref
        .read(navigationIndexProvider.notifier)
        .setIndex(AppTabIndex.terminal);
    session.sendText('$finalCmd\r');
    Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
  }

  /// 按单元名称打开指定 Systemd 服务的 `journalctl` 日志页
  Future<void> _openSystemdUnitLogs(String unitName, String shortName) async {
    final TerminalSession? session = _session;
    if (session == null || !session.isConnected) {
      return;
    }

    await RemoteLogViewerPage.open(
      context,
      title: context.l10n.opsServiceLogsTitle(shortName),
      fetchSnapshot: (int tailLines) => RemoteSystemdService.fetchSystemdLogs(
        session: session,
        unitName: unitName,
        tailLines: tailLines,
        useSudo: _useSudo,
      ),
      openLiveStream: () => RemoteSystemdService.openSystemdLogStream(
        session: session,
        unitName: unitName,
        tailLines: 80,
        useSudo: _useSudo,
      ),
    );
  }

  /// 在 SFTP 文件管理器中直接打开指定的远程目录路径
  Future<void> _openPathInSftp(String path) async {
    final TerminalSession? session = _session;
    if (session == null || !session.isConnected) {
      return;
    }

    await SftpBrowserPage.open(context, session, initialPath: path);
  }

  /// 触发全部已激活标签同步刷新
  void _triggerRefreshAll() {
    setState(() {
      _primaryRefreshVersion += 1;
      if (_schedulesTabActivated) {
        _schedulesRefreshVersion += 1;
      }
      if (_systemTabActivated) {
        _systemRefreshVersion += 1;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 4,
        title: Text(
          context.l10n.opsPageTitle(widget.host.displayTitle),
          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600),
        ),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: FilterChip(
              label: const Text('sudo', style: TextStyle(fontSize: 11.5)),
              selected: _useSudo,
              showCheckmark: false,
              visualDensity: const VisualDensity(horizontal: -3, vertical: -3),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              labelPadding: const EdgeInsets.symmetric(horizontal: 4),
              onSelected: (bool val) {
                setState(() {
                  _useSudo = val;
                  if (_schedulesTabActivated) {
                    _schedulesRefreshVersion += 1;
                  }
                  if (_systemTabActivated) {
                    _systemRefreshVersion += 1;
                  }
                });
              },
            ),
          ),
          IconButton(
            tooltip: context.l10n.commonRefreshAll,
            icon: const Icon(Icons.refresh_rounded, size: 23),
            onPressed: _connecting ? null : _triggerRefreshAll,
          ),
        ],
        bottom: _connecting || _connectError.isNotEmpty
            ? null
            : TabBar(
                controller: _tabController,
                tabs: <Tab>[
                  Tab(text: context.l10n.opsTabDocker),
                  Tab(text: context.l10n.opsTabSystemd),
                  Tab(text: context.l10n.opsTabSchedules),
                  Tab(text: context.l10n.opsTabSystem),
                ],
              ),
      ),
      body: _connecting
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const CircularProgressIndicator(),
                  const SizedBox(height: 12),
                  Text(
                    context.l10n.sftpConnectingTarget(
                      widget.host.connectionSummary,
                    ),
                  ),
                ],
              ),
            )
          : _connectError.isNotEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(_connectError, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton.tonal(
                      onPressed: _initSession,
                      child: Text(context.l10n.opsRetryConnect),
                    ),
                  ],
                ),
              ),
            )
          : TabBarView(
              controller: _tabController,
              children: <Widget>[
                RemoteDockerTab(
                  session: _session,
                  useSudo: _useSudo,
                  refreshVersion: _primaryRefreshVersion,
                  onExecInTerminal: _execIntoContainer,
                ),
                RemoteSystemdTab(
                  hostId: widget.host.id,
                  session: _session,
                  useSudo: _useSudo,
                  refreshVersion: _primaryRefreshVersion,
                  onOpenUnitLogs: _openSystemdUnitLogs,
                ),
                _schedulesTabActivated
                    ? RemoteSchedulesTab(
                        session: _session,
                        useSudo: _useSudo,
                        refreshVersion: _schedulesRefreshVersion,
                        onOpenUnitLogs: _openSystemdUnitLogs,
                      )
                    : const Center(child: CircularProgressIndicator()),
                _systemTabActivated
                    ? RemoteSystemTab(
                        session: _session,
                        useSudo: _useSudo,
                        refreshVersion: _systemRefreshVersion,
                        onOpenSftpPath: _openPathInSftp,
                      )
                    : const Center(child: CircularProgressIndicator()),
              ],
            ),
    );
  }
}
