import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';

import '../../../core/l10n/app_l10n.dart';
import '../../../data/models/ssh_host.dart';
import '../../../data/repositories/terminal_repository.dart';
import '../models/ssh_private_key_helper.dart';
import '../terminal_session.dart';

/// 主机首次连接或更新公钥指纹后的持久化回调类型
typedef SaveTrustedHostKeyCallback =
    Future<void> Function({
      required String hostId,
      required String keyType,
      required String fingerprint,
    });

/// 首次信任远端主机公钥指纹时的通知回调类型
typedef HostKeyTrustedCallback =
    void Function({
      required SshHost host,
      required String keyType,
      required String fingerprint,
    });

/// 根据主机 ID 查找已在线复用的底层 [SSHClient] 回调类型
typedef ActiveSshClientLookup = SSHClient? Function(String hostId);

/// 连接建连阶段状态通知回调类型
typedef SshConnectProgressCallback = void Function(String line);

/// SSH 跳板链拓扑校验错误类型枚举
enum SshJumpChainErrorCode {
  /// 引用的上游跳板主机不存在或已被删除
  missingJumpHost,

  /// 跳板链路存在自引用或循环依赖
  cycleDetected,

  /// 跳板层级超过允许的最大跳数上限
  maxHopsExceeded,
}

/// SSH 跳板链拓扑非法异常
class SshJumpChainException implements Exception {
  /// 构造跳板链校验异常
  const SshJumpChainException({
    required this.code,
    required this.message,
    this.offendingHostId,
  });

  /// 结构化错误类型
  final SshJumpChainErrorCode code;

  /// 本地化可读错误文案
  final String message;

  /// 引发错误的相关主机标识（如缺失或成环的主机 ID）
  final String? offendingHostId;

  @override
  String toString() => message;
}

/// SSH 连接建立结果包
///
/// 聚合最终可用客户端、由本次建连新创建的专属上游跳板客户端列表以及是否由调用方负责释放最终客户端。
class SshConnectedBundle {
  /// 构造 SSH 连接结果包
  const SshConnectedBundle({
    required this.client,
    required this.resolvedHost,
    required this.ownsClient,
    this.ownedJumpClients = const <SSHClient>[],
  });

  /// 最终面向目标主机的可用 SSH 客户端
  final SSHClient client;

  /// 更新过 TOFU 公钥指纹快照的目标主机配置
  final SshHost resolvedHost;

  /// 调用方是否拥有 [client] 的关闭释放权（复用已有活跃会话时为 `false`）
  final bool ownsClient;

  /// 本次建连为穿透跳板链而新创建的专属上游客户端列表（按从外到内顺序）
  final List<SSHClient> ownedJumpClients;

  /// 按先下游后上游的逆序安全关闭本次建连新创建的全部连接
  void closeOwned() {
    if (ownsClient) {
      try {
        client.close();
      } catch (_) {
        // 忽略已关闭连接异常
      }
    }

    for (int i = ownedJumpClients.length - 1; i >= 0; i -= 1) {
      try {
        ownedJumpClients[i].close();
      } catch (_) {
        // 忽略已关闭跳板连接异常
      }
    }
  }
}

/// 统一 SSH 客户端建连工具（支持直连、活跃连接复用与多跳 ProxyJump 穿透）
///
/// 集中封装 Keystore 凭据读取、私钥解析、TOFU 主机公钥指纹校验、跳板链防环解析
/// 与经由 `SSHClient.forwardLocal` 建立的多跳 SSH 隧道，供终端会话与 WoL 中继复用。
final class SshClientConnector {
  /// 禁止实例化
  SshClientConnector._();

  /// 默认单跳 TCP 与 SSH 握手超时时间
  static const Duration defaultTimeout = Duration(seconds: 12);

  /// 允许的最大上游跳板层数（不含目标主机本身，即最多 3 跳跳板）
  static const int maxJumpHops = 3;

