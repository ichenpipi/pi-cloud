import 'dart:async';
import 'dart:io';

import '../../core/logging/app_logger.dart';
import '../models/probe_result.dart';
import '../models/service_item.dart';

/// 域名 Cookie 读取回调函数类型
typedef CookieHeaderProvider = Future<String> Function(Uri uri);

/// 服务 HTTP 连通性与 TLS 证书到期探测客户端
///
/// 使用纯 Dart [HttpClient] 与 [SecureSocket] 执行探测，
/// 支持识别 2xx 在线、302 跳转至认证门户（服务存活待登录）、错误状态码及证书剩余有效期。
class ServiceProbeClient {
  /// 构造探测客户端
  ServiceProbeClient({
    this.requestTimeout = const Duration(seconds: 6),
    this.maxConcurrency = 6,
  });

  /// 单次请求与握手超时时间
  final Duration requestTimeout;

  /// 批量探测时的最大并发数
  final int maxConcurrency;

  /// 根据 HTTP 状态码与重定向目标判定服务可达状态
  static ProbeHealthStatus classifyHttpStatus({
    required int statusCode,
    String? locationHeader,
  }) {
    if (statusCode >= 200 && statusCode < 300) {
      return ProbeHealthStatus.online;
    }

    if (statusCode == 401 || statusCode == 403) {
      return ProbeHealthStatus.authRequired;
    }

    if (statusCode >= 300 && statusCode < 400) {
      final String target = (locationHeader ?? '').toLowerCase();
      if (target.contains('auth.') ||
          target.contains('login') ||
          target.contains('signin')) {
        return ProbeHealthStatus.authRequired;
      }

      return ProbeHealthStatus.online;
    }

    return ProbeHealthStatus.error;
  }

  /// 探测单条服务的 HTTP 可达性与 TLS 证书有效期
  Future<ProbeResult> probeService(
    ServiceItem service, {
    CookieHeaderProvider? cookieProvider,
  }) async {
    final Uri? uri = Uri.tryParse(service.url);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return ProbeResult(
        serviceId: service.id,
        healthStatus: ProbeHealthStatus.error,
        checkedAt: DateTime.now(),
        detailMessage: 'Invalid service URL',
      );
    }

    // 并行执行 HTTP 探测与 HTTPS 证书到期检测
    final Future<_HttpProbeOutcome> httpFuture = _probeHttp(
      uri: uri,
      cookieProvider: cookieProvider,
    );
    final Future<_CertProbeOutcome> certFuture;
    if (uri.scheme == 'https') {
      certFuture = _probeCertificate(uri);
    } else {
      certFuture = Future<_CertProbeOutcome>.value(const _CertProbeOutcome());
    }

    final _HttpProbeOutcome httpOutcome = await httpFuture;
    final _CertProbeOutcome certOutcome = await certFuture;
    final DateTime now = DateTime.now();

