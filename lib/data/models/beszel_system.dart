import 'dart:math' as math;

import '../../core/l10n/app_l10n.dart';
import '../../l10n/generated/app_localizations.dart';

/// Beszel 监控时间窗口枚举
enum BeszelTimeRange {
  /// 最近 1 分钟（1 秒级实时流）
  minute1,

  /// 最近 1 小时（1 分钟粒度）
  hour1,

  /// 最近 12 小时（10 分钟粒度）
  hour12,

  /// 最近 24 小时（20 分钟粒度）
  hour24,

  /// 最近 7 天（120 分钟粒度）
  day7,

  /// 最近 30 天（480 分钟粒度）
  day30,
}

/// Beszel 时间窗口参数扩展
extension BeszelTimeRangeSpec on BeszelTimeRange {
  /// 是否为 1 秒级实时流视图
  bool get isRealtime {
    return this == BeszelTimeRange.minute1;
  }

  /// 获取指定语言下的展示标签
  String localizedLabel(AppLocalizations l10n) {
    if (this == BeszelTimeRange.minute1) {
      return l10n.monitorRange1m;
    }

    if (this == BeszelTimeRange.hour1) {
      return l10n.monitorRange1h;
    }

    if (this == BeszelTimeRange.hour12) {
      return l10n.monitorRange12h;
    }

    if (this == BeszelTimeRange.hour24) {
      return l10n.monitorRange24h;
    }

    if (this == BeszelTimeRange.day7) {
      return l10n.monitorRange7d;
    }

    return l10n.monitorRange30d;
  }

  /// 当前应用语言下的展示标签
  String get label => localizedLabel(AppL10n.current);

  /// Beszel PocketBase `system_stats.type` 字段值
  String get statsType {
    if (this == BeszelTimeRange.minute1 || this == BeszelTimeRange.hour1) {
      return '1m';
    }

    if (this == BeszelTimeRange.hour12) {
      return '10m';
    }

    if (this == BeszelTimeRange.hour24) {
      return '20m';
    }

    if (this == BeszelTimeRange.day7) {
      return '120m';
    }

    return '480m';
  }

  /// 对应时间跨度
  Duration get duration {
    if (this == BeszelTimeRange.minute1) {
      return const Duration(minutes: 1);
    }

    if (this == BeszelTimeRange.hour1) {
      return const Duration(hours: 1);
    }

    if (this == BeszelTimeRange.hour12) {
      return const Duration(hours: 12);
    }

    if (this == BeszelTimeRange.hour24) {
      return const Duration(hours: 24);
    }

    if (this == BeszelTimeRange.day7) {
      return const Duration(days: 7);
    }

    return const Duration(days: 30);
  }

  /// 单个聚合桶的标准采样间隔秒数
  int get bucketIntervalSeconds {
    if (this == BeszelTimeRange.minute1) {
      return 1;
    }

    if (this == BeszelTimeRange.hour1) {
      return 60;
    }

    if (this == BeszelTimeRange.hour12) {
      return 600;
    }

    if (this == BeszelTimeRange.hour24) {
      return 1200;
    }

    if (this == BeszelTimeRange.day7) {
      return 7200;
    }

    return 28800;
  }

  /// 单次查询或实时滑窗保留的最大点数
  int get maxPoints {
    if (this == BeszelTimeRange.minute1) {
      return 60;
    }

    if (this == BeszelTimeRange.hour1) {
      return 65;
    }

    if (this == BeszelTimeRange.hour12) {
      return 75;
    }

    if (this == BeszelTimeRange.hour24) {
      return 75;
    }

    if (this == BeszelTimeRange.day7) {
      return 90;
    }

    return 95;
  }
}

/// 历史时间窗口内的网络流量估算汇总
///
/// 按历史采样点速率与覆盖时长积分累加，用于展示指定时间窗口内的上传、下载与总流量估算值。
class BeszelTrafficSummary {
  /// 构造窗口流量估算汇总
  const BeszelTrafficSummary({
    required this.uploadBytes,
    required this.downloadBytes,
    required this.totalBytes,
    required this.hasDirectionalData,
    required this.sampleCount,
  });

