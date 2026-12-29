import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../services/public_ip_service.dart';
import 'tool_common_widgets.dart';

/// 网络诊断工具箱顶部可展开本机出口公网 IP 摘要卡片
///
/// 兼顾 IPv4 单行与 IPv6 长地址两行展示，展开后提供归属地、ISP、ASN、耗时、刷新及深度检测入口。
class PublicIpOverviewCard extends StatelessWidget {
  /// 构造出口公网 IP 摘要卡片
  const PublicIpOverviewCard({
    super.key,
    required this.info,
    required this.loading,
    required this.expanded,
    required this.errorText,
    required this.onToggleExpanded,
    required this.onRefresh,
    required this.onOpenDeepCheck,
  });

  /// 最近一次公网 IP 查询结果
  final PublicIpInfo? info;

  /// 是否正在查询公网 IP
  final bool loading;

  /// 详情区是否处于展开态
  final bool expanded;

  /// 查询失败错误文案
  final String errorText;

  /// 点击卡片头部切换展开/收起的回调
  final VoidCallback onToggleExpanded;

  /// 触发刷新公网 IP 的回调
  final VoidCallback onRefresh;

  /// 点击「深度检测」打开在线检测工具的回调
  final VoidCallback onOpenDeepCheck;

  /// 构建展开区底部的紧凑操作按钮（30dp 高度，带左侧视觉居中补偿）
  Widget _buildCompactCardButton({
    required BuildContext context,
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
    bool tonal = false,
    bool showLoading = false,
  }) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool disabled = onPressed == null;
    final Color fgColor = disabled
        ? colorScheme.onSurface.withValues(alpha: 0.38)
        : (tonal ? colorScheme.onSecondaryContainer : colorScheme.onSurface);
    final Color bgColor = tonal
        ? colorScheme.secondaryContainer
        : Colors.transparent;
    final BorderSide borderSide = tonal
        ? BorderSide.none
        : BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.85),
            width: 0.9,
          );

    return Material(
      color: bgColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: borderSide,
      ),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          height: 30,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(7, 0, 10, 0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                if (showLoading)
                  SizedBox(
                    width: 13,
                    height: 13,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      color: fgColor,
                    ),
                  )
                else
                  Icon(icon, size: 14, color: fgColor),
                const SizedBox(width: 3.5),
                Text(
                  label,
                  style: TextStyle(
                    color: fgColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1.0,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final PublicIpInfo? currentInfo = info;
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isIpv6 = currentInfo != null && currentInfo.ip.contains(':');
    final Duration expandDuration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: AnimatedSize(
        duration: expandDuration,
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            InkWell(
              onTap: currentInfo == null ? null : onToggleExpanded,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer.withValues(
                          alpha: 0.7,
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: loading && currentInfo == null
                          ? Center(
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colorScheme.primary,
                                ),
                              ),
                            )
                          : Icon(
                              Icons.public_rounded,
                              size: 19,
                              color: colorScheme.primary,
                            ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          if (currentInfo != null) ...<Widget>[
                            Text(
                              currentInfo.ip,
                              style:
                                  (isIpv6
                                          ? textTheme.titleSmall
                                          : textTheme.titleMedium)
                                      ?.copyWith(
                                        fontFamily: 'monospace',
                                        fontSize: isIpv6 ? 13.5 : 16,
                                        height: isIpv6 ? 1.25 : 1.15,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: isIpv6 ? -0.3 : -0.1,
                                      ),
                              maxLines: isIpv6 ? 2 : 1,
                              softWrap: isIpv6,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              expanded
                                  ? context.l10n.toolsPublicIpTapCollapse
                                  : context.l10n.toolsPublicIpTapExpand,
                              style: textTheme.bodySmall?.copyWith(
                                fontSize: 11.5,
                                color: colorScheme.onSurfaceVariant,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ] else if (errorText.isNotEmpty) ...<Widget>[
                            Text(
                              context.l10n.toolsPublicIpCardTitle,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              errorText,
                              style: textTheme.bodySmall?.copyWith(
                                fontSize: 11.5,
                                color: AppTheme.statusError,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ] else ...<Widget>[
                            Text(
                              context.l10n.toolsPublicIpLoading,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (currentInfo != null) ...<Widget>[
                      IconButton(
                        tooltip: context.l10n.toolsCopyPublicIpTooltip,
                        constraints: const BoxConstraints.tightFor(
                          width: 34,
                          height: 34,
                        ),
                        padding: EdgeInsets.zero,
                        iconSize: 18,
                        color: colorScheme.onSurfaceVariant,
                        icon: const Icon(Icons.copy_rounded),
                        onPressed: () => copyToolText(
                          context,
                          currentInfo.ip,
                          context.l10n.toolsPublicIpLabel,
                        ),
                      ),
                      SizedBox(
                        width: 28,
                        height: 34,
                        child: Center(
                          child: AnimatedRotation(
                            turns: expanded ? 0.5 : 0.0,
                            duration: expandDuration,
                            child: Icon(
                              Icons.expand_more_rounded,
                              size: 20,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ] else
                      IconButton(
                        tooltip: context.l10n.commonRefresh,
                        constraints: const BoxConstraints.tightFor(
                          width: 34,
                          height: 34,
                        ),
                        padding: EdgeInsets.zero,
                        iconSize: 19,
                        onPressed: loading ? null : onRefresh,
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                  ],
                ),
              ),
            ),
            if (expanded && currentInfo != null) ...<Widget>[
              Divider(
                height: 1,
                thickness: 0.6,
                color: colorScheme.outlineVariant.withValues(alpha: 0.6),
              ),
              Container(
                width: double.infinity,
                color: colorScheme.surfaceContainerLowest.withValues(
                  alpha: 0.55,
                ),
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (isIpv6)
                      ToolKeyValueLine(
                        label: context.l10n.toolsPublicIpLabel,
                        value: currentInfo.ip,
                      ),
                    ToolKeyValueLine(
                      label: context.l10n.toolsLocationLabel,
                      value: currentInfo.location,
                    ),
                    ToolKeyValueLine(
                      label: context.l10n.toolsIspLabel,
                      value: currentInfo.isp,
                    ),
                    ToolKeyValueLine(label: 'ASN', value: currentInfo.asn),
                    ToolKeyValueLine(
                      label: context.l10n.toolsQueryLatencyLabel,
                      value: '${currentInfo.latencyMs} ms',
                    ),
                    ToolKeyValueLine(
                      label: context.l10n.toolsDataSourceLabel,
                      value: currentInfo.sourceName,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        _buildCompactCardButton(
                          context: context,
                          icon: Icons.refresh_rounded,
                          label: context.l10n.commonRefresh,
                          showLoading: loading,
                          onPressed: loading ? null : onRefresh,
                        ),
                        const SizedBox(width: 8),
                        _buildCompactCardButton(
                          context: context,
                          tonal: true,
                          icon: Icons.radar_rounded,
                          label: context.l10n.toolsDeepCheckShort,
                          onPressed: onOpenDeepCheck,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
