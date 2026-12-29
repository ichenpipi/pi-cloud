import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/app/providers.dart';
import 'package:pi_cloud_app/core/storage/app_storage.dart';
import 'package:pi_cloud_app/core/web/webview_user_agent.dart';
import 'package:pi_cloud_app/data/models/app_settings.dart';

/// 构造挂载临时存储且预置 [maxActiveTabs] 的测试容器
Future<ProviderContainer> _createWorkbenchContainer({
  int maxActiveTabs = 3,
}) async {
  final Directory tempDir = await Directory.systemTemp.createTemp(
    'picloud_workbench_test_',
  );
  addTearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  final AppStorage storage = AppStorage(
    directoryProvider: () async => tempDir,
  );
  await storage.writeJsonObject(
    'settings_v1.json',
    AppSettings(maxActiveTabs: maxActiveTabs).toJson(),
  );

  final ProviderContainer container = ProviderContainer(
    overrides: [appStorageProvider.overrideWithValue(storage)],
  );
  addTearDown(container.dispose);

  // 确保全局设置异步加载完成后再操作工作台上限逻辑
  await container.read(settingsProvider.future);
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlutterSecureStorage.setMockInitialValues(<String, String>{});

  group('WorkbenchNotifier 标签复用、LRU 淘汰与浮层生命周期', () {
    test('同 serviceId 复用已有标签且 navigateOnReuse 下发递增导航请求', () async {
      final ProviderContainer container = await _createWorkbenchContainer();
      final WorkbenchNotifier notifier = container.read(
        workbenchProvider.notifier,
      );

      notifier.openTab(
        title: 'TCPing Online',
        url: 'https://tcp.ping.pe/',
        homeUrl: 'https://tcp.ping.pe/',
        serviceId: 'tool:https://tcp.ping.pe/',
      );
      final WorkbenchState afterFirst = container.read(workbenchProvider);
      expect(afterFirst.tabs.length, 1);
      expect(afterFirst.isOpen, isTrue);
      expect(afterFirst.isVisible, isTrue);
      expect(afterFirst.pendingNavigation, isNull);
      final String tabId = afterFirst.tabs.first.id;

      // 普通复用不产生额外跳转指令
      notifier.openTab(
        title: 'TCPing Online',
        url: 'https://tcp.ping.pe/example.com:443',
        homeUrl: 'https://tcp.ping.pe/',
        serviceId: 'tool:https://tcp.ping.pe/',
        navigateOnReuse: false,
      );
      expect(container.read(workbenchProvider).tabs.length, 1);
      expect(container.read(workbenchProvider).pendingNavigation, isNull);

      // 带入新目标且 navigateOnReuse=true 时下发一次性导航请求并递增版本号
      notifier.openTab(
        title: 'TCPing Online',
        url: 'https://tcp.ping.pe/example.com:443',
        homeUrl: 'https://tcp.ping.pe/',
        serviceId: 'tool:https://tcp.ping.pe/',
        navigateOnReuse: true,
      );
      final WorkbenchState afterReuse = container.read(workbenchProvider);
      expect(afterReuse.tabs.length, 1);
      expect(afterReuse.activeTabId, tabId);
      expect(
        afterReuse.activeTab?.currentUrl,
        'https://tcp.ping.pe/example.com:443',
      );
      expect(afterReuse.pendingNavigation?.tabId, tabId);
      expect(
        afterReuse.pendingNavigation?.url,
        'https://tcp.ping.pe/example.com:443',
      );
      expect(afterReuse.pendingNavigation?.revision, 1);
    });

    test('超出 maxActiveTabs 时按 LRU 淘汰最久未访问标签并发出淘汰提示事件', () async {
      final ProviderContainer container = await _createWorkbenchContainer(
        maxActiveTabs: 2,
      );
      final WorkbenchNotifier notifier = container.read(
        workbenchProvider.notifier,
      );

      notifier.openTab(title: 'First', url: 'https://a.example.com');
      final String firstId = container.read(workbenchProvider).activeTabId!;
      await Future<void>.delayed(const Duration(milliseconds: 25));

      notifier.openTab(title: 'Second', url: 'https://b.example.com');
      await Future<void>.delayed(const Duration(milliseconds: 25));

      // 重新选中 First 使其成为最近访问标签，预期淘汰 Second 而非 First
      notifier.selectTab(firstId);
      await Future<void>.delayed(const Duration(milliseconds: 25));

      notifier.openTab(title: 'Third', url: 'https://c.example.com');

      final WorkbenchState state = container.read(workbenchProvider);
      expect(state.tabs.length, 2);
      expect(
        state.tabs.map((WorkbenchTab t) => t.title).toList(),
        <String>['First', 'Third'],
      );
      expect(state.lastEvictedEvent, isNotNull);
      expect(state.lastEvictedEvent!.evictedTitle, 'Second');
      expect(state.lastEvictedEvent!.evictedCount, 1);
      expect(state.lastEvictedEvent!.maxTabs, 2);
      expect(state.lastEvictedEvent!.revision, 1);
    });

    test('收起浮层、展开工作台以及关闭标签应正确维护激活页与可见性', () async {
      final ProviderContainer container = await _createWorkbenchContainer(
        maxActiveTabs: 4,
      );
      final WorkbenchNotifier notifier = container.read(
        workbenchProvider.notifier,
      );

      // 无标签时打开浮层不生效
      notifier.open();
      expect(container.read(workbenchProvider).isOpen, isFalse);

      notifier.openTab(title: 'Tab 1', url: 'https://one.example.com');
      final String id1 = container.read(workbenchProvider).activeTabId!;
      await Future<void>.delayed(const Duration(milliseconds: 5));

      notifier.openTab(title: 'Tab 2', url: 'https://two.example.com');
      final String id2 = container.read(workbenchProvider).activeTabId!;
      notifier.setFullscreen(true);

      // 收起工作台时同步退出全屏
      notifier.minimize();
      expect(container.read(workbenchProvider).isOpen, isFalse);
      expect(container.read(workbenchProvider).isFullscreen, isFalse);

      // 重新展开浮层
      notifier.open();
      expect(container.read(workbenchProvider).isOpen, isTrue);

      // 关闭当前激活标签后回切到最近访问的剩余标签
      notifier.closeTab(id2);
      expect(container.read(workbenchProvider).activeTabId, id1);
      expect(container.read(workbenchProvider).isOpen, isTrue);

      // 关闭最后一个标签后自动收起工作台并清空激活 ID
      notifier.closeTab(id1);
      final WorkbenchState emptyState = container.read(workbenchProvider);
      expect(emptyState.tabs, isEmpty);
      expect(emptyState.activeTabId, isNull);
      expect(emptyState.isOpen, isFalse);
      expect(emptyState.isVisible, isFalse);
    });

    test('单标签桌面模式与固定 UA 预设切换应保持状态一致', () async {
      final ProviderContainer container = await _createWorkbenchContainer();
      final WorkbenchNotifier notifier = container.read(
        workbenchProvider.notifier,
      );

      notifier.openTab(title: 'Panel', url: 'https://panel.example.com');
      final String tabId = container.read(workbenchProvider).activeTabId!;

      // 应用固定桌面预设应同步开启桌面版标记
      notifier.setTabUserAgentOverride(
        tabId,
        followGlobal: false,
        preset: WebViewUserAgent.presetChromeDesktop,
        customUserAgent: '',
      );
      WorkbenchTab tab = container.read(workbenchProvider).activeTab!;
      expect(tab.isDesktopMode, isTrue);
      expect(
        tab.userAgentPresetOverride,
        WebViewUserAgent.presetChromeDesktop,
      );

      // 手动关闭桌面模式时同步清除冲突的固定桌面预设覆盖
      notifier.toggleDesktopMode(tabId);
      tab = container.read(workbenchProvider).activeTab!;
      expect(tab.isDesktopMode, isFalse);
      expect(tab.userAgentPresetOverride, isNull);
    });
  });
}
