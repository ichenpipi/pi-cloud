import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/reorderable_helpers.dart';
import '../../core/utils/format_utils.dart';
import '../../core/utils/id_generator.dart';
import '../../core/utils/network_input_validators.dart';
import '../../data/models/ssh_host.dart';
import '../../data/models/ssh_tunnel_rule.dart';
import 'widgets/host_key_verify_dialog.dart';

/// SSH 本地端口转发（隧道）管理页面
///
/// 支持规则增删改、一键启停本地回环端口转发（按需自动复用或建立 SSH 会话），
/// 并在隧道开启后一键在内置工作台打开本地映射地址。
class SshTunnelsPage extends ConsumerStatefulWidget {
  /// 构造端口转发管理页面
  const SshTunnelsPage({super.key, this.filterHostId});

  /// 可选主机过滤 ID（为空时展示全部主机的规则）
  final String? filterHostId;

  /// 打开端口转发管理页面
  static Future<void> open(BuildContext context, {String? filterHostId}) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => SshTunnelsPage(filterHostId: filterHostId),
      ),
    );
  }

  @override
  ConsumerState<SshTunnelsPage> createState() => _SshTunnelsPageState();
}

/// 端口转发页面状态类
class _SshTunnelsPageState extends ConsumerState<SshTunnelsPage> {
  /// 正在建连并开启隧道的规则 ID 集合
  final Set<String> _startingRuleIds = <String>{};

