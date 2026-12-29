import 'dart:async';
import 'dart:io';

import '../l10n/app_l10n.dart';

/// 网络诊断异常本地化与净化格式化工具
///
/// 剥离 Dart 内部异常类名与底层前缀，将超时、Socket 与协议异常整理为适合直接展示给用户的文本。
final class DiagnosticErrorFormatter {
  /// 禁止实例化
  DiagnosticErrorFormatter._();

  /// 需要剥离的常见底层 Dart 异常前缀列表
  static const List<String> _internalPrefixes = <String>[
    'Bad state: ',
    'FormatException: ',
    'HttpException: ',
    'SocketException: ',
    'HandshakeException: ',
    'TlsException: ',
    'TimeoutException: ',
    'Exception: ',
  ];

  /// 将诊断过程中抛出的任意异常格式化为纯净可读的提示文本
  static String format(Object error) {
    // 超时异常优先使用本地化超时提示
    if (error is TimeoutException) {
      final String msg = (error.message ?? '').trim();
      if (msg.isNotEmpty) {
        return msg;
      }

      final int seconds = error.duration?.inSeconds ?? 0;
      if (seconds > 0) {
        return AppL10n.current.toolsConnectTimeoutSec(seconds);
      }

      return AppL10n.current.toolsConnectTimeoutSec(1);
    }

    // Socket 异常优先返回主消息或系统底层说明
    if (error is SocketException) {
      final String msg = error.message.trim();
      final String osMsg = (error.osError?.message ?? '').trim();
      if (msg.isNotEmpty && osMsg.isNotEmpty && !msg.contains(osMsg)) {
        return '$msg ($osMsg)';
      }
      if (msg.isNotEmpty) {
        return msg;
      }
      if (osMsg.isNotEmpty) {
        return osMsg;
      }
    }

    // 其余异常剥离常见 Dart 异常类前缀并保留主体说明
    String text = error.toString().trim();
    for (final String prefix in _internalPrefixes) {
      if (text.startsWith(prefix)) {
        text = text.substring(prefix.length).trim();
        break;
      }
    }

    if (text.isNotEmpty) {
      return text;
    }

    return error.toString();
  }
}