  /// 基于按时间升序排列的历史采样点估算指定时间窗口内的累计流量
  ///
  /// 单点覆盖时长以当前时间窗桶步长的 `1.5` 倍为上限，避免服务器离线空窗导致估算值虚高。
  factory BeszelTrafficSummary.fromPoints(
    List<BeszelStatPoint> points,
    BeszelTimeRange range,
  ) {
    if (points.isEmpty) {
      return const BeszelTrafficSummary(
        uploadBytes: 0.0,
        downloadBytes: 0.0,
        totalBytes: 0.0,
        hasDirectionalData: false,
        sampleCount: 0,
      );
    }

    // 检查是否存在包含上下行方向的采样点
    bool hasDirectional = false;
    for (final BeszelStatPoint point in points) {
      if (point.hasDirectionalBandwidth) {
        hasDirectional = true;
        break;
      }
    }

    final double defaultStepSeconds = range.bucketIntervalSeconds.toDouble();
    final double maxStepSeconds = defaultStepSeconds * 1.5;

    // 逐点按有效覆盖时长积分累加流量字节数
    double uploadBytes = 0.0;
    double downloadBytes = 0.0;
    double totalBytes = 0.0;
    for (int i = 0; i < points.length; i += 1) {
      final double stepSeconds = _resolveStepSeconds(
        points: points,
        index: i,
        defaultStepSeconds: defaultStepSeconds,
        maxStepSeconds: maxStepSeconds,
      );
      final BeszelStatPoint point = points[i];
      if (point.hasDirectionalBandwidth) {
        uploadBytes += point.sentBytesPerSec * stepSeconds;
        downloadBytes += point.recvBytesPerSec * stepSeconds;
        totalBytes +=
            (point.sentBytesPerSec + point.recvBytesPerSec) * stepSeconds;
      } else {
        totalBytes += point.bandwidthBytesPerSec * stepSeconds;
      }
    }

    return BeszelTrafficSummary(
      uploadBytes: uploadBytes,
      downloadBytes: downloadBytes,
      totalBytes: totalBytes,
      hasDirectionalData: hasDirectional,
      sampleCount: points.length,
    );
  }

  /// 计算单个采样点代表的有效覆盖时长（秒）
  static double _resolveStepSeconds({
    required List<BeszelStatPoint> points,
    required int index,
    required double defaultStepSeconds,
    required double maxStepSeconds,
  }) {
    if (points.length < 2) {
      return defaultStepSeconds;
    }

    final Duration rawDiff = index == 0
        ? points[1].timestamp.difference(points[0].timestamp)
        : points[index].timestamp.difference(points[index - 1].timestamp);
    final double diffSeconds = rawDiff.inMilliseconds / 1000.0;
    if (diffSeconds <= 0.0) {
      return defaultStepSeconds;
    }

    return math.min(diffSeconds, maxStepSeconds);
  }

  /// 估算的窗口上传总字节数
  final double uploadBytes;

  /// 估算的窗口下载总字节数
  final double downloadBytes;

  /// 估算的窗口总流量字节数
  final double totalBytes;

  /// 是否包含有效的上下行方向拆分数据
  final bool hasDirectionalData;

  /// 参与汇总的采样点数
  final int sampleCount;

  /// 格式化后的窗口上传流量
  String get formattedUpload => BeszelSystem.formatBytes(uploadBytes);

  /// 格式化后的窗口下载流量
  String get formattedDownload => BeszelSystem.formatBytes(downloadBytes);

  /// 格式化后的窗口总流量
  String get formattedTotal => BeszelSystem.formatBytes(totalBytes);
}

/// 容器资源占用列表排序方式枚举
enum BeszelContainerSortBy {
  /// 按容器名称字母升序
  name,

  /// 按当前网络总吞吐降序
  network,

  /// 按内存占用降序
  memory,

  /// 按 CPU 使用率降序
  cpu,
}

/// Beszel 上报的单容器资源指标
class BeszelContainerMetric {
  /// 构造容器监控指标
  const BeszelContainerMetric({
    required this.name,
    required this.cpuPercent,
    required this.memoryMb,
    required this.bandwidthMbps,
    this.sentBytesPerSec = 0.0,
    this.recvBytesPerSec = 0.0,
    this.hasDirectionalBandwidth = false,
  });

