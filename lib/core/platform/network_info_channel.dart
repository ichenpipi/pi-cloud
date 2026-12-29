import 'dart:io';

import 'package:flutter/services.dart';

import '../logging/app_logger.dart';

/// 原生网络接口链路详情摘要
///
/// 封装操作系统为单个网络接口下发的默认网关、DNS 服务器及默认出网标记。
class NativeInterfaceLinkInfo {
  /// 构造原生网络接口链路详情
  const NativeInterfaceLinkInfo({
    required this.interfaceName,
    this.ipv4Gateway,
    this.ipv6Gateway,
    this.dnsServers = const <String>[],
    this.isActiveDefault = false,
  });

  /// 系统网络接口名称（如 `wlan0`、`tun0`）
  final String interfaceName;

  /// 系统默认路由解析出的 IPv4 网关地址，无可用网关时为 `null`
  final String? ipv4Gateway;

  /// 系统默认路由解析出的 IPv6 网关地址，无可用网关时为 `null`
  final String? ipv6Gateway;

  /// 该接口关联的 DNS 服务器列表（IPv4 优先，已去重）
  final List<String> dnsServers;

  /// 是否为当前系统默认出网网络接口
  final bool isActiveDefault;
}

/// Android 原生网络链路详情读取通道
///
/// 通过 Android `ConnectivityManager.getLinkProperties` 读取活跃接口的默认网关与 DNS，
/// 非 Android 平台或读取失败时返回空映射，不阻断上层展示。
final class NetworkInfoChannel {
  /// 禁止实例化
  NetworkInfoChannel._();

  /// 与 Android 原生层约定的 MethodChannel 名称
  static const MethodChannel _channel = MethodChannel(
    'com.ichenpipi.picloud/network_info',
  );

  /// 读取当前全部活跃网络接口的链路详情，返回按接口名称索引的映射
  static Future<Map<String, NativeInterfaceLinkInfo>> getLinkDetails() async {
    if (!Platform.isAndroid) {
      return const <String, NativeInterfaceLinkInfo>{};
    }

    try {
      final Map<Object?, Object?>? raw = await _channel
          .invokeMapMethod<Object?, Object?>('getLinkDetails');
      if (raw == null || raw.isEmpty) {
        return const <String, NativeInterfaceLinkInfo>{};
      }

      final Map<String, NativeInterfaceLinkInfo> parsed =
          <String, NativeInterfaceLinkInfo>{};
      for (final MapEntry<Object?, Object?> entry in raw.entries) {
        final Object? rawKey = entry.key;
        final Object? rawValue = entry.value;
        if (rawKey is! String || rawValue is! Map<Object?, Object?>) {
          continue;
        }

        final String name = rawKey.trim();
        if (name.isEmpty) {
          continue;
        }

        final String? ipv4Gateway = _normalizeOptionalText(
          rawValue['ipv4Gateway'],
        );
        final String? ipv6Gateway = _normalizeOptionalText(
          rawValue['ipv6Gateway'],
        );
        final List<String> dnsServers = _parseDnsList(rawValue['dnsServers']);
        final bool isActiveDefault = rawValue['isActiveDefault'] == true;

        parsed[name] = NativeInterfaceLinkInfo(
          interfaceName: name,
          ipv4Gateway: ipv4Gateway,
          ipv6Gateway: ipv6Gateway,
          dnsServers: dnsServers,
          isActiveDefault: isActiveDefault,
        );
      }

      return parsed;
    } on PlatformException catch (error) {
      AppLogger.warn(
        modulePath: 'core/platform',
        className: 'NetworkInfoChannel',
        methodName: 'getLinkDetails',
        message: 'Failed to read native Android network link details.',
        params: <String, Object?>{'code': error.code, 'detail': error.message},
      );
      return const <String, NativeInterfaceLinkInfo>{};
    } on MissingPluginException {
      return const <String, NativeInterfaceLinkInfo>{};
    }
  }

  /// 规范化原生返回的可选字符串，空白时返回 `null`
  static String? _normalizeOptionalText(Object? raw) {
    if (raw is! String) {
      return null;
    }

    final String trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return null;
    }

    return trimmed;
  }

  /// 解析原生返回的 DNS 地址列表并去重保序
  static List<String> _parseDnsList(Object? raw) {
    if (raw is! List<Object?>) {
      return const <String>[];
    }

    final List<String> servers = <String>[];
    final Set<String> seen = <String>{};
    for (final Object? item in raw) {
      if (item is! String) {
        continue;
      }

      final String trimmed = item.trim();
      if (trimmed.isNotEmpty && seen.add(trimmed)) {
        servers.add(trimmed);
      }
    }

    return servers;
  }
}
