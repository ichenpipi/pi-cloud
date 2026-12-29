import 'dart:convert';

import '../../../core/logging/app_logger.dart';
import '../models/remote_ops_models.dart';
import '../terminal_session.dart';
import 'remote_ssh_exec.dart';

/// 基于 SSH 非交互通道的远程主机系统概览、磁盘、监听端口与进程运维服务
final class RemoteSystemService {
  /// 禁止实例化
  RemoteSystemService._();

  /// 构造采集远程主机系统概览的命令（在子 Shell 内部设定 `LC_ALL=C`）
  static const String systemOverviewCommand =
      'sh -c \'LC_ALL=C; export LC_ALL; '
      'echo "===OS==="; (grep -m1 "^PRETTY_NAME=" /etc/os-release 2>/dev/null || uname -s); '
      'echo "===KERNEL==="; uname -r; '
      'echo "===UPTIME==="; cat /proc/uptime 2>/dev/null; '
      'echo "===LOAD==="; cat /proc/loadavg 2>/dev/null; '
      'echo "===NPROC==="; nproc 2>/dev/null || grep -c ^processor /proc/cpuinfo 2>/dev/null; '
      'echo "===MEMINFO==="; cat /proc/meminfo 2>/dev/null\'';

  /// 构造查询远程主机磁盘占用的命令
  static const String listDiskUsageCommand =
      'sh -c \'LC_ALL=C; export LC_ALL; df -P -k\'';

  /// 构造查询远程主机监听端口的命令（兼容 `sudo -n` 提权）
  static const String listListeningPortsCommand =
      'sh -c \'LC_ALL=C; export LC_ALL; '
      'if command -v ss >/dev/null 2>&1; then ss -H -tulpn; '
      'elif command -v netstat >/dev/null 2>&1; then netstat -tulpn; '
      'else echo "Neither ss nor netstat is available" >&2; exit 127; fi\'';

  /// 构造查询远程主机进程列表的命令
  static const String listProcessesCommand =
      'sh -c \'LC_ALL=C; export LC_ALL; ps -eo pid=,user=,%cpu=,%mem=,rss=,args=\'';

  /// 构造按挂载点扫描一级子目录占用的命令（兼容 `sudo -n` 提权）
  static String buildScanTopDirectoriesCommand(String mountPoint) {
    final String quotedPath = RemoteSshExec.shellQuote(mountPoint);
    return 'sh -c \'LC_ALL=C; export LC_ALL; '
        '(du -x -k -d 1 "\$1" 2>/dev/null || du -x -k --max-depth=1 "\$1" 2>/dev/null) '
        '| sort -rn | head -n 15\' _ $quotedPath';
  }

