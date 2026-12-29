import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../core/utils/punycode_utils.dart';
import 'rdap_models.dart';

/// 标准 TCP 43 WHOIS 回退查询与文本解析服务
///
/// 用于兼容 `.cn` 等未启用公开 RDAP 服务的域名后缀，自动遵循 IANA 转介服务器查询。
final class WhoisFallbackService {
  /// 禁止实例化
  WhoisFallbackService._();

  /// 常见顶级域权威 WHOIS 服务器快速映射表
  static const Map<String, String> _knownWhoisServersByTld = <String, String>{
    'com': 'whois.verisign-grs.com',
    'net': 'whois.verisign-grs.com',
    'org': 'whois.publicinterestregistry.org',
    'biz': 'whois.nic.biz',
    'xyz': 'whois.nic.xyz',
    'top': 'whois.nic.top',
    'vip': 'whois.nic.vip',
    'club': 'whois.nic.club',
    'icu': 'whois.nic.icu',
    'cloud': 'whois.nic.cloud',
    'ai': 'whois.nic.ai',
    'cn': 'whois.cnnic.cn',
    'hk': 'whois.hkirc.hk',
    'tw': 'whois.twnic.net.tw',
    'jp': 'whois.jprs.jp',
    'kr': 'whois.kr',
    'sg': 'whois.sgnic.sg',
    'ru': 'whois.tcinet.ru',
    'de': 'whois.denic.de',
    'eu': 'whois.eu',
    'io': 'whois.nic.io',
    'me': 'whois.nic.me',
    'co': 'whois.nic.co',
    'cc': 'ccwhois.verisign-grs.com',
    'tv': 'tvwhois.verisign-grs.com',
  };

  /// 通过 `whois.iana.org` 动态发现的顶级域 WHOIS 服务器缓存（带容量上限）
  static final Map<String, String> _discoveredWhoisServersByTld =
      <String, String>{};

  /// 动态发现 WHOIS 服务器缓存的最大条目数
  static const int _maxDiscoveredWhoisServers = 128;

  /// 单次 TCP 43 WHOIS 响应允许读取的最大字节数（256 KB）
  static const int _maxWhoisResponseBytes = 256 * 1024;

  /// 拒绝作为 WHOIS 转介目标的内网或保留域名后缀列表
  static const List<String> _blockedReferralSuffixes = <String>[
    '.local',
    '.internal',
    '.lan',
    '.home.arpa',
  ];

  /// 常见英文月份缩写到数字月份的映射表
  static const Map<String, int> _monthAbbrevMap = <String, int>{
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };

  /// 校验转介主机是否为合法公网域名，拦截 IP 字面量与本机/内网保留后缀以防 SSRF
  static String _sanitizeReferralHost(String rawHost) {
    String candidate = rawHost.trim().toLowerCase();
    if (candidate.startsWith('[') &&
        candidate.endsWith(']') &&
        candidate.length > 2) {
      candidate = candidate.substring(1, candidate.length - 1).trim();
    }

    while (candidate.endsWith('.')) {
      candidate = candidate.substring(0, candidate.length - 1);
    }

    if (candidate.isEmpty ||
        candidate.contains(' ') ||
        candidate.contains(':') ||
        candidate.contains('/') ||
        !candidate.contains('.')) {
      return '';
    }

    // 拒绝 IPv4/IPv6 字面量、localhost 与内网保留域名后缀
    if (InternetAddress.tryParse(candidate) != null ||
        candidate == 'localhost') {
      return '';
    }

    for (final String suffix in _blockedReferralSuffixes) {
      if (candidate.endsWith(suffix)) {
        return '';
      }
    }

    return candidate;
  }

