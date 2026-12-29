import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/utils/diagnostic_error_formatter.dart';
import '../../../core/utils/network_input_validators.dart';
import '../../../core/widgets/saved_target_picker_sheet.dart';
import '../../../data/models/network_target_filter.dart';
import '../services/dns_lookup_service.dart';
import '../widgets/tool_common_widgets.dart';

/// 独立子页：多解析器 DNS 同屏对比与 DoH 记录查询
class DnsToolPage extends ConsumerStatefulWidget {
  /// 构造 DNS 查询与对比子页
  const DnsToolPage({super.key});

  @override
  ConsumerState<DnsToolPage> createState() => _DnsToolPageState();
}

/// DNS 查询与多解析器对比子页状态类
class _DnsToolPageState extends ConsumerState<DnsToolPage> {
  /// 域名输入框
  final TextEditingController _domainController = TextEditingController();

  /// 当前记录类型
  String _recordType = 'A';

  /// 参与查询对比的解析器集合（默认全部勾选以同屏对比）
  final Set<DnsResolverMode> _selectedResolvers = <DnsResolverMode>{
    ...DnsResolverMode.values,
  };

  /// 是否正在查询
  bool _loading = false;

  /// 最近一次多解析器对比结果
  DnsCompareSummary? _summary;

  /// 错误信息
  String _error = '';

  @override
  void dispose() {
    _domainController.dispose();
    super.dispose();
  }

  /// 按枚举顺序返回当前选中的解析器列表
  List<DnsResolverMode> _orderedSelectedResolvers() {
    return DnsResolverMode.values
        .where((DnsResolverMode mode) => _selectedResolvers.contains(mode))
        .toList();
  }