  /// 解析主机系统概览分节输出（发行版、内核、运行时长、负载、核心数与 `/proc/meminfo`）
  static SystemOverviewSnapshot parseSystemOverviewOutput(String rawStdout) {
    final Map<String, List<String>> sections = <String, List<String>>{};
    String currentSection = '';

    // 按固定分节标记归集每段命令输出
    for (final String rawLine in const LineSplitter().convert(rawStdout)) {
      final String trimmed = rawLine.trim();
      if (trimmed.startsWith('===') && trimmed.endsWith('===')) {
        currentSection = trimmed.substring(3, trimmed.length - 3);
        sections[currentSection] = <String>[];
        continue;
      }

      if (currentSection.isNotEmpty && trimmed.isNotEmpty) {
        sections[currentSection]!.add(trimmed);
      }
    }

    // 解析系统发行版名称与内核版本
    String osName = '';
    final List<String> osLines = sections['OS'] ?? const <String>[];
    if (osLines.isNotEmpty) {
      String rawOs = osLines.first;
      if (rawOs.startsWith('PRETTY_NAME=')) {
        rawOs = rawOs.substring('PRETTY_NAME='.length).trim();
      }

      if ((rawOs.startsWith('"') && rawOs.endsWith('"')) ||
          (rawOs.startsWith("'") && rawOs.endsWith("'"))) {
        rawOs = rawOs.substring(1, rawOs.length - 1);
      }

      osName = rawOs.trim();
    }

    final List<String> kernelLines = sections['KERNEL'] ?? const <String>[];
    final String kernelRelease = kernelLines.isNotEmpty
        ? kernelLines.first
        : '';

    // 解析运行时长、平均负载与 CPU 核心数
    int uptimeSeconds = 0;
    final List<String> uptimeLines = sections['UPTIME'] ?? const <String>[];
    if (uptimeLines.isNotEmpty) {
      final List<String> parts = uptimeLines.first.split(RegExp(r'\s+'));
      final double? parsed = parts.isNotEmpty
          ? double.tryParse(parts.first)
          : null;
      if (parsed != null && parsed >= 0) {
        uptimeSeconds = parsed.floor();
      }
    }

    double load1 = 0;
    double load5 = 0;
    double load15 = 0;
    final List<String> loadLines = sections['LOAD'] ?? const <String>[];
    if (loadLines.isNotEmpty) {
      final List<String> parts = loadLines.first.split(RegExp(r'\s+'));
      if (parts.length >= 3) {
        load1 = double.tryParse(parts[0]) ?? 0;
        load5 = double.tryParse(parts[1]) ?? 0;
        load15 = double.tryParse(parts[2]) ?? 0;
      }
    }

    int cpuCores = 1;
    final List<String> nprocLines = sections['NPROC'] ?? const <String>[];
    if (nprocLines.isNotEmpty) {
      final int? parsed = int.tryParse(nprocLines.first);
      if (parsed != null && parsed > 0) {
        cpuCores = parsed;
      }
    }

    // 解析 /proc/meminfo（单位 kB），兼容主流 GNU/Linux 与 Alpine 发行版
    final Map<String, int> memKb = <String, int>{};
    final RegExp memRegex = RegExp(r'^([A-Za-z0-9_()]+):\s+(\d+)');
    for (final String line in sections['MEMINFO'] ?? const <String>[]) {
      final RegExpMatch? match = memRegex.firstMatch(line);
      if (match != null) {
        final String key = match.group(1) ?? '';
        final int? val = int.tryParse(match.group(2) ?? '');
        if (key.isNotEmpty && val != null) {
          memKb[key] = val;
        }
      }
    }

    final int memTotalBytes = (memKb['MemTotal'] ?? 0) * 1024;
    final int memAvailableKb = memKb.containsKey('MemAvailable')
        ? memKb['MemAvailable']!
        : (memKb['MemFree'] ?? 0) +
              (memKb['Buffers'] ?? 0) +
              (memKb['Cached'] ?? 0) +
              (memKb['SReclaimable'] ?? 0);
    final int memAvailableBytes = (memAvailableKb * 1024).clamp(
      0,
      memTotalBytes,
    );
    final int memUsedBytes = (memTotalBytes - memAvailableBytes).clamp(
      0,
      memTotalBytes,
    );

    final int swapTotalBytes = (memKb['SwapTotal'] ?? 0) * 1024;
    final int swapFreeBytes = ((memKb['SwapFree'] ?? 0) * 1024).clamp(
      0,
      swapTotalBytes,
    );
    final int swapUsedBytes = (swapTotalBytes - swapFreeBytes).clamp(
      0,
      swapTotalBytes,
    );

    return SystemOverviewSnapshot(
      osName: osName.isNotEmpty ? osName : 'Linux',
      kernelRelease: kernelRelease,
      uptimeSeconds: uptimeSeconds,
      loadAvg1: load1,
      loadAvg5: load5,
      loadAvg15: load15,
      cpuCores: cpuCores,
      memTotalBytes: memTotalBytes,
      memUsedBytes: memUsedBytes,
      memAvailableBytes: memAvailableBytes,
      swapTotalBytes: swapTotalBytes,
      swapUsedBytes: swapUsedBytes,
    );
  }

