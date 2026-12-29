import 'dart:async';
import 'dart:io';

import '../../../core/l10n/app_l10n.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/platform/network_info_channel.dart';

/// 本机网络接口分类枚举
enum LocalInterfaceType {
  /// 无线局域网接口（如 `wlan0`）
  wifi,

  /// 有线以太网或 USB 网卡接口（如 `eth0`、`rndis0`）
  ethernet,

  /// VPN 或隧道虚拟接口（如 `tun0`、`wg0`、`tailscale0`）
  vpn,

  /// 蜂窝移动网络接口（如 `rmnet*`、`ccmni*`）
  cellular,

  /// 本机回环接口（`lo`）
  loopback,

  /// 其他未归类接口
  other,
}

/// 本机网络接口的单个绑定 IP 地址信息
class LocalNetworkAddressInfo {
  /// 构造本机网络地址条目
  const LocalNetworkAddressInfo({
    required this.address,
    required this.isIpv6,
    required this.isPrivateIpv4,
    this.ipv4SubnetPrefix,
  });

  /// IP 地址文本（IPv4 或 IPv6）
  final String address;

  /// 是否为 IPv6 地址
  final bool isIpv6;

  /// 是否属于 RFC 1918 私有 IPv4 网段
  final bool isPrivateIpv4;

  /// 推断的 IPv4 `/24` 网段前缀（如 `192.168.1`），非 IPv4 地址时为 `null`
  final String? ipv4SubnetPrefix;
}

/// 局域网设备常见角色推断枚举
enum LanDeviceRole {
  /// 网段路由器或默认网关
  gateway,

  /// 当前运行本应用的设备自身
  self,

  /// 虚拟化管理平台主机（如开放 8006 端口）
  virtualization,

  /// NAS 或局域网文件存储设备（如开放 445、5000、5001 端口）
  nas,

  /// 开放 SSH 远程管理端口的服务器
  sshServer,

  /// 开放 RDP 或 VNC 远程桌面端口的主机
  remoteDesktop,

  /// 开放 HTTP/HTTPS 或管理后台 Web 端口的服务节点
  webService,

  /// 其他通用网络设备
  host,
}

/// 指定 `/24` 网段的网关与链路归属解析结果
class SubnetGatewayInfo {
  /// 构造网段网关解析结果
  const SubnetGatewayInfo({
    this.gatewayIp,
    this.isSystemDetected = false,
    this.dnsServers = const <String>[],
    this.interfaceInfo,
  });

  /// 解析出的网关 IPv4 地址，无可用网关时为 `null`
  final String? gatewayIp;

  /// 该网关地址是否来自操作系统路由表（`false` 表示基于 `.1` 启发式推断）
  final bool isSystemDetected;

  /// 所属网络接口配置的 DNS 服务器列表
  final List<String> dnsServers;

  /// 匹配该网段的本机活跃网络接口，手动输入未知网段时为 `null`
  final LocalNetworkInterfaceInfo? interfaceInfo;
}

/// 本机活跃网络接口摘要
class LocalNetworkInterfaceInfo {
  /// 构造本机网络接口信息
  const LocalNetworkInterfaceInfo({
    required this.name,
    required this.type,
    required this.addresses,
    this.ipv4Gateway,
    this.ipv6Gateway,
    this.dnsServers = const <String>[],
    this.isActiveDefault = false,
  });

  /// 系统接口名称（如 `wlan0`、`tun0`）
  final String name;

  /// 识别出的接口分类
  final LocalInterfaceType type;

  /// 接口当前绑定的地址列表
  final List<LocalNetworkAddressInfo> addresses;

  /// 系统路由表读取的默认 IPv4 网关地址，无可用值时为 `null`
  final String? ipv4Gateway;

  /// 系统路由表读取的默认 IPv6 网关地址，无可用值时为 `null`
  final String? ipv6Gateway;

  /// 该接口下发的 DNS 服务器列表
  final List<String> dnsServers;

  /// 是否为系统当前默认出网网络接口
  final bool isActiveDefault;
}

/// 局域网单个活跃设备的探测结果
class LanHostProbeResult {
  /// 构造局域网设备探测结果
  const LanHostProbeResult({
    required this.ip,
    required this.openPorts,
    required this.latencyMs,
    this.hostname = '',
    this.isSelf = false,
  });

  /// 设备 IPv4 地址
  final String ip;

  /// 探测到开放的 TCP 端口列表（已按升序排列）
  final List<int> openPorts;

  /// 最快成功握手的延迟（毫秒）
  final int latencyMs;

  /// 反向 DNS 解析出的主机名（不可用时为空字符串）
  final String hostname;

  /// 是否为当前本机自身的 IP 地址
  final bool isSelf;

  /// 返回更新主机名后的副本
  LanHostProbeResult copyWith({String? hostname}) {
    return LanHostProbeResult(
      ip: ip,
      openPorts: openPorts,
      latencyMs: latencyMs,
      hostname: hostname ?? this.hostname,
      isSelf: isSelf,
    );
  }
}

/// 上级路由链路中的单个跃点信息
///
/// 通过低 TTL 跨段探测发现位于本机默认网关上游的私网路由器或运营商 CGNAT 出口节点。
class UpstreamGatewayHop {
  /// 构造上级路由跃点信息
  const UpstreamGatewayHop({
    required this.hop,
    required this.ip,
    this.isCgnat = false,
    this.latencyMs,
    this.hostname = '',
    this.openPorts = const <int>[],
  });

