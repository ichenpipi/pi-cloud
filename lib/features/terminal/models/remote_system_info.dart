/// 远程主机系统概览快照
///
/// 聚合操作系统、内核、运行时长、平均负载以及内存与 Swap 占用数据。
class SystemOverviewSnapshot {
  /// 构造远程主机系统概览快照
  const SystemOverviewSnapshot({
    required this.osName,
    required this.kernelRelease,
    required this.uptimeSeconds,
    required this.loadAvg1,
    required this.loadAvg5,
    required this.loadAvg15,
    required this.cpuCores,
    required this.memTotalBytes,
    required this.memUsedBytes,
    required this.memAvailableBytes,
    required this.swapTotalBytes,
    required this.swapUsedBytes,
  });

  /// 发行版或系统名称（如 `Debian GNU/Linux 12 (bookworm)`）
  final String osName;

  /// 内核发行版本号（`uname -r`）
  final String kernelRelease;

  /// 系统运行时长（单位：秒）
  final int uptimeSeconds;

  /// 最近 1 分钟系统平均负载
  final double loadAvg1;

  /// 最近 5 分钟系统平均负载
  final double loadAvg5;

  /// 最近 15 分钟系统平均负载
  final double loadAvg15;

  /// 逻辑 CPU 核心数
  final int cpuCores;

  /// 物理内存总量（单位：字节）
  final int memTotalBytes;

  /// 物理内存已用大小（单位：字节）
  final int memUsedBytes;

  /// 物理内存可用大小（单位：字节）
  final int memAvailableBytes;

  /// Swap 总量（单位：字节）
  final int swapTotalBytes;

  /// Swap 已用大小（单位：字节）
  final int swapUsedBytes;

  /// 物理内存占用比例（取值范围 `0.0` 到 `1.0`）
  double get memUsageRatio {
    if (memTotalBytes <= 0) {
      return 0;
    }

    return (memUsedBytes / memTotalBytes).clamp(0.0, 1.0);
  }

  /// 是否配置了 Swap 分区或交换文件
  bool get hasSwap => swapTotalBytes > 0;

  /// Swap 占用比例（取值范围 `0.0` 到 `1.0`）
  double get swapUsageRatio {
    if (swapTotalBytes <= 0) {
      return 0;
    }

    return (swapUsedBytes / swapTotalBytes).clamp(0.0, 1.0);
  }
}

/// 远程主机单个磁盘挂载点占用信息
class DiskUsageInfo {
  /// 构造磁盘挂载点占用信息
  const DiskUsageInfo({
    required this.filesystem,
    required this.mountPoint,
    required this.totalBytes,
    required this.usedBytes,
    required this.availableBytes,
    required this.usePercent,
    required this.isVirtual,
  });

  /// 文件系统或块设备名称（如 `/dev/vda1`、`tmpfs`）
  final String filesystem;

  /// 挂载路径（如 `/`、`/var/lib/docker`）
  final String mountPoint;

  /// 分区总容量（单位：字节）
  final int totalBytes;

  /// 已使用容量（单位：字节）
  final int usedBytes;

  /// 剩余可用容量（单位：字节）
  final int availableBytes;

  /// 已用百分比（取值范围 `0` 到 `100`）
  final int usePercent;

  /// 是否为虚拟或临时文件系统挂载（用于默认列表过滤）
  final bool isVirtual;

  /// 占用比例（取值范围 `0.0` 到 `1.0`）
  double get usageRatio {
    if (totalBytes > 0) {
      return (usedBytes / totalBytes).clamp(0.0, 1.0);
    }

    return (usePercent / 100.0).clamp(0.0, 1.0);
  }
}

/// 远程目录占用统计条目
class DirectoryUsageEntry {
  /// 构造目录占用统计条目
  const DirectoryUsageEntry({
    required this.path,
    required this.sizeBytes,
  });

  /// 子目录绝对路径
  final String path;

  /// 目录占用总大小（单位：字节）
  final int sizeBytes;
}

/// 远程主机网络监听端口条目
class ListeningPortInfo {
  /// 构造网络监听端口条目
  const ListeningPortInfo({
    required this.protocol,
    required this.localAddress,
    required this.port,
    this.processName = '',
    this.pid,
  });

