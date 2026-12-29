import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../workbench_controller.dart';

/// 内置浏览器底部单手工具面板
///
/// 与底部固定 5 图标导航栏分工协作，收纳页面快捷操作（全屏 / 查找 / 复制 / 外部打开）、
/// 网页偏好开关磁贴与站点/标签清理操作；点击任一项后收起面板并返回对应动作标识。
class WorkbenchMenuSheet extends StatelessWidget {
  /// 构造内置浏览器底部工具面板
  const WorkbenchMenuSheet({
    super.key,
    required this.activeTab,
    required this.userAgentSummary,
    required this.showSiteAdBlock,
    required this.isSiteAdBlockAllowlisted,
  });

  /// 当前激活的网页标签
  final WorkbenchTab activeTab;

  /// 当前标签生效的 User-Agent 简短摘要（跟随全局时展示“默认”等短文案）
  final String userAgentSummary;

  /// 是否展示当前站点的广告屏蔽开关磁贴（需全局开启且当前页为 `http`/`https`）
  final bool showSiteAdBlock;

  /// 当前站点是否已加入广告屏蔽放行白名单
  final bool isSiteAdBlockAllowlisted;

  /// 弹出底部工具面板并异步返回用户选中的操作标识（取消关闭时返回 `null`）
  static Future<String?> show(
    BuildContext context, {
    required WorkbenchTab activeTab,
    required String userAgentSummary,
    required bool showSiteAdBlock,
    required bool isSiteAdBlockAllowlisted,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (BuildContext _) {
        return WorkbenchMenuSheet(
          activeTab: activeTab,
          userAgentSummary: userAgentSummary,
          showSiteAdBlock: showSiteAdBlock,
          isSiteAdBlockAllowlisted: isSiteAdBlockAllowlisted,
        );
      },
    );
  }

  /// 关闭面板并向调用方回传操作标识
  void _selectAction(BuildContext context, String action) {
    Navigator.of(context).pop(action);
  }

