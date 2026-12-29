import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/di_providers.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/widgets/reorderable_helpers.dart';
import '../../../data/models/ssh_tunnel_rule.dart';
import '../terminal_session.dart';

/// 单条端口转发隧道运行态快照
class SshTunnelRuntime {
  /// 构造运行态快照
  const SshTunnelRuntime({
    required this.ruleId,
    required this.isRunning,
    this.activeConnections = 0,
    this.bytesTransferred = 0,
    this.errorMessage = '',
  });

  /// 规则 ID
  final String ruleId;

  /// 是否处于监听运行态
  final bool isRunning;

  /// 当前活跃 TCP 转发连接数
  final int activeConnections;

  /// 累计转发字节数
  final int bytesTransferred;

  /// 最近一次错误信息
  final String errorMessage;

  /// 返回修改指定字段后的副本
  SshTunnelRuntime copyWith({
    bool? isRunning,
    int? activeConnections,
    int? bytesTransferred,
    String? errorMessage,
  }) {
    return SshTunnelRuntime(
      ruleId: ruleId,
      isRunning: isRunning ?? this.isRunning,
      activeConnections: activeConnections ?? this.activeConnections,
      bytesTransferred: bytesTransferred ?? this.bytesTransferred,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

/// SSH 端口转发整体状态
class SshTunnelsState {
  /// 构造端口转发整体状态
  const SshTunnelsState({
    this.rules = const <SshTunnelRule>[],
    this.runtimes = const <String, SshTunnelRuntime>{},
    this.loaded = false,
  });

  /// 全部持久化规则
  final List<SshTunnelRule> rules;

  /// 各规则的运行态映射（`ruleId -> runtime`）
  final Map<String, SshTunnelRuntime> runtimes;

  /// 是否已完成本地规则加载
  final bool loaded;

  /// 当前运行中的隧道数量
  int get activeTunnelCount {
    int count = 0;
    for (final SshTunnelRuntime rt in runtimes.values) {
      if (rt.isRunning) {
        count += 1;
      }
    }

    return count;
  }

  /// 获取指定规则的运行态
  SshTunnelRuntime runtimeFor(String ruleId) {
    return runtimes[ruleId] ??
        SshTunnelRuntime(ruleId: ruleId, isRunning: false);
  }

  /// 返回修改指定字段后的副本
  SshTunnelsState copyWith({
    List<SshTunnelRule>? rules,
    Map<String, SshTunnelRuntime>? runtimes,
    bool? loaded,
  }) {
    return SshTunnelsState(
      rules: rules ?? this.rules,
      runtimes: runtimes ?? this.runtimes,
      loaded: loaded ?? this.loaded,
    );
  }
}

/// 单个活跃隧道的底层 Socket 与订阅托管句柄
class _RunningTunnelHandle {
  /// 构造托管句柄
  _RunningTunnelHandle({
    required this.rule,
    required this.serverSocket,
    required this.acceptSubscription,
  });

  /// 对应规则
  final SshTunnelRule rule;

  /// 本机回环监听套接字
  final ServerSocket serverSocket;

  /// 连接受理流订阅
  final StreamSubscription<Socket> acceptSubscription;

  /// 当前活跃的本地客户端套接字集合
  final Set<Socket> sockets = <Socket>{};

  /// 活跃连接数
  int activeConnections = 0;

  /// 累计转发字节数
  int bytesTransferred = 0;

  /// 释放监听套接字与所有正在转发的子连接
  Future<void> closeAll() async {
    await acceptSubscription.cancel();
    for (final Socket sock in List<Socket>.from(sockets)) {
      try {
        sock.destroy();
      } catch (_) {
        // 忽略释放过程中的套接字异常
      }
    }
    sockets.clear();
    try {
      await serverSocket.close();
    } catch (_) {
      // 忽略关闭监听端口异常
    }
  }
}

/// SSH 本地端口转发规则与运行时控制器
class SshTunnelManagerNotifier extends Notifier<SshTunnelsState> {
  /// 当前活跃隧道句柄映射（`ruleId -> handle`）
  final Map<String, _RunningTunnelHandle> _handles =
      <String, _RunningTunnelHandle>{};

  /// 初始磁盘加载任务句柄（用于写操作前的初始化屏障，避免未加载完就被覆盖）
  Future<void>? _initialLoadFuture;

  /// 串行规则变更队列尾指针
  Future<void> _mutationQueue = Future<void>.value();

  @override
  SshTunnelsState build() {
    ref.onDispose(() {
      for (final _RunningTunnelHandle handle in _handles.values) {
        unawaited(handle.closeAll());
      }
      _handles.clear();
    });
    _initialLoadFuture = _loadInitial();
    return const SshTunnelsState();
  }

  /// 将规则变更操作排入串行队列并等待初始磁盘加载完成
  Future<void> _enqueueMutation(Future<void> Function() action) {
    final Completer<void> completer = Completer<void>();
    _mutationQueue = _mutationQueue.then((_) async {
      try {
        final Future<void>? initial = _initialLoadFuture;
        if (initial != null) {
          await initial;
        }
        if (!ref.mounted) {
          completer.complete();
          return;
        }
        await action();
        completer.complete();
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  /// 首次初始化加载本地规则列表
  Future<void> _loadInitial() async {
    final List<SshTunnelRule> loaded = await ref
        .read(terminalRepositoryProvider)
        .loadTunnelRules();
    if (!ref.mounted) {
      return;
    }

    state = state.copyWith(rules: loaded, loaded: true);
  }

  /// 新增一条端口转发规则并落盘
  Future<void> addRule(SshTunnelRule rule) {
    return _enqueueMutation(() async {
      final List<SshTunnelRule> next = <SshTunnelRule>[...state.rules, rule];
      await ref.read(terminalRepositoryProvider).saveTunnelRules(next);
      if (ref.mounted) {
        state = state.copyWith(rules: next);
      }
    });
  }

  /// 更新已有规则并落盘（若该规则正在运行则先停止）
  Future<void> updateRule(SshTunnelRule updated) {
    return _enqueueMutation(() async {
      if (_handles.containsKey(updated.id)) {
        await stopTunnel(updated.id);
      }

      final List<SshTunnelRule> next = state.rules
          .map((SshTunnelRule item) => item.id == updated.id ? updated : item)
          .toList();
      await ref.read(terminalRepositoryProvider).saveTunnelRules(next);
      if (ref.mounted) {
        state = state.copyWith(rules: next);
      }
    });
  }

  /// 删除指定规则（若正在运行先停止并释放本地端口）
  Future<void> deleteRule(String ruleId) {
    return _enqueueMutation(() async {
      await stopTunnel(ruleId);
      final List<SshTunnelRule> next = state.rules
          .where((SshTunnelRule item) => item.id != ruleId)
          .toList();
      await ref.read(terminalRepositoryProvider).saveTunnelRules(next);

      if (!ref.mounted) {
        return;
      }

      final Map<String, SshTunnelRuntime> nextRuntimes =
          Map<String, SshTunnelRuntime>.from(state.runtimes);
      nextRuntimes.remove(ruleId);
      state = state.copyWith(rules: next, runtimes: nextRuntimes);
    });
  }

  /// 停止并删除绑定到指定 SSH 主机的全部端口转发规则
  Future<void> deleteRulesForHost(String hostId) {
    return _enqueueMutation(() async {
      await stopTunnelsForHost(hostId);
      final Set<String> removedIds = <String>{
        for (final SshTunnelRule item in state.rules)
          if (item.hostId == hostId) item.id,
      };
      if (removedIds.isEmpty) {
        return;
      }

      final List<SshTunnelRule> next = state.rules
          .where((SshTunnelRule item) => item.hostId != hostId)
          .toList();
      await ref.read(terminalRepositoryProvider).saveTunnelRules(next);

      if (!ref.mounted) {
        return;
      }

      final Map<String, SshTunnelRuntime> nextRuntimes =
          Map<String, SshTunnelRuntime>.from(state.runtimes);
      for (final String removedId in removedIds) {
        nextRuntimes.remove(removedId);
      }
      state = state.copyWith(rules: next, runtimes: nextRuntimes);
    });
  }

  /// 按拖拽起止下标重排端口转发规则并落盘
  ///
  /// 传入 [filterHostId] 时仅在筛选后的主机子集内重排，并将结果回填至全局规则列表的
  /// 原始槽位中，不改变其他主机规则的相对顺序。
  Future<void> reorderRules({
    required int oldIndex,
    required int newIndex,
    String? filterHostId,
  }) {
    return _enqueueMutation(() async {
      // 根据是否处于主机筛选视图计算重排后的全局规则列表
      final List<SshTunnelRule> next;
      if (filterHostId == null) {
        final List<SshTunnelRule>? reordered = reorderListItem<SshTunnelRule>(
          state.rules,
          oldIndex,
          newIndex,
        );
        if (reordered == null) {
          return;
        }

        next = reordered;
      } else {
        final List<int> hostSlots = <int>[];
        final List<SshTunnelRule> hostRules = <SshTunnelRule>[];
        for (int i = 0; i < state.rules.length; i += 1) {
          if (state.rules[i].hostId == filterHostId) {
            hostSlots.add(i);
            hostRules.add(state.rules[i]);
          }
        }

        final List<SshTunnelRule>? reorderedSubset =
            reorderListItem<SshTunnelRule>(hostRules, oldIndex, newIndex);
        if (reorderedSubset == null) {
          return;
        }

        next = List<SshTunnelRule>.from(state.rules);
        for (int i = 0; i < hostSlots.length; i += 1) {
          next[hostSlots[i]] = reorderedSubset[i];
        }
      }

      // 持久化并刷新运行状态快照
      await ref.read(terminalRepositoryProvider).saveTunnelRules(next);
      if (ref.mounted) {
        state = state.copyWith(rules: next);
      }
    });
  }

  /// 基于已连接的 [TerminalSession] 启动指定本地端口转发隧道
  Future<void> startTunnel({
    required SshTunnelRule rule,
    required TerminalSession session,
  }) async {
    if (_handles.containsKey(rule.id)) {
      return;
    }

    final SSHClient? client = session.client;
    if (!session.isConnected || client == null || client.isClosed) {
      _setRuntime(
        SshTunnelRuntime(
          ruleId: rule.id,
          isRunning: false,
          errorMessage: AppL10n.current.tunnelStartNeedSsh,
        ),
      );
      return;
    }

    try {
      final ServerSocket server = await ServerSocket.bind(
        InternetAddress.loopbackIPv4,
        rule.localPort,
      );

      late final _RunningTunnelHandle handle;
      final StreamSubscription<Socket> sub = server.listen(
        (Socket localSocket) {
          unawaited(
            _pipeConnection(
              handle: handle,
              localSocket: localSocket,
              session: session,
            ),
          );
        },
        onError: (Object error) {
          AppLogger.warn(
            modulePath: 'features/terminal/data',
            className: 'SshTunnelManagerNotifier',
            methodName: 'startTunnel',
            message: 'Local tunnel server socket error.',
            params: <String, Object?>{
              'ruleId': rule.id,
              'error': error.toString(),
            },
          );
          unawaited(
            stopTunnel(
              rule.id,
              errorMessage: AppL10n.current.tunnelLocalListenError('$error'),
            ),
          );
        },
      );

      handle = _RunningTunnelHandle(
        rule: rule,
        serverSocket: server,
        acceptSubscription: sub,
      );
      _handles[rule.id] = handle;

      _setRuntime(
        SshTunnelRuntime(ruleId: rule.id, isRunning: true),
      );

      AppLogger.info(
        modulePath: 'features/terminal/data',
        className: 'SshTunnelManagerNotifier',
        methodName: 'startTunnel',
        message: 'Started SSH local port forward tunnel.',
        params: <String, Object?>{
          'localPort': rule.localPort,
          'remoteHost': rule.remoteHost,
          'remotePort': rule.remotePort,
        },
      );
    } catch (error) {
      _setRuntime(
        SshTunnelRuntime(
          ruleId: rule.id,
          isRunning: false,
          errorMessage: AppL10n.current.tunnelBindLocalPortFailed(
            rule.localPort,
            '$error',
          ),
        ),
      );
      AppLogger.warn(
        modulePath: 'features/terminal/data',
        className: 'SshTunnelManagerNotifier',
        methodName: 'startTunnel',
        message: 'Failed to bind local port for SSH tunnel.',
        params: <String, Object?>{
          'localPort': rule.localPort,
          'error': error.toString(),
        },
      );
    }
  }

  /// 将单条本地 TCP 连接双向转发至远端 SSH `forwardLocal` 通道
  Future<void> _pipeConnection({
    required _RunningTunnelHandle handle,
    required Socket localSocket,
    required TerminalSession session,
  }) async {
    final SSHClient? client = session.client;
    if (!session.isConnected || client == null || client.isClosed) {
      localSocket.destroy();
      await stopTunnel(
        handle.rule.id,
        errorMessage: AppL10n.current.tunnelStoppedByDisconnect,
      );
      return;
    }

    handle.sockets.add(localSocket);
    handle.activeConnections += 1;
    _publishHandleStats(handle);

    SSHForwardChannel? forward;
    StreamSubscription<Uint8List>? localToRemote;
    StreamSubscription<Uint8List>? remoteToLocal;

    try {
      forward = await client.forwardLocal(
        handle.rule.remoteHost,
        handle.rule.remotePort,
      );

      localSocket.done.ignore();
      final Completer<void> done = Completer<void>();

      /// 安全结束双向流转发等待
      void finish() {
        if (!done.isCompleted) {
          done.complete();
        }
      }

      localToRemote = localSocket.listen(
        (Uint8List chunk) {
          handle.bytesTransferred += chunk.length;
          try {
            forward?.sink.add(chunk);
          } catch (_) {
            finish();
          }
        },
        onError: (_) => finish(),
        onDone: finish,
      );

      remoteToLocal = forward.stream.listen(
        (Uint8List chunk) {
          handle.bytesTransferred += chunk.length;
          try {
            localSocket.add(chunk);
          } catch (_) {
            finish();
          }
        },
        onError: (_) => finish(),
        onDone: finish,
      );

      await done.future;
    } catch (_) {
      // 单条客户端连接异常不影响隧道继续受理新连接
    } finally {
      await localToRemote?.cancel();
      await remoteToLocal?.cancel();
      try {
        await forward?.sink.close();
      } catch (_) {
        // 忽略关闭异常
      }
      try {
        localSocket.destroy();
      } catch (_) {
        // 忽略关闭异常
      }
      handle.sockets.remove(localSocket);
      if (handle.activeConnections > 0) {
        handle.activeConnections -= 1;
      }
      if (_handles[handle.rule.id] == handle) {
        _publishHandleStats(handle);
      }
    }
  }

  /// 停止指定隧道并释放本地监听端口
  Future<void> stopTunnel(String ruleId, {String errorMessage = ''}) async {
    final _RunningTunnelHandle? handle = _handles.remove(ruleId);
    if (handle != null) {
      await handle.closeAll();
      AppLogger.info(
        modulePath: 'features/terminal/data',
        className: 'SshTunnelManagerNotifier',
        methodName: 'stopTunnel',
        message: 'Stopped SSH local port forward tunnel.',
        params: <String, Object?>{'ruleId': ruleId},
      );
    }

    _setRuntime(
      SshTunnelRuntime(
        ruleId: ruleId,
        isRunning: false,
        errorMessage: errorMessage,
      ),
    );
  }

  /// 停止绑定到指定主机的全部活跃隧道
  Future<void> stopTunnelsForHost(String hostId) async {
    final List<String> matchedIds = _handles.values
        .where((_RunningTunnelHandle h) => h.rule.hostId == hostId)
        .map((_RunningTunnelHandle h) => h.rule.id)
        .toList();
    for (final String id in matchedIds) {
      await stopTunnel(id);
    }
  }

  /// 停止全部活跃隧道
  Future<void> stopAllTunnels() async {
    final List<String> allIds = _handles.keys.toList();
    for (final String id in allIds) {
      await stopTunnel(id);
    }
  }

  /// 将底层句柄的实时统计刷新到状态表
  void _publishHandleStats(_RunningTunnelHandle handle) {
    _setRuntime(
      SshTunnelRuntime(
        ruleId: handle.rule.id,
        isRunning: true,
        activeConnections: handle.activeConnections,
        bytesTransferred: handle.bytesTransferred,
      ),
    );
  }

  /// 更新单条规则运行态
  void _setRuntime(SshTunnelRuntime runtime) {
    final Map<String, SshTunnelRuntime> next =
        Map<String, SshTunnelRuntime>.from(state.runtimes);
    next[runtime.ruleId] = runtime;
    state = state.copyWith(runtimes: next);
  }
}

/// SSH 端口转发隧道管理 Provider
final NotifierProvider<SshTunnelManagerNotifier, SshTunnelsState>
sshTunnelsProvider =
    NotifierProvider<SshTunnelManagerNotifier, SshTunnelsState>(
      SshTunnelManagerNotifier.new,
    );
