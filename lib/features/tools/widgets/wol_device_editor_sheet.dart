import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_l10n.dart';
import '../../../core/utils/network_input_validators.dart';
import '../../../core/widgets/app_notice_banner.dart';
import '../../../data/models/ssh_host.dart';
import '../../../data/models/wol_device.dart';
import '../services/wol_service.dart';

/// 局域网唤醒设备编辑表单提交结果
class WolDeviceFormResult {
  /// 构造设备表单提交结果
  const WolDeviceFormResult({
    required this.name,
    required this.macAddress,
    required this.mode,
    required this.broadcastAddress,
    required this.port,
    required this.packetCount,
    required this.sshHostId,
    required this.relayMethod,
    required this.relayInterface,
    required this.customCommand,
    required this.probeHost,
    required this.probePort,
    this.probeSshHostId,
    required this.note,
    this.updatedSecureOnPassword,
    this.clearSecureOnPassword = false,
  });

  /// 设备名称
  final String name;

  /// 规范化大写冒号格式 MAC 地址
  final String macAddress;

  /// 唤醒执行模式
  final WolMode mode;

  /// 目标广播地址或域名
  final String broadcastAddress;

  /// 目标 UDP 端口
  final int port;

  /// 连续发包次数
  final int packetCount;

  /// SSH 中继主机 ID（局域网直发模式下为 `null`）
  final String? sshHostId;

  /// SSH 中继下发方式
  final WolRelayMethod relayMethod;

  /// SSH 中继指定网卡名
  final String relayInterface;

  /// SSH 中继自定义命令模板
  final String customCommand;

  /// 可选唤醒后探测主机
  final String probeHost;

  /// 可选唤醒后探测端口
  final int? probePort;

  /// 可选独立在线探测中继 SSH 主机 ID；为空时跟随唤醒模式
  final String? probeSshHostId;

  /// 可选备注
  final String note;

  /// 新录入的 SecureON 密码；编辑模式未修改时为 `null`
  final String? updatedSecureOnPassword;

  /// 编辑模式下是否主动清除已保存的 SecureON 密码
  final bool clearSecureOnPassword;
}

/// 局域网唤醒设备新增与编辑底部弹窗
class WolDeviceEditorSheet extends StatefulWidget {
  /// 构造局域网唤醒设备编辑或只读详情弹窗
  const WolDeviceEditorSheet({
    super.key,
    required this.sshHosts,
    required this.broadcastCandidates,
    this.initialDevice,
    this.initialReadOnly = false,
    this.hasSavedSecureOn = false,
    this.prefillMac = '',
    this.prefillBroadcast = '',
    this.prefillPort,
  });

  /// 当前已保存的全部 SSH 主机列表（供选择中继或带入探测主机）
  final List<SshHost> sshHosts;

  /// 从本机活跃网卡推导出的候选广播地址列表
  final List<WolBroadcastCandidate> broadcastCandidates;

  /// 编辑或查看时的原始设备配置；新增时为 `null`
  final WolDevice? initialDevice;

  /// 是否以只读详情模式打开（仅在 [initialDevice] 非空时生效，可在面板内切换至编辑模式）
  final bool initialReadOnly;

  /// Keystore 中是否已为该设备保存 SecureON 密码
  final bool hasSavedSecureOn;

  /// 新增模式可选预填 MAC 地址
  final String prefillMac;

  /// 新增模式可选预填广播地址
  final String prefillBroadcast;

  /// 新增模式可选预填 UDP 端口
  final int? prefillPort;

  /// 弹出设备编辑或只读详情底部弹窗并返回用户输入结果
  static Future<WolDeviceFormResult?> show(
    BuildContext context, {
    required List<SshHost> sshHosts,
    required List<WolBroadcastCandidate> broadcastCandidates,
    WolDevice? initialDevice,
    bool initialReadOnly = false,
    bool hasSavedSecureOn = false,
    String prefillMac = '',
    String prefillBroadcast = '',
    int? prefillPort,
  }) {
    return showModalBottomSheet<WolDeviceFormResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (BuildContext _) {
        return WolDeviceEditorSheet(
          sshHosts: sshHosts,
          broadcastCandidates: broadcastCandidates,
          initialDevice: initialDevice,
          initialReadOnly: initialReadOnly,
          hasSavedSecureOn: hasSavedSecureOn,
          prefillMac: prefillMac,
          prefillBroadcast: prefillBroadcast,
          prefillPort: prefillPort,
        );
      },
    );
  }

  @override
  State<WolDeviceEditorSheet> createState() => _WolDeviceEditorSheetState();
}

