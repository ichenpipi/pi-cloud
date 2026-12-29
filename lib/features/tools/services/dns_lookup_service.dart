import 'dart:convert';
import 'dart:io';

import '../../../core/l10n/app_l10n.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/utils/diagnostic_error_formatter.dart';
import '../../../core/utils/punycode_utils.dart';
import '../../../data/network/http_response_reader.dart';
import '../../../data/network/online_tool_urls.dart';

/// DNS 查询解析器模式枚举
enum DnsResolverMode {
  /// 使用设备系统默认 DNS（仅支持 A / AAAA）
  system,

  /// 使用 Cloudflare DoH JSON 接口
  cloudflareDoh,

  /// 使用 Google Public DNS DoH JSON 接口
  googleDoh,

  /// 使用阿里云 DoH JSON 接口
  alidnsDoh,

  /// 使用腾讯 DNSPod DoH JSON 接口
  dnspodDoh,
}

/// 单条 DNS 解析记录
class DnsAnswerRecord {
  /// 构造 DNS 解析记录
  const DnsAnswerRecord({
    required this.name,
    required this.type,
    required this.data,
    this.ttl,
  });

  /// 查询域名
  final String name;

  /// 记录类型（如 `A`、`AAAA`、`CNAME`、`TXT`、`MX`）
  final String type;

  /// 记录值
  final String data;

  /// 生存时间（秒），系统解析时为 `null`
  final int? ttl;
}

/// DNS 查询结果封装
class DnsQueryResult {
  /// 构造 DNS 查询结果
  const DnsQueryResult({
    required this.domain,
    required this.recordType,
    required this.resolverLabel,
    required this.latencyMs,
    required this.records,
  });

  /// 查询域名
  final String domain;

  /// 查询记录类型
  final String recordType;

  /// 解析器说明
  final String resolverLabel;

  /// 查询耗时（毫秒）
  final int latencyMs;

  /// 命中的 DNS 记录列表
  final List<DnsAnswerRecord> records;
}

/// 单个解析器在多源 DNS 对比中的执行条目
class DnsCompareEntry {
  /// 构造单源 DNS 对比结果条目
  const DnsCompareEntry({
    required this.mode,
    required this.resolverLabel,
    this.result,
    this.errorMessage = '',
    this.unsupported = false,
    this.isDivergent = false,
  });

  /// 解析器枚举标识
  final DnsResolverMode mode;

  /// 解析器展示名称
  final String resolverLabel;

  /// 成功时返回的查询结果
  final DnsQueryResult? result;

  /// 失败时的错误描述
  final String errorMessage;

  /// 当前记录类型是否不被该解析器支持（如系统 DNS 查询 TXT/MX）
  final bool unsupported;

  /// 与多数成功解析器返回的规范化结果是否存在差异
  final bool isDivergent;

  /// 本条查询是否成功返回
  bool get isSuccess => result != null && !unsupported && errorMessage.isEmpty;

  /// 返回更新差异标记后的副本
  DnsCompareEntry copyWith({bool? isDivergent}) {
    return DnsCompareEntry(
      mode: mode,
      resolverLabel: resolverLabel,
      result: result,
      errorMessage: errorMessage,
      unsupported: unsupported,
      isDivergent: isDivergent ?? this.isDivergent,
    );
  }
}

/// 多解析器并发 DNS 对比汇总
class DnsCompareSummary {
  /// 构造多源 DNS 对比汇总
  const DnsCompareSummary({
    required this.domain,
    required this.recordType,
    required this.entries,
    required this.isConsistent,
    required this.hasDivergence,
    required this.comparableSuccessCount,
    this.fastestEntry,
  });

  /// 查询域名
  final String domain;

  /// 查询记录类型
  final String recordType;

  /// 各解析器的对比明细（按传入顺序排列）
  final List<DnsCompareEntry> entries;

  /// 所有成功解析器的规范化记录集合是否完全一致
  final bool isConsistent;

