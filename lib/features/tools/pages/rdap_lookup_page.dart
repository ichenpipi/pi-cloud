import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/utils/format_utils.dart';
import '../../../core/widgets/saved_target_picker_sheet.dart';
import '../../../data/models/network_target_filter.dart';
import '../../../data/network/rdap_models.dart';
import '../../../data/network/rdap_whois_service.dart';
import '../widgets/tool_common_widgets.dart';

/// WHOIS / RDAP 域名、IP 与 ASN 归属查询页面
///
/// 通过标准 HTTPS RDAP 接口查询域名有效期、注册商、权威 NS 与 DNSSEC，或查询 IP 网段与
/// ASN 归属和 Abuse 联系信息，同时提供原始 RDAP JSON 展开复制能力。
class RdapLookupPage extends ConsumerStatefulWidget {
  /// 构造 WHOIS / RDAP 查询页面
  const RdapLookupPage({super.key});

  /// 推入 WHOIS / RDAP 查询页面
  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => const RdapLookupPage(),
      ),
    );
  }

  @override
  ConsumerState<RdapLookupPage> createState() => _RdapLookupPageState();
}

/// WHOIS / RDAP 查询页面状态类
class _RdapLookupPageState extends ConsumerState<RdapLookupPage> {
  /// 目标域名、IP 或 ASN 输入控制器
  final TextEditingController _targetController = TextEditingController();

  /// 是否正在请求 RDAP 接口
  bool _loading = false;

  /// 最近一次查询结果
  RdapLookupResult? _result;

  /// 查询错误信息
  String _error = '';

  /// 是否展开原始 RDAP JSON 区块
  bool _rawJsonExpanded = false;

  @override
  void dispose() {
    _targetController.dispose();
    super.dispose();
  }

