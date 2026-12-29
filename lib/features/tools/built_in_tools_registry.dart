import 'package:material_ui/material_ui.dart';

import '../../data/models/tools_config.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../data/models/network_target_filter.dart';

/// 内置网络诊断工具展示元数据（用于工具总览与管理工具抽屉共享单一数据源）
class BuiltInToolMeta {
  /// 构造内置工具展示元数据
  const BuiltInToolMeta({
    required this.id,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isLocal,
    this.badge,
  });

  /// 内置工具固定标识（见 [BuiltInToolIds]）
  final String id;

  /// 工具图标
  final IconData icon;

  /// 本地化展示名称
  final String title;

  /// 本地化简短说明
  final String subtitle;

  /// 是否属于本地诊断工具（`false` 表示在线检测工具）
  final bool isLocal;

  /// 可选在线站点标识（如 `ip.net.coffee`）
  final String? badge;
}

/// 内置工具元数据与目标类型预设映射表
final class BuiltInToolsRegistry {
  /// 禁止实例化
  BuiltInToolsRegistry._();

  /// 构建全部 5 项内置本地诊断工具的元数据映射（`id -> meta`）
  static Map<String, BuiltInToolMeta> buildLocalMetaMap(AppLocalizations l10n) {
    return <String, BuiltInToolMeta>{
      BuiltInToolIds.localTcping: BuiltInToolMeta(
        id: BuiltInToolIds.localTcping,
        icon: Icons.speed_rounded,
        title: 'TCPing',
        subtitle: l10n.toolsCardTcpingDesc,
        isLocal: true,
      ),
      BuiltInToolIds.localDns: BuiltInToolMeta(
        id: BuiltInToolIds.localDns,
        icon: Icons.dns_outlined,
        title: 'DNS',
        subtitle: l10n.toolsCardDnsDesc,
        isLocal: true,
      ),
      BuiltInToolIds.localTls: BuiltInToolMeta(
        id: BuiltInToolIds.localTls,
        icon: Icons.verified_user_outlined,
        title: l10n.toolsTabTls,
        subtitle: l10n.toolsCardTlsDesc,
        isLocal: true,
      ),
      BuiltInToolIds.localLan: BuiltInToolMeta(
        id: BuiltInToolIds.localLan,
        icon: Icons.lan_outlined,
        title: l10n.toolsTabLan,
        subtitle: l10n.toolsCardLanDesc,
        isLocal: true,
      ),
      BuiltInToolIds.localRdap: BuiltInToolMeta(
        id: BuiltInToolIds.localRdap,
        icon: Icons.manage_search_rounded,
        title: l10n.toolsTabRdap,
        subtitle: l10n.toolsCardRdapDesc,
        isLocal: true,
      ),
      BuiltInToolIds.localWol: BuiltInToolMeta(
        id: BuiltInToolIds.localWol,
        icon: Icons.power_settings_new_rounded,
        title: l10n.toolsTabWol,
        subtitle: l10n.toolsCardWolDesc,
        isLocal: true,
      ),
    };
  }

