import 'dart:io';

import '../../core/utils/diagnostic_error_formatter.dart';
import '../../core/utils/format_utils.dart';
import '../../core/utils/public_suffix_utils.dart';
import '../../core/utils/punycode_utils.dart';
import 'online_tool_urls.dart';

/// WHOIS / RDAP 查询业务异常
///
/// 封装可直接面向用户展示的本地化错误说明，[toString] 直接返回纯净消息，
/// 避免界面拼接出底层异常类型前缀。
class RdapLookupException implements Exception {
  /// 构造 WHOIS / RDAP 查询业务异常
  const RdapLookupException(this.message);

  /// 面向用户展示的本地化错误描述
  final String message;

  @override
  String toString() => message;
}

/// RDAP 查询目标类型枚举
enum RdapQueryType {
  /// 域名查询（`/domain/<name>`）
  domain,

  /// IPv4 或 IPv6 地址查询（`/ip/<addr>`）
  ip,

  /// 自治系统号查询（`/autnum/<asn>`）
  asn,
}

/// WHOIS / RDAP 结构化查询结果
class RdapLookupResult {
  /// 构造 RDAP 查询结果
  const RdapLookupResult({
    required this.query,
    required this.resolvedTarget,
    required this.queryType,
    required this.fallbackToApex,
    required this.handle,
    required this.displayName,
    required this.registrar,
    required this.organization,
    required this.abuseEmail,
    required this.country,
    required this.cidrList,
    required this.ipRange,
    required this.nameservers,
    required this.statuses,
    required this.dnssecSigned,
    required this.registeredAt,
    required this.updatedAt,
    required this.expiresAt,
    required this.sourceServer,
    required this.latencyMs,
    required this.rawPrettyJson,
    this.isWhoisFallback = false,
  });

  /// 规范化后的用户输入目标
  final String query;

  /// 实际命中 RDAP 的查询对象（子域名回退时为根域）
  final String resolvedTarget;

  /// 查询类型（域名、IP 或 ASN）
  final RdapQueryType queryType;

  /// 是否因输入子域名自动回退查询根域
  final bool fallbackToApex;

  /// RDAP 实体或对象 Handle
  final String handle;

  /// 展示主名称（域名、网段名或 AS 名称）
  final String displayName;

  /// 域名注册商名称
  final String registrar;

  /// 归属组织或持有人名称
  final String organization;

  /// Abuse 联系邮箱
  final String abuseEmail;

  /// 国家或地区代码
  final String country;

  /// IP 网段对应的 CIDR 列表
  final List<String> cidrList;

  /// IP 起止地址范围描述
  final String ipRange;

  /// 域名权威名称服务器列表
  final List<String> nameservers;

  /// RDAP 状态标签列表
  final List<String> statuses;

  /// 域名 DNSSEC 签名状态（非域名或未上报时为 `null`）
  final bool? dnssecSigned;

  /// 注册创建时间
  final DateTime? registeredAt;

  /// 最近一次更新时间
  final DateTime? updatedAt;

  /// 过期时间（主要适用于域名）
  final DateTime? expiresAt;

  /// 最终返回结果的权威 RDAP / WHOIS 服务器域名
  final String sourceServer;

  /// 查询总耗时（毫秒）
  final int latencyMs;

  /// 格式化后的原始 RDAP JSON 或原始 WHOIS 报文文本
  final String rawPrettyJson;

  /// 结果是否来自 TCP 43 WHOIS 回退链路
  final bool isWhoisFallback;

  /// 距离过期时间的剩余整天数（无过期时间时为 `null`，已过期不足 24 小时返回 `-1`）
  int? get daysUntilExpiry {
    final DateTime? exp = expiresAt;
    if (exp == null) {
      return null;
    }

    return FormatUtils.computeDaysUntilExpiry(exp);
  }
}

/// RDAP 与 WHOIS 共享的目标分类及根域提取工具
final class RdapTargetHelper {
  /// 禁止实例化
  RdapTargetHelper._();

  /// 识别用户输入对应的 RDAP 查询类型与规范化目标值（域名、IPv4/IPv6 或 ASN）
  ///
  /// 国际化域名自动转换为 RFC 3492 Punycode ASCII 形式，以便与权威 RDAP 与 WHOIS 协议互通。
  static ({RdapQueryType type, String target})? classifyRdapTarget(
    String rawInput,
  ) {
    final String clean = OnlineToolUrls.normalizeHostInput(rawInput);
    if (clean.isEmpty) {
      return null;
    }

    // 优先识别合法 IPv4 / IPv6 地址
    if (InternetAddress.tryParse(clean) != null) {
      return (type: RdapQueryType.ip, target: clean);
    }

    // 识别纯数字或 AS 前缀的自治系统编号
    final RegExpMatch? asnMatch = RegExp(
      r'^(?:as)?(\d{1,10})$',
      caseSensitive: false,
    ).firstMatch(clean);
    if (asnMatch != null) {
      return (type: RdapQueryType.asn, target: asnMatch.group(1)!);
    }

    // 将域名（含 IDN 与全角句点）转换为 Punycode ASCII 后校验基本结构
    final String asciiDomain = PunycodeUtils.domainToAscii(clean).toLowerCase();
    if (asciiDomain.contains('.') &&
        !asciiDomain.startsWith('.') &&
        !asciiDomain.endsWith('.')) {
      return (type: RdapQueryType.domain, target: asciiDomain);
    }

    return null;
  }

  /// 从多级子域名提取可能的注册根域（如 `panel.example.com` -> `example.com`）
  ///
  /// 若输入本身已是根域或格式不足以回退，返回 `null`。
  static String? extractApexDomainCandidate(String domain) {
    return PublicSuffixUtils.extractApexSubdomainFallback(domain);
  }

  /// 将 WHOIS / RDAP 查询异常格式化为可直接展示给用户的纯净文本
  ///
  /// 优先提取 [RdapLookupException] 内置本地化描述，其余统一交由 [DiagnosticErrorFormatter] 净化。
  static String formatLookupError(Object error) {
    if (error is RdapLookupException) {
      return error.message;
    }

    return DiagnosticErrorFormatter.format(error);
  }
}
