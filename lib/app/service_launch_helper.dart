import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/utils/url_utils.dart';
import '../data/models/server_category.dart';
import '../data/models/service_item.dart';
import 'providers.dart';

/// 统一服务打开入口助手
///
/// 收敛服务列表、桌面快捷方式与监控详情页的服务打开行为，统一遵循条目的外部浏览器偏好、
/// 分类徽章前缀、同源认证门户关联及桌面版模式偏好。
final class ServiceLaunchHelper {
  /// 禁止实例化
  ServiceLaunchHelper._();

  /// 按服务配置在外部浏览器或内置多标签工作台中打开指定服务
  static Future<void> openService(
    BuildContext context,
    WidgetRef ref, {
    required ServiceItem service,
    ServerCategory? category,
  }) async {
    // 外部浏览器偏好直接交由系统浏览器打开
    if (service.openMode == ServiceOpenMode.externalBrowser) {
      await UrlUtils.launchExternalUrl(context, service.url);
      return;
    }

    // 拼接分类徽章前缀并判定是否与分类认证门户同源
    final String badge = (category?.badge ?? '').trim();
    final String title =
        badge.isNotEmpty &&
            !service.name.toUpperCase().startsWith(badge.toUpperCase())
        ? '$badge ${service.name}'
        : service.name;
    final bool isAuthPortal =
        category != null &&
        UrlUtils.isSameOrigin(service.url, category.authPortalUrl);

    ref
        .read(workbenchProvider.notifier)
        .openTab(
          title: title,
          url: service.url,
          serviceId: service.id,
          authCategoryId: isAuthPortal ? category.id : null,
          desktopMode: service.preferDesktopMode,
        );
  }
}