  /// 相对本机的 TTL 跳数（从 `2` 开始递增）
  final int hop;

  /// 上级网关 IPv4 地址
  final String ip;

  /// 是否属于 `100.64.0.0/10` 运营商级 NAT（CGNAT）地址段
  final bool isCgnat;

  /// 探测该跃点时的往返耗时（毫秒），未测得时为 `null`
  final int? latencyMs;

  /// 反向 DNS 解析出的主机名（不可用时为空字符串）
  final String hostname;

  /// 在该上级路由上探测到开放的常见管理端口列表
  final List<int> openPorts;

  /// 返回更新延迟、主机名或开放端口后的副本
  UpstreamGatewayHop copyWith({
    int? latencyMs,
    String? hostname,
    List<int>? openPorts,
  }) {
    return UpstreamGatewayHop(
      hop: hop,
      ip: ip,
      isCgnat: isCgnat,
      latencyMs: latencyMs ?? this.latencyMs,
      hostname: hostname ?? this.hostname,
      openPorts: openPorts ?? this.openPorts,
    );
  }
}

/// 局域网扫描取消令牌
///
/// 供页面在用户主动停止扫描或离开页面时及时中止尚未执行的并发探测任务。
class LanScanCancellationToken {
  /// 构造初始未取消状态的令牌
  LanScanCancellationToken();

  /// 内部取消标记
  bool _cancelled = false;

  /// 当前是否已请求取消
  bool get isCancelled => _cancelled;

  /// 标记为已取消
  void cancel() {
    _cancelled = true;
  }
}

/// 本机网卡信息与局域网 `/24` 设备快查服务
final class LanScannerService {
  /// 禁止实例化
  LanScannerService._();

  /// 局域网设备快查默认探测端口集合（覆盖 SSH、HTTP/HTTPS、SMB、RDP、NAS、PVE 与常见面板）
  ///
  /// 默认不包含 53（DNS），避免跨网段扫描时被路由器强制 DNS 重定向或本机透明代理全局劫持产生大量假阳性；
  /// 用户仍可在端口编辑器中按需手动勾选 53，扫描器会自动检测并过滤被透明劫持的端口。
  static const List<int> defaultLanScanPorts = <int>[
    22,
    80,
    443,
    445,
    3000,
    3389,
    5000,
    5001,
    8006,
    8080,
    8443,
    9000,
  ];

  /// Web 管理与常见自建面板探测端口预设
  static const List<int> webManagePorts = <int>[
    80,
    443,
    3000,
    5000,
    5001,
    8000,
    8006,
    8080,
    8443,
    9000,
  ];

  /// 远程连接（SSH / RDP / VNC）探测端口预设
  static const List<int> remoteAccessPorts = <int>[22, 2222, 3389, 5900];

  /// 存储、媒体与智能家居常见探测端口预设
  static const List<int> storageMediaPorts = <int>[
    21,
    445,
    554,
    5000,
    5001,
    8096,
    8123,
    32400,
  ];

  /// 端口编辑器内置的常用速选端口目录（按端口号升序）
  static const List<int> quickTogglePortCatalog = <int>[
    21,
    22,
    53,
    80,
    443,
    445,
    554,
    631,
    2222,
    3000,
    3306,
    3389,
    5000,
    5001,
    5432,
    5900,
    6379,
    8000,
    8006,
    8080,
    8096,
    8123,
    8443,
    9000,
    9090,
    32400,
  ];

  /// 常见端口号对应的简短服务名称提示
  static const Map<int, String> _wellKnownPortLabels = <int, String>{
    21: 'FTP',
    22: 'SSH',
    53: 'DNS',
    80: 'HTTP',
    443: 'HTTPS',
    445: 'SMB',
    554: 'RTSP',
    631: 'IPP',
    2222: 'SSH',
    3000: 'Web',
    3306: 'MySQL',
    3389: 'RDP',
    5000: 'NAS',
    5001: 'NAS',
    5432: 'PG',
    5900: 'VNC',
    6379: 'Redis',
    8000: 'Web',
    8006: 'PVE',
    8080: 'HTTP',
    8096: 'Jellyfin',
    8123: 'HA',
    8443: 'HTTPS',
    9000: 'Panel',
    9090: 'Cockpit',
    32400: 'Plex',
  };

  /// 返回常见端口对应的简短服务标签，未知端口返回 `null`
  static String? wellKnownPortLabel(int port) {
    return _wellKnownPortLabels[port];
  }

  /// 按接口名称前缀识别本机网卡类型
  static LocalInterfaceType classifyInterfaceType(String interfaceName) {
    final String lower = interfaceName.trim().toLowerCase();
    if (lower == 'lo' || lower.startsWith('loopback')) {
      return LocalInterfaceType.loopback;
    }

    if (lower.startsWith('wlan') ||
        lower.startsWith('wifi') ||
        lower.startsWith('swlan') ||
        lower.startsWith('ap')) {
      return LocalInterfaceType.wifi;
    }

    if (lower.startsWith('tun') ||
        lower.startsWith('tap') ||
        lower.startsWith('wg') ||
        lower.startsWith('tailscale') ||
        lower.startsWith('utun') ||
        lower.startsWith('ppp') ||
        lower.startsWith('ipsec')) {
      return LocalInterfaceType.vpn;
    }

    if (lower.startsWith('rmnet') ||
        lower.startsWith('ccmni') ||
        lower.startsWith('pdp') ||
        lower.startsWith('wwan') ||
        lower.startsWith('cell') ||
        lower.startsWith('radio')) {
      return LocalInterfaceType.cellular;
    }

    if (lower.startsWith('eth') ||
        lower.startsWith('en') ||
        lower.startsWith('usb') ||
        lower.startsWith('rndis')) {
      return LocalInterfaceType.ethernet;
    }

    return LocalInterfaceType.other;
  }

