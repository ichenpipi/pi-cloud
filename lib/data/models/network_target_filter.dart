import 'dart:io';

import '../repositories/catalog_repository.dart';
import 'registered_domain.dart';
import 'server_category.dart';
import 'service_item.dart';
import 'ssh_host.dart';

/// 网络诊断目标类型枚举
///
/// 支持通过 `Set<NetworkTargetKind>` 任意组合（如 `{ip, domain}`、`{url}`），
/// 由各诊断工具按实际输入契约声明允许展示的候选目标类型。
enum NetworkTargetKind {
  /// 域名目标（已登记域名，或主机地址为域名的服务与 SSH 主机）
  domain,

  /// IP 地址目标（合法 IPv4 / IPv6 的 SSH 主机或服务）
  ip,

  /// Web 网址目标（已配置的 HTTP / HTTPS 服务条目）
  url,
}

/// 常用网络诊断目标类型组合预设
final class NetworkTargetFilterPresets {
  /// 禁止实例化
  NetworkTargetFilterPresets._();

  /// 全部目标类型（域名 + IP + 网址）
  static const Set<NetworkTargetKind> all = <NetworkTargetKind>{
    NetworkTargetKind.domain,
    NetworkTargetKind.ip,
    NetworkTargetKind.url,
  };

  /// 域名与 IP 组合（适用于 Ping、RDAP 等接受主机名或 IP 的工具）
  static const Set<NetworkTargetKind> ipAndDomain = <NetworkTargetKind>{
    NetworkTargetKind.ip,
    NetworkTargetKind.domain,
  };

  /// 仅域名目标（适用于 DNS、TLS 证书、DNSChecker、HTTP3Check）
  static const Set<NetworkTargetKind> domainOnly = <NetworkTargetKind>{
    NetworkTargetKind.domain,
  };

  /// 仅 IP 地址目标（适用于 BGP.tools 前缀查询）
  static const Set<NetworkTargetKind> ipOnly = <NetworkTargetKind>{
    NetworkTargetKind.ip,
  };

  /// 仅 Web 网址目标（适用于 Check-Host HTTP 等要求传入网址的工具）
  static const Set<NetworkTargetKind> urlOnly = <NetworkTargetKind>{
    NetworkTargetKind.url,
  };
}

/// 经过目标类型过滤后的分类服务分组
class FilteredServiceCategoryGroup {
  /// 构造过滤后的分类服务分组
  const FilteredServiceCategoryGroup({
    required this.category,
    required this.services,
  });

  /// 所属服务器分类
  final ServerCategory category;

  /// 该分类下符合过滤条件的服务列表
  final List<ServiceItem> services;
}

/// 经过目标类型过滤后的全部候选目标集合
class FilteredNetworkTargets {
  /// 构造过滤结果集合
  const FilteredNetworkTargets({
    required this.domains,
    required this.sshHosts,
    required this.serviceGroups,
    required this.orphanServices,
  });

  /// 符合条件的已登记域名列表
  final List<RegisteredDomain> domains;

  /// 符合条件的 SSH 主机列表
  final List<SshHost> sshHosts;

  /// 符合条件的已分组服务列表（不含空分类）
  final List<FilteredServiceCategoryGroup> serviceGroups;

  /// 符合条件但未匹配已知分类的孤立服务列表
  final List<ServiceItem> orphanServices;

  /// 是否存在任意服务条目（含已分组与孤立服务）
  bool get hasServices => serviceGroups.isNotEmpty || orphanServices.isNotEmpty;

  /// 过滤后是否无任何可选目标
  bool get isEmpty => domains.isEmpty && sshHosts.isEmpty && !hasServices;
}

/// 清洗主机字符串以便识别 IPv4 / IPv6（去除首尾空白与 IPv6 方括号）
String _stripHostBrackets(String rawHost) {
  String clean = rawHost.trim();
  if (clean.startsWith('[') && clean.endsWith(']') && clean.length > 2) {
    clean = clean.substring(1, clean.length - 1).trim();
  }

  return clean;
}

/// 判断给定主机文本是否为合法 IPv4 或 IPv6 地址
bool isIpAddressHost(String rawHost) {
  final String clean = _stripHostBrackets(rawHost);
  if (clean.isEmpty) {
    return false;
  }

  return InternetAddress.tryParse(clean) != null;
}

/// 识别纯主机地址（SSH 主机或裸主机名）所属的目标类型集合
Set<NetworkTargetKind> classifyHostTargetKinds(String rawHost) {
  final String clean = _stripHostBrackets(rawHost);
  if (clean.isEmpty) {
    return const <NetworkTargetKind>{};
  }

  if (InternetAddress.tryParse(clean) != null) {
    return const <NetworkTargetKind>{NetworkTargetKind.ip};
  }

  return const <NetworkTargetKind>{NetworkTargetKind.domain};
}

