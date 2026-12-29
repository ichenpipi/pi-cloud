import 'dart:io';

/// 在线网络诊断站点直达链接构造与主机名清洗工具
final class OnlineToolUrls {
  /// 禁止实例化
  OnlineToolUrls._();

  /// Net.Coffee IP 综合检测默认地址
  static const String ipNetCoffeeUrl = 'https://ip.net.coffee/';

  /// Ping.pe 全球 TCP 端口测通默认地址
  static const String tcpPingPeHomeUrl = 'https://tcp.ping.pe/';

  /// Ping.pe 全球 ICMP/MTR 测通默认地址
  static const String pingPeHomeUrl = 'https://ping.pe/';

  /// ITDog 国内多线 Ping 测通默认地址
  static const String itDogPingHomeUrl = 'https://www.itdog.cn/ping/';

  /// DNSChecker 全球 DNS 传播查询默认地址
  static const String dnsCheckerHomeUrl = 'https://dnschecker.org/';

  /// Cloudflare 网络测速默认地址
  static const String cloudflareSpeedUrl = 'https://speed.cloudflare.com/';

  /// BGP.tools 路由与 ASN 查询默认地址
  static const String bgpToolsHomeUrl = 'https://bgp.tools/';

  /// Check-Host 全球多节点综合检测默认地址
  static const String checkHostHomeUrl = 'https://check-host.net/';

  /// HTTP3Check HTTP/3 与 QUIC 支持检测默认地址
  static const String http3CheckHomeUrl = 'https://http3check.net/';

  /// TestIPv6.cn IPv6 双栈连通性与延迟自检默认地址
  static const String testIpv6CnUrl = 'https://testipv6.cn/';

  /// IPLeak.net DNS 与 WebRTC 出口泄露检测默认地址
  static const String ipLeakNetUrl = 'https://ipleak.net/';

  /// 构造 `tcp.ping.pe`（IPv4/域名）或 `tcp6.ping.pe`（IPv6）直达探测地址
  ///
  /// 主机为空时返回默认首页地址；端口有效（`1..65535`）时自动拼接 `:port`。
  static String buildTcpPingPeUrl({required String host, int? port}) {
    final String cleanHost = normalizeHostInput(host);
    if (cleanHost.isEmpty) {
      return tcpPingPeHomeUrl;
    }

    final bool hasValidPort = port != null && port >= 1 && port <= 65535;
    if (cleanHost.contains(':')) {
      return hasValidPort
          ? 'https://tcp6.ping.pe/[$cleanHost]:$port'
          : 'https://tcp6.ping.pe/[$cleanHost]';
    }

    return hasValidPort
        ? 'https://tcp.ping.pe/$cleanHost:$port'
        : 'https://tcp.ping.pe/$cleanHost';
  }

  /// 构造 `ping.pe`（IPv4/域名）或 `ping6.ping.pe`（IPv6）直达测通地址
  static String buildPingPeUrl({required String host}) {
    final String cleanHost = normalizeHostInput(host);
    if (cleanHost.isEmpty) {
      return pingPeHomeUrl;
    }

    if (cleanHost.contains(':')) {
      return 'https://ping6.ping.pe/$cleanHost';
    }

    return 'https://ping.pe/$cleanHost';
  }

  /// 构造 ITDog 多线 Ping 直达地址（IPv6 自动路由至 `ping_ipv6` 路径）
  static String buildItDogPingUrl({required String host}) {
    final String cleanHost = normalizeHostInput(host);
    if (cleanHost.isEmpty) {
      return itDogPingHomeUrl;
    }

    if (cleanHost.contains(':')) {
      return 'https://www.itdog.cn/ping_ipv6/$cleanHost';
    }

    return 'https://www.itdog.cn/ping/$cleanHost';
  }

  /// 构造 DNSChecker 全球传播查询直达地址
  static String buildDnsCheckerUrl({
    required String host,
    String recordType = 'A',
  }) {
    final String cleanHost = normalizeHostInput(host);
    if (cleanHost.isEmpty) {
      return dnsCheckerHomeUrl;
    }

    final String normalizedType = recordType.trim().isEmpty
        ? 'A'
        : recordType.trim().toUpperCase();
    return 'https://dnschecker.org/#$normalizedType/$cleanHost';
  }

