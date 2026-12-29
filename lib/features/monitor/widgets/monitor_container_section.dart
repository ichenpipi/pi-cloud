import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/widgets/app_popup_menu.dart';
import '../../../data/models/beszel_system.dart';

/// 服务器详情页的「容器资源占用」分区卡片
///
/// 采用恒定两行左右对齐布局：第 1 行展示容器名称与 CPU，第 2 行展示内存与彩色上下行实时网速，
/// 并在标题栏右侧提供按名称、网络、内存、CPU 的稳定排序切换。
class MonitorContainerMetricsSection extends StatelessWidget {
  /// 构造容器资源占用分区组件
  const MonitorContainerMetricsSection({
    super.key,
    required this.containers,
    required this.sortBy,
    required this.onSortChanged,
    required this.downloadColor,
    required this.uploadColor,
  });

  /// 当前服务器的容器资源指标列表
  final List<BeszelContainerMetric> containers;

  /// 当前生效的容器排序维度
  final BeszelContainerSortBy sortBy;

  /// 用户切换排序维度后的回调
  final ValueChanged<BeszelContainerSortBy> onSortChanged;

  /// 下载速率语义高亮色
  final Color downloadColor;

  /// 上传速率语义高亮色
  final Color uploadColor;

  /// 解析排序维度对应的本地化标签文本
  String _sortLabel(BuildContext context, BeszelContainerSortBy value) {
    if (value == BeszelContainerSortBy.network) {
      return context.l10n.monitorContainerSortNet;
    }

    if (value == BeszelContainerSortBy.memory) {
      return context.l10n.monitorContainerSortMemory;
    }

    if (value == BeszelContainerSortBy.cpu) {
      return context.l10n.monitorContainerSortCpu;
    }

    return context.l10n.monitorContainerSortName;
  }

  /// 构建右侧紧凑胶囊式排序菜单触发按钮
  Widget _buildSortButton(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return PopupMenuButton<BeszelContainerSortBy>(
      tooltip: context.l10n.monitorContainerSortTooltip,
      constraints: appPopupMenuConstraints,
      onSelected: onSortChanged,
      itemBuilder: (BuildContext menuContext) {
        final ColorScheme menuScheme = Theme.of(menuContext).colorScheme;

        /// 构建带选中对勾状态的排序菜单项
        PopupMenuItem<BeszelContainerSortBy> buildItem(
          BeszelContainerSortBy value,
          String label,
        ) {
          final bool selected = sortBy == value;
          return buildAppPopupMenuItem<BeszelContainerSortBy>(
            value: value,
            icon: Icons.check_rounded,
            iconColor: selected ? menuScheme.primary : Colors.transparent,
            label: label,
            textColor: selected ? menuScheme.primary : null,
          );
        }

        return <PopupMenuEntry<BeszelContainerSortBy>>[
          buildItem(
            BeszelContainerSortBy.name,
            menuContext.l10n.monitorContainerSortName,
          ),
          buildItem(
            BeszelContainerSortBy.network,
            menuContext.l10n.monitorContainerSortNet,
          ),
          buildItem(
            BeszelContainerSortBy.memory,
            menuContext.l10n.monitorContainerSortMemory,
          ),
          buildItem(
            BeszelContainerSortBy.cpu,
            menuContext.l10n.monitorContainerSortCpu,
          ),
        ];
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 3.5, 4, 3.5),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.swap_vert_rounded,
              size: 14,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 4),
            Text(
              _sortLabel(context, sortBy),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            Icon(
              Icons.arrow_drop_down_rounded,
              size: 16,
              color: colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }

  /// 构建单个容器恒定两行左右对齐指标项
  Widget _buildContainerRow(
    BuildContext context,
    BeszelContainerMetric container,
  ) {
    // 计算 CPU 负载语义色与次要等宽文本样式
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color cpuColor;
    if (container.cpuPercent >= 85.0) {
      cpuColor = AppTheme.statusError;
    } else if (container.cpuPercent >= 70.0) {
      cpuColor = AppTheme.statusWarning;
    } else if (container.cpuPercent >= 1.0) {
      cpuColor = colorScheme.primary;
    } else {
      cpuColor = colorScheme.onSurfaceVariant;
    }

    final TextStyle monoSubStyle = TextStyle(
      fontFamily: 'monospace',
      fontSize: 11.5,
      color: colorScheme.onSurfaceVariant,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );

    // 按上下行方向与活跃流量构建右侧单行网络速率组件
    final Widget networkWidget;
    if (container.hasDirectionalBandwidth && container.hasActiveTraffic) {
      networkWidget = Text.rich(
        TextSpan(
          children: <InlineSpan>[
            TextSpan(
              text:
                  '↓ ${BeszelSystem.formatBandwidthBytes(container.recvBytesPerSec)}',
              style: monoSubStyle.copyWith(
                color: downloadColor,
                fontWeight: FontWeight.w600,
              ),
            ),
            TextSpan(text: '  ', style: monoSubStyle),
            TextSpan(
              text:
                  '↑ ${BeszelSystem.formatBandwidthBytes(container.sentBytesPerSec)}',
              style: monoSubStyle.copyWith(
                color: uploadColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.right,
      );
    } else if (container.hasActiveTraffic) {
      networkWidget = Text(
        context.l10n.monitorContainerNetworkValue(container.formattedBandwidth),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.right,
        style: monoSubStyle.copyWith(
          color: downloadColor,
          fontWeight: FontWeight.w600,
        ),
      );
    } else {
      networkWidget = Text(
        context.l10n.monitorContainerNetworkIdle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.right,
        style: monoSubStyle.copyWith(
          color: colorScheme.onSurfaceVariant.withValues(alpha: 0.78),
        ),
      );
    }

    // 渲染固定两行布局：第 1 行容器名 + CPU，第 2 行内存 + 网速
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9.5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  container.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'CPU ${container.cpuPercent.toStringAsFixed(1)}%',
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: cpuColor,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              Text(
                context.l10n.monitorContainerMemoryValue(
                  container.formattedMemory,
                ),
                maxLines: 1,
                style: monoSubStyle,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: networkWidget,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final List<BeszelContainerMetric> sortedContainers =
        BeszelContainerMetric.sorted(containers, sortBy);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                context.l10n.monitorContainersTitle(sortedContainers.length),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            _buildSortButton(context),
          ],
        ),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: <Widget>[
              for (int i = 0; i < sortedContainers.length; i += 1) ...<Widget>[
                if (i > 0) const Divider(height: 1),
                _buildContainerRow(context, sortedContainers[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