  /// 从 IANA WHOIS 响应文本中提取权威 WHOIS 服务器主机名（解析 `refer:` 或 `whois:`）
  static String extractWhoisReferralHost(String rawText) {
    String? fallbackWhois;

    // 逐行扫描转介键值，优先采纳 refer 并过滤非法或内网主机目标
    for (final String rawLine in rawText.split(RegExp(r'\r?\n'))) {
      final String line = rawLine.trim();
      if (line.isEmpty || line.startsWith('%') || line.startsWith('#')) {
        continue;
      }

      final int colonIndex = line.indexOf(':');
      if (colonIndex <= 0) {
        continue;
      }

      final String key = line.substring(0, colonIndex).trim().toLowerCase();
      final String value = _sanitizeReferralHost(
        line.substring(colonIndex + 1),
      );
      if (value.isEmpty) {
        continue;
      }

      if (key == 'refer') {
        return value;
      }

      if ((key == 'whois' || key == 'registrar whois server') &&
          fallbackWhois == null) {
        fallbackWhois = value;
      }
    }

    return fallbackWhois ?? '';
  }

  /// 解析常见 WHOIS 日期字符串为本地 [DateTime]
  static DateTime? _parseWhoisDate(String rawValue) {
    String clean = rawValue.trim();
    if (clean.isEmpty) {
      return null;
    }

    // 去除括号内附加说明（如 `(JST)`）与尾部常见时区缩写
    clean = clean.replaceAll(RegExp(r'\s*\([^)]*\)\s*$'), '').trim();
    clean = clean
        .replaceAll(
          RegExp(
            r'\s+(?:UTC|GMT|CST|JST|HKT|SGT|KST|CLST|CLT)$',
            caseSensitive: false,
          ),
          '',
        )
        .trim();

    final DateTime? isoParsed = DateTime.tryParse(clean);
    if (isoParsed != null) {
      return isoParsed.toLocal();
    }

    // 兼容 `YYYY/MM/DD` 或 `YYYY.MM.DD`（可选时分秒）
    final RegExpMatch? ymdMatch = RegExp(
      r'^(\d{4})[./-](\d{1,2})[./-](\d{1,2})(?:[ T](\d{1,2}):(\d{2})(?::(\d{2}))?)?',
    ).firstMatch(clean);
    if (ymdMatch != null) {
      final int year = int.parse(ymdMatch.group(1)!);
      final int month = int.parse(ymdMatch.group(2)!);
      final int day = int.parse(ymdMatch.group(3)!);
      final int hour = ymdMatch.group(4) != null
          ? int.parse(ymdMatch.group(4)!)
          : 0;
      final int minute = ymdMatch.group(5) != null
          ? int.parse(ymdMatch.group(5)!)
          : 0;
      final int second = ymdMatch.group(6) != null
          ? int.parse(ymdMatch.group(6)!)
          : 0;
      return DateTime(year, month, day, hour, minute, second);
    }

    // 兼容 `DD-Mon-YYYY`（如 `02-Sep-2032`）
    final RegExpMatch? dMonYMatch = RegExp(
      r'^(\d{1,2})[- ]([A-Za-z]{3})[- ](\d{4})',
    ).firstMatch(clean);
    if (dMonYMatch != null) {
      final int day = int.parse(dMonYMatch.group(1)!);
      final int? month = _monthAbbrevMap[dMonYMatch.group(2)!.toLowerCase()];
      final int year = int.parse(dMonYMatch.group(3)!);
      if (month != null) {
        return DateTime(year, month, day);
      }
    }

    // 兼容 `DD.MM.YYYY`（如欧洲部分注册局）
    final RegExpMatch? dmyMatch = RegExp(
      r'^(\d{1,2})[./-](\d{1,2})[./-](\d{4})',
    ).firstMatch(clean);
    if (dmyMatch != null) {
      final int day = int.parse(dmyMatch.group(1)!);
      final int month = int.parse(dmyMatch.group(2)!);
      final int year = int.parse(dmyMatch.group(3)!);
      if (month >= 1 && month <= 12 && day >= 1 && day <= 31) {
        return DateTime(year, month, day);
      }
    }

    return null;
  }