/// 局域网唤醒设备编辑表单状态类
class _WolDeviceEditorSheetState extends State<WolDeviceEditorSheet> {
  /// 表单校验键
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  /// 设备名称控制器
  late final TextEditingController _nameController;

  /// MAC 地址控制器
  late final TextEditingController _macController;

  /// 目标广播地址或域名控制器
  late final TextEditingController _broadcastController;

  /// 目标 UDP 端口控制器
  late final TextEditingController _portController;

  /// 中继出站网卡控制器
  late final TextEditingController _relayInterfaceController;

  /// 中继自定义命令控制器
  late final TextEditingController _customCommandController;

  /// 可选唤醒后探测主机控制器
  late final TextEditingController _probeHostController;

  /// 可选唤醒后探测端口控制器
  late final TextEditingController _probePortController;

  /// 可选 SecureON 密码控制器
  final TextEditingController _secureOnController = TextEditingController();

  /// 备注控制器
  late final TextEditingController _noteController;

  /// 当前选中的唤醒模式
  late WolMode _mode;

  /// 当前选中的 SSH 中继下发方式
  late WolRelayMethod _relayMethod;

  /// 当前选中的中继 SSH 主机 ID
  String? _selectedSshHostId;

  /// 当前选中的独立探测中继 SSH 主机 ID（为空表示跟随唤醒模式）
  String? _selectedProbeSshHostId;

  /// 当前连续发包次数
  late int _packetCount;

  /// 是否隐藏 SecureON 密码明文
  bool _obscureSecureOn = true;

  /// 是否清除已保存的 SecureON 密码
  bool _clearSavedSecureOn = false;

  /// 当前是否处于只读详情模式
  late bool _isReadOnly;

  /// 最近一次复制成功的字段键（用于原地展示对勾反馈）
  String? _copiedFieldKey;

  /// 复制反馈图标自动复原计时器
  Timer? _copyFeedbackTimer;

  @override
  void initState() {
    super.initState();
    final WolDevice? existing = widget.initialDevice;
    _isReadOnly = widget.initialReadOnly && existing != null;
    final String defaultBroadcast = widget.prefillBroadcast.trim().isNotEmpty
        ? widget.prefillBroadcast.trim()
        : (widget.broadcastCandidates.isNotEmpty
              ? widget.broadcastCandidates.first.broadcastAddress
              : WolDevice.defaultBroadcastAddress);

    _nameController = TextEditingController(text: existing?.name ?? '');
    _macController = TextEditingController(
      text: existing?.macAddress ?? widget.prefillMac.trim(),
    );
    _broadcastController = TextEditingController(
      text: existing?.broadcastAddress ?? defaultBroadcast,
    );
    _portController = TextEditingController(
      text: '${existing?.port ?? widget.prefillPort ?? WolDevice.defaultPort}',
    );
    _relayInterfaceController = TextEditingController(
      text: existing?.relayInterface ?? '',
    );
    _customCommandController = TextEditingController(
      text: existing?.customCommand ?? '',
    );
    _probeHostController = TextEditingController(
      text: existing?.probeHost ?? '',
    );
    _probePortController = TextEditingController(
      text: existing?.probePort != null ? '${existing!.probePort}' : '',
    );
    _noteController = TextEditingController(text: existing?.note ?? '');

    _mode = existing?.mode ?? WolMode.localUdp;
    _relayMethod = existing?.relayMethod ?? WolRelayMethod.autoTool;
    _packetCount = existing?.packetCount ?? WolDevice.defaultPacketCount;

    final String? initialHostId = existing?.sshHostId;
    if (initialHostId != null &&
        widget.sshHosts.any((SshHost h) => h.id == initialHostId)) {
      _selectedSshHostId = initialHostId;
    } else if (widget.sshHosts.isNotEmpty) {
      _selectedSshHostId = widget.sshHosts.first.id;
    }

    final String? initialProbeHostId = existing?.probeSshHostId;
    if (initialProbeHostId != null &&
        widget.sshHosts.any((SshHost h) => h.id == initialProbeHostId)) {
      _selectedProbeSshHostId = initialProbeHostId;
    } else {
      _selectedProbeSshHostId = null;
    }
  }

