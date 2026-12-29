import 'dart:async';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/theme/app_status_colors.dart';
import '../../../core/utils/diagnostic_error_formatter.dart';
import '../../../core/utils/network_input_validators.dart';
import '../../../core/widgets/app_notice_banner.dart';
import '../../../core/widgets/app_popup_menu.dart';
import '../../../core/widgets/reorderable_helpers.dart';
import '../../../data/models/ssh_host.dart';
import '../../../data/models/wol_device.dart';
import '../../terminal/widgets/host_key_verify_dialog.dart';
import '../services/lan_scanner_service.dart';
import '../services/wol_service.dart';
import '../widgets/tool_common_widgets.dart';
import '../widgets/wol_device_editor_sheet.dart';

/// 单个唤醒设备卡片的实时运行态阶段枚举
enum _WolCardPhase {
  /// 空闲待命
  idle,

  /// 正在发送魔术包或执行 SSH 中继命令
  sending,

  /// 已发送魔术包，未配置后续探测或探测前提示
  sent,

  /// 正在轮询探测目标端口上线状态
  probing,

  /// 探测确认目标端口已上线
  online,

  /// 单次探测确认目标端口当前未响应
  offline,

  /// 轮询超时仍未检测到目标端口连通
  probeTimeout,

  /// 发送或探测失败
  error,
}

/// 单个唤醒设备卡片的运行态快照
class _WolCardRuntime {
  /// 构造设备卡片运行态快照
  const _WolCardRuntime({
    this.phase = _WolCardPhase.idle,
    this.message = '',
    this.outputSnippet = '',
    this.probeAttempts = 0,
    this.probeElapsedSeconds = 0,
    this.latencyMs,
    this.probeToken,
    this.isStandaloneProbe = false,
  });

  /// 当前运行阶段
  final _WolCardPhase phase;

  /// 状态补充说明文案
  final String message;

  /// 远端命令精简输出（仅 SSH 中继产生）
  final String outputSnippet;

  /// 当前累计探测次数
  final int probeAttempts;

  /// 探测累计耗时（秒）
  final int probeElapsedSeconds;

  /// 探测成功时的延迟（毫秒）
  final int? latencyMs;

  /// 当前活跃探测的取消令牌
  final WolProbeCancellationToken? probeToken;

  /// 是否为单独触发的在线状态探测（不发魔术包）
  final bool isStandaloneProbe;

  /// 当前是否正处于发包或探测中
  bool get isBusy =>
      phase == _WolCardPhase.sending || phase == _WolCardPhase.probing;
}

/// 设备卡片弹出菜单操作枚举
enum _WolCardMenuAction {
  /// 单独探测设备在线状态
  probe,

  /// 编辑设备配置
  edit,

  /// 复制 MAC 地址
  copyMac,

  /// 删除设备
  delete,
}

/// 局域网唤醒（Wake-on-LAN）独立工具页
///
/// 支持临时快速发包与持久化设备清单管理，同时兼容本机局域网 UDP 魔术包直发、
/// 通过已保存 SSH 主机远程中继唤醒以及唤醒后 TCP 端口轮询在线探测。
class WolToolPage extends ConsumerStatefulWidget {
  /// 构造局域网唤醒工具页
  const WolToolPage({super.key});

  /// 推入局域网唤醒工具页
  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (BuildContext _) => const WolToolPage()),
    );
  }

  @override
  ConsumerState<WolToolPage> createState() => _WolToolPageState();
}

/// 局域网唤醒工具页状态类
class _WolToolPageState extends ConsumerState<WolToolPage> {
  /// 快速发包 MAC 输入控制器
  final TextEditingController _quickMacController = TextEditingController();

  /// 快速发包广播地址输入控制器
  final TextEditingController _quickBroadcastController = TextEditingController(
    text: WolDevice.defaultBroadcastAddress,
  );

  /// 快速发包 UDP 端口输入控制器
  final TextEditingController _quickPortController = TextEditingController(
    text: '${WolDevice.defaultPort}',
  );

  /// 是否展开顶部快速发包卡片
  bool _quickSendExpanded = false;

  /// 是否正在执行顶部快速发包
  bool _quickSending = false;

  /// 顶部快速发包结果提示（空串表示无提示）
  String _quickSendMessage = '';

  /// 顶部快速发包结果是否为错误
  bool _quickSendIsError = false;

  /// 是否正在检测本机活跃网卡
  bool _loadingNetwork = true;

  /// 检测到的活跃 Wi-Fi / 有线子网广播地址候选列表
  List<WolBroadcastCandidate> _broadcastCandidates =
      const <WolBroadcastCandidate>[];

  /// 当前设备是否检测到活跃 VPN 接口
  bool _hasActiveVpn = false;

  /// 用户本次进入页面后是否已手动收起顶部网络环境提示条
  bool _networkBannerDismissed = false;

  /// 各已保存设备的实时运行态映射（`deviceId -> runtime`）
  final Map<String, _WolCardRuntime> _runtimes = <String, _WolCardRuntime>{};

  /// 已展开查看远端命令输出的设备标识集合
  final Set<String> _expandedOutputs = <String>{};

  @override
  void initState() {
    super.initState();
    _loadLocalNetwork();
  }

  @override
  void dispose() {
    for (final _WolCardRuntime rt in _runtimes.values) {
      rt.probeToken?.cancel();
    }
    _quickMacController.dispose();
    _quickBroadcastController.dispose();
    _quickPortController.dispose();
    super.dispose();
  }

