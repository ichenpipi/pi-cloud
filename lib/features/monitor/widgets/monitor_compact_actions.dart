import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_l10n.dart';
import '../../../core/widgets/app_popup_menu.dart';
import '../../../data/models/app_settings.dart';

/// 监控服务器在线状态胶囊徽章
///
/// 在监控列表卡片与服务器详情页顶部卡片复用，保持状态标签尺寸、圆角与配色一致。
class MonitorStatusBadge extends StatelessWidget {
  /// 构造状态胶囊徽章
  const MonitorStatusBadge({
    super.key,
    required this.isUp,
    required this.status,
    required this.statusColor,
  });

  /// 服务器当前是否在线
  final bool isUp;

  /// Beszel 返回的原始状态文案（离线时转为大写展示）
  final String status;

  /// 状态前景色（背景自动取 12% 透明度）
  final Color statusColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        isUp ? context.l10n.monitorStatusOnline : status.toUpperCase(),
        style: TextStyle(
          color: statusColor,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// 监控服务器紧凑快捷运维操作行
///
/// 提供单行紧凑的 `SSH`（未绑定时为「关联 SSH」）、`SFTP` 与「容器与服务」入口，
/// 按钮高度固定为 `30dp`，兼顾触控舒适度与窄屏单行排布。
class MonitorCompactActionRow extends StatelessWidget {
  /// 构造紧凑快捷操作行
  const MonitorCompactActionRow({
    super.key,
    required this.hasMatchedHost,
    required this.onOpenSsh,
    required this.onOpenSftp,
    required this.onOpenOps,
  });

  /// 当前服务器是否已匹配或绑定 SSH 主机
  final bool hasMatchedHost;

  /// 点击 SSH / 关联 SSH 按钮回调
  final VoidCallback onOpenSsh;

  /// 点击 SFTP 按钮回调
  final VoidCallback onOpenSftp;

  /// 点击容器与服务按钮回调
  final VoidCallback onOpenOps;

  /// 构建单个 30dp 高度的紧凑描边图标按钮
  Widget _buildCompactButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        minimumSize: const Size(0, 30),
        padding: const EdgeInsets.fromLTRB(8, 0, 11, 0),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      icon: Icon(icon, size: 15),
      label: Text(
        label,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 7,
      runSpacing: 6,
      children: <Widget>[
        _buildCompactButton(
          icon: Icons.terminal_rounded,
          label: hasMatchedHost ? 'SSH' : context.l10n.monitorActionBindSsh,
          onPressed: onOpenSsh,
        ),
        _buildCompactButton(
          icon: Icons.folder_outlined,
          label: 'SFTP',
          onPressed: onOpenSftp,
        ),
        _buildCompactButton(
          icon: Icons.widgets_outlined,
          label: context.l10n.monitorActionOps,
          onPressed: onOpenOps,
        ),
      ],
    );
  }
}

/// 监控自动轮询间隔选择菜单按钮
///
/// 在监控主列表页与服务器详情页的 AppBar 中复用，共享同一份轮询间隔配置。
class MonitorAutoRefreshMenuButton extends StatelessWidget {
  /// 构造自动轮询菜单按钮
  const MonitorAutoRefreshMenuButton({
    super.key,
    required this.autoRefreshSeconds,
    required this.onSelected,
  });

  /// 当前生效的自动轮询间隔秒数（`0` 表示关闭）
  final int autoRefreshSeconds;

  /// 用户切换轮询间隔后的回调
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final bool isRealtime =
        autoRefreshSeconds == AppSettings.monitorRealtimeSeconds;
    final bool isEnabled = autoRefreshSeconds > 0;
    final IconData triggerIcon;
    if (isRealtime) {
      triggerIcon = Icons.bolt_rounded;
    } else if (isEnabled) {
      triggerIcon = Icons.autorenew_rounded;
    } else {
      triggerIcon = Icons.timer_off_outlined;
    }

    return PopupMenuButton<int>(
      tooltip: context.l10n.monitorAutoPollTooltip,
      constraints: appPopupMenuConstraints,
      icon: Icon(
        triggerIcon,
        size: isEnabled ? 22 : 21,
        color: isEnabled ? Theme.of(context).colorScheme.primary : null,
      ),
      onSelected: onSelected,
      itemBuilder: (BuildContext menuContext) {
        final ColorScheme scheme = Theme.of(menuContext).colorScheme;

        /// 构建带选中对勾状态的自动刷新策略菜单项
        PopupMenuItem<int> buildIntervalItem(int seconds, String label) {
          final bool selected = autoRefreshSeconds == seconds;
          return buildAppPopupMenuItem<int>(
            value: seconds,
            icon: Icons.check_rounded,
            iconColor: selected ? scheme.primary : Colors.transparent,
            label: label,
            textColor: selected ? scheme.primary : null,
          );
        }

        return <PopupMenuEntry<int>>[
          buildIntervalItem(
            AppSettings.monitorRealtimeSeconds,
            menuContext.l10n.monitorAutoPollRealtime,
          ),
          buildIntervalItem(10, menuContext.l10n.monitorAutoPoll10s),
          buildIntervalItem(30, menuContext.l10n.monitorAutoPoll30s),
          buildIntervalItem(60, menuContext.l10n.monitorAutoPoll60s),
          buildIntervalItem(0, menuContext.l10n.monitorAutoPollOff),
        ];
      },
    );
  }
}
