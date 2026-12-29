import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/data/models/app_settings.dart';
import 'package:pi_cloud_app/data/models/beszel_system.dart';
import 'package:pi_cloud_app/data/network/beszel_realtime_client.dart';
import 'package:pi_cloud_app/data/repositories/beszel_repository.dart';

void main() {
  group('BeszelSseParser 与实时主题编解码', () {
    test('应正确处理跨分块、CRLF、心跳注释与多行 data 事件', () {
      final List<BeszelSseEvent> events = <BeszelSseEvent>[];
      int activityCount = 0;
      final BeszelSseParser parser = BeszelSseParser(
        onEvent: events.add,
        onActivity: () {
          activityCount += 1;
        },
      );

      // 模拟跨分块到达的注释心跳、PB_CONNECT 与多行 data 载荷
      parser.addChunk(': keepalive\r\nid: 1\r\nevent: PB_CON');
      parser.addChunk('NECT\r\ndata: {"clientId":"cid_123"}\r\n\r\n');
      parser.addChunk('event: systems/*\ndata: {"action":"update",\n');
      parser.addChunk('data: "record":{"id":"sys_1"}}\n\n');

      expect(activityCount, greaterThanOrEqualTo(6));
      expect(events.length, 2);
      expect(events[0].id, '1');
      expect(events[0].event, 'PB_CONNECT');
      expect(events[0].data, '{"clientId":"cid_123"}');
      expect(events[1].event, 'systems/*');
      expect(events[1].data, '{"action":"update",\n"record":{"id":"sys_1"}}');
    });

    test('构造与解析 rt_metrics 订阅主题应与官方前端格式一致', () {
      final String topic = BeszelRealtimeClient.buildRealtimeMetricsTopic(
        'sys_abc_01',
      );
      expect(
        topic,
        'rt_metrics?options=%7B%22query%22%3A%7B%22system%22%3A%22sys_abc_01%22%7D%7D',
      );
      expect(
        BeszelRealtimeClient.extractRealtimeMetricsSystemId(topic),
        'sys_abc_01',
      );
      expect(
        BeszelRealtimeClient.extractRealtimeMetricsSystemId(
          'rt_metrics?options={"query":{"system":"sys_raw"}}',
        ),
        'sys_raw',
      );
      expect(
        BeszelRealtimeClient.extractRealtimeMetricsSystemId('systems/*'),
        isNull,
      );
    });
  });

  group('BeszelRealtimeFrame 载荷映射、滑窗裁剪与流量积分', () {
    test('应解析 CombinedData 实时帧并合并到服务器快照且保留既有核心数', () {
      final DateTime baseTime = DateTime.utc(2026, 12, 11, 8, 0, 0);
      final BeszelSystem existing = BeszelSystem(
        id: 'sys_1',
        name: 'app-server-01',
        host: '10.0.0.10',
        status: 'up',
        cpuPercent: 5.0,
        memoryPercent: 30.0,
        diskPercent: 40.0,
        bandwidthMbps: 0.1,
        uptimeSeconds: 3600,
        updatedAt: baseTime,
        agentVersion: '0.21.1',
        cores: 4,
      );

      final Map<String, dynamic> payload = <String, dynamic>{
        'stats': <String, dynamic>{
          'cpu': 24.5,
          'mp': 55.2,
          'dp': 41.8,
          'b': <int>[204800, 1048576],
        },
        'info': <String, dynamic>{
          'u': 3601,
          'cpu': 24.5,
          'mp': 55.2,
          'dp': 41.8,
          'bb': 1253376,
          'v': '0.21.1',
          'c': 0,
        },
        'container': <Map<String, dynamic>>[
          <String, dynamic>{
            'n': 'nginx',
            'c': 1.8,
            'm': 48.5,
            'b': <int>[2048, 8192],
          },
          <String, dynamic>{
            'n': 'legacy-worker',
            'c': 0.4,
            'm': 32.0,
            'ns': 0.5,
            'nr': 1.5,
          },
        ],
      };

      final DateTime sampleTime = baseTime.add(const Duration(seconds: 1));
      final BeszelRealtimeFrame frame = BeszelRealtimeFrame.fromJson(
        payload,
        receivedAt: sampleTime,
      );

      expect(frame.point.cpuPercent, 24.5);
      expect(frame.point.memoryPercent, 55.2);
      expect(frame.point.diskPercent, 41.8);
      expect(frame.point.hasDirectionalBandwidth, isTrue);
      expect(frame.point.sentBytesPerSec, 204800.0);
      expect(frame.point.recvBytesPerSec, 1048576.0);
      expect(frame.point.containers.length, 2);
      expect(frame.point.containers[0].name, 'nginx');
      expect(
        frame.point.containers[0].formattedNetworkSummary,
        '↑ 2.0 KB/s  ↓ 8.0 KB/s',
      );
      expect(frame.point.containers[1].hasDirectionalBandwidth, isTrue);
      expect(frame.point.containers[1].bandwidthMbps, closeTo(2.0, 0.001));

      final BeszelSystem merged = frame.applyToSystem(existing);
      expect(merged.name, 'app-server-01');
      expect(merged.cores, 4);
      expect(merged.uptimeSeconds, 3601);
      expect(merged.hasDirectionalBandwidth, isTrue);
      expect(
        merged.formattedDirectionalBandwidth,
        '↓ 1.00 MB/s  ↑ 200.0 KB/s',
      );
      expect(merged.updatedAt, sampleTime.toLocal());
    });

    test('滑窗追加应裁剪超过 60 个点与超过 65 秒的过期点位', () {
      final DateTime start = DateTime.utc(2026, 12, 11, 8, 0, 0);
      List<BeszelStatPoint> window = <BeszelStatPoint>[
        BeszelStatPoint(
          timestamp: start.subtract(const Duration(seconds: 120)),
          cpuPercent: 1,
          memoryPercent: 1,
          diskPercent: 1,
          bandwidthMbps: 0,
        ),
      ];

      // 连续写入 65 个每秒采样点，验证旧点被剔除且长度上限保持为 60
      for (int i = 0; i < 65; i += 1) {
        window = BeszelRealtimeFrame.appendSlidingPoint(
          window,
          BeszelStatPoint(
            timestamp: start.add(Duration(seconds: i)),
            cpuPercent: i.toDouble(),
            memoryPercent: 20,
            diskPercent: 30,
            bandwidthMbps: 0,
          ),
        );
      }

      expect(window.length, 60);
      expect(window.first.cpuPercent, 5.0);
      expect(window.last.cpuPercent, 64.0);
    });

    test('1 分钟实时视图流量估算应按 1 秒步长与 1.5 秒封顶积分', () {
      final DateTime t0 = DateTime.utc(2026, 12, 11, 8, 0, 0);
      final List<BeszelStatPoint> points = <BeszelStatPoint>[
        BeszelStatPoint(
          timestamp: t0,
          cpuPercent: 10,
          memoryPercent: 20,
          diskPercent: 30,
          bandwidthMbps: 0,
          sentBytesPerSec: 1000,
          recvBytesPerSec: 2000,
          hasDirectionalBandwidth: true,
        ),
        BeszelStatPoint(
          timestamp: t0.add(const Duration(seconds: 1)),
          cpuPercent: 10,
          memoryPercent: 20,
          diskPercent: 30,
          bandwidthMbps: 0,
          sentBytesPerSec: 2000,
          recvBytesPerSec: 4000,
          hasDirectionalBandwidth: true,
        ),
        // 模拟 5 秒断流空隙，1m 视图标准步长 1s，封顶步长为 1.5s
        BeszelStatPoint(
          timestamp: t0.add(const Duration(seconds: 6)),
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
        points,
        BeszelTimeRange.minute1,
      );
      expect(BeszelTimeRange.minute1.isRealtime, isTrue);
      expect(BeszelTimeRange.minute1.bucketIntervalSeconds, 1);
      expect(BeszelTimeRange.minute1.maxPoints, 60);
      expect(summary.uploadBytes, closeTo(4500.0, 0.001));
      expect(summary.downloadBytes, closeTo(9000.0, 0.001));
      expect(summary.totalBytes, closeTo(13500.0, 0.001));
    });
  });

  group('Agent 版本兼容性、集合事件解析与 AppSettings 实时档位升级', () {
    test('应准确识别支持 rt_metrics 的 Beszel Agent 版本（>= 0.13.0）', () {
      expect(BeszelSystem.isRealtimeCapableAgentVersion('0.21.1'), isTrue);
      expect(BeszelSystem.isRealtimeCapableAgentVersion('0.13.0'), isTrue);
      expect(BeszelSystem.isRealtimeCapableAgentVersion('v1.0.0-rc1'), isTrue);
      expect(BeszelSystem.isRealtimeCapableAgentVersion('0.12.9'), isFalse);
      expect(BeszelSystem.isRealtimeCapableAgentVersion(''), isFalse);
      expect(BeszelSystem.isRealtimeCapableAgentVersion('invalid'), isFalse);
    });

    test('应正确解析 systems/* SSE 集合更新事件', () {
      const String eventJson = '''
{
  "action": "update",
  "record": {
    "id": "sys_01",
    "name": "edge-01",
    "host": "10.0.0.2",
    "status": "up",
    "updated": "2026-12-11T08:00:00.000Z",
    "info": {
      "cpu": 12.0,
      "mp": 40.0,
      "dp": 50.0,
      "bb": 4096,
      "u": 7200,
      "v": "0.21.1"
    }
  }
}
''';
      final BeszelSystemRealtimeEvent? parsed =
          BeszelRepository.parseSystemRecordEventJson(eventJson);
      expect(parsed, isNotNull);
      expect(parsed!.action, 'update');
      expect(parsed.system.id, 'sys_01');
      expect(parsed.system.supportsRealtimeMetrics, isTrue);
    });

    test('AppSettings 应默认启用 1 秒实时流，正确解析显式关闭 0、轮询档位与非法值回退', () {
      const AppSettings defaults = AppSettings();
      expect(
        defaults.monitorAutoRefreshSeconds,
        AppSettings.monitorRealtimeSeconds,
      );

      // 未包含该字段的 JSON 默认采用 1 秒实时流
      final AppSettings missingField = AppSettings.fromJson(
        const <String, dynamic>{},
      );
      expect(
        missingField.monitorAutoRefreshSeconds,
        AppSettings.monitorRealtimeSeconds,
      );

      // 显式关闭（0）与常规轮询（30）在反序列化时应原样保留
      final AppSettings explicitOffFromJson = AppSettings.fromJson(
        const <String, dynamic>{'monitorAutoRefreshSeconds': 0},
      );
      expect(explicitOffFromJson.monitorAutoRefreshSeconds, 0);

      final AppSettings preservedPolling = AppSettings.fromJson(
        const <String, dynamic>{'monitorAutoRefreshSeconds': 30},
      );
      expect(preservedPolling.monitorAutoRefreshSeconds, 30);

      // 非法刷新间隔回退为默认 1 秒实时流
      final AppSettings invalidInterval = AppSettings.fromJson(
        const <String, dynamic>{'monitorAutoRefreshSeconds': 999},
      );
      expect(
        invalidInterval.monitorAutoRefreshSeconds,
        AppSettings.monitorRealtimeSeconds,
      );

      // 序列化后往返解析应保持 0 不变
      final AppSettings explicitOff = defaults.copyWith(
        monitorAutoRefreshSeconds: 0,
      );
      final AppSettings roundTripOff = AppSettings.fromJson(
        explicitOff.toJson(),
      );
      expect(roundTripOff.monitorAutoRefreshSeconds, 0);
    });

    test('BeszelContainerMetric 应正确进位内存单位并按四档维度稳定排序', () {
      const List<BeszelContainerMetric> raw = <BeszelContainerMetric>[
        BeszelContainerMetric(
          name: 'zeta-web',
          cpuPercent: 0.0,
          memoryMb: 1536.0,
          bandwidthMbps: 0.0,
        ),
        BeszelContainerMetric(
          name: 'alpha-proxy',
          cpuPercent: 12.5,
          memoryMb: 64.0,
          bandwidthMbps: 0.0,
          sentBytesPerSec: 1024,
          recvBytesPerSec: 4096,
          hasDirectionalBandwidth: true,
        ),
        BeszelContainerMetric(
          name: 'beta-db',
          cpuPercent: 0.0,
          memoryMb: 512.0,
          bandwidthMbps: 0.0,
        ),
      ];

      expect(raw[0].formattedMemory, '1.50 GB');
      expect(raw[1].formattedMemory, '64.0 MB');
      expect(raw[0].hasActiveTraffic, isFalse);
      expect(raw[1].hasActiveTraffic, isTrue);

      // 按名称升序
      final List<BeszelContainerMetric> byName = BeszelContainerMetric.sorted(
        raw,
        BeszelContainerSortBy.name,
      );
      expect(
        byName.map((BeszelContainerMetric e) => e.name).toList(),
        <String>['alpha-proxy', 'beta-db', 'zeta-web'],
      );

      // 按网络吞吐降序（均为 0 B/s 的两项按名称升序兜底）
      final List<BeszelContainerMetric> byNet = BeszelContainerMetric.sorted(
        raw,
        BeszelContainerSortBy.network,
      );
      expect(
        byNet.map((BeszelContainerMetric e) => e.name).toList(),
        <String>['alpha-proxy', 'beta-db', 'zeta-web'],
      );

      // 按内存降序
      final List<BeszelContainerMetric> byMemory = BeszelContainerMetric.sorted(
        raw,
        BeszelContainerSortBy.memory,
      );
      expect(
        byMemory.map((BeszelContainerMetric e) => e.name).toList(),
        <String>['zeta-web', 'beta-db', 'alpha-proxy'],
      );

      // 按 CPU 降序（均为 0.0% 的两项按名称升序兜底）
      final List<BeszelContainerMetric> byCpu = BeszelContainerMetric.sorted(
        raw,
        BeszelContainerSortBy.cpu,
      );
      expect(
        byCpu.map((BeszelContainerMetric e) => e.name).toList(),
        <String>['alpha-proxy', 'beta-db', 'zeta-web'],
      );
    });
  });
}
