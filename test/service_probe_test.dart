import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/data/network/service_probe_client.dart';
import 'package:pi_cloud_app/data/models/probe_result.dart';
import 'package:pi_cloud_app/data/models/service_item.dart';

void main() {
  test('HTTP 状态分类应准确区分在线、认证跳转与服务端异常', () {
    expect(
      ServiceProbeClient.classifyHttpStatus(statusCode: 200),
      ProbeHealthStatus.online,
    );
    expect(
      ServiceProbeClient.classifyHttpStatus(
        statusCode: 302,
        locationHeader:
            'https://auth.example.com/?rd=https%3A%2F%2Fmonitor.example.com%2F',
      ),
      ProbeHealthStatus.authRequired,
    );
    expect(
      ServiceProbeClient.classifyHttpStatus(statusCode: 401),
      ProbeHealthStatus.authRequired,
    );
    expect(
      ServiceProbeClient.classifyHttpStatus(statusCode: 502),
      ProbeHealthStatus.error,
    );
  });

  test('TLS 证书健康度应严格遵守 14 天续期预警阈值', () {
    final DateTime now = DateTime.utc(2026, 12, 6, 12, 0, 0);

    expect(
      ProbeResult.evaluateCertificateStatus(
        expiresAt: now.add(const Duration(days: 14)),
        now: now,
      ),
      CertificateHealthStatus.valid,
    );
    expect(
      ProbeResult.evaluateCertificateStatus(
        expiresAt: now.add(const Duration(days: 13)),
        now: now,
      ),
      CertificateHealthStatus.expiringSoon,
    );
    expect(
      ProbeResult.evaluateCertificateStatus(
        expiresAt: now.subtract(const Duration(hours: 2)),
        now: now,
      ),
      CertificateHealthStatus.expiredOrInvalid,
    );
  });

  test('ServiceProbeClient 对本地 HTTP 服务应正确返回状态码、延迟与认证判定', () async {
    final HttpServer server = await HttpServer.bind(
      InternetAddress.loopbackIPv4,
      0,
    );
    server.listen((HttpRequest req) async {
      if (req.uri.path == '/ok') {
        req.response.statusCode = 200;
        req.response.write('ready');
      } else if (req.uri.path == '/protected') {
        req.response.statusCode = 302;
        req.response.headers.set('location', 'https://auth.example.com/');
      } else {
        req.response.statusCode = 500;
      }
      await req.response.close();
    });

    try {
      final ServiceProbeClient client = ServiceProbeClient(
        requestTimeout: const Duration(seconds: 3),
      );
      final ServiceItem okItem = ServiceItem(
        id: 'ok',
        categoryId: 'c1',
        name: 'OK',
        url: 'http://127.0.0.1:${server.port}/ok',
        order: 0,
      );
      final ServiceItem authItem = ServiceItem(
        id: 'auth',
        categoryId: 'c1',
        name: 'Protected',
        url: 'http://127.0.0.1:${server.port}/protected',
        order: 1,
      );

      final List<ProbeResult> results = await client.probeMany(
        <ServiceItem>[okItem, authItem],
      );
      final Map<String, ProbeResult> byId = <String, ProbeResult>{
        for (final ProbeResult item in results) item.serviceId: item,
      };

      expect(byId['ok']?.healthStatus, ProbeHealthStatus.online);
      expect(byId['ok']?.httpStatusCode, 200);
      expect(byId['ok']?.latencyMs, isNotNull);

      expect(byId['auth']?.healthStatus, ProbeHealthStatus.authRequired);
      expect(byId['auth']?.httpStatusCode, 302);
    } finally {
      await server.close(force: true);
    }
  });
}