  /// 采集远程主机系统概览快照（单次 SSH 非交互调用）
  static Future<SystemOverviewSnapshot> fetchSystemOverview({
    required TerminalSession session,
  }) async {
    final SshExecResult res = await RemoteSshExec.execCommand(
      session: session,
      command: systemOverviewCommand,
      useSudo: false,
      timeout: const Duration(seconds: 12),
    );
    if (!res.isSuccess && res.stdoutText.trim().isEmpty) {
      throw StateError(res.errorSummary);
    }

    return parseSystemOverviewOutput(res.stdoutText);
  }

  /// 判断给定文件系统与挂载点是否属于虚拟或临时挂载
  static bool _isVirtualFilesystem(String filesystem, String mountPoint) {
    final String fs = filesystem.trim().toLowerCase();
    const Set<String> virtualFs = <String>{
      'tmpfs',
      'devtmpfs',
      'udev',
      'overlay',
      'overlay2',
      'squashfs',
      'efivarfs',
      'cgroup',
      'cgroup2',
      'shm',
      'none',
      'ramfs',
      'devpts',
      'proc',
      'sysfs',
      'mqueue',
      'hugetlbfs',
      'fuse.lxcfs',
      'nsfs',
    };
    if (virtualFs.contains(fs) || fs.startsWith('tmpfs')) {
      return true;
    }

    if (mountPoint == '/dev' ||
        mountPoint.startsWith('/dev/') ||
        mountPoint.startsWith('/proc') ||
        mountPoint.startsWith('/sys') ||
        mountPoint.startsWith('/run') ||
        mountPoint.startsWith('/snap/') ||
        mountPoint.startsWith('/var/lib/docker/overlay2') ||
        mountPoint.startsWith('/var/lib/containerd/')) {
      return true;
    }

    return false;
  }

  /// 解析 `df -P -k` 输出为磁盘挂载点占用列表
  static List<DiskUsageInfo> parseDfOutput(String rawStdout) {
    final List<DiskUsageInfo> result = <DiskUsageInfo>[];
    final RegExp rowRegex = RegExp(
      r'^(\S+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)%\s+(.+)$',
    );

    // 逐行解析磁盘容量与挂载点
    for (final String rawLine in const LineSplitter().convert(rawStdout)) {
      final String line = rawLine.trim();
      if (line.isEmpty || line.startsWith('Filesystem')) {
        continue;
      }

      final RegExpMatch? match = rowRegex.firstMatch(line);
      if (match == null) {
        continue;
      }

      final String fs = match.group(1) ?? '';
      final int totalKb = int.tryParse(match.group(2) ?? '') ?? 0;
      final int usedKb = int.tryParse(match.group(3) ?? '') ?? 0;
      final int availKb = int.tryParse(match.group(4) ?? '') ?? 0;
      final int pct = int.tryParse(match.group(5) ?? '') ?? 0;
      final String mountPoint = (match.group(6) ?? '').trim();
      if (mountPoint.isEmpty) {
        continue;
      }

      result.add(
        DiskUsageInfo(
          filesystem: fs,
          mountPoint: mountPoint,
          totalBytes: totalKb * 1024,
          usedBytes: usedKb * 1024,
          availableBytes: availKb * 1024,
          usePercent: pct.clamp(0, 100),
          isVirtual: _isVirtualFilesystem(fs, mountPoint),
        ),
      );
    }

    // 物理磁盘优先、根挂载置顶，其余按挂载点路径排序
    result.sort((DiskUsageInfo a, DiskUsageInfo b) {
      if (a.isVirtual != b.isVirtual) {
        return a.isVirtual ? 1 : -1;
      }

      if (a.mountPoint == '/' && b.mountPoint != '/') {
        return -1;
      }

      if (b.mountPoint == '/' && a.mountPoint != '/') {
        return 1;
      }

      return a.mountPoint.compareTo(b.mountPoint);
    });
    return result;
  }

