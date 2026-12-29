import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xterm3/xterm.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/platform/document_picker_channel.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/fullscreen_mini_capsule.dart';
import '../../core/widgets/reorderable_helpers.dart';
import '../../core/widgets/saved_file_snackbar.dart';
import '../../core/widgets/tab_count_badge.dart';
import '../../data/models/app_settings.dart';
import '../../data/models/server_category.dart';
import '../../app/profile_import_helper.dart';
import '../../data/models/ssh_host.dart';
import 'models/ssh_private_key_helper.dart';
import 'models/terminal_theme_presets.dart';
import 'remote_ops_page.dart';
import 'sftp_browser_page.dart';
import 'ssh_tunnels_page.dart';
import 'widgets/host_key_verify_dialog.dart';
import 'widgets/ssh_host_card.dart';
import 'widgets/ssh_host_editor_sheet.dart';
import 'widgets/terminal_accessory_bar.dart';
import 'widgets/terminal_output_search_sheet.dart';
import 'widgets/terminal_session_switcher_sheet.dart';
import 'widgets/terminal_snippets_sheet.dart';
import 'widgets/terminal_top_bar.dart';

/// 一级页面：原生多会话 SSH 终端与 SFTP 文件管理
///
/// 在主机列表态与活跃终端态之间平滑切换，支持密码/私钥安全存储、
/// TOFU 主机指纹校验、手机专属快捷按键条、常用指令与 SFTP 文件传输。
class TerminalPage extends ConsumerStatefulWidget {
  /// 构造终端页面
  const TerminalPage({super.key});

  @override
  ConsumerState<TerminalPage> createState() => _TerminalPageState();
}

/// 终端页面状态类
class _TerminalPageState extends ConsumerState<TerminalPage> {
  /// 离开终端确认弹窗是否已处于打开状态（防止连按返回重复弹出）
  bool _isLeaveDialogOpen = false;

  /// 处理活跃终端视图下的系统返回：全屏先退全屏，非全屏弹出三按钮确认（取消 / 后台保持 / 断开并返回）
  Future<void> _handleTerminalBack(
    TerminalWorkspaceState state,
    TerminalSession activeSession,
  ) async {
    if (state.isFullscreen) {
      ref.read(terminalWorkspaceProvider.notifier).setFullscreen(false);
      return;
    }

    if (_isLeaveDialogOpen) {
      return;
    }

    _isLeaveDialogOpen = true;
    final String? choice;
    try {
      choice = await showDialog<String>(
        context: context,
        builder: (BuildContext dialogContext) {
          return AlertDialog(
            title: Text(dialogContext.l10n.terminalLeaveDialogTitle),
            content: Text(
              dialogContext.l10n.terminalLeaveDialogMessage(
                activeSession.host.displayTitle,
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop('cancel'),
                child: Text(dialogContext.l10n.commonCancel),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop('keep'),
                child: Text(dialogContext.l10n.terminalLeaveKeepBackground),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.statusError,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.of(dialogContext).pop('disconnect'),
                child: Text(dialogContext.l10n.terminalLeaveDisconnect),
              ),
            ],
          );
        },
      );
    } finally {
      _isLeaveDialogOpen = false;
    }

    if (!mounted) {
      return;
    }

    final TerminalWorkspaceNotifier notifier = ref.read(
      terminalWorkspaceProvider.notifier,
    );
    if (choice == 'keep') {
      notifier.showHostListView();
    } else if (choice == 'disconnect') {
      await notifier.closeSession(activeSession.id, returnToHostList: true);
    }
  }

