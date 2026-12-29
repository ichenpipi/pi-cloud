import 'dart:async';

/// 监控页与详情页复用的自动轮询定时器管理器
///
/// 按目标轮询秒数启停周期任务，仅在间隔变化时重建定时器，避免重复注册与遗漏释放。
class MonitorAutoRefreshController {
  /// 当前运行中的周期定时器
  Timer? _timer;

  /// 当前生效的轮询间隔秒数（`0` 表示已停止）
  int _activeSeconds = 0;

  /// 根据期望间隔同步定时器状态（`<= 0` 表示停止，变化时自动重建）
  void sync({
    required int desiredSeconds,
    required void Function() onTick,
  }) {
    final int normalized = desiredSeconds > 0 ? desiredSeconds : 0;
    if (normalized == _activeSeconds) {
      return;
    }

    stop();
    _activeSeconds = normalized;
    if (normalized > 0) {
      _timer = Timer.periodic(Duration(seconds: normalized), (_) {
        onTick();
      });
    }
  }

  /// 停止当前轮询定时器并清零状态
  void stop() {
    _timer?.cancel();
    _timer = null;
    _activeSeconds = 0;
  }

  /// 释放定时器资源
  void dispose() {
    stop();
  }
}
