import 'dart:io';

import '../../core/utils/public_suffix_utils.dart';

/// 已登记域名资产模型
///
/// 记录运维名下的独立域名及其用途备注、注册商、DNS 服务商与可选到期时间，
/// 供域名管理视图独立维护并供网络诊断工具目标选择器单向读取。
class RegisteredDomain {
  /// 构造已登记域名实例
  const RegisteredDomain({
    required this.id,
    required this.domain,
    required this.order,
    this.note = '',
    this.registrar = '',
    this.dnsProvider = '',
    this.expiresAt,
  });

  /// 域名单个标签合法性校验正则（仅允许字母、数字与非首尾连字符）
  static final RegExp _domainLabelPattern = RegExp(
    r'^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$',
  );

  /// 顶级域纯数字排除正则
  static final RegExp _digitsOnlyPattern = RegExp(r'^\d+$');

  /// 常见权威名称服务器后缀与 DNS 服务商名称映射表
  static const List<({String suffix, String provider})> _nsProviderRules =
      <({String suffix, String provider})>[
        (suffix: '.ns.cloudflare.com', provider: 'Cloudflare'),
        (suffix: '.cloudflare.com', provider: 'Cloudflare'),
        (suffix: '.dnspod.net', provider: 'DNSPod'),
        (suffix: '.dnspod.com', provider: 'DNSPod'),
        (suffix: '.alidns.com', provider: 'Alibaba Cloud DNS'),
        (suffix: '.hichina.com', provider: 'Alibaba Cloud DNS'),
        (suffix: '.aliyundns.com', provider: 'Alibaba Cloud DNS'),
        (suffix: '.awsdns-', provider: 'AWS Route 53'),
        (suffix: '.porkbun.com', provider: 'Porkbun'),
        (suffix: '.registrar-servers.com', provider: 'Namecheap'),
        (suffix: '.domaincontrol.com', provider: 'GoDaddy'),
        (suffix: '.googledomains.com', provider: 'Google Cloud DNS'),
        (suffix: '.ns-cloud-', provider: 'Google Cloud DNS'),
        (suffix: '.digitalocean.com', provider: 'DigitalOcean'),
        (suffix: '.hetzner.com', provider: 'Hetzner'),
        (suffix: '.hetzner.de', provider: 'Hetzner'),
        (suffix: '.vercel-dns.com', provider: 'Vercel'),
        (suffix: '.nsone.net', provider: 'NS1'),
        (suffix: '.netlify.com', provider: 'Netlify'),
        (suffix: '.huaweicloud-dns.com', provider: 'Huawei Cloud DNS'),
        (suffix: '.huaweicloud-dns.net', provider: 'Huawei Cloud DNS'),
        (suffix: '.huaweicloud-dns.org', provider: 'Huawei Cloud DNS'),
        (suffix: '.vultr.com', provider: 'Vultr'),
        (suffix: '.linode.com', provider: 'Akamai / Linode'),
        (suffix: '.he.net', provider: 'Hurricane Electric'),
        (suffix: '.bunny.net', provider: 'Bunny DNS'),
        (suffix: '.dynadot.com', provider: 'Dynadot'),
        (suffix: '.gandi.net', provider: 'Gandi'),
        (suffix: '.name-services.com', provider: 'Enom'),
        (suffix: '.dns-parking.com', provider: 'Hostinger'),
        (suffix: '.azure-dns.com', provider: 'Azure DNS'),
        (suffix: '.azure-dns.net', provider: 'Azure DNS'),
      ];

  /// 从 JSON 映射表反序列化域名对象
  factory RegisteredDomain.fromJson(Map<String, dynamic> json) {
    final String rawExpiresAt = (json['expiresAt'] as String?)?.trim() ?? '';
    final DateTime? parsedExpiresAt = rawExpiresAt.isEmpty
        ? null
        : DateTime.tryParse(rawExpiresAt);

    return RegisteredDomain(
      id: (json['id'] as String?)?.trim() ?? '',
      domain: normalizeDomain((json['domain'] as String?) ?? ''),
      order: (json['order'] as int?) ?? 0,
      note: ((json['note'] as String?) ?? '').trim(),
      registrar: ((json['registrar'] as String?) ?? '').trim(),
      dnsProvider: ((json['dnsProvider'] as String?) ?? '').trim(),
      expiresAt: parsedExpiresAt,
    );
  }

  /// 域名条目唯一标识
  final String id;

  /// 规范化后的小写域名（如 `example.com`）
  final String domain;

  /// 展示顺序（升序排列）
  final int order;

  /// 用途或补充备注
  final String note;

  /// 可选注册商名称（如 `Cloudflare`、`Porkbun`）
  final String registrar;

  /// 可选 DNS 托管服务商名称
  final String dnsProvider;

  /// 可选域名到期时间
  final DateTime? expiresAt;

