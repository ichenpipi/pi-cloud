import 'dart:async';
import 'dart:io';

import '../../../core/l10n/app_l10n.dart';
import '../../../core/utils/diagnostic_error_formatter.dart';
import '../../../data/network/online_tool_urls.dart';

/// 单次 TCPing 探测样本
class TcpingSample {
  /// 构造单次 TCPing 样本
  const TcpingSample({
    required this.sequence,
    required this.success,
    this.latencyMs,
    this.errorMessage = '',
  });

  /// 探测序号（从 1 开始）
  final int sequence;

  /// 是否成功完成 TCP 握手
  final bool success;

  /// 握手耗时（毫秒），失败时为 `null`
  final int? latencyMs;

  /// 失败原因说明
  final String errorMessage;
}

/// TCPing 批量探测汇总结果
class TcpingSummary {
  /// 构造 TCPing 汇总结果
  const TcpingSummary({
    required this.host,
    required this.port,
    required this.samples,
  });

  /// 目标主机或 IP
  final String host;

  /// 目标端口
  final int port;

  /// 全部单次探测样本
  final List<TcpingSample> samples;

  /// 成功次数
  int get successCount {
    int count = 0;
    for (final TcpingSample item in samples) {
      if (item.success) {
        count += 1;
      }
    }

    return count;
  }

  /// 丢包率（`0..100`）
  double get lossPercent {
    if (samples.isEmpty) {
      return 0.0;
    }

    return ((samples.length - successCount) / samples.length) * 100.0;
  }

  /// 最小延迟（毫秒）
  int? get minLatencyMs {
    int? minValue;
    for (final TcpingSample item in samples) {
      final int? ms = item.latencyMs;
      if (ms == null) {
        continue;
      }

      if (minValue == null || ms < minValue) {
        minValue = ms;
      }
    }

    return minValue;
  }

  /// 最大延迟（毫秒）
  int? get maxLatencyMs {
    int? maxValue;
    for (final TcpingSample item in samples) {
      final int? ms = item.latencyMs;
      if (ms == null) {
        continue;
      }

      if (maxValue == null || ms > maxValue) {
        maxValue = ms;
      }
    }

    return maxValue;
  }

  /// 平均延迟（毫秒）
  double? get avgLatencyMs {
    int total = 0;
    int count = 0;
    for (final TcpingSample item in samples) {
      final int? ms = item.latencyMs;
      if (ms != null) {
        total += ms;
        count += 1;
      }
    }

    if (count == 0) {
      return null;
    }

    return total / count;
  }
}

/// TCPing 探测取消令牌
///
/// 供页面在用户主动停止探测或离开页面时立即中断正在建立的连接与轮次等待。
class TcpingCancellationToken {
  /// 构造初始未取消状态的令牌
  TcpingCancellationToken();

  /// 内部取消状态标记
  bool _cancelled = false;

  /// 当前取消通知完成器（用于唤醒等待中的连接或间隔休眠）
  final Completer<void> _cancelCompleter = Completer<void>();

  /// 当前处于连接阶段的可取消连接任务
  ConnectionTask<Socket>? _activeTask;

  /// 当前是否已请求取消
  bool get isCancelled => _cancelled;

  /// 取消触发时完成的 Future
  Future<void> get onCancelled => _cancelCompleter.future;

  /// 绑定当前正在进行的 Socket 连接任务，以便取消时立即中止握手
  void _attachTask(ConnectionTask<Socket>? task) {
    _activeTask = task;
    if (_cancelled && task != null) {
      task.cancel();
    }
  }

  /// 标记为已取消并立即中止在途连接任务
  void cancel() {
    if (_cancelled) {
      return;
    }

    _cancelled = true;
    _activeTask?.cancel();
    _activeTask = null;
    if (!_cancelCompleter.isCompleted) {
      _cancelCompleter.complete();
    }
  }
}

/// TCPing 端口连通与延迟探测服务
final class TcpingService {
  /// 禁止实例化
  TcpingService._();

  /// 执行可响应取消令牌的间隔等待
  static Future<void> _sleepWithCancellation(
    Duration interval,
    TcpingCancellationToken token,
  ) async {
    if (interval <= Duration.zero || token.isCancelled) {
      return;
    }

    final Completer<void> done = Completer<void>();
    final Timer timer = Timer(interval, () {
      if (!done.isCompleted) {
        done.complete();
      }
    });

    await Future.any<void>(<Future<void>>[done.future, token.onCancelled]);
    timer.cancel();
  }

  /// 对目标主机与端口执行连续 TCP 握手探测（TCPing），支持中途取消
  static Future<TcpingSummary> runTcping({
    required String host,
    required int port,
    int count = 4,
    Duration timeout = const Duration(seconds: 4),
    Duration interval = const Duration(milliseconds: 350),
    TcpingCancellationToken? cancellationToken,
    void Function(TcpingSample sample)? onSample,
  }) async {
    final String normalizedHost = OnlineToolUrls.normalizeHostInput(host);
    if (normalizedHost.isEmpty || port < 1 || port > 65535) {
      throw FormatException(AppL10n.current.toolsInvalidHostPort);
    }

    final TcpingCancellationToken token =
        cancellationToken ?? TcpingCancellationToken();
    final List<TcpingSample> samples = <TcpingSample>[];

    // 逐轮执行 TCP 握手并响应取消令牌，避免离页或手动停止后继续发包
    for (int i = 1; i <= count; i += 1) {
      if (token.isCancelled) {
        break;
      }

      final Stopwatch sw = Stopwatch()..start();
      TcpingSample sample;
      ConnectionTask<Socket>? connectionTask;
      try {
        connectionTask = await Socket.startConnect(normalizedHost, port);
        if (token.isCancelled) {
          connectionTask.cancel();
          break;
        }

        token._attachTask(connectionTask);
        final Socket socket = await connectionTask.socket.timeout(timeout);
        sw.stop();
        socket.destroy();
        if (token.isCancelled) {
          break;
        }

        sample = TcpingSample(
          sequence: i,
          success: true,
          latencyMs: sw.elapsedMilliseconds,
        );
      } on TimeoutException {
        connectionTask?.cancel();
        sw.stop();
        if (token.isCancelled) {
          break;
        }

        sample = TcpingSample(
          sequence: i,
          success: false,
          errorMessage: AppL10n.current.toolsConnectTimeoutSec(
            timeout.inSeconds,
          ),
        );
      } catch (error) {
        connectionTask?.cancel();
        sw.stop();
        if (token.isCancelled) {
          break;
        }

        sample = TcpingSample(
          sequence: i,
          success: false,
          errorMessage: DiagnosticErrorFormatter.format(error),
        );
      } finally {
        token._attachTask(null);
      }

      samples.add(sample);
      if (onSample != null) {
        onSample(sample);
      }

      if (i < count && !token.isCancelled) {
        await _sleepWithCancellation(interval, token);
      }
    }

    return TcpingSummary(
      host: normalizedHost,
      port: port,
      samples: samples,
    );
  }
}