  /// 拉取远程主机磁盘分区占用列表
  static Future<List<DiskUsageInfo>> listDiskUsage({
    required TerminalSession session,
  }) async {
    final SshExecResult res = await RemoteSshExec.execCommand(
      session: session,
      command: listDiskUsageCommand,
      useSudo: false,
    );
    if (!res.isSuccess && res.stdoutText.trim().isEmpty) {
      throw StateError(res.errorSummary);
    }

    return parseDfOutput(res.stdoutText);
  }

  /// 解析 `du -x -k -d 1` 输出，过滤根路径自身并返回占空间最大的子目录列表
  static List<DirectoryUsageEntry> parseDuOutput(
    String rawStdout, {
    required String rootPath,
    int maxEntries = 10,
  }) {
    /// 去掉目录路径末尾多余斜杠以便准确比对根路径
    String normalizePath(String path) {
      final String trimmed = path.trim();
      if (trimmed.length > 1 && trimmed.endsWith('/')) {
        return trimmed.substring(0, trimmed.length - 1);
      }

      return trimmed;
    }

    final String normalizedRoot = normalizePath(rootPath);
    final RegExp rowRegex = RegExp(r'^(\d+)\s+(.+)$');
    final List<DirectoryUsageEntry> entries = <DirectoryUsageEntry>[];

    // 提取子目录容量并排除汇总根路径行
    for (final String rawLine in const LineSplitter().convert(rawStdout)) {
      final String line = rawLine.trim();
      if (line.isEmpty) {
        continue;
      }

      final RegExpMatch? match = rowRegex.firstMatch(line);
      if (match == null) {
        continue;
      }

      final int sizeKb = int.tryParse(match.group(1) ?? '') ?? 0;
      final String dirPath = normalizePath(match.group(2) ?? '');
      if (dirPath.isEmpty || dirPath == normalizedRoot) {
        continue;
      }

      entries.add(
        DirectoryUsageEntry(path: dirPath, sizeBytes: sizeKb * 1024),
      );
    }

    // 按占用空间降序截断至指定条数上限
    entries.sort(
      (DirectoryUsageEntry a, DirectoryUsageEntry b) =>
          b.sizeBytes.compareTo(a.sizeBytes),
    );
    if (entries.length > maxEntries) {
      return entries.sublist(0, maxEntries);
    }

    return entries;
  }

  /// 按需扫描指定挂载目录下占空间前 10 的一级子目录
  static Future<List<DirectoryUsageEntry>> scanTopDirectories({
    required TerminalSession session,
    required String mountPoint,
    bool useSudo = false,
  }) async {
    final SshExecResult res = await RemoteSshExec.execCommand(
      session: session,
      command: buildScanTopDirectoriesCommand(mountPoint),
      useSudo: useSudo,
      timeout: const Duration(seconds: 25),
    );
    if (!res.isSuccess && res.stdoutText.trim().isEmpty) {
      throw StateError(res.errorSummary);
    }

    return parseDuOutput(res.stdoutText, rootPath: mountPoint);
  }

  /// 拆分端点字符串中的监听地址与端口号（兼容 IPv4、IPv6 方括号与 `netstat` 三冒号格式）
  static ({String address, int port})? _splitEndpoint(String endpoint) {
    final int lastColon = endpoint.lastIndexOf(':');
    if (lastColon <= 0 || lastColon >= endpoint.length - 1) {
      return null;
    }

    final int? port = int.tryParse(endpoint.substring(lastColon + 1));
    if (port == null || port <= 0) {
      return null;
    }

    String addr = endpoint.substring(0, lastColon).trim();
    if (addr.startsWith('[') && addr.endsWith(']')) {
      addr = addr.substring(1, addr.length - 1);
    }

    final int zoneIndex = addr.indexOf('%');
    if (zoneIndex > 0) {
      addr = addr.substring(0, zoneIndex);
    }

    return (address: addr.isEmpty ? '*' : addr, port: port);
  }

