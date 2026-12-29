import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/utils/format_utils.dart';
import '../../core/widgets/app_popup_menu.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/reorderable_helpers.dart';
import '../../data/models/registered_domain.dart';
import '../../data/models/service_item.dart';
import '../../data/repositories/catalog_repository.dart';
import '../../app/profile_import_helper.dart';
import '../../data/network/rdap_models.dart';
import '../../data/models/ssh_host.dart';
import 'domain_editor_sheet.dart';

/// 从当前已配置的服务与 SSH 主机中提取尚未登记的候选根域名列表
List<String> collectExtractableDomains({
  required CatalogData? catalog,
  required List<SshHost> sshHosts,
  required List<RegisteredDomain> existingDomains,
}) {
  final Set<String> registered = existingDomains
      .map((RegisteredDomain item) => item.domain)
      .toSet();
  final List<String> candidates = <String>[];
  final Set<String> seen = <String>{};

  void addCandidate(String rawHost) {
    final String apex = RegisteredDomain.extractCandidateApexDomain(rawHost);
    if (apex.isEmpty || registered.contains(apex) || seen.contains(apex)) {
      return;
    }

    seen.add(apex);
    candidates.add(apex);
  }

  if (catalog != null) {
    for (final ServiceItem service in catalog.services) {
      addCandidate(service.url);
    }
  }

  for (final SshHost host in sshHosts) {
    addCandidate(host.host);
  }

  return candidates;
}

/// 弹出“从已有服务与主机提取候选域名”多选抽屉，确认后批量登记
Future<void> showExtractDomainsSheet(
  BuildContext context,
  WidgetRef ref,
) async {
  final CatalogData? catalog = ref.read(catalogProvider).value;
  final List<SshHost> sshHosts =
      ref.read(sshHostsProvider).value ?? const <SshHost>[];
  final List<RegisteredDomain> existing =
      ref.read(domainsProvider).value ?? const <RegisteredDomain>[];

  final List<String> candidates = collectExtractableDomains(
    catalog: catalog,
    sshHosts: sshHosts,
    existingDomains: existing,
  );

  if (candidates.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.domainsExtractEmpty)),
    );
    return;
  }

  final List<String>? picked = await showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (BuildContext _) {
      return _ExtractDomainsSheet(candidates: candidates);
    },
  );

  if (picked == null || picked.isEmpty || !context.mounted) {
    return;
  }

  final int added = await ref
      .read(domainsProvider.notifier)
      .addDomainsBatch(picked);
  if (context.mounted && added > 0) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.domainsExtractSuccess(added))),
    );
  }
}

/// 独立域名资产管理视图（挂接在服务页顶部「域名」标签下）
class DomainsTabView extends ConsumerStatefulWidget {
  /// 构造域名管理视图
  const DomainsTabView({
    super.key,
    required this.searchQuery,
    required this.onAddDomain,
    required this.onExtractDomains,
  });

  /// 当前顶栏搜索词（小写，空串表示未搜索）
  final String searchQuery;

  /// 点击新增登记域名回调
  final VoidCallback onAddDomain;

  /// 点击从已有服务/主机提取域名回调
  final VoidCallback onExtractDomains;

  @override
  ConsumerState<DomainsTabView> createState() => _DomainsTabViewState();
}

/// 域名管理视图状态类
class _DomainsTabViewState extends ConsumerState<DomainsTabView> {
  /// 按当前搜索词过滤域名列表
  List<RegisteredDomain> _filterDomains(List<RegisteredDomain> input) {
    final String query = widget.searchQuery;
    if (query.isEmpty) {
      return input;
    }

    return input.where((RegisteredDomain item) {
      return item.domain.contains(query) ||
          item.note.toLowerCase().contains(query) ||
          item.registrar.toLowerCase().contains(query) ||
          item.dnsProvider.toLowerCase().contains(query);
    }).toList();
  }

