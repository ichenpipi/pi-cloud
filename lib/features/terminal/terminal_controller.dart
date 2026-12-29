import 'dart:async';
import 'dart:convert';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:xterm3/xterm.dart';

import '../../app/di_providers.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/logging/app_logger.dart';
import '../../core/platform/keepalive_channel.dart';
import '../settings/settings_controller.dart';
import 'data/ssh_client_connector.dart';
import 'data/ssh_tunnel_manager.dart';
import '../../data/models/ssh_host.dart';
import 'ssh_hosts_controller.dart';
import 'terminal_session.dart';

export 'ssh_hosts_controller.dart';
export 'terminal_session.dart';

/// 终端一级页整体工作区状态
class TerminalWorkspaceState {
  /// 构造终端工作区状态
  const TerminalWorkspaceState({
    this.sessions = const <TerminalSession>[],
    this.activeSessionId,
    this.showHostList = true,
    this.isFullscreen = false,
    this.fontSize = 13.0,
    this.ctrlSticky = false,
    this.altSticky = false,
    this.revision = 0,
  });

  /// 当前保活的 SSH 会话列表
  final List<TerminalSession> sessions;

  /// 当前激活的会话 ID
  final String? activeSessionId;

  /// 是否显示主机列表视图（有活跃会话时也可切回主机列表）
  final bool showHostList;

  /// 是否处于沉浸全屏模式（隐藏顶部栏与底部导航栏）
  final bool isFullscreen;

  /// 终端字体大小
  final double fontSize;

  /// 手机快捷按键条 `CTRL` 粘滞修饰键是否激活
  final bool ctrlSticky;

  /// 手机快捷按键条 `ALT` 粘滞修饰键是否激活
  final bool altSticky;

  /// 内部状态变更版本号（用于在会话内部字段变化时触发界面刷新）
  final int revision;

  /// 返回当前激活会话在 [sessions] 中的索引；无匹配返回 `-1`
  int get activeIndex {
    if (activeSessionId == null) {
      return -1;
    }

    return sessions.indexWhere(
      (TerminalSession item) => item.id == activeSessionId,
    );
  }

  /// 返回当前激活的会话对象
  TerminalSession? get activeSession {
    final int idx = activeIndex;
    if (idx < 0 || idx >= sessions.length) {
      return null;
    }

    return sessions[idx];
  }

  /// 按 ID 查找会话
  TerminalSession? findById(String sessionId) {
    for (final TerminalSession item in sessions) {
      if (item.id == sessionId) {
        return item;
      }
    }

    return null;
  }

  /// 按主机 ID 查找已存在的会话
  TerminalSession? findByHostId(String hostId) {
    for (final TerminalSession item in sessions) {
      if (item.host.id == hostId) {
        return item;
      }
    }

    return null;
  }

  /// 返回修改指定字段后的副本
  TerminalWorkspaceState copyWith({
    List<TerminalSession>? sessions,
    String? activeSessionId,
    bool clearActiveSessionId = false,
    bool? showHostList,
    bool? isFullscreen,
    double? fontSize,
    bool? ctrlSticky,
    bool? altSticky,
    int? revision,
  }) {
    return TerminalWorkspaceState(
      sessions: sessions ?? this.sessions,
      activeSessionId: clearActiveSessionId
          ? null
          : (activeSessionId ?? this.activeSessionId),
      showHostList: showHostList ?? this.showHostList,
      isFullscreen: isFullscreen ?? this.isFullscreen,
      fontSize: fontSize ?? this.fontSize,
      ctrlSticky: ctrlSticky ?? this.ctrlSticky,
      altSticky: altSticky ?? this.altSticky,
      revision: revision ?? this.revision,
    );
  }
}

/// 多会话 SSH 终端工作区状态控制器
class TerminalWorkspaceNotifier extends Notifier<TerminalWorkspaceState> {
  /// 最大允许同时保活的 SSH 会话数量
  static const int maxActiveSessions = 6;

  /// 连接超时时间
  static const Duration connectTimeout = Duration(seconds: 12);

  @override
  TerminalWorkspaceState build() {
    ref.listen<int>(
      sshTunnelsProvider.select(
        (SshTunnelsState tunnelsState) => tunnelsState.activeTunnelCount,
      ),
      (int? prev, int next) {
        if (prev != next) {
          unawaited(syncKeepAliveService());
        }
      },
    );
    ref.onDispose(() {
      for (final TerminalSession session in state.sessions) {
        session.dispose();
      }
      unawaited(KeepAliveChannel.stop());
    });
    return const TerminalWorkspaceState();
  }

