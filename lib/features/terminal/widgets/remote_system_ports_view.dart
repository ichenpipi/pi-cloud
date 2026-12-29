import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../models/remote_system_info.dart';

/// 远程主机网络监听端口子视图
class RemoteSystemPortsView extends StatelessWidget {
  /// 构造监听端口子视图
  const RemoteSystemPortsView({
    super.key,
    required this.ports,
    required this.errorText,
    required this.loading,
    required this.useSudo,
    required this.searchQuery,
    required this.onlyPublicPorts,
    required this.onSearchChanged,
    required this.onToggleOnlyPublicPorts,
  });

  /// 远程主机监听端口列表
  final List<ListeningPortInfo> ports;

  /// 端口列表拉取错误信息
  final String errorText;

  /// 是否正在全量刷新
  final bool loading;

  /// 当前是否已启用 `sudo -n`
  final bool useSudo;

  /// 当前搜索关键词
  final String searchQuery;

  /// 是否仅展示公开暴露的非回环监听端口
  final bool onlyPublicPorts;

  /// 搜索词变更回调
  final ValueChanged<String> onSearchChanged;

  /// 仅看公开端口开关变更回调
  final ValueChanged<bool> onToggleOnlyPublicPorts;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final String query = searchQuery.trim().toLowerCase();

    // 按公开暴露条件与关键词过滤端口列表
    final List<ListeningPortInfo> filtered = ports.where((
      ListeningPortInfo item,
    ) {
      if (onlyPublicPorts && !item.isPublicExposed) {
        return false;
      }

      if (query.isEmpty) {
        return true;
      }

      return item.port.toString().contains(query) ||
          item.localAddress.toLowerCase().contains(query) ||
          item.protocol.toLowerCase().contains(query) ||
          item.processName.toLowerCase().contains(query) ||
          (item.pid?.toString().contains(query) ?? false);
    }).toList();

    final bool anyMissingProcess = ports.any(
      (ListeningPortInfo p) => p.processName.isEmpty && p.pid == null,
    );

    final List<Widget> children = <Widget>[
      TextField(
        style: const TextStyle(fontSize: 13.5),
        decoration: InputDecoration(
          hintText: context.l10n.opsSystemSearchPortsHint,
          prefixIcon: const Icon(Icons.search_rounded, size: 18),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 36,
            minHeight: 36,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 8,
          ),
          isDense: true,
        ),
        onChanged: onSearchChanged,
      ),
      const SizedBox(height: 6),
      Row(
        children: <Widget>[
          FilterChip(
            label: Text(
              context.l10n.opsSystemOnlyPublicPorts,
              style: const TextStyle(fontSize: 11.5),
            ),
            selected: onlyPublicPorts,
            showCheckmark: false,
            visualDensity: const VisualDensity(horizontal: -2, vertical: -3),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            onSelected: onToggleOnlyPublicPorts,
          ),
          if (!useSudo && anyMissingProcess) ...<Widget>[
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                context.l10n.opsSystemPortsSudoHint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: 6),
    ];

    // 优先展示错误或空态提示
    if (errorText.isNotEmpty) {
      children.add(
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              context.l10n.opsSystemPortsFailed(errorText),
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
              context.l10n.opsSystemNoMatchingPorts,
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

    // 渲染监听端口卡片列表并支持点击复制端点
    for (final ListeningPortInfo port in filtered) {
      final Color exposureColor = port.isPublicExposed
          ? AppTheme.statusWarning
          : AppTheme.statusOnline;
      final String endpointLabel = port.localAddress.contains(':')
          ? '[${port.localAddress}]:${port.port}'
          : '${port.localAddress}:${port.port}';

      children.add(
        Card(
          margin: const EdgeInsets.only(bottom: 6),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: endpointLabel));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      context.l10n.opsSystemPortCopied(endpointLabel),
                    ),
                  ),
                );
              }
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
              child: Row(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      port.protocol.toUpperCase(),
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Text(
                              ':${port.port}',
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                port.localAddress,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 12,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (port.processName.isNotEmpty ||
                            port.pid != null) ...<Widget>[
                          const SizedBox(height: 2),
                          Text(
                            port.pid != null
                                ? '${port.processName.isNotEmpty ? port.processName : '-'} (PID ${port.pid})'
                                : port.processName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: exposureColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      port.isPublicExposed
                          ? context.l10n.opsSystemPortPublicBadge
                          : context.l10n.opsSystemPortLocalBadge,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: exposureColor,
                      ),
                    ),
                  ),
                ],
              ),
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