  /// 解析 IPv4 字符串为 4 段整数，非法格式返回 `null`
  static List<int>? _parseIpv4Octets(String rawIp) {
    final List<String> parts = rawIp.trim().split('.');
    if (parts.length != 4) {
      return null;
    }

    final List<int> octets = <int>[];
    for (final String part in parts) {
      final int? value = int.tryParse(part);
      if (value == null || value < 0 || value > 255) {
        return null;
      }

      octets.add(value);
    }

    return octets;
  }

  /// 上级网关快速管理端口探测集合
  static const List<int> _upstreamAdminPorts = <int>[22, 80, 443, 8080, 8443];

  /// 判断给定 IPv4 地址是否属于 RFC 1918 私有局域网段（不含 CGNAT）
  static bool isRfc1918Ipv4(String ip) {
    final List<int>? octets = _parseIpv4Octets(ip);
    if (octets == null) {
      return false;
    }

    final int a = octets[0];
    final int b = octets[1];
    if (a == 10) {
      return true;
    }

    if (a == 172 && b >= 16 && b <= 31) {
      return true;
    }

    if (a == 192 && b == 168) {
      return true;
    }

    return false;
  }

  /// 判断给定 IPv4 地址是否属于 `100.64.0.0/10` 运营商级共享地址空间（CGNAT）
  static bool isCgnatIpv4(String ip) {
    final List<int>? octets = _parseIpv4Octets(ip);
    if (octets == null) {
      return false;
    }

    return octets[0] == 100 && octets[1] >= 64 && octets[1] <= 127;
  }

  /// 判断给定 IPv4 地址是否属于 RFC 1918 私有局域网或 CGNAT (`100.64.0.0/10`) 网段
  static bool isPrivateIpv4(String ip) {
    return isRfc1918Ipv4(ip) || isCgnatIpv4(ip);
  }

  /// 为上级路由 TTL 探测选择与当前局域网不重叠的 RFC 1918 探测目标地址
  ///
  /// 选用私网探测目标可自然绕过仅代理公网流量的 VPN 隧道，使探测包沿物理局域网默认网关逐跳外发。
  static String selectUpstreamProbeTarget(String localSubnetPrefix) {
    if (localSubnetPrefix.trim().startsWith('172.')) {
      return '192.168.254.254';
    }

    return '172.31.255.254';
  }

  /// 从 `ping` 命令标准输出与错误输出中提取跃点响应 IPv4 地址
  static String? parsePingHopIp(String stdoutText, String stderrText) {
    final String combined = '$stdoutText\n$stderrText';
    final RegExp fromLinePattern = RegExp(
      r'\bfrom\b[^\n]*?(\d{1,3}(?:\.\d{1,3}){3})',
      caseSensitive: false,
    );
    for (final RegExpMatch match in fromLinePattern.allMatches(combined)) {
      final String? candidate = match.group(1);
      if (candidate != null && _parseIpv4Octets(candidate) != null) {
        return candidate;
      }
    }

    return null;
  }

