import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../core/logging/app_logger.dart';
import '../../core/utils/punycode_utils.dart';
import 'http_response_reader.dart';
import 'rdap_models.dart';

/// 域名 RDAP 引导解析状态枚举
enum RdapDomainBootstrapStatus {
  /// 已命中权威 RDAP 服务端点
  matched,

  /// IANA 引导表已确认当前顶级域未提供公开 RDAP 服务
  unsupportedTld,

  /// 引导表不可达且内置快表未命中，需降级尝试备用转发源
  unavailable,
}

/// 域名 RDAP 引导解析结果
class RdapDomainEndpointResolution {
  /// 构造域名 RDAP 引导解析结果
  const RdapDomainEndpointResolution({
    required this.status,
    this.uri,
  });

  /// 引导解析状态
  final RdapDomainBootstrapStatus status;

  /// 解析得到的权威 RDAP 查询地址（仅当 [status] 为 [RdapDomainBootstrapStatus.matched] 时非空）
  final Uri? uri;
}

/// IANA RDAP IP 网段 CIDR 引导规则
class RdapCidrBootstrapRule {
  /// 构造 IP 网段 CIDR 引导规则
  const RdapCidrBootstrapRule({
    required this.addressType,
    required this.networkBytes,
    required this.prefixLength,
    required this.baseUrl,
  });

  /// 规则适用的 IP 地址族（IPv4 或 IPv6）
  final InternetAddressType addressType;

  /// 网络前缀原始字节序列（IPv4 为 4 字节，IPv6 为 16 字节）
  final List<int> networkBytes;

  /// 前缀掩码位数（IPv4 为 `0..32`，IPv6 为 `0..128`）
  final int prefixLength;

  /// 规范化后的权威 RDAP 服务基础地址（以 `/` 结尾）
  final String baseUrl;
}

/// IANA RDAP ASN 编号区间引导规则
class RdapAsnBootstrapRule {
  /// 构造 ASN 编号区间引导规则
  const RdapAsnBootstrapRule({
    required this.startAsn,
    required this.endAsn,
    required this.baseUrl,
  });

  /// 区间起始 ASN（含）
  final int startAsn;

  /// 区间结束 ASN（含）
  final int endAsn;

  /// 规范化后的权威 RDAP 服务基础地址（以 `/` 结尾）
  final String baseUrl;
}

/// 带过期时间的进程内引导表缓存载体
class _TimedBootstrapCache<T> {
  /// 构造引导表缓存载体
  const _TimedBootstrapCache({
    required this.data,
    required this.fetchedAt,
  });

  /// 缓存的已解析引导数据
  final T data;

  /// 拉取完成时的本地时间戳
  final DateTime fetchedAt;

  /// 判断当前缓存是否仍在有效期内
  bool isFresh(Duration ttl) {
    return DateTime.now().difference(fetchedAt) < ttl;
  }
}

/// RFC 9224 IANA 官方 RDAP 引导解析与进程内缓存服务
///
/// 按需拉取并缓存 `data.iana.org` 官方 `dns`、`ipv4`、`ipv6` 与 `asn` 引导表，
/// 并内置高频主流顶级域权威地址快表，使常见查询一跳直达权威 RDAP 服务器。
final class RdapBootstrapService {
  /// 禁止实例化
  RdapBootstrapService._();

  /// IANA 官方引导表内存缓存有效期（24 小时）
  static const Duration _cacheTtl = Duration(hours: 24);

  /// 引导表 JSON 响应最大允许字节数（2 MB）
  static const int _maxBootstrapBytes = 2 * 1024 * 1024;

  /// 引导表域名引导地址
  static final Uri _dnsBootstrapUri = Uri.https(
    'data.iana.org',
    '/rdap/dns.json',
  );

  /// 引导表 IPv4 引导地址
  static final Uri _ipv4BootstrapUri = Uri.https(
    'data.iana.org',
    '/rdap/ipv4.json',
  );

  /// 引导表 IPv6 引导地址
  static final Uri _ipv6BootstrapUri = Uri.https(
    'data.iana.org',
    '/rdap/ipv6.json',
  );

  /// 引导表 ASN 引导地址
  static final Uri _asnBootstrapUri = Uri.https(
    'data.iana.org',
    '/rdap/asn.json',
  );

