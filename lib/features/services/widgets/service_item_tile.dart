import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/widgets/app_popup_menu.dart';
import '../../../data/models/probe_result.dart';
import '../../../data/models/service_item.dart';
import '../../../data/presets/default_catalog.dart';
import 'probe_badges_row.dart';

/// 单条服务列表项（含状态灯、耗时、TLS 证书剩余天数与快捷菜单）
class ServiceItemTile extends StatelessWidget {
  /// 构造服务列表项
  const ServiceItemTile({
    super.key,
    required this.service,
    required this.accentColor,
    required this.probeResult,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    required this.onTogglePin,
    required this.onProbe,
  });

  /// 服务对象
  final ServiceItem service;

  /// 分类强调色
  final Color accentColor;

  /// 测活结果
  final ProbeResult? probeResult;

  /// 点击打开回调
  final VoidCallback onTap;

  /// 编辑回调
  final VoidCallback onEdit;

  /// 删除回调
  final VoidCallback onDelete;

  /// 置顶切换回调
  final VoidCallback onTogglePin;

  /// 单条测活回调
  final VoidCallback onProbe;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                ServiceIconRegistry.resolveIcon(service.iconKey),
                size: 20,
                color: accentColor,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          service.name,
                          style: Theme.of(context).textTheme.bodyLarge
                              ?.copyWith(fontWeight: FontWeight.w500),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (service.pinned) ...<Widget>[
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.push_pin_rounded,
                          size: 14,
                          color: AppTheme.statusWarning,
                        ),
                      ],
                      if (service.openMode ==
                          ServiceOpenMode.externalBrowser) ...<Widget>[
                        const SizedBox(width: 4),
                        Icon(
                          Icons.open_in_new_rounded,
                          size: 14,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    service.displayHost,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (probeResult != null) ...<Widget>[
                    const SizedBox(height: 5),
                    ProbeBadgesRow(result: probeResult!),
                  ],
                ],
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (String action) async {
                if (action == 'edit') {
                  onEdit();
                } else if (action == 'probe') {
                  onProbe();
                } else if (action == 'copy') {
                  await Clipboard.setData(ClipboardData(text: service.url));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(context.l10n.serviceUrlCopied)),
                    );
                  }
                } else if (action == 'pin') {
                  onTogglePin();
                } else if (action == 'delete') {
                  onDelete();
                }
              },
              itemBuilder: (BuildContext context) {
                return <PopupMenuEntry<String>>[
                  buildAppPopupMenuItem<String>(
                    value: 'edit',
                    icon: Icons.edit_outlined,
                    label: context.l10n.serviceMenuEdit,
                  ),
                  buildAppPopupMenuItem<String>(
                    value: 'probe',
                    icon: Icons.radar_rounded,
                    label: context.l10n.serviceMenuProbe,
                  ),
                  buildAppPopupMenuItem<String>(
                    value: 'copy',
                    icon: Icons.copy_rounded,
                    label: context.l10n.serviceMenuCopyUrl,
                  ),
                  buildAppPopupMenuItem<String>(
                    value: 'pin',
                    icon: service.pinned
                        ? Icons.push_pin_outlined
                        : Icons.push_pin_rounded,
                    label: service.pinned
                        ? context.l10n.serviceMenuUnpin
                        : context.l10n.serviceMenuPin,
                  ),
                  const PopupMenuDivider(),
                  buildAppPopupMenuItem<String>(
                    value: 'delete',
                    icon: Icons.delete_outline_rounded,
                    label: context.l10n.serviceMenuDelete,
                    destructive: true,
                  ),
                ];
              },
            ),
          ],
        ),
      ),
    );
  }
}