  /// 解析目标主机的有序跳板连接链（返回 `[最外层跳板, ..., 目标主机]`，直连时仅含 `[target]`）
  ///
  /// 检测到自引用、循环依赖、跳板主机缺失或超过 [maxJumpHops] 时抛出 [SshJumpChainException]。
  static List<SshHost> resolveJumpChain({
    required SshHost target,
    required List<SshHost> allHosts,
  }) {
    if (!target.hasJumpHost) {
      return <SshHost>[target];
    }

    final Map<String, SshHost> byId = <String, SshHost>{
      for (final SshHost item in allHosts) item.id: item,
    };
    final List<SshHost> reversedChain = <SshHost>[target];
    final Set<String> visitedIds = <String>{target.id};

    String? nextJumpId = target.jumpHostId;
    int hopCount = 0;

    while (nextJumpId != null && nextJumpId.isNotEmpty) {
      if (visitedIds.contains(nextJumpId)) {
        throw SshJumpChainException(
          code: SshJumpChainErrorCode.cycleDetected,
          message: AppL10n.current.sshJumpChainCycleError,
          offendingHostId: nextJumpId,
        );
      }

      hopCount += 1;
      if (hopCount > maxJumpHops) {
        throw SshJumpChainException(
          code: SshJumpChainErrorCode.maxHopsExceeded,
          message: AppL10n.current.sshJumpChainTooDeepError(maxJumpHops),
          offendingHostId: nextJumpId,
        );
      }

      final SshHost? jumpHost = byId[nextJumpId];
      if (jumpHost == null) {
        throw SshJumpChainException(
          code: SshJumpChainErrorCode.missingJumpHost,
          message: AppL10n.current.sshJumpHostMissingError,
          offendingHostId: nextJumpId,
        );
      }

      reversedChain.add(jumpHost);
      visitedIds.add(jumpHost.id);
      nextJumpId = jumpHost.jumpHostId;
    }

    return reversedChain.reversed.toList(growable: false);
  }

  /// 判断 [candidate] 是否可以作为 [editingHostId] 的合法上游跳板（自动防自环、成环与超跳数）
  static bool canUseAsJumpHost({
    required String? editingHostId,
    required SshHost candidate,
    required List<SshHost> allHosts,
  }) {
    if (editingHostId != null && candidate.id == editingHostId) {
      return false;
    }

    final Map<String, SshHost> byId = <String, SshHost>{
      for (final SshHost item in allHosts) item.id: item,
    };
    final Set<String> visited = <String>{
      ?editingHostId,
      candidate.id,
    };

    // 沿候选主机的上游跳板链追溯，确认无环、无断链且新增当前主机后不超过最大跳数
    String? cursor = candidate.jumpHostId;
    int hops = 1;
    while (cursor != null && cursor.isNotEmpty) {
      if (visited.contains(cursor)) {
        return false;
      }

      hops += 1;
      if (hops > maxJumpHops) {
        return false;
      }

      final SshHost? upstream = byId[cursor];
      if (upstream == null) {
        return false;
      }

      visited.add(upstream.id);
      cursor = upstream.jumpHostId;
    }

    return true;
  }