  /// 弹出编辑抽屉并保存更新
  Future<void> _handleEditDomain(
    RegisteredDomain item,
    List<RegisteredDomain> allDomains,
  ) async {
    final Set<String> existingSet = allDomains
        .map((RegisteredDomain e) => e.domain)
        .toSet();
    final DomainFormResult? result = await DomainEditorSheet.show(
      context,
      initial: item,
      existingDomains: existingSet,
    );
    if (result == null) {
      return;
    }

    final bool saved = await ref
        .read(domainsProvider.notifier)
        .updateDomain(
          item.copyWith(
            domain: result.domain,
            note: result.note,
            registrar: result.registrar,
            dnsProvider: result.dnsProvider,
            expiresAt: result.expiresAt,
            clearExpiresAt: result.expiresAt == null,
          ),
        );
    if (!saved && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.domainsDuplicateExists)),
      );
    }
  }

  /// 二次确认后删除单条域名记录
  Future<void> _handleDeleteDomain(RegisteredDomain item) async {
    final bool confirmed = await showDestructiveConfirmDialog(
      context: context,
      title: context.l10n.domainsDeleteTitle,
      content: context.l10n.domainsDeleteContent(item.domain),
      confirmLabel: context.l10n.commonDelete,
    );
    if (confirmed) {
      await ref.read(domainsProvider.notifier).deleteDomain(item.id);
    }
  }

  /// 复制域名文本并弹出反馈
  Future<void> _handleCopyDomain(String domain) async {
    await Clipboard.setData(ClipboardData(text: domain));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.domainsCopied(domain))),
      );
    }
  }

  /// 按需通过 RDAP 查询并刷新单条域名的注册商、DNS 服务商与到期日
  Future<void> _handleRefreshRdap(RegisteredDomain item) async {
    if (ref.read(domainsRefreshingIdsProvider).contains(item.id)) {
      return;
    }

    try {
      final RegisteredDomain updated = await ref
          .read(domainsProvider.notifier)
          .refreshFromRdap(item.id);
      if (!mounted) {
        return;
      }

      final bool changed =
          updated.registrar != item.registrar ||
          updated.dnsProvider != item.dnsProvider ||
          updated.expiresAt != item.expiresAt;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            changed
                ? context.l10n.domainsRdapRefreshed(item.domain)
                : context.l10n.domainsRdapRefreshNoData,
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.domainsRdapRefreshFailed(
                item.domain,
                RdapTargetHelper.formatLookupError(error),
              ),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<RegisteredDomain>> domainsAsync = ref.watch(
      domainsProvider,
    );
    final Set<String> refreshingIds = ref.watch(domainsRefreshingIdsProvider);
    final CatalogData? catalog = ref.watch(catalogProvider).value;
    final List<SshHost> sshHosts =
        ref.watch(sshHostsProvider).value ?? const <SshHost>[];

    return domainsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (Object error, StackTrace _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(context.l10n.domainsLoadFailed('$error')),
        ),
      ),
      data: (List<RegisteredDomain> domains) {
        final bool hasExtractable = collectExtractableDomains(
          catalog: catalog,
          sshHosts: sshHosts,
          existingDomains: domains,
        ).isNotEmpty;

        if (domains.isEmpty) {
          return _EmptyDomainsView(
            hasExtractable: hasExtractable,
            onAddDomain: widget.onAddDomain,
            onExtractDomains: widget.onExtractDomains,
            onImportPaste: () =>
                ProfileImportHelper.importFromPaste(context, ref),
          );
        }

        final bool isFiltering = widget.searchQuery.isNotEmpty;
        final List<RegisteredDomain> visible = _filterDomains(domains);
        if (isFiltering && visible.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.search_off_rounded,
                    size: 48,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    context.l10n.domainsNoMatch,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
            ),
          );
        }

        return ReorderableListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          buildDefaultDragHandles: false,
          proxyDecorator: buildAppReorderProxyDecorator,
          onReorderStart: (_) => triggerReorderHaptic(),
          onReorderItem: (int oldIndex, int newIndex) {
            if (isFiltering) {
              return;
            }

            ref
                .read(domainsProvider.notifier)
                .reorderDomains(oldIndex, newIndex);
          },
          header: Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
            child: Row(
              children: <Widget>[
                Text(
                  context.l10n.domainsCountHeader(domains.length),
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                if (hasExtractable && !isFiltering)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: widget.onExtractDomains,
                    icon: const Icon(Icons.auto_awesome_outlined, size: 15),
                    label: Text(
                      context.l10n.domainsExtractButton,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
              ],
            ),
          ),
          itemCount: visible.length,
          itemBuilder: (BuildContext _, int domainIndex) {
            final RegisteredDomain item = visible[domainIndex];
            return ReorderableDelayedDragStartListener(
              key: ValueKey<String>('domain_${item.id}'),
              index: domainIndex,
              enabled: !isFiltering,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _DomainAssetCard(
                  item: item,
                  isRefreshing: refreshingIds.contains(item.id),
                  onTap: () => _handleEditDomain(item, domains),
                  onCopy: () => _handleCopyDomain(item.domain),
                  onRefreshRdap: () => _handleRefreshRdap(item),
                  onDelete: () => _handleDeleteDomain(item),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// 域名列表空态引导视图
class _EmptyDomainsView extends StatelessWidget {
  /// 构造空态引导视图
  const _EmptyDomainsView({
    required this.hasExtractable,
    required this.onAddDomain,
    required this.onExtractDomains,
    required this.onImportPaste,
  });

  /// 当前是否存在可从已有服务或主机提取的候选域名
  final bool hasExtractable;

  /// 手动登记域名回调
  final VoidCallback onAddDomain;

  /// 从已有服务/主机提取回调
  final VoidCallback onExtractDomains;

  /// 粘贴统一配置导入回调
  final VoidCallback onImportPaste;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.language_rounded,
              size: 56,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 12),
            Text(
              context.l10n.domainsEmptyTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              context.l10n.domainsEmptySubtitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: <Widget>[
                FilledButton.icon(
                  onPressed: onAddDomain,
                  icon: const Icon(Icons.add_rounded),
                  label: Text(context.l10n.domainsAddButton),
                ),
                if (hasExtractable)
                  OutlinedButton.icon(
                    onPressed: onExtractDomains,
                    icon: const Icon(Icons.auto_awesome_outlined),
                    label: Text(context.l10n.domainsExtractButton),
                  ),
                OutlinedButton.icon(
                  onPressed: onImportPaste,
                  icon: const Icon(Icons.paste_rounded),
                  label: Text(context.l10n.commonPasteProfileImport),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 单个域名轻量资产卡片
class _DomainAssetCard extends StatelessWidget {
  /// 构造域名资产卡片
  const _DomainAssetCard({
    required this.item,
    required this.isRefreshing,
    required this.onTap,
    required this.onCopy,
    required this.onRefreshRdap,
    required this.onDelete,
  });

  /// 域名资产条目
  final RegisteredDomain item;

  /// 当前是否正在拉取 RDAP 信息
  final bool isRefreshing;

  /// 点击卡片编辑回调
  final VoidCallback onTap;

  /// 复制域名回调
  final VoidCallback onCopy;

  /// 通过 RDAP 刷新注册商与到期日回调
  final VoidCallback onRefreshRdap;

  /// 删除回调
  final VoidCallback onDelete;

  /// 构建单个紧凑元信息标签
  Widget _buildMetaTag(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 12.5, color: colorScheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              '$label: $value',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: 11.5,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建到期剩余天数状态徽章
  Widget _buildExpiryBadge(BuildContext context, int daysLeft) {
    final Color accentColor;
    final String label;
    if (daysLeft < 0) {
      accentColor = AppTheme.statusError;
      label = context.l10n.domainsExpired;
    } else if (daysLeft == 0) {
      accentColor = AppTheme.statusError;
      label = context.l10n.domainsExpiryToday;
    } else if (daysLeft <= 30) {
      accentColor = AppTheme.statusWarning;
      label = context.l10n.domainsDaysRemaining(daysLeft);
    } else {
      accentColor = AppTheme.statusOnline;
      label = context.l10n.domainsDaysRemaining(daysLeft);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: accentColor,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final int? daysLeft = item.daysUntilExpiry;
    final bool hasMeta =
        item.registrar.isNotEmpty ||
        item.dnsProvider.isNotEmpty ||
        item.expiresAt != null;

    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer.withValues(
                        alpha: 0.72,
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: isRefreshing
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
                            Icons.language_rounded,
                            size: 19,
                            color: colorScheme.primary,
                          ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                item.domain,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleSmall?.copyWith(
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                ),
                              ),
                            ),
                            if (daysLeft != null) ...<Widget>[
                              const SizedBox(width: 8),
                              _buildExpiryBadge(context, daysLeft),
                            ],
                          ],
                        ),
                        if (item.note.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 2),
                          Text(
                            item.note,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: context.l10n.domainsMenuCopy,
                    constraints: const BoxConstraints.tightFor(
                      width: 34,
                      height: 34,
                    ),
                    padding: EdgeInsets.zero,
                    iconSize: 18,
                    color: colorScheme.onSurfaceVariant,
                    icon: const Icon(Icons.copy_rounded),
                    onPressed: onCopy,
                  ),
                  PopupMenuButton<String>(
                    padding: EdgeInsets.zero,
                    iconSize: 20,
                    onSelected: (String action) {
                      if (action == 'edit') {
                        onTap();
                      } else if (action == 'refresh') {
                        onRefreshRdap();
                      } else if (action == 'copy') {
                        onCopy();
                      } else if (action == 'delete') {
                        onDelete();
                      }
                    },
                    itemBuilder: (BuildContext menuContext) {
                      return <PopupMenuEntry<String>>[
                        buildAppPopupMenuItem<String>(
                          value: 'edit',
                          icon: Icons.edit_outlined,
                          label: menuContext.l10n.domainsMenuEdit,
                        ),
                        buildAppPopupMenuItem<String>(
                          value: 'refresh',
                          icon: Icons.sync_rounded,
                          label: menuContext.l10n.domainsMenuRefreshRdap,
                          enabled: !isRefreshing,
                        ),
                        buildAppPopupMenuItem<String>(
                          value: 'copy',
                          icon: Icons.copy_rounded,
                          label: menuContext.l10n.domainsMenuCopy,
                        ),
                        const PopupMenuDivider(),
                        buildAppPopupMenuItem<String>(
                          value: 'delete',
                          icon: Icons.delete_outline_rounded,
                          label: menuContext.l10n.domainsMenuDelete,
                          destructive: true,
                        ),
                      ];
                    },
                  ),
                ],
              ),
              if (hasMeta) ...<Widget>[
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      if (item.registrar.isNotEmpty)
                        _buildMetaTag(
                          context,
                          icon: Icons.storefront_outlined,
                          label: context.l10n.domainsRegistrarLabel,
                          value: item.registrar,
                        ),
                      if (item.dnsProvider.isNotEmpty)
                        _buildMetaTag(
                          context,
                          icon: Icons.dns_outlined,
                          label: context.l10n.domainsDnsProviderLabel,
                          value: item.dnsProvider,
                        ),
                      if (item.expiresAt != null)
                        _buildMetaTag(
                          context,
                          icon: Icons.event_outlined,
                          label: context.l10n.domainsExpiresLabel,
                          value: FormatUtils.formatLocalDate(item.expiresAt!),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 批量勾选并导入候选域名的底部抽屉
class _ExtractDomainsSheet extends StatefulWidget {
  /// 构造候选域名提取抽屉
  const _ExtractDomainsSheet({required this.candidates});

  /// 已去重且排除已登记项的候选根域名列表
  final List<String> candidates;

  @override
  State<_ExtractDomainsSheet> createState() => _ExtractDomainsSheetState();
}

/// 候选域名提取抽屉状态类
class _ExtractDomainsSheetState extends State<_ExtractDomainsSheet> {
  /// 当前勾选的候选域名集合
  late final Set<String> _selected;

  @override
  void initState() {
    super.initState();
    _selected = Set<String>.from(widget.candidates);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.65,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Text(
              context.l10n.domainsExtractSheetTitle,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              context.l10n.domainsExtractSheetSubtitle,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: widget.candidates.length,
              itemBuilder: (BuildContext _, int index) {
                final String domain = widget.candidates[index];
                final bool checked = _selected.contains(domain);
                return CheckboxListTile(
                  dense: true,
                  value: checked,
                  title: Text(
                    domain,
                    style: const TextStyle(fontFamily: 'monospace'),
                  ),
                  onChanged: (bool? next) {
                    setState(() {
                      if (next == true) {
                        _selected.add(domain);
                      } else {
                        _selected.remove(domain);
                      }
                    });
                  },
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _selected.isEmpty
                    ? null
                    : () {
                        final List<String> ordered = widget.candidates
                            .where((String d) => _selected.contains(d))
                            .toList();
                        Navigator.of(context).pop(ordered);
                      },
                child: Text(
                  context.l10n.domainsExtractConfirmButton(_selected.length),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