  /// 通过并行低 TTL 探测发现位于本机默认网关上游的私网路由器及首个 CGNAT 出口节点
  ///
  /// 仅当第 1 跳命中当前目标网段或默认网关时返回上游链路，避免将其他物理网卡的路由链误挂到当前网段；
  /// 同时对私网上级路由器并发快查常见管理端口与反向主机名。
  static Future<List<UpstreamGatewayHop>> discoverUpstreamGateways({
    required String localSubnetPrefix,
    String? localGatewayIp,
    int maxHops = 5,
  }) async {
    if (!Platform.isAndroid && !Platform.isLinux) {
      return const <UpstreamGatewayHop>[];
    }

    final String? normalizedSubnet = extractIpv4SubnetPrefix(localSubnetPrefix);
    if (normalizedSubnet == null) {
      return const <UpstreamGatewayHop>[];
    }

    // 定位系统 ping 可执行路径与不重叠的 RFC 1918 探测目标
    final String pingBinary = File('/system/bin/ping').existsSync()
        ? '/system/bin/ping'
        : 'ping';
    final String probeTarget = selectUpstreamProbeTarget(normalizedSubnet);
    final int hopLimit = maxHops.clamp(2, 6);

    /// 执行单跳 TTL ping 探测并返回响应 IP 与耗时
    Future<({int hop, String? ip, int? latencyMs})> probeHop(int ttl) async {
      final Stopwatch sw = Stopwatch()..start();
      try {
        final ProcessResult res = await Process.run(
          pingBinary,
          <String>['-c', '1', '-t', '$ttl', '-W', '1', probeTarget],
        ).timeout(const Duration(milliseconds: 1600));
        sw.stop();
        final String? hopIp = parsePingHopIp(
          res.stdout is String ? res.stdout as String : '',
          res.stderr is String ? res.stderr as String : '',
        );
        return (
          hop: ttl,
          ip: hopIp,
          latencyMs: hopIp != null ? sw.elapsedMilliseconds : null,
        );
      } catch (_) {
        return (hop: ttl, ip: null, latencyMs: null);
      }
    }

    // 并行发起 1..hopLimit 跳探测，缩短整体耗时至约 1 秒内
    final List<({int hop, String? ip, int? latencyMs})> rawHops =
        await Future.wait<({int hop, String? ip, int? latencyMs})>(
          List<Future<({int hop, String? ip, int? latencyMs})>>.generate(
            hopLimit,
            (int index) => probeHop(index + 1),
          ),
        );

    // 校验第 1 跳归属当前目标网段，防止在多网卡场景下把 Wi-Fi 上游链误挂到蜂窝/其他网段
    final String? hop1Ip = rawHops.isNotEmpty ? rawHops.first.ip : null;
    if (hop1Ip != null) {
      final bool matchesGateway =
          localGatewayIp != null && hop1Ip == localGatewayIp;
      final bool matchesSubnet =
          extractIpv4SubnetPrefix(hop1Ip) == normalizedSubnet;
      if (!matchesGateway && !matchesSubnet) {
        return const <UpstreamGatewayHop>[];
      }
    }

    // 提取位于默认网关之上的私网路由及首个 CGNAT 出口跳，遇公网或重复地址即止
    final List<UpstreamGatewayHop> candidates = <UpstreamGatewayHop>[];
    final Set<String> seenIps = <String>{
      if (localGatewayIp != null && localGatewayIp.isNotEmpty) localGatewayIp,
      ?hop1Ip,
    };

    for (final ({int hop, String? ip, int? latencyMs}) item in rawHops) {
      if (item.hop == 1) {
        continue;
      }

      final String? ip = item.ip;
      if (ip == null || ip == probeTarget) {
        continue;
      }

      if (!seenIps.add(ip)) {
        continue;
      }

      if (extractIpv4SubnetPrefix(ip) == normalizedSubnet) {
        continue;
      }

      if (isRfc1918Ipv4(ip)) {
        candidates.add(
          UpstreamGatewayHop(
            hop: item.hop,
            ip: ip,
            isCgnat: false,
            latencyMs: item.latencyMs,
          ),
        );
        continue;
      }

      if (isCgnatIpv4(ip)) {
        candidates.add(
          UpstreamGatewayHop(
            hop: item.hop,
            ip: ip,
            isCgnat: true,
            latencyMs: item.latencyMs,
          ),
        );
        break;
      }

      // 到达公网跃点后停止采集
      break;
    }

    if (candidates.isEmpty) {
      return const <UpstreamGatewayHop>[];
    }

    // 并发为非 CGNAT 的私网上级路由器补充常见管理端口与反向主机名
    final List<UpstreamGatewayHop> enriched =
        await Future.wait<UpstreamGatewayHop>(
          candidates.map((UpstreamGatewayHop hop) async {
            if (hop.isCgnat) {
              return hop;
            }

            final Future<LanHostProbeResult?> portFuture = _probeLanHost(
              ip: hop.ip,
              ports: _upstreamAdminPorts,
              connectTimeout: const Duration(milliseconds: 360),
              isSelf: false,
              cancellationToken: LanScanCancellationToken(),
            );
            final Future<String> hostFuture = resolveReverseHostname(
              hop.ip,
              timeout: const Duration(milliseconds: 500),
            );
            final LanHostProbeResult? probe = await portFuture;
            final String hostname = await hostFuture;
            return hop.copyWith(
              latencyMs: probe?.latencyMs ?? hop.latencyMs,
              hostname: hostname,
              openPorts: probe?.openPorts ?? const <int>[],
            );
          }),
        );

    AppLogger.info(
      modulePath: 'features/tools/services',
      className: 'LanScannerService',
      methodName: 'discoverUpstreamGateways',
      message: 'Discovered upstream gateway hops.',
      params: <String, Object?>{
        'subnet': '$normalizedSubnet.0/24',
        'count': enriched.length,
      },
    );

    return enriched;
  }

  /// 从完整 IPv4 或前三段输入中规范化提取 `/24` 网段前缀（如 `192.168.1`），非法时返回 `null`
  static String? extractIpv4SubnetPrefix(String rawInput) {
    final String trimmed = rawInput.trim().replaceFirst(RegExp(r'/\d+$'), '');
    if (trimmed.isEmpty) {
      return null;
    }

    final List<String> parts = trimmed.split('.');
    if (parts.length != 3 && parts.length != 4) {
      return null;
    }

    final List<int> prefixOctets = <int>[];
    for (int i = 0; i < 3; i += 1) {
      final int? value = int.tryParse(parts[i]);
      if (value == null || value < 0 || value > 255) {
        return null;
      }

      prefixOctets.add(value);
    }

    if (parts.length == 4) {
      final int? last = int.tryParse(parts[3]);
      if (last == null || last < 0 || last > 255) {
        return null;
      }
    }

    return '${prefixOctets[0]}.${prefixOctets[1]}.${prefixOctets[2]}';
  }

  /// 解析逗号或空白分隔的端口文本列表，返回去重保序的有效端口（`1..65535`）
  static List<int> parsePortList(String rawInput) {
    final List<int> ports = <int>[];
    final Set<int> seen = <int>{};
    for (final String token in rawInput.split(RegExp(r'[\s,，;]+'))) {
      final String trimmed = token.trim();
      if (trimmed.isEmpty) {
        continue;
      }

      final int? port = int.tryParse(trimmed);
      if (port == null || port < 1 || port > 65535) {
        continue;
      }

      if (seen.add(port)) {
        ports.add(port);
      }
    }

    return ports;
  }

