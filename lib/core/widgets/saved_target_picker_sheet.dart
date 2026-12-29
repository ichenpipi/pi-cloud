import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/models/network_target_filter.dart';
import '../../data/models/registered_domain.dart';
import '../../data/models/service_item.dart';
import '../../data/models/ssh_host.dart';
import '../../data/presets/default_catalog.dart';
import '../../data/repositories/catalog_repository.dart';
import '../l10n/app_l10n.dart';
import 'category_badge.dart';

/// 根据服务条目解析目标主机与默认端口，构造目标选择项
_TargetPickerRow _buildServiceTargetRow(
  ServiceItem service, {
  int? accentColorValue,
}) {
  final Uri? uri = Uri.tryParse(service.url);
  final String host = (uri != null && uri.host.isNotEmpty)
      ? uri.host
      : service.url;
  final int port = (uri != null && uri.hasPort)
      ? uri.port
      : ((uri != null && uri.scheme == 'http') ? 80 : 443);

  return _TargetPickerRow.item(
    title: service.name,
    subtitle: '$host:$port',
    host: host,
    port: port,
    icon: ServiceIconRegistry.resolveIcon(service.iconKey),
    accentColorValue: accentColorValue,
  );
}

/// 将目标类型枚举转换为本地化短标签
String _networkTargetKindLabel(BuildContext context, NetworkTargetKind kind) {
  switch (kind) {
    case NetworkTargetKind.domain:
      return context.l10n.toolsTargetKindDomain;
    case NetworkTargetKind.ip:
      return context.l10n.toolsTargetKindIp;
    case NetworkTargetKind.url:
      return context.l10n.toolsTargetKindUrl;
  }
}

/// 按固定视觉顺序返回允许的目标类型列表（域名 → IP → 网址）
List<NetworkTargetKind> _orderedTargetKinds(Set<NetworkTargetKind> kinds) {
  return <NetworkTargetKind>[
    if (kinds.contains(NetworkTargetKind.domain)) NetworkTargetKind.domain,
    if (kinds.contains(NetworkTargetKind.ip)) NetworkTargetKind.ip,
    if (kinds.contains(NetworkTargetKind.url)) NetworkTargetKind.url,
  ];
}

/// 构造目标类型过滤范围的简洁描述文本（如「IP」「域名 / IP」）
String _formatTargetScopeLabel(
  BuildContext context,
  Set<NetworkTargetKind> kinds,
) {
  final List<NetworkTargetKind> ordered = _orderedTargetKinds(kinds);
  return ordered
      .map((NetworkTargetKind k) => _networkTargetKindLabel(context, k))
      .join(' / ');
}

/// 将过滤后的目标集合展平为选择抽屉的列表行模型
List<_TargetPickerRow> _buildTargetPickerRows(
  BuildContext context,
  FilteredNetworkTargets filtered,
) {
  final List<_TargetPickerRow> rows = <_TargetPickerRow>[];

  // 1. 优先追加已登记域名分组
  if (filtered.domains.isNotEmpty) {
    rows.add(
      _TargetPickerRow.sectionHeader(context.l10n.toolsRegisteredDomainsGroup),
    );
    for (final RegisteredDomain item in filtered.domains) {
      final List<String> metaParts = <String>[
        if (item.note.isNotEmpty) item.note,
        if (item.registrar.isNotEmpty) item.registrar,
        if (item.dnsProvider.isNotEmpty) item.dnsProvider,
      ];
      rows.add(
        _TargetPickerRow.item(
          title: item.domain,
          subtitle: metaParts.isNotEmpty
              ? metaParts.join(' / ')
              : '${item.domain}:443',
          host: item.domain,
          port: 443,
          icon: Icons.language_rounded,
        ),
      );
    }
  }

  // 2. 追加 SSH 主机分组
  if (filtered.sshHosts.isNotEmpty) {
    rows.add(_TargetPickerRow.sectionHeader(context.l10n.toolsSshHostsGroup));
    for (final SshHost host in filtered.sshHosts) {
      rows.add(
        _TargetPickerRow.item(
          title: host.displayTitle,
          subtitle: '${host.host}:${host.port}',
          host: host.host,
          port: host.port,
          icon: Icons.terminal_rounded,
        ),
      );
    }
  }

  // 3. 按分类分组追加符合条件的已配置服务
  if (filtered.hasServices) {
    rows.add(
      _TargetPickerRow.sectionHeader(context.l10n.toolsSavedServicesGroup),
    );
    for (final FilteredServiceCategoryGroup group in filtered.serviceGroups) {
      rows.add(
        _TargetPickerRow.categoryHeader(
          title: group.category.name,
          badge: group.category.badge,
          colorValue: group.category.colorValue,
          count: group.services.length,
        ),
      );
      for (final ServiceItem svc in group.services) {
        rows.add(
          _buildServiceTargetRow(
            svc,
            accentColorValue: group.category.colorValue,
          ),
        );
      }
    }

    for (final ServiceItem svc in filtered.orphanServices) {
      rows.add(_buildServiceTargetRow(svc));
    }
  }

  return rows;
}