  /// 根据当前已连接 SSH 会话数、活跃隧道数与设置开关同步 Android 前台保活通知
  Future<void> syncKeepAliveService() async {
    final bool enabled =
        ref.read(settingsProvider).value?.sshKeepAliveEnabled ?? false;
    final int activeSessions = state.sessions
        .where((TerminalSession s) => s.isConnected)
        .length;
    final int activeTunnels = ref.read(sshTunnelsProvider).activeTunnelCount;

    if (enabled && (activeSessions > 0 || activeTunnels > 0)) {
      await KeepAliveChannel.startOrUpdate(
        sessionCount: activeSessions,
        tunnelCount: activeTunnels,
      );
    } else {
      await KeepAliveChannel.stop();
    }
  }

  /// 应用从后台恢复前台时检测所有会话连接是否已静默失效并同步状态
  void checkConnectionsOnResume() {
    bool changed = false;
    for (final TerminalSession session in state.sessions) {
      if (session.status == SshSessionStatus.connected &&
          (session.client == null || session.client!.isClosed)) {
        session.status = SshSessionStatus.disconnected;
        session.statusMessage = AppL10n.current.terminalBgDisconnectedStatus;
        session.terminal.write(
          '\r\n\x1b[33m${AppL10n.current.terminalBgDisconnectedLine}\x1b[0m\r\n',
        );
        unawaited(
          ref.read(sshTunnelsProvider.notifier).stopTunnelsForHost(
            session.host.id,
          ),
        );
        changed = true;
      }
    }

    if (changed) {
      _bumpRevision();
      unawaited(syncKeepAliveService());
    }
  }

  /// 打开或复用指定主机的 SSH 终端会话，并返回该会话对象
  ///
  /// 若同主机已有正在进行中的建连请求，直接等待其完成而非重复发起或提前返回未连接对象。
  Future<TerminalSession> connectHost(
    SshHost host, {
    HostKeyMismatchCallback? onHostKeyMismatch,
    bool switchToTerminalView = true,
  }) async {
    final TerminalSession? existing = state.findByHostId(host.id);
    if (existing != null) {
      state = state.copyWith(
        activeSessionId: existing.id,
        showHostList: !switchToTerminalView,
      );
      final Future<void>? inFlight = existing.pendingConnect;
      if (inFlight != null) {
        await inFlight;
        return existing;
      }

      if (existing.status == SshSessionStatus.disconnected ||
          existing.status == SshSessionStatus.error) {
        await reconnectSession(
          existing.id,
          onHostKeyMismatch: onHostKeyMismatch,
        );
      }
      return existing;
    }

    // 超出最大会话上限时优先淘汰最早的离线/错误会话，全在线时再淘汰最早会话并停用关联隧道
    final List<TerminalSession> nextSessions = List<TerminalSession>.from(
      state.sessions,
    );
    if (nextSessions.length >= maxActiveSessions && nextSessions.isNotEmpty) {
      int evictIndex = nextSessions.indexWhere(
        (TerminalSession s) => s.status != SshSessionStatus.connected,
      );
      if (evictIndex < 0) {
        evictIndex = 0;
      }

      final TerminalSession evicted = nextSessions.removeAt(evictIndex);
      await ref
          .read(sshTunnelsProvider.notifier)
          .stopTunnelsForHost(evicted.host.id);
      await evicted.dispose();
      unawaited(syncKeepAliveService());
    }

    final String sessionId = 'term_${DateTime.now().microsecondsSinceEpoch}';
    final Terminal terminal = Terminal(maxLines: 5000);
    final TerminalController termController = TerminalController();
    final TerminalSession session = TerminalSession(
      id: sessionId,
      host: host,
      terminal: terminal,
      terminalController: termController,
    );

    _bindTerminalInputHandlers(session);

    nextSessions.add(session);
    state = state.copyWith(
      sessions: nextSessions,
      activeSessionId: sessionId,
      showHostList: !switchToTerminalView,
      revision: state.revision + 1,
    );

    await _startConnectionAttempt(
      session,
      onHostKeyMismatch: onHostKeyMismatch,
    );
    return session;
  }

