import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/utils/format_utils.dart';
import '../models/remote_system_info.dart';

/// 根据资源使用率阈值返回对应的状态强调色
Color resolveRemoteUsageColor(BuildContext context, double ratio) {
  if (ratio >= 0.95) {
    return AppTheme.statusError;
  }

  if (ratio >= 0.85) {
    return AppTheme.statusWarning;
  }

  return Theme.of(context).colorScheme.primary;
}

/// 远程主机系统概览卡片（展示发行版、内核、运行时长、负载与内存/Swap 占用）
class RemoteSystemOverviewCard extends StatelessWidget {
  /// 构造远程主机系统概览卡片
  const RemoteSystemOverviewCard({
    super.key,
    required this.overview,
    required this.errorText,
  });

  /// 最新采集的系统概览快照（未就绪时为 `null`）
  final SystemOverviewSnapshot? overview;

  /// 采集失败时的错误文案
  final String errorText;

  /// 格式化系统运行时长为紧凑可读文本（如 `14d 6h` 或 `3h 25m`）
  String _formatUptime(BuildContext context, int seconds) {
    if (seconds <= 0) {
      return '--';
    }

    final int days = seconds ~/ 86400;
    final int hours = (seconds % 86400) ~/ 3600;
    final int minutes = (seconds % 3600) ~/ 60;
    if (days > 0) {
      return context.l10n.opsSystemUptimeDaysHours(days, hours);
    }

    if (hours > 0) {
      return context.l10n.opsSystemUptimeHoursMinutes(hours, minutes);
    }

    return context.l10n.opsSystemUptimeMinutes(minutes < 1 ? 1 : minutes);
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final SystemOverviewSnapshot? info = overview;

    // 采集失败且无历史快照时展示错误卡片
    if (info == null && errorText.isNotEmpty) {
      return Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            context.l10n.opsSystemOverviewFailed(errorText),
            style: const TextStyle(fontSize: 12.5, color: AppTheme.statusError),
          ),
        ),
      );
    }

    // 首次加载中展示紧凑等待提示
    if (info == null) {
      return Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: <Widget>[
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 10),
              Text(
                context.l10n.opsSystemLoading,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      );
    }

    final int memPct = (info.memUsageRatio * 100).round();
    final Color memColor = resolveRemoteUsageColor(context, info.memUsageRatio);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.memory_rounded, size: 16, color: scheme.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    info.osName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${info.cpuCores}C',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${info.kernelRelease.isNotEmpty ? '${info.kernelRelease}  ' : ''}'
              '${context.l10n.opsSystemUptimeLabel(_formatUptime(context, info.uptimeSeconds))}  '
              '${context.l10n.opsSystemLoadLabel(info.loadAvg1.toStringAsFixed(2), info.loadAvg5.toStringAsFixed(2), info.loadAvg15.toStringAsFixed(2))}',
              style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            // 物理内存占用进度条
            Row(
              children: <Widget>[
                Text(
                  context.l10n.opsSystemMemoryLabel,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${FormatUtils.formatBytes(info.memUsedBytes)} / '
                    '${FormatUtils.formatBytes(info.memTotalBytes)}',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Text(
                  '$memPct%',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: memColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: info.memUsageRatio,
                minHeight: 5,
                color: memColor,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
            if (info.hasSwap) ...<Widget>[
              const SizedBox(height: 6),
              Row(
                children: <Widget>[
                  Text(
                    context.l10n.opsSystemSwapLabel,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${FormatUtils.formatBytes(info.swapUsedBytes)} / '
                      '${FormatUtils.formatBytes(info.swapTotalBytes)}',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Text(
                    '${(info.swapUsageRatio * 100).round()}%',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: resolveRemoteUsageColor(
                        context,
                        info.swapUsageRatio,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: info.swapUsageRatio,
                  minHeight: 4,
                  color: resolveRemoteUsageColor(context, info.swapUsageRatio),
                  backgroundColor: scheme.surfaceContainerHighest,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