  /// 获取接口类型的展示排序权重（优先展示 Wi-Fi、以太网与 VPN）
  static int _interfaceTypeSortOrder(LocalInterfaceType type) {
    switch (type) {
      case LocalInterfaceType.wifi:
        return 0;
      case LocalInterfaceType.ethernet:
        return 1;
      case LocalInterfaceType.vpn:
        return 2;
      case LocalInterfaceType.cellular:
        return 3;
      case LocalInterfaceType.other:
        return 4;
      case LocalInterfaceType.loopback:
        return 5;
    }
  }

  /// 常见 Web 管理与 HTTP/HTTPS 端口集合（用于推断设备角色）
  static const Set<int> _webRoleHintPorts = <int>{
    80,
    443,
    3000,
    5000,
    5001,
    8000,
    8006,
    8080,
    8443,
    9000,
  };

  /// 根据开放端口与地址标记推断局域网设备的通用运维角色
  static LanDeviceRole inferDeviceRole(
    LanHostProbeResult host, {
    String? gatewayIp,
  }) {
    if (host.isSelf) {
      return LanDeviceRole.self;
    }

    if (gatewayIp != null && gatewayIp.isNotEmpty && host.ip == gatewayIp) {
      return LanDeviceRole.gateway;
    }

    if (host.openPorts.contains(8006)) {
      return LanDeviceRole.virtualization;
    }

    if (host.openPorts.any(
      (int port) => port == 445 || port == 5000 || port == 5001,
    )) {
      return LanDeviceRole.nas;
    }

    if (host.openPorts.any((int port) => port == 22 || port == 2222)) {
      return LanDeviceRole.sshServer;
    }

    if (host.openPorts.any((int port) => port == 3389 || port == 5900)) {
      return LanDeviceRole.remoteDesktop;
    }

    if (host.openPorts.any(_webRoleHintPorts.contains)) {
      return LanDeviceRole.webService;
    }

    return LanDeviceRole.host;
  }

  /// 解析指定 `/24` 网段对应的本机接口、默认网关与 DNS 信息
  ///
  /// 优先采用操作系统路由表上报的真实 IPv4 网关；若系统未提供且扫描结果中存在 `.1` 主机，
  /// 则将该地址标记为启发式网关。
  static SubnetGatewayInfo resolveSubnetGateway({
    required String subnetPrefix,
    required List<LocalNetworkInterfaceInfo> interfaces,
    required List<LanHostProbeResult> discoveredHosts,
  }) {
    // 查找绑定了目标 /24 网段私有地址的本机接口
    LocalNetworkInterfaceInfo? matchedInterface;
    for (final LocalNetworkInterfaceInfo iface in interfaces) {
      final bool hasSubnetAddress = iface.addresses.any(
        (LocalNetworkAddressInfo addr) =>
            !addr.isIpv6 && addr.ipv4SubnetPrefix == subnetPrefix,
      );
      if (hasSubnetAddress) {
        matchedInterface = iface;
        break;
      }
    }

    // 优先使用匹配接口的系统真实 IPv4 网关
    final String? matchedGateway = matchedInterface?.ipv4Gateway;
    if (matchedGateway != null && matchedGateway.isNotEmpty) {
      return SubnetGatewayInfo(
        gatewayIp: matchedGateway,
        isSystemDetected: true,
        dnsServers: matchedInterface!.dnsServers,
        interfaceInfo: matchedInterface,
      );
    }

    // 其次检查其他接口是否存在归属于同一 /24 网段的系统网关
    for (final LocalNetworkInterfaceInfo iface in interfaces) {
      final String? candidateGateway = iface.ipv4Gateway;
      if (candidateGateway != null &&
          extractIpv4SubnetPrefix(candidateGateway) == subnetPrefix) {
        return SubnetGatewayInfo(
          gatewayIp: candidateGateway,
          isSystemDetected: true,
          dnsServers: matchedInterface?.dnsServers.isNotEmpty == true
              ? matchedInterface!.dnsServers
              : iface.dnsServers,
          interfaceInfo: matchedInterface ?? iface,
        );
      }
    }

    // 系统未上报网关时，若扫描结果命中 `.1` 地址则回退为启发式网关标记
    final String heuristicGateway = '$subnetPrefix.1';
    final bool hasHeuristicHost = discoveredHosts.any(
      (LanHostProbeResult host) => host.ip == heuristicGateway,
    );
    if (hasHeuristicHost) {
      return SubnetGatewayInfo(
        gatewayIp: heuristicGateway,
        isSystemDetected: false,
        dnsServers: matchedInterface?.dnsServers ?? const <String>[],
        interfaceInfo: matchedInterface,
      );
    }

    return SubnetGatewayInfo(
      dnsServers: matchedInterface?.dnsServers ?? const <String>[],
      interfaceInfo: matchedInterface,
    );
  }