  /// 弹出新建 SSH 主机表单并持久化
  Future<void> _handleAddHost() async {
    final List<ServerCategory> categories =
        ref.read(catalogProvider).value?.categories ?? const <ServerCategory>[];
    final List<SshHost> allHosts =
        ref.read(sshHostsProvider).value ?? const <SshHost>[];
    final SshHostFormResult? result = await SshHostEditorSheet.show(
      context,
      categories: categories,
      allHosts: allHosts,
    );
    if (result == null) {
      return;
    }

    try {
      await ref
          .read(sshHostsProvider.notifier)
          .addHost(
            name: result.name,
            badge: result.badge,
            colorValue: result.colorValue,
            host: result.host,
            port: result.port,
            username: result.username,
            authType: result.authType,
            credential: result.updatedCredential ?? const SshHostCredential(),
            jumpHostId: result.jumpHostId,
            note: result.note,
          );
    } on FormatException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  /// 弹出编辑 SSH 主机表单并持久化
  Future<void> _handleEditHost(SshHost host) async {
    final List<ServerCategory> categories =
        ref.read(catalogProvider).value?.categories ?? const <ServerCategory>[];
    final List<SshHost> allHosts =
        ref.read(sshHostsProvider).value ?? const <SshHost>[];
    final SshHostCredential? savedCred = await ref
        .read(terminalRepositoryProvider)
        .readCredential(host.id);
    final bool hasSavedKey = savedCred?.hasPrivateKey ?? false;
    final bool hasSavedPassphrase =
        savedCred != null && savedCred.passphrase.isNotEmpty;
    bool existingKeyEncrypted = false;
    if (hasSavedKey && savedCred != null) {
      existingKeyEncrypted = SshPrivateKeyHelper.inspect(
        savedCred.privateKeyPem,
      ).isEncrypted;
    }

    if (!mounted) {
      return;
    }

    final SshHostFormResult? result = await SshHostEditorSheet.show(
      context,
      categories: categories,
      allHosts: allHosts,
      initialHost: host,
      hasSavedKey: hasSavedKey,
      existingKeyEncrypted: existingKeyEncrypted,
      hasSavedPassphrase: hasSavedPassphrase,
    );
    if (result == null) {
      return;
    }

    final bool endpointChanged =
        result.host != host.host ||
        result.port != host.port ||
        result.jumpHostId != host.jumpHostId;
    try {
      await ref
          .read(sshHostsProvider.notifier)
          .updateHost(
            updated: host.copyWith(
              name: result.name,
              badge: result.badge,
              colorValue: result.colorValue,
              host: result.host,
              port: result.port,
              username: result.username,
              authType: result.authType,
              jumpHostId: result.jumpHostId,
              clearJumpHostId: result.jumpHostId == null,
              note: result.note,
              clearTrustedHostKey: endpointChanged,
            ),
            updatedCredential: result.updatedCredential,
          );
    } on FormatException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  /// 二次确认后删除 SSH 主机并断开关联活跃会话
  Future<void> _handleDeleteHost(SshHost host) async {
    final List<SshHost> allHosts =
        ref.read(sshHostsProvider).value ?? const <SshHost>[];
    final int dependentCount = allHosts
        .where((SshHost item) => item.jumpHostId == host.id)
        .length;
    final String content = dependentCount > 0
        ? context.l10n.terminalDeleteJumpHostContent(host.name, dependentCount)
        : context.l10n.terminalDeleteHostContent(host.name);

    final bool confirmed = await showDestructiveConfirmDialog(
      context: context,
      title: context.l10n.terminalDeleteHostTitle,
      content: content,
      confirmLabel: context.l10n.commonDelete,
    );
    if (!confirmed) {
      return;
    }

    final TerminalSession? active = ref
        .read(terminalWorkspaceProvider)
        .findByHostId(host.id);
    if (active != null) {
      await ref
          .read(terminalWorkspaceProvider.notifier)
          .closeSession(active.id);
    }

    await ref.read(sshHostsProvider.notifier).deleteHost(host.id);
  }

  /// 连接指定主机并进入终端交互界面
  Future<void> _connectHost(SshHost host) async {
    await ref
        .read(terminalWorkspaceProvider.notifier)
        .connectHost(host, onHostKeyMismatch: buildHostKeyMismatchConfirmCallback(context));
  }

  /// 立即进入 SFTP 文件浏览页，并在页内异步建立或复用 SSH 会话
  Future<void> _openSftpForHost(SshHost host) async {
    await SftpBrowserPage.openForHost(
      context,
      host: host,
      connectSession: () {
        return ref
            .read(terminalWorkspaceProvider.notifier)
            .connectHost(
              host,
              onHostKeyMismatch: buildHostKeyMismatchConfirmCallback(context),
              switchToTerminalView: false,
            );
      },
    );
  }

  /// 立即进入容器与 Systemd 服务管理页，并在页内按需建立或复用 SSH 会话
  Future<void> _openOpsForHost(SshHost host) async {
    await RemoteOpsPage.openForHost(
      context,
      host: host,
      connectSession: () {
        return ref
            .read(terminalWorkspaceProvider.notifier)
            .connectHost(
              host,
              onHostKeyMismatch: buildHostKeyMismatchConfirmCallback(context),
              switchToTerminalView: false,
            );
      },
      onExecInTerminal: (TerminalSession session, String command) {
        ref.read(terminalWorkspaceProvider.notifier).selectSession(session.id);
        session.sendText('$command\r');
      },
    );
  }

  /// 打开常用指令抽屉并向当前会话发送指令
  void _openSnippetsSheet(TerminalSession activeSession) {
    TerminalSnippetsSheet.show(
      context,
      onExecuteCommand: (String command, bool autoExecute) {
        final String payload = autoExecute ? '$command\r' : command;
        activeSession.sendText(payload);
      },
    );
  }

  /// 提取终端缓冲区内的全部非尾空行文本
  List<String> _extractTerminalLines(TerminalSession session) {
    final List<String> lines = <String>[];
    final int total = session.terminal.buffer.lines.length;
    for (int i = 0; i < total; i += 1) {
      lines.add(session.terminal.buffer.lines[i].getText().trimRight());
    }

    while (lines.isNotEmpty && lines.last.isEmpty) {
      lines.removeLast();
    }
    return lines;
  }

  /// 弹出终端输出全文搜索抽屉（支持关键词过滤与点击单行复制）
  Future<void> _showTerminalSearchSheet(TerminalSession session) {
    final List<String> allLines = _extractTerminalLines(session);
    return TerminalOutputSearchSheet.show(context, allLines: allLines);
  }

  /// 弹窗选择将当前终端会话日志复制到剪贴板或导出为 `.log` 文件
  Future<void> _handleExportSessionLog(TerminalSession session) async {
    final List<String> lines = _extractTerminalLines(session);
    if (lines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.terminalNoOutputYet)),
      );
      return;
    }