  /// 重新连接指定会话（自动使旧的进行中连接失效，避免竞态覆写）
  Future<void> reconnectSession(
    String sessionId, {
    HostKeyMismatchCallback? onHostKeyMismatch,
  }) async {
    final TerminalSession? session = state.findById(sessionId);
    if (session == null || session.isDisposed) {
      return;
    }

    // 同步最新主机配置（如编辑了端口、用户名或指纹）
    final List<SshHost>? hosts = ref.read(sshHostsProvider).value;
    if (hosts != null) {
      for (final SshHost item in hosts) {
        if (item.id == session.host.id) {
          session.host = item;
          break;
        }
      }
    }

    session.connectEpoch += 1;
    await ref
        .read(sshTunnelsProvider.notifier)
        .stopTunnelsForHost(session.host.id);
    await session.detachConnection();
    if (session.isDisposed) {
      return;
    }

    session.status = SshSessionStatus.connecting;
    session.statusMessage = AppL10n.current.terminalReconnecting;
    session.terminal.write(
      '\r\n\x1b[33m${AppL10n.current.terminalReconnectingLine}\x1b[0m\r\n',
    );
    _bumpRevision();
    unawaited(syncKeepAliveService());

    await _startConnectionAttempt(
      session,
      onHostKeyMismatch: onHostKeyMismatch,
    );
  }

  /// 切换到指定活跃会话并隐藏主机列表
  void selectSession(String sessionId) {
    if (state.findById(sessionId) == null) {
      return;
    }

    state = state.copyWith(
      activeSessionId: sessionId,
      showHostList: false,
      ctrlSticky: false,
      altSticky: false,
    );
  }

  /// 切回主机列表视图（保持后台会话不断开）
  void showHostListView() {
    state = state.copyWith(showHostList: true, isFullscreen: false);
  }

  /// 关闭并释放指定 SSH 会话；[returnToHostList] 为真时强制返回终端主机列表首页
  Future<void> closeSession(
    String sessionId, {
    bool returnToHostList = false,
  }) async {
    final TerminalSession? target = state.findById(sessionId);
    if (target == null) {
      return;
    }

    final List<TerminalSession> remaining = state.sessions
        .where((TerminalSession item) => item.id != sessionId)
        .toList();
    String? nextActive = state.activeSessionId;
    if (nextActive == sessionId) {
      nextActive = remaining.isEmpty ? null : remaining.last.id;
    }

    final bool shouldShowHostList =
        returnToHostList || remaining.isEmpty || state.showHostList;

    state = state.copyWith(
      sessions: remaining,
      activeSessionId: nextActive,
      clearActiveSessionId: nextActive == null,
      showHostList: shouldShowHostList,
      isFullscreen: shouldShowHostList ? false : state.isFullscreen,
      ctrlSticky: false,
      altSticky: false,
      revision: state.revision + 1,
    );

    await ref
        .read(sshTunnelsProvider.notifier)
        .stopTunnelsForHost(target.host.id);
    await target.dispose();
    await syncKeepAliveService();
  }

  /// 关闭并释放全部活跃会话与端口转发隧道
  Future<void> closeAllSessions() async {
    final List<TerminalSession> toClose = List<TerminalSession>.from(
      state.sessions,
    );
    state = state.copyWith(
      sessions: const <TerminalSession>[],
      clearActiveSessionId: true,
      showHostList: true,
      isFullscreen: false,
      ctrlSticky: false,
      altSticky: false,
      revision: state.revision + 1,
    );

    await ref.read(sshTunnelsProvider.notifier).stopAllTunnels();
    for (final TerminalSession session in toClose) {
      await session.dispose();
    }
    await syncKeepAliveService();
  }

  /// 切换沉浸全屏模式
  void toggleFullscreen() {
    if (state.sessions.isEmpty || state.showHostList) {
      return;
    }

    state = state.copyWith(isFullscreen: !state.isFullscreen);
  }

  /// 显式设置沉浸全屏模式
  void setFullscreen(bool enabled) {
    final bool resolved = (state.sessions.isEmpty || state.showHostList)
        ? false
        : enabled;
    if (state.isFullscreen == resolved) {
      return;
    }

    state = state.copyWith(isFullscreen: resolved);
  }

  /// 调整终端字号（范围 `9.0..24.0`）
  void adjustFontSize(double delta) {
    final double nextSize = (state.fontSize + delta).clamp(9.0, 24.0);
    state = state.copyWith(fontSize: nextSize);
  }

  /// 切换 `CTRL` 粘滞修饰键状态
  void toggleCtrlSticky() {
    state = state.copyWith(ctrlSticky: !state.ctrlSticky);
  }

  /// 切换 `ALT` 粘滞修饰键状态
  void toggleAltSticky() {
    state = state.copyWith(altSticky: !state.altSticky);
  }