  /// 弹窗新增或编辑隧道规则
  Future<void> _openRuleEditor({
    required List<SshHost> hosts,
    SshTunnelRule? initial,
  }) async {
    if (hosts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.tunnelNeedHostFirst)),
      );
      return;
    }

    final SshTunnelRule? edited = await _TunnelRuleEditorSheet.show(
      context,
      hosts: hosts,
      initial: initial,
      defaultHostId: widget.filterHostId ?? hosts.first.id,
    );
    if (edited == null) {
      return;
    }

    if (initial == null) {
      await ref.read(sshTunnelsProvider.notifier).addRule(edited);
    } else {
      await ref.read(sshTunnelsProvider.notifier).updateRule(edited);
    }
  }

  /// 启停指定隧道；启动时若对应主机尚未建立 SSH 连接则自动后台建立
  Future<void> _toggleTunnel({
    required SshTunnelRule rule,
    required SshHost? host,
    required bool currentlyRunning,
  }) async {
    if (currentlyRunning) {
      await ref.read(sshTunnelsProvider.notifier).stopTunnel(rule.id);
      return;
    }

    if (host == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.tunnelHostMissing)),
      );
      return;
    }

    if (_startingRuleIds.contains(rule.id)) {
      return;
    }

    setState(() {
      _startingRuleIds.add(rule.id);
    });

    try {
      final TerminalSession session = await ref
          .read(terminalWorkspaceProvider.notifier)
          .connectHost(
            host,
            onHostKeyMismatch: buildHostKeyMismatchConfirmCallback(context),
            switchToTerminalView: false,
          );
      if (!session.isConnected) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                context.l10n.tunnelSshNotReady(session.statusMessage),
              ),
            ),
          );
        }
        return;
      }

      await ref
          .read(sshTunnelsProvider.notifier)
          .startTunnel(rule: rule, session: session);
    } finally {
      if (mounted) {
        setState(() {
          _startingRuleIds.remove(rule.id);
        });
      }
    }
  }

  /// 删除隧道规则
  Future<void> _deleteRule(SshTunnelRule rule) async {
    final bool confirmed = await showDestructiveConfirmDialog(
      context: context,
      title: context.l10n.tunnelDeleteTitle,
      content: context.l10n.tunnelDeleteContent(rule.name, rule.mappingSummary),
      confirmLabel: context.l10n.commonDelete,
    );
    if (!confirmed) {
      return;
    }

    await ref.read(sshTunnelsProvider.notifier).deleteRule(rule.id);
  }

  /// 在内置多标签工作台打开本地转发地址
  void _openInWorkbench(SshTunnelRule rule) {
    ref
        .read(workbenchProvider.notifier)
        .openTab(
          title: context.l10n.tunnelTabTitle(rule.name),
          url: rule.localUrl,
        );
    Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final SshTunnelsState tunnelsState = ref.watch(sshTunnelsProvider);
    final List<SshHost> hosts =
        ref.watch(sshHostsProvider).value ?? const <SshHost>[];
    final Map<String, SshHost> hostById = <String, SshHost>{
      for (final SshHost item in hosts) item.id: item,
    };

    final List<SshTunnelRule> visibleRules = widget.filterHostId == null
        ? tunnelsState.rules
        : tunnelsState.rules
              .where((SshTunnelRule r) => r.hostId == widget.filterHostId)
              .toList();

    final SshHost? filteredHost = widget.filterHostId == null
        ? null
        : hostById[widget.filterHostId];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          filteredHost != null
              ? context.l10n.tunnelPageHostTitle(filteredHost.displayTitle)
              : context.l10n.tunnelPageTitle,
        ),
        actions: <Widget>[
          if (tunnelsState.activeTunnelCount > 0)
            IconButton(
              tooltip: context.l10n.tunnelStopAllTooltip,
              icon: const Icon(Icons.stop_circle_outlined),
              onPressed: () {
                ref.read(sshTunnelsProvider.notifier).stopAllTunnels();
              },
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openRuleEditor(hosts: hosts),
        icon: const Icon(Icons.add_rounded),
        label: Text(context.l10n.tunnelNewRuleButton),
      ),
      body: visibleRules.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.lan_outlined,
                      size: 56,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      context.l10n.tunnelEmptyTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.l10n.tunnelEmptyDesc,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ReorderableListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 96),
              buildDefaultDragHandles: false,
              proxyDecorator: buildAppReorderProxyDecorator,
              onReorderStart: (_) => triggerReorderHaptic(),
              onReorderItem: (int oldIndex, int newIndex) {
                ref
                    .read(sshTunnelsProvider.notifier)
                    .reorderRules(
                      oldIndex: oldIndex,
                      newIndex: newIndex,
                      filterHostId: widget.filterHostId,
                    );
              },
              itemCount: visibleRules.length,
              itemBuilder: (BuildContext context, int index) {
                final SshTunnelRule rule = visibleRules[index];
                final SshHost? host = hostById[rule.hostId];
                final SshTunnelRuntime rt = tunnelsState.runtimeFor(rule.id);
                final bool isStarting = _startingRuleIds.contains(rule.id);

                return ReorderableDelayedDragStartListener(
                  key: ValueKey<String>('tunnel_${rule.id}'),
                  index: index,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Container(
                                  width: 9,
                                  height: 9,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: rt.isRunning
                                        ? AppTheme.statusOnline
                                        : (rt.errorMessage.isNotEmpty
                                              ? AppTheme.statusError
                                              : AppTheme.statusNeutral),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    rule.name,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                ),
                                if (isStarting)
                                  const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                else
                                  Switch(
                                    value: rt.isRunning,
                                    onChanged: (_) => _toggleTunnel(
                                      rule: rule,
                                      host: host,
                                      currentlyRunning: rt.isRunning,
                                    ),
                                  ),
                              ],
                            ),
                            Text(
                              host?.displayTitle ??
                                  context.l10n.tunnelUnknownHost,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                  ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              rule.mappingSummary,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    fontFamily: 'monospace',
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                  ),
                            ),
                            if (rt.isRunning) ...<Widget>[
                              const SizedBox(height: 6),
                              Text(
                                context.l10n.tunnelRunningStats(
                                  rt.activeConnections,
                                  FormatUtils.formatBytes(
                                    rt.bytesTransferred,
                                  ),
                                ),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.statusOnline,
                                ),
                              ),
                            ] else if (rt.errorMessage.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 6),
                              Text(
                                rt.errorMessage,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.statusError,
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: <Widget>[
                                if (rt.isRunning) ...<Widget>[
                                  FilledButton.tonalIcon(
                                    onPressed: () => _openInWorkbench(rule),
                                    icon: const Icon(
                                      Icons.open_in_browser_rounded,
                                      size: 18,
                                    ),
                                    label: Text(
                                      context.l10n.tunnelOpenInWorkbench,
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () async {
                                      await Clipboard.setData(
                                        ClipboardData(text: rule.localUrl),
                                      );
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              context.l10n.tunnelCopiedUrl(
                                                rule.localUrl,
                                              ),
                                            ),
                                          ),
                                        );
                                      }
                                    },
                                    icon: const Icon(
                                      Icons.copy_rounded,
                                      size: 16,
                                    ),
                                    label: Text(context.l10n.tunnelCopyUrl),
                                  ),
                                ],
                                TextButton.icon(
                                  onPressed: () => _openRuleEditor(
                                    hosts: hosts,
                                    initial: rule,
                                  ),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 16,
                                  ),
                                  label: Text(context.l10n.commonEdit),
                                ),
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppTheme.statusError,
                                  ),
                                  onPressed: () => _deleteRule(rule),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 16,
                                  ),
                                  label: Text(context.l10n.commonDelete),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