  /// 构建顶部单枚快捷导航图标按钮
  Widget _buildQuickActionButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String tooltip,
    required VoidCallback? onTap,
  }) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool enabled = onTap != null;
    final Color iconColor = enabled
        ? colorScheme.onSurface
        : colorScheme.onSurface.withValues(alpha: 0.34);
    final Color labelColor = enabled
        ? colorScheme.onSurfaceVariant
        : colorScheme.onSurfaceVariant.withValues(alpha: 0.4);

    return Expanded(
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(icon, size: 20, color: iconColor),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 11.5,
                      color: labelColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 构建单枚网页偏好切换磁贴（支持开关高亮态与右侧状态摘要）
  Widget _buildPreferenceTile(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String statusText,
    required bool active,
    required VoidCallback onTap,
    bool showChevron = false,
  }) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color backgroundColor = active
        ? colorScheme.primaryContainer.withValues(alpha: 0.6)
        : colorScheme.surfaceContainerLow;
    final Color borderColor = active
        ? colorScheme.primary.withValues(alpha: 0.45)
        : colorScheme.outlineVariant.withValues(alpha: 0.45);
    final Color foregroundColor = active
        ? colorScheme.primary
        : colorScheme.onSurface;
    final Color statusColor = active
        ? colorScheme.primary
        : colorScheme.onSurfaceVariant;

    return Material(
      color: backgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: <Widget>[
              Icon(icon, size: 18, color: foregroundColor),
              const SizedBox(width: 8),
              if (showChevron) ...<Widget>[
                Text(
                  label,
                  maxLines: 1,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontSize: 13.5,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                    color: foregroundColor,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          statusText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                fontSize: 12,
                                fontWeight: active
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                                color: statusColor,
                              ),
                        ),
                      ),
                      const SizedBox(width: 1),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: statusColor,
                      ),
                    ],
                  ),
                ),
              ] else ...<Widget>[
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 13.5,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                      color: foregroundColor,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  statusText,
                  maxLines: 1,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 12,
                    fontWeight: active ? FontWeight.w600 : FontWeight.normal,
                    color: statusColor,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// 从当前标签地址提取用于辅助展示的站点主机名
  String _resolveCurrentSiteHost() {
    final Uri? parsed = Uri.tryParse(activeTab.currentUrl);
    if (parsed == null) {
      return '';
    }
    return parsed.host.trim();
  }

  /// 构建底部扁平操作分组中的单行条目
  Widget _buildActionRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    String? trailingText,
    bool destructive = false,
  }) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color tintColor = destructive
        ? AppTheme.statusError
        : colorScheme.onSurface;
    final bool hasTrailingText =
        trailingText != null && trailingText.isNotEmpty;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 18, color: tintColor),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: tintColor,
                ),
              ),
            ),
            if (hasTrailingText) ...<Widget>[
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 140),
                child: Text(
                  trailingText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 12,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color borderColor = colorScheme.outlineVariant.withValues(
      alpha: 0.45,
    );
    final bool siteAdBlockActive = !isSiteAdBlockAllowlisted;
    final String onLabel = context.l10n.workbenchMenuStateOn;
    final String offLabel = context.l10n.workbenchMenuStateOff;
    final String currentSiteHost = _resolveCurrentSiteHost();

    // 构建网页偏好磁贴（含本站屏蔽广告时为 2×2 网格，否则 UA 磁贴占满第二行保持对称）
    final Widget desktopTile = _buildPreferenceTile(
      context,
      icon: Icons.desktop_windows_rounded,
      label: context.l10n.workbenchMenuDesktopShort,
      statusText: activeTab.isDesktopMode ? onLabel : offLabel,
      active: activeTab.isDesktopMode,
      onTap: () => _selectAction(context, 'desktop'),
    );
    final Widget darkTile = _buildPreferenceTile(
      context,
      icon: activeTab.forceDarkMode
          ? Icons.dark_mode_rounded
          : Icons.dark_mode_outlined,
      label: context.l10n.workbenchMenuForceDarkShort,
      statusText: activeTab.forceDarkMode ? onLabel : offLabel,
      active: activeTab.forceDarkMode,
      onTap: () => _selectAction(context, 'force_dark'),
    );
    final Widget userAgentTile = _buildPreferenceTile(
      context,
      icon: Icons.devices_other_rounded,
      label: showSiteAdBlock
          ? context.l10n.workbenchMenuUaShort
          : context.l10n.workbenchMenuUserAgent,
      statusText: userAgentSummary,
      active: activeTab.hasUserAgentOverride,
      showChevron: true,
      onTap: () => _selectAction(context, 'user_agent'),
    );

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            // 顶部 4 枚页面快捷操作按钮
            Row(
              children: <Widget>[
                _buildQuickActionButton(
                  context,
                  icon: Icons.fullscreen_rounded,
                  label: context.l10n.workbenchMenuFullscreenShort,
                  tooltip: context.l10n.workbenchFullscreenTooltip,
                  onTap: () => _selectAction(context, 'fullscreen'),
                ),
                const SizedBox(width: 8),
                _buildQuickActionButton(
                  context,
                  icon: Icons.find_in_page_outlined,
                  label: context.l10n.workbenchMenuFindShort,
                  tooltip: context.l10n.workbenchMenuFindInPage,
                  onTap: () => _selectAction(context, 'find'),
                ),
                const SizedBox(width: 8),
                _buildQuickActionButton(
                  context,
                  icon: Icons.copy_rounded,
                  label: context.l10n.commonCopy,
                  tooltip: context.l10n.workbenchMenuCopyUrl,
                  onTap: () => _selectAction(context, 'copy'),
                ),
                const SizedBox(width: 8),
                _buildQuickActionButton(
                  context,
                  icon: Icons.open_in_new_rounded,
                  label: context.l10n.workbenchMenuExternalShort,
                  tooltip: context.l10n.workbenchMenuOpenExternal,
                  onTap: () => _selectAction(context, 'external'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // 中间网页偏好开关磁贴区
            Row(
              children: <Widget>[
                Expanded(child: desktopTile),
                const SizedBox(width: 8),
                Expanded(child: darkTile),
              ],
            ),
            const SizedBox(height: 8),
            if (showSiteAdBlock)
              Row(
                children: <Widget>[
                  Expanded(child: userAgentTile),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildPreferenceTile(
                      context,
                      icon: siteAdBlockActive
                          ? Icons.shield_outlined
                          : Icons.remove_moderator_outlined,
                      label: context.l10n.workbenchMenuAdBlockShort,
                      statusText: siteAdBlockActive ? onLabel : offLabel,
                      active: siteAdBlockActive,
                      onTap: () => _selectAction(context, 'toggle_adblock'),
                    ),
                  ),
                ],
              )
            else
              userAgentTile,
            const SizedBox(height: 10),
            // 底部扁平无箭头站点与标签操作分组
            Material(
              color: colorScheme.surfaceContainerLow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: borderColor),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _buildActionRow(
                    context,
                    icon: Icons.cleaning_services_outlined,
                    label: context.l10n.workbenchMenuClearSiteData,
                    trailingText: currentSiteHost,
                    onTap: () => _selectAction(context, 'clear_site_data'),
                  ),
                  Divider(height: 1, thickness: 1, color: borderColor),
                  _buildActionRow(
                    context,
                    icon: Icons.close_rounded,
                    label: context.l10n.workbenchMenuCloseTab,
                    destructive: true,
                    onTap: () => _selectAction(context, 'close_current'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