  /// 清除已激活的粘滞修饰键
  void clearStickyModifiers() {
    if (!state.ctrlSticky && !state.altSticky) {
      return;
    }

    state = state.copyWith(ctrlSticky: false, altSticky: false);
  }

  /// 启动一次受代次保护的建连过程并记录到 `session.pendingConnect`
  Future<void> _startConnectionAttempt(
    TerminalSession session, {
    HostKeyMismatchCallback? onHostKeyMismatch,
  }) {
    final int epoch = ++session.connectEpoch;
    final Future<void> task = _establishSshConnection(
      session,
      epoch: epoch,
      onHostKeyMismatch: onHostKeyMismatch,
    );
    session.pendingConnect = task;
    return task.whenComplete(() {
      if (identical(session.pendingConnect, task)) {
        session.pendingConnect = null;
      }
    });
  }

  /// 判断某次建连任务是否已过期或会话已释放
  bool _isStaleAttempt(TerminalSession session, int epoch) {
    return session.isDisposed || session.connectEpoch != epoch;
  }

  /// 为会话终端绑定用户输入（含粘滞 Ctrl/Alt 软键盘拦截）与窗口尺寸同步回调
  void _bindTerminalInputHandlers(TerminalSession session) {
    session.terminal.onOutput = (String data) {
      if (data.isEmpty) {
        return;
      }

      String transformed = data;
      final bool isActive = state.activeSessionId == session.id;
      if (isActive && (state.ctrlSticky || state.altSticky)) {
        transformed = _applyStickyModifiers(
          data: data,
          ctrl: state.ctrlSticky,
          alt: state.altSticky,
        );
        clearStickyModifiers();
      }

      session.sendText(transformed);
    };

    session.terminal.onResize =
        (int width, int height, int pixelWidth, int pixelHeight) {
          session.shell?.resizeTerminal(width, height, pixelWidth, pixelHeight);
        };
  }

  /// 将手机软键盘输入的单个 ASCII 字符转换为对应的 Ctrl / Alt 控制序列
  String _applyStickyModifiers({
    required String data,
    required bool ctrl,
    required bool alt,
  }) {
    if (data.length != 1) {
      return alt ? '\x1b$data' : data;
    }

    final int code = data.codeUnitAt(0);
    String result = data;

    if (ctrl) {
      if (code >= 0x61 && code <= 0x7a) {
        result = String.fromCharCode(code - 0x60);
      } else if (code >= 0x41 && code <= 0x5a) {
        result = String.fromCharCode(code - 0x40);
      } else if (code == 0x5b) {
        result = '\x1b';
      } else if (code == 0x5c) {
        result = '\x1c';
      } else if (code == 0x5d) {
        result = '\x1d';
      }
    }

    if (alt) {
      result = '\x1b$result';
    }

    return result;
  }

