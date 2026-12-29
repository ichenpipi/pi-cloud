import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/app/providers.dart';
import 'package:pi_cloud_app/app/widgets/floating_sessions_dock.dart';

void main() {
  group('FloatingSessionsDock.shouldShow 显隐判定矩阵', () {
    test('无任何网页标签且无终端会话时在所有一级页面均隐藏', () {
      for (final int tabIndex in <int>[
        AppTabIndex.services,
        AppTabIndex.terminal,
        AppTabIndex.monitor,
        AppTabIndex.settings,
      ]) {
        expect(
          FloatingSessionsDock.shouldShow(
            tabCount: 0,
            sessionCount: 0,
            isWorkbenchVisible: false,
            currentTabIndex: tabIndex,
            terminalShowHostList: true,
            terminalIsFullscreen: false,
          ),
          isFalse,
        );
      }
    });

    test('工作台展开或终端沉浸全屏时始终隐藏', () {
      expect(
        FloatingSessionsDock.shouldShow(
          tabCount: 2,
          sessionCount: 2,
          isWorkbenchVisible: true,
          currentTabIndex: AppTabIndex.services,
          terminalShowHostList: true,
          terminalIsFullscreen: false,
        ),
        isFalse,
      );

      expect(
        FloatingSessionsDock.shouldShow(
          tabCount: 2,
          sessionCount: 2,
          isWorkbenchVisible: false,
          currentTabIndex: AppTabIndex.terminal,
          terminalShowHostList: false,
          terminalIsFullscreen: true,
        ),
        isFalse,
      );

      // 终端处于全屏态但用户已切至服务/监控/设置页时，悬浮入口应保持可见
      expect(
        FloatingSessionsDock.shouldShow(
          tabCount: 1,
          sessionCount: 1,
          isWorkbenchVisible: false,
          currentTabIndex: AppTabIndex.services,
          terminalShowHostList: false,
          terminalIsFullscreen: true,
        ),
        isTrue,
      );
    });

    test('在服务、监控、设置页及终端主机列表态下任意保活项均显示', () {
      final List<({int tabIndex, bool showHostList})> contexts =
          <({int tabIndex, bool showHostList})>[
            (tabIndex: AppTabIndex.services, showHostList: false),
            (tabIndex: AppTabIndex.monitor, showHostList: false),
            (tabIndex: AppTabIndex.settings, showHostList: false),
            (tabIndex: AppTabIndex.terminal, showHostList: true),
          ];

      for (final ({int tabIndex, bool showHostList}) ctx in contexts) {
        // 仅网页标签
        expect(
          FloatingSessionsDock.shouldShow(
            tabCount: 1,
            sessionCount: 0,
            isWorkbenchVisible: false,
            currentTabIndex: ctx.tabIndex,
            terminalShowHostList: ctx.showHostList,
            terminalIsFullscreen: false,
          ),
          isTrue,
        );

        // 仅终端会话
        expect(
          FloatingSessionsDock.shouldShow(
            tabCount: 0,
            sessionCount: 1,
            isWorkbenchVisible: false,
            currentTabIndex: ctx.tabIndex,
            terminalShowHostList: ctx.showHostList,
            terminalIsFullscreen: false,
          ),
          isTrue,
        );

        // 网页与终端共存
        expect(
          FloatingSessionsDock.shouldShow(
            tabCount: 2,
            sessionCount: 3,
            isWorkbenchVisible: false,
            currentTabIndex: ctx.tabIndex,
            terminalShowHostList: ctx.showHostList,
            terminalIsFullscreen: false,
          ),
          isTrue,
        );
      }
    });

    test('处于终端交互视图时仅终端隐藏，存在后台网页标签时显示', () {
      // 仅终端会话时隐藏，避免遮挡终端输出
      expect(
        FloatingSessionsDock.shouldShow(
          tabCount: 0,
          sessionCount: 2,
          isWorkbenchVisible: false,
          currentTabIndex: AppTabIndex.terminal,
          terminalShowHostList: false,
          terminalIsFullscreen: false,
        ),
        isFalse,
      );

      // 同时存在后台网页标签时显示，支持从终端一键切回工作台
      expect(
        FloatingSessionsDock.shouldShow(
          tabCount: 1,
          sessionCount: 2,
          isWorkbenchVisible: false,
          currentTabIndex: AppTabIndex.terminal,
          terminalShowHostList: false,
          terminalIsFullscreen: false,
        ),
        isTrue,
      );
    });
  });

  group('floatingDockMenuOpenProvider 状态控制器', () {
    test('默认收起并支持 toggle 与 setOpen 幂等切换', () {
      final ProviderContainer container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(floatingDockMenuOpenProvider), isFalse);

      container.read(floatingDockMenuOpenProvider.notifier).toggle();
      expect(container.read(floatingDockMenuOpenProvider), isTrue);

      container.read(floatingDockMenuOpenProvider.notifier).toggle();
      expect(container.read(floatingDockMenuOpenProvider), isFalse);

      container.read(floatingDockMenuOpenProvider.notifier).setOpen(true);
      expect(container.read(floatingDockMenuOpenProvider), isTrue);

      container.read(floatingDockMenuOpenProvider.notifier).setOpen(true);
      expect(container.read(floatingDockMenuOpenProvider), isTrue);

      container.read(floatingDockMenuOpenProvider.notifier).setOpen(false);
      expect(container.read(floatingDockMenuOpenProvider), isFalse);
    });
  });
}