  /// 将标准 TCP 43 WHOIS 文本解析为统一的 [RdapLookupResult]
  ///
  /// 若文本表明域名未注册或未提取到任何有效注册字段，返回 `null`。
  static RdapLookupResult? parseWhoisText({
    required String rawText,
    required String query,
    required String resolvedTarget,
    required bool fallbackToApex,
    required String sourceServer,
    required int latencyMs,
  }) {
    final String trimmedRaw = rawText.trim();
    if (trimmedRaw.isEmpty) {
      return null;
    }

    String displayName = '';
    String handle = '';
    String registrar = '';
    String organization = '';
    String abuseEmail = '';
    final List<String> nameservers = <String>[];
    final Set<String> seenNs = <String>{};
    final List<String> statuses = <String>[];
    final Set<String> seenStatuses = <String>{};
    bool? dnssecSigned;
    DateTime? registeredAt;
    DateTime? updatedAt;
    DateTime? expiresAt;

    // 逐行提取不同注册局的常见 WHOIS 字段并识别未注册状态
    for (final String rawLine in trimmedRaw.split(RegExp(r'\r?\n'))) {
      final String line = rawLine.trim();
      if (line.isEmpty ||
          line.startsWith('%') ||
          line.startsWith('#') ||
          line.startsWith('>>>') ||
          line.startsWith('--')) {
        continue;
      }

      // 兼容部分注册局使用的 `[Key] Value` 格式（如 JPRS `.jp`）
      String key = '';
      String value = '';
      final RegExpMatch? bracketMatch = RegExp(
        r'^\[([^\]]+)\]\s*(.+)$',
      ).firstMatch(line);
      if (bracketMatch != null) {
        key = bracketMatch.group(1)!.trim().toLowerCase();
        value = bracketMatch.group(2)!.trim();
      } else {
        final int colonIndex = line.indexOf(':');
        if (colonIndex <= 0) {
          continue;
        }

        key = line.substring(0, colonIndex).trim().toLowerCase();
        value = line.substring(colonIndex + 1).trim();
      }

      if (key.isEmpty || value.isEmpty) {
        continue;
      }

      if ((key == 'domain name' || key == 'domain') && displayName.isEmpty) {
        displayName = value.toLowerCase();
      } else if ((key == 'roid' || key == 'registry domain id') &&
          handle.isEmpty) {
        handle = value;
      } else if ((key == 'sponsoring registrar' ||
              key == 'registrar' ||
              key == 'registrar name') &&
          registrar.isEmpty) {
        registrar = value;
      } else if ((key == 'registrant organization' ||
              key == 'registrant' ||
              key == 'registrant name' ||
              key == 'organization' ||
              key == 'org-name') &&
          organization.isEmpty &&
          !value.toLowerCase().contains('redacted')) {
        organization = value;
      } else if ((key == 'registrar abuse contact email' ||
              key == 'abuse contact email') &&
          abuseEmail.isEmpty) {
        abuseEmail = value;
      } else if (key == 'name server' ||
          key == 'nserver' ||
          key == 'nameserver') {
        String nsToken = value.split(RegExp(r'\s+')).first.toLowerCase();
        while (nsToken.endsWith('.')) {
          nsToken = nsToken.substring(0, nsToken.length - 1);
        }
        if (nsToken.isNotEmpty &&
            nsToken.contains('.') &&
            !seenNs.contains(nsToken)) {
          seenNs.add(nsToken);
          nameservers.add(nsToken);
        }
      } else if (key == 'domain status' || key == 'status') {
        final String statusToken = value.split(RegExp(r'\s+')).first.trim();
        final String lowerStatus = statusToken.toLowerCase();
        if (lowerStatus == 'free' || lowerStatus == 'available') {
          return null;
        }

        if (statusToken.isNotEmpty && !seenStatuses.contains(statusToken)) {
          seenStatuses.add(statusToken);
          statuses.add(statusToken);
        }
      } else if (key == 'dnssec' && dnssecSigned == null) {
        final String lowerDnssec = value.toLowerCase();
        if (lowerDnssec.startsWith('unsigned') || lowerDnssec == 'no') {
          dnssecSigned = false;
        } else if (lowerDnssec.startsWith('signed') || lowerDnssec == 'yes') {
          dnssecSigned = true;
        }
      } else if ((key == 'registration time' ||
              key == 'creation date' ||
              key == 'created' ||
              key == 'created on' ||
              key == 'registered on' ||
              key == 'domain registration date') &&
          registeredAt == null) {
        registeredAt = _parseWhoisDate(value);
      } else if ((key == 'updated date' ||
              key == 'last updated' ||
              key == 'last modified' ||
              key == 'changed') &&
          updatedAt == null) {
        updatedAt = _parseWhoisDate(value);
      } else if ((key == 'expiration time' ||
              key == 'registry expiry date' ||
              key == 'expiry date' ||
              key == 'expiration date' ||
              key == 'expires on' ||
              key == 'paid-till' ||
              key == 'renewal date' ||
              key == 'valid until' ||
              key == 'registrar registration expiration date') &&
          expiresAt == null) {
        expiresAt = _parseWhoisDate(value);
      }
    }

    // 校验是否命中任意有效注册元信息，空响应或纯提示文案返回 null
    final bool hasUsefulFields =
        registrar.isNotEmpty ||
        organization.isNotEmpty ||
        nameservers.isNotEmpty ||
        expiresAt != null ||
        registeredAt != null ||
        handle.isNotEmpty ||
        statuses.isNotEmpty;
    if (!hasUsefulFields) {
      return null;
    }

    return RdapLookupResult(
      query: query,
      resolvedTarget: resolvedTarget,
      queryType: RdapQueryType.domain,
      fallbackToApex: fallbackToApex,
      handle: handle,
      displayName: displayName.isNotEmpty ? displayName : resolvedTarget,
      registrar: registrar,
      organization: organization,
      abuseEmail: abuseEmail,
      country: '',
      cidrList: const <String>[],
      ipRange: '',
      nameservers: nameservers,
      statuses: statuses,
      dnssecSigned: dnssecSigned,
      registeredAt: registeredAt,
      updatedAt: updatedAt,
      expiresAt: expiresAt,
      sourceServer: sourceServer,
      latencyMs: latencyMs,
      rawPrettyJson: trimmedRaw,
      isWhoisFallback: true,
    );
  }