  /// 枚举当前设备活跃的网络接口与绑定地址
  static Future<List<LocalNetworkInterfaceInfo>> listLocalNetworkInterfaces({
    bool includeLinkLocal = false,
  }) async {
    // 并行读取系统网卡地址与 Android 原生默认网关、DNS 信息
    final Future<List<NetworkInterface>> rawInterfacesFuture =
        NetworkInterface.list(
          includeLoopback: false,
          includeLinkLocal: includeLinkLocal,
          type: InternetAddressType.any,
        );
    final Future<Map<String, NativeInterfaceLinkInfo>> linkDetailsFuture =
        NetworkInfoChannel.getLinkDetails();
    final List<NetworkInterface> rawInterfaces = await rawInterfacesFuture;
    final Map<String, NativeInterfaceLinkInfo> linkDetails =
        await linkDetailsFuture;

    // 整理各网卡地址列表并合并原生网关与 DNS 元数据
    final List<LocalNetworkInterfaceInfo> result = <LocalNetworkInterfaceInfo>[];
    for (final NetworkInterface iface in rawInterfaces) {
      if (iface.addresses.isEmpty) {
        continue;
      }

      final List<LocalNetworkAddressInfo> addresses =
          <LocalNetworkAddressInfo>[];
      for (final InternetAddress addr in iface.addresses) {
        final bool isIpv6 = addr.type == InternetAddressType.IPv6;
        final String cleanAddr = addr.address.split('%').first;
        final bool privateIpv4 = !isIpv6 && isPrivateIpv4(cleanAddr);
        final String? prefix = !isIpv6
            ? extractIpv4SubnetPrefix(cleanAddr)
            : null;
        addresses.add(
          LocalNetworkAddressInfo(
            address: cleanAddr,
            isIpv6: isIpv6,
            isPrivateIpv4: privateIpv4,
            ipv4SubnetPrefix: prefix,
          ),
        );
      }

      // 同一接口内优先显示 IPv4 地址
      addresses.sort((LocalNetworkAddressInfo a, LocalNetworkAddressInfo b) {
        if (a.isIpv6 != b.isIpv6) {
          return a.isIpv6 ? 1 : -1;
        }

        return a.address.compareTo(b.address);
      });

      final NativeInterfaceLinkInfo? nativeLink = linkDetails[iface.name];
      result.add(
        LocalNetworkInterfaceInfo(
          name: iface.name,
          type: classifyInterfaceType(iface.name),
          addresses: addresses,
          ipv4Gateway: nativeLink?.ipv4Gateway,
          ipv6Gateway: nativeLink?.ipv6Gateway,
          dnsServers: nativeLink?.dnsServers ?? const <String>[],
          isActiveDefault: nativeLink?.isActiveDefault ?? false,
        ),
      );
    }

    // 按接口分类优先、同类内默认出网接口优先排序
    result.sort((LocalNetworkInterfaceInfo a, LocalNetworkInterfaceInfo b) {
      final int byType = _interfaceTypeSortOrder(
        a.type,
      ).compareTo(_interfaceTypeSortOrder(b.type));
      if (byType != 0) {
        return byType;
      }

      if (a.isActiveDefault != b.isActiveDefault) {
        return a.isActiveDefault ? -1 : 1;
      }

      return a.name.compareTo(b.name);
    });

    return result;
  }

  /// 探测单个局域网主机在指定端口集合上的开放状态
  static Future<LanHostProbeResult?> _probeLanHost({
    required String ip,
    required List<int> ports,
    required Duration connectTimeout,
    required bool isSelf,
    required LanScanCancellationToken cancellationToken,
  }) async {
    if (cancellationToken.isCancelled) {
      return null;
    }

    final List<int> openPorts = <int>[];
    int? bestLatencyMs;

    await Future.wait<void>(
      ports.map((int port) async {
        if (cancellationToken.isCancelled) {
          return;
        }

        final Stopwatch sw = Stopwatch()..start();
        try {
          final Socket socket = await Socket.connect(
            ip,
            port,
            timeout: connectTimeout,
          );
          sw.stop();
          socket.destroy();
          openPorts.add(port);
          final int elapsed = sw.elapsedMilliseconds;
          if (bestLatencyMs == null || elapsed < bestLatencyMs!) {
            bestLatencyMs = elapsed;
          }
        } catch (_) {
          // 未开放或超时静默跳过
        }
      }),
    );

    if (openPorts.isEmpty || cancellationToken.isCancelled) {
      return null;
    }

    openPorts.sort();
    return LanHostProbeResult(
      ip: ip,
      openPorts: openPorts,
      latencyMs: bestLatencyMs ?? 0,
      isSelf: isSelf,
    );
  }

  /// 对指定 IPv4 地址尽力执行反向 DNS 解析，失败或超时返回空字符串
  static Future<String> resolveReverseHostname(
    String ip, {
    Duration timeout = const Duration(milliseconds: 800),
  }) async {
    final InternetAddress? parsed = InternetAddress.tryParse(ip);
    if (parsed == null) {
      return '';
    }

    try {
      final InternetAddress reversed = await parsed.reverse().timeout(timeout);
      final String host = reversed.host.trim();
      if (host.isEmpty || host == ip) {
        return '';
      }

      return host;
    } catch (_) {
      return '';
    }
  }

  /// 透明代理或路由劫持检测用的网段内高段位采样主机号列表
  static const List<int> _hijackSubnetSampleOctets = <int>[
    233,
    239,
    245,
    251,
    253,
    247,
    241,
    237,
  ];

  /// 透明劫持判定所需的网段内采样命中数下限（5 个采样点中至少命中 4 个）
  static const int _hijackSampleConfirmThreshold = 4;