    return ProbeResult(
      serviceId: service.id,
      healthStatus: httpOutcome.status,
      checkedAt: now,
      httpStatusCode: httpOutcome.statusCode,
      latencyMs: httpOutcome.latencyMs,
      certificateStatus: certOutcome.status,
      certificateDaysRemaining: certOutcome.daysRemaining,
      certificateExpiresAt: certOutcome.expiresAt,
      detailMessage: httpOutcome.detailMessage.isNotEmpty
          ? httpOutcome.detailMessage
          : certOutcome.detailMessage,
    );
  }

  /// 批量并发探测多条服务，并通过回调增量回报每条结果
  Future<List<ProbeResult>> probeMany(
    List<ServiceItem> services, {
    CookieHeaderProvider? cookieProvider,
    void Function(ProbeResult result)? onSingleCompleted,
  }) async {
    if (services.isEmpty) {
      return const <ProbeResult>[];
    }

    final List<ProbeResult> results = <ProbeResult>[];
    int cursor = 0;

    // 使用固定数量 worker 协程池限制并发，避免移动网络瞬间拥塞
    final int workerCount =
        services.length < maxConcurrency ? services.length : maxConcurrency;

    Future<void> runWorker() async {
      while (true) {
        if (cursor >= services.length) {
          return;
        }

        final ServiceItem current = services[cursor];
        cursor += 1;

        final ProbeResult result = await probeService(
          current,
          cookieProvider: cookieProvider,
        );
        results.add(result);
        if (onSingleCompleted != null) {
          onSingleCompleted(result);
        }
      }
    }

    await Future.wait<void>(
      List<Future<void>>.generate(workerCount, (_) => runWorker()),
    );
    return results;
  }

  /// 执行单次 HTTP/HTTPS 请求探测
  Future<_HttpProbeOutcome> _probeHttp({
    required Uri uri,
    CookieHeaderProvider? cookieProvider,
  }) async {
    final HttpClient client = HttpClient();
    client.connectionTimeout = requestTimeout;
    final Stopwatch stopwatch = Stopwatch()..start();

    try {
      final HttpClientRequest request = await client
          .getUrl(uri)
          .timeout(requestTimeout);
      request.followRedirects = false;
      request.headers.set(HttpHeaders.userAgentHeader, 'PiCloudProbe/1.0');

      if (cookieProvider != null) {
        final String cookieHeader = await cookieProvider(uri);
        if (cookieHeader.isNotEmpty) {
          request.headers.set(HttpHeaders.cookieHeader, cookieHeader);
        }
      }

      final HttpClientResponse response = await request.close().timeout(
        requestTimeout,
      );
      stopwatch.stop();

      final int code = response.statusCode;
      final String? location = response.headers.value(
        HttpHeaders.locationHeader,
      );

      // 丢弃响应体以尽快归还连接，避免测速站或大页面拖慢探测
      await response.drain<void>().timeout(
        const Duration(seconds: 1),
        onTimeout: () {},
      );

      final ProbeHealthStatus status = classifyHttpStatus(
        statusCode: code,
        locationHeader: location,
      );

      final String detail;
      if (status == ProbeHealthStatus.authRequired) {
        detail = 'HTTP $code (Auth required)';
      } else {
        detail = 'HTTP $code';
      }

      return _HttpProbeOutcome(
        status: status,
        statusCode: code,
        latencyMs: stopwatch.elapsedMilliseconds,
        detailMessage: detail,
      );
    } on TimeoutException {
      stopwatch.stop();
      return _HttpProbeOutcome(
        status: ProbeHealthStatus.error,
        latencyMs: stopwatch.elapsedMilliseconds,
        detailMessage: 'Timeout (${requestTimeout.inSeconds}s)',
      );
    } on HandshakeException catch (error) {
      stopwatch.stop();
      AppLogger.warn(
        modulePath: 'data/network',
        className: 'ServiceProbeClient',
        methodName: '_probeHttp',
        message: 'TLS handshake failed during HTTP probe.',
        params: <String, Object?>{'host': uri.host, 'error': error.message},
      );
      return _HttpProbeOutcome(
        status: ProbeHealthStatus.error,
        latencyMs: stopwatch.elapsedMilliseconds,
        detailMessage: 'TLS handshake error',
      );
    } on SocketException catch (error) {
      stopwatch.stop();
      return _HttpProbeOutcome(
        status: ProbeHealthStatus.error,
        latencyMs: stopwatch.elapsedMilliseconds,
        detailMessage: error.message.isNotEmpty ? error.message : 'Network error',
      );
    } catch (error) {
      stopwatch.stop();
      return _HttpProbeOutcome(
        status: ProbeHealthStatus.error,
        latencyMs: stopwatch.elapsedMilliseconds,
        detailMessage: error.toString(),
      );
    } finally {
      client.close(force: true);
    }
  }

  /// 通过 TLS 套接字握手读取对端证书有效期
  Future<_CertProbeOutcome> _probeCertificate(Uri uri) async {
    final int port = uri.hasPort ? uri.port : 443;
    SecureSocket? socket;
    try {
      socket = await SecureSocket.connect(
        uri.host,
        port,
        timeout: requestTimeout,
      );
      final X509Certificate? cert = socket.peerCertificate;
      if (cert == null) {
        return const _CertProbeOutcome();
      }

      final DateTime now = DateTime.now();
      final DateTime expiresAt = cert.endValidity;
      final int daysRemaining = expiresAt.difference(now).inDays;
      final CertificateHealthStatus status =
          ProbeResult.evaluateCertificateStatus(
            expiresAt: expiresAt,
            now: now,
          );

      return _CertProbeOutcome(
        status: status,
        daysRemaining: daysRemaining,
        expiresAt: expiresAt,
      );
    } on HandshakeException {
      return const _CertProbeOutcome(
        status: CertificateHealthStatus.expiredOrInvalid,
        detailMessage: 'Invalid TLS certificate',
      );
    } catch (_) {
      return const _CertProbeOutcome();
    } finally {
      if (socket != null) {
        await socket.close();
      }
    }
  }
}

/// 内部 HTTP 探测结果载体
class _HttpProbeOutcome {
  /// 构造 HTTP 探测结果
  const _HttpProbeOutcome({
    required this.status,
    this.statusCode,
    this.latencyMs,
    this.detailMessage = '',
  });

  /// 连通性判定状态
  final ProbeHealthStatus status;

  /// 状态码
  final int? statusCode;

  /// 耗时（毫秒）
  final int? latencyMs;

  /// 简要状态信息
  final String detailMessage;
}

/// 内部 TLS 证书探测结果载体
class _CertProbeOutcome {
  /// 构造证书探测结果
  const _CertProbeOutcome({
    this.status = CertificateHealthStatus.none,
    this.daysRemaining,
    this.expiresAt,
    this.detailMessage = '',
  });

  /// 证书健康状态
  final CertificateHealthStatus status;

  /// 剩余天数
  final int? daysRemaining;

  /// 到期时间
  final DateTime? expiresAt;

  /// 异常说明
  final String detailMessage;
}