  /// 解析 `ss -H -tulpn` 或 `netstat -tulpn` 输出为监听端口列表
  static List<ListeningPortInfo> parseListeningPortsOutput(String rawStdout) {
    final List<ListeningPortInfo> result = <ListeningPortInfo>[];
    final Set<String> seenKeys = <String>{};
    final RegExp ssProcRegex = RegExp(r'\("([^"]+)",pid=(\d+)');
    final RegExp netstatProcRegex = RegExp(r'(\d+)/([^\s,]+)');

    // 逐行识别 ss 或 netstat 格式并去重
    for (final String rawLine in const LineSplitter().convert(rawStdout)) {
      final String line = rawLine.trim();
      if (line.isEmpty ||
          line.startsWith('Netid') ||
          line.startsWith('Proto') ||
          line.startsWith('Active')) {
        continue;
      }

      final List<String> tokens = line.split(RegExp(r'\s+'));
      if (tokens.length < 5) {
        continue;
      }

      String proto = tokens[0].toLowerCase();
      if (!proto.startsWith('tcp') && !proto.startsWith('udp')) {
        continue;
      }

      String? localEndpoint;
      String processName = '';
      int? pid;

      final bool isNetstat = int.tryParse(tokens[1]) != null;
      if (isNetstat) {
        if (proto.startsWith('tcp') && !tokens.contains('LISTEN')) {
          continue;
        }

        localEndpoint = tokens[3];
        final String tail = tokens.sublist(4).join(' ');
        final RegExpMatch? procMatch = netstatProcRegex.firstMatch(tail);
        if (procMatch != null) {
          pid = int.tryParse(procMatch.group(1) ?? '');
          processName = (procMatch.group(2) ?? '').replaceAll(
            RegExp(r':$'),
            '',
          );
        }
      } else {
        if (tokens.length < 6) {
          continue;
        }

        final String state = tokens[1].toUpperCase();
        if (proto.startsWith('tcp') && state != 'LISTEN') {
          continue;
        }

        if (proto.startsWith('udp') && state != 'UNCONN' && state != 'LISTEN') {
          continue;
        }

        localEndpoint = tokens[4];
        final RegExpMatch? procMatch = ssProcRegex.firstMatch(line);
        if (procMatch != null) {
          processName = procMatch.group(1) ?? '';
          pid = int.tryParse(procMatch.group(2) ?? '');
        }
      }

      final ({String address, int port})? endpoint = _splitEndpoint(
        localEndpoint,
      );
      if (endpoint == null) {
        continue;
      }

      if (proto == 'tcp' && endpoint.address.contains(':')) {
        proto = 'tcp6';
      } else if (proto == 'udp' && endpoint.address.contains(':')) {
        proto = 'udp6';
      }

      final String dedupKey =
          '$proto|${endpoint.address}|${endpoint.port}|${pid ?? ''}';
      if (!seenKeys.add(dedupKey)) {
        continue;
      }

      result.add(
        ListeningPortInfo(
          protocol: proto,
          localAddress: endpoint.address,
          port: endpoint.port,
          processName: processName,
          pid: pid,
        ),
      );
    }

    // 按端口号、协议、监听地址升序排列
    result.sort((ListeningPortInfo a, ListeningPortInfo b) {
      final int byPort = a.port.compareTo(b.port);
      if (byPort != 0) {
        return byPort;
      }

      final int byProto = a.protocol.compareTo(b.protocol);
      if (byProto != 0) {
        return byProto;
      }

      return a.localAddress.compareTo(b.localAddress);
    });
    return result;
  }

  /// 拉取远程主机当前监听的 TCP/UDP 端口列表（优先 `ss`，缺失时回退 `netstat`）
  static Future<List<ListeningPortInfo>> listListeningPorts({
    required TerminalSession session,
    bool useSudo = false,
  }) async {
    final SshExecResult res = await RemoteSshExec.execCommand(
      session: session,
      command: listListeningPortsCommand,
      useSudo: useSudo,
    );
    if (!res.isSuccess && res.stdoutText.trim().isEmpty) {
      throw StateError(res.errorSummary);
    }

    return parseListeningPortsOutput(res.stdoutText);
  }