  /// 执行多解析器并发 DNS 查询与一致性对比
  Future<void> _runQuery() async {
    if (_loading) {
      return;
    }

    final String domain = _domainController.text.trim();
    if (domain.isEmpty) {
      setState(() {
        _error = context.l10n.toolsDomainRequired;
      });
      return;
    }

    final List<DnsResolverMode> resolvers = _orderedSelectedResolvers();
    if (resolvers.isEmpty) {
      setState(() {
        _error = context.l10n.toolsDnsSelectResolver;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = '';
    });

    try {
      final DnsCompareSummary summary =
          await DnsLookupService.compareDnsResolvers(
            domain: domain,
            recordType: _recordType,
            resolvers: resolvers,
          );
      if (mounted) {
        setState(() {
          _summary = summary;
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = DiagnosticErrorFormatter.format(error);
          _loading = false;
        });
      }
    }
  }

  /// 返回解析器在多选芯片中使用的简短标签
  String _shortResolverLabel(BuildContext context, DnsResolverMode mode) {
    switch (mode) {
      case DnsResolverMode.system:
        return context.l10n.toolsDnsChipSystem;
      case DnsResolverMode.cloudflareDoh:
        return 'Cloudflare';
      case DnsResolverMode.googleDoh:
        return 'Google';
      case DnsResolverMode.alidnsDoh:
        return context.l10n.toolsAliDns;
      case DnsResolverMode.dnspodDoh:
        return context.l10n.toolsDnspodDns;
    }
  }

  /// 构建顶部一致性与响应耗时汇总卡片
  Widget _buildCompareBanner(BuildContext context, DnsCompareSummary summary) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    final Color accentColor;
    final IconData statusIcon;
    final String statusText;
    if (summary.hasDivergence) {
      accentColor = AppTheme.statusWarning;
      statusIcon = Icons.warning_amber_rounded;
      statusText = context.l10n.toolsDnsCompareDivergent;
    } else if (summary.isConsistent) {
      accentColor = AppTheme.statusOnline;
      statusIcon = Icons.check_circle_outline_rounded;
      statusText = context.l10n.toolsDnsCompareConsistent;
    } else if (summary.comparableSuccessCount == 1) {
      accentColor = colorScheme.primary;
      statusIcon = Icons.info_outline_rounded;
      statusText = context.l10n.toolsDnsCompareSingleSource;
    } else {
      accentColor = AppTheme.statusError;
      statusIcon = Icons.error_outline_rounded;
      statusText = context.l10n.toolsAllFailed;
    }

    final DnsCompareEntry? fastest = summary.fastestEntry;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(statusIcon, size: 19, color: accentColor),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    statusText,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: accentColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    fastest != null && fastest.result != null
                        ? context.l10n.toolsDnsCompareMeta(
                            summary.comparableSuccessCount,
                            summary.entries.length,
                            fastest.resolverLabel,
                            fastest.result!.latencyMs,
                          )
                        : '${summary.domain} (${summary.recordType})',
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 11.5,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建单个解析器的查询结果卡片
  Widget _buildResolverCard(BuildContext context, DnsCompareEntry entry) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final DnsQueryResult? res = entry.result;

    final Color borderColor = entry.isDivergent
        ? AppTheme.statusWarning.withValues(alpha: 0.7)
        : Colors.transparent;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: entry.isDivergent
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: borderColor, width: 1.2),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    entry.resolverLabel,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (entry.isDivergent) ...<Widget>[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.statusWarning.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      context.l10n.toolsDnsDivergentBadge,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.statusWarning,
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 8),
                if (entry.unsupported)
                  Text(
                    context.l10n.toolsDnsUnsupportedType,
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 11.5,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  )
                else if (res != null)
                  Text(
                    '${res.latencyMs} ms',
                    style: textTheme.bodySmall?.copyWith(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w600,
                      color: AppTheme.statusOnline,
                    ),
                  )
                else
                  Text(
                    context.l10n.toolsFailed,
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppTheme.statusError,
                    ),
                  ),
              ],
            ),
            if (entry.unsupported) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                context.l10n.toolsDnsSystemOnlyHint,
                style: textTheme.bodySmall?.copyWith(
                  fontSize: 11.5,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ] else if (entry.errorMessage.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                entry.errorMessage,
                style: textTheme.bodySmall?.copyWith(
                  color: AppTheme.statusError,
                ),
              ),
            ] else if (res != null && res.records.isEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                context.l10n.toolsDnsNoRecords,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ] else if (res != null) ...<Widget>[
              const SizedBox(height: 4),
              for (final DnsAnswerRecord rec in res.records)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            SelectableText(
                              rec.data,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12.5,
                              ),
                            ),
                            Text(
                              '${rec.type}${rec.ttl != null ? '  TTL ${rec.ttl}s' : ''}',
                              style: textTheme.bodySmall?.copyWith(
                                fontSize: 11,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: context.l10n.toolsCopyRecordTooltip,
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints.tightFor(
                          width: 30,
                          height: 30,
                        ),
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        onPressed: () => copyToolText(
                          context,
                          rec.data,
                          context.l10n.toolsDnsResultLabel,
                        ),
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

  @override
  Widget build(BuildContext context) {
    final DnsCompareSummary? summary = _summary;
    final bool allSelected =
        _selectedResolvers.length == DnsResolverMode.values.length;

    return Scaffold(
      appBar: AppBar(title: const Text('DNS')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  TextField(
                    controller: _domainController,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    textInputAction: TextInputAction.search,
                    inputFormatters: NetworkInputValidators.hostFormatters(),
                    onSubmitted: (_) => _runQuery(),
                    decoration: InputDecoration(
                      labelText: context.l10n.toolsDnsDomainLabel,
                      hintText: 'example.com',
                      isDense: true,
                      suffixIcon: IconButton(
                        tooltip: context.l10n.toolsPickTargetButton,
                        icon: const Icon(
                          Icons.bookmark_border_rounded,
                          size: 20,
                        ),
                        onPressed: () {
                          showSavedNetworkTargetPicker(
                            context,
                            ref,
                            allowedKinds: NetworkTargetFilterPresets.domainOnly,
                            onSelected: (String host, int _) {
                              _domainController.text = host;
                            },
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <String>['A', 'AAAA', 'CNAME', 'TXT', 'MX'].map((
                      String type,
                    ) {
                      return ChoiceChip(
                        label: Text(type),
                        selected: _recordType == type,
                        visualDensity: const VisualDensity(
                          horizontal: -2,
                          vertical: -3,
                        ),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        onSelected: (_) {
                          setState(() {
                            _recordType = type;
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: DnsResolverMode.values.map((
                      DnsResolverMode mode,
                    ) {
                      final bool selected = _selectedResolvers.contains(mode);
                      return FilterChip(
                        label: Text(
                          _shortResolverLabel(context, mode),
                          style: const TextStyle(fontSize: 12),
                        ),
                        selected: selected,
                        visualDensity: const VisualDensity(
                          horizontal: -2,
                          vertical: -3,
                        ),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        onSelected: (bool checked) {
                          setState(() {
                            if (checked) {
                              _selectedResolvers.add(mode);
                            } else if (_selectedResolvers.length > 1) {
                              _selectedResolvers.remove(mode);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      TextButton(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: _loading
                            ? null
                            : () {
                                setState(() {
                                  if (allSelected) {
                                    _selectedResolvers
                                      ..clear()
                                      ..add(DnsResolverMode.cloudflareDoh);
                                  } else {
                                    _selectedResolvers.addAll(
                                      DnsResolverMode.values,
                                    );
                                  }
                                });
                              },
                        child: Text(
                          allSelected
                              ? context.l10n.toolsDnsSingleOnlyAction
                              : context.l10n.toolsDnsSelectAllAction,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: _loading ? null : _runQuery,
                        icon: _loading
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.search_rounded, size: 18),
                        label: Text(
                          _selectedResolvers.length > 1
                              ? context.l10n.toolsDnsCompareButton
                              : context.l10n.toolsQueryButton,
                        ),
                      ),
                    ],
                  ),
                  if (_error.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 10),
                    Text(
                      _error,
                      style: const TextStyle(color: AppTheme.statusError),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (summary != null) ...<Widget>[
            const SizedBox(height: 10),
            _buildCompareBanner(context, summary),
            const SizedBox(height: 8),
            for (final DnsCompareEntry entry in summary.entries)
              _buildResolverCard(context, entry),
          ],
        ],
      ),
    );
  }
}