  /// 建立到目标主机的 SSH 客户端连接（支持活跃复用与多跳 ProxyJump 穿透）
  static Future<SshConnectedBundle> connectHost({
    required SshHost host,
    required TerminalRepository repository,
    required SaveTrustedHostKeyCallback onSaveTrustedHostKey,
    List<SshHost> allHosts = const <SshHost>[],
    HostKeyMismatchCallback? onHostKeyMismatch,
    HostKeyTrustedCallback? onHostKeyTrusted,
    ActiveSshClientLookup? lookupActiveClient,
    bool reuseActiveClient = false,
    Duration timeout = defaultTimeout,
    bool Function()? isCancelled,
    SshConnectProgressCallback? onProgress,
  }) async {
    // 允许复用时优先返回已建立的活跃目标 SSH 客户端
    if (reuseActiveClient && lookupActiveClient != null) {
      final SSHClient? active = lookupActiveClient(host.id);
      if (active != null && !active.isClosed) {
        return SshConnectedBundle(
          client: active,
          resolvedHost: host,
          ownsClient: false,
        );
      }
    }

    // 解析完整跳板连接链（从最外层跳板依次穿透至目标主机）
    final List<SshHost> chain = resolveJumpChain(
      target: host,
      allHosts: allHosts,
    );
    final List<SSHClient> ownedJumpClients = <SSHClient>[];
    SSHClient? previousClient;

    try {
      // 逐跳建立或复用上游跳板主机连接
      for (int i = 0; i < chain.length - 1; i += 1) {
        final SshHost hop = chain[i];
        if (isCancelled != null && isCancelled()) {
          throw StateError(AppL10n.current.terminalDisconnected);
        }

        // 上游跳板若已存在活跃终端会话则直接复用，不纳入本次专属关闭列表
        if (lookupActiveClient != null) {
          final SSHClient? reusableJump = lookupActiveClient(hop.id);
          if (reusableJump != null && !reusableJump.isClosed) {
            onProgress?.call(
              AppL10n.current.terminalReusingJumpHostLine(hop.displayTitle),
            );
            previousClient = reusableJump;
            continue;
          }
        }

        onProgress?.call(
          AppL10n.current.terminalConnectingJumpHostLine(
            hop.displayTitle,
            hop.connectionSummary,
          ),
        );
        SSHSocket? forwardedSocket;
        if (previousClient != null) {
          forwardedSocket = await previousClient
              .forwardLocal(hop.host, hop.port)
              .timeout(timeout);
        }

        final _SingleHopResult hopResult = await _connectSingleHop(
          host: hop,
          repository: repository,
          onSaveTrustedHostKey: onSaveTrustedHostKey,
          onHostKeyMismatch: onHostKeyMismatch,
          onHostKeyTrusted: onHostKeyTrusted,
          existingSocket: forwardedSocket,
          timeout: timeout,
          isCancelled: isCancelled,
        );
        ownedJumpClients.add(hopResult.client);
        previousClient = hopResult.client;
      }

      // 穿透最后一级跳板（或直连）连接最终目标主机
      SSHSocket? targetSocket;
      if (previousClient != null) {
        onProgress?.call(
          AppL10n.current.terminalForwardingTargetLine(
            host.host,
            host.port,
          ),
        );
        targetSocket = await previousClient
            .forwardLocal(host.host, host.port)
            .timeout(timeout);
      }

      final _SingleHopResult targetResult = await _connectSingleHop(
        host: host,
        repository: repository,
        onSaveTrustedHostKey: onSaveTrustedHostKey,
        onHostKeyMismatch: onHostKeyMismatch,
        onHostKeyTrusted: onHostKeyTrusted,
        existingSocket: targetSocket,
        timeout: timeout,
        isCancelled: isCancelled,
      );

      return SshConnectedBundle(
        client: targetResult.client,
        resolvedHost: targetResult.resolvedHost,
        ownsClient: true,
        ownedJumpClients: ownedJumpClients,
      );
    } catch (_) {
      // 任意中间跳失败或取消时按逆序释放已新建的专属跳板连接
      for (int i = ownedJumpClients.length - 1; i >= 0; i -= 1) {
        try {
          ownedJumpClients[i].close();
        } catch (_) {
          // 忽略关闭异常
        }
      }
      rethrow;
    }
  }