  /// 通过 TCP 43 端口向指定 WHOIS 服务器发送查询并读取文本响应
  static Future<String> _queryWhoisServer({
    required String server,
    required String query,
    required Duration timeout,
  }) async {
    final Socket socket = await Socket.connect(server, 43, timeout: timeout);
    StreamSubscription<List<int>>? sub;
    try {
      // 发送遵循 RFC 3912 协议的查询行（JPRS 附加 `/e` 获取英文字段）
      final String asciiQuery = PunycodeUtils.domainToAscii(query);
      final String wireQuery = server == 'whois.jprs.jp'
          ? '$asciiQuery/e'
          : asciiQuery;
      socket.add(utf8.encode('$wireQuery\r\n'));
      await socket.flush().timeout(timeout);

      // 按 256 KB 体积上限读取返回字节流
      final List<int> bytes = <int>[];
      final Completer<void> done = Completer<void>();
      sub = socket.listen(
        (List<int> chunk) {
          final int remaining = _maxWhoisResponseBytes - bytes.length;
          if (remaining > 0) {
            if (chunk.length <= remaining) {
              bytes.addAll(chunk);
            } else {
              bytes.addAll(chunk.sublist(0, remaining));
            }
          }
          if (bytes.length >= _maxWhoisResponseBytes && !done.isCompleted) {
            unawaited(sub?.cancel());
            done.complete();
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          if (!done.isCompleted) {
            done.completeError(error, stackTrace);
          }
        },
        onDone: () {
          if (!done.isCompleted) {
            done.complete();
          }
        },
        cancelOnError: true,
      );

      await done.future.timeout(timeout);

      // 优先严格按 UTF-8 解码，遇到欧洲老旧注册局 Latin-1 字节流时自动降级解码
      try {
        return utf8.decode(bytes);
      } on FormatException {
        return latin1.decode(bytes);
      }
    } finally {
      if (sub != null) {
        unawaited(sub.cancel());
      }
      socket.destroy();
    }
  }

  /// 将动态发现的顶级域 WHOIS 服务器写入有界内存缓存
  static void _cacheDiscoveredWhoisServer(String tld, String server) {
    if (!_discoveredWhoisServersByTld.containsKey(tld) &&
        _discoveredWhoisServersByTld.length >= _maxDiscoveredWhoisServers) {
      _discoveredWhoisServersByTld.remove(
        _discoveredWhoisServersByTld.keys.first,
      );
    }

    _discoveredWhoisServersByTld[tld] = server;
  }

  /// 解析目标域名对应的权威 WHOIS 服务器（优先内置映射与缓存，未命中时向 IANA 查询）
  static Future<String> _resolveWhoisServer({
    required String domain,
    required Duration timeout,
  }) async {
    final String asciiDomain = PunycodeUtils.domainToAscii(
      domain,
    ).toLowerCase();
    final List<String> labels = asciiDomain.split('.');
    final String tld = labels.isNotEmpty ? labels.last : '';
    if (tld.isEmpty) {
      return '';
    }

    // 优先命中常见顶级域内置快表
    final String? known = _knownWhoisServersByTld[tld];
    if (known != null && known.isNotEmpty) {
      return known;
    }

    // 其次命中进程内动态发现缓存（含已确认无 43 端口服务的负缓存）
    if (_discoveredWhoisServersByTld.containsKey(tld)) {
      return _discoveredWhoisServersByTld[tld] ?? '';
    }

    // 未命中缓存时向 IANA 查询顶级域转介服务器并记录结果
    final String ianaRaw = await _queryWhoisServer(
      server: 'whois.iana.org',
      query: asciiDomain,
      timeout: timeout,
    );
    final String referred = extractWhoisReferralHost(ianaRaw);
    if (ianaRaw.trim().isNotEmpty) {
      _cacheDiscoveredWhoisServer(tld, referred);
    }

    return referred;
  }

  /// 通过标准 TCP 43 WHOIS 回退查询域名注册信息（支持子域名自动回退至根域）
  static Future<RdapLookupResult?> lookupWhoisDomain({
    required String query,
    required String target,
    required Stopwatch stopwatch,
    required Duration timeout,
  }) async {
    final String asciiTarget = PunycodeUtils.domainToAscii(
      target,
    ).toLowerCase();

    /// 对单个候选域名执行权威 WHOIS 解析与查询
    Future<RdapLookupResult?> querySingle(
      String candidate, {
      required bool fallbackToApex,
    }) async {
      final String server = await _resolveWhoisServer(
        domain: candidate,
        timeout: timeout,
      );
      if (server.isEmpty) {
        return null;
      }

      final String raw = await _queryWhoisServer(
        server: server,
        query: candidate,
        timeout: timeout,
      );
      return parseWhoisText(
        rawText: raw,
        query: query,
        resolvedTarget: candidate,
        fallbackToApex: fallbackToApex,
        sourceServer: server,
        latencyMs: stopwatch.elapsedMilliseconds,
      );
    }

    // 先直查目标域名，未命中时按公共后缀规则回退根域再查一次
    final RdapLookupResult? direct = await querySingle(
      asciiTarget,
      fallbackToApex: false,
    );
    if (direct != null) {
      return direct;
    }

    final String? apex = RdapTargetHelper.extractApexDomainCandidate(
      asciiTarget,
    );
    if (apex == null) {
      return null;
    }

    return querySingle(apex, fallbackToApex: true);
  }
}
