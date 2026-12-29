import 'dart:io';

import 'package:flutter/services.dart';

import '../../l10n/generated/app_localizations.dart';
import '../l10n/app_l10n.dart';
import '../logging/app_logger.dart';

/// Android 后台保活前台服务桥接通道
///
/// 负责通知权限申请、前台常驻通知状态同步以及接收通知栏「全部断开」快捷动作回调。
final class KeepAliveChannel {
  /// 禁止实例化
  KeepAliveChannel._();

  /// 原生平台方法通道
  static const MethodChannel _channel = MethodChannel(
    'com.ichenpipi.picloud/keepalive',
  );

  /// 通知栏点击「全部断开」时的回调
  static Future<void> Function()? _onDisconnectAll;

  /// 是否已完成通道反向回调注册
  static bool _initialized = false;

  /// 注册通知栏「全部断开」动作回调
  static void registerDisconnectAllHandler(Future<void> Function() handler) {
    _onDisconnectAll = handler;
    if (_initialized) {
      return;
    }

    _initialized = true;
    _channel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'disconnectAll') {
        final Future<void> Function()? callback = _onDisconnectAll;
        if (callback != null) {
          await callback();
        }
      }
    });
  }

  /// 申请 Android 13+ 通知权限（低于 Android 13 或非 Android 平台直接返回 `true`）
  static Future<bool> requestNotificationPermission() async {
    if (!Platform.isAndroid) {
      return true;
    }

    try {
      final bool? granted = await _channel.invokeMethod<bool>(
        'requestNotificationPermission',
      );
      return granted == true;
    } catch (error) {
      AppLogger.warn(
        modulePath: 'core/platform',
        className: 'KeepAliveChannel',
        methodName: 'requestNotificationPermission',
        message: 'Failed to request notification permission.',
        params: <String, Object?>{'error': error.toString()},
      );
      return false;
    }
  }

  /// 启动或刷新后台保活前台通知
  static Future<void> startOrUpdate({
    required int sessionCount,
    required int tunnelCount,
  }) async {
    if (!Platform.isAndroid) {
      return;
    }

    final AppLocalizations l10n = AppL10n.current;
    final List<String> parts = <String>[
      if (sessionCount > 0) l10n.keepAliveSessionsPart(sessionCount),
      if (tunnelCount > 0) l10n.keepAliveTunnelsPart(tunnelCount),
    ];
    final String detailText = parts.isEmpty
        ? l10n.keepAliveNotificationIdle
        : parts.join(l10n.localeName == 'zh' ? '，' : ', ');

    try {
      await _channel.invokeMethod<void>(
        'startOrUpdate',
        <String, Object>{
          'sessionCount': sessionCount,
          'tunnelCount': tunnelCount,
          'title': l10n.keepAliveNotificationTitle,
          'text': detailText,
          'disconnectLabel': l10n.keepAliveDisconnectAction,
          'channelName': l10n.keepAliveChannelName,
          'channelDesc': l10n.keepAliveChannelDesc,
        },
      );
    } catch (error) {
      AppLogger.warn(
        modulePath: 'core/platform',
        className: 'KeepAliveChannel',
        methodName: 'startOrUpdate',
        message: 'Failed to update keepalive service.',
        params: <String, Object?>{'error': error.toString()},
      );
    }
  }

  /// 停止后台保活前台通知
  static Future<void> stop() async {
    if (!Platform.isAndroid) {
      return;
    }

    try {
      await _channel.invokeMethod<void>('stop');
    } catch (error) {
      AppLogger.warn(
        modulePath: 'core/platform',
        className: 'KeepAliveChannel',
        methodName: 'stop',
        message: 'Failed to stop keepalive service.',
        params: <String, Object?>{'error': error.toString()},
      );
    }
  }
}
