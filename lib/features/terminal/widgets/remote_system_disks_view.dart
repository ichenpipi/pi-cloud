import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/utils/format_utils.dart';
import '../models/remote_system_info.dart';
import 'remote_ops_compact_action.dart';
import 'remote_system_overview_card.dart';

/// 远程主机磁盘分区与一级大目录占用子视图
class RemoteSystemDisksView extends StatelessWidget {
  /// 构造磁盘分区占用子视图
  const RemoteSystemDisksView({
    super.key,
    required this.disks,
    required this.errorText,
    required this.loading,
    required this.showVirtualDisks,
    required this.scanningMounts,
    required this.topDirsByMount,
    required this.scanErrorByMount,
    required this.onToggleVirtualDisks,
    required this.onScanMountTopDirs,
    required this.onOpenSftpPath,
  });

  /// 远程主机磁盘挂载点列表
  final List<DiskUsageInfo> disks;

  /// 磁盘列表拉取错误信息
  final String errorText;

  /// 是否正在全量刷新
  final bool loading;

  /// 是否显示虚拟或临时文件系统挂载
  final bool showVirtualDisks;

  /// 正在扫描一级子目录占用的挂载点集合
  final Set<String> scanningMounts;

  /// 已扫描出的各挂载点 Top 子目录映射
  final Map<String, List<DirectoryUsageEntry>> topDirsByMount;

  /// 挂载点目录扫描错误信息映射
  final Map<String, String> scanErrorByMount;

  /// 切换虚拟挂载显示开关回调
  final ValueChanged<bool> onToggleVirtualDisks;

  /// 按需触发指定挂载点一级子目录扫描回调
  final ValueChanged<String> onScanMountTopDirs;

  /// 点击挂载点或子目录后在 SFTP 中打开的回调
  final Future<void> Function(String path) onOpenSftpPath;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final int virtualCount = disks
        .where((DiskUsageInfo item) => item.isVirtual)
        .length;
    final List<DiskUsageInfo> filtered = showVirtualDisks
        ? disks
        : disks.where((DiskUsageInfo item) => !item.isVirtual).toList();

    final List<Widget> children = <Widget>[
      if (virtualCount > 0)
        Align(
          alignment: Alignment.centerLeft,
          child: FilterChip(
            label: Text(
              context.l10n.opsSystemShowVirtualMounts(virtualCount),
              style: const TextStyle(fontSize: 11.5),
            ),
            selected: showVirtualDisks,
            showCheckmark: false,
            visualDensity: const VisualDensity(horizontal: -2, vertical: -3),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            onSelected: onToggleVirtualDisks,
          ),
        ),
      if (virtualCount > 0) const SizedBox(height: 6),
    ];

    // 优先展示错误或空态提示
    if (errorText.isNotEmpty) {
      children.add(
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              context.l10n.opsSystemDisksFailed(errorText),
              style: const TextStyle(
                color: AppTheme.statusError,
                fontSize: 12.5,
              ),
            ),
          ),
        ),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      );
    }

    if (filtered.isEmpty && !loading) {
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: Center(
            child: Text(
              context.l10n.opsSystemNoDisks,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      );
    }

    // 渲染每个磁盘挂载点卡片及其按需扫描的大目录结果
    for (final DiskUsageInfo disk in filtered) {
      final Color barColor = resolveRemoteUsageColor(context, disk.usageRatio);
      final bool isScanning = scanningMounts.contains(disk.mountPoint);
      final List<DirectoryUsageEntry>? scannedDirs =
          topDirsByMount[disk.mountPoint];
      final String? scanError = scanErrorByMount[disk.mountPoint];

      children.add(
        Card(
          margin: const EdgeInsets.only(bottom: 6),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        disk.mountPoint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: barColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${disk.usePercent}%',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: barColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: disk.usageRatio,
                    minHeight: 5,
                    color: barColor,
                    backgroundColor: scheme.surfaceContainerHighest,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${FormatUtils.formatBytes(disk.usedBytes)} / '
                  '${FormatUtils.formatBytes(disk.totalBytes)}  '
                  '${context.l10n.opsSystemDiskAvail(FormatUtils.formatBytes(disk.availableBytes))}  '
                  '${disk.filesystem}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    RemoteOpsCompactAction(
                      icon: Icons.folder_open_rounded,
                      label: context.l10n.opsSystemOpenInSftp,
                      onPressed: () => onOpenSftpPath(disk.mountPoint),
                    ),
                    RemoteOpsCompactAction(
                      icon: Icons.pie_chart_outline_rounded,
                      label: scannedDirs != null
                          ? context.l10n.opsSystemRescanTopDirs
                          : context.l10n.opsSystemScanTopDirs,
                      loading: isScanning,
                      onPressed: isScanning
                          ? null
                          : () => onScanMountTopDirs(disk.mountPoint),
                    ),
                  ],
                ),
                if (scanError != null && scanError.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    scanError,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.statusError,
                    ),
                  ),
                ],
                if (scannedDirs != null) ...<Widget>[
                  const SizedBox(height: 8),
                  const Divider(height: 1),
                  const SizedBox(height: 6),
                  if (scannedDirs.isEmpty)
                    Text(
                      context.l10n.opsSystemNoSubdirs,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    )
                  else
                    for (final DirectoryUsageEntry entry in scannedDirs)
                      InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () => onOpenSftpPath(entry.path),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 4,
                            horizontal: 2,
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                Icons.subdirectory_arrow_right_rounded,
                                size: 14,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  entry.path,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                FormatUtils.formatBytes(entry.sizeBytes),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: scheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}
