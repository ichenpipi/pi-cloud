import 'dart:convert';
import 'dart:io';

import '../../../core/l10n/app_l10n.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/utils/diagnostic_error_formatter.dart';
import '../../../data/network/http_response_reader.dart';

/// 出口公网 IP 查询结果
class PublicIpInfo {
  /// 构造出口 IP 信息
  const PublicIpInfo({
    required this.ip,
    required this.location,
    required this.isp,
    required this.asn,
    required this.latencyMs,
    required this.sourceName,
  });

  /// 公网 IP 地址
  final String ip;

  /// 国家/地区/城市归属描述
  final String location;

  /// 运营商或组织名称
  final String isp;

  /// 自治系统编号（ASN）
  final String asn;

  /// 本次查询响应耗时（毫秒）
  final int latencyMs;

  /// 返回结果的接口来源名称
  final String sourceName;
}

/// 本机出口公网 IP 与归属地查询服务
final class PublicIpService {
  /// 禁止实例化
  PublicIpService._();

  /// 查询当前本机出口公网 IP、归属地与运营商信息（主备源自动回退）
  static Future<PublicIpInfo> fetchPublicIpInfo({
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final List<({String name, Uri uri})> endpoints = <({String name, Uri uri})>[
      (name: 'ip.sb', uri: Uri.parse('https://api.ip.sb/geoip')),
      (name: 'ipwho.is', uri: Uri.parse('https://ipwho.is/')),
    ];

    Object? lastError;
    for (final ({String name, Uri uri}) endpoint in endpoints) {
      final HttpClient client = HttpClient();
      client.connectionTimeout = timeout;
      final Stopwatch sw = Stopwatch()..start();

      try {
        final HttpClientRequest request = await client
            .getUrl(endpoint.uri)
            .timeout(timeout);
        request.headers.set(HttpHeaders.acceptHeader, 'application/json');
        request.headers.set(HttpHeaders.userAgentHeader, 'PiCloudTools/1.0');

        final HttpClientResponse response = await request.close().timeout(
          timeout,
        );
        final String body = await HttpResponseReader.readUtf8Body(
          response,
          timeout: timeout,
        );
        sw.stop();

        if (response.statusCode != 200) {
          throw HttpException('HTTP ${response.statusCode}');
        }

        final Object? decoded = jsonDecode(body);
        if (decoded is! Map<String, dynamic>) {
          throw const FormatException('GeoIP response root must be a JSON object');
        }

        final PublicIpInfo info = parseGeoIpJson(
          json: decoded,
          sourceName: endpoint.name,
          latencyMs: sw.elapsedMilliseconds,
        );

        AppLogger.info(
          modulePath: 'features/tools/services',
          className: 'PublicIpService',
          methodName: 'fetchPublicIpInfo',
          message: 'Resolved public IP info.',
          params: <String, Object?>{
            'source': endpoint.name,
            'latencyMs': info.latencyMs,
          },
        );
        return info;
      } catch (error) {
        lastError = error;
        AppLogger.warn(
          modulePath: 'features/tools/services',
          className: 'PublicIpService',
          methodName: 'fetchPublicIpInfo',
          message: 'GeoIP endpoint failed, trying fallback.',
          params: <String, Object?>{
            'source': endpoint.name,
            'error': error.toString(),
          },
        );
      } finally {
        client.close(force: true);
      }
    }

    final String reason = lastError != null
        ? DiagnosticErrorFormatter.format(lastError)
        : '';
    throw StateError(AppL10n.current.toolsPublicIpError(reason));
  }

  /// 解析主备 GeoIP 接口 JSON 响应为统一 [PublicIpInfo]
  static PublicIpInfo parseGeoIpJson({
    required Map<String, dynamic> json,
    required String sourceName,
    required int latencyMs,
  }) {
    final String ip = (json['ip'] as String?)?.trim() ?? '';
    if (ip.isEmpty) {
      throw const FormatException('GeoIP payload missing ip field');
    }

    final String country = (json['country'] as String?)?.trim() ?? '';
    final String region = (json['region'] as String?)?.trim() ?? '';
    final String city = (json['city'] as String?)?.trim() ?? '';

    final List<String> locParts = <String>[];
    for (final String part in <String>[country, region, city]) {
      if (part.isNotEmpty && !locParts.contains(part)) {
        locParts.add(part);
      }
    }

    String isp =
        (json['isp'] as String?)?.trim() ??
        (json['organization'] as String?)?.trim() ??
        '';
    String asn = '';

    final Object? rawAsn = json['asn'];
    if (rawAsn is int && rawAsn > 0) {
      asn = 'AS$rawAsn';
    } else if (rawAsn is String && rawAsn.trim().isNotEmpty) {
      asn = rawAsn.trim().startsWith('AS') ? rawAsn.trim() : 'AS${rawAsn.trim()}';
    }

    final Object? connection = json['connection'];
    if (connection is Map<String, dynamic>) {
      if (isp.isEmpty) {
        isp =
            (connection['isp'] as String?)?.trim() ??
            (connection['org'] as String?)?.trim() ??
            '';
      }

      if (asn.isEmpty) {
        final Object? connAsn = connection['asn'];
        if (connAsn is int && connAsn > 0) {
          asn = 'AS$connAsn';
        }
      }
    }

    return PublicIpInfo(
      ip: ip,
      location: locParts.isEmpty
          ? AppL10n.current.toolsUnknownLocation
          : locParts.join(', '),
      isp: isp.isEmpty ? AppL10n.current.toolsUnknownIsp : isp,
      asn: asn.isEmpty ? '-' : asn,
      latencyMs: latencyMs,
      sourceName: sourceName,
    );
  }
}
