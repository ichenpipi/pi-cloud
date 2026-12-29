import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/utils/diagnostic_error_formatter.dart';
import '../../../core/utils/format_utils.dart';
import '../../../core/utils/network_input_validators.dart';
import '../../../core/widgets/saved_target_picker_sheet.dart';
import '../../../data/models/network_target_filter.dart';
import '../services/tls_inspect_service.dart';
import '../widgets/tool_common_widgets.dart';

/// 独立子页：HTTPS 域名 TLS 证书检查
class TlsToolPage extends ConsumerStatefulWidget {
  /// 构造 TLS 证书检查子页
  const TlsToolPage({super.key});

  @override
  ConsumerState<TlsToolPage> createState() => _TlsToolPageState();
}

/// TLS 证书检查子页状态类
class _TlsToolPageState extends ConsumerState<TlsToolPage> {
  /// 域名输入框
  final TextEditingController _hostController = TextEditingController();

  /// 端口输入框
  final TextEditingController _portController = TextEditingController(
    text: '443',
  );

  /// 是否正在拉取证书
  bool _loading = false;

  /// 证书详情
  TlsCertificateDetails? _details;

  /// 错误提示
  String _error = '';

  @override
  void dispose() {
    _hostController.dispose();
    _portController.dispose();
    super.dispose();
  }

  /// 执行目标域名 TLS 证书检测
  Future<void> _runInspect() async {
    if (_loading) {
      return;
    }

    final String host = _hostController.text.trim();
    if (!NetworkInputValidators.isValidHostOrIp(host) ||
        !NetworkInputValidators.isValidPort(_portController.text)) {
      setState(() {
        _error = context.l10n.toolsInvalidDomainPort;
      });
      return;
    }

    final int port = int.parse(_portController.text.trim());

    setState(() {
      _loading = true;
      _error = '';
    });

    try {
      final TlsCertificateDetails details =
          await TlsInspectService.inspectTlsCertificate(
            host: host,
            port: port,
          );
      if (mounted) {
        setState(() {
          _details = details;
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

  @override
  Widget build(BuildContext context) {
    final TlsCertificateDetails? details = _details;

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.toolsTabTls)),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _hostController,
                          keyboardType: TextInputType.url,
                          autocorrect: false,
                          inputFormatters:
                              NetworkInputValidators.hostFormatters(),
                          decoration: InputDecoration(
                            labelText: context.l10n.toolsTlsDomainLabel,
                            hintText: 'example.com',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 1,
                        child: TextField(
                          controller: _portController,
                          keyboardType: TextInputType.number,
                          inputFormatters:
                              NetworkInputValidators.portFormatters(),
                          decoration: InputDecoration(
                            labelText: context.l10n.commonPort,
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      OutlinedButton.icon(
                        onPressed: () {
                          showSavedNetworkTargetPicker(
                            context,
                            ref,
                            allowedKinds: NetworkTargetFilterPresets.domainOnly,
                            onSelected: (String host, int port) {
                              _hostController.text = host;
                              _portController.text = port == 22
                                  ? '443'
                                  : '$port';
                            },
                          );
                        },
                        icon: const Icon(
                          Icons.bookmark_border_rounded,
                          size: 18,
                        ),
                        label: Text(context.l10n.toolsPickTargetButton),
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: _loading ? null : _runInspect,
                        icon: _loading
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons.verified_user_outlined,
                                size: 18,
                              ),
                        label: Text(context.l10n.toolsCheckCertButton),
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
          if (details != null) ...<Widget>[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(
                          details.daysRemaining < 0 || !details.trustedBySystem
                              ? Icons.gpp_bad_rounded
                              : details.daysRemaining <= 14
                              ? Icons.gpp_maybe_rounded
                              : Icons.verified_user_rounded,
                          color:
                              details.daysRemaining < 0 ||
                                  !details.trustedBySystem
                              ? AppTheme.statusError
                              : details.daysRemaining <= 14
                              ? AppTheme.statusWarning
                              : AppTheme.statusOnline,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${details.host}:${details.port}',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                        Text(
                          details.daysRemaining < 0
                              ? context.l10n.toolsCertExpired
                              : context.l10n.toolsCertDaysRemaining(
                                  details.daysRemaining,
                                ),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: details.daysRemaining < 0
                                ? AppTheme.statusError
                                : details.daysRemaining <= 14
                                ? AppTheme.statusWarning
                                : AppTheme.statusOnline,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 20),
                    ToolKeyValueLine(
                      label: context.l10n.toolsTrustChainLabel,
                      value: details.trustedBySystem
                          ? context.l10n.toolsTrustedBySystem
                          : context.l10n.toolsUntrustedOrSelfSigned,
                    ),
                    ToolKeyValueLine(
                      label: context.l10n.toolsHandshakeLatencyLabel,
                      value: '${details.handshakeMs} ms (${details.protocol})',
                    ),
                    ToolKeyValueLine(
                      label: context.l10n.toolsValidFromLabel,
                      value: FormatUtils.formatLocalDateTime(
                        details.startValidity,
                      ),
                    ),
                    ToolKeyValueLine(
                      label: context.l10n.toolsValidUntilLabel,
                      value: FormatUtils.formatLocalDateTime(
                        details.endValidity,
                      ),
                    ),
                    ToolKeyValueLine(
                      label: context.l10n.toolsSubjectLabel,
                      value: details.subject,
                    ),
                    ToolKeyValueLine(
                      label: context.l10n.toolsIssuerLabel,
                      value: details.issuer,
                    ),
                    ToolKeyValueLine(
                      label: context.l10n.toolsSha1Label,
                      value: details.sha1Hex,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