  /// 高频主流顶级域权威 RDAP 基础地址快表（均来自 IANA 官方 `dns.json`）
  static const Map<String, String> _builtInDomainRdapBases = <String, String>{
    'com': 'https://rdap.verisign.com/com/v1/',
    'net': 'https://rdap.verisign.com/net/v1/',
    'cc': 'https://tld-rdap.verisign.com/cc/v1/',
    'org': 'https://rdap.publicinterestregistry.org/rdap/',
    'app': 'https://pubapi.registry.google/rdap/',
    'dev': 'https://pubapi.registry.google/rdap/',
    'page': 'https://pubapi.registry.google/rdap/',
    'xyz': 'https://rdap.centralnic.com/xyz/',
    'top': 'https://rdap.zdnsgtld.com/top/',
    'info': 'https://rdap.identitydigital.services/rdap/',
    'ai': 'https://rdap.identitydigital.services/rdap/',
    'tv': 'https://rdap.nic.tv/',
    'uk': 'https://rdap.nominet.uk/uk/',
    'cloud': 'https://rdap.registry.cloud/rdap/',
  };

  /// 已缓存的域名顶级域到 RDAP 基础地址映射
  static _TimedBootstrapCache<Map<String, String>>? _dnsCache;

  /// 正在拉取中的域名引导表任务（并发复用）
  static Future<Map<String, String>?>? _inFlightDnsFetch;

  /// 已缓存的 IPv4 CIDR 引导规则列表
  static _TimedBootstrapCache<List<RdapCidrBootstrapRule>>? _ipv4Cache;

  /// 正在拉取中的 IPv4 引导表任务（并发复用）
  static Future<List<RdapCidrBootstrapRule>?>? _inFlightIpv4Fetch;

  /// 已缓存的 IPv6 CIDR 引导规则列表
  static _TimedBootstrapCache<List<RdapCidrBootstrapRule>>? _ipv6Cache;

  /// 正在拉取中的 IPv6 引导表任务（并发复用）
  static Future<List<RdapCidrBootstrapRule>?>? _inFlightIpv6Fetch;

  /// 已缓存的 ASN 区间引导规则列表
  static _TimedBootstrapCache<List<RdapAsnBootstrapRule>>? _asnCache;

  /// 正在拉取中的 ASN 引导表任务（并发复用）
  static Future<List<RdapAsnBootstrapRule>?>? _inFlightAsnFetch;

  /// 从 RFC 9224 服务 URL 候选列表中选出首选基础地址（优先 HTTPS，并补齐末尾 `/`）
  ///
  /// 若列表中无合法 `https://` 或 `http://` 地址，返回空字符串。
  static String selectPreferredBaseUrl(List<dynamic> rawUrls) {
    String fallbackHttp = '';

    // 优先选择 HTTPS 地址，记录首个可用 HTTP 地址作为回退
    for (final Object? entry in rawUrls) {
      if (entry is! String) {
        continue;
      }

      final String trimmed = entry.trim();
      final Uri? parsed = Uri.tryParse(trimmed);
      if (parsed == null || !parsed.hasAuthority || parsed.host.isEmpty) {
        continue;
      }

      if (parsed.scheme == 'https') {
        return trimmed.endsWith('/') ? trimmed : '$trimmed/';
      }

      if (parsed.scheme == 'http' && fallbackHttp.isEmpty) {
        fallbackHttp = trimmed.endsWith('/') ? trimmed : '$trimmed/';
      }
    }

    return fallbackHttp;
  }

  /// 基于权威 RDAP 基础地址构造域名、IP 或 ASN 查询 URI
  ///
  /// 域名自动转换为 Punycode ASCII 编码；IPv6 地址保留原始冒号以兼容各 RIR 路由解析。
  static Uri buildEntityLookupUri({
    required String baseUrl,
    required RdapQueryType type,
    required String target,
  }) {
    final String trimmedBase = baseUrl.trim();
    final String normalizedBase = trimmedBase.endsWith('/')
        ? trimmedBase
        : '$trimmedBase/';

    // 按实体类型拼接对应 RFC 7482 路径段
    switch (type) {
      case RdapQueryType.domain:
        final String asciiDomain = PunycodeUtils.domainToAscii(
          target,
        ).toLowerCase();
        return Uri.parse(
          '${normalizedBase}domain/${Uri.encodeComponent(asciiDomain)}',
        );
      case RdapQueryType.ip:
        return Uri.parse('${normalizedBase}ip/$target');
      case RdapQueryType.asn:
        return Uri.parse(
          '${normalizedBase}autnum/${Uri.encodeComponent(target)}',
        );
    }
  }