/// 弹出可按目标类型组合过滤的选择抽屉（支持已登记域名、SSH 主机与已配置服务）
Future<void> showSavedNetworkTargetPicker(
  BuildContext context,
  WidgetRef ref, {
  required void Function(String host, int port) onSelected,
  Set<NetworkTargetKind> allowedKinds = NetworkTargetFilterPresets.all,
}) async {
  final List<RegisteredDomain> registeredDomains =
      ref.read(domainsProvider).value ?? const <RegisteredDomain>[];
  final List<SshHost> sshHosts =
      ref.read(sshHostsProvider).value ?? const <SshHost>[];
  final CatalogData? catalog = ref.read(catalogProvider).value;
  final Set<NetworkTargetKind> effectiveAllowed = allowedKinds.isEmpty
      ? NetworkTargetFilterPresets.all
      : allowedKinds;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (BuildContext _) {
      return _SavedNetworkTargetPickerSheet(
        registeredDomains: registeredDomains,
        sshHosts: sshHosts,
        catalog: catalog,
        allowedKinds: effectiveAllowed,
        onSelected: onSelected,
      );
    },
  );
}

/// 支持目标类型组合与顶部快捷筛选的底部目标选择抽屉
class _SavedNetworkTargetPickerSheet extends StatefulWidget {
  /// 构造目标选择抽屉
  const _SavedNetworkTargetPickerSheet({
    required this.registeredDomains,
    required this.sshHosts,
    required this.catalog,
    required this.allowedKinds,
    required this.onSelected,
  });

  /// 全量已登记域名
  final List<RegisteredDomain> registeredDomains;

  /// 全量 SSH 主机
  final List<SshHost> sshHosts;

  /// 服务目录快照
  final CatalogData? catalog;

  /// 调用方声明允许的目标类型组合
  final Set<NetworkTargetKind> allowedKinds;

  /// 点选目标后的回调
  final void Function(String host, int port) onSelected;

  @override
  State<_SavedNetworkTargetPickerSheet> createState() =>
      _SavedNetworkTargetPickerSheetState();
}

