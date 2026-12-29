import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../logging/app_logger.dart';

/// Android 原生输入法动画提交态桥接通道
///
/// 在 Android 11+（API 30+）上由原生 `WindowInsetsAnimation.Callback` 执行非对称单次提交：
/// 输入法收起或变矮时在第 0 帧立即提交新高度，弹出或变高时在接近到位后单次提交目标高度，
/// 避免 TLHC `InAppWebView` 随软键盘逐帧 `resize` 导致掉帧或收起露白缝；
/// 低于 Android 11 或非 Android 平台保持 `supportsNativeAnimation = false`，由调用方回退至 `viewInsets`。
final class ImeInsetsChannel {
  /// 禁止实例化
  ImeInsetsChannel._();

  /// 与 Android 原生层约定的 MethodChannel 名称
  static const MethodChannel _channel = MethodChannel(
    'com.ichenpipi.picloud/ime_insets',
  );

  /// 原生侧最近一次提交的输入法底部高度（物理像素）
  static final ValueNotifier<double> committedInsetPx = ValueNotifier<double>(
    0.0,
  );

  /// 当前运行平台是否支持原生输入法动画非对称提交（Android 11+ 为 `true`）
  static final ValueNotifier<bool> supportsNativeAnimation =
      ValueNotifier<bool>(false);

  /// 是否已完成通道监听注册与初始状态查询
  static bool _initialized = false;

  /// 初始化通道监听并同步当前原生输入法状态（幂等，可重复调用）
  static Future<void> ensureInitialized() async {
    if (_initialized || !Platform.isAndroid) {
      return;
    }

    _initialized = true;
    _channel.setMethodCallHandler(_handleNativeCall);

    // 拉取原生能力标记与当前输入法高度，确保通道就绪前已弹出键盘的场景也能对齐
    try {
      final Map<Object?, Object?>? state = await _channel
          .invokeMapMethod<Object?, Object?>('getState');
      if (state == null) {
        return;
      }

      final bool supported = state['supported'] == true;
      final Object? rawInsetPx = state['insetPx'];
      final double insetPx = rawInsetPx is num
          ? rawInsetPx.toDouble().clamp(0.0, double.infinity)
          : 0.0;
      supportsNativeAnimation.value = supported;
      committedInsetPx.value = insetPx;
    } on MissingPluginException {
      // 单元测试或无原生宿主环境下静默回退至 Flutter viewInsets
      supportsNativeAnimation.value = false;
      committedInsetPx.value = 0.0;
    } catch (error) {
      AppLogger.warn(
        modulePath: 'core/platform',
        className: 'ImeInsetsChannel',
        methodName: 'ensureInitialized',
        message: 'Failed to initialize native IME insets channel.',
        params: <String, Object?>{'error': error.toString()},
      );
      supportsNativeAnimation.value = false;
    }
  }

  /// 处理 Android 原生层推送的输入法高度提交事件
  static Future<void> _handleNativeCall(MethodCall call) async {
    if (call.method != 'onImeInsetCommitted') {
      return;
    }

    final Object? args = call.arguments;
    if (args is! Map<Object?, Object?>) {
      return;
    }

    final Object? rawInsetPx = args['insetPx'];
    if (rawInsetPx is num) {
      final double nextPx = rawInsetPx.toDouble().clamp(0.0, double.infinity);
      if ((nextPx - committedInsetPx.value).abs() >= 0.5) {
        committedInsetPx.value = nextPx;
      }
    }
  }
}