  /// 构建全部 11 项内置在线检测工具的元数据映射（`id -> meta`）
  static Map<String, BuiltInToolMeta> buildOnlineMetaMap(
    AppLocalizations l10n,
  ) {
    return <String, BuiltInToolMeta>{
      BuiltInToolIds.onlineIpCoffee: BuiltInToolMeta(
        id: BuiltInToolIds.onlineIpCoffee,
        icon: Icons.radar_rounded,
        title: l10n.toolsTabIpCoffee,
        subtitle: l10n.toolsCardIpCoffeeDesc,
        isLocal: false,
        badge: 'ip.net.coffee',
      ),
      BuiltInToolIds.onlineTcpPingPe: BuiltInToolMeta(
        id: BuiltInToolIds.onlineTcpPingPe,
        icon: Icons.travel_explore_rounded,
        title: l10n.toolsTabTcpPingPe,
        subtitle: l10n.toolsCardTcpPingPeDesc,
        isLocal: false,
        badge: 'tcp.ping.pe',
      ),
      BuiltInToolIds.onlinePingPe: BuiltInToolMeta(
        id: BuiltInToolIds.onlinePingPe,
        icon: Icons.public_rounded,
        title: l10n.toolsTabPingPe,
        subtitle: l10n.toolsCardPingPeDesc,
        isLocal: false,
        badge: 'ping.pe',
      ),
      BuiltInToolIds.onlineItDog: BuiltInToolMeta(
        id: BuiltInToolIds.onlineItDog,
        icon: Icons.cell_tower_rounded,
        title: l10n.toolsTabItDog,
        subtitle: l10n.toolsCardItDogDesc,
        isLocal: false,
        badge: 'itdog.cn',
      ),
      BuiltInToolIds.onlineDnsChecker: BuiltInToolMeta(
        id: BuiltInToolIds.onlineDnsChecker,
        icon: Icons.dns_rounded,
        title: l10n.toolsTabDnsChecker,
        subtitle: l10n.toolsCardDnsCheckerDesc,
        isLocal: false,
        badge: 'dnschecker.org',
      ),
      BuiltInToolIds.onlineCloudflareSpeed: BuiltInToolMeta(
        id: BuiltInToolIds.onlineCloudflareSpeed,
        icon: Icons.network_check_rounded,
        title: l10n.toolsTabCloudflareSpeed,
        subtitle: l10n.toolsCardCloudflareSpeedDesc,
        isLocal: false,
        badge: 'speed.cloudflare.com',
      ),
      BuiltInToolIds.onlineBgpTools: BuiltInToolMeta(
        id: BuiltInToolIds.onlineBgpTools,
        icon: Icons.hub_outlined,
        title: l10n.toolsTabBgpTools,
        subtitle: l10n.toolsCardBgpToolsDesc,
        isLocal: false,
        badge: 'bgp.tools',
      ),
      BuiltInToolIds.onlineCheckHost: BuiltInToolMeta(
        id: BuiltInToolIds.onlineCheckHost,
        icon: Icons.language_rounded,
        title: l10n.toolsTabCheckHost,
        subtitle: l10n.toolsCardCheckHostDesc,
        isLocal: false,
        badge: 'check-host.net',
      ),
      BuiltInToolIds.onlineHttp3Check: BuiltInToolMeta(
        id: BuiltInToolIds.onlineHttp3Check,
        icon: Icons.bolt_rounded,
        title: l10n.toolsTabHttp3Check,
        subtitle: l10n.toolsCardHttp3CheckDesc,
        isLocal: false,
        badge: 'http3check.net',
      ),
      BuiltInToolIds.onlineTestIpv6: BuiltInToolMeta(
        id: BuiltInToolIds.onlineTestIpv6,
        icon: Icons.wifi_tethering_rounded,
        title: l10n.toolsTabTestIpv6,
        subtitle: l10n.toolsCardTestIpv6Desc,
        isLocal: false,
        badge: 'testipv6.cn',
      ),
      BuiltInToolIds.onlineIpLeak: BuiltInToolMeta(
        id: BuiltInToolIds.onlineIpLeak,
        icon: Icons.policy_outlined,
        title: l10n.toolsTabIpLeak,
        subtitle: l10n.toolsCardIpLeakDesc,
        isLocal: false,
        badge: 'ipleak.net',
      ),
    };
  }

  /// 将持久化目标类型预设标识映射为工作台目标选择器所需的枚举集合
  static Set<NetworkTargetKind> resolveTargetKinds(String preset) {
    if (preset == CustomToolTargetPreset.ipAndDomain) {
      return NetworkTargetFilterPresets.ipAndDomain;
    }
    if (preset == CustomToolTargetPreset.domainOnly) {
      return NetworkTargetFilterPresets.domainOnly;
    }
    if (preset == CustomToolTargetPreset.ipOnly) {
      return NetworkTargetFilterPresets.ipOnly;
    }
    if (preset == CustomToolTargetPreset.urlOnly) {
      return NetworkTargetFilterPresets.urlOnly;
    }

    return NetworkTargetFilterPresets.all;
  }
}
