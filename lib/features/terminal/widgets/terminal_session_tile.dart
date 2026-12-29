import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../terminal_session.dart';

/// 解析 SSH 会话连接状态对应的语义指示色
Color resolveSshSessionStatusColor(SshSessionStatus status) {
  if (status == SshSessionStatus.connected) {
    return AppTheme.statusOnline;
  }

  if (status == SshSessionStatus.connecting) {
    return AppTheme.statusWarning;
  }

  if (status == SshSessionStatus.error) {
    return AppTheme.statusError;
  }

  return AppTheme.statusNeutral;
}

/// 供悬浮垂直列表复用的紧凑 SSH 终端会话行组件
class TerminalSessionTile extends StatelessWidget {
  /// 构造终端会话行
  const TerminalSessionTile({
    super.key,
    required this.session,
    required this.isActive,
    required this.onTap,
    required this.onClose,
    this.borderRadius,
    this.backgroundColor,
    this.padding = const EdgeInsets.fromLTRB(14, 11, 8, 11),
  });

  /// 当前渲染的 SSH 终端会话句柄
  final TerminalSession session;

  /// 是否为当前激活会话
  final bool isActive;

  /// 点击切换到该会话回调
  final VoidCallback onTap;

  /// 点击断开并关闭该会话回调
  final VoidCallback onClose;

  /// 可选外层圆角（卡片式抽屉传入圆角，分隔列表可留空）
  final BorderRadius? borderRadius;

  /// 可选自定义背景色（未传时按 [isActive] 自动配色）
  final Color? backgroundColor;

  /// 行内边距
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Color statusColor = resolveSshSessionStatusColor(session.status);
    final Color resolvedBg =
        backgroundColor ??
        (isActive
            ? colorScheme.primaryContainer.withValues(alpha: 0.42)
            : Colors.transparent);

    return Material(
      color: resolvedBg,
      borderRadius: borderRadius,
      clipBehavior: borderRadius != null ? Clip.antiAlias : Clip.none,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: padding,
          child: Row(
            children: <Widget>[
              Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isActive
                          ? colorScheme.primaryContainer
                          : colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.terminal_rounded,
                      size: 18,
                      color: isActive
                          ? colorScheme.onPrimaryContainer
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: colorScheme.surface,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      session.host.displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium?.copyWith(
                        fontSize: 14,
                        fontWeight: isActive
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${session.host.connectionSummary} (${session.statusMessage})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 36,
                height: 36,
                child: IconButton(
                  tooltip: context.l10n.terminalDisconnectCloseTooltip,
                  padding: EdgeInsets.zero,
                  iconSize: 18,
                  color: colorScheme.onSurfaceVariant,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: onClose,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