  /// 从完整命令行文本中提取简短进程名
  static String _extractShortCommand(String rawArgs) {
    final String trimmed = rawArgs.trim();
    if (trimmed.isEmpty) {
      return '';
    }

    final String firstToken = trimmed.split(RegExp(r'\s+')).first;
    if (firstToken.startsWith('[')) {
      return firstToken;
    }

    final String cleanToken = firstToken.replaceAll(RegExp(r':$'), '');
    final int slashIdx = cleanToken.lastIndexOf('/');
    if (slashIdx >= 0 && slashIdx < cleanToken.length - 1) {
      return cleanToken.substring(slashIdx + 1);
    }

    return cleanToken;
  }

  /// 解析 `ps -eo pid=,user=,%cpu=,%mem=,rss=,args=` 输出为进程列表
  static List<ProcessInfo> parsePsOutput(String rawStdout) {
    final List<ProcessInfo> result = <ProcessInfo>[];
    final RegExp rowRegex = RegExp(
      r'^(\d+)\s+(\S+)\s+([\d.]+)\s+([\d.]+)\s+(\d+)\s+(.+)$',
    );

    for (final String rawLine in const LineSplitter().convert(rawStdout)) {
      final String line = rawLine.trim();
      if (line.isEmpty) {
        continue;
      }

      final RegExpMatch? match = rowRegex.firstMatch(line);
      if (match == null) {
        continue;
      }

      final int pid = int.tryParse(match.group(1) ?? '') ?? 0;
      final String user = match.group(2) ?? '';
      final double cpu = double.tryParse(match.group(3) ?? '') ?? 0;
      final double mem = double.tryParse(match.group(4) ?? '') ?? 0;
      final int rssKb = int.tryParse(match.group(5) ?? '') ?? 0;
      final String args = (match.group(6) ?? '').trim();
      if (pid <= 0 || args.isEmpty) {
        continue;
      }

      result.add(
        ProcessInfo(
          pid: pid,
          user: user,
          cpuPercent: cpu,
          memPercent: mem,
          rssBytes: rssKb * 1024,
          command: _extractShortCommand(args),
          args: args,
        ),
      );
    }

    return result;
  }

  /// 拉取远程主机当前运行进程列表
  static Future<List<ProcessInfo>> listProcesses({
    required TerminalSession session,
  }) async {
    final SshExecResult res = await RemoteSshExec.execCommand(
      session: session,
      command: listProcessesCommand,
      useSudo: false,
    );
    if (!res.isSuccess && res.stdoutText.trim().isEmpty) {
      throw StateError(res.errorSummary);
    }

    return parsePsOutput(res.stdoutText);
  }

  /// 向远程指定 PID 进程发送终止信号（默认 `SIGTERM`，[force] 为真时发送 `SIGKILL`）
  ///
  /// 拒绝终止 `PID <= 1` 的内核与初始化进程。
  static Future<void> killProcess({
    required TerminalSession session,
    required int pid,
    bool force = false,
    bool useSudo = false,
  }) async {
    if (pid <= 1) {
      throw ArgumentError.value(pid, 'pid', 'Cannot terminate init process');
    }

    final String signal = force ? 'KILL' : 'TERM';
    final SshExecResult res = await RemoteSshExec.execCommand(
      session: session,
      command: 'kill -s $signal $pid',
      useSudo: useSudo,
      timeout: const Duration(seconds: 10),
    );
    if (!res.isSuccess) {
      throw StateError(res.errorSummary);
    }

    AppLogger.info(
      modulePath: 'features/terminal/data',
      className: 'RemoteSystemService',
      methodName: 'killProcess',
      message: 'Sent termination signal to remote process.',
      params: <String, Object?>{'pid': pid, 'signal': signal},
    );
  }
}