  /// 为指定目标网段挑选两枚不冲突的网段外 RFC 1918 哨兵地址
  ///
  /// 优先与目标网段处于同一私有地址块（如同属 `192.168.0.0/16`），确保哨兵流量经过与目标网段一致的
  /// 路由与代理分流策略，同时排除目标网段及本机活跃接口所在 `/24` 网段。
  static List<String> selectHijackCanaryIps({
    required String subnetPrefix,
    Set<String> localIps = const <String>{},
  }) {
    final Set<String> excludedPrefixes = <String>{subnetPrefix};
    for (final String ip in localIps) {
      final String? localPrefix = extractIpv4SubnetPrefix(ip);
      if (localPrefix != null) {
        excludedPrefixes.add(localPrefix);
      }
    }

    final List<String> candidatePrefixes;
    if (subnetPrefix.startsWith('192.168.')) {
      candidatePrefixes = const <String>[
        '192.168.254',
        '192.168.253',
        '192.168.252',
        '192.168.251',
      ];
    } else if (subnetPrefix.startsWith('10.')) {
      candidatePrefixes = const <String>[
        '10.255.254',
        '10.255.253',
        '10.255.252',
        '10.255.251',
      ];
    } else {
      candidatePrefixes = const <String>[
        '172.31.254',
        '172.31.253',
        '172.31.252',
        '172.31.251',
      ];
    }

    final List<String> canaries = <String>[];
    for (final String prefix in candidatePrefixes) {
      if (excludedPrefixes.contains(prefix)) {
        continue;
      }

      canaries.add('$prefix.253');
      if (canaries.length == 2) {
        break;
      }
    }

    // 极端情况下所有同段候选均与本机网卡冲突时，补充另一私网段地址兜底
    if (canaries.length < 2) {
      for (final String fallback in const <String>[
        '172.31.254.253',
        '172.31.253.253',
      ]) {
        if (!canaries.contains(fallback)) {
          canaries.add(fallback);
        }

        if (canaries.length == 2) {
          break;
        }
      }
    }

    return canaries;
  }

  /// 为目标 `/24` 网段挑选 5 个避开本机地址的高段位采样 IP
  static List<String> selectSubnetHijackSampleIps({
    required String subnetPrefix,
    Set<String> localIps = const <String>{},
  }) {
    final List<String> samples = <String>[];
    for (final int octet in _hijackSubnetSampleOctets) {
      final String candidateIp = '$subnetPrefix.$octet';
      if (localIps.contains(candidateIp)) {
        continue;
      }

      samples.add(candidateIp);
      if (samples.length == 5) {
        break;
      }
    }

    return samples;
  }

  /// 执行单个 IP 与端口的轻量 TCP 连通性探针
  static Future<bool> _probeSingleTcpPort({
    required String ip,
    required int port,
    required Duration connectTimeout,
    required LanScanCancellationToken cancellationToken,
  }) async {
    if (cancellationToken.isCancelled) {
      return false;
    }

    try {
      final Socket socket = await Socket.connect(
        ip,
        port,
        timeout: connectTimeout,
      );
      socket.destroy();
      return !cancellationToken.isCancelled;
    } catch (_) {
      return false;
    }
  }

  /// 检测在扫描目标 `/24` 网段时疑似被路由器或透明代理全局劫持的 TCP 端口
  ///
  /// 采用双阶段验证以消除误杀：
  /// 1. 并发探测两枚网段外未分配 RFC 1918 哨兵地址，仅当某端口在两枚哨兵上均完成 TCP 握手时列为可疑；
  /// 2. 仅对可疑端口抽样探测目标 `/24` 内 5 个高段位地址，命中不少于 4 个时确认为该网段透明劫持。
  static Future<List<int>> detectTransparentlyHijackedPorts({
    required String subnetPrefix,
    required List<int> ports,
    Set<String> localIps = const <String>{},
    Duration connectTimeout = const Duration(milliseconds: 320),
    LanScanCancellationToken? cancellationToken,
  }) async {
    final LanScanCancellationToken token =
        cancellationToken ?? LanScanCancellationToken();
    if (ports.isEmpty || token.isCancelled) {
      return const <int>[];
    }

    // 阶段一：并发探测两枚网段外哨兵，正常网络在此阶段直接返回空列表
    final List<String> canaries = selectHijackCanaryIps(
      subnetPrefix: subnetPrefix,
      localIps: localIps,
    );
    final List<int> suspectPorts = <int>[];
    await Future.wait<void>(
      ports.map((int port) async {
        final List<bool> canaryHits = await Future.wait<bool>(
          canaries.map(
            (String ip) => _probeSingleTcpPort(
              ip: ip,
              port: port,
              connectTimeout: connectTimeout,
              cancellationToken: token,
            ),
          ),
        );
        if (!token.isCancelled &&
            canaryHits.length == canaries.length &&
            canaryHits.every((bool hit) => hit)) {
          suspectPorts.add(port);
        }
      }),
    );

    if (suspectPorts.isEmpty || token.isCancelled) {
      return const <int>[];
    }

    // 阶段二：对可疑端口在目标网段内抽样确认，避免影响直连二层网段上的真实服务（如网关 DNS）
    final List<String> sampleIps = selectSubnetHijackSampleIps(
      subnetPrefix: subnetPrefix,
      localIps: localIps,
    );
    final List<int> hijackedPorts = <int>[];
    await Future.wait<void>(
      suspectPorts.map((int port) async {
        final List<bool> sampleHits = await Future.wait<bool>(
          sampleIps.map(
            (String ip) => _probeSingleTcpPort(
              ip: ip,
              port: port,
              connectTimeout: connectTimeout,
              cancellationToken: token,
            ),
          ),
        );
        final int hitCount = sampleHits.where((bool hit) => hit).length;
        if (!token.isCancelled && hitCount >= _hijackSampleConfirmThreshold) {
          hijackedPorts.add(port);
        }
      }),
    );

    hijackedPorts.sort();
    return hijackedPorts;
  }