  @override
  void dispose() {
    _copyFeedbackTimer?.cancel();
    _nameController.dispose();
    _macController.dispose();
    _broadcastController.dispose();
    _portController.dispose();
    _relayInterfaceController.dispose();
    _customCommandController.dispose();
    _probeHostController.dispose();
    _probePortController.dispose();
    _secureOnController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  /// 从已保存 SSH 主机快捷带入名称与唤醒后探测目标
  Future<void> _pickFromSshHost() async {
    if (widget.sshHosts.isEmpty) {
      return;
    }

    final SshHost? picked = await showModalBottomSheet<SshHost>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  sheetContext.l10n.toolsWolPrefillFromSshTitle,
                  style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: widget.sshHosts.length,
                  itemBuilder: (BuildContext _, int index) {
                    final SshHost host = widget.sshHosts[index];
                    return ListTile(
                      leading: const Icon(Icons.terminal_rounded, size: 20),
                      title: Text(host.displayTitle),
                      subtitle: Text(
                        host.connectionSummary,
                        style: const TextStyle(fontFamily: 'monospace'),
                      ),
                      onTap: () => Navigator.of(sheetContext).pop(host),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );

    if (picked == null || !mounted) {
      return;
    }

    setState(() {
      if (_nameController.text.trim().isEmpty) {
        _nameController.text = picked.name;
      }
      _probeHostController.text = picked.host;
      if (_probePortController.text.trim().isEmpty) {
        _probePortController.text = '${picked.port}';
      }
    });
  }

  /// 复制只读字段文本到剪贴板并在原位展示短暂对勾反馈
  Future<void> _copyFieldValue(String fieldKey, String rawText) async {
    final String value = rawText.trim();
    if (value.isEmpty) {
      return;
    }

    await Clipboard.setData(ClipboardData(text: value));
    await HapticFeedback.selectionClick();
    if (!mounted) {
      return;
    }

    _copyFeedbackTimer?.cancel();
    setState(() {
      _copiedFieldKey = fieldKey;
    });

    _copyFeedbackTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted && _copiedFieldKey == fieldKey) {
        setState(() {
          _copiedFieldKey = null;
        });
      }
    });
  }

  /// 构建只读模式下挂载于非空输入框右侧的紧凑复制按钮
  Widget? _buildReadOnlyCopySuffix(
    BuildContext context,
    String fieldKey,
    TextEditingController controller,
  ) {
    if (!_isReadOnly || controller.text.trim().isEmpty) {
      return null;
    }

    final bool isCopied = _copiedFieldKey == fieldKey;
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: context.l10n.commonCopy,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        minimumSize: const Size(34, 34),
      ),
      icon: Icon(
        isCopied ? Icons.check_rounded : Icons.content_copy_rounded,
        size: 18,
        color: isCopied ? colorScheme.primary : colorScheme.onSurfaceVariant,
      ),
      onPressed: () => _copyFieldValue(fieldKey, controller.text),
    );
  }

  /// 校验全部表单项并提交返回 [WolDeviceFormResult]
  void _submit() {
    final FormState? formState = _formKey.currentState;
    if (formState == null || !formState.validate()) {
      return;
    }

    // 校验并规范化 MAC 地址
    final String? normalizedMac = WolDevice.normalizeMacAddress(
      _macController.text,
    );
    if (normalizedMac == null) {
      return;
    }

    // 校验 SSH 中继模式下是否选中有效中继主机
    if (_mode == WolMode.sshRelay &&
        (_selectedSshHostId == null || _selectedSshHostId!.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.toolsWolRelayHostRequired)),
      );
      return;
    }

    // 解析端口、可选探测目标与可选 SecureON 密码
    final int port =
        int.tryParse(_portController.text.trim()) ?? WolDevice.defaultPort;
    final String probeHost = _probeHostController.text.trim();
    final int? probePort = probeHost.isNotEmpty
        ? int.tryParse(_probePortController.text.trim())
        : null;
    final String rawSecureOn = _secureOnController.text.trim();

    Navigator.of(context).pop(
      WolDeviceFormResult(
        name: _nameController.text.trim(),
        macAddress: normalizedMac,
        mode: _mode,
        broadcastAddress: _broadcastController.text.trim().isEmpty
            ? WolDevice.defaultBroadcastAddress
            : _broadcastController.text.trim(),
        port: port.clamp(1, 65535),
        packetCount: _packetCount,
        sshHostId: _mode == WolMode.sshRelay ? _selectedSshHostId : null,
        relayMethod: _relayMethod,
        relayInterface: _relayInterfaceController.text.trim(),
        customCommand: _customCommandController.text.trim(),
        probeHost: probeHost,
        probePort: probePort,
        probeSshHostId: probeHost.isNotEmpty ? _selectedProbeSshHostId : null,
        note: _noteController.text.trim(),
        updatedSecureOnPassword: rawSecureOn.isNotEmpty ? rawSecureOn : null,
        clearSecureOnPassword: _clearSavedSecureOn,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isEditing = widget.initialDevice != null;
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final double bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset + 16),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // 弹窗标题与右上角操作入口（只读模式显示编辑按钮，编辑模式显示从 SSH 主机带入）
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      _isReadOnly
                          ? context.l10n.toolsWolDeviceDetailTitle
                          : (isEditing
                                ? context.l10n.toolsWolEditDeviceTitle
                                : context.l10n.toolsWolAddDeviceTitle),
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (_isReadOnly)
                    TextButton.icon(
                      onPressed: () {
                        _copyFeedbackTimer?.cancel();
                        setState(() {
                          _isReadOnly = false;
                          _copiedFieldKey = null;
                        });
                      },
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: Text(context.l10n.commonEdit),
                    )
                  else if (widget.sshHosts.isNotEmpty)
                    TextButton.icon(
                      onPressed: _pickFromSshHost,
                      icon: const Icon(Icons.terminal_rounded, size: 16),
                      label: Text(context.l10n.toolsWolPrefillFromSsh),
                    ),
                ],
              ),
              const SizedBox(height: 12),

              // 唤醒执行模式切换（局域网 / SSH 中继）
              IgnorePointer(
                ignoring: _isReadOnly,
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<WolMode>(
                    segments: <ButtonSegment<WolMode>>[
                      ButtonSegment<WolMode>(
                        value: WolMode.localUdp,
                        icon: const Icon(Icons.lan_outlined, size: 16),
                        label: Text(context.l10n.toolsWolModeLocal),
                      ),
                      ButtonSegment<WolMode>(
                        value: WolMode.sshRelay,
                        icon: const Icon(Icons.terminal_rounded, size: 16),
                        label: Text(context.l10n.toolsWolModeSshRelay),
                      ),
                    ],
                    selected: <WolMode>{_mode},
                    onSelectionChanged: (Set<WolMode> selection) {
                      if (selection.isNotEmpty) {
                        setState(() {
                          _mode = selection.first;
                        });
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 设备名称与 MAC 地址
              TextFormField(
                controller: _nameController,
                readOnly: _isReadOnly,
                textInputAction: TextInputAction.next,
                inputFormatters: NetworkInputValidators.nameFormatters(),
                decoration: InputDecoration(
                  labelText: context.l10n.toolsWolDeviceNameLabel,
                  hintText: _isReadOnly
                      ? null
                      : context.l10n.toolsWolDeviceNameHint,
                  suffixIcon: _buildReadOnlyCopySuffix(
                    context,
                    'name',
                    _nameController,
                  ),
                  suffixIconConstraints: _isReadOnly
                      ? const BoxConstraints(minWidth: 36, minHeight: 36)
                      : null,
                ),
                validator: (String? value) {
                  if (value == null || value.trim().isEmpty) {
                    return context.l10n.toolsWolDeviceNameRequired;
                  }

                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _macController,
                readOnly: _isReadOnly,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                inputFormatters: NetworkInputValidators.macFormatters(),
                style: const TextStyle(fontFamily: 'monospace'),
                decoration: InputDecoration(
                  labelText: context.l10n.toolsWolMacLabel,
                  hintText: _isReadOnly ? null : 'AA:BB:CC:DD:EE:FF',
                  helperText: _isReadOnly
                      ? null
                      : context.l10n.toolsWolMacHelper,
                  suffixIcon: _buildReadOnlyCopySuffix(
                    context,
                    'mac',
                    _macController,
                  ),
                  suffixIconConstraints: _isReadOnly
                      ? const BoxConstraints(minWidth: 36, minHeight: 36)
                      : null,
                ),
                validator: (String? value) {
                  if (WolDevice.normalizeMacAddress(value ?? '') == null) {
                    return context.l10n.toolsWolInvalidMac;
                  }

                  return null;
                },
              ),
              const SizedBox(height: 12),

              // 按模式渲染对应参数配置区
              if (_mode == WolMode.localUdp) ...<Widget>[
                if (!_isReadOnly &&
                    widget.broadcastCandidates.isNotEmpty) ...<Widget>[
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      for (final WolBroadcastCandidate item
                          in widget.broadcastCandidates)
                        ChoiceChip(
                          label: Text(
                            item.broadcastAddress,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                            ),
                          ),
                          selected:
                              _broadcastController.text.trim() ==
                              item.broadcastAddress,
                          visualDensity: const VisualDensity(
                            horizontal: -2,
                            vertical: -3,
                          ),
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          onSelected: (_) {
                            setState(() {
                              _broadcastController.text = item.broadcastAddress;
                            });
                          },
                        ),
                      ChoiceChip(
                        label: const Text(
                          WolDevice.defaultBroadcastAddress,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                          ),
                        ),
                        selected:
                            _broadcastController.text.trim() ==
                            WolDevice.defaultBroadcastAddress,
                        visualDensity: const VisualDensity(
                          horizontal: -2,
                          vertical: -3,
                        ),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        onSelected: (_) {
                          setState(() {
                            _broadcastController.text =
                                WolDevice.defaultBroadcastAddress;
                          });
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      flex: 3,
                      child: TextFormField(
                        controller: _broadcastController,
                        readOnly: _isReadOnly,
                        keyboardType: TextInputType.url,
                        textInputAction: TextInputAction.next,
                        autocorrect: false,
                        inputFormatters:
                            NetworkInputValidators.hostFormatters(),
                        style: const TextStyle(fontFamily: 'monospace'),
                        decoration: InputDecoration(
                          labelText: context.l10n.toolsWolBroadcastLabel,
                          hintText: _isReadOnly
                              ? null
                              : WolDevice.defaultBroadcastAddress,
                          suffixIcon: _buildReadOnlyCopySuffix(
                            context,
                            'broadcast',
                            _broadcastController,
                          ),
                          suffixIconConstraints: _isReadOnly
                              ? const BoxConstraints(
                                  minWidth: 36,
                                  minHeight: 36,
                                )
                              : null,
                        ),
                        validator: (String? value) {
                          final String trimmed = (value ?? '').trim();
                          if (trimmed.isEmpty) {
                            return null;
                          }

                          if (!NetworkInputValidators.isValidHostOrIp(
                            trimmed,
                          )) {
                            return context.l10n.commonInvalidHostOrIp;
                          }

                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _portController,
                        readOnly: _isReadOnly,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        inputFormatters:
                            NetworkInputValidators.portFormatters(),
                        style: const TextStyle(fontFamily: 'monospace'),
                        decoration: InputDecoration(
                          labelText: context.l10n.toolsWolPortLabel,
                          hintText: _isReadOnly ? null : '9',
                        ),
                        validator: (String? value) {
                          if (!NetworkInputValidators.isValidPort(
                            value ?? '',
                          )) {
                            return context.l10n.toolsWolInvalidPort;
                          }

                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                IgnorePointer(
                  ignoring: _isReadOnly,
                  child: Row(
                    children: <Widget>[
                      Text(
                        context.l10n.toolsWolPacketCountLabel(_packetCount),
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const Spacer(),
                      for (final int count in <int>[1, 3, 5])
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: ChoiceChip(
                            label: Text('$count'),
                            selected: _packetCount == count,
                            visualDensity: const VisualDensity(
                              horizontal: -3,
                              vertical: -3,
                            ),
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            onSelected: (_) {
                              setState(() {
                                _packetCount = count;
                              });
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                if (!_isReadOnly || widget.hasSavedSecureOn) ...<Widget>[
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _secureOnController,
                    readOnly: _isReadOnly,
                    obscureText: _obscureSecureOn,
                    autocorrect: false,
                    inputFormatters:
                        NetworkInputValidators.secureOnFormatters(),
                    style: const TextStyle(fontFamily: 'monospace'),
                    decoration: InputDecoration(
                      labelText: context.l10n.toolsWolSecureOnLabel,
                      hintText: widget.hasSavedSecureOn && !_clearSavedSecureOn
                          ? context.l10n.toolsWolSecureOnSavedHint
                          : context.l10n.toolsWolSecureOnHint,
                      suffixIcon: _isReadOnly
                          ? null
                          : IconButton(
                              icon: Icon(
                                _obscureSecureOn
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () {
                                setState(() {
                                  _obscureSecureOn = !_obscureSecureOn;
                                });
                              },
                            ),
                    ),
                    validator: (String? value) {
                      final String trimmed = (value ?? '').trim();
                      if (trimmed.isEmpty) {
                        return null;
                      }

                      if (WolDevice.parseSecureOnPassword(trimmed) == null) {
                        return context.l10n.toolsWolInvalidSecureOn;
                      }

                      return null;
                    },
                  ),
                ],
                if (!_isReadOnly && widget.hasSavedSecureOn) ...<Widget>[
                  const SizedBox(height: 4),
                  CheckboxListTile(
                    value: _clearSavedSecureOn,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(
                      context.l10n.toolsWolSecureOnClearCheckbox,
                      style: textTheme.bodySmall,
                    ),
                    onChanged: (bool? value) {
                      setState(() {
                        _clearSavedSecureOn = value ?? false;
                      });
                    },
                  ),
                ],
              ] else ...<Widget>[
                // SSH 中继主机选择器
                if (widget.sshHosts.isEmpty)
                  AppNoticeBanner(
                    tone: AppNoticeTone.warning,
                    icon: Icons.info_outline_rounded,
                    message: context.l10n.toolsWolNoSshHostsHint,
                  )
                else
                  IgnorePointer(
                    ignoring: _isReadOnly,
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedSshHostId,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: context.l10n.toolsWolRelayHostLabel,
                      ),
                      items: widget.sshHosts.map((SshHost host) {
                        return DropdownMenuItem<String>(
                          value: host.id,
                          child: Text(
                            '${host.displayTitle} (${host.connectionSummary})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (String? value) {
                        setState(() {
                          _selectedSshHostId = value;
                        });
                      },
                      validator: (String? value) {
                        if (value == null || value.isEmpty) {
                          return context.l10n.toolsWolRelayHostRequired;
                        }

                        return null;
                      },
                    ),
                  ),
                const SizedBox(height: 12),

                // 中继远端发包方式切换
                IgnorePointer(
                  ignoring: _isReadOnly,
                  child: SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<WolRelayMethod>(
                      segments: <ButtonSegment<WolRelayMethod>>[
                        ButtonSegment<WolRelayMethod>(
                          value: WolRelayMethod.autoTool,
                          label: Text(context.l10n.toolsWolRelayAutoTool),
                        ),
                        ButtonSegment<WolRelayMethod>(
                          value: WolRelayMethod.customCommand,
                          label: Text(context.l10n.toolsWolRelayCustomCmd),
                        ),
                      ],
                      selected: <WolRelayMethod>{_relayMethod},
                      onSelectionChanged: (Set<WolRelayMethod> selection) {
                        if (selection.isNotEmpty) {
                          setState(() {
                            _relayMethod = selection.first;
                          });
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                if (_relayMethod == WolRelayMethod.autoTool) ...<Widget>[
                  TextFormField(
                    controller: _relayInterfaceController,
                    readOnly: _isReadOnly,
                    autocorrect: false,
                    inputFormatters:
                        NetworkInputValidators.networkInterfaceFormatters(),
                    style: const TextStyle(fontFamily: 'monospace'),
                    decoration: InputDecoration(
                      labelText: context.l10n.toolsWolRelayInterfaceLabel,
                      hintText: _isReadOnly ? null : 'br-lan / eth0',
                      helperText: _isReadOnly
                          ? null
                          : context.l10n.toolsWolRelayAutoHelper,
                    ),
                    validator: (String? value) {
                      final String trimmed = (value ?? '').trim();
                      if (trimmed.isEmpty) {
                        return null;
                      }

                      if (!NetworkInputValidators.isValidNetworkInterface(
                        trimmed,
                      )) {
                        return context.l10n.toolsWolInvalidInterface;
                      }

                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        flex: 3,
                        child: TextFormField(
                          controller: _broadcastController,
                          readOnly: _isReadOnly,
                          keyboardType: TextInputType.url,
                          autocorrect: false,
                          inputFormatters:
                              NetworkInputValidators.hostFormatters(),
                          style: const TextStyle(fontFamily: 'monospace'),
                          decoration: InputDecoration(
                            labelText: context.l10n.toolsWolBroadcastLabel,
                            hintText: _isReadOnly
                                ? null
                                : WolDevice.defaultBroadcastAddress,
                            suffixIcon: _buildReadOnlyCopySuffix(
                              context,
                              'broadcast',
                              _broadcastController,
                            ),
                            suffixIconConstraints: _isReadOnly
                                ? const BoxConstraints(
                                    minWidth: 36,
                                    minHeight: 36,
                                  )
                                : null,
                          ),
                          validator: (String? value) {
                            final String trimmed = (value ?? '').trim();
                            if (trimmed.isEmpty) {
                              return null;
                            }

                            if (!NetworkInputValidators.isValidHostOrIp(
                              trimmed,
                            )) {
                              return context.l10n.commonInvalidHostOrIp;
                            }

                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: _portController,
                          readOnly: _isReadOnly,
                          keyboardType: TextInputType.number,
                          inputFormatters:
                              NetworkInputValidators.portFormatters(),
                          style: const TextStyle(fontFamily: 'monospace'),
                          decoration: InputDecoration(
                            labelText: context.l10n.toolsWolPortLabel,
                            hintText: _isReadOnly ? null : '9',
                          ),
                          validator: (String? value) {
                            if (!NetworkInputValidators.isValidPort(
                              value ?? '',
                            )) {
                              return context.l10n.toolsWolInvalidPort;
                            }

                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                ] else ...<Widget>[
                  TextFormField(
                    controller: _customCommandController,
                    readOnly: _isReadOnly,
                    autocorrect: false,
                    minLines: 2,
                    maxLines: 4,
                    style: const TextStyle(fontFamily: 'monospace'),
                    decoration: InputDecoration(
                      labelText: context.l10n.toolsWolCustomCommandLabel,
                      hintText: _isReadOnly
                          ? null
                          : context.l10n.toolsWolCustomCommandHint,
                      helperText: _isReadOnly
                          ? null
                          : context.l10n.toolsWolCustomCommandHelper,
                      suffixIcon: _buildReadOnlyCopySuffix(
                        context,
                        'customCommand',
                        _customCommandController,
                      ),
                      suffixIconConstraints: _isReadOnly
                          ? const BoxConstraints(minWidth: 36, minHeight: 36)
                          : null,
                    ),
                    validator: (String? value) {
                      if (_mode == WolMode.sshRelay &&
                          _relayMethod == WolRelayMethod.customCommand &&
                          (value == null || value.trim().isEmpty)) {
                        return context.l10n.toolsWolCustomCommandRequired;
                      }

                      return null;
                    },
                  ),
                ],
              ],

              const SizedBox(height: 14),
              Text(
                context.l10n.toolsWolProbeSectionTitle,
                style: textTheme.labelLarge?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      controller: _probeHostController,
                      readOnly: _isReadOnly,
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      inputFormatters: NetworkInputValidators.hostFormatters(),
                      style: const TextStyle(fontFamily: 'monospace'),
                      decoration: InputDecoration(
                        labelText: context.l10n.toolsWolProbeHostLabel,
                        hintText: _isReadOnly ? null : '192.168.1.100',
                        suffixIcon: _buildReadOnlyCopySuffix(
                          context,
                          'probeHost',
                          _probeHostController,
                        ),
                        suffixIconConstraints: _isReadOnly
                            ? const BoxConstraints(minWidth: 36, minHeight: 36)
                            : null,
                      ),
                      validator: (String? value) {
                        final String host = (value ?? '').trim();
                        final String rawPort = _probePortController.text.trim();
                        if (host.isEmpty) {
                          if (rawPort.isNotEmpty) {
                            return context.l10n.toolsWolProbeHostRequired;
                          }

                          return null;
                        }

                        if (!NetworkInputValidators.isValidHostOrIp(host)) {
                          return context.l10n.commonInvalidHostOrIp;
                        }

                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _probePortController,
                      readOnly: _isReadOnly,
                      keyboardType: TextInputType.number,
                      inputFormatters: NetworkInputValidators.portFormatters(),
                      style: const TextStyle(fontFamily: 'monospace'),
                      decoration: InputDecoration(
                        labelText: context.l10n.toolsWolProbePortLabel,
                        hintText: _isReadOnly ? null : '22 / 3389',
                      ),
                      validator: (String? value) {
                        final String host = _probeHostController.text.trim();
                        final String rawPort = (value ?? '').trim();
                        if (host.isEmpty && rawPort.isEmpty) {
                          return null;
                        }

                        if (!NetworkInputValidators.isValidPort(rawPort)) {
                          return context.l10n.toolsWolInvalidPort;
                        }

                        return null;
                      },
                    ),
                  ),
                ],
              ),
              if (!_isReadOnly) ...<Widget>[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <int>[22, 80, 443, 3389, 8006].map((int port) {
                    return ActionChip(
                      visualDensity: const VisualDensity(
                        horizontal: -3,
                        vertical: -3,
                      ),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      label: Text(
                        ':$port',
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                        ),
                      ),
                      onPressed: () {
                        _probePortController.text = '$port';
                      },
                    );
                  }).toList(),
                ),
              ],
              if (widget.sshHosts.isNotEmpty &&
                  (!_isReadOnly ||
                      _selectedProbeSshHostId != null ||
                      _probeHostController.text.trim().isNotEmpty)) ...<Widget>[
                const SizedBox(height: 10),
                IgnorePointer(
                  ignoring: _isReadOnly,
                  child: DropdownButtonFormField<String?>(
                    initialValue: _selectedProbeSshHostId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: context.l10n.toolsWolProbeRelayHostLabel,
                      helperText: _isReadOnly
                          ? null
                          : context.l10n.toolsWolProbeRelayHostHelper,
                    ),
                    items: <DropdownMenuItem<String?>>[
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text(
                          context.l10n.toolsWolProbeRelayHostFollowWake,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ...widget.sshHosts.map((SshHost host) {
                        return DropdownMenuItem<String?>(
                          value: host.id,
                          child: Text(
                            '${host.displayTitle} (${host.connectionSummary})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }),
                    ],
                    onChanged: (String? value) {
                      setState(() {
                        _selectedProbeSshHostId = value;
                      });
                    },
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteController,
                readOnly: _isReadOnly,
                maxLines: _isReadOnly ? null : 1,
                inputFormatters: NetworkInputValidators.noteFormatters(),
                decoration: InputDecoration(
                  labelText: context.l10n.toolsWolNoteLabel,
                  hintText: _isReadOnly ? null : context.l10n.toolsWolNoteHint,
                ),
              ),
              const SizedBox(height: 16),

              // 底部操作按钮（只读模式显示关闭，编辑模式显示取消与保存）
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: _isReadOnly
                    ? <Widget>[
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text(
                            MaterialLocalizations.of(
                              context,
                            ).closeButtonTooltip,
                          ),
                        ),
                      ]
                    : <Widget>[
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text(context.l10n.commonCancel),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: _submit,
                          child: Text(context.l10n.commonSave),
                        ),
                      ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