  /// 解析 IANA `dns.json` 引导响应体，返回小写顶级域到权威基础地址的映射表
  static Map<String, String> parseDnsBootstrapJson(String rawJson) {
    final Object? decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('IANA DNS bootstrap root must be an object');
    }

    final Object? rawServices = decoded['services'];
    if (rawServices is! List<dynamic>) {
      return const <String, String>{};
    }

    // 遍历 services 二维数组，提取每个顶级域对应的首选 RDAP 地址
    final Map<String, String> map = <String, String>{};
    for (final Object? service in rawServices) {
      if (service is! List<dynamic> || service.length < 2) {
        continue;
      }

      final Object? rawTlds = service[0];
      final Object? rawUrls = service[1];
      if (rawTlds is! List<dynamic> || rawUrls is! List<dynamic>) {
        continue;
      }

      final String baseUrl = selectPreferredBaseUrl(rawUrls);
      if (baseUrl.isEmpty) {
        continue;
      }

      for (final Object? rawTld in rawTlds) {
        if (rawTld is! String) {
          continue;
        }

        final String tld = rawTld.trim().toLowerCase();
        if (tld.isNotEmpty && !map.containsKey(tld)) {
          map[tld] = baseUrl;
        }
      }
    }

    return map;
  }

  /// 解析 IANA `ipv4.json` 或 `ipv6.json` 引导响应体为 CIDR 匹配规则列表
  static List<RdapCidrBootstrapRule> parseIpBootstrapJson(
    String rawJson, {
    required InternetAddressType addressType,
  }) {
    final Object? decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('IANA IP bootstrap root must be an object');
    }

    final Object? rawServices = decoded['services'];
    if (rawServices is! List<dynamic>) {
      return const <RdapCidrBootstrapRule>[];
    }

    // 确定目标地址族允许的最大前缀位数
    final int maxPrefixLength = addressType == InternetAddressType.IPv6
        ? 128
        : 32;
    final List<RdapCidrBootstrapRule> rules = <RdapCidrBootstrapRule>[];

    // 逐条解析 CIDR 前缀与首选 RIR 基础地址
    for (final Object? service in rawServices) {
      if (service is! List<dynamic> || service.length < 2) {
        continue;
      }

      final Object? rawPrefixes = service[0];
      final Object? rawUrls = service[1];
      if (rawPrefixes is! List<dynamic> || rawUrls is! List<dynamic>) {
        continue;
      }

      final String baseUrl = selectPreferredBaseUrl(rawUrls);
      if (baseUrl.isEmpty) {
        continue;
      }

      for (final Object? rawPrefix in rawPrefixes) {
        if (rawPrefix is! String) {
          continue;
        }

        final int slashIndex = rawPrefix.indexOf('/');
        if (slashIndex <= 0 || slashIndex >= rawPrefix.length - 1) {
          continue;
        }

        final String ipPart = rawPrefix.substring(0, slashIndex).trim();
        final String lenPart = rawPrefix.substring(slashIndex + 1).trim();
        final InternetAddress? parsedIp = InternetAddress.tryParse(ipPart);
        final int? prefixLength = int.tryParse(lenPart);
        if (parsedIp == null ||
            parsedIp.type != addressType ||
            prefixLength == null ||
            prefixLength < 0 ||
            prefixLength > maxPrefixLength) {
          continue;
        }

        rules.add(
          RdapCidrBootstrapRule(
            addressType: addressType,
            networkBytes: parsedIp.rawAddress,
            prefixLength: prefixLength,
            baseUrl: baseUrl,
          ),
        );
      }
    }

    return rules;
  }

  /// 按最长前缀匹配原则为给定 IP 地址查找权威 RDAP 基础地址
  ///
  /// 未命中任何规则时返回空字符串。
  static String matchIpBaseUrl(
    InternetAddress address,
    List<RdapCidrBootstrapRule> rules,
  ) {
    final List<int> targetBytes = address.rawAddress;
    String bestBaseUrl = '';
    int bestPrefixLength = -1;

    // 遍历同地址族规则并保留前缀位数最长的命中项
    for (final RdapCidrBootstrapRule rule in rules) {
      if (rule.addressType != address.type ||
          rule.networkBytes.length != targetBytes.length ||
          rule.prefixLength <= bestPrefixLength) {
        continue;
      }

      if (_matchesCidrPrefix(
        targetBytes: targetBytes,
        networkBytes: rule.networkBytes,
        prefixLength: rule.prefixLength,
      )) {
        bestPrefixLength = rule.prefixLength;
        bestBaseUrl = rule.baseUrl;
      }
    }

    return bestBaseUrl;
  }

  /// 解析 IANA `asn.json` 引导响应体为闭区间匹配规则列表
  static List<RdapAsnBootstrapRule> parseAsnBootstrapJson(String rawJson) {
    final Object? decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('IANA ASN bootstrap root must be an object');
    }

    final Object? rawServices = decoded['services'];
    if (rawServices is! List<dynamic>) {
      return const <RdapAsnBootstrapRule>[];
    }

    // 逐条解析单值 ASN 或 `start-end` 闭区间
    final List<RdapAsnBootstrapRule> rules = <RdapAsnBootstrapRule>[];
    for (final Object? service in rawServices) {
      if (service is! List<dynamic> || service.length < 2) {
        continue;
      }

      final Object? rawRanges = service[0];
      final Object? rawUrls = service[1];
      if (rawRanges is! List<dynamic> || rawUrls is! List<dynamic>) {
        continue;
      }

      final String baseUrl = selectPreferredBaseUrl(rawUrls);
      if (baseUrl.isEmpty) {
        continue;
      }

      for (final Object? rawRange in rawRanges) {
        if (rawRange is! String) {
          continue;
        }

        final String trimmed = rawRange.trim();
        if (trimmed.isEmpty) {
          continue;
        }

        final int dashIndex = trimmed.indexOf('-');
        final int? startAsn;
        final int? endAsn;
        if (dashIndex < 0) {
          startAsn = int.tryParse(trimmed);
          endAsn = startAsn;
        } else {
          startAsn = int.tryParse(trimmed.substring(0, dashIndex).trim());
          endAsn = int.tryParse(trimmed.substring(dashIndex + 1).trim());
        }

        if (startAsn == null ||
            endAsn == null ||
            startAsn < 0 ||
            endAsn < startAsn) {
          continue;
        }

        rules.add(
          RdapAsnBootstrapRule(
            startAsn: startAsn,
            endAsn: endAsn,
            baseUrl: baseUrl,
          ),
        );
      }
    }

    return rules;
  }

  /// 为给定 ASN 编号查找权威 RIR RDAP 基础地址（多条命中时优先最窄区间）
  ///
  /// 未命中任何规则时返回空字符串。
  static String matchAsnBaseUrl(int asn, List<RdapAsnBootstrapRule> rules) {
    String bestBaseUrl = '';
    int? bestSpan;

    // 扫描全部区间，选取包含目标 ASN 且跨度最小的规则
    for (final RdapAsnBootstrapRule rule in rules) {
      if (asn < rule.startAsn || asn > rule.endAsn) {
        continue;
      }

      final int span = rule.endAsn - rule.startAsn;
      if (bestSpan == null || span < bestSpan) {
        bestSpan = span;
        bestBaseUrl = rule.baseUrl;
      }
    }

    return bestBaseUrl;
  }

  /// 解析域名对应的权威 RDAP 查询地址
  ///
  /// 优先命中内置快表，未命中时拉取并缓存 IANA `dns.json`；
  /// 若 `dns.json` 明确不含该顶级域，返回 [RdapDomainBootstrapStatus.unsupportedTld]。
  static Future<RdapDomainEndpointResolution> resolveDomainEndpoint({
    required String domain,
    Duration timeout = const Duration(seconds: 4),
  }) async {
    // 将域名转为 Punycode ASCII 后提取末段顶级域标识
    final String asciiDomain = PunycodeUtils.domainToAscii(
      domain,
    ).toLowerCase();
    final List<String> labels = asciiDomain
        .split('.')
        .where((String part) => part.isNotEmpty)
        .toList();
    if (labels.isEmpty) {
      return const RdapDomainEndpointResolution(
        status: RdapDomainBootstrapStatus.unavailable,
      );
    }

    final String tld = labels.last;

    // 优先命中高频主流顶级域内置快表，避免首次冷启动等待引导表下载
    final String? builtInBase = _builtInDomainRdapBases[tld];
    if (builtInBase != null && builtInBase.isNotEmpty) {
      return RdapDomainEndpointResolution(
        status: RdapDomainBootstrapStatus.matched,
        uri: buildEntityLookupUri(
          baseUrl: builtInBase,
          type: RdapQueryType.domain,
          target: asciiDomain,
        ),
      );
    }

    // 加载或读取进程内缓存的 IANA 域名引导表
    final Map<String, String>? dnsMap = await _loadDnsBootstrapMap(
      timeout: timeout,
    );
    if (dnsMap == null) {
      return const RdapDomainEndpointResolution(
        status: RdapDomainBootstrapStatus.unavailable,
      );
    }

    final String? matchedBase = dnsMap[tld];
    if (matchedBase == null || matchedBase.isEmpty) {
      return const RdapDomainEndpointResolution(
        status: RdapDomainBootstrapStatus.unsupportedTld,
      );
    }

    return RdapDomainEndpointResolution(
      status: RdapDomainBootstrapStatus.matched,
      uri: buildEntityLookupUri(
        baseUrl: matchedBase,
        type: RdapQueryType.domain,
        target: asciiDomain,
      ),
    );
  }

  /// 解析 IPv4、IPv6 或 ASN 对应的权威 RIR RDAP 查询地址
  ///
  /// 引导表拉取失败或未命中规则时，降级返回 `rdap.org` 转发地址。
  static Future<Uri> resolveIpOrAsnEndpoint({
    required RdapQueryType type,
    required String target,
    Duration timeout = const Duration(seconds: 4),
  }) async {
    // 处理 IPv4 / IPv6 引导解析
    if (type == RdapQueryType.ip) {
      final InternetAddress? address = InternetAddress.tryParse(target);
      if (address != null) {
        final List<RdapCidrBootstrapRule>? rules =
            address.type == InternetAddressType.IPv6
            ? await _loadIpv6BootstrapRules(timeout: timeout)
            : await _loadIpv4BootstrapRules(timeout: timeout);
        if (rules != null) {
          final String matchedBase = matchIpBaseUrl(address, rules);
          if (matchedBase.isNotEmpty) {
            return buildEntityLookupUri(
              baseUrl: matchedBase,
              type: RdapQueryType.ip,
              target: target,
            );
          }
        }
      }

      return Uri.https('rdap.org', '/ip/$target');
    }

    // 处理 ASN 引导解析
    if (type == RdapQueryType.asn) {
      final int? asnNumber = int.tryParse(target);
      if (asnNumber != null && asnNumber >= 0) {
        final List<RdapAsnBootstrapRule>? rules = await _loadAsnBootstrapRules(
          timeout: timeout,
        );
        if (rules != null) {
          final String matchedBase = matchAsnBaseUrl(asnNumber, rules);
          if (matchedBase.isNotEmpty) {
            return buildEntityLookupUri(
              baseUrl: matchedBase,
              type: RdapQueryType.asn,
              target: target,
            );
          }
        }
      }

      return Uri.https('rdap.org', '/autnum/$target');
    }

    throw ArgumentError.value(type, 'type', 'Expected IP or ASN query type');
  }

  /// 判断目标 IP 字节序列是否落在指定 CIDR 前缀内
  static bool _matchesCidrPrefix({
    required List<int> targetBytes,
    required List<int> networkBytes,
    required int prefixLength,
  }) {
    final int fullBytes = prefixLength ~/ 8;
    final int remainingBits = prefixLength % 8;

    // 逐字节比对完整前缀字节
    for (int i = 0; i < fullBytes; i += 1) {
      if (targetBytes[i] != networkBytes[i]) {
        return false;
      }
    }

    // 比对不足 8 位的尾部前缀掩码
    if (remainingBits > 0) {
      final int mask = (0xFF << (8 - remainingBits)) & 0xFF;
      if ((targetBytes[fullBytes] & mask) != (networkBytes[fullBytes] & mask)) {
        return false;
      }
    }

    return true;
  }

  /// 加载或读取内存缓存的 IANA 域名引导表（并发去重）
  static Future<Map<String, String>?> _loadDnsBootstrapMap({
    required Duration timeout,
  }) {
    final _TimedBootstrapCache<Map<String, String>>? cache = _dnsCache;
    if (cache != null && cache.isFresh(_cacheTtl)) {
      return Future<Map<String, String>?>.value(cache.data);
    }

    final Future<Map<String, String>?>? inFlight = _inFlightDnsFetch;
    if (inFlight != null) {
      return inFlight;
    }

    // 发起单次引导表拉取并在结束后清理在途标记
    final Future<Map<String, String>?> task = () async {
      try {
        final String rawJson = await _fetchBootstrapJson(
          uri: _dnsBootstrapUri,
          timeout: timeout,
        );
        final Map<String, String> parsed = parseDnsBootstrapJson(rawJson);
        if (parsed.isNotEmpty) {
          _dnsCache = _TimedBootstrapCache<Map<String, String>>(
            data: parsed,
            fetchedAt: DateTime.now(),
          );
          return parsed;
        }
      } catch (error) {
        AppLogger.warn(
          modulePath: 'data/network',
          className: 'RdapBootstrapService',
          methodName: '_loadDnsBootstrapMap',
          message: 'Failed to load IANA DNS RDAP bootstrap registry.',
          params: <String, Object?>{'error': error.toString()},
        );
      }

      return null;
    }();

    _inFlightDnsFetch = task;
    return task.whenComplete(() {
      if (identical(_inFlightDnsFetch, task)) {
        _inFlightDnsFetch = null;
      }
    });
  }

  /// 加载或读取内存缓存的 IANA IPv4 引导规则（并发去重）
  static Future<List<RdapCidrBootstrapRule>?> _loadIpv4BootstrapRules({
    required Duration timeout,
  }) {
    final _TimedBootstrapCache<List<RdapCidrBootstrapRule>>? cache = _ipv4Cache;
    if (cache != null && cache.isFresh(_cacheTtl)) {
      return Future<List<RdapCidrBootstrapRule>?>.value(cache.data);
    }

    final Future<List<RdapCidrBootstrapRule>?>? inFlight = _inFlightIpv4Fetch;
    if (inFlight != null) {
      return inFlight;
    }

    // 发起单次 IPv4 引导表拉取并写入缓存
    final Future<List<RdapCidrBootstrapRule>?> task = () async {
      try {
        final String rawJson = await _fetchBootstrapJson(
          uri: _ipv4BootstrapUri,
          timeout: timeout,
        );
        final List<RdapCidrBootstrapRule> parsed = parseIpBootstrapJson(
          rawJson,
          addressType: InternetAddressType.IPv4,
        );
        if (parsed.isNotEmpty) {
          _ipv4Cache = _TimedBootstrapCache<List<RdapCidrBootstrapRule>>(
            data: parsed,
            fetchedAt: DateTime.now(),
          );
          return parsed;
        }
      } catch (error) {
        AppLogger.warn(
          modulePath: 'data/network',
          className: 'RdapBootstrapService',
          methodName: '_loadIpv4BootstrapRules',
          message: 'Failed to load IANA IPv4 RDAP bootstrap registry.',
          params: <String, Object?>{'error': error.toString()},
        );
      }

      return null;
    }();

    _inFlightIpv4Fetch = task;
    return task.whenComplete(() {
      if (identical(_inFlightIpv4Fetch, task)) {
        _inFlightIpv4Fetch = null;
      }
    });
  }

  /// 加载或读取内存缓存的 IANA IPv6 引导规则（并发去重）
  static Future<List<RdapCidrBootstrapRule>?> _loadIpv6BootstrapRules({
    required Duration timeout,
  }) {
    final _TimedBootstrapCache<List<RdapCidrBootstrapRule>>? cache = _ipv6Cache;
    if (cache != null && cache.isFresh(_cacheTtl)) {
      return Future<List<RdapCidrBootstrapRule>?>.value(cache.data);
    }

    final Future<List<RdapCidrBootstrapRule>?>? inFlight = _inFlightIpv6Fetch;
    if (inFlight != null) {
      return inFlight;
    }

    // 发起单次 IPv6 引导表拉取并写入缓存
    final Future<List<RdapCidrBootstrapRule>?> task = () async {
      try {
        final String rawJson = await _fetchBootstrapJson(
          uri: _ipv6BootstrapUri,
          timeout: timeout,
        );
        final List<RdapCidrBootstrapRule> parsed = parseIpBootstrapJson(
          rawJson,
          addressType: InternetAddressType.IPv6,
        );
        if (parsed.isNotEmpty) {
          _ipv6Cache = _TimedBootstrapCache<List<RdapCidrBootstrapRule>>(
            data: parsed,
            fetchedAt: DateTime.now(),
          );
          return parsed;
        }
      } catch (error) {
        AppLogger.warn(
          modulePath: 'data/network',
          className: 'RdapBootstrapService',
          methodName: '_loadIpv6BootstrapRules',
          message: 'Failed to load IANA IPv6 RDAP bootstrap registry.',
          params: <String, Object?>{'error': error.toString()},
        );
      }

      return null;
    }();

    _inFlightIpv6Fetch = task;
    return task.whenComplete(() {
      if (identical(_inFlightIpv6Fetch, task)) {
        _inFlightIpv6Fetch = null;
      }
    });
  }

  /// 加载或读取内存缓存的 IANA ASN 引导规则（并发去重）
  static Future<List<RdapAsnBootstrapRule>?> _loadAsnBootstrapRules({
    required Duration timeout,
  }) {
    final _TimedBootstrapCache<List<RdapAsnBootstrapRule>>? cache = _asnCache;
    if (cache != null && cache.isFresh(_cacheTtl)) {
      return Future<List<RdapAsnBootstrapRule>?>.value(cache.data);
    }

    final Future<List<RdapAsnBootstrapRule>?>? inFlight = _inFlightAsnFetch;
    if (inFlight != null) {
      return inFlight;
    }

    // 发起单次 ASN 引导表拉取并写入缓存
    final Future<List<RdapAsnBootstrapRule>?> task = () async {
      try {
        final String rawJson = await _fetchBootstrapJson(
          uri: _asnBootstrapUri,
          timeout: timeout,
        );
        final List<RdapAsnBootstrapRule> parsed = parseAsnBootstrapJson(
          rawJson,
        );
        if (parsed.isNotEmpty) {
          _asnCache = _TimedBootstrapCache<List<RdapAsnBootstrapRule>>(
            data: parsed,
            fetchedAt: DateTime.now(),
          );
          return parsed;
        }
      } catch (error) {
        AppLogger.warn(
          modulePath: 'data/network',
          className: 'RdapBootstrapService',
          methodName: '_loadAsnBootstrapRules',
          message: 'Failed to load IANA ASN RDAP bootstrap registry.',
          params: <String, Object?>{'error': error.toString()},
        );
      }

      return null;
    }();

    _inFlightAsnFetch = task;
    return task.whenComplete(() {
      if (identical(_inFlightAsnFetch, task)) {
        _inFlightAsnFetch = null;
      }
    });
  }

  /// 通过 HTTPS 拉取单个 IANA 官方引导 JSON 文档
  static Future<String> _fetchBootstrapJson({
    required Uri uri,
    required Duration timeout,
  }) async {
    final HttpClient client = HttpClient();
    client.connectionTimeout = timeout;
    client.autoUncompress = true;

    try {
      // 发送带标准 Accept 与 User-Agent 的 GET 请求
      final HttpClientRequest request = await client
          .getUrl(uri)
          .timeout(timeout);
      request.followRedirects = true;
      request.maxRedirects = 4;
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.headers.set(HttpHeaders.userAgentHeader, 'PiCloudTools/1.0');

      // 校验响应状态并按字节上限读取 JSON 正文
      final HttpClientResponse response = await request.close().timeout(
        timeout,
      );
      if (response.statusCode != 200) {
        throw HttpException('HTTP ${response.statusCode}', uri: uri);
      }

      return await HttpResponseReader.readUtf8Body(
        response,
        timeout: timeout,
        maxBytes: _maxBootstrapBytes,
      );
    } finally {
      client.close(force: true);
    }
  }
}