/// 端口转发规则新增/编辑底部表单
class _TunnelRuleEditorSheet extends StatefulWidget {
  /// 构造规则编辑表单
  const _TunnelRuleEditorSheet({
    required this.hosts,
    required this.defaultHostId,
    this.initial,
  });

  /// 可选 SSH 主机列表
  final List<SshHost> hosts;

  /// 默认选中的主机 ID
  final String defaultHostId;

  /// 编辑时的原规则
  final SshTunnelRule? initial;

  /// 弹出规则编辑表单
  static Future<SshTunnelRule?> show(
    BuildContext context, {
    required List<SshHost> hosts,
    required String defaultHostId,
    SshTunnelRule? initial,
  }) {
    return showModalBottomSheet<SshTunnelRule>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (BuildContext _) => _TunnelRuleEditorSheet(
        hosts: hosts,
        defaultHostId: defaultHostId,
        initial: initial,
      ),
    );
  }

  @override
  State<_TunnelRuleEditorSheet> createState() => _TunnelRuleEditorSheetState();
}

/// 端口转发规则编辑表单状态类
class _TunnelRuleEditorSheetState extends State<_TunnelRuleEditorSheet> {
  /// 表单校验键
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  /// 规则名称输入
  late final TextEditingController _nameController;

  /// 本地端口输入
  late final TextEditingController _localPortController;

  /// 远端主机输入
  late final TextEditingController _remoteHostController;

  /// 远端端口输入
  late final TextEditingController _remotePortController;

  /// 所属主机 ID
  late String _selectedHostId;

  /// 本地打开协议
  late String _scheme;

  @override
  void initState() {
    super.initState();
    final SshTunnelRule? init = widget.initial;
    _nameController = TextEditingController(text: init?.name ?? '');
    _localPortController = TextEditingController(
      text: init != null ? '${init.localPort}' : '18080',
    );
    _remoteHostController = TextEditingController(
      text: init?.remoteHost ?? '127.0.0.1',
    );
    _remotePortController = TextEditingController(
      text: init != null ? '${init.remotePort}' : '8080',
    );
    _selectedHostId = init?.hostId ?? widget.defaultHostId;
    if (!widget.hosts.any((SshHost h) => h.id == _selectedHostId)) {
      _selectedHostId = widget.hosts.first.id;
    }
    _scheme = init?.scheme ?? 'http';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _localPortController.dispose();
    _remoteHostController.dispose();
    _remotePortController.dispose();
    super.dispose();
  }

