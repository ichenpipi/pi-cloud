import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';

import '../../../core/l10n/app_l10n.dart';
import '../models/remote_ops_models.dart';
import '../terminal_session.dart';

/// 基于活跃 SSH 会话的非交互命令执行与流式通道工具
///
/// 统一封装 POSIX 参数转义、`sudo -n` 提权前缀、标准输出收集及超时清理。
final class RemoteSshExec {
  /// 禁止实例化
  RemoteSshExec._();

  /// 对任意参数执行 POSIX 单引号安全转义，杜绝 Shell 命令注入
  static String shellQuote(String raw) {
    return "'${raw.replaceAll("'", "'\\''")}'";
  }

  /// 组装最终下发至远程主机的命令文本（启用提权时附加 `sudo -n`）
  static String buildEffectiveCommand(
    String command, {
    bool useSudo = false,
  }) {
    if (useSudo) {
      return 'sudo -n $command';
    }

    return command;
  }

  /// 在活跃 SSH 会话上执行单条非交互命令并收集完整 stdout/stderr 与退出码
  static Future<SshExecResult> execCommand({
    required TerminalSession session,
    required String command,
    bool useSudo = false,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    // 校验底层 SSH 会话连接状态
    final SSHClient? client = session.client;
    if (!session.isConnected || client == null || client.isClosed) {
      throw StateError(AppL10n.current.terminalSessionNotConnected);
    }

    return execOnClient(
      client: client,
      command: command,
      useSudo: useSudo,
      timeout: timeout,
    );
  }

  /// 在已建立的底层 [SSHClient] 上执行单条非交互命令并收集完整输出与退出码
  static Future<SshExecResult> execOnClient({
    required SSHClient client,
    required String command,
    bool useSudo = false,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    // 校验底层客户端连接是否有效
    if (client.isClosed) {
      throw StateError(AppL10n.current.terminalSessionNotConnected);
    }

    // 发起非交互通道执行并准备输出缓冲
    final String effectiveCommand = buildEffectiveCommand(
      command,
      useSudo: useSudo,
    );
    final SSHSession proc = await client.execute(effectiveCommand).timeout(
      timeout,
    );

    final List<int> outBytes = <int>[];
    final List<int> errBytes = <int>[];
    final Completer<void> outDone = Completer<void>();
    final Completer<void> errDone = Completer<void>();

    // 订阅标准输出与标准错误流直至远端关闭
    final StreamSubscription<Uint8List> outSub = proc.stdout.listen(
      outBytes.addAll,
      onDone: () {
        if (!outDone.isCompleted) {
          outDone.complete();
        }
      },
      onError: (_) {
        if (!outDone.isCompleted) {
          outDone.complete();
        }
      },
    );
    final StreamSubscription<Uint8List> errSub = proc.stderr.listen(
      errBytes.addAll,
      onDone: () {
        if (!errDone.isCompleted) {
          errDone.complete();
        }
      },
      onError: (_) {
        if (!errDone.isCompleted) {
          errDone.complete();
        }
      },
    );

    // 等待命令退出并收尾订阅，超时时主动关闭远端通道
    try {
      await Future.wait<void>(<Future<void>>[
        proc.done,
        outDone.future,
        errDone.future,
      ]).timeout(timeout);
    } on TimeoutException {
      proc.close();
      rethrow;
    } finally {
      await outSub.cancel();
      await errSub.cancel();
    }

    return SshExecResult(
      exitCode: proc.exitCode ?? -1,
      stdoutText: utf8.decode(outBytes, allowMalformed: true),
      stderrText: utf8.decode(errBytes, allowMalformed: true),
    );
  }

  /// 打开持久流式命令通道（如实时日志），由调用方负责关闭返回的 [SSHSession]
  static Future<SSHSession> openStream({
    required TerminalSession session,
    required String command,
    bool useSudo = false,
  }) async {
    final SSHClient? client = session.client;
    if (!session.isConnected || client == null || client.isClosed) {
      throw StateError(AppL10n.current.terminalSessionNotConnected);
    }

    final String effectiveCommand = buildEffectiveCommand(
      command,
      useSudo: useSudo,
    );
    return client.execute(effectiveCommand);
  }
}
