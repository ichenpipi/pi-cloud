import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 全局生物识别锁屏门控状态
///
/// 统一由顶层 [MaterialApp.builder] 消费，确保锁屏覆盖全部一级与二级路由及弹窗，
/// 同时保持底层主壳与保活工作台不被卸载销毁。
class AppLockState {
  /// 构造全局锁屏状态
  const AppLockState({
    this.isLocked = false,
    this.pendingShortcutType,
  });

  /// 当前是否处于锁屏遮挡状态
  final bool isLocked;

  /// 锁屏期间暂存的桌面快捷方式动作标识（解锁后立即执行）
  final String? pendingShortcutType;

  /// 返回修改指定字段后的副本
  AppLockState copyWith({
    bool? isLocked,
    String? pendingShortcutType,
    bool clearPendingShortcut = false,
  }) {
    final String? resolvedShortcut;
    if (clearPendingShortcut) {
      resolvedShortcut = null;
    } else if (pendingShortcutType != null) {
      resolvedShortcut = pendingShortcutType;
    } else {
      resolvedShortcut = this.pendingShortcutType;
    }

    return AppLockState(
      isLocked: isLocked ?? this.isLocked,
      pendingShortcutType: resolvedShortcut,
    );
  }
}

/// 全局锁屏门控状态控制器
class AppLockNotifier extends Notifier<AppLockState> {
  @override
  AppLockState build() {
    return const AppLockState();
  }

  /// 进入全屏锁定状态
  void lock() {
    if (state.isLocked) {
      return;
    }

    state = state.copyWith(isLocked: true);
  }

  /// 认证通过后解除锁定状态
  void unlock() {
    if (!state.isLocked) {
      return;
    }

    state = state.copyWith(isLocked: false);
  }

  /// 暂存锁屏期间收到的桌面快捷方式标识
  void setPendingShortcut(String shortcutType) {
    state = state.copyWith(pendingShortcutType: shortcutType);
  }

  /// 取出并清空暂存的桌面快捷方式标识
  String? consumePendingShortcut() {
    final String? pending = state.pendingShortcutType;
    if (pending == null) {
      return null;
    }

    state = state.copyWith(clearPendingShortcut: true);
    return pending;
  }
}

/// 全局锁屏门控状态 Provider
final NotifierProvider<AppLockNotifier, AppLockState> appLockProvider =
    NotifierProvider<AppLockNotifier, AppLockState>(AppLockNotifier.new);
