import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/data/models/beszel_system.dart';
import 'package:pi_cloud_app/data/repositories/beszel_repository.dart';

void main() {
  test('应正确解析 Beszel PocketBase systems 响应中的服务器指标', () {
    const String sampleJson = '''
{
  "page": 1,
  "perPage": 50,
  "totalItems": 3,
  "items": [
    {
      "id": "sys_01",
      "name": "server-01",
      "host": "127.0.0.1",
      "status": "up",
      "updated": "2026-12-06T13:00:00.000Z",
      "info": {
        "cpu": 18.5,
        "mp": 52,
        "dp": 41.2,
        "b": 3.45,
        "u": 172800,
        "v": "0.21.1",
        "c": 2
      }
    },
    {
      "id": "sys_02",
      "name": "server-02",
      "host": "192.0.2.20",
      "status": "down",
      "updated": "2026-12-06T12:55:00.000Z",
      "info": {}
    }
  ]
}
''';

    final List<BeszelSystem> systems = BeszelRepository.parseSystemsListJson(
      sampleJson,
    );
    expect(systems.length, 2);

    final BeszelSystem first = systems[0];
    expect(first.name, 'server-01');
    expect(first.isUp, isTrue);
    expect(first.cpuPercent, 18.5);
    expect(first.memoryPercent, 52.0);
    expect(first.diskPercent, 41.2);
    expect(first.bandwidthMbps, 3.45);
    expect(first.formattedUptime, '2d 0h');
    expect(first.agentVersion, '0.21.1');

    final BeszelSystem second = systems[1];
    expect(second.isUp, isFalse);
    expect(second.cpuPercent, 0.0);
    expect(second.formattedUptime, '--');
  });

  test('应优先解析新版 Beszel 的 info.bb 字节速率并自适应格式化单位', () {
    const String sampleJson = '''
{
  "page": 1,
  "perPage": 50,
  "totalItems": 3,
  "items": [
    {
      "id": "sys_kb",
      "name": "low-traffic",
      "host": "10.0.0.1",
      "status": "up",
      "updated": "2026-12-08T06:00:00.000Z",
      "info": {
        "cpu": 5.0,
        "mp": 30.0,
        "dp": 20.0,
        "bb": 25600,
        "u": 3600
      }
    },
    {
      "id": "sys_mb",
      "name": "high-traffic",
      "host": "10.0.0.2",
      "status": "up",
      "updated": "2026-12-08T06:00:00.000Z",
      "info": {
        "cpu": 40.0,
        "mp": 50.0,
        "dp": 60.0,
        "b": 0,
        "bb": 3670016,
        "u": 7200
      }
    },
    {
      "id": "sys_idle",
      "name": "idle-server",
      "host": "10.0.0.3",
      "status": "up",
      "updated": "2026-12-08T06:00:00.000Z",
      "info": {
        "bb": 512
      }
    }
  ]
}
''';

    final List<BeszelSystem> systems = BeszelRepository.parseSystemsListJson(
      sampleJson,
    );
    expect(systems.length, 3);
    expect(systems[0].bandwidthBytesPerSec, closeTo(25600.0, 0.001));
    expect(systems[0].formattedBandwidth, '25.0 KB/s');
    expect(systems[1].bandwidthMbps, closeTo(3.5, 0.001));
    expect(systems[1].formattedBandwidth, '3.50 MB/s');
    expect(systems[2].formattedBandwidth, '512 B/s');
    expect(BeszelSystem.formatBandwidthBytes(0), '0 B/s');
    expect(
      BeszelSystem.formatBandwidthBytes(1.5 * 1024 * 1024 * 1024),
      '1.50 GB/s',
    );
  });

  test('缺失 items 字段时应抛出 FormatException', () {
    expect(
      () => BeszelRepository.parseSystemsListJson('{"page": 1}'),
      throwsA(isA<FormatException>()),
    );
  });
}