  /// 从 `stats.dc` 单条容器对象解析（兼容新版 `b` 字节数组/`bb` 字节数与旧版 MB/s 标量）
  factory BeszelContainerMetric.fromJson(Map<String, dynamic> json) {
    final Object? rawB = json['b'];
    double sentBytes = 0.0;
    double recvBytes = 0.0;
    bool hasDirectional = false;
    final double bandwidthMbps;

    if (rawB is List<dynamic> && rawB.length >= 2) {
      sentBytes = math.max(0.0, BeszelSystem.readDouble(rawB[0]));
      recvBytes = math.max(0.0, BeszelSystem.readDouble(rawB[1]));
      hasDirectional = true;
      bandwidthMbps = (sentBytes + recvBytes) / BeszelSystem.bytesPerMb;
    } else if (json['ns'] != null || json['nr'] != null) {
      final double sentMbps = math.max(0.0, BeszelSystem.readDouble(json['ns']));
      final double recvMbps = math.max(0.0, BeszelSystem.readDouble(json['nr']));
      sentBytes = sentMbps * BeszelSystem.bytesPerMb;
      recvBytes = recvMbps * BeszelSystem.bytesPerMb;
      hasDirectional = true;
      bandwidthMbps = sentMbps + recvMbps;
    } else {
      bandwidthMbps = BeszelSystem.parseBandwidthMbps(
        bandwidthValue: rawB,
        bandwidthBytesValue: json['bb'],
        fallbackMbpsValue: json['net'],
      );
    }

    return BeszelContainerMetric(
      name: (json['n'] as String?) ?? (json['name'] as String?) ?? 'unknown',
      cpuPercent: BeszelSystem.readDouble(json['c'] ?? json['cpu']),
      memoryMb: BeszelSystem.readDouble(json['m'] ?? json['mem']),
      bandwidthMbps: bandwidthMbps,
      sentBytesPerSec: sentBytes,
      recvBytesPerSec: recvBytes,
      hasDirectionalBandwidth: hasDirectional,
    );
  }

  /// 容器名称
  final String name;

  /// CPU 使用率百分比
  final double cpuPercent;

  /// 内存占用（MB）
  final double memoryMb;

  /// 网络吞吐（MB/s）
  final double bandwidthMbps;

  /// 容器上传速率（Bytes/s，仅在数据源支持方向拆分时有效）
  final double sentBytesPerSec;

  /// 容器下载速率（Bytes/s，仅在数据源支持方向拆分时有效）
  final double recvBytesPerSec;

  /// 是否包含有效的上下行方向拆分速率
  final bool hasDirectionalBandwidth;

  /// 网络吞吐（Bytes/s）
  double get bandwidthBytesPerSec => bandwidthMbps * BeszelSystem.bytesPerMb;

  /// 用于排序与活跃度判定的实时总网络吞吐（Bytes/s）
  double get effectiveBandwidthBytesPerSec {
    if (hasDirectionalBandwidth) {
      return sentBytesPerSec + recvBytesPerSec;
    }

    return bandwidthBytesPerSec;
  }

  /// 当前容器是否存在非零网络流量
  bool get hasActiveTraffic {
    if (hasDirectionalBandwidth) {
      return sentBytesPerSec > 0.0 || recvBytesPerSec > 0.0;
    }

    return bandwidthBytesPerSec > 0.0;
  }

  /// 按容量大小自适应格式化后的内存占用文本（`MB` / `GB`）
  String get formattedMemory {
    if (memoryMb >= 1024.0) {
      return '${(memoryMb / 1024.0).toStringAsFixed(2)} GB';
    }

    return '${memoryMb.toStringAsFixed(1)} MB';
  }

  /// 按指定维度对容器指标执行确定性排序（指标相等时按名称升序兜底）
  static List<BeszelContainerMetric> sorted(
    List<BeszelContainerMetric> items,
    BeszelContainerSortBy sortBy,
  ) {
    final List<BeszelContainerMetric> copy = List<BeszelContainerMetric>.from(
      items,
    );
    copy.sort((BeszelContainerMetric a, BeszelContainerMetric b) {
      // 按所选排序维度比较主指标
      int primary = 0;
      if (sortBy == BeszelContainerSortBy.network) {
        primary = b.effectiveBandwidthBytesPerSec.compareTo(
          a.effectiveBandwidthBytesPerSec,
        );
      } else if (sortBy == BeszelContainerSortBy.memory) {
        primary = b.memoryMb.compareTo(a.memoryMb);
      } else if (sortBy == BeszelContainerSortBy.cpu) {
        primary = b.cpuPercent.compareTo(a.cpuPercent);
      }

      if (primary != 0) {
        return primary;
      }

      // 主指标相同时按名称稳定升序兜底，防止实时流下顺序跳动
      final int lowerOrder = a.name.toLowerCase().compareTo(
        b.name.toLowerCase(),
      );
      if (lowerOrder != 0) {
        return lowerOrder;
      }

      return a.name.compareTo(b.name);
    });

    return copy;
  }

  /// 按吞吐大小自适应格式化后的网络速率文本
  String get formattedBandwidth =>
      BeszelSystem.formatBandwidthBytes(bandwidthBytesPerSec);