  /// 读取本机活跃网卡并自动推导候选子网广播地址与 VPN 状态
  Future<void> _loadLocalNetwork() async {
    setState(() {
      _loadingNetwork = true;
      _networkBannerDismissed = false;
    });

    try {
      final List<LocalNetworkInterfaceInfo> interfaces =
          await LanScannerService.listLocalNetworkInterfaces();
      if (!mounted) {
        return;
      }

      final List<WolBroadcastCandidate> candidates =
          WolService.deriveBroadcastCandidates(interfaces);
      final bool hasVpn = interfaces.any(
        (LocalNetworkInterfaceInfo iface) =>
            iface.type == LocalInterfaceType.vpn,
      );

      setState(() {
        _broadcastCandidates = candidates;
        _hasActiveVpn = hasVpn;
        _loadingNetwork = false;
        if (_quickBroadcastController.text.trim() ==
                WolDevice.defaultBroadcastAddress &&
            candidates.isNotEmpty) {
          _quickBroadcastController.text = candidates.first.broadcastAddress;
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadingNetwork = false;
        });
      }
    }
  }

  /// 执行顶部快速发包表单的本地 UDP 魔术包发送
  Future<void> _runQuickSend() async {
    if (_quickSending) {
      return;
    }

    final String? normalizedMac = WolDevice.normalizeMacAddress(
      _quickMacController.text,
    );
    if (normalizedMac == null) {
      setState(() {
        _quickSendMessage = context.l10n.toolsWolInvalidMac;
        _quickSendIsError = true;
      });
      return;
    }

    final String targetAddress = _quickBroadcastController.text.trim();
    if (targetAddress.isNotEmpty &&
        !NetworkInputValidators.isValidHostOrIp(targetAddress)) {
      setState(() {
        _quickSendMessage = context.l10n.commonInvalidHostOrIp;
        _quickSendIsError = true;
      });
      return;
    }

    if (!NetworkInputValidators.isValidPort(_quickPortController.text)) {
      setState(() {
        _quickSendMessage = context.l10n.toolsWolInvalidPort;
        _quickSendIsError = true;
      });
      return;
    }

    final int port = int.parse(_quickPortController.text.trim());

    _quickMacController.text = normalizedMac;
    setState(() {
      _quickSending = true;
      _quickSendMessage = '';
      _quickSendIsError = false;
    });

    try {
      final WolSendResult result = await WolService.sendLocalMagicPacket(
        macAddress: normalizedMac,
        targetAddress: _quickBroadcastController.text.trim(),
        port: port,
        candidates: _broadcastCandidates,
      );
      if (!mounted) {
        return;
      }

      setState(() {
        _quickSending = false;
        _quickSendIsError = false;
        _quickSendMessage = context.l10n.toolsWolSentLocalSummary(
          result.packetCount,
          result.packetLength,
          result.targetDisplay,
        );
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _quickSending = false;
        _quickSendIsError = true;
        _quickSendMessage = DiagnosticErrorFormatter.format(error);
      });
    }
  }

  /// 打开新增、编辑或只读详情设备弹窗并在提交修改时持久化
  Future<void> _openDeviceEditor({
    WolDevice? existing,
    bool initialReadOnly = false,
    String prefillMac = '',
    String prefillBroadcast = '',
    int? prefillPort,
  }) async {
    final List<SshHost> sshHosts =
        ref.read(sshHostsProvider).value ?? const <SshHost>[];
    bool hasSavedSecureOn = false;
    if (existing != null) {
      final String? saved = await ref
          .read(wolRepositoryProvider)
          .readSecureOnPassword(existing.id);
      hasSavedSecureOn = saved != null && saved.isNotEmpty;
    }

    if (!mounted) {
      return;
    }

    final WolDeviceFormResult? result = await WolDeviceEditorSheet.show(
      context,
      sshHosts: sshHosts,
      broadcastCandidates: _broadcastCandidates,
      initialDevice: existing,
      initialReadOnly: initialReadOnly,
      hasSavedSecureOn: hasSavedSecureOn,
      prefillMac: prefillMac,
      prefillBroadcast: prefillBroadcast,
      prefillPort: prefillPort,
    );
    if (result == null || !mounted) {
      return;
    }

    final WolDevicesNotifier notifier = ref.read(wolDevicesProvider.notifier);
    if (existing == null) {
      await notifier.addDevice(
        name: result.name,
        macAddress: result.macAddress,
        mode: result.mode,
        broadcastAddress: result.broadcastAddress,
        port: result.port,
        packetCount: result.packetCount,
        sshHostId: result.sshHostId,
        relayMethod: result.relayMethod,
        relayInterface: result.relayInterface,
        customCommand: result.customCommand,
        probeHost: result.probeHost,
        probePort: result.probePort,
        probeSshHostId: result.probeSshHostId,
        note: result.note,
        secureOnPassword: result.updatedSecureOnPassword,
      );
    } else {
      await notifier.updateDevice(
        updated: existing.copyWith(
          name: result.name,
          macAddress: result.macAddress,
          mode: result.mode,
          broadcastAddress: result.broadcastAddress,
          port: result.port,
          packetCount: result.packetCount,
          sshHostId: result.sshHostId,
          clearSshHostId: result.sshHostId == null,
          relayMethod: result.relayMethod,
          relayInterface: result.relayInterface,
          customCommand: result.customCommand,
          probeHost: result.probeHost,
          probePort: result.probePort,
          clearProbePort: result.probePort == null,
          probeSshHostId: result.probeSshHostId,
          clearProbeSshHostId: result.probeSshHostId == null,
          note: result.note,
        ),
        updatedSecureOnPassword: result.updatedSecureOnPassword,
        clearSecureOnPassword: result.clearSecureOnPassword,
      );
    }
  }

  /// 二次确认并删除指定唤醒设备
  Future<void> _confirmDeleteDevice(WolDevice device) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(dialogContext.l10n.toolsWolDeleteTitle),
          content: Text(dialogContext.l10n.toolsWolDeleteConfirm(device.name)),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(dialogContext.l10n.commonCancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.statusError,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(dialogContext.l10n.commonDelete),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) {
      return;
    }

