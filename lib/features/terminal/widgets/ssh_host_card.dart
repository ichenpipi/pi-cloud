import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/theme/app_status_colors.dart';
import '../../../core/widgets/app_popup_menu.dart';
import '../../../core/widgets/category_badge.dart';
import '../../../data/models/ssh_host.dart';
import '../terminal_session.dart';

/// 主机列表中的单台 SSH 主机卡片
class SshHostCard extends StatelessWidget {
  /// 构造 SSH 主机卡片
  const SshHostCard({
    super.key,
    required this.host,
    this.jumpHost,
    this.isJumpHostMissing = false,
    required this.activeSession,
    required this.onConnect,
    required this.onOpenSftp,
    required this.onOpenOps,
    required this.onOpenTunnels,
    required this.onEdit,
    required this.onClearFingerprint,
    required this.onDelete,
  });

  /// 主机配置
  final SshHost host;

  /// 关联的上游跳板主机配置（无跳板或缺失时为 `null`）
  final SshHost? jumpHost;

  /// 配置了跳板主机但目标主机已不存在时为 `true`
  final bool isJumpHostMissing;

  /// 该主机关联的活跃会话（无则为 `null`）
  final TerminalSession? activeSession;

  /// 连接终端回调
  final VoidCallback onConnect;

  /// 直接打开 SFTP 回调
  final VoidCallback onOpenSftp;

  /// 打开 Docker 容器与 Systemd 服务管理回调
  final VoidCallback onOpenOps;

  /// 打开本地端口转发回调
  final VoidCallback onOpenTunnels;

  /// 编辑主机回调
  final VoidCallback onEdit;

  /// 清除已信任主机指纹回调
  final VoidCallback onClearFingerprint;

  /// 删除主机回调
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final bool isOnline = activeSession?.isConnected ?? false;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onConnect,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Row(
            children: <Widget>[
              CategoryBadge(label: host.badge, colorValue: host.colorValue),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            host.name,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(
                              context,
                            ).colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            host.authType == SshAuthType.privateKey
                                ? context.l10n.sshHostAuthKeyBadge
                                : context.l10n.sshHostAuthPasswordBadge,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ),
                        if (isOnline) ...<Widget>[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.statusOnline.withValues(
                                alpha: 0.14,
                              ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              context.l10n.terminalConnected,
                              style: const TextStyle(
                                color: AppTheme.statusOnline,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      host.connectionSummary,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (jumpHost != null || isJumpHostMissing) ...<Widget>[
                      const SizedBox(height: 3),
                      Row(
                        children: <Widget>[
                          Icon(
                            isJumpHostMissing
                                ? Icons.warning_amber_rounded
                                : Icons.alt_route_rounded,
                            size: 13,
                            color: isJumpHostMissing
                                ? AppStatusColors.warning
                                : Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              isJumpHostMissing
                                  ? context.l10n.sshHostJumpHostMissingBadge
                                  : context.l10n.sshHostJumpHostBadge(
                                      jumpHost!.displayTitle,
                                    ),
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    fontSize: 11.5,
                                    color: isJumpHostMissing
                                        ? AppStatusColors.warning
                                        : Theme.of(context).colorScheme.primary,
                                  ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (host.note.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        host.note,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: context.l10n.sshHostOpsTooltip,
                icon: const Icon(Icons.widgets_outlined, size: 20),
                onPressed: onOpenOps,
              ),
              IconButton(
                tooltip: context.l10n.sshHostSftpTooltip,
                icon: const Icon(Icons.folder_outlined, size: 20),
                onPressed: onOpenSftp,
              ),
              PopupMenuButton<String>(
                onSelected: (String action) {
                  if (action == 'connect') {
                    onConnect();
                  } else if (action == 'sftp') {
                    onOpenSftp();
                  } else if (action == 'ops') {
                    onOpenOps();
                  } else if (action == 'tunnels') {
                    onOpenTunnels();
                  } else if (action == 'edit') {
                    onEdit();
                  } else if (action == 'clear_fp') {
                    onClearFingerprint();
                  } else if (action == 'delete') {
                    onDelete();
                  }
                },
                itemBuilder: (BuildContext menuContext) {
                  return <PopupMenuEntry<String>>[
                    buildAppPopupMenuItem<String>(
                      value: 'edit',
                      icon: Icons.edit_outlined,
                      label: menuContext.l10n.sshHostMenuEdit,
                    ),
                    buildAppPopupMenuItem<String>(
                      value: 'connect',
                      icon: Icons.terminal_rounded,
                      label: menuContext.l10n.sshHostMenuConnect,
                    ),
                    buildAppPopupMenuItem<String>(
                      value: 'sftp',
                      icon: Icons.folder_outlined,
                      label: menuContext.l10n.sshHostMenuSftp,
                    ),
                    buildAppPopupMenuItem<String>(
                      value: 'ops',
                      icon: Icons.widgets_outlined,
                      label: menuContext.l10n.sshHostMenuOps,
                    ),
                    buildAppPopupMenuItem<String>(
                      value: 'tunnels',
                      icon: Icons.lan_outlined,
                      label: menuContext.l10n.sshHostMenuTunnels,
                    ),
                    if (host.trustedFingerprint != null)
                      buildAppPopupMenuItem<String>(
                        value: 'clear_fp',
                        icon: Icons.fingerprint_rounded,
                        label: menuContext.l10n.sshHostMenuResetFingerprint,
                      ),
                    const PopupMenuDivider(),
                    buildAppPopupMenuItem<String>(
                      value: 'delete',
                      icon: Icons.delete_outline_rounded,
                      label: menuContext.l10n.sshHostMenuDelete,
                      destructive: true,
                    ),
                  ];
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