  /// 执行底层连接（支持直连或多跳 ProxyJump）、TOFU 指纹校验与交互式 Shell 绑定
  Future<void> _establishSshConnection(
    TerminalSession session, {
    required int epoch,
    HostKeyMismatchCallback? onHostKeyMismatch,
  }) async {
    final SshHost host = session.host;
    session.terminal.write(
      '\x1b[36m${AppL10n.current.terminalConnectingLine(host.connectionSummary)}\x1b[0m\r\n',
    );

    SshConnectedBundle? connectedBundle;
    SSHSession? createdShell;

    try {
      final List<SshHost> allHosts =
          ref.read(sshHostsProvider).value ?? const <SshHost>[];
      final SshConnectedBundle bundle = await SshClientConnector.connectHost(
        host: host,
        allHosts: allHosts,
        repository: ref.read(terminalRepositoryProvider),
        timeout: connectTimeout,
        isCancelled: () => _isStaleAttempt(session, epoch),
        lookupActiveClient: (String hostId) {
          final TerminalSession? active = state.findByHostId(hostId);
          if (active != null && active.isConnected) {
            return active.client;
          }

          return null;
        },
        onProgress: (String line) {
          if (!_isStaleAttempt(session, epoch)) {
            session.terminal.write('\x1b[90m$line\x1b[0m\r\n');
          }
        },
        onSaveTrustedHostKey: ({
          required String hostId,
          required String keyType,
          required String fingerprint,
        }) {
          return ref
              .read(sshHostsProvider.notifier)
              .saveTrustedHostKey(
                hostId: hostId,
                keyType: keyType,
                fingerprint: fingerprint,
              );
        },
        onHostKeyTrusted: ({
          required SshHost host,
          required String keyType,
          required String fingerprint,
        }) {
          if (!_isStaleAttempt(session, epoch)) {
            session.terminal.write(
              '\x1b[90m${AppL10n.current.terminalFirstConnectFingerprint(keyType, fingerprint)}\x1b[0m\r\n',
            );
          }
        },
        onHostKeyMismatch: onHostKeyMismatch,
      );
      connectedBundle = bundle;

      if (_isStaleAttempt(session, epoch)) {
        bundle.closeOwned();
        return;
      }

      session.host = bundle.resolvedHost;
      final SSHClient client = bundle.client;

      final SSHSession shell = await client.shell(
        pty: SSHPtyConfig(
          type: 'xterm-256color',
          width: session.terminal.viewWidth > 0
              ? session.terminal.viewWidth
              : 80,
          height: session.terminal.viewHeight > 0
              ? session.terminal.viewHeight
              : 24,
        ),
      );
      createdShell = shell;

      if (_isStaleAttempt(session, epoch)) {
        shell.close();
        bundle.closeOwned();
        return;
      }

      session.client = client;
      session.ownedJumpClients = List<SSHClient>.from(bundle.ownedJumpClients);
      session.shell = shell;

      // 使用流式 UTF-8 解码器避免中文等多字节字符跨包截断乱码
      session.stdoutSub = const Utf8Decoder(allowMalformed: true)
          .bind(shell.stdout)
          .listen((String chunk) {
            session.terminal.write(chunk);
          });
      session.stderrSub = const Utf8Decoder(allowMalformed: true)
          .bind(shell.stderr)
          .listen((String chunk) {
            session.terminal.write(chunk);
          });

      session.status = SshSessionStatus.connected;
      session.statusMessage = AppL10n.current.terminalConnected;
      _bumpRevision();
      unawaited(syncKeepAliveService());

      AppLogger.info(
        modulePath: 'features/terminal',
        className: 'TerminalWorkspaceNotifier',
        methodName: '_establishSshConnection',
        message: 'Established SSH shell session.',
        params: <String, Object?>{
          'host': host.host,
          'port': host.port,
          'jumpHops': bundle.ownedJumpClients.length,
        },
      );

      // 监听远端退出或网络断开
      unawaited(
        shell.done.then((_) {
          if (!_isStaleAttempt(session, epoch) && session.shell == shell) {
            session.status = SshSessionStatus.disconnected;
            session.statusMessage = AppL10n.current.terminalDisconnected;
            session.terminal.write(
              '\r\n\x1b[33m${AppL10n.current.terminalSessionClosedLine}\x1b[0m\r\n',
            );
            unawaited(
              ref
                  .read(sshTunnelsProvider.notifier)
                  .stopTunnelsForHost(session.host.id),
            );
            unawaited(session.detachConnection());
            _bumpRevision();
            unawaited(syncKeepAliveService());
          }
        }),
      );
    } catch (error) {
      try {
        createdShell?.close();
        connectedBundle?.closeOwned();
      } catch (_) {
        // 忽略失败连接的底层关闭异常
      }

      if (_isStaleAttempt(session, epoch)) {
        return;
      }

      await ref
          .read(sshTunnelsProvider.notifier)
          .stopTunnelsForHost(session.host.id);
      await session.detachConnection();
      session.status = SshSessionStatus.error;
      session.statusMessage = error.toString();
      session.terminal.write(
        '\r\n\x1b[31m${AppL10n.current.terminalConnectFailedLine('$error')}\x1b[0m\r\n',
      );
      _bumpRevision();
      unawaited(syncKeepAliveService());

      AppLogger.warn(
        modulePath: 'features/terminal',
        className: 'TerminalWorkspaceNotifier',
        methodName: '_establishSshConnection',
        message: 'Failed to establish SSH connection.',
        params: <String, Object?>{
          'host': host.host,
          'port': host.port,
          'error': error.toString(),
        },
      );
    }
  }

  /// 递增内部版本号以通知监听者重绘会话状态
  void _bumpRevision() {
    state = state.copyWith(revision: state.revision + 1);
  }
}

/// 多会话 SSH 终端工作区 Provider
final NotifierProvider<TerminalWorkspaceNotifier, TerminalWorkspaceState>
terminalWorkspaceProvider =
    NotifierProvider<TerminalWorkspaceNotifier, TerminalWorkspaceState>(
      TerminalWorkspaceNotifier.new,
    );
