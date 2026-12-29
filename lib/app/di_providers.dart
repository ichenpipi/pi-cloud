import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/storage/app_storage.dart';
import '../data/network/service_probe_client.dart';
import '../data/repositories/auth_repository.dart';
import '../data/repositories/beszel_repository.dart';
import '../data/repositories/catalog_repository.dart';
import '../data/repositories/domain_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/terminal_repository.dart';
import '../data/repositories/tools_repository.dart';
import '../data/repositories/unified_profile_service.dart';
import '../data/repositories/wol_repository.dart';

/// 底部一级导航页索引常量
final class AppTabIndex {
  /// 禁止实例化
  AppTabIndex._();

  /// 服务目录页
  static const int services = 0;

  /// 原生 SSH 终端与 SFTP
  static const int terminal = 1;

  /// 服务器资源监控
  static const int monitor = 2;

  /// 全局设置页
  static const int settings = 3;
}

/// 本地文件存储 Provider
final Provider<AppStorage> appStorageProvider = Provider<AppStorage>((Ref ref) {
  return AppStorage();
});

/// 目录仓库 Provider
final Provider<CatalogRepository> catalogRepositoryProvider =
    Provider<CatalogRepository>((Ref ref) {
      return CatalogRepository(storage: ref.watch(appStorageProvider));
    });

/// 已登记域名仓库 Provider
final Provider<DomainRepository> domainRepositoryProvider =
    Provider<DomainRepository>((Ref ref) {
      return DomainRepository(storage: ref.watch(appStorageProvider));
    });

/// 设置仓库 Provider
final Provider<SettingsRepository> settingsRepositoryProvider =
    Provider<SettingsRepository>((Ref ref) {
      return SettingsRepository(storage: ref.watch(appStorageProvider));
    });

/// 登录会话与凭据仓库 Provider
final Provider<AuthRepository> authRepositoryProvider =
    Provider<AuthRepository>((Ref ref) {
      return AuthRepository();
    });

/// Beszel 监控仓库 Provider
final Provider<BeszelRepository> beszelRepositoryProvider =
    Provider<BeszelRepository>((Ref ref) {
      return BeszelRepository(
        authRepository: ref.watch(authRepositoryProvider),
      );
    });

/// SSH 终端主机、常用指令与凭据仓库 Provider
final Provider<TerminalRepository> terminalRepositoryProvider =
    Provider<TerminalRepository>((Ref ref) {
      return TerminalRepository(storage: ref.watch(appStorageProvider));
    });

/// 网络诊断工具箱配置仓库 Provider
final Provider<ToolsRepository> toolsRepositoryProvider =
    Provider<ToolsRepository>((Ref ref) {
      return ToolsRepository(storage: ref.watch(appStorageProvider));
    });

/// 局域网唤醒（WoL）设备仓库 Provider
final Provider<WolRepository> wolRepositoryProvider = Provider<WolRepository>(
  (Ref ref) {
    return WolRepository(storage: ref.watch(appStorageProvider));
  },
);

/// 并发测活与证书检测客户端 Provider
final Provider<ServiceProbeClient> serviceProbeClientProvider =
    Provider<ServiceProbeClient>((Ref ref) {
      return ServiceProbeClient();
    });

/// 统一配置包（Schema v1）导入导出服务 Provider
final Provider<UnifiedProfileService> unifiedProfileServiceProvider =
    Provider<UnifiedProfileService>((Ref ref) {
      return UnifiedProfileService(
        storage: ref.watch(appStorageProvider),
        catalogRepository: ref.watch(catalogRepositoryProvider),
        domainRepository: ref.watch(domainRepositoryProvider),
        terminalRepository: ref.watch(terminalRepositoryProvider),
        settingsRepository: ref.watch(settingsRepositoryProvider),
        authRepository: ref.watch(authRepositoryProvider),
        toolsRepository: ref.watch(toolsRepositoryProvider),
        wolRepository: ref.watch(wolRepositoryProvider),
      );
    });

/// 底部一级导航索引状态控制器
class NavigationIndexNotifier extends Notifier<int> {
  @override
  int build() {
    return AppTabIndex.services;
  }

  /// 切换当前一级页索引
  void setIndex(int index) {
    state = index;
  }
}

/// 底部一级导航索引 Provider（见 [AppTabIndex]）
final NotifierProvider<NavigationIndexNotifier, int> navigationIndexProvider =
    NotifierProvider<NavigationIndexNotifier, int>(NavigationIndexNotifier.new);

/// 服务页顶栏搜索展开状态控制器（用于主壳协同判断返回键归属）
class ServicesSearchActiveNotifier extends Notifier<bool> {
  @override
  bool build() {
    return false;
  }

  /// 更新服务页搜索展开状态
  void setActive(bool active) {
    if (state == active) {
      return;
    }

    state = active;
  }
}

/// 服务页顶栏搜索是否处于展开状态 Provider
final NotifierProvider<ServicesSearchActiveNotifier, bool>
servicesSearchActiveProvider =
    NotifierProvider<ServicesSearchActiveNotifier, bool>(
      ServicesSearchActiveNotifier.new,
    );

/// 悬浮后台会话入口展开状态控制器（由应用主壳与悬浮组件共享）
class FloatingDockMenuOpenNotifier extends Notifier<bool> {
  @override
  bool build() {
    return false;
  }

  /// 切换悬浮后台会话菜单的展开状态
  void toggle() {
    state = !state;
  }

  /// 显式设置悬浮后台会话菜单的展开状态
  void setOpen(bool open) {
    if (state == open) {
      return;
    }

    state = open;
  }
}

/// 悬浮后台会话菜单当前是否处于展开状态 Provider
final NotifierProvider<FloatingDockMenuOpenNotifier, bool>
floatingDockMenuOpenProvider =
    NotifierProvider<FloatingDockMenuOpenNotifier, bool>(
      FloatingDockMenuOpenNotifier.new,
    );