  /// 基于指定传输套接字或新 TCP 套接字建立单跳 [SSHClient] 并完成鉴权
  static Future<_SingleHopResult> _connectSingleHop({
    required SshHost host,
    required TerminalRepository repository,
    required SaveTrustedHostKeyCallback onSaveTrustedHostKey,
    HostKeyMismatchCallback? onHostKeyMismatch,
    HostKeyTrustedCallback? onHostKeyTrusted,
    SSHSocket? existingSocket,
    Duration timeout = defaultTimeout,
    bool Function()? isCancelled,
  }) async {
    // 读取主机凭据并在私钥模式下解析密钥对
    final SshHostCredential? cred = await repository.readCredential(host.id);
    if (isCancelled != null && isCancelled()) {
      existingSocket?.destroy();
      throw StateError(AppL10n.current.terminalDisconnected);
    }

    List<SSHKeyPair>? keyPairs;
    if (host.authType == SshAuthType.privateKey) {
      if (cred == null || !cred.hasPrivateKey) {
        existingSocket?.destroy();
        throw StateError(AppL10n.current.terminalMissingPrivateKey);
      }

      try {
        keyPairs = SshPrivateKeyHelper.parseKeyPairs(
          cred.privateKeyPem,
          passphrase: cred.passphrase.isNotEmpty ? cred.passphrase : null,
        );
      } catch (_) {
        existingSocket?.destroy();
        rethrow;
      }
    }

    // 建立或接管底层套接字传输通道
    final SSHSocket socket =
        existingSocket ??
        await SSHSocket.connect(host.host, host.port, timeout: timeout);
    if (isCancelled != null && isCancelled()) {
      socket.destroy();
      throw StateError(AppL10n.current.terminalDisconnected);
    }

    SshHost resolvedHost = host;
    final SSHClient client = SSHClient(
      socket,
      username: host.username,
      identities: keyPairs,
      keepAliveInterval: const Duration(seconds: 15),
      handshakeTimeout: timeout,
      authTimeout: timeout,
      onPasswordRequest: () {
        if (cred != null && cred.hasPassword) {
          return cred.password;
        }

        return null;
      },
      onVerifyHostKey: (String keyType, Uint8List fingerprintBytes) async {
        if (isCancelled != null && isCancelled()) {
          return false;
        }

        final String fingerprint = utf8.decode(
          fingerprintBytes,
          allowMalformed: true,
        );
        final String? trusted = resolvedHost.trustedFingerprint;

        // 首次连接采用 TOFU 自动信任并落盘指纹
        if (trusted == null || trusted.isEmpty) {
          await onSaveTrustedHostKey(
            hostId: resolvedHost.id,
            keyType: keyType,
            fingerprint: fingerprint,
          );
          resolvedHost = resolvedHost.copyWith(
            trustedHostKeyType: keyType,
            trustedFingerprint: fingerprint,
          );
          if (onHostKeyTrusted != null) {
            onHostKeyTrusted(
              host: resolvedHost,
              keyType: keyType,
              fingerprint: fingerprint,
            );
          }
          return true;
        }

        if (trusted == fingerprint) {
          return true;
        }

        // 指纹变更时交给外部确认回调决策
        if (onHostKeyMismatch == null) {
          return false;
        }

        final bool accepted = await onHostKeyMismatch(
          host: resolvedHost,
          keyType: keyType,
          receivedFingerprint: fingerprint,
          previousFingerprint: trusted,
        );
        if (accepted && (isCancelled == null || !isCancelled())) {
          await onSaveTrustedHostKey(
            hostId: resolvedHost.id,
            keyType: keyType,
            fingerprint: fingerprint,
          );
          resolvedHost = resolvedHost.copyWith(
            trustedHostKeyType: keyType,
            trustedFingerprint: fingerprint,
          );
        }

        return accepted && (isCancelled == null || !isCancelled());
      },
    );

    // 等待握手与用户认证完成，失败或取消时立即关闭底层连接
    try {
      await client.authenticated.timeout(timeout);
    } catch (_) {
      client.close();
      rethrow;
    }

    if (isCancelled != null && isCancelled()) {
      client.close();
      throw StateError(AppL10n.current.terminalDisconnected);
    }

    return _SingleHopResult(client: client, resolvedHost: resolvedHost);
  }
}

/// 单跳 SSH 建连内部结果载体
class _SingleHopResult {
  /// 构造单跳建连结果
  const _SingleHopResult({
    required this.client,
    required this.resolvedHost,
  });

  /// 已完成认证的 SSH 客户端
  final SSHClient client;

  /// 更新 TOFU 指纹后的主机配置
  final SshHost resolvedHost;
}
