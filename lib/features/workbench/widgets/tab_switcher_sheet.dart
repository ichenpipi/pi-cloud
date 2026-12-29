import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/di_providers.dart';
import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../workbench_controller.dart';
import 'workbench_tab_tile.dart';

/// 底部多标签管理抽屉（支持切页、左右滑动关闭与一键清空）
class TabSwitcherSheet extends ConsumerWidget {
  /// 构造标签管理抽屉
  const TabSwitcherSheet({super.key});

  /// 弹出底部多标签管理抽屉
  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (BuildContext _) {
        return const TabSwitcherSheet();
      },
    );
  }

  /// 构建左右滑动关闭时的背景指示条
  Widget _buildDismissBackground(Alignment alignment) {
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppTheme.statusError.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(Icons.close_rounded, color: AppTheme.statusError),
    );
  }

  /// 关闭单个标签，并在列表清空时自动收起抽屉
  void _closeTab(BuildContext context, WidgetRef ref, String tabId) {
    ref.read(workbenchProvider.notifier).closeTab(tabId);
    if (ref.read(workbenchProvider).tabs.isEmpty && context.mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final WorkbenchState state = ref.watch(workbenchProvider);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                context.l10n.tabSwitcherTitle(state.tabs.length),
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  ref.read(workbenchProvider.notifier).minimize();
                  ref
                      .read(navigationIndexProvider.notifier)
                      .setIndex(AppTabIndex.services);
                },
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(context.l10n.tabSwitcherOpenService),
              ),
              if (state.tabs.isNotEmpty)
                TextButton(
                  onPressed: () {
                    ref.read(workbenchProvider.notifier).closeAllTabs();
                    Navigator.of(context).pop();
                  },
                  child: Text(
                    context.l10n.tabSwitcherCloseAll,
                    style: const TextStyle(color: AppTheme.statusError),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: state.tabs.length,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (BuildContext context, int index) {
                final WorkbenchTab tab = state.tabs[index];
                final bool isActive = tab.id == state.activeTabId;
                return Dismissible(
                  key: ValueKey<String>('dismiss_${tab.id}'),
                  direction: DismissDirection.horizontal,
                  background: _buildDismissBackground(Alignment.centerLeft),
                  secondaryBackground: _buildDismissBackground(
                    Alignment.centerRight,
                  ),
                  onDismissed: (_) => _closeTab(context, ref, tab.id),
                  child: WorkbenchTabTile(
                    tab: tab,
                    isActive: isActive,
                    borderRadius: BorderRadius.circular(12),
                    backgroundColor: isActive
                        ? Theme.of(
                            context,
                          ).colorScheme.primaryContainer.withValues(alpha: 0.55)
                        : Theme.of(context).colorScheme.surfaceContainerLow,
                    padding: const EdgeInsets.fromLTRB(12, 9, 6, 9),
                    onTap: () {
                      ref.read(workbenchProvider.notifier).selectTab(tab.id);
                      Navigator.of(context).pop();
                    },
                    onClose: () => _closeTab(context, ref, tab.id),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