  /// 校验并提交规则
  void _submit() {
    final FormState? form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }

    final int localPort = int.parse(_localPortController.text.trim());
    final int remotePort = int.parse(_remotePortController.text.trim());
    final SshTunnelRule result = SshTunnelRule(
      id: widget.initial?.id ?? IdGenerator.uuidV4(),
      hostId: _selectedHostId,
      name: _nameController.text.trim(),
      localPort: localPort,
      remoteHost: _remoteHostController.text.trim(),
      remotePort: remotePort,
      scheme: _scheme,
    );
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final double bottomPadding = bottomInset > 0
        ? 20
        : 20 + MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, bottomPadding),
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                widget.initial == null
                    ? context.l10n.tunnelNewSheetTitle
                    : context.l10n.tunnelEditSheetTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _selectedHostId,
                decoration: InputDecoration(
                  labelText: context.l10n.tunnelHostField,
                ),
                items: widget.hosts.map((SshHost h) {
                  return DropdownMenuItem<String>(
                    value: h.id,
                    child: Text('${h.displayTitle} (${h.host})'),
                  );
                }).toList(),
                onChanged: (String? val) {
                  if (val != null) {
                    setState(() {
                      _selectedHostId = val;
                    });
                  }
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameController,
                inputFormatters: NetworkInputValidators.nameFormatters(),
                decoration: InputDecoration(
                  labelText: context.l10n.tunnelNameLabel,
                  hintText: context.l10n.tunnelNameHint,
                ),
                validator: (String? v) {
                  if (v == null || v.trim().isEmpty) {
                    return context.l10n.tunnelNameRequired;
                  }

                  return null;
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextFormField(
                      controller: _localPortController,
                      keyboardType: TextInputType.number,
                      inputFormatters: NetworkInputValidators.portFormatters(),
                      decoration: InputDecoration(
                        labelText: context.l10n.tunnelLocalPortLabel,
                        hintText: '18080',
                      ),
                      validator: (String? v) {
                        if (!NetworkInputValidators.isValidPort(
                          v ?? '',
                          min: 1024,
                          max: 65535,
                        )) {
                          return context.l10n.tunnelLocalPortRangeError;
                        }

                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _scheme,
                      decoration: InputDecoration(
                        labelText: context.l10n.tunnelSchemeLabel,
                      ),
                      items: const <DropdownMenuItem<String>>[
                        DropdownMenuItem<String>(
                          value: 'http',
                          child: Text('HTTP'),
                        ),
                        DropdownMenuItem<String>(
                          value: 'https',
                          child: Text('HTTPS'),
                        ),
                      ],
                      onChanged: (String? val) {
                        if (val != null) {
                          setState(() {
                            _scheme = val;
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _remoteHostController,
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      inputFormatters: NetworkInputValidators.hostFormatters(),
                      decoration: InputDecoration(
                        labelText: context.l10n.tunnelRemoteHostLabel,
                        hintText: '127.0.0.1',
                      ),
                      validator: (String? v) {
                        final String trimmed = (v ?? '').trim();
                        if (trimmed.isEmpty) {
                          return context.l10n.tunnelRemoteHostRequired;
                        }

                        if (!NetworkInputValidators.isValidHostOrIp(trimmed)) {
                          return context.l10n.commonInvalidHostOrIp;
                        }

                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _remotePortController,
                      keyboardType: TextInputType.number,
                      inputFormatters: NetworkInputValidators.portFormatters(),
                      decoration: InputDecoration(
                        labelText: context.l10n.tunnelRemotePortLabel,
                        hintText: '8080',
                      ),
                      validator: (String? v) {
                        if (!NetworkInputValidators.isValidPort(v ?? '')) {
                          return '1-65535';
                        }

                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _submit,
                  child: Text(context.l10n.tunnelSaveRuleButton),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