  /// 格式化后的容器上下行或总网络速率文本
  String get formattedNetworkSummary {
    if (hasDirectionalBandwidth) {
      return '↑ ${BeszelSystem.formatBandwidthBytes(sentBytesPerSec)}  '
          '↓ ${BeszelSystem.formatBandwidthBytes(recvBytesPerSec)}';
    }

    return formattedBandwidth;
  }
}

/// Beszel 单个时间点历史资源采样记录
class BeszelStatPoint {
  /// 构造历史采样点
  const BeszelStatPoint({
    required this.timestamp,
    required this.cpuPercent,
    required this.memoryPercent,
    required this.diskPercent,
    required this.bandwidthMbps,
    this.sentBytesPerSec = 0.0,
    this.recvBytesPerSec = 0.0,
    this.hasDirectionalBandwidth = false,
    this.containers = const <BeszelContainerMetric>[],
  });

  /// 从 Beszel `system_stats` 记录解析采样点
  factory BeszelStatPoint.fromPocketBaseRecord(Map<String, dynamic> record) {
    final Map<String, dynamic> stats;
    final Object? rawStats = record['stats'];
    if (rawStats is Map<String, dynamic>) {
      stats = rawStats;
    } else {
      stats = const <String, dynamic>{};
    }

    final String rawCreated = (record['created'] as String?) ?? '';
    final DateTime parsedTime =
        DateTime.tryParse(rawCreated)?.toLocal() ?? DateTime.now();

    // 按新版 [sent, recv] -> 旧版 ns/nr -> 标量 b/bb 顺序解析网络速率
    double sentBytesPerSec = 0.0;
    double recvBytesPerSec = 0.0;
    bool hasDirectionalBandwidth = false;
    double bandwidthMbps = 0.0;

    final Object? rawB = stats['b'];
    if (rawB is List<dynamic> && rawB.length >= 2) {
      sentBytesPerSec = math.max(0.0, BeszelSystem.readDouble(rawB[0]));
      recvBytesPerSec = math.max(0.0, BeszelSystem.readDouble(rawB[1]));
      hasDirectionalBandwidth = true;
      bandwidthMbps =
          (sentBytesPerSec + recvBytesPerSec) / BeszelSystem.bytesPerMb;
    } else if (stats['ns'] != null || stats['nr'] != null) {
      final double sentMbps = math.max(0.0, BeszelSystem.readDouble(stats['ns']));
      final double recvMbps = math.max(0.0, BeszelSystem.readDouble(stats['nr']));
      sentBytesPerSec = sentMbps * BeszelSystem.bytesPerMb;
      recvBytesPerSec = recvMbps * BeszelSystem.bytesPerMb;
      hasDirectionalBandwidth = true;
      bandwidthMbps = sentMbps + recvMbps;
    } else {
      bandwidthMbps = BeszelSystem.parseBandwidthMbps(
        bandwidthValue: rawB,
        bandwidthBytesValue: stats['bb'],
      );
    }

    // 解析同采样点的容器级资源指标
    final List<BeszelContainerMetric> containers = <BeszelContainerMetric>[];
    final Object? rawDc = stats['dc'];
    if (rawDc is List<dynamic>) {
      for (final Object? entry in rawDc) {
        if (entry is Map<String, dynamic>) {
          containers.add(BeszelContainerMetric.fromJson(entry));
        }
      }
    }

    return BeszelStatPoint(
      timestamp: parsedTime,
      cpuPercent: BeszelSystem.readDouble(stats['cpu']),
      memoryPercent: BeszelSystem.readDouble(stats['mp']),
      diskPercent: BeszelSystem.readDouble(stats['dp']),
      bandwidthMbps: bandwidthMbps,
      sentBytesPerSec: sentBytesPerSec,
      recvBytesPerSec: recvBytesPerSec,
      hasDirectionalBandwidth: hasDirectionalBandwidth,
      containers: containers,
    );
  }

  /// 采样本地时间
  final DateTime timestamp;

  /// CPU 使用率（`0..100`）
  final double cpuPercent;

  /// 内存使用率（`0..100`）
  final double memoryPercent;

  /// 磁盘使用率（`0..100`）
  final double diskPercent;

  /// 汇总网络吞吐（MB/s）
  final double bandwidthMbps;

  /// 上传网络速率（Bytes/s，仅在 [hasDirectionalBandwidth] 为真时有效）
  final double sentBytesPerSec;

  /// 下载网络速率（Bytes/s，仅在 [hasDirectionalBandwidth] 为真时有效）
  final double recvBytesPerSec;