/// 识别已配置 Web 服务所属的目标类型集合（含 `url`，并按主机形态附带 `ip` 或 `domain`）
Set<NetworkTargetKind> classifyServiceTargetKinds(ServiceItem service) {
  final Uri? uri = Uri.tryParse(service.url.trim());
  if (uri == null) {
    return const <NetworkTargetKind>{};
  }

  final Set<NetworkTargetKind> kinds = <NetworkTargetKind>{};
  final String scheme = uri.scheme.toLowerCase();
  if ((scheme == 'http' || scheme == 'https') && uri.host.isNotEmpty) {
    kinds.add(NetworkTargetKind.url);
  }

  if (uri.host.isNotEmpty) {
    kinds.addAll(classifyHostTargetKinds(uri.host));
  }

  return kinds;
}

/// 判断目标条目具备的类型集合是否命中允许的类型组合
bool matchesNetworkTargetKinds({
  required Set<NetworkTargetKind> itemKinds,
  required Set<NetworkTargetKind> allowedKinds,
}) {
  if (itemKinds.isEmpty) {
    return false;
  }

  if (allowedKinds.isEmpty) {
    return true;
  }

  for (final NetworkTargetKind kind in itemKinds) {
    if (allowedKinds.contains(kind)) {
      return true;
    }
  }

  return false;
}

/// 按允许的目标类型组合筛选已登记域名、SSH 主机与服务目录（自动剔除空分类）
FilteredNetworkTargets filterSavedNetworkTargets({
  required List<RegisteredDomain> registeredDomains,
  required List<SshHost> sshHosts,
  required CatalogData? catalog,
  required Set<NetworkTargetKind> allowedKinds,
}) {
  final Set<NetworkTargetKind> effectiveKinds = allowedKinds.isEmpty
      ? NetworkTargetFilterPresets.all
      : allowedKinds;

  // 1. 过滤已登记域名（每条已登记域名均具备 domain 类型）
  final List<RegisteredDomain> matchedDomains =
      effectiveKinds.contains(NetworkTargetKind.domain)
      ? List<RegisteredDomain>.from(registeredDomains)
      : const <RegisteredDomain>[];

  // 2. 过滤 SSH 主机（按 host 是 IP 还是域名匹配）
  final List<SshHost> matchedHosts = <SshHost>[];
  for (final SshHost host in sshHosts) {
    final Set<NetworkTargetKind> kinds = classifyHostTargetKinds(host.host);
    if (matchesNetworkTargetKinds(
      itemKinds: kinds,
      allowedKinds: effectiveKinds,
    )) {
      matchedHosts.add(host);
    }
  }

  // 3. 过滤已配置服务并按原分类顺序分组，跳过筛选后为空的分类
  final List<FilteredServiceCategoryGroup> matchedGroups =
      <FilteredServiceCategoryGroup>[];
  final List<ServiceItem> matchedOrphans = <ServiceItem>[];

  if (catalog != null && catalog.services.isNotEmpty) {
    final Set<String> groupedIds = <String>{};
    for (final ServerCategory category in catalog.categories) {
      final List<ServiceItem> categoryServices = catalog.servicesInCategory(
        category.id,
      );
      final List<ServiceItem> kept = <ServiceItem>[];
      for (final ServiceItem svc in categoryServices) {
        groupedIds.add(svc.id);
        final Set<NetworkTargetKind> kinds = classifyServiceTargetKinds(svc);
        if (matchesNetworkTargetKinds(
          itemKinds: kinds,
          allowedKinds: effectiveKinds,
        )) {
          kept.add(svc);
        }
      }

      if (kept.isNotEmpty) {
        matchedGroups.add(
          FilteredServiceCategoryGroup(category: category, services: kept),
        );
      }
    }

    for (final ServiceItem svc in catalog.services) {
      if (groupedIds.contains(svc.id)) {
        continue;
      }

      final Set<NetworkTargetKind> kinds = classifyServiceTargetKinds(svc);
      if (matchesNetworkTargetKinds(
        itemKinds: kinds,
        allowedKinds: effectiveKinds,
      )) {
        matchedOrphans.add(svc);
      }
    }
  }

  return FilteredNetworkTargets(
    domains: matchedDomains,
    sshHosts: matchedHosts,
    serviceGroups: matchedGroups,
    orphanServices: matchedOrphans,
  );
}