  /// 是否检测到至少两个成功源之间存在解析差异
  final bool hasDivergence;

  /// 参与一致性对比的成功解析器数量
  final int comparableSuccessCount;

  /// 成功解析器中响应耗时最短的条目
  final DnsCompareEntry? fastestEntry;
}

/// 系统 DNS 与多源 DoH 解析及同屏一致性对比服务
final class DnsLookupService {
  /// 禁止实例化
  DnsLookupService._();

  /// DoH 记录类型名称与数字类型映射表
  static const Map<int, String> _dnsTypeNames = <int, String>{
    1: 'A',
    2: 'NS',
    5: 'CNAME',
    6: 'SOA',
    15: 'MX',
    16: 'TXT',
    28: 'AAAA',
    33: 'SRV',
    65: 'HTTPS',
  };

  /// 返回指定 DNS 解析器的本地化展示名称
  static String resolverDisplayLabel(DnsResolverMode mode) {
    switch (mode) {
      case DnsResolverMode.system:
        return AppL10n.current.toolsSystemDefaultDns;
      case DnsResolverMode.cloudflareDoh:
        return 'Cloudflare DoH';
      case DnsResolverMode.googleDoh:
        return 'Google DoH';
      case DnsResolverMode.alidnsDoh:
        return AppL10n.current.toolsAliDns;
      case DnsResolverMode.dnspodDoh:
        return AppL10n.current.toolsDnspodDns;
    }
  }