  /// 发起 RDAP 查询
  Future<void> _runLookup() async {
    if (_loading) {
      return;
    }

    final String rawInput = _targetController.text.trim();
    if (rawInput.isEmpty) {
      setState(() {
        _error = context.l10n.toolsRdapInvalidTarget;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = '';
      _rawJsonExpanded = false;
    });

    try {
      final RdapLookupResult result = await RdapWhoisService.lookupRdap(
        rawInput: rawInput,
      );
      if (mounted) {
        setState(() {
          _result = result;
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = RdapTargetHelper.formatLookupError(error);
          _loading = false;
        });
      }
    }
  }

  /// 返回 RDAP 目标类型的本地化徽章文本
  String _typeLabel(BuildContext context, RdapQueryType type) {
    switch (type) {
      case RdapQueryType.domain:
        return context.l10n.toolsRdapTypeDomain;
      case RdapQueryType.ip:
        return 'IP';
      case RdapQueryType.asn:
        return 'ASN';
    }
  }

  /// 构建键值信息展示行（支持可选快捷复制按钮）
  Widget _buildDetailRow({
    required BuildContext context,
    required String label,
    required String value,
    bool copyable = false,
  }) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 84,
            child: Text(
              label,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: textTheme.bodySmall?.copyWith(fontFamily: 'monospace'),
            ),
          ),
          if (copyable)
            IconButton(
              tooltip: context.l10n.commonCopy,
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(width: 28, height: 24),
              padding: EdgeInsets.zero,
              iconSize: 15,
              icon: const Icon(Icons.copy_rounded),
              onPressed: () => copyToolText(context, value, label),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final RdapLookupResult? result = _result;
    final int? daysLeft = result?.daysUntilExpiry;

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.toolsTabRdap)),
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
                    controller: _targetController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _runLookup(),
                    decoration: InputDecoration(
                      labelText: context.l10n.toolsRdapInputLabel,
                      hintText: 'example.com / 1.1.1.1 / AS13335',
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
                            allowedKinds:
                                NetworkTargetFilterPresets.ipAndDomain,
                            onSelected: (String host, int _) {
                              _targetController.text = host;
                            },
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          context.l10n.toolsRdapInputHint,
                          style: textTheme.bodySmall?.copyWith(
                            fontSize: 11.5,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton.icon(
                        onPressed: _loading ? null : _runLookup,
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
                        label: Text(context.l10n.toolsQueryButton),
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

          if (result != null) ...<Widget>[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: <Widget>[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colorScheme.primaryContainer,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      _typeLabel(context, result.queryType),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: colorScheme.onPrimaryContainer,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    result.displayName,
                                    style: textTheme.titleMedium?.copyWith(
                                      fontFamily: 'monospace',
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${result.sourceServer} (${result.latencyMs} ms)',
                                style: textTheme.bodySmall?.copyWith(
                                  fontFamily: 'monospace',
                                  fontSize: 11.5,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (daysLeft != null) ...<Widget>[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  (daysLeft < 0
                                          ? AppTheme.statusError
                                          : daysLeft <= 30
                                          ? AppTheme.statusWarning
                                          : AppTheme.statusOnline)
                                      .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              daysLeft < 0
                                  ? context.l10n.toolsCertExpired
                                  : context.l10n.toolsCertDaysRemaining(
                                      daysLeft,
                                    ),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: daysLeft < 0
                                    ? AppTheme.statusError
                                    : daysLeft <= 30
                                    ? AppTheme.statusWarning
                                    : AppTheme.statusOnline,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (result.fallbackToApex) ...<Widget>[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.secondaryContainer.withValues(
                            alpha: 0.65,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          context.l10n.toolsRdapFallbackApexNote(
                            result.resolvedTarget,
                          ),
                          style: textTheme.bodySmall?.copyWith(
                            fontSize: 11.5,
                            color: colorScheme.onSecondaryContainer,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    if (result.registrar.isNotEmpty)
                      _buildDetailRow(
                        context: context,
                        label: context.l10n.toolsRdapRegistrarLabel,
                        value: result.registrar,
                      ),
                    if (result.organization.isNotEmpty)
                      _buildDetailRow(
                        context: context,
                        label: context.l10n.toolsRdapOrgLabel,
                        value: result.organization,
                      ),
                    if (result.country.isNotEmpty)
                      _buildDetailRow(
                        context: context,
                        label: context.l10n.toolsRdapCountryLabel,
                        value: result.country,
                      ),
                    if (result.handle.isNotEmpty)
                      _buildDetailRow(
                        context: context,
                        label: 'Handle',
                        value: result.handle,
                        copyable: true,
                      ),
                    if (result.cidrList.isNotEmpty)
                      _buildDetailRow(
                        context: context,
                        label: 'CIDR',
                        value: result.cidrList.join(', '),
                        copyable: true,
                      ),
                    if (result.ipRange.isNotEmpty)
                      _buildDetailRow(
                        context: context,
                        label: context.l10n.toolsRdapIpRangeLabel,
                        value: result.ipRange,
                        copyable: true,
                      ),
                    if (result.registeredAt != null)
                      _buildDetailRow(
                        context: context,
                        label: context.l10n.toolsRdapRegisteredLabel,
                        value: FormatUtils.formatLocalDateTime(
                          result.registeredAt!,
                        ),
                      ),
                    if (result.updatedAt != null)
                      _buildDetailRow(
                        context: context,
                        label: context.l10n.toolsRdapUpdatedLabel,
                        value: FormatUtils.formatLocalDateTime(
                          result.updatedAt!,
                        ),
                      ),
                    if (result.expiresAt != null)
                      _buildDetailRow(
                        context: context,
                        label: context.l10n.toolsRdapExpiresLabel,
                        value: FormatUtils.formatLocalDateTime(
                          result.expiresAt!,
                        ),
                      ),
                    if (result.dnssecSigned != null)
                      _buildDetailRow(
                        context: context,
                        label: 'DNSSEC',
                        value: result.dnssecSigned!
                            ? context.l10n.toolsRdapDnssecSigned
                            : context.l10n.toolsRdapDnssecUnsigned,
                      ),
                    if (result.abuseEmail.isNotEmpty)
                      _buildDetailRow(
                        context: context,
                        label: 'Abuse',
                        value: result.abuseEmail,
                        copyable: true,
                      ),
                    if (result.nameservers.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        context.l10n.toolsRdapNameserversLabel,
                        style: textTheme.labelMedium?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: result.nameservers.map((String ns) {
                          return ActionChip(
                            visualDensity: const VisualDensity(
                              horizontal: -3,
                              vertical: -3,
                            ),
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            label: Text(
                              ns,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11.5,
                              ),
                            ),
                            onPressed: () => copyToolText(context, ns, 'NS'),
                          );
                        }).toList(),
                      ),
                    ],
                    if (result.statuses.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 10),
                      Text(
                        context.l10n.toolsRdapStatusLabel,
                        style: textTheme.labelMedium?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: result.statuses.map((String status) {
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              status,
                              style: textTheme.bodySmall?.copyWith(
                                fontFamily: 'monospace',
                                fontSize: 11,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 10),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.data_object_rounded, size: 19),
                    title: Text(
                      result.isWhoisFallback
                          ? context.l10n.toolsWhoisRawTextTitle
                          : context.l10n.toolsRdapRawJsonTitle,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        IconButton(
                          tooltip: context.l10n.commonCopy,
                          icon: const Icon(Icons.copy_rounded, size: 18),
                          onPressed: () => copyToolText(
                            context,
                            result.rawPrettyJson,
                            result.isWhoisFallback
                                ? context.l10n.toolsWhoisRawTextTitle
                                : context.l10n.toolsRdapRawJsonTitle,
                          ),
                        ),
                        Icon(
                          _rawJsonExpanded
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                        ),
                      ],
                    ),
                    onTap: () {
                      setState(() {
                        _rawJsonExpanded = !_rawJsonExpanded;
                      });
                    },
                  ),
                  if (_rawJsonExpanded) ...<Widget>[
                    const Divider(height: 1),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      color: colorScheme.surfaceContainerLowest,
                      child: SelectableText(
                        result.rawPrettyJson,
                        style: textTheme.bodySmall?.copyWith(
                          fontFamily: 'monospace',
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
