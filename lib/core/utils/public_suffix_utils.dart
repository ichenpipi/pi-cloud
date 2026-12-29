import 'dart:io';

/// 域名二级公共后缀与注册根域提取工具
///
/// 统一维护常见二级公共后缀集合，供域名资产登记、RDAP/WHOIS 子域回退与认证门户
/// Cookie 根域计算共享，避免各模块维护分叉列表导致后缀识别不一致。
final class PublicSuffixUtils {
  /// 禁止实例化
  PublicSuffixUtils._();

  /// 常见二级公共后缀集合（全小写，供根域提取时保留完整公共后缀）
  static const Set<String> multiPartPublicSuffixes = <String>{
    'com.cn',
    'net.cn',
    'org.cn',
    'gov.cn',
    'edu.cn',
    'ac.cn',
    'co.uk',
    'org.uk',
    'gov.uk',
    'ac.uk',
    'me.uk',
    'com.hk',
    'org.hk',
    'net.hk',
    'edu.hk',
    'com.tw',
    'org.tw',
    'net.tw',
    'edu.tw',
    'idv.tw',
    'co.jp',
    'or.jp',
    'ne.jp',
    'go.jp',
    'ac.jp',
    'co.kr',
    'or.kr',
    'com.au',
    'net.au',
    'org.au',
    'com.sg',
    'org.sg',
    'com.br',
    'com.mx',
    'co.nz',
    'co.in',
    'co.za',
    'com.tr',
    'com.my',
    'com.vn',
    'com.ph',
    'co.id',
    'co.th',
  };

  /// 判断给定两段后缀（如 `com.cn`、`co.uk`）是否属于已知二级公共后缀
  static bool isMultiPartPublicSuffix(String suffix) {
    return multiPartPublicSuffixes.contains(suffix.trim().toLowerCase());
  }

  /// 从主机名提取可注册根域名（如 `auth.example.com.cn` -> `example.com.cn`）
  ///
  /// 当输入为纯 IPv4/IPv6 地址、单标签主机（如 `localhost`）或本身仅构成公共后缀时返回 `null`。
  static String? extractRegistrableDomain(String rawHost) {
    // 归一化首尾空白、大小写并去除末尾根点号
    String normalized = rawHost.trim().toLowerCase();
    while (normalized.endsWith('.')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }

    if (normalized.isEmpty ||
        !normalized.contains('.') ||
        normalized.contains(':')) {
      return null;
    }

    // 纯 IP 地址不存在可注册根域名
    if (InternetAddress.tryParse(normalized) != null) {
      return null;
    }

    // 拆分标签并识别二级公共后缀
    final List<String> labels = normalized
        .split('.')
        .where((String part) => part.isNotEmpty)
        .toList(growable: false);
    if (labels.length < 2) {
      return null;
    }

    final String lastTwo = '${labels[labels.length - 2]}.${labels.last}';
    if (multiPartPublicSuffixes.contains(lastTwo)) {
      if (labels.length < 3) {
        return null;
      }

      return '${labels[labels.length - 3]}.$lastTwo';
    }

    return lastTwo;
  }

  /// 从多级子域名提取用于查询回退的注册根域
  ///
  /// 若输入本身已是注册根域或不属于可回退的多级域名，返回 `null`。
  static String? extractApexSubdomainFallback(String domain) {
    // 归一化输入并计算对应注册根域
    String normalized = domain.trim().toLowerCase();
    while (normalized.endsWith('.')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }

    final String? registrable = extractRegistrableDomain(normalized);
    if (registrable == null || registrable == normalized) {
      return null;
    }

    return registrable;
  }
}