/// 目标选择抽屉状态类
class _SavedNetworkTargetPickerSheetState
    extends State<_SavedNetworkTargetPickerSheet> {
  /// 抽屉内当前手动点选的细化类型（为 `null` 表示展示 `allowedKinds` 全部允许类型）
  NetworkTargetKind? _selectedKindFilter;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final List<NetworkTargetKind> orderedAllowed = _orderedTargetKinds(
      widget.allowedKinds,
    );
    final bool showScopeBadge =
        orderedAllowed.length < NetworkTargetKind.values.length;
    final bool showFilterChips = orderedAllowed.length > 1;

    final Set<NetworkTargetKind> activeKinds = _selectedKindFilter != null
        ? <NetworkTargetKind>{_selectedKindFilter!}
        : widget.allowedKinds;

    final FilteredNetworkTargets filtered = filterSavedNetworkTargets(
      registeredDomains: widget.registeredDomains,
      sshHosts: widget.sshHosts,
      catalog: widget.catalog,
      allowedKinds: activeKinds,
    );
    final List<_TargetPickerRow> rows = _buildTargetPickerRows(
      context,
      filtered,
    );
    final bool isRestricted =
        activeKinds.length < NetworkTargetKind.values.length;
    final double bottomSafe = MediaQuery.paddingOf(context).bottom;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.66,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: <Widget>[
                Text(
                  context.l10n.toolsPickTargetTitle,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (showScopeBadge) ...<Widget>[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer.withValues(
                        alpha: 0.72,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _formatTargetScopeLabel(context, widget.allowedKinds),
                      style: textTheme.labelSmall?.copyWith(
                        color: colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (showFilterChips)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    ChoiceChip(
                      label: Text(context.l10n.toolsTargetKindAll),
                      selected: _selectedKindFilter == null,
                      visualDensity: const VisualDensity(
                        horizontal: -2,
                        vertical: -3,
                      ),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      onSelected: (_) {
                        setState(() {
                          _selectedKindFilter = null;
                        });
                      },
                    ),
                    for (final NetworkTargetKind kind in orderedAllowed)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          label: Text(_networkTargetKindLabel(context, kind)),
                          selected: _selectedKindFilter == kind,
                          visualDensity: const VisualDensity(
                            horizontal: -2,
                            vertical: -3,
                          ),
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          onSelected: (_) {
                            setState(() {
                              _selectedKindFilter = kind;
                            });
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          if (rows.isEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + bottomSafe),
              child: Text(
                isRestricted
                    ? context.l10n.toolsPickTargetEmptyFiltered(
                        _formatTargetScopeLabel(context, activeKinds),
                      )
                    : context.l10n.toolsPickTargetEmpty,
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            Flexible(
              child: RepaintBoundary(
                child: ListView.builder(
                  shrinkWrap: true,
                  padding: EdgeInsets.fromLTRB(8, 0, 8, 20 + bottomSafe),
                  itemCount: rows.length,
                  itemBuilder: (BuildContext _, int index) {
                    final _TargetPickerRow row = rows[index];
                    if (row.type == _TargetPickerRowType.sectionHeader) {
                      return Padding(
                        padding: EdgeInsets.fromLTRB(
                          8,
                          index == 0 ? 4 : 12,
                          8,
                          4,
                        ),
                        child: Text(
                          row.title,
                          style: textTheme.labelMedium?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      );
                    }

                    if (row.type == _TargetPickerRowType.categoryHeader) {
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                        child: Row(
                          children: <Widget>[
                            CategoryBadge(
                              label: row.badge,
                              colorValue:
                                  row.accentColorValue ??
                                  AppTheme.defaultSeedColorValue,
                              size: 22,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                row.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '(${row.count})',
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    final int? accentColorValue = row.accentColorValue;
                    return ListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      leading: Icon(
                        row.icon,
                        size: 20,
                        color: accentColorValue != null
                            ? Color(accentColorValue)
                            : null,
                      ),
                      title: Text(
                        row.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        row.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        widget.onSelected(row.host, row.port);
                      },
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 目标选择抽屉行类型
enum _TargetPickerRowType {
  /// 顶层区块标题（如 SSH 主机、已配置服务）
  sectionHeader,

  /// 服务分类子标题（含分类徽章与数量）
  categoryHeader,

  /// 可点选的目标条目
  item,
}

/// 目标选择抽屉的预解析行模型（区块标题、分类标题或可选目标项）
class _TargetPickerRow {
  /// 构造顶层区块标题行
  const _TargetPickerRow.sectionHeader(this.title)
    : type = _TargetPickerRowType.sectionHeader,
      subtitle = '',
      host = '',
      port = 0,
      icon = Icons.public_rounded,
      badge = '',
      accentColorValue = null,
      count = 0;

  /// 构造服务分类子标题行
  const _TargetPickerRow.categoryHeader({
    required this.title,
    required this.badge,
    required int colorValue,
    required this.count,
  }) : type = _TargetPickerRowType.categoryHeader,
       subtitle = '',
       host = '',
       port = 0,
       icon = Icons.public_rounded,
       accentColorValue = colorValue;

  /// 构造可选目标项行
  const _TargetPickerRow.item({
    required this.title,
    required this.subtitle,
    required this.host,
    required this.port,
    required this.icon,
    this.accentColorValue,
  }) : type = _TargetPickerRowType.item,
       badge = '',
       count = 0;

  /// 当前行类型
  final _TargetPickerRowType type;

  /// 主标题、区块名或分类名
  final String title;

  /// 副标题（`host:port`）
  final String subtitle;

  /// 目标主机地址
  final String host;

  /// 目标端口号
  final int port;

  /// 目标项左侧展示图标
  final IconData icon;

  /// 分类徽章短文本（仅 `categoryHeader` 使用）
  final String badge;

  /// 分类主题色 ARGB 值（可选，未归属分类时为空）
  final int? accentColorValue;

  /// 分类下包含的服务数量（仅 `categoryHeader` 使用）
  final int count;
}