  /// 当前采样点是否包含上下行方向拆分速率
  final bool hasDirectionalBandwidth;

  /// 汇总网络吞吐（Bytes/s）
  double get bandwidthBytesPerSec => bandwidthMbps * BeszelSystem.bytesPerMb;

  /// 同采样点的容器指标列表（若未开启容器采集则为空）
  final List<BeszelContainerMetric> containers;
}

/// Beszel `rt_metrics` 单帧实时指标推送数据
///
/// 对应 Beszel Hub 通过 `/api/realtime` 每秒广播的 `CombinedData` JSON，
/// 同时携带瞬时资源采样点、容器实时指标与服务器概要元数据。
class BeszelRealtimeFrame {
  /// 构造单帧实时指标对象
  const BeszelRealtimeFrame({
    required this.point,
    this.uptimeSeconds = 0,
    this.agentVersion = '',
    this.cores = 0,
  });

  /// 从 Beszel `rt_metrics` 推送的 `CombinedData` JSON 解析实时帧
  factory BeszelRealtimeFrame.fromJson(
    Map<String, dynamic> json, {
    DateTime? receivedAt,
  }) {
    // 提取 stats 与 info 嵌套对象
    final Map<String, dynamic> stats = json['stats'] is Map<String, dynamic>
        ? json['stats'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final Map<String, dynamic> info = json['info'] is Map<String, dynamic>
        ? json['info'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final DateTime timestamp = (receivedAt ?? DateTime.now()).toLocal();

    // 按新版 [sent, recv] -> 旧版 ns/nr -> info.bb/b 顺序解析实时网络速率
    double sentBytesPerSec = 0.0;
    double recvBytesPerSec = 0.0;
    bool hasDirectionalBandwidth = false;
    double bandwidthMbps = 0.0;

    final Object? rawB = stats['b'];
    if (rawB is List<dynamic> && rawB.length >= 2) {
      sentBytesPerSec = math.max(0.0, BeszelSystem.readDouble(rawB[0]));
      recvBytesPerSec = math.max(0.0, BeszelSystem.readDouble(rawB[1]));
      hasDirectionalBandwidth = true;
      bandwidthMbps =
          (sentBytesPerSec + recvBytesPerSec) / BeszelSystem.bytesPerMb;
    } else if (stats['ns'] != null || stats['nr'] != null) {
      final double sentMbps = math.max(
        0.0,
        BeszelSystem.readDouble(stats['ns']),
      );
      final double recvMbps = math.max(
        0.0,
        BeszelSystem.readDouble(stats['nr']),
      );
      sentBytesPerSec = sentMbps * BeszelSystem.bytesPerMb;
      recvBytesPerSec = recvMbps * BeszelSystem.bytesPerMb;
      hasDirectionalBandwidth = true;
      bandwidthMbps = sentMbps + recvMbps;
    } else {
      bandwidthMbps = BeszelSystem.parseBandwidthMbps(
        bandwidthBytesValue: info['bb'] ?? stats['bb'],
        bandwidthValue: rawB ?? info['b'],
      );
    }

    // 解析顶层 container 数组（回退兼容 stats.dc）
    final List<BeszelContainerMetric> containers = <BeszelContainerMetric>[];
    final Object? rawContainers = json['container'] ?? stats['dc'];
    if (rawContainers is List<dynamic>) {
      for (final Object? entry in rawContainers) {
        if (entry is Map<String, dynamic>) {
          containers.add(BeszelContainerMetric.fromJson(entry));
        }
      }
    }

    // 组合采样点并提取运行时长、Agent 版本与核心数
    final BeszelStatPoint point = BeszelStatPoint(
      timestamp: timestamp,
      cpuPercent: BeszelSystem.readDouble(stats['cpu'] ?? info['cpu']),
      memoryPercent: BeszelSystem.readDouble(stats['mp'] ?? info['mp']),
      diskPercent: BeszelSystem.readDouble(stats['dp'] ?? info['dp']),
      bandwidthMbps: bandwidthMbps,
      sentBytesPerSec: sentBytesPerSec,
      recvBytesPerSec: recvBytesPerSec,
      hasDirectionalBandwidth: hasDirectionalBandwidth,
      containers: containers,
    );

    return BeszelRealtimeFrame(
      point: point,
      uptimeSeconds: BeszelSystem.readInt(info['u']),
      agentVersion: (info['v'] as String?) ?? '',
      cores: BeszelSystem.readInt(info['c']),
    );
  }

  /// 当前时刻的资源与容器采样点
  final BeszelStatPoint point;

  /// 系统连续运行时长（秒，未携带时为 `0`）
  final int uptimeSeconds;

  /// Beszel Agent 版本号（未携带时为空字符串）
  final String agentVersion;

  /// CPU 核心数（未携带时为 `0`）
  final int cores;

  /// 将本帧实时数据合并到既有服务器快照上，保留名称、主机地址与未携带的元数据
  BeszelSystem applyToSystem(BeszelSystem current) {
    return current.copyWith(
      cpuPercent: point.cpuPercent,
      memoryPercent: point.memoryPercent,
      diskPercent: point.diskPercent,
      bandwidthMbps: point.bandwidthMbps,
      sentBytesPerSec: point.sentBytesPerSec,
      recvBytesPerSec: point.recvBytesPerSec,
      hasDirectionalBandwidth: point.hasDirectionalBandwidth,
      uptimeSeconds: uptimeSeconds > 0 ? uptimeSeconds : current.uptimeSeconds,
      updatedAt: point.timestamp,
      agentVersion: agentVersion.isNotEmpty
          ? agentVersion
          : current.agentVersion,
      cores: cores > 0 ? cores : current.cores,
    );
  }

  /// 向秒级实时滑窗追加新采样点，自动剔除超出 [maxAge] 的陈旧点并限制最多保留 [maxPoints] 个点
  static List<BeszelStatPoint> appendSlidingPoint(
    List<BeszelStatPoint> existing,
    BeszelStatPoint incoming, {
    int maxPoints = 60,
    Duration maxAge = const Duration(seconds: 65),
  }) {
    // 剔除早于窗口下限的陈旧点位
    final DateTime cutoff = incoming.timestamp.subtract(maxAge);
    final List<BeszelStatPoint> next = <BeszelStatPoint>[
      for (final BeszelStatPoint item in existing)
        if (!item.timestamp.isBefore(cutoff)) item,
    ];

    // 追加或替换同毫秒尾部点位，确保时间序列单调不减
    if (next.isNotEmpty &&
        !incoming.timestamp.isAfter(next.last.timestamp)) {
      next[next.length - 1] = incoming;
    } else {
      next.add(incoming);
    }

    // 超出窗口容量时从头部裁剪
    if (next.length > maxPoints) {
      return next.sublist(next.length - maxPoints);
    }

    return next;
  }
}

/// Beszel 服务器监控数据模型
///
/// 对应 Beszel Hub（PocketBase `systems` 集合）中的单台服务器实时状态记录。
class BeszelSystem {
  /// 构造单台服务器监控指标对象
  const BeszelSystem({
    required this.id,
    required this.name,
    required this.host,
    required this.status,
    required this.cpuPercent,
    required this.memoryPercent,
    required this.diskPercent,
    required this.bandwidthMbps,
    required this.uptimeSeconds,
    required this.updatedAt,
    this.agentVersion = '',
    this.cores = 0,
    this.sentBytesPerSec = 0.0,
    this.recvBytesPerSec = 0.0,
    this.hasDirectionalBandwidth = false,
  });

  /// 从 Beszel PocketBase 记录 JSON 解析服务器指标
  ///
  /// 兼容 Beszel `0.21` 的 `info` 嵌套结构及不同版本的数值类型（`int`/`double`）。
  factory BeszelSystem.fromPocketBaseRecord(Map<String, dynamic> record) {
    final Map<String, dynamic> info;
    final Object? rawInfo = record['info'];
    if (rawInfo is Map<String, dynamic>) {
      info = rawInfo;
    } else {
      info = const <String, dynamic>{};
    }

    final String rawUpdated = (record['updated'] as String?) ?? '';
    final DateTime parsedUpdated =
        DateTime.tryParse(rawUpdated) ?? DateTime.now();

    return BeszelSystem(
      id: (record['id'] as String?) ?? '',
      name: (record['name'] as String?) ?? 'Unknown',
      host: (record['host'] as String?) ?? '',
      status: (record['status'] as String?) ?? 'unknown',
      cpuPercent: readDouble(info['cpu']),
      memoryPercent: readDouble(info['mp']),
      diskPercent: readDouble(info['dp']),
      bandwidthMbps: parseBandwidthMbps(
        bandwidthBytesValue: info['bb'],
        bandwidthValue: info['b'],
      ),
      uptimeSeconds: readInt(info['u']),
      updatedAt: parsedUpdated,
      agentVersion: (info['v'] as String?) ?? '',
      cores: readInt(info['c']),
    );
  }

  /// 每 MB 对应的字节数（二进制换算）
  static const double bytesPerMb = 1024.0 * 1024.0;

  /// PocketBase 记录 ID
  final String id;

  /// 服务器展示名称（如 `server-01`、`app-node-02`）
  final String name;

  /// 服务器主机地址或标识
  final String host;

  /// Beszel 状态字符串（`up`、`down`、`paused`、`pending`）
  final String status;

  /// CPU 使用率（百分比 `0..100`）
  final double cpuPercent;

  /// 内存使用率（百分比 `0..100`）
  final double memoryPercent;

  /// 根文件系统磁盘使用率（百分比 `0..100`）
  final double diskPercent;

  /// 当前汇总网络速率（MB/s，内部已统一换算）
  final double bandwidthMbps;

  /// 系统连续运行时长（秒）
  final int uptimeSeconds;

  /// Hub 记录最后更新时间
  final DateTime updatedAt;

  /// Beszel Agent 版本号
  final String agentVersion;

  /// CPU 核心数
  final int cores;

  /// 实时上传速率（Bytes/s，仅在 [hasDirectionalBandwidth] 为真时有效）
  final double sentBytesPerSec;

  /// 实时下载速率（Bytes/s，仅在 [hasDirectionalBandwidth] 为真时有效）
  final double recvBytesPerSec;

  /// 是否携带实时流上下行方向拆分速率
  final bool hasDirectionalBandwidth;

  /// 返回修改指定字段后的服务器快照副本
  BeszelSystem copyWith({
    String? id,
    String? name,
    String? host,
    String? status,
    double? cpuPercent,
    double? memoryPercent,
    double? diskPercent,
    double? bandwidthMbps,
    int? uptimeSeconds,
    DateTime? updatedAt,
    String? agentVersion,
    int? cores,
    double? sentBytesPerSec,
    double? recvBytesPerSec,
    bool? hasDirectionalBandwidth,
  }) {
    return BeszelSystem(
      id: id ?? this.id,
      name: name ?? this.name,
      host: host ?? this.host,
      status: status ?? this.status,
      cpuPercent: cpuPercent ?? this.cpuPercent,
      memoryPercent: memoryPercent ?? this.memoryPercent,
      diskPercent: diskPercent ?? this.diskPercent,
      bandwidthMbps: bandwidthMbps ?? this.bandwidthMbps,
      uptimeSeconds: uptimeSeconds ?? this.uptimeSeconds,
      updatedAt: updatedAt ?? this.updatedAt,
      agentVersion: agentVersion ?? this.agentVersion,
      cores: cores ?? this.cores,
      sentBytesPerSec: sentBytesPerSec ?? this.sentBytesPerSec,
      recvBytesPerSec: recvBytesPerSec ?? this.recvBytesPerSec,
      hasDirectionalBandwidth:
          hasDirectionalBandwidth ?? this.hasDirectionalBandwidth,
    );
  }

  /// 当前汇总网络速率（Bytes/s）
  double get bandwidthBytesPerSec => bandwidthMbps * bytesPerMb;

  /// 按速率大小自适应格式化后的网速文本（`B/s` / `KB/s` / `MB/s` / `GB/s`）
  String get formattedBandwidth => formatBandwidthBytes(bandwidthBytesPerSec);

  /// 格式化后的实时上下行网速文本（下载优先，形如 `↓ 1.84 MB/s  ↑ 420.5 KB/s`）
  String get formattedDirectionalBandwidth {
    return '↓ ${formatBandwidthBytes(recvBytesPerSec)}  '
        '↑ ${formatBandwidthBytes(sentBytesPerSec)}';
  }

  /// 服务器是否处于在线状态
  bool get isUp {
    return status.toLowerCase() == 'up';
  }

  /// 服务器当前是否支持 Beszel `rt_metrics` 秒级实时流（需在线且 Agent `>= 0.13.0`）
  bool get supportsRealtimeMetrics {
    return isUp && isRealtimeCapableAgentVersion(agentVersion);
  }

  /// 判断指定 Beszel Agent 版本号是否支持 `rt_metrics` 秒级实时流（`>= 0.13.0`）
  static bool isRealtimeCapableAgentVersion(String version) {
    final String normalized = version.trim().replaceFirst(
      RegExp(r'^[vV]'),
      '',
    );
    if (normalized.isEmpty) {
      return false;
    }

    final String core = normalized.split('-').first.split('+').first;
    final List<String> parts = core.split('.');
    if (parts.length < 2) {
      return false;
    }

    final int? major = int.tryParse(parts[0]);
    final int? minor = int.tryParse(parts[1]);
    if (major == null || minor == null) {
      return false;
    }

    return major > 0 || (major == 0 && minor >= 13);
  }

  /// 格式化运行时长为简短可读字符串
  String get formattedUptime {
    if (uptimeSeconds <= 0) {
      return '--';
    }

    final int days = uptimeSeconds ~/ 86400;
    final int hours = (uptimeSeconds % 86400) ~/ 3600;
    if (days > 0) {
      return '${days}d ${hours}h';
    }

    final int minutes = (uptimeSeconds % 3600) ~/ 60;
    return '${hours}h ${minutes}m';
  }

  /// 兼容解析 Beszel 新旧版本的网络速率字段并统一换算为 MB/s
  ///
  /// 优先采用新版 `bb`（Bytes/s 数值）与数组形式 `b`（`[sentBytes, recvBytes]`），
  /// 缺失时回退读取旧版标量 `b` 或 `fallbackMbpsValue`（MB/s）。
  static double parseBandwidthMbps({
    Object? bandwidthBytesValue,
    Object? bandwidthValue,
    Object? fallbackMbpsValue,
  }) {
    // 新版 systems.info 优先使用 bb（Bytes/s）
    if (bandwidthBytesValue != null) {
      final double bytesPerSec = readDouble(bandwidthBytesValue);
      return bytesPerSec > 0 ? bytesPerSec / bytesPerMb : 0.0;
    }

    // 新版 system_stats / container 统计中 b 为 [sentBytes, recvBytes]
    if (bandwidthValue is List<dynamic>) {
      double totalBytes = 0.0;
      for (final Object? item in bandwidthValue) {
        final double part = readDouble(item);
        if (part > 0) {
          totalBytes += part;
        }
      }
      return totalBytes / bytesPerMb;
    }

    // 旧版标量 b 或回退字段（单位为 MB/s）
    if (bandwidthValue != null) {
      final double mbps = readDouble(bandwidthValue);
      return mbps > 0 ? mbps : 0.0;
    }

    if (fallbackMbpsValue != null) {
      final double mbps = readDouble(fallbackMbpsValue);
      return mbps > 0 ? mbps : 0.0;
    }

    return 0.0;
  }

  /// 将每秒字节数按量级自适应格式化为可读速率文本
  static String formatBandwidthBytes(double bytesPerSec) {
    if (bytesPerSec <= 0) {
      return '0 B/s';
    }

    const double kb = 1024.0;
    const double mb = 1024.0 * 1024.0;
    const double gb = 1024.0 * 1024.0 * 1024.0;

    if (bytesPerSec < kb) {
      return '${bytesPerSec.round()} B/s';
    }

    if (bytesPerSec < mb) {
      return '${(bytesPerSec / kb).toStringAsFixed(1)} KB/s';
    }

    if (bytesPerSec < gb) {
      return '${(bytesPerSec / mb).toStringAsFixed(2)} MB/s';
    }

    return '${(bytesPerSec / gb).toStringAsFixed(2)} GB/s';
  }

  /// 将字节总量按二进制量级自适应格式化为可读流量文本
  static String formatBytes(double bytes) {
    if (bytes <= 0) {
      return '0 B';
    }

    const double kb = 1024.0;
    const double mb = 1024.0 * 1024.0;
    const double gb = 1024.0 * 1024.0 * 1024.0;
    const double tb = 1024.0 * 1024.0 * 1024.0 * 1024.0;

    if (bytes < kb) {
      return '${bytes.round()} B';
    }

    if (bytes < mb) {
      return '${(bytes / kb).toStringAsFixed(1)} KB';
    }

    if (bytes < gb) {
      return '${(bytes / mb).toStringAsFixed(2)} MB';
    }

    if (bytes < tb) {
      return '${(bytes / gb).toStringAsFixed(2)} GB';
    }

    return '${(bytes / tb).toStringAsFixed(2)} TB';
  }

  /// 将动态 JSON 字段安全转为双精度浮点数
  static double readDouble(Object? raw) {
    if (raw is num) {
      return raw.toDouble();
    }

    if (raw is String) {
      return double.tryParse(raw) ?? 0.0;
    }

    return 0.0;
  }

  /// 将动态 JSON 字段安全转为整数
  static int readInt(Object? raw) {
    if (raw is num) {
      return raw.toInt();
    }

    if (raw is String) {
      return int.tryParse(raw) ?? 0;
    }

    return 0;
  }
}
