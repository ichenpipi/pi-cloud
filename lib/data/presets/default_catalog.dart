import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_l10n.dart';
import '../../l10n/generated/app_localizations.dart';
import '../models/server_category.dart';
import '../models/service_item.dart';

/// 预置服务器目录快照
class DefaultCatalogSnapshot {
  /// 构造目录快照
  const DefaultCatalogSnapshot({
    required this.categories,
    required this.services,
  });

  /// 默认分类列表
  final List<ServerCategory> categories;

  /// 默认服务列表
  final List<ServiceItem> services;
}

/// 服务预设图标与分类配色注册表
final class ServiceIconRegistry {
  /// 禁止实例化
  ServiceIconRegistry._();

  /// 可选服务图标映射表（键名 -> Material 图标）
  static const Map<String, IconData> icons = <String, IconData>{
    'public': Icons.public_rounded,
    'shield': Icons.verified_user_rounded,
    'monitor': Icons.monitor_heart_rounded,
    'cloud': Icons.cloud_done_rounded,
    'hub': Icons.hub_rounded,
    'tune': Icons.tune_rounded,
    'router': Icons.router_rounded,
    'dashboard': Icons.dashboard_rounded,
    'speed': Icons.speed_rounded,
    'swap': Icons.swap_horiz_rounded,
    'terminal': Icons.terminal_rounded,
    'storage': Icons.dns_rounded,
  };

  /// 按键名获取图标的本地化展示名称
  static String resolveLabel(String key, [AppLocalizations? l10n]) {
    final AppLocalizations strings = l10n ?? AppL10n.current;
    switch (key) {
      case 'public':
        return strings.iconLabelPublic;
      case 'shield':
        return strings.iconLabelShield;
      case 'monitor':
        return strings.iconLabelMonitor;
      case 'cloud':
        return strings.iconLabelCloud;
      case 'hub':
        return strings.iconLabelHub;
      case 'tune':
        return strings.iconLabelTune;
      case 'router':
        return strings.iconLabelRouter;
      case 'dashboard':
        return strings.iconLabelDashboard;
      case 'speed':
        return strings.iconLabelSpeed;
      case 'swap':
        return strings.iconLabelSwap;
      case 'terminal':
        return strings.iconLabelTerminal;
      case 'storage':
        return strings.iconLabelStorage;
      default:
        return key;
    }
  }

  /// 可选分类主题色板
  static const List<int> categoryColors = <int>[
    0xFF0F766E,
    0xFF2563EB,
    0xFFD97706,
    0xFF7C3AED,
    0xFFDC2626,
    0xFF059669,
    0xFF0284C7,
    0xFF475569,
  ];

  /// 按键名获取图标，未命中时回退至默认地球图标
  static IconData resolveIcon(String key) {
    final IconData? icon = icons[key];
    if (icon != null) {
      return icon;
    }

    return Icons.public_rounded;
  }
}

/// 默认服务器与服务清单生成器
///
/// 首次启动默认返回空目录，由用户手动创建或通过统一配置 JSON 按需导入。
final class DefaultCatalog {
  /// 禁止实例化
  DefaultCatalog._();

  /// 生成初始空目录快照
  static DefaultCatalogSnapshot build() {
    return const DefaultCatalogSnapshot(
      categories: <ServerCategory>[],
      services: <ServiceItem>[],
    );
  }
}
