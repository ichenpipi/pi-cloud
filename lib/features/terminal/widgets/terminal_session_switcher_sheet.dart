import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../terminal_controller.dart';
import 'terminal_session_tile.dart';

/// 底部多 SSH 会话管理抽屉（支持切会话、左右滑断开与返回主机列表）
class TerminalSessionSwitcherSheet extends ConsumerWidget {
  /// 构造多会话管理抽屉
  const TerminalSessionSwitcherSheet({super.key});

  /// 弹出多会话管理抽屉
  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (BuildContext _) {
        return const TerminalSessionSwitcherSheet();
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

  /// 关闭单个会话并在无活跃会话时收起抽屉
  Future<void> _closeSession(
    BuildContext context,
    WidgetRef ref,
    String sessionId,
  ) async {
    await ref.read(terminalWorkspaceProvider.notifier).closeSession(sessionId);
    if (ref.read(terminalWorkspaceProvider).sessions.isEmpty &&
        context.mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TerminalWorkspaceState state = ref.watch(terminalWorkspaceProvider);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                context.l10n.terminalSessionsSheetTitle(state.sessions.length),
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  ref
                      .read(terminalWorkspaceProvider.notifier)
                      .showHostListView();
                },
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(context.l10n.terminalHostList),
              ),
              if (state.sessions.isNotEmpty)
                TextButton(
                  onPressed: () async {
                    Navigator.of(context).pop();
                    await ref
                        .read(terminalWorkspaceProvider.notifier)
                        .closeAllSessions();
                  },
                  child: Text(
                    context.l10n.terminalDisconnectAll,
                    style: const TextStyle(color: AppTheme.statusError),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: state.sessions.length,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (BuildContext context, int index) {
                final TerminalSession session = state.sessions[index];
                final bool isActive =
                    !state.showHostList && session.id == state.activeSessionId;
                return Dismissible(
                  key: ValueKey<String>('dismiss_term_${session.id}'),
                  direction: DismissDirection.horizontal,
                  background: _buildDismissBackground(Alignment.centerLeft),
                  secondaryBackground: _buildDismissBackground(
                    Alignment.centerRight,
                  ),
                  onDismissed: (_) => _closeSession(context, ref, session.id),
                  child: Material(
                    color: isActive
                        ? Theme.of(
                            context,
                          ).colorScheme.primaryContainer.withValues(alpha: 0.55)
                        : Theme.of(context).colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                    child: ListTile(
                      dense: true,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      leading: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: resolveSshSessionStatusColor(session.status),
                          shape: BoxShape.circle,
                        ),
                      ),
                      title: Text(
                        session.host.displayTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: isActive
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                      subtitle: Text(
                        '${session.host.connectionSummary} (${session.statusMessage})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      trailing: IconButton(
                        tooltip: context.l10n.terminalDisconnectCloseTooltip,
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () =>
                            _closeSession(context, ref, session.id),
                      ),
                      onTap: () {
                        ref
                            .read(terminalWorkspaceProvider.notifier)
                            .selectSession(session.id);
                        Navigator.of(context).pop();
                      },
                    ),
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
