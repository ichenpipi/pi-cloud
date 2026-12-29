import 'dart:io';

import 'package:flutter/services.dart';

import '../logging/app_logger.dart';

/// Android 窗口隐私保护桥接通道
///
/// 通过原生 `FLAG_SECURE` 控制截屏与最近任务缩略图隐藏，非 Android 平台静默跳过。
final class PrivacyChannel {
  /// 禁止实例化
  PrivacyChannel._();

  /// 与 Android 原生层约定的 MethodChannel 名称
  static const MethodChannel _channel = MethodChannel(
    'com.ichenpipi.picloud/privacy',
  );

  /// 设置是否启用系统防截屏与多任务隐私保护
  static Future<void> setSecureWindowEnabled(bool enabled) async {
    if (!Platform.isAndroid) {
      return;
    }

    try {
      await _channel.invokeMethod<void>(
        'setSecureWindow',
        <String, Object>{'enabled': enabled},
      );
      AppLogger.info(
        modulePath: 'core/platform',
        className: 'PrivacyChannel',
        methodName: 'setSecureWindowEnabled',
        message: 'Updated Android FLAG_SECURE state.',
        params: <String, Object?>{'enabled': enabled},
      );
    } on PlatformException catch (error, stackTrace) {
      AppLogger.warn(
        modulePath: 'core/platform',
        className: 'PrivacyChannel',
        methodName: 'setSecureWindowEnabled',
        message: 'Failed to update Android FLAG_SECURE state.',
        params: <String, Object?>{'code': error.code, 'detail': error.message},
      );
      assert(() {
        AppLogger.error(
          modulePath: 'core/platform',
          className: 'PrivacyChannel',
          methodName: 'setSecureWindowEnabled',
          message: 'Unexpected PlatformException in debug mode.',
          error: error,
          stackTrace: stackTrace,
        );
        return true;
      }());
    }
  }
}
