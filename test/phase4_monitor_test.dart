import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/data/models/beszel_system.dart';
import 'package:pi_cloud_app/data/repositories/beszel_repository.dart';
import 'package:pi_cloud_app/features/monitor/monitor_controller.dart';
import 'package:pi_cloud_app/data/models/ssh_host.dart';

void main() {
  group('BeszelRepository 历史指标与容器解析', () {
    test('按时间升序解析 system_stats 采样点与容器数组', () {
      const String payload = '''
{
  "items": [
    {
      "created": "2026-12-07 12:10:00.000Z",
      "stats": {
        "cpu": 32.5,
        "mp": 61.2,
        "dp": 44.0,
        "ns": 1.2,
        "nr": 2.3,
        "dc": [
          {"n": "authelia", "c": 0.8, "m": 45.5, "b": 0.12}
        ]
      }
    },
    {
      "created": "2026-12-07 12:00:00.000Z",
      "stats": {
        "cpu": 18.0,
        "mp": 58.0,
        "dp": 43.8,
        "b": 1.5
      }
    }
  ]
}
''';
      final List<BeszelStatPoint> points =
          BeszelRepository.parseSystemStatsJson(payload);
      expect(points.length, 2);
      expect(points.first.cpuPercent, 18.0);
      expect(points.first.bandwidthMbps, 1.5);
      expect(points.last.cpuPercent, 32.5);
      expect(points.last.bandwidthMbps, closeTo(3.5, 0.001));
      expect(points.last.containers.length, 1);
      expect(points.last.containers.first.name, 'authelia');
      expect(points.last.containers.first.memoryMb, 45.5);
    });

    test('兼容解析新版 Beszel system_stats 与容器中的字节数组网速 [sent, recv]', () {
      const String payload = '''
{
  "items": [
    {
      "created": "2026-12-08 06:05:00.000Z",
      "stats": {
        "cpu": 12.0,
        "mp": 45.0,
        "dp": 33.0,
        "b": [10240, 30720],
        "dc": [
          {"n": "nginx", "c": 1.2, "m": 64.0, "b": [1024, 4096]}
        ]
      }
    }
  ]
}
''';

      final List<BeszelStatPoint> points =
          BeszelRepository.parseSystemStatsJson(payload);
      expect(points.length, 1);
      expect(points.first.bandwidthBytesPerSec, closeTo(40960.0, 0.001));
      expect(points.first.hasDirectionalBandwidth, isTrue);
      expect(points.first.sentBytesPerSec, closeTo(10240.0, 0.001));
      expect(points.first.recvBytesPerSec, closeTo(30720.0, 0.001));
      expect(points.first.containers.length, 1);
      expect(points.first.containers.first.formattedBandwidth, '5.0 KB/s');
      expect(points.first.containers.first.hasDirectionalBandwidth, isTrue);
      expect(
        points.first.containers.first.formattedNetworkSummary,
        '↑ 1.0 KB/s  ↓ 4.0 KB/s',
      );
    });

    test('按时间窗口积分估算流量并对断联间隔执行步长封顶', () {
      final List<BeszelStatPoint> directionalPoints = <BeszelStatPoint>[
        BeszelStatPoint(
          timestamp: DateTime.utc(2026, 12, 8, 6, 0, 0),
          cpuPercent: 10,
          memoryPercent: 20,
          diskPercent: 30,
          bandwidthMbps: 0,
          sentBytesPerSec: 1000,
          recvBytesPerSec: 3000,
          hasDirectionalBandwidth: true,
        ),
        BeszelStatPoint(
          timestamp: DateTime.utc(2026, 12, 8, 6, 1, 0),
          cpuPercent: 10,
          memoryPercent: 20,
          diskPercent: 30,
          bandwidthMbps: 0,
          sentBytesPerSec: 2000,
          recvBytesPerSec: 4000,
          hasDirectionalBandwidth: true,
        ),
        // 模拟 10 分钟断联间隔，1h 窗口标准步长 60s，封顶应为 90s
        BeszelStatPoint(
          timestamp: DateTime.utc(2026, 12, 8, 6, 11, 0),
          cpuPercent: 10,
          memoryPercent: 20,
          diskPercent: 30,
          bandwidthMbps: 0,
          sentBytesPerSec: 1000,
          recvBytesPerSec: 2000,
          hasDirectionalBandwidth: true,
        ),
      ];

      final BeszelTrafficSummary summary = BeszelTrafficSummary.fromPoints(
        directionalPoints,
        BeszelTimeRange.hour1,
      );
      expect(summary.hasDirectionalData, isTrue);
      expect(summary.sampleCount, 3);
      // upload = 1000*60 + 2000*60 + 1000*90 = 270000
      expect(summary.uploadBytes, closeTo(270000.0, 0.001));
      // download = 3000*60 + 4000*60 + 2000*90 = 600000
      expect(summary.downloadBytes, closeTo(600000.0, 0.001));
      expect(summary.totalBytes, closeTo(870000.0, 0.001));

      // 无方向旧版标量数据仅统计总流量
      final List<BeszelStatPoint> legacyPoints = <BeszelStatPoint>[
        BeszelStatPoint(
          timestamp: DateTime.utc(2026, 12, 8, 6, 0, 0),
          cpuPercent: 10,
          memoryPercent: 20,
          diskPercent: 30,
          bandwidthMbps: 2.0,
        ),
      ];
      final BeszelTrafficSummary legacySummary = BeszelTrafficSummary.fromPoints(
        legacyPoints,
        BeszelTimeRange.hour1,
      );
      expect(legacySummary.hasDirectionalData, isFalse);
      expect(
        legacySummary.totalBytes,
        closeTo(2.0 * BeszelSystem.bytesPerMb * 60.0, 0.001),
      );
      expect(legacySummary.formattedTotal, '120.00 MB');
    });

    test('支持 30 天时间窗配置与字节总量自适应格式化', () {
      expect(BeszelTimeRange.day30.statsType, '480m');
      expect(BeszelTimeRange.day30.duration, const Duration(days: 30));
      expect(BeszelTimeRange.day30.bucketIntervalSeconds, 28800);

      expect(BeszelSystem.formatBytes(0), '0 B');
      expect(BeszelSystem.formatBytes(512), '512 B');
      expect(BeszelSystem.formatBytes(1536), '1.5 KB');
      expect(BeszelSystem.formatBytes(2.5 * 1024 * 1024), '2.50 MB');
      expect(BeszelSystem.formatBytes(1.25 * 1024 * 1024 * 1024), '1.25 GB');
      expect(
        BeszelSystem.formatBytes(2.0 * 1024 * 1024 * 1024 * 1024),
        '2.00 TB',
      );
    });
  });

  group('MonitorNodeMatcher 服务器自动与手工匹配', () {
    final List<SshHost> hosts = <SshHost>[
      const SshHost(
        id: 'ssh_prod',
        name: '生产主机',
        badge: 'PROD',
        colorValue: 0xFF0F766E,
        host: '192.0.2.10',
        username: 'ubuntu',
        note: 'web-cluster-01',
      ),
      const SshHost(
        id: 'ssh_app',
        name: '应用主机',
        badge: 'APP',
        colorValue: 0xFF2563EB,
        host: '198.51.100.20',
        username: 'root',
      ),
    ];

    test('支持按 IP、名称包含、徽章词元自动匹配以及手工绑定优先覆盖', () {
      final BeszelSystem noteMatchedSys = BeszelSystem(
        id: 'sys_1',
        name: 'web-cluster-01',
        host: '127.0.0.1',
        status: 'up',
        cpuPercent: 10,
        memoryPercent: 20,
        diskPercent: 30,
        bandwidthMbps: 1,
        uptimeSeconds: 3600,
        updatedAt: DateTime(2026, 12, 7),
      );
      expect(
        MonitorNodeMatcher.matchSshHost(system: noteMatchedSys, hosts: hosts)?.id,
        'ssh_prod',
      );

      final BeszelSystem ipMatchedSys = BeszelSystem(
        id: 'sys_2',
        name: 'custom-server',
        host: '198.51.100.20',
        status: 'up',
        cpuPercent: 10,
        memoryPercent: 20,
        diskPercent: 30,
        bandwidthMbps: 1,
        uptimeSeconds: 3600,
        updatedAt: DateTime(2026, 12, 7),
      );
      expect(
        MonitorNodeMatcher.matchSshHost(system: ipMatchedSys, hosts: hosts)?.id,
        'ssh_app',
      );

      final BeszelSystem badgeMatchedSys = BeszelSystem(
        id: 'sys_3',
        name: 'app-worker-02',
        host: '10.0.0.5',
        status: 'up',
        cpuPercent: 10,
        memoryPercent: 20,
        diskPercent: 30,
        bandwidthMbps: 1,
        uptimeSeconds: 3600,
        updatedAt: DateTime(2026, 12, 7),
      );
      expect(
        MonitorNodeMatcher.matchSshHost(
          system: badgeMatchedSys,
          hosts: hosts,
        )?.id,
        'ssh_app',
      );

      // 手工绑定优先于自动匹配
      expect(
        MonitorNodeMatcher.matchSshHost(
          system: noteMatchedSys,
          hosts: hosts,
          manualBindings: const <String, String>{'sys_1': 'ssh_app'},
        )?.id,
        'ssh_app',
      );
    });
  });
}