  /// 构造 BGP.tools 前缀或 ASN 直达查询地址
  ///
  /// 传入合法 IPv4/IPv6 地址时跳转 `/prefix/<ip>`，传入 `AS<数字>` 时跳转 `/as/<数字>`，
  /// 其余情况（如域名）返回首页以便站内搜索。
  static String buildBgpToolsUrl({required String host}) {
    final String cleanHost = normalizeHostInput(host);
    if (cleanHost.isEmpty) {
      return bgpToolsHomeUrl;
    }

    if (InternetAddress.tryParse(cleanHost) != null) {
      return 'https://bgp.tools/prefix/$cleanHost';
    }

    final RegExpMatch? asnMatch = RegExp(
      r'^as(\d+)$',
      caseSensitive: false,
    ).firstMatch(cleanHost);
    if (asnMatch != null) {
      return 'https://bgp.tools/as/${asnMatch.group(1)}';
    }

    return bgpToolsHomeUrl;
  }

  /// 构造 Check-Host 全球多节点 HTTP 检测直达地址
  ///
  /// 端口非默认 Web/SSH 端口（80/443/22）且合法时自动拼接 `:port`。
  static String buildCheckHostHttpUrl({required String host, int? port}) {
    final String cleanHost = normalizeHostInput(host);
    if (cleanHost.isEmpty) {
      return checkHostHomeUrl;
    }

    final bool appendPort =
        port != null &&
        port >= 1 &&
        port <= 65535 &&
        port != 80 &&
        port != 443 &&
        port != 22;
    final String target;
    if (appendPort) {
      target = cleanHost.contains(':')
          ? '[$cleanHost]:$port'
          : '$cleanHost:$port';
    } else {
      target = cleanHost;
    }

    return Uri.https('check-host.net', '/check-http', <String, String>{
      'host': target,
    }).toString();
  }

  /// 构造 HTTP3Check HTTP/3 与 QUIC 检测直达地址
  ///
  /// 端口非默认 443/80/22 且合法时附带 `port` 查询参数。
  static String buildHttp3CheckUrl({required String host, int? port}) {
    final String cleanHost = normalizeHostInput(host);
    if (cleanHost.isEmpty) {
      return http3CheckHomeUrl;
    }

    final Map<String, String> params = <String, String>{'host': cleanHost};
    if (port != null &&
        port >= 1 &&
        port <= 65535 &&
        port != 443 &&
        port != 80 &&
        port != 22) {
      params['port'] = '$port';
    }

    return Uri.https('http3check.net', '/', params).toString();
  }

  /// 去除域名尾部多余点号
  static String _stripTrailingDots(String value) {
    String result = value.trim();
    while (result.endsWith('.')) {
      result = result.substring(0, result.length - 1);
    }

    return result;
  }

  /// 解析用户输入的地址字符串，提取纯净主机名（自动剥离协议、用户信息、路径、查询、端口与尾点，兼容 IPv6）
  static String normalizeHostInput(String rawInput) {
    String candidate = rawInput.trim();
    if (candidate.isEmpty) {
      return '';
    }

    // 带协议前缀时优先用标准 Uri 解析，失败（如裸 IPv6 网址）则先剥离协议头
    if (candidate.contains('://')) {
      final Uri? parsed = Uri.tryParse(candidate);
      if (parsed != null && parsed.host.isNotEmpty) {
        return _stripTrailingDots(parsed.host);
      }

      candidate = candidate.replaceFirst(
        RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*://'),
        '',
      );
    }

    // 剥离路径、查询串、片段与用户信息段
    String authority = candidate.split(RegExp(r'[/?#]')).first.trim();
    final int atIndex = authority.lastIndexOf('@');
    if (atIndex >= 0) {
      authority = authority.substring(atIndex + 1).trim();
    }

    if (authority.isEmpty) {
      return '';
    }

    // 处理方括号包裹的 IPv6（含可选端口）
    if (authority.startsWith('[') && authority.contains(']')) {
      return _stripTrailingDots(
        authority.substring(1, authority.indexOf(']')),
      );
    }

    // 仅当存在单个冒号时按 host:port 剥离端口，避免误截裸 IPv6 地址末尾分段
    final int firstColon = authority.indexOf(':');
    final int lastColon = authority.lastIndexOf(':');
    if (firstColon > 0 && firstColon == lastColon) {
      final String maybePort = authority.substring(lastColon + 1);
      if (int.tryParse(maybePort) != null) {
        return _stripTrailingDots(authority.substring(0, lastColon));
      }
    }

    return _stripTrailingDots(
      authority.replaceAll('[', '').replaceAll(']', ''),
    );
  }
}