  /// 传输层协议标识（如 `tcp`、`tcp6`、`udp`、`udp6`）
  final String protocol;

  /// 本地监听地址（如 `0.0.0.0`、`127.0.0.1`、`::`）
  final String localAddress;

  /// 监听端口号
  final int port;

  /// 监听进程名称（缺少权限时为空字符串）
  final String processName;

  /// 监听进程 PID（缺少权限时为 `null`）
  final int? pid;

  /// 是否属于仅本机回环监听
  bool get isLoopbackOnly {
    final String cleaned = localAddress
        .replaceAll('[', '')
        .replaceAll(']', '')
        .split('%')
        .first
        .trim();
    return cleaned == '127.0.0.1' ||
        cleaned == '::1' ||
        cleaned.startsWith('127.');
  }

  /// 是否面向全网卡或外部地址公开监听
  bool get isPublicExposed => !isLoopbackOnly;
}

/// 远程主机运行进程条目
class ProcessInfo {
  /// 构造运行进程条目
  const ProcessInfo({
    required this.pid,
    required this.user,
    required this.cpuPercent,
    required this.memPercent,
    required this.rssBytes,
    required this.command,
    required this.args,
  });

  /// 进程 ID
  final int pid;

  /// 运行所属用户名
  final String user;

  /// CPU 占用百分比
  final double cpuPercent;

  /// 内存占用百分比
  final double memPercent;

  /// 常驻物理内存占用（单位：字节）
  final int rssBytes;

  /// 简短命令名（不含完整参数）
  final String command;

  /// 完整启动命令行
  final String args;
}

/// 远程主机 Systemd Timer 定时单元信息
class SystemdTimerInfo {
  /// 构造 Systemd Timer 条目
  const SystemdTimerInfo({
    required this.unit,
    required this.activates,
    required this.nextRun,
    required this.leftText,
    required this.lastRun,
    required this.passedText,
  });

  /// Timer 单元名称（如 `certbot.timer`）
  final String unit;

  /// 触发的目标服务或单元名称（如 `certbot.service`）
  final String activates;

  /// 下次计划触发时间文本（未调度时为 `-`）
  final String nextRun;

  /// 距离下次触发的剩余时间文本（未调度时为 `-`）
  final String leftText;

  /// 上次触发时间文本（从未触发时为 `-`）
  final String lastRun;

  /// 距离上次触发已过时间文本（从未触发时为 `-`）
  final String passedText;

  /// 去除 `.timer` 后缀的简短名称
  String get shortName {
    if (unit.endsWith('.timer')) {
      return unit.substring(0, unit.length - '.timer'.length);
    }

    return unit;
  }

  /// 去除 `.service` 后缀的触发目标短名
  String get activatesShortName {
    if (activates.endsWith('.service')) {
      return activates.substring(0, activates.length - '.service'.length);
    }

    return activates;
  }

  /// 当前是否存在有效的下次调度计划
  bool get isScheduled {
    final String cleaned = nextRun.trim().toLowerCase();
    return cleaned.isNotEmpty && cleaned != '-' && cleaned != 'n/a';
  }
}

/// 远程主机单条 Crontab 定时任务记录
class CronJobEntry {
  /// 构造 Crontab 定时任务条目
  const CronJobEntry({
    required this.source,
    required this.schedule,
    required this.command,
    this.user = '',
  });

  /// 任务来源说明（如 `user`、`root`、`/etc/crontab`、`/etc/cron.d/certbot`）
  final String source;

  /// Cron 调度表达式（如 `0 3 * * *` 或 `@daily`）
  final String schedule;

  /// 执行命令正文
  final String command;

  /// 系统级 Cron 指定的执行用户名（用户级 crontab 为空字符串）
  final String user;
}

/// 远程主机定时任务汇总快照（聚合 Systemd Timers 与 Crontab 任务）
class ScheduledTasksSnapshot {
  /// 构造定时任务快照
  const ScheduledTasksSnapshot({
    required this.timers,
    required this.cronJobs,
    this.systemdAvailable = true,
  });

  /// Systemd Timer 列表
  final List<SystemdTimerInfo> timers;

  /// Crontab 任务列表
  final List<CronJobEntry> cronJobs;

  /// 目标主机是否支持 `systemctl` 命令
  final bool systemdAvailable;
}