  /// 使用系统 DNS 或 DoH 接口查询指定域名的解析记录
  static Future<DnsQueryResult> queryDns({
    required String domain,
    required String recordType,
    required DnsResolverMode mode,
    Duration timeout = const Duration(seconds: 6),
  }) async {
    final String normalized = PunycodeUtils.domainToAscii(
      OnlineToolUrls.normalizeHostInput(domain),
    ).toLowerCase();
    if (normalized.isEmpty) {
      throw FormatException(AppL10n.current.toolsInvalidDomain);
    }

    final Stopwatch sw = Stopwatch()..start();
    if (mode == DnsResolverMode.system) {
      final InternetAddressType lookupType;
      if (recordType == 'A') {
        lookupType = InternetAddressType.IPv4;
      } else if (recordType == 'AAAA') {
        lookupType = InternetAddressType.IPv6;
      } else {
        lookupType = InternetAddressType.any;
      }

      final List<InternetAddress> addresses = await InternetAddress.lookup(
        normalized,
        type: lookupType,
      ).timeout(timeout);
      sw.stop();

      final List<DnsAnswerRecord> records = addresses.map((InternetAddress addr) {
        final String resolvedType = addr.type == InternetAddressType.IPv6
            ? 'AAAA'
            : 'A';
        return DnsAnswerRecord(
          name: normalized,
          type: resolvedType,
          data: addr.address,
        );
      }).toList();

      return DnsQueryResult(
        domain: normalized,
        recordType: recordType,
        resolverLabel: resolverDisplayLabel(mode),
        latencyMs: sw.elapsedMilliseconds,
        records: records,
      );
    }

    final Uri dohUri;
    final String resolverLabel = resolverDisplayLabel(mode);
    switch (mode) {
      case DnsResolverMode.cloudflareDoh:
        dohUri = Uri.https('cloudflare-dns.com', '/dns-query', <String, String>{
          'name': normalized,
          'type': recordType,
        });
        break;
      case DnsResolverMode.googleDoh:
        dohUri = Uri.https('dns.google', '/resolve', <String, String>{
          'name': normalized,
          'type': recordType,
        });
        break;
      case DnsResolverMode.alidnsDoh:
        dohUri = Uri.https('dns.alidns.com', '/resolve', <String, String>{
          'name': normalized,
          'type': recordType,
        });
        break;
      case DnsResolverMode.dnspodDoh:
        dohUri = Uri.https('doh.pub', '/resolve', <String, String>{
          'name': normalized,
          'type': recordType,
        });
        break;
      case DnsResolverMode.system:
        throw StateError('System resolver handled earlier');
    }

    final HttpClient client = HttpClient();
    client.connectionTimeout = timeout;
    try {
      final HttpClientRequest request = await client
          .getUrl(dohUri)
          .timeout(timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/dns-json');
      final HttpClientResponse response = await request.close().timeout(timeout);
      final String body = await HttpResponseReader.readUtf8Body(
        response,
        timeout: timeout,
      );
      sw.stop();

      if (response.statusCode != 200) {
        throw HttpException(
          AppL10n.current.toolsDohHttpError(response.statusCode),
        );
      }

      final List<DnsAnswerRecord> records = parseDohJson(body);
      return DnsQueryResult(
        domain: normalized,
        recordType: recordType,
        resolverLabel: resolverLabel,
        latencyMs: sw.elapsedMilliseconds,
        records: records,
      );
    } finally {
      client.close(force: true);
    }
  }

  /// 提取用于多源一致性比较的规范化记录值集合
  ///
  /// 优先仅保留与目标 [targetRecordType] 匹配的最终记录，避免 DoH 返回的中间 CNAME 链
  /// 与仅返回最终地址的系统 DNS 被误判为不一致。
  static List<String> normalizeDnsRecordValues(
    List<DnsAnswerRecord> records, {
    required String targetRecordType,
  }) {
    final String upperType = targetRecordType.trim().toUpperCase();
    final List<DnsAnswerRecord> matched = records
        .where((DnsAnswerRecord r) => r.type.trim().toUpperCase() == upperType)
        .toList();
    final List<DnsAnswerRecord> source = matched.isNotEmpty ? matched : records;

    final Set<String> unique = <String>{};
    for (final DnsAnswerRecord rec in source) {
      String cleaned = rec.data.trim().toLowerCase();
      while (cleaned.endsWith('.')) {
        cleaned = cleaned.substring(0, cleaned.length - 1);
      }

      if (cleaned.isNotEmpty) {
        unique.add(cleaned);
      }
    }

    final List<String> sorted = unique.toList()..sort();
    return sorted;
  }

  /// 对多个解析器条目计算一致性状态、分歧标记与最快响应条目
  static DnsCompareSummary buildDnsCompareSummary({
    required String domain,
    required String recordType,
    required List<DnsCompareEntry> entries,
  }) {
    final Map<String, int> signatureCounts = <String, int>{};
    final List<String?> entrySignatures = List<String?>.filled(
      entries.length,
      null,
    );
    DnsCompareEntry? fastest;
    int successCount = 0;

    for (int i = 0; i < entries.length; i += 1) {
      final DnsCompareEntry entry = entries[i];
      final DnsQueryResult? res = entry.result;
      if (!entry.isSuccess || res == null) {
        continue;
      }

      successCount += 1;
      if (fastest == null || res.latencyMs < fastest.result!.latencyMs) {
        fastest = entry;
      }

      final List<String> normalizedValues = normalizeDnsRecordValues(
        res.records,
        targetRecordType: recordType,
      );
      final String signature = normalizedValues.join('|');
      entrySignatures[i] = signature;
      signatureCounts[signature] = (signatureCounts[signature] ?? 0) + 1;
    }

    final bool hasDivergence = signatureCounts.length > 1;
    final bool isConsistent = successCount >= 2 && signatureCounts.length == 1;

    // 找出出现次数最多的共识签名，用于标记偏离多数结果的解析器
    String? consensusSignature;
    int maxCount = 0;
    for (final MapEntry<String, int> pair in signatureCounts.entries) {
      if (pair.value > maxCount) {
        maxCount = pair.value;
        consensusSignature = pair.key;
      }
    }

    final List<DnsCompareEntry> markedEntries = <DnsCompareEntry>[];
    for (int i = 0; i < entries.length; i += 1) {
      final String? sig = entrySignatures[i];
      final bool divergent =
          hasDivergence &&
          sig != null &&
          consensusSignature != null &&
          sig != consensusSignature;
      markedEntries.add(entries[i].copyWith(isDivergent: divergent));
    }

    return DnsCompareSummary(
      domain: domain,
      recordType: recordType,
      entries: markedEntries,
      isConsistent: isConsistent,
      hasDivergence: hasDivergence,
      comparableSuccessCount: successCount,
      fastestEntry: fastest,
    );
  }

  /// 并发向多个 DNS 解析器查询同一域名并生成一致性对比汇总
  static Future<DnsCompareSummary> compareDnsResolvers({
    required String domain,
    required String recordType,
    required List<DnsResolverMode> resolvers,
    Duration timeout = const Duration(seconds: 6),
  }) async {
    final String normalized = PunycodeUtils.domainToAscii(
      OnlineToolUrls.normalizeHostInput(domain),
    ).toLowerCase();
    if (normalized.isEmpty) {
      throw FormatException(AppL10n.current.toolsInvalidDomain);
    }

    if (resolvers.isEmpty) {
      throw FormatException(AppL10n.current.toolsDnsSelectResolver);
    }

    final String upperType = recordType.trim().toUpperCase();
    final List<DnsCompareEntry> entries = await Future.wait<DnsCompareEntry>(
      resolvers.map((DnsResolverMode mode) async {
        final String label = resolverDisplayLabel(mode);
        if (mode == DnsResolverMode.system &&
            upperType != 'A' &&
            upperType != 'AAAA') {
          return DnsCompareEntry(
            mode: mode,
            resolverLabel: label,
            unsupported: true,
          );
        }

        try {
          final DnsQueryResult result = await queryDns(
            domain: normalized,
            recordType: upperType,
            mode: mode,
            timeout: timeout,
          );
          return DnsCompareEntry(
            mode: mode,
            resolverLabel: label,
            result: result,
          );
        } catch (error) {
          return DnsCompareEntry(
            mode: mode,
            resolverLabel: label,
            errorMessage: DiagnosticErrorFormatter.format(error),
          );
        }
      }),
    );

    final DnsCompareSummary summary = buildDnsCompareSummary(
      domain: normalized,
      recordType: upperType,
      entries: entries,
    );

    AppLogger.info(
      modulePath: 'features/tools/services',
      className: 'DnsLookupService',
      methodName: 'compareDnsResolvers',
      message: 'Completed multi-resolver DNS comparison.',
      params: <String, Object?>{
        'domain': normalized,
        'type': upperType,
        'resolvers': resolvers.length,
        'succeeded': summary.comparableSuccessCount,
        'divergent': summary.hasDivergence,
      },
    );

    return summary;
  }

  /// 解析标准 DoH JSON 响应中的 `Answer` 记录数组
  static List<DnsAnswerRecord> parseDohJson(String rawJson) {
    final Object? decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('DoH response root must be a JSON object');
    }

    final Object? rawAnswers = decoded['Answer'];
    if (rawAnswers is! List<dynamic>) {
      return const <DnsAnswerRecord>[];
    }

    final List<DnsAnswerRecord> records = <DnsAnswerRecord>[];
    for (final Object? entry in rawAnswers) {
      if (entry is! Map<String, dynamic>) {
        continue;
      }

      final String name = (entry['name'] as String?) ?? '';
      final String data = (entry['data'] as String?) ?? '';
      final int? typeCode = entry['type'] is int ? entry['type'] as int : null;
      final int? ttl = entry['TTL'] is int ? entry['TTL'] as int : null;
      final String typeLabel = typeCode != null
          ? (_dnsTypeNames[typeCode] ?? 'TYPE$typeCode')
          : 'UNKNOWN';

      if (data.isNotEmpty) {
        records.add(
          DnsAnswerRecord(
            name: name,
            type: typeLabel,
            data: data,
            ttl: ttl,
          ),
        );
      }
    }

    return records;
  }
}