    _stopProbe(device.id);
    _runtimes.remove(device.id);
    await ref.read(wolDevicesProvider.notifier).deleteDevice(device.id);
  }

  /// 中止指定设备正在进行的上线探测
  void _stopProbe(String deviceId) {
    final _WolCardRuntime? existing = _runtimes[deviceId];
    existing?.probeToken?.cancel();
    if (mounted && existing != null && existing.phase == _WolCardPhase.probing) {
      setState(() {
        _runtimes[deviceId] = _WolCardRuntime(
          phase: existing.isStandaloneProbe
              ? _WolCardPhase.idle
              : _WolCardPhase.sent,
          message: context.l10n.toolsWolProbeStopped,
          outputSnippet: existing.outputSnippet,
          isStandaloneProbe: existing.isStandaloneProbe,
        );
      });
    }
  }

  /// 解析在线探测实际使用的中继主机（优先使用独立指定的探测主机，未指定时跟随唤醒模式）
  ({SshHost? host, bool missing}) _resolveProbeRelayHost(
    WolDevice device,
    Map<String, SshHost> hostById,
  ) {
    final String? customProbeHostId = device.probeSshHostId;
    if (customProbeHostId != null && customProbeHostId.isNotEmpty) {
      final SshHost? customHost = hostById[customProbeHostId];
      return (host: customHost, missing: customHost == null);
    }

    if (device.mode == WolMode.sshRelay) {
      final SshHost? wakeRelay = device.sshHostId != null
          ? hostById[device.sshHostId!]
          : null;
      return (host: wakeRelay, missing: wakeRelay == null);
    }

    return (host: null, missing: false);
  }

  /// 单独执行单次在线状态探测（不发送魔术包，不改动上次唤醒时间）
  Future<void> _triggerProbeOnly(
    WolDevice device,
    Map<String, SshHost> hostById,
  ) async {
    // 1. 校验运行态、探测目标与探测中继主机可用性
    final _WolCardRuntime current =
        _runtimes[device.id] ?? const _WolCardRuntime();
    if (current.isBusy || !device.hasProbeTarget) {
      return;
    }

    final ({SshHost? host, bool missing}) probeRelay = _resolveProbeRelayHost(
      device,
      hostById,
    );
    if (probeRelay.missing) {
      setState(() {
        _runtimes[device.id] = _WolCardRuntime(
          phase: _WolCardPhase.error,
          message: device.probeSshHostId != null
              ? context.l10n.toolsWolProbeRelayHostMissing
              : context.l10n.toolsWolRelayHostMissing,
          isStandaloneProbe: true,
        );
      });
      return;
    }

    final SshHost? effectiveRelayHost = probeRelay.host;
    final bool useRelay = effectiveRelayHost != null;
    final String targetLabel = '${device.probeHost}:${device.probePort}';
    final WolProbeCancellationToken probeToken = WolProbeCancellationToken();
    setState(() {
      _expandedOutputs.remove(device.id);
      _runtimes[device.id] = _WolCardRuntime(
        phase: _WolCardPhase.probing,
        message: useRelay
            ? context.l10n.toolsWolProbingViaSsh(
                effectiveRelayHost.displayTitle,
                targetLabel,
              )
            : context.l10n.toolsWolProbingLocal(targetLabel),
        probeToken: probeToken,
        isStandaloneProbe: true,
      );
    });

    // 2. 按探测路径执行本机直连或经指定 SSH 主机的单次端口探测
    try {
      final List<SshHost> allSshHosts =
          ref.read(sshHostsProvider).value ?? const <SshHost>[];
      final WolProbeResult probeResult = await WolService.probeOnlineOnce(
        host: device.probeHost,
        port: device.probePort!,
        cancellationToken: probeToken,
        relayHost: effectiveRelayHost,
        allSshHosts: allSshHosts,
        repository: useRelay ? ref.read(terminalRepositoryProvider) : null,
        onSaveTrustedHostKey: useRelay
            ? ({
                required String hostId,
                required String keyType,
                required String fingerprint,
              }) {
                return ref
                    .read(sshHostsProvider.notifier)
                    .saveTrustedHostKey(
                      hostId: hostId,
                      keyType: keyType,
                      fingerprint: fingerprint,
                    );
              }
            : null,
        onHostKeyMismatch: useRelay
            ? ({
                required SshHost host,
                required String keyType,
                required String receivedFingerprint,
                required String previousFingerprint,
              }) async {
                if (!mounted) {
                  return false;
                }

                return showHostKeyMismatchDialog(
                  context: context,
                  host: host,
                  keyType: keyType,
                  receivedFingerprint: receivedFingerprint,
                  previousFingerprint: previousFingerprint,
                );
              }
            : null,
        lookupActiveClient: _lookupActiveSshClient,
      );

      if (!mounted || probeToken.isCancelled) {
        return;
      }

      // 3. 回填单次探测结果，不改动最近唤醒时间
      setState(() {
        if (probeResult.online) {
          _runtimes[device.id] = _WolCardRuntime(
            phase: _WolCardPhase.online,
            message: probeResult.latencyMs != null
                ? context.l10n.toolsWolProbeCheckOnline(probeResult.latencyMs!)
                : context.l10n.toolsWolStatusOnline,
            probeAttempts: probeResult.attempts,
            probeElapsedSeconds: probeResult.elapsedSeconds,
            latencyMs: probeResult.latencyMs,
            isStandaloneProbe: true,
          );
        } else {
          _runtimes[device.id] = _WolCardRuntime(
            phase: _WolCardPhase.offline,
            message: context.l10n.toolsWolProbeCheckOffline(targetLabel),
            probeAttempts: probeResult.attempts,
            probeElapsedSeconds: probeResult.elapsedSeconds,
            isStandaloneProbe: true,
          );
        }
      });
    } catch (error) {
      if (!mounted || probeToken.isCancelled) {
        return;
      }

      setState(() {
        _runtimes[device.id] = _WolCardRuntime(
          phase: _WolCardPhase.error,
          message: DiagnosticErrorFormatter.format(error),
          isStandaloneProbe: true,
        );
      });
    }
  }

  /// 查找指定主机的活跃 SSH 客户端供中继复用
  SSHClient? _lookupActiveSshClient(String hostId) {
    final TerminalSession? session = ref
        .read(terminalWorkspaceProvider)
        .findByHostId(hostId);
    if (session != null && session.isConnected) {
      return session.client;
    }

    return null;
  }

  /// 清除指定设备的运行反馈状态并收起关联输出
  void _clearRuntime(String deviceId) {
    final _WolCardRuntime? existing = _runtimes[deviceId];
    existing?.probeToken?.cancel();
    setState(() {
      _runtimes.remove(deviceId);
      _expandedOutputs.remove(deviceId);
    });
  }

  /// 并发探测全部已配置探测目标且当前空闲的设备在线状态
  Future<void> _probeAllDevices(
    List<WolDevice> devices,
    Map<String, SshHost> hostById,
  ) async {
    final List<Future<void>> tasks = <Future<void>>[];
    for (final WolDevice device in devices) {
      if (!device.hasProbeTarget) {
        continue;
      }

      final _WolCardRuntime current =
          _runtimes[device.id] ?? const _WolCardRuntime();
      if (current.isBusy) {
        continue;
      }

      tasks.add(_triggerProbeOnly(device, hostById));
    }

    if (tasks.isEmpty) {
      return;
    }

    await Future.wait<void>(tasks);
  }

  /// 触发单台设备的局域网唤醒流程，并在配置了探测目标时自动轮询上线状态
  Future<void> _triggerWake(WolDevice device, SshHost? relayHost) async {
    // 校验是否已在执行中或中继主机缺失
    final _WolCardRuntime current =
        _runtimes[device.id] ?? const _WolCardRuntime();
    if (current.isBusy) {
      return;
    }

    if (device.mode == WolMode.sshRelay && relayHost == null) {
      setState(() {
        _expandedOutputs.remove(device.id);
        _runtimes[device.id] = _WolCardRuntime(
          phase: _WolCardPhase.error,
          message: context.l10n.toolsWolRelayHostMissing,
        );
      });
      return;
    }

    setState(() {
      _expandedOutputs.remove(device.id);
      _runtimes[device.id] = _WolCardRuntime(
        phase: _WolCardPhase.sending,
        message: device.mode == WolMode.sshRelay
            ? context.l10n.toolsWolSendingViaSsh(relayHost!.displayTitle)
            : context.l10n.toolsWolSendingLocal,
      );
    });

    try {
      final WolSendResult sendResult;
      if (device.mode == WolMode.sshRelay) {
        final List<SshHost> allSshHosts =
            ref.read(sshHostsProvider).value ?? const <SshHost>[];
        sendResult = await WolService.sendViaSshRelay(
          device: device,
          relayHost: relayHost!,
          allSshHosts: allSshHosts,
          repository: ref.read(terminalRepositoryProvider),
          onSaveTrustedHostKey: ({
            required String hostId,
            required String keyType,
            required String fingerprint,
          }) {
            return ref
                .read(sshHostsProvider.notifier)
                .saveTrustedHostKey(
                  hostId: hostId,
                  keyType: keyType,
                  fingerprint: fingerprint,
                );
          },
          onHostKeyMismatch: ({
            required SshHost host,
            required String keyType,
            required String receivedFingerprint,
            required String previousFingerprint,
          }) async {
            if (!mounted) {
              return false;
            }

            return showHostKeyMismatchDialog(
              context: context,
              host: host,
              keyType: keyType,
              receivedFingerprint: receivedFingerprint,
              previousFingerprint: previousFingerprint,
            );
          },
          lookupActiveClient: _lookupActiveSshClient,
        );
      } else {
        final String? savedSecureOn = await ref
            .read(wolRepositoryProvider)
            .readSecureOnPassword(device.id);
        final List<int> secureOnBytes = savedSecureOn != null
            ? (WolDevice.parseSecureOnPassword(savedSecureOn) ?? const <int>[])
            : const <int>[];
        sendResult = await WolService.sendLocalMagicPacket(
          macAddress: device.macAddress,
          targetAddress: device.broadcastAddress,
          port: device.port,
          packetCount: device.packetCount,
          secureOnBytes: secureOnBytes,
          candidates: _broadcastCandidates,
        );
      }

      await ref.read(wolDevicesProvider.notifier).recordWakeTimestamp(device.id);
      if (!mounted) {
        return;
      }

      final String sentSummary = sendResult.viaSshRelay
          ? context.l10n.toolsWolSentSshSummary(sendResult.targetDisplay)
          : context.l10n.toolsWolSentLocalSummary(
              sendResult.packetCount,
              sendResult.packetLength,
              sendResult.targetDisplay,
            );

      // 未配置在线探测目标时直接停留在已发送状态
      if (!device.hasProbeTarget) {
        setState(() {
          _runtimes[device.id] = _WolCardRuntime(
            phase: _WolCardPhase.sent,
            message: sentSummary,
            outputSnippet: sendResult.outputSnippet,
          );
        });
        return;
      }

      // 校验独立指定的探测中继主机是否仍存在
      final List<SshHost> allSshHostsForProbe =
          ref.read(sshHostsProvider).value ?? const <SshHost>[];
      final Map<String, SshHost> probeHostById = <String, SshHost>{
        for (final SshHost host in allSshHostsForProbe) host.id: host,
      };
      final ({SshHost? host, bool missing}) probeRelay = _resolveProbeRelayHost(
        device,
        probeHostById,
      );
      if (probeRelay.missing) {
        setState(() {
          _runtimes[device.id] = _WolCardRuntime(
            phase: _WolCardPhase.error,
            message: context.l10n.toolsWolProbeRelayHostMissing,
            outputSnippet: sendResult.outputSnippet,
          );
        });
        return;
      }

      // 启动可取消的唤醒后在线轮询探测
      final WolProbeCancellationToken probeToken = WolProbeCancellationToken();
      setState(() {
        _runtimes[device.id] = _WolCardRuntime(
          phase: _WolCardPhase.probing,
          message: sentSummary,
          outputSnippet: sendResult.outputSnippet,
          probeToken: probeToken,
        );
      });

      final SshHost? effectiveProbeRelay = probeRelay.host;
      final bool useProbeRelay = effectiveProbeRelay != null;
      final WolProbeResult probeResult = await WolService.pollOnlineStatus(
        host: device.probeHost,
        port: device.probePort!,
        cancellationToken: probeToken,
        relayHost: effectiveProbeRelay,
        allSshHosts: allSshHostsForProbe,
        repository: useProbeRelay ? ref.read(terminalRepositoryProvider) : null,
        onSaveTrustedHostKey: useProbeRelay
            ? ({
                required String hostId,
                required String keyType,
                required String fingerprint,
              }) {
                return ref
                    .read(sshHostsProvider.notifier)
                    .saveTrustedHostKey(
                      hostId: hostId,
                      keyType: keyType,
                      fingerprint: fingerprint,
                    );
              }
            : null,
        onHostKeyMismatch: useProbeRelay
            ? ({
                required SshHost host,
                required String keyType,
                required String receivedFingerprint,
                required String previousFingerprint,
              }) async {
                if (!mounted) {
                  return false;
                }

                return showHostKeyMismatchDialog(
                  context: context,
                  host: host,
                  keyType: keyType,
                  receivedFingerprint: receivedFingerprint,
                  previousFingerprint: previousFingerprint,
                );
              }
            : null,
        lookupActiveClient: _lookupActiveSshClient,
        onAttempt: (int attempt, int elapsedSeconds) {
          if (!mounted || probeToken.isCancelled) {
            return;
          }

          setState(() {
            _runtimes[device.id] = _WolCardRuntime(
              phase: _WolCardPhase.probing,
              message: sentSummary,
              outputSnippet: sendResult.outputSnippet,
              probeAttempts: attempt,
              probeElapsedSeconds: elapsedSeconds,
              probeToken: probeToken,
            );
          });
        },
      );

      if (!mounted || probeToken.isCancelled) {
        return;
      }

      setState(() {
        if (probeResult.online) {
          _runtimes[device.id] = _WolCardRuntime(
            phase: _WolCardPhase.online,
            message: probeResult.latencyMs != null
                ? context.l10n.toolsWolProbeOnlineWithLatency(
                    probeResult.elapsedSeconds,
                    probeResult.latencyMs!,
                  )
                : context.l10n.toolsWolProbeOnline(probeResult.elapsedSeconds),
            outputSnippet: sendResult.outputSnippet,
            probeAttempts: probeResult.attempts,
            probeElapsedSeconds: probeResult.elapsedSeconds,
            latencyMs: probeResult.latencyMs,
          );
        } else {
          _runtimes[device.id] = _WolCardRuntime(
            phase: _WolCardPhase.probeTimeout,
            message: context.l10n.toolsWolProbeTimeout(
              probeResult.elapsedSeconds,
            ),
            outputSnippet: sendResult.outputSnippet,
            probeAttempts: probeResult.attempts,
            probeElapsedSeconds: probeResult.elapsedSeconds,
          );
        }
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _runtimes[device.id] = _WolCardRuntime(
          phase: _WolCardPhase.error,
          message: DiagnosticErrorFormatter.format(error),
        );
      });
    }
  }

  /// 格式化最近一次唤醒时间为易读本地时间文本
  String _formatLastWoken(BuildContext context, DateTime? time) {
    if (time == null) {
      return '';
    }

    final Duration diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) {
      return context.l10n.toolsWolLastWokenJustNow;
    }

    if (diff.inHours < 1) {
      return context.l10n.toolsWolLastWokenMinutesAgo(diff.inMinutes);
    }

    final String month = time.month.toString().padLeft(2, '0');
    final String day = time.day.toString().padLeft(2, '0');
    final String hour = time.hour.toString().padLeft(2, '0');
    final String minute = time.minute.toString().padLeft(2, '0');
    return '$month/$day $hour:$minute';
  }

  /// 构建顶部紧凑可收起的当前网络环境摘要条
  Widget _buildNetworkBanner(BuildContext context) {
    if (_loadingNetwork || _networkBannerDismissed) {
      return const SizedBox.shrink();
    }

    final bool hasLan = _broadcastCandidates.isNotEmpty;
    final AppNoticeTone tone = hasLan
        ? (_hasActiveVpn ? AppNoticeTone.warning : AppNoticeTone.info)
        : AppNoticeTone.warning;
    final IconData icon = hasLan
        ? (_hasActiveVpn ? Icons.vpn_lock_rounded : Icons.wifi_rounded)
        : Icons.signal_cellular_alt_rounded;

    final String summaryText;
    if (!hasLan) {
      summaryText = context.l10n.toolsWolNetworkNoLanHint;
    } else if (_hasActiveVpn) {
      summaryText = context.l10n.toolsWolNetworkVpnHint(
        _broadcastCandidates.first.broadcastAddress,
      );
    } else {
      summaryText = context.l10n.toolsWolNetworkLanReady(
        _broadcastCandidates.first.interfaceName,
        _broadcastCandidates.first.broadcastAddress,
      );
    }

    return AppNoticeBanner(
      margin: const EdgeInsets.only(bottom: 8),
      tone: tone,
      icon: icon,
      message: summaryText,
      dismissTooltip: context.l10n.toolsWolDismissFeedback,
      dismissIconColor: AppNoticeBanner.resolveToneColor(context, tone),
      onDismiss: () {
        setState(() {
          _networkBannerDismissed = true;
        });
      },
    );
  }

  /// 构建可折叠的临时快速发包卡片
  Widget _buildQuickSendCard(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    context.l10n.toolsWolQuickSendTitle,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _quickSending
                      ? null
                      : () {
                          final int? port = int.tryParse(
                            _quickPortController.text.trim(),
                          );
                          _openDeviceEditor(
                            prefillMac: _quickMacController.text.trim(),
                            prefillBroadcast: _quickBroadcastController.text
                                .trim(),
                            prefillPort: port,
                          );
                        },
                  icon: const Icon(Icons.bookmark_add_outlined, size: 16),
                  label: Text(context.l10n.toolsWolQuickSaveAction),
                ),
                IconButton(
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  icon: const Icon(Icons.close_rounded, size: 18),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  onPressed: () {
                    setState(() {
                      _quickSendExpanded = false;
                    });
                  },
                ),
              ],
            ),
            if (_broadcastCandidates.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final WolBroadcastCandidate item in _broadcastCandidates)
                    ChoiceChip(
                      label: Text(
                        item.broadcastAddress,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                        ),
                      ),
                      selected:
                          _quickBroadcastController.text.trim() ==
                          item.broadcastAddress,
                      visualDensity: const VisualDensity(
                        horizontal: -2,
                        vertical: -3,
                      ),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      onSelected: _quickSending
                          ? null
                          : (_) {
                              setState(() {
                                _quickBroadcastController.text =
                                    item.broadcastAddress;
                              });
                            },
                    ),
                  ChoiceChip(
                    label: const Text(
                      WolDevice.defaultBroadcastAddress,
                      style: TextStyle(fontFamily: 'monospace', fontSize: 12),
                    ),
                    selected:
                        _quickBroadcastController.text.trim() ==
                        WolDevice.defaultBroadcastAddress,
                    visualDensity: const VisualDensity(
                      horizontal: -2,
                      vertical: -3,
                    ),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onSelected: _quickSending
                        ? null
                        : (_) {
                            setState(() {
                              _quickBroadcastController.text =
                                  WolDevice.defaultBroadcastAddress;
                            });
                          },
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: _quickMacController,
              enabled: !_quickSending,
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              inputFormatters: NetworkInputValidators.macFormatters(),
              style: const TextStyle(fontFamily: 'monospace'),
              decoration: InputDecoration(
                labelText: context.l10n.toolsWolMacLabel,
                hintText: 'AA:BB:CC:DD:EE:FF',
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _quickBroadcastController,
                    enabled: !_quickSending,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    inputFormatters: NetworkInputValidators.hostFormatters(),
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 13.5,
                    ),
                    decoration: InputDecoration(
                      labelText: context.l10n.toolsWolBroadcastLabel,
                      hintText: WolDevice.defaultBroadcastAddress,
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 1,
                  child: TextField(
                    controller: _quickPortController,
                    enabled: !_quickSending,
                    keyboardType: TextInputType.number,
                    inputFormatters: NetworkInputValidators.portFormatters(),
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 13.5,
                    ),
                    decoration: InputDecoration(
                      labelText: context.l10n.toolsWolPortLabel,
                      hintText: '9',
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _quickSending ? null : _runQuickSend,
                icon: _quickSending
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.bolt_rounded, size: 16),
                label: Text(context.l10n.toolsWolWakeAction),
              ),
            ),
            if (_quickSendMessage.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _quickSendMessage,
                style: textTheme.bodySmall?.copyWith(
                  color: _quickSendIsError
                      ? AppTheme.statusError
                      : AppTheme.statusOnline,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 构建卡片底部淡底色执行反馈条（复用 [AppNoticeBanner]，支持输出展开与一键清除）
  Widget? _buildFeedbackBanner(
    BuildContext context,
    String deviceId,
    _WolCardRuntime runtime,
  ) {
    if (runtime.phase == _WolCardPhase.idle && runtime.message.isEmpty) {
      return null;
    }

    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    // 1. 按当前执行阶段映射提示条语义色调、前置图标与文案样式
    final AppNoticeTone tone;
    Color? textColor;
    IconData? icon;
    Widget? leading;
    String primaryMessage = runtime.message;

    switch (runtime.phase) {
      case _WolCardPhase.idle:
        tone = AppNoticeTone.neutral;
        icon = Icons.info_outline_rounded;
      case _WolCardPhase.sending:
        tone = AppNoticeTone.info;
        textColor = colorScheme.onSurface;
        leading = SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(
            strokeWidth: 1.8,
            color: AppNoticeBanner.resolveToneColor(context, tone),
          ),
        );
      case _WolCardPhase.sent:
        tone = AppNoticeTone.info;
        textColor = colorScheme.onSurface;
        icon = Icons.check_circle_outline_rounded;
      case _WolCardPhase.probing:
        tone = AppNoticeTone.warning;
        textColor = colorScheme.onSurface;
        leading = SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(
            strokeWidth: 1.8,
            color: AppNoticeBanner.resolveToneColor(context, tone),
          ),
        );
        if (!runtime.isStandaloneProbe && runtime.probeAttempts > 0) {
          primaryMessage = context.l10n.toolsWolStatusProbing(
            runtime.probeAttempts,
            runtime.probeElapsedSeconds,
          );
        }
      case _WolCardPhase.online:
        tone = AppNoticeTone.success;
        icon = Icons.check_circle_rounded;
      case _WolCardPhase.offline:
        tone = AppNoticeTone.neutral;
        icon = Icons.radio_button_unchecked_rounded;
      case _WolCardPhase.probeTimeout:
        tone = AppNoticeTone.warning;
        icon = Icons.schedule_rounded;
      case _WolCardPhase.error:
        tone = AppNoticeTone.error;
        icon = Icons.error_outline_rounded;
    }

    final bool hasOutput = runtime.outputSnippet.isNotEmpty;
    final bool outputExpanded = _expandedOutputs.contains(deviceId);

    // 2. 通过通用提示条组件渲染主状态、可选输出展开按钮与完整命令日志
    return AppNoticeBanner(
      margin: const EdgeInsets.only(top: 8),
      tone: tone,
      icon: icon,
      leading: leading,
      message: primaryMessage,
      textColor: textColor,
      fontWeight: runtime.phase == _WolCardPhase.online
          ? FontWeight.w600
          : FontWeight.w500,
      trailing: hasOutput
          ? InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () {
                setState(() {
                  if (outputExpanded) {
                    _expandedOutputs.remove(deviceId);
                  } else {
                    _expandedOutputs.add(deviceId);
                  }
                });
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      outputExpanded
                          ? context.l10n.toolsWolHideOutput
                          : context.l10n.toolsWolShowOutput,
                      style: textTheme.labelSmall?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Icon(
                      outputExpanded
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      size: 15,
                      color: colorScheme.primary,
                    ),
                  ],
                ),
              ),
            )
          : null,
      onDismiss: runtime.isBusy ? null : () => _clearRuntime(deviceId),
      dismissTooltip: context.l10n.toolsWolDismissFeedback,
      expandedContent: hasOutput && outputExpanded
          ? SelectableText(
              runtime.outputSnippet,
              style: textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
                fontSize: 11.5,
                height: 1.4,
                color: colorScheme.onSurfaceVariant,
              ),
            )
          : null,
    );
  }

  /// 构建单个已保存的唤醒设备卡片（顶层识别与链路、中层元信息与可直点探测、底层淡底反馈条）
  Widget _buildDeviceCard(
    BuildContext context,
    WolDevice device,
    Map<String, SshHost> hostById,
  ) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final SshHost? relayHost = device.sshHostId != null
        ? hostById[device.sshHostId!]
        : null;
    final _WolCardRuntime runtime =
        _runtimes[device.id] ?? const _WolCardRuntime();
    final String lastWokenText = _formatLastWoken(context, device.lastWokenAt);
    final Widget? feedbackBanner = _buildFeedbackBanner(
      context,
      device.id,
      runtime,
    );

    final String targetSummary;
    final bool relayMissing =
        device.mode == WolMode.sshRelay && relayHost == null;
    if (device.mode == WolMode.sshRelay) {
      if (relayHost == null) {
        targetSummary = context.l10n.toolsWolRelayHostMissing;
      } else {
        final String methodLabel =
            device.relayMethod == WolRelayMethod.customCommand
            ? context.l10n.toolsWolRelayCustomCmd
            : (device.relayInterface.isNotEmpty
                  ? device.relayInterface
                  : context.l10n.toolsWolRelayAutoTool);
        targetSummary = '${relayHost.displayTitle} ($methodLabel)';
      }
    } else {
      targetSummary = '${device.broadcastAddress}:${device.port}';
    }

    return Card(
      key: ValueKey<String>(device.id),
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () => _openDeviceEditor(existing: device, initialReadOnly: true),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 11, 6, 11),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // 1. 顶层：设备名称、模式标签、核心唤醒链路与主操作按钮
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
                          Text(
                            device.name,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: device.mode == WolMode.sshRelay
                                  ? colorScheme.primaryContainer
                                  : colorScheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              device.mode == WolMode.sshRelay
                                  ? context.l10n.toolsWolModeSshRelay
                                  : context.l10n.toolsWolModeLocal,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: device.mode == WolMode.sshRelay
                                    ? colorScheme.onPrimaryContainer
                                    : colorScheme.onSecondaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: <Widget>[
                          Icon(
                            device.mode == WolMode.sshRelay
                                ? Icons.alt_route_rounded
                                : Icons.wifi_tethering_rounded,
                            size: 14,
                            color: relayMissing
                                ? AppStatusColors.warning
                                : colorScheme.primary,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              targetSummary,
                              style: textTheme.bodySmall?.copyWith(
                                fontFamily: device.mode == WolMode.localUdp
                                    ? 'monospace'
                                    : null,
                                fontWeight: FontWeight.w500,
                                color: relayMissing
                                    ? AppStatusColors.warning
                                    : colorScheme.onSurface,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    if (runtime.phase == _WolCardPhase.probing)
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          minimumSize: const Size(0, 30),
                          padding: const EdgeInsets.symmetric(horizontal: 11),
                          textStyle: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onPressed: () => _stopProbe(device.id),
                        child: Text(context.l10n.commonStop),
                      )
                    else
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          minimumSize: const Size(0, 30),
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            9,
                            0,
                            12,
                            0,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onPressed: runtime.isBusy
                            ? null
                            : () => _triggerWake(device, relayHost),
                        icon: runtime.phase == _WolCardPhase.sending
                            ? const SizedBox(
                                width: 13,
                                height: 13,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.power_settings_new_rounded,
                                size: 14.5,
                              ),
                        label: Text(context.l10n.toolsWolWakeAction),
                      ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 32,
                      height: 30,
                      child: PopupMenuButton<_WolCardMenuAction>(
                        constraints: appPopupMenuConstraints,
                        iconSize: 20,
                        padding: EdgeInsets.zero,
                        onSelected: (_WolCardMenuAction action) {
                          if (action == _WolCardMenuAction.probe) {
                            _triggerProbeOnly(device, hostById);
                          } else if (action == _WolCardMenuAction.edit) {
                            _openDeviceEditor(existing: device);
                          } else if (action == _WolCardMenuAction.copyMac) {
                            copyToolText(
                              context,
                              device.macAddress,
                              device.macAddress,
                            );
                          } else if (action == _WolCardMenuAction.delete) {
                            _confirmDeleteDevice(device);
                          }
                        },
                        itemBuilder: (BuildContext menuContext) {
                          return <PopupMenuEntry<_WolCardMenuAction>>[
                            buildAppPopupMenuItem<_WolCardMenuAction>(
                              value: _WolCardMenuAction.edit,
                              icon: Icons.edit_outlined,
                              label: menuContext.l10n.toolsWolEditConfigAction,
                            ),
                            if (device.hasProbeTarget)
                              buildAppPopupMenuItem<_WolCardMenuAction>(
                                value: _WolCardMenuAction.probe,
                                icon: Icons.radar_rounded,
                                label:
                                    menuContext.l10n.toolsWolProbeStatusAction,
                                enabled: !runtime.isBusy,
                              ),
                            buildAppPopupMenuItem<_WolCardMenuAction>(
                              value: _WolCardMenuAction.copyMac,
                              icon: Icons.copy_rounded,
                              label: menuContext.l10n.toolsWolCopyMac,
                            ),
                            buildAppPopupMenuItem<_WolCardMenuAction>(
                              value: _WolCardMenuAction.delete,
                              icon: Icons.delete_outline_rounded,
                              label:
                                  menuContext.l10n.toolsWolDeleteDeviceAction,
                              destructive: true,
                            ),
                          ];
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),

            // 2. 中层：MAC 地址与可直点探测芯片
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    device.macAddress,
                    style: textTheme.bodySmall?.copyWith(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (device.hasProbeTarget)
                    Tooltip(
                      message: context.l10n.toolsWolProbeChipTooltip,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: runtime.isBusy
                              ? null
                              : () => _triggerProbeOnly(device, hostById),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: colorScheme.outlineVariant,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.radar_rounded,
                                  size: 12.5,
                                  color: runtime.isBusy
                                      ? colorScheme.onSurfaceVariant
                                      : colorScheme.primary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${device.probeHost}:${device.probePort}',
                                  style: textTheme.bodySmall?.copyWith(
                                    fontFamily: 'monospace',
                                    fontSize: 11.5,
                                    color: colorScheme.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // 独立上次唤醒行，保证无论有无探测芯片均对齐成行
            if (lastWokenText.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(
                  context.l10n.toolsWolLastWokenLabel(lastWokenText),
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],

            // 独立备注行，采用更浅文字色区分次要说明
            if (device.note.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(
                  device.note,
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.72),
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],

            // 3. 底层：淡底色执行反馈条（含可展开命令输出与清除按钮）
            if (feedbackBanner != null)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: feedbackBanner,
              ),
          ],
        ),
      ),
      ),
    );
  }

  /// 弹出无法唤醒时的硬件与系统前置排查提示弹窗
  Future<void> _showTroubleshootDialog(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Row(
            children: <Widget>[
              Icon(
                Icons.help_outline_rounded,
                size: 21,
                color: colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  dialogContext.l10n.toolsWolTroubleshootTitle,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: SelectableText(
              dialogContext.l10n.toolsWolTroubleshootBody,
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
                height: 1.55,
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(
                MaterialLocalizations.of(dialogContext).okButtonLabel,
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<WolDevice>> devicesAsync = ref.watch(
      wolDevicesProvider,
    );
    final List<SshHost> sshHosts =
        ref.watch(sshHostsProvider).value ?? const <SshHost>[];
    final Map<String, SshHost> hostById = <String, SshHost>{
      for (final SshHost host in sshHosts) host.id: host,
    };
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    final List<WolDevice> currentDevices =
        devicesAsync.value ?? const <WolDevice>[];
    final bool hasProbeableDevices = currentDevices.any(
      (WolDevice d) => d.hasProbeTarget,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.toolsTabWol),
        actions: <Widget>[
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: context.l10n.toolsWolTroubleshootTitle,
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: () => _showTroubleshootDialog(context),
          ),
          if (hasProbeableDevices)
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: context.l10n.toolsWolProbeAllAction,
              icon: const Icon(Icons.radar_rounded),
              onPressed: () => _probeAllDevices(currentDevices, hostById),
            ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: context.l10n.commonRefresh,
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadingNetwork ? null : _loadLocalNetwork,
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: context.l10n.toolsWolAddDeviceTitle,
            icon: const Icon(Icons.add_rounded),
            onPressed: () => _openDeviceEditor(),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadLocalNetwork,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
          children: <Widget>[
            _buildNetworkBanner(context),
            if (_quickSendExpanded) _buildQuickSendCard(context),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    context.l10n.toolsWolSavedDevicesSection(
                      devicesAsync.value?.length ?? 0,
                    ),
                    style: textTheme.labelLarge?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (!_quickSendExpanded)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () {
                      setState(() {
                        _quickSendExpanded = true;
                      });
                    },
                    icon: const Icon(Icons.bolt_outlined, size: 16),
                    label: Text(context.l10n.toolsWolQuickSendTitle),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            devicesAsync.when(
              loading: () => const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
              error: (Object error, StackTrace _) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    DiagnosticErrorFormatter.format(error),
                    style: const TextStyle(color: AppTheme.statusError),
                  ),
                ),
              ),
              data: (List<WolDevice> devices) {
                if (devices.isEmpty) {
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        children: <Widget>[
                          Icon(
                            Icons.power_settings_new_rounded,
                            size: 36,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            context.l10n.toolsWolEmptyTitle,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            context.l10n.toolsWolEmptySubtitle,
                            textAlign: TextAlign.center,
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: <Widget>[
                              FilledButton.icon(
                                onPressed: () => _openDeviceEditor(),
                                icon: const Icon(Icons.add_rounded, size: 18),
                                label: Text(context.l10n.toolsWolAddDeviceTitle),
                              ),
                              if (!_quickSendExpanded)
                                OutlinedButton.icon(
                                  onPressed: () {
                                    setState(() {
                                      _quickSendExpanded = true;
                                    });
                                  },
                                  icon: const Icon(
                                    Icons.bolt_outlined,
                                    size: 18,
                                  ),
                                  label: Text(
                                    context.l10n.toolsWolQuickSendTitle,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  proxyDecorator: buildAppReorderProxyDecorator,
                  onReorderStart: (int _) => triggerReorderHaptic(),
                  itemCount: devices.length,
                  onReorderItem: (int oldIndex, int newIndex) {
                    ref
                        .read(wolDevicesProvider.notifier)
                        .reorderDevices(oldIndex, newIndex);
                  },
                  itemBuilder: (BuildContext _, int index) {
                    final WolDevice device = devices[index];
                    return ReorderableDelayedDragStartListener(
                      key: ValueKey<String>(device.id),
                      index: index,
                      child: _buildDeviceCard(context, device, hostById),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