  /// 扫描指定 IPv4 `/24` 网段（`.1..254`）上开放目标端口的局域网设备
  ///
  /// 扫描前先执行轻量透明劫持检测并自动过滤被路由或代理全局劫持的端口（如被重定向的 TCP 53），
  /// 再通过限流并发工作协程执行 TCP 握手探测，支持实时进度回调、发现即回调以及中途取消。
  static Future<List<LanHostProbeResult>> scanLanSubnet({
    required String subnetPrefix,
    required List<int> ports,
    Set<String> localIps = const <String>{},
    int concurrency = 32,
    Duration connectTimeout = const Duration(milliseconds: 380),
    LanScanCancellationToken? cancellationToken,
    void Function(int scanned, int total)? onProgress,
    void Function(LanHostProbeResult host)? onHostFound,
    void Function(List<int> hijackedPorts)? onHijackedPortsFiltered,
  }) async {
    // 校验 /24 网段前缀与探测端口列表合法性
    final String? normalizedPrefix = extractIpv4SubnetPrefix(subnetPrefix);
    if (normalizedPrefix == null) {
      throw FormatException(AppL10n.current.toolsLanInvalidSubnet);
    }

    if (ports.isEmpty) {
      throw FormatException(AppL10n.current.toolsLanInvalidPorts);
    }

    // 初始化取消令牌并检测可能被路由器或透明代理劫持的假阳性端口
    final LanScanCancellationToken token =
        cancellationToken ?? LanScanCancellationToken();
    const int totalHosts = 254;
    final List<int> hijackedPorts = await detectTransparentlyHijackedPorts(
      subnetPrefix: normalizedPrefix,
      ports: ports,
      localIps: localIps,
      connectTimeout: connectTimeout < const Duration(milliseconds: 320)
          ? connectTimeout
          : const Duration(milliseconds: 320),
      cancellationToken: token,
    );
    if (token.isCancelled) {
      return const <LanHostProbeResult>[];
    }

    final Set<int> hijackedSet = hijackedPorts.toSet();
    final List<int> effectivePorts = ports
        .where((int port) => !hijackedSet.contains(port))
        .toList();
    if (hijackedPorts.isNotEmpty) {
      onHijackedPortsFiltered?.call(hijackedPorts);
      AppLogger.info(
        modulePath: 'features/tools/services',
        className: 'LanScannerService',
        methodName: 'scanLanSubnet',
        message: 'Filtered transparently hijacked TCP ports before LAN scan.',
        params: <String, Object?>{
          'subnet': '$normalizedPrefix.0/24',
          'hijackedPorts': hijackedPorts.join(','),
        },
      );
    }

    if (effectivePorts.isEmpty) {
      onProgress?.call(totalHosts, totalHosts);
      return const <LanHostProbeResult>[];
    }

    // 按实际有效端口数动态计算并发协程上限（约束总在途 Socket 数）
    const int maxConcurrentSockets = 384;
    final int safeMaxWorkers = (maxConcurrentSockets ~/ effectivePorts.length)
        .clamp(6, 64);
    final int workerCount = concurrency.clamp(1, safeMaxWorkers);
    final List<LanHostProbeResult> found = <LanHostProbeResult>[];
    int nextHostOctet = 1;
    int scannedCount = 0;

    /// 从共享游标循环领取下一个主机号并执行端口探测
    Future<void> worker() async {
      while (!token.isCancelled) {
        final int hostOctet = nextHostOctet;
        if (hostOctet > totalHosts) {
          return;
        }

        nextHostOctet += 1;
        final String targetIp = '$normalizedPrefix.$hostOctet';
        final LanHostProbeResult? result = await _probeLanHost(
          ip: targetIp,
          ports: effectivePorts,
          connectTimeout: connectTimeout,
          isSelf: localIps.contains(targetIp),
          cancellationToken: token,
        );

        scannedCount += 1;
        onProgress?.call(scannedCount, totalHosts);

        if (result != null && !token.isCancelled) {
          found.add(result);
          onHostFound?.call(result);
        }
      }
    }

    // 启动固定数量的并发协程并在结束后按末段 IP 升序整理结果
    await Future.wait<void>(
      List<Future<void>>.generate(workerCount, (_) => worker()),
    );

    found.sort((LanHostProbeResult a, LanHostProbeResult b) {
      final int aLast = int.tryParse(a.ip.split('.').last) ?? 0;
      final int bLast = int.tryParse(b.ip.split('.').last) ?? 0;
      return aLast.compareTo(bLast);
    });

    AppLogger.info(
      modulePath: 'features/tools/services',
      className: 'LanScannerService',
      methodName: 'scanLanSubnet',
      message: 'Finished LAN subnet scan.',
      params: <String, Object?>{
        'subnet': '$normalizedPrefix.0/24',
        'ports': ports.length,
        'scanned': scannedCount,
        'found': found.length,
        'cancelled': token.isCancelled,
      },
    );

    return found;
  }
}
