import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:xterm3/xterm.dart';

import '../../core/l10n/app_l10n.dart';
import '../../data/models/ssh_host.dart';

/// 单个 SSH 会话连接状态枚举
enum SshSessionStatus {
  /// 正在建立 TCP 连接、握手与鉴权
  connecting,
  /// 已建立交互式 Shell 会话
  connected,
  /// 已正常断开
  disconnected,
  /// 连接或认证失败
  error,
}

/// 主机公钥指纹发生变更时的二次确认回调类型
typedef HostKeyMismatchCallback =
    Future<bool> Function({
      required SshHost host,
      required String keyType,
      required String receivedFingerprint,
      required String previousFingerprint,
    });

/// 单个实时 SSH 终端会话运行句柄
///
/// 托管终端模拟器、底层 `SSHClient` / `SSHSession`、复用的 `SftpClient`
/// 以及用于防并发竞态的连接代次标记。
class TerminalSession {
  /// 构造终端会话对象
  TerminalSession({
    required this.id,
    required this.host,
    required this.terminal,
    required this.terminalController,
    this.status = SshSessionStatus.connecting,
    String? statusMessage,
  }) : statusMessage = statusMessage ?? AppL10n.current.terminalConnecting;

  /// 会话唯一标识
  final String id;

  /// 关联的 SSH 主机配置快照
  SshHost host;

  /// 终端模拟器实例
  final Terminal terminal;

  /// 终端视图选区与滚动控制器
  final TerminalController terminalController;

  /// 当前连接状态
  SshSessionStatus status;

  /// 状态补充说明
  String statusMessage;

  /// 底层 SSH 客户端连接
  SSHClient? client;

  /// 本次会话为穿透跳板链而专属创建的上游客户端列表（断开时逆序释放）
  List<SSHClient> ownedJumpClients = <SSHClient>[];

  /// 交互式 Shell 通道
  SSHSession? shell;

  /// 标准输出订阅
  StreamSubscription<String>? stdoutSub;

  /// 标准错误订阅
  StreamSubscription<String>? stderrSub;

  /// 单调递增连接代次，用于识别并丢弃被重连或关闭取代的过期异步建连
  int connectEpoch = 0;

  /// 当前正在进行中的建连 Future（用于并发请求复用等待）
  Future<void>? pendingConnect;

  /// 复用的 SFTP 子系统客户端
  SftpClient? _sftpClient;

  /// 会话是否已被显式关闭释放
  bool _disposed = false;

  /// 会话是否已被释放
  bool get isDisposed => _disposed;

  /// 会话是否处于已连接状态
  bool get isConnected =>
      !_disposed &&
      status == SshSessionStatus.connected &&
      client != null &&
      !client!.isClosed;

  /// 在当前已建立的 SSH 连接上获取或打开复用的 SFTP 子系统通道
  Future<SftpClient> openSftp() async {
    final SSHClient? activeClient = client;
    if (_disposed || activeClient == null || activeClient.isClosed) {
      throw StateError(AppL10n.current.terminalSessionNotConnected);
    }

    if (_sftpClient != null) {
      return _sftpClient!;
    }

    final SftpClient sftp = await activeClient.sftp();
    if (_disposed || client != activeClient) {
      try {
        sftp.close();
      } catch (_) {
        // 忽略竞态关闭异常
      }
      throw StateError(AppL10n.current.terminalSessionChanged);
    }

    _sftpClient = sftp;
    return sftp;
  }

  /// 重置已缓存的 SFTP 子通道，便于子通道意外中断后自动重建
  void resetSftp() {
    final SftpClient? sftp = _sftpClient;
    _sftpClient = null;
    if (sftp == null) {
      return;
    }

    try {
      sftp.close();
    } catch (_) {
      // 忽略关闭失效通道时的异常
    }
  }

  /// 向远程 Shell 发送文本输入
  void sendText(String text) {
    final SSHSession? activeShell = shell;
    if (activeShell == null || _disposed) {
      return;
    }

    activeShell.write(Uint8List.fromList(utf8.encode(text)));
  }

  /// 通过终端模拟器输入特殊功能键（如方向键、Esc、Tab、Ctrl 组合）
  void sendKey(
    TerminalKey key, {
    bool ctrl = false,
    bool alt = false,
    bool shift = false,
  }) {
    if (_disposed) {
      return;
    }

    terminal.keyInput(key, ctrl: ctrl, alt: alt, shift: shift);
  }

  /// 清空终端屏幕显示缓冲（发送清屏序列并重置视口）
  void clearScreen() {
    if (_disposed) {
      return;
    }

    terminal.write('\x1b[2J\x1b[H');
  }

  /// 释放底层连接、子通道与流订阅
  Future<void> dispose() async {
    _disposed = true;
    connectEpoch += 1;
    pendingConnect = null;
    await detachConnection();
    terminalController.dispose();
  }

  /// 仅断开当前 SSH 连接与输出流订阅（保留终端实例以便重连）
  Future<void> detachConnection() async {
    final StreamSubscription<String>? outSub = stdoutSub;
    final StreamSubscription<String>? errSub = stderrSub;
    stdoutSub = null;
    stderrSub = null;
    await outSub?.cancel();
    await errSub?.cancel();

    resetSftp();

    final SSHSession? activeShell = shell;
    shell = null;
    try {
      activeShell?.close();
    } catch (_) {
      // 忽略已关闭通道异常
    }

    final SSHClient? activeClient = client;
    client = null;
    try {
      activeClient?.close();
    } catch (_) {
      // 忽略已关闭客户端异常
    }

    final List<SSHClient> jumpsToClose = ownedJumpClients;
    ownedJumpClients = <SSHClient>[];
    for (int i = jumpsToClose.length - 1; i >= 0; i -= 1) {
      try {
        jumpsToClose[i].close();
      } catch (_) {
        // 忽略已关闭跳板客户端异常
      }
    }
  }
}
