import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_l10n.dart';
import '../../../core/widgets/app_popup_menu.dart';
import '../../../core/widgets/tab_count_badge.dart';
import '../terminal_session.dart';
import 'terminal_session_tile.dart';

/// 终端常规模式下的单行 `44dp` 紧凑顶部栏
///
/// 按钮尺寸与排布风格与工作台顶栏保持统一（`38×38` 热区、`22dp` 图标、`19×19` 会话计数方框）。
class TerminalTopBar extends StatelessWidget {
  /// 构造终端顶部栏
  const TerminalTopBar({
    super.key,
    required this.sessionCount,
    required this.activeSession,
    required this.onOpenSftp,
    required this.onOpenSnippets,
    required this.onToggleFullscreen,
    required this.onOpenSessionSwitcher,
    required this.onMenuAction,
  });

  /// 顶栏操作按钮统一尺寸约束
  static const BoxConstraints _actionConstraints = BoxConstraints.tightFor(
    width: 38,
    height: 38,
  );

  /// 当前已打开会话数
  final int sessionCount;

  /// 当前激活的终端会话
  final TerminalSession activeSession;

  /// 打开 SFTP 文件浏览回调
  final VoidCallback onOpenSftp;

  /// 打开常用指令抽屉回调
  final VoidCallback onOpenSnippets;

  /// 进入沉浸全屏回调
  final VoidCallback onToggleFullscreen;

  /// 打开多会话管理抽屉回调
  final VoidCallback onOpenSessionSwitcher;

  /// 更多菜单选择回调
  final void Function(String action) onMenuAction;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color dotColor = resolveSshSessionStatusColor(activeSession.status);

    return Material(
      color: colorScheme.surface,
      child: Container(
        height: 44,
        padding: const EdgeInsets.only(left: 10, right: 4),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: colorScheme.outlineVariant.withValues(alpha: 0.45),
              width: 0.6,
            ),
          ),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        activeSession.host.displayTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              tooltip: context.l10n.terminalTopSftpTooltip,
              constraints: _actionConstraints,
              padding: EdgeInsets.zero,
              iconSize: 22,
              color: activeSession.isConnected
                  ? colorScheme.onSurface
                  : colorScheme.onSurface.withValues(alpha: 0.38),
              icon: const Icon(Icons.folder_outlined),
              onPressed: activeSession.isConnected ? onOpenSftp : null,
            ),
            IconButton(
              tooltip: context.l10n.terminalTopSnippetsTooltip,
              constraints: _actionConstraints,
              padding: EdgeInsets.zero,
              iconSize: 22,
              color: colorScheme.onSurface,
              icon: const Icon(Icons.menu_book_rounded),
              onPressed: onOpenSnippets,
            ),
            IconButton(
              tooltip: context.l10n.terminalTopFullscreenTooltip,
              constraints: _actionConstraints,
              padding: EdgeInsets.zero,
              iconSize: 22,
              color: colorScheme.onSurface,
              icon: const Icon(Icons.fullscreen_rounded),
              onPressed: onToggleFullscreen,
            ),
            IconButton(
              tooltip: context.l10n.terminalTopSessionsTooltip,
              constraints: _actionConstraints,
              padding: EdgeInsets.zero,
              onPressed: onOpenSessionSwitcher,
              icon: TabCountBadge(count: sessionCount),
            ),
            SizedBox(
              width: 38,
              height: 38,
              child: PopupMenuButton<String>(
                tooltip: context.l10n.terminalTopMoreTooltip,
                padding: EdgeInsets.zero,
                iconSize: 22,
                iconColor: colorScheme.onSurface,
                onSelected: onMenuAction,
                itemBuilder: (BuildContext context) {
                  return <PopupMenuEntry<String>>[
                    buildAppPopupMenuItem<String>(
                      value: 'reconnect',
                      icon: Icons.refresh_rounded,
                      label: context.l10n.terminalReconnect,
                    ),
                    buildAppPopupMenuItem<String>(
                      value: 'hosts',
                      icon: Icons.dns_outlined,
                      label: context.l10n.terminalMenuBackToHosts,
                    ),
                    buildAppPopupMenuItem<String>(
                      value: 'remote_ops',
                      icon: Icons.widgets_outlined,
                      label: context.l10n.terminalMenuRemoteOps,
                    ),
                    buildAppPopupMenuItem<String>(
                      value: 'tunnels',
                      icon: Icons.lan_outlined,
                      label: context.l10n.terminalTunnelsTooltip,
                    ),
                    const PopupMenuDivider(),
                    buildAppPopupMenuItem<String>(
                      value: 'font_inc',
                      icon: Icons.text_increase_rounded,
                      label: context.l10n.terminalMenuFontIncrease,
                    ),
                    buildAppPopupMenuItem<String>(
                      value: 'font_dec',
                      icon: Icons.text_decrease_rounded,
                      label: context.l10n.terminalMenuFontDecrease,
                    ),
                    buildAppPopupMenuItem<String>(
                      value: 'clear',
                      icon: Icons.cleaning_services_outlined,
                      label: context.l10n.terminalMenuClearScreen,
                    ),
                    const PopupMenuDivider(),
                    buildAppPopupMenuItem<String>(
                      value: 'search_output',
                      icon: Icons.search_rounded,
                      label: context.l10n.terminalSearchOutputTitle,
                    ),
                    buildAppPopupMenuItem<String>(
                      value: 'export_log',
                      icon: Icons.ios_share_rounded,
                      label: context.l10n.terminalMenuExportLog,
                    ),
                    buildAppPopupMenuItem<String>(
                      value: 'theme',
                      icon: Icons.palette_outlined,
                      label: context.l10n.terminalThemeSheetTitle,
                    ),
                    const PopupMenuDivider(),
                    buildAppPopupMenuItem<String>(
                      value: 'close_current',
                      icon: Icons.close_rounded,
                      label: context.l10n.terminalMenuDisconnectCurrent,
                    ),
                    buildAppPopupMenuItem<String>(
                      value: 'close_all',
                      icon: Icons.clear_all_rounded,
                      label: context.l10n.terminalMenuDisconnectAll,
                      destructive: true,
                    ),
                  ];
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