    final String content = lines.join('\n');
    final String? choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ListTile(
                leading: const Icon(Icons.copy_all_rounded),
                title: Text(sheetContext.l10n.terminalCopyAllOutputTitle),
                subtitle: Text(sheetContext.l10n.terminalLineCount(lines.length)),
                onTap: () => Navigator.of(sheetContext).pop('copy'),
              ),
              ListTile(
                leading: const Icon(Icons.ios_share_rounded),
                title: Text(sheetContext.l10n.terminalExportLogTitle),
                subtitle: Text(
                  sheetContext.l10n.terminalExportLogSub(
                    session.host.displayTitle,
                  ),
                ),
                onTap: () => Navigator.of(sheetContext).pop('share'),
              ),
            ],
          ),
        );
      },
    );

    if (choice == 'copy') {
      await Clipboard.setData(ClipboardData(text: content));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.terminalCopiedLogLines(lines.length)),
          ),
        );
      }
    } else if (choice == 'share') {
      try {
        final String safeHost = session.host.badge.replaceAll(
          RegExp(r'[^A-Za-z0-9_-]'),
          '_',
        );
        final DateTime now = DateTime.now();
        final String stamp =
            '${now.year}${now.month.toString().padLeft(2, '0')}'
            '${now.day.toString().padLeft(2, '0')}_'
            '${now.hour.toString().padLeft(2, '0')}'
            '${now.minute.toString().padLeft(2, '0')}';
        final SavedDownloadFile? saved =
            await DocumentPickerChannel.saveTextToDownloads(
              fileName: 'ssh-${safeHost}_$stamp.log',
              content: content,
            );
        if (saved != null && mounted) {
          showSavedDownloadSnackBar(
            context: context,
            saved: saved,
            shareText: AppL10n.current.terminalExportShareText(
              session.host.displayTitle,
            ),
          );
        }
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(context.l10n.terminalExportLogFailed('$error')),
            ),
          );
        }
      }
    }
  }

  /// 弹窗切换终端配色方案并持久化到全局设置
  Future<void> _showTerminalThemePicker() async {
    final AppSettings current =
        ref.read(settingsProvider).value ?? const AppSettings();

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: <Widget>[
                    Text(
                      sheetContext.l10n.terminalThemeSheetTitle,
                      style: Theme.of(sheetContext).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              for (final TerminalThemePreset preset in TerminalThemePresets.all)
                ListTile(
                  leading: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: preset.theme.background,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Theme.of(sheetContext).colorScheme.outlineVariant,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'A',
                      style: TextStyle(
                        color: preset.theme.foreground,
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  title: Text(preset.localizedName(sheetContext.l10n)),
                  trailing: current.terminalThemeId == preset.id
                      ? Icon(
                          Icons.check_rounded,
                          color: Theme.of(sheetContext).colorScheme.primary,
                        )
                      : null,
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    await ref
                        .read(settingsProvider.notifier)
                        .updateSettings(
                          current.copyWith(terminalThemeId: preset.id),
                        );
                  },
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  /// 处理活跃终端顶栏更多菜单操作
  Future<void> _handleTopBarMenu(
    String action,
    TerminalSession activeSession,
  ) async {
    final TerminalWorkspaceNotifier notifier = ref.read(
      terminalWorkspaceProvider.notifier,
    );
    if (action == 'reconnect') {
      await notifier.reconnectSession(
        activeSession.id,
        onHostKeyMismatch: buildHostKeyMismatchConfirmCallback(context),
      );
    } else if (action == 'hosts') {
      notifier.showHostListView();
    } else if (action == 'remote_ops') {
      await RemoteOpsPage.open(
        context,
        session: activeSession,
        onExecInTerminal: (TerminalSession session, String command) {
          notifier.selectSession(session.id);
          session.sendText('$command\r');
        },
      );
    } else if (action == 'tunnels') {
      await SshTunnelsPage.open(context, filterHostId: activeSession.host.id);
    } else if (action == 'font_inc') {
      notifier.adjustFontSize(1.5);
    } else if (action == 'font_dec') {
      notifier.adjustFontSize(-1.5);
    } else if (action == 'clear') {
      activeSession.clearScreen();
    } else if (action == 'search_output') {
      await _showTerminalSearchSheet(activeSession);
    } else if (action == 'export_log') {
      await _handleExportSessionLog(activeSession);
    } else if (action == 'theme') {
      await _showTerminalThemePicker();
    } else if (action == 'close_current') {
      await notifier.closeSession(activeSession.id);
    } else if (action == 'close_all') {
      await notifier.closeAllSessions();
    }
  }

  /// 构建主机列表视图
  Widget _buildHostListView(
    BuildContext context,
    TerminalWorkspaceState workspace,
  ) {
    final AsyncValue<List<SshHost>> hostsAsync = ref.watch(sshHostsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.navTerminal),
        actions: <Widget>[
          IconButton(
            tooltip: context.l10n.terminalTunnelsTooltip,
            icon: Badge(
              isLabelVisible:
                  ref.watch(sshTunnelsProvider).activeTunnelCount > 0,
              label: Text(
                '${ref.watch(sshTunnelsProvider).activeTunnelCount}',
              ),
              child: const Icon(Icons.lan_outlined),
            ),
            onPressed: () => SshTunnelsPage.open(context),
          ),
          if (workspace.sessions.isNotEmpty)
            IconButton(
              tooltip: context.l10n.terminalSessionsTooltip,
              onPressed: () => TerminalSessionSwitcherSheet.show(context),
              icon: TabCountBadge(count: workspace.sessions.length),
            ),
          IconButton(
            tooltip: context.l10n.terminalAddHostButton,
            icon: const Icon(Icons.add_circle_outline_rounded, size: 22),
            onPressed: _handleAddHost,
          ),
        ],
      ),
      body: hostsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object err, StackTrace _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(context.l10n.terminalLoadHostsFailed('$err')),
          ),
        ),
        data: (List<SshHost> hosts) {
          if (hosts.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.terminal_rounded,
                      size: 56,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      context.l10n.terminalEmptyTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.l10n.terminalEmptySubtitle,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      children: <Widget>[
                        FilledButton.icon(
                          onPressed: () =>
                              ProfileImportHelper.importFromPaste(context, ref),
                          icon: const Icon(Icons.paste_rounded),
                          label: Text(context.l10n.commonPasteProfileImport),
                        ),
                        OutlinedButton.icon(
                          onPressed: _handleAddHost,
                          icon: const Icon(Icons.add_rounded),
                          label: Text(context.l10n.terminalAddSshHost),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }

          return ReorderableListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            buildDefaultDragHandles: false,
            proxyDecorator: buildAppReorderProxyDecorator,
            onReorderStart: (_) => triggerReorderHaptic(),
            onReorderItem: (int oldIndex, int newIndex) {
              ref
                  .read(sshHostsProvider.notifier)
                  .reorderHosts(oldIndex, newIndex);
            },
            header: workspace.sessions.isNotEmpty
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Card(
                      color: Theme.of(
                        context,
                      ).colorScheme.primaryContainer.withValues(alpha: 0.45),
                      child: ListTile(
                        leading: Icon(
                          Icons.terminal_rounded,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        title: Text(
                          context.l10n.terminalActiveBgSessions(
                            workspace.sessions.length,
                          ),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          context.l10n.terminalActiveBgSessionsSub,
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () {
                          final TerminalSession? active =
                              workspace.activeSession;
                          if (active != null) {
                            ref
                                .read(terminalWorkspaceProvider.notifier)
                                .selectSession(active.id);
                          } else {
                            TerminalSessionSwitcherSheet.show(context);
                          }
                        },
                      ),
                    ),
                  )
                : null,
            itemCount: hosts.length,
            itemBuilder: (BuildContext _, int index) {
              final SshHost host = hosts[index];
              SshHost? jumpHost;
              if (host.hasJumpHost) {
                for (final SshHost candidate in hosts) {
                  if (candidate.id == host.jumpHostId) {
                    jumpHost = candidate;
                    break;
                  }
                }
              }
              return ReorderableDelayedDragStartListener(
                key: ValueKey<String>('ssh_host_${host.id}'),
                index: index,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SshHostCard(
                    host: host,
                    jumpHost: jumpHost,
                    isJumpHostMissing: host.hasJumpHost && jumpHost == null,
                    activeSession: workspace.findByHostId(host.id),
                    onConnect: () => _connectHost(host),
                    onOpenSftp: () => _openSftpForHost(host),
                    onOpenOps: () => _openOpsForHost(host),
                    onOpenTunnels: () =>
                        SshTunnelsPage.open(context, filterHostId: host.id),
                    onEdit: () => _handleEditHost(host),
                    onClearFingerprint: () async {
                      await ref
                          .read(sshHostsProvider.notifier)
                          .updateHost(
                            updated: host.copyWith(clearTrustedHostKey: true),
                          );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              context.l10n.terminalFingerprintCleared,
                            ),
                          ),
                        );
                      }
                    },
                    onDelete: () => _handleDeleteHost(host),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TerminalWorkspaceState state = ref.watch(terminalWorkspaceProvider);
    final int currentNavIndex = ref.watch(navigationIndexProvider);
    final bool isWorkbenchVisible = ref.watch(
      workbenchProvider.select((WorkbenchState wb) => wb.isVisible),
    );
    final bool isFloatingMenuOpen = ref.watch(floatingDockMenuOpenProvider);
    final TerminalSession? activeSession = state.activeSession;

    if (state.showHostList || state.sessions.isEmpty || activeSession == null) {
      return _buildHostListView(context, state);
    }

    // 位于服务器终端视图且未被工作台或悬浮菜单遮挡时接管返回：全屏先退全屏，否则弹窗确认断开或保持后台并返回终端首页
    final bool interceptBack =
        !isWorkbenchVisible &&
        !isFloatingMenuOpen &&
        currentNavIndex == AppTabIndex.terminal;

    final AppSettings appSettings =
        ref.watch(settingsProvider).value ?? const AppSettings();
    final TerminalThemePreset terminalThemePreset =
        TerminalThemePresets.resolve(appSettings.terminalThemeId);

    final bool isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    final SystemUiOverlayStyle overlayStyle =
        (state.isFullscreen ? !terminalThemePreset.isLight : isDarkTheme)
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark;

    return PopScope(
      canPop: !interceptBack,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop && interceptBack) {
          _handleTerminalBack(state, activeSession);
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle,
        child: Scaffold(
          backgroundColor: state.isFullscreen
              ? terminalThemePreset.theme.background
              : Theme.of(context).colorScheme.surface,
          body: SafeArea(
            bottom: state.isFullscreen,
            child: Stack(
              children: <Widget>[
                Column(
                  children: <Widget>[
                    if (!state.isFullscreen)
                      TerminalTopBar(
                        sessionCount: state.sessions.length,
                        activeSession: activeSession,
                        onOpenSftp: () =>
                            SftpBrowserPage.open(context, activeSession),
                        onOpenSnippets: () => _openSnippetsSheet(activeSession),
                        onToggleFullscreen: () {
                          ref
                              .read(terminalWorkspaceProvider.notifier)
                              .toggleFullscreen();
                        },
                        onOpenSessionSwitcher: () =>
                            TerminalSessionSwitcherSheet.show(context),
                        onMenuAction: (String action) =>
                            _handleTopBarMenu(action, activeSession),
                      ),
                    if (!state.isFullscreen &&
                        (activeSession.status ==
                                SshSessionStatus.disconnected ||
                            activeSession.status == SshSessionStatus.error))
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        color: activeSession.status == SshSessionStatus.error
                            ? AppTheme.statusError.withValues(alpha: 0.14)
                            : AppTheme.statusWarning.withValues(alpha: 0.14),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              activeSession.status == SshSessionStatus.error
                                  ? Icons.error_outline_rounded
                                  : Icons.link_off_rounded,
                              size: 16,
                              color:
                                  activeSession.status == SshSessionStatus.error
                                  ? AppTheme.statusError
                                  : AppTheme.statusWarning,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                activeSession.status == SshSessionStatus.error
                                    ? context.l10n.terminalConnectFailed
                                    : context.l10n.terminalDisconnected,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color:
                                      activeSession.status ==
                                          SshSessionStatus.error
                                      ? AppTheme.statusError
                                      : AppTheme.statusWarning,
                                ),
                              ),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                              ),
                              onPressed: () {
                                ref
                                    .read(terminalWorkspaceProvider.notifier)
                                    .showHostListView();
                              },
                              child: Text(context.l10n.terminalHostList),
                            ),
                            FilledButton.tonal(
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                              ),
                              onPressed: () {
                                ref
                                    .read(terminalWorkspaceProvider.notifier)
                                    .reconnectSession(
                                      activeSession.id,
                                      onHostKeyMismatch:
                                          buildHostKeyMismatchConfirmCallback(
                                            context,
                                          ),
                                    );
                              },
                              child: Text(context.l10n.terminalReconnect),
                            ),
                          ],
                        ),
                      ),
                    Expanded(
                      child: ColoredBox(
                        color: terminalThemePreset.theme.background,
                        child: IndexedStack(
                          index: state.activeIndex < 0 ? 0 : state.activeIndex,
                          children: state.sessions.map((
                            TerminalSession session,
                          ) {
                            return KeyedSubtree(
                              key: ValueKey<String>(session.id),
                              child: TerminalView(
                                session.terminal,
                                controller: session.terminalController,
                                theme: terminalThemePreset.theme,
                                textStyle: TerminalStyle(
                                  fontSize: state.fontSize,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 4,
                                ),
                                autofocus: false,
                                deleteDetection: true,
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    TerminalAccessoryBar(
                      ctrlActive: state.ctrlSticky,
                      altActive: state.altSticky,
                      onToggleCtrl: () {
                        ref
                            .read(terminalWorkspaceProvider.notifier)
                            .toggleCtrlSticky();
                      },
                      onToggleAlt: () {
                        ref
                            .read(terminalWorkspaceProvider.notifier)
                            .toggleAltSticky();
                      },
                      onSendKey:
                          (
                            TerminalKey key, {
                            bool ctrl = false,
                            bool alt = false,
                          }) {
                            final bool effectiveCtrl = ctrl || state.ctrlSticky;
                            final bool effectiveAlt = alt || state.altSticky;
                            activeSession.sendKey(
                              key,
                              ctrl: effectiveCtrl,
                              alt: effectiveAlt,
                            );
                            if (state.ctrlSticky || state.altSticky) {
                              ref
                                  .read(terminalWorkspaceProvider.notifier)
                                  .clearStickyModifiers();
                            }
                          },
                      onSendRawText: (String text) {
                        activeSession.sendText(text);
                      },
                      onPasteText: (String text) {
                        activeSession.terminal.paste(text);
                      },
                    ),
                  ],
                ),
                if (state.isFullscreen)
                  Positioned(
                    right: 12,
                    bottom: 52,
                    child: FullscreenMiniCapsule(
                      count: state.sessions.length,
                      onOpenSwitcher: () =>
                          TerminalSessionSwitcherSheet.show(context),
                      onExitFullscreen: () {
                        ref
                            .read(terminalWorkspaceProvider.notifier)
                            .setFullscreen(false);
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