  /// 规范化用户输入的域名文本（剥离协议、路径、端口与尾部点号并转为小写）
  static String normalizeDomain(String raw) {
    String candidate = raw.trim();
    if (candidate.isEmpty) {
      return '';
    }

    // 兼容用户粘贴完整 URL 的情况，先提取主机名
    if (candidate.contains('://')) {
      final Uri? parsed = Uri.tryParse(candidate);
      if (parsed != null && parsed.host.isNotEmpty) {
        candidate = parsed.host;
      }
    } else {
      final int slashIndex = candidate.indexOf('/');
      if (slashIndex >= 0) {
        candidate = candidate.substring(0, slashIndex);
      }

      final int queryIndex = candidate.indexOf('?');
      if (queryIndex >= 0) {
        candidate = candidate.substring(0, queryIndex);
      }

      final int hashIndex = candidate.indexOf('#');
      if (hashIndex >= 0) {
        candidate = candidate.substring(0, hashIndex);
      }

      final int atIndex = candidate.lastIndexOf('@');
      if (atIndex >= 0) {
        candidate = candidate.substring(atIndex + 1);
      }

      // 剥离非 IPv6 主机后附带的端口（如 `example.com:443`）
      final int firstColon = candidate.indexOf(':');
      final int lastColon = candidate.lastIndexOf(':');
      if (firstColon > 0 && firstColon == lastColon) {
        candidate = candidate.substring(0, firstColon);
      }
    }

    candidate = candidate.trim().toLowerCase();
    while (candidate.endsWith('.')) {
      candidate = candidate.substring(0, candidate.length - 1);
    }

    return candidate;
  }

  /// 校验输入文本经规范化后是否为合法域名（排除纯 IPv4/IPv6 地址与非法标签）
  static bool isValidDomain(String raw) {
    final String normalized = normalizeDomain(raw);
    if (normalized.isEmpty ||
        normalized.length > 253 ||
        !normalized.contains('.') ||
        normalized.contains(':')) {
      return false;
    }

    if (InternetAddress.tryParse(normalized) != null) {
      return false;
    }

    final List<String> labels = normalized.split('.');
    if (labels.length < 2) {
      return false;
    }

    for (final String label in labels) {
      if (!_domainLabelPattern.hasMatch(label)) {
        return false;
      }
    }

    final String tld = labels.last;
    if (tld.length < 2 || _digitsOnlyPattern.hasMatch(tld)) {
      return false;
    }

    return true;
  }

  /// 从任意合法主机名推断根域名（保留常见二级公共后缀，如 `example.co.uk`）
  static String extractCandidateApexDomain(String rawHost) {
    final String normalized = normalizeDomain(rawHost);
    if (!isValidDomain(normalized)) {
      return '';
    }

    return PublicSuffixUtils.extractRegistrableDomain(normalized) ?? normalized;
  }

  /// 根据 RDAP 返回的权威名称服务器列表推断常见 DNS 托管服务商名称
  static String inferDnsProviderFromNameservers(List<String> nameservers) {
    for (final String rawNs in nameservers) {
      final String ns = normalizeDomain(rawNs);
      if (ns.isEmpty) {
        continue;
      }

      for (final ({String suffix, String provider}) rule in _nsProviderRules) {
        if (ns.contains(rule.suffix)) {
          return rule.provider;
        }
      }
    }

    return '';
  }

  /// 按本地自然日计算距离到期时间的剩余天数（无到期时间时为 `null`，负值表示已过期）
  int? get daysUntilExpiry {
    final DateTime? exp = expiresAt;
    if (exp == null) {
      return null;
    }

    final DateTime localExp = exp.toLocal();
    final DateTime now = DateTime.now();
    final DateTime expDate = DateTime(
      localExp.year,
      localExp.month,
      localExp.day,
    );
    final DateTime today = DateTime(now.year, now.month, now.day);
    return expDate.difference(today).inDays;
  }

  /// 序列化为 JSON 映射表
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'domain': domain,
      'order': order,
      if (note.isNotEmpty) 'note': note,
      if (registrar.isNotEmpty) 'registrar': registrar,
      if (dnsProvider.isNotEmpty) 'dnsProvider': dnsProvider,
      if (expiresAt != null) 'expiresAt': expiresAt!.toUtc().toIso8601String(),
    };
  }

  /// 返回修改指定字段后的副本
  ///
  /// [clearExpiresAt] 为 `true` 时显式清空到期时间。
  RegisteredDomain copyWith({
    String? id,
    String? domain,
    int? order,
    String? note,
    String? registrar,
    String? dnsProvider,
    DateTime? expiresAt,
    bool clearExpiresAt = false,
  }) {
    final DateTime? resolvedExpiresAt;
    if (clearExpiresAt) {
      resolvedExpiresAt = null;
    } else if (expiresAt != null) {
      resolvedExpiresAt = expiresAt;
    } else {
      resolvedExpiresAt = this.expiresAt;
    }

    return RegisteredDomain(
      id: id ?? this.id,
      domain: domain != null ? normalizeDomain(domain) : this.domain,
      order: order ?? this.order,
      note: note ?? this.note,
      registrar: registrar ?? this.registrar,
      dnsProvider: dnsProvider ?? this.dnsProvider,
      expiresAt: resolvedExpiresAt,
    );
  }
}
