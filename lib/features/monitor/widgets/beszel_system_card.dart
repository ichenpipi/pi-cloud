import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../data/models/beszel_system.dart';
import '../../../data/models/ssh_host.dart';
import 'monitor_compact_actions.dart';

/// 单台 Beszel 服务器实时资源指标卡片
class BeszelSystemCard extends StatelessWidget {
  /// 构造服务器实时资源指标卡片
  const BeszelSystemCard({
    super.key,
    required this.system,
    required this.matchedHost,
    required this.onOpenDetail,
    required this.onLaunchTool,
  });

  /// 服务器监控数据
  final BeszelSystem system;

  /// 自动或手动匹配到的关联 SSH 主机
  final SshHost? matchedHost;

  /// 打开历史趋势详情页回调
  final VoidCallback onOpenDetail;

  /// 启动 SSH / SFTP / 容器服务工具回调
  final void Function(String tool) onLaunchTool;

  @override
  Widget build(BuildContext context) {
    final Color statusColor = system.isUp
        ? AppTheme.statusOnline
        : AppTheme.statusError;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpenDetail,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: statusColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      system.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  MonitorStatusBadge(
                    isUp: system.isUp,
                    status: system.status,
                    statusColor: statusColor,
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                system.hasDirectionalBandwidth
                    ? context.l10n.monitorCardDirectionalMeta(
                        system.formattedUptime,
                        system.formattedDirectionalBandwidth,
                      )
                    : context.l10n.monitorCardMeta(
                        system.formattedUptime,
                        system.formattedBandwidth,
                      ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              _MetricBarRow(label: 'CPU', percent: system.cpuPercent),
              const SizedBox(height: 7),
              _MetricBarRow(
                label: context.l10n.monitorMetricMemory,
                percent: system.memoryPercent,
              ),
              const SizedBox(height: 7),
              _MetricBarRow(
                label: context.l10n.monitorMetricDisk,
                percent: system.diskPercent,
              ),
              const SizedBox(height: 11),
              MonitorCompactActionRow(
                hasMatchedHost: matchedHost != null,
                onOpenSsh: () => onLaunchTool('ssh'),
                onOpenSftp: () => onLaunchTool('sftp'),
                onOpenOps: () => onLaunchTool('ops'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 单项百分比进度条行
class _MetricBarRow extends StatelessWidget {
  /// 构造百分比进度条行
  const _MetricBarRow({required this.label, required this.percent});

  /// 指标名称
  final String label;

  /// 使用率百分比（`0..100`）
  final double percent;

  @override
  Widget build(BuildContext context) {
    final double clamped = percent.clamp(0.0, 100.0);
    final Color barColor;
    if (clamped >= 85.0) {
      barColor = AppTheme.statusError;
    } else if (clamped >= 70.0) {
      barColor = AppTheme.statusWarning;
    } else {
      barColor = Theme.of(context).colorScheme.primary;
    }

    return Row(
      children: <Widget>[
        SizedBox(
          width: 40,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: clamped / 100.0,
              minHeight: 7,
              color: barColor,
              backgroundColor: Theme.of(
                context,
              ).colorScheme.surfaceContainerHighest,
            ),
          ),
        ),
        const SizedBox(width: 9),
        SizedBox(
          width: 46,
          child: Text(
            '${clamped.toStringAsFixed(1)}%',
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
