import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';

import '../../../core/l10n/app_l10n.dart';
import '../../../core/logging/app_logger.dart';
import '../../../data/models/ssh_host.dart';
import '../../../data/models/wol_device.dart';
import '../../../data/repositories/terminal_repository.dart';
import '../../terminal/data/remote_ssh_exec.dart';
import '../../terminal/data/ssh_client_connector.dart';
import '../../terminal/models/remote_ops_models.dart';
import '../../terminal/terminal_session.dart';
import 'lan_scanner_service.dart';

/// 本机活跃局域网接口推导出的候选子网广播地址
class WolBroadcastCandidate {
  /// 构造候选广播地址信息
  const WolBroadcastCandidate({
    required this.interfaceName,
    required this.interfaceType,
    required this.localIpv4,
    required this.broadcastAddress,
  });

  /// 网卡名称（如 `wlan0`、`eth0`）
  final String interfaceName;

  /// 网卡类型分类
  final LocalInterfaceType interfaceType;

  /// 本机在该网卡上的私有 IPv4 地址
  final String localIpv4;

  /// 推导出的 `/24` 定向广播地址（如 `192.168.1.255`）
  final String broadcastAddress;
}

/// 单次 WoL 魔术包发送结果摘要
class WolSendResult {
  /// 构造发送结果摘要
  const WolSendResult({
    required this.packetLength,
    required this.packetCount,
    required this.targetDisplay,
    required this.viaSshRelay,
    this.outputSnippet = '',
  });

  /// 单个魔术包字节长度（`102`、`106` 或 `108`；自定义命令模式为 `0`）
  final int packetLength;

  /// 连续发送的魔术包数量
  final int packetCount;

  /// 用于反馈提示的目标摘要（如 `192.168.1.255:9` 或中继主机名）
  final String targetDisplay;

  /// 是否通过 SSH 远程中继发送
  final bool viaSshRelay;

  /// 可选远端命令输出摘要（截取前几行便于展示）
  final String outputSnippet;
}

/// 唤醒后在线探测取消令牌
class WolProbeCancellationToken {
  /// 构造初始未取消状态的令牌
  WolProbeCancellationToken();

  /// 内部取消状态标记
  bool _cancelled = false;

  /// 当前是否已请求取消
  bool get isCancelled => _cancelled;

  /// 标记探测任务为已取消
  void cancel() {
    _cancelled = true;
  }
}

/// 唤醒后在线探测最终结果
class WolProbeResult {
  /// 构造在线探测结果
  const WolProbeResult({
    required this.online,
    required this.attempts,
    required this.elapsedSeconds,
    this.latencyMs,
    this.cancelled = false,
  });

  /// 目标端口是否已连通上线
  final bool online;

  /// 累计探测次数
  final int attempts;

  /// 从开始探测到结束的耗时（秒）
  final int elapsedSeconds;

  /// 成功握手时的往返延迟（毫秒）；未上线或经 SSH 探测无耗时则为 `null`
  final int? latencyMs;

  /// 是否因用户手动停止或页面退出而中止
  final bool cancelled;
}

/// 局域网唤醒（Wake-on-LAN）核心协议与执行服务
///
/// 纯 Dart 实现 102/106/108 字节魔术包构造、多接口 Wi-Fi 广播地址推导、
/// 本机 UDP 连发（规避 VPN 虚拟网卡路由劫持）、SSH 中继远程发包与唤醒后轮询探测。
final class WolService {
  /// 禁止实例化
  WolService._();

  /// 魔术包同步头字节数（6 个 `0xFF`）
  static const int _syncHeaderLength = 6;

  /// 魔术包内目标 MAC 重复次数
  static const int _macRepeatCount = 16;

  /// 连续发包间隔时间
  static const Duration _burstInterval = Duration(milliseconds: 100);

  /// 构造标准 Wake-on-LAN 魔术包（102 字节；带 4/6 字节 SecureON 密码时为 106/108 字节）
  static Uint8List buildMagicPacket({
    required String macAddress,
    List<int> secureOnBytes = const <int>[],
  }) {
    // 校验 MAC 地址与可选 SecureON 密码长度
    final List<int>? macBytes = WolDevice.parseMacBytes(macAddress);
    if (macBytes == null) {
      throw FormatException(AppL10n.current.toolsWolInvalidMac);
    }

    if (secureOnBytes.isNotEmpty &&
        secureOnBytes.length != 4 &&
        secureOnBytes.length != 6) {
      throw FormatException(AppL10n.current.toolsWolInvalidSecureOn);
    }

    // 拼装 6 字节 0xFF 同步头、16 次目标 MAC 重复与可选 SecureON 尾部
    final int totalLength =
        _syncHeaderLength + macBytes.length * _macRepeatCount + secureOnBytes.length;
    final Uint8List packet = Uint8List(totalLength);

    for (int i = 0; i < _syncHeaderLength; i += 1) {
      packet[i] = 0xFF;
    }

    int offset = _syncHeaderLength;
    for (int repeat = 0; repeat < _macRepeatCount; repeat += 1) {
      for (int byteIndex = 0; byteIndex < macBytes.length; byteIndex += 1) {
        packet[offset] = macBytes[byteIndex];
        offset += 1;
      }
    }

    for (int i = 0; i < secureOnBytes.length; i += 1) {
      packet[offset] = secureOnBytes[i] & 0xFF;
      offset += 1;
    }

    return packet;
  }

  /// 从本机活跃网卡列表中提取 Wi-Fi 与有线以太网的 `/24` 定向广播地址候选
  static List<WolBroadcastCandidate> deriveBroadcastCandidates(
    List<LocalNetworkInterfaceInfo> interfaces,
  ) {
    final List<WolBroadcastCandidate> candidates = <WolBroadcastCandidate>[];
    final Set<String> seenBroadcasts = <String>{};

    for (final LocalNetworkInterfaceInfo iface in interfaces) {
      if (iface.type != LocalInterfaceType.wifi &&
          iface.type != LocalInterfaceType.ethernet) {
        continue;
      }

      for (final LocalNetworkAddressInfo addr in iface.addresses) {
        final String? prefix = addr.ipv4SubnetPrefix;
        if (addr.isIpv6 || !addr.isPrivateIpv4 || prefix == null) {
          continue;
        }

        final String broadcast = '$prefix.255';
        if (seenBroadcasts.add(broadcast)) {
          candidates.add(
            WolBroadcastCandidate(
              interfaceName: iface.name,
              interfaceType: iface.type,
              localIpv4: addr.address,
              broadcastAddress: broadcast,
            ),
          );
        }
      }
    }

    return candidates;
  }

  /// 构造在 SSH 中继主机上执行的唤醒命令（POSIX 兼容，适配 OpenWrt Ash 与标准 Linux Bash）
  static String buildSshRelayCommand(WolDevice device) {
    final String? normalizedMac = WolDevice.normalizeMacAddress(
      device.macAddress,
    );
    if (normalizedMac == null) {
      throw FormatException(AppL10n.current.toolsWolInvalidMac);
    }

    final String cleanIface = device.relayInterface.trim();
    final String cleanBroadcast = device.broadcastAddress.trim().isEmpty
        ? WolDevice.defaultBroadcastAddress
        : device.broadcastAddress.trim();
    final int safePort = device.port.clamp(1, 65535);

    // 自定义命令模式：替换已知占位符并直接返回用户命令
    if (device.relayMethod == WolRelayMethod.customCommand) {
      final String template = device.customCommand.trim();
      if (template.isEmpty) {
        throw FormatException(AppL10n.current.toolsWolCustomCommandRequired);
      }

      return template
          .replaceAll('{{mac}}', normalizedMac)
          .replaceAll('{{iface}}', cleanIface)
          .replaceAll('{{broadcast}}', cleanBroadcast)
          .replaceAll('{{port}}', '$safePort');
    }

    // 标准自动工具模式：对所有动态参数做 POSIX 单引号转义并按优先级回退发包工具
    final String quotedMac = RemoteSshExec.shellQuote(normalizedMac);
    final String quotedBroadcast = RemoteSshExec.shellQuote(cleanBroadcast);
    final String etherwakeInvocation = cleanIface.isNotEmpty
        ? 'etherwake -b -i ${RemoteSshExec.shellQuote(cleanIface)} $quotedMac'
        : 'etherwake -b $quotedMac';
    final int count = device.packetCount.clamp(1, WolDevice.maxPacketCount);

    final String pythonScript =
        'import socket, time; '
        'mac = bytes.fromhex("$normalizedMac".replace(":", "")); '
        'pkt = b"\\xff" * 6 + mac * 16; '
        's = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); '
        's.setsockopt(socket.SOL_SOCKET, socket.SO_BROADCAST, 1); '
        '[ (s.sendto(pkt, ("$cleanBroadcast", $safePort)), time.sleep(0.1)) for _ in range($count) ]; '
        's.close(); '
        'print("Sent $count magic packet(s) via python3.")';
    final String quotedPythonScript = RemoteSshExec.shellQuote(pythonScript);

    return 'if command -v etherwake >/dev/null 2>&1; then '
        '$etherwakeInvocation; '
        'elif command -v wakeonlan >/dev/null 2>&1; then '
        'wakeonlan -i $quotedBroadcast -p $safePort $quotedMac; '
        'elif command -v python3 >/dev/null 2>&1; then '
        'python3 -c $quotedPythonScript; '
        'else '
        'echo "No supported WoL tool found (etherwake, wakeonlan, or python3)." >&2; exit 127; '
        'fi';
  }

  /// 构造在 SSH 中继主机上探测局域网 TCP 端口连通性的 POSIX 命令
  static String buildSshTcpProbeCommand({
    required String host,
    required int port,
  }) {
    final String cleanHost = host.trim();
    final int safePort = port.clamp(1, 65535);
    final String quotedHost = RemoteSshExec.shellQuote(cleanHost);
    final String pythonProbe =
        'import socket, sys; '
        's = socket.socket(); s.settimeout(2); '
        'rc = s.connect_ex((sys.argv[1], int(sys.argv[2]))); '
        's.close(); sys.exit(0 if rc == 0 else 1)';
    final String quotedPy = RemoteSshExec.shellQuote(pythonProbe);

    return 'if command -v nc >/dev/null 2>&1; then '
        'nc -z -w 2 $quotedHost $safePort >/dev/null 2>&1; '
        'elif command -v python3 >/dev/null 2>&1; then '
        'python3 -c $quotedPy $quotedHost $safePort >/dev/null 2>&1; '
        'else '
        'exit 2; '
        'fi';
  }

  /// 从本机发送 UDP 魔术包（支持 IP/域名解析、Wi-Fi 接口绑定避开 VPN 劫持及多包连发）
  static Future<WolSendResult> sendLocalMagicPacket({
    required String macAddress,
    String targetAddress = WolDevice.defaultBroadcastAddress,
    int port = WolDevice.defaultPort,
    int packetCount = WolDevice.defaultPacketCount,
    List<int> secureOnBytes = const <int>[],
    List<WolBroadcastCandidate> candidates = const <WolBroadcastCandidate>[],
  }) async {
    // 构造并校验魔术包及端口参数
    final Uint8List packet = buildMagicPacket(
      macAddress: macAddress,
      secureOnBytes: secureOnBytes,
    );
    final int safePort = port.clamp(1, 65535);
    final int safeCount = packetCount.clamp(1, WolDevice.maxPacketCount);
    final String cleanTarget = targetAddress.trim().isEmpty
        ? WolDevice.defaultBroadcastAddress
        : targetAddress.trim();

    // 解析目标 IPv4 地址（支持直接 IP 或广域网 DDNS 域名）
    final InternetAddress destination = await _resolveTargetIpv4(cleanTarget);

    // 规划发包绑定策略：匹配到活跃私有网卡时显式绑定对应接口以绕过 VPN 默认路由
    final List<({InternetAddress bindAddr, InternetAddress sendAddr})> routes =
        <({InternetAddress bindAddr, InternetAddress sendAddr})>[];
    if (destination.address == WolDevice.defaultBroadcastAddress) {
      routes.add((
        bindAddr: InternetAddress.anyIPv4,
        sendAddr: destination,
      ));
      for (final WolBroadcastCandidate candidate in candidates) {
        final InternetAddress? localIp = InternetAddress.tryParse(
          candidate.localIpv4,
        );
        final InternetAddress? subnetBroadcast = InternetAddress.tryParse(
          candidate.broadcastAddress,
        );
        if (localIp != null && subnetBroadcast != null) {
          routes.add((bindAddr: localIp, sendAddr: subnetBroadcast));
        }
      }
    } else {
      InternetAddress bindAddr = InternetAddress.anyIPv4;
      for (final WolBroadcastCandidate candidate in candidates) {
        if (candidate.broadcastAddress == destination.address) {
          final InternetAddress? parsedLocal = InternetAddress.tryParse(
            candidate.localIpv4,
          );
          if (parsedLocal != null) {
            bindAddr = parsedLocal;
          }
          break;
        }
      }
      routes.add((bindAddr: bindAddr, sendAddr: destination));
    }

    // 依次在各选定路由上连续发送魔术包，单接口绑定失败时允许其余路由继续
    int successfulRoutes = 0;
    Object? lastError;
    for (final ({InternetAddress bindAddr, InternetAddress sendAddr}) route
        in routes) {
      RawDatagramSocket? socket;
      try {
        socket = await RawDatagramSocket.bind(route.bindAddr, 0);
        socket.broadcastEnabled = true;
        for (int i = 0; i < safeCount; i += 1) {
          socket.send(packet, route.sendAddr, safePort);
          if (i + 1 < safeCount) {
            await Future<void>.delayed(_burstInterval);
          }
        }
        successfulRoutes += 1;
      } catch (error) {
        lastError = error;
      } finally {
        socket?.close();
      }
    }

    if (successfulRoutes == 0) {
      throw lastError ??
          SocketException('Failed to send magic packet to $cleanTarget:$safePort');
    }

    AppLogger.info(
      modulePath: 'features/tools/services',
      className: 'WolService',
      methodName: 'sendLocalMagicPacket',
      message: 'Sent Wake-on-LAN magic packet locally.',
      params: <String, Object?>{
        'target': '${destination.address}:$safePort',
        'bytes': packet.length,
        'count': safeCount,
        'routes': successfulRoutes,
      },
    );

    return WolSendResult(
      packetLength: packet.length,
      packetCount: safeCount,
      targetDisplay: '${destination.address}:$safePort',
      viaSshRelay: false,
    );
  }

  /// 通过已保存的 SSH 中继主机远程执行唤醒命令（优先复用活跃会话，否则短时建连执行后释放）
  static Future<WolSendResult> sendViaSshRelay({
    required WolDevice device,
    required SshHost relayHost,
    required TerminalRepository repository,
    required SaveTrustedHostKeyCallback onSaveTrustedHostKey,
    List<SshHost> allSshHosts = const <SshHost>[],
    HostKeyMismatchCallback? onHostKeyMismatch,
    ActiveSshClientLookup? lookupActiveClient,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    // 构造远端唤醒命令并建立或复用中继 SSH 连接（自动兼容跳板机穿透）
    final String command = buildSshRelayCommand(device);
    final SshConnectedBundle bundle = await SshClientConnector.connectHost(
      host: relayHost,
      allHosts: allSshHosts,
      repository: repository,
      onSaveTrustedHostKey: onSaveTrustedHostKey,
      onHostKeyMismatch: onHostKeyMismatch,
      lookupActiveClient: lookupActiveClient,
      reuseActiveClient: true,
      timeout: timeout,
    );

    // 执行远端命令并校验退出码，结束后释放本次新建连接
    try {
      final SshExecResult execResult = await RemoteSshExec.execOnClient(
        client: bundle.client,
        command: command,
        timeout: timeout,
      );
      final String combinedOutput = _extractOutputSnippet(
        execResult.stdoutText,
        execResult.stderrText,
      );
      if (execResult.exitCode != 0) {
        final String detail = combinedOutput.isNotEmpty
            ? combinedOutput
            : 'exit code ${execResult.exitCode}';
        throw StateError(detail);
      }

      AppLogger.info(
        modulePath: 'features/tools/services',
        className: 'WolService',
        methodName: 'sendViaSshRelay',
        message: 'Sent Wake-on-LAN via SSH relay host.',
        params: <String, Object?>{
          'relayHost': relayHost.host,
          'method': device.relayMethod.name,
          'reused': !bundle.ownsClient,
        },
      );

      return WolSendResult(
        packetLength: device.relayMethod == WolRelayMethod.autoTool ? 102 : 0,
        packetCount: device.packetCount,
        targetDisplay: relayHost.displayTitle,
        viaSshRelay: true,
        outputSnippet: combinedOutput,
      );
    } finally {
      bundle.closeOwned();
    }
  }

  /// 在唤醒后轮询探测目标主机指定 TCP 端口是否上线
  ///
  /// [relayHost] 非空且提供 [repository] 时，经由中继主机在远端内网探测；
  /// 否则由本机直接发起 TCP 握手探测。
  static Future<WolProbeResult> pollOnlineStatus({
    required String host,
    required int port,
    WolProbeCancellationToken? cancellationToken,
    Duration interval = const Duration(seconds: 2),
    Duration maxDuration = const Duration(seconds: 60),
    Duration perAttemptTimeout = const Duration(milliseconds: 1600),
    SshHost? relayHost,
    List<SshHost> allSshHosts = const <SshHost>[],
    TerminalRepository? repository,
    SaveTrustedHostKeyCallback? onSaveTrustedHostKey,
    HostKeyMismatchCallback? onHostKeyMismatch,
    ActiveSshClientLookup? lookupActiveClient,
    void Function(int attempt, int elapsedSeconds)? onAttempt,
  }) async {
    final WolProbeCancellationToken token =
        cancellationToken ?? WolProbeCancellationToken();
    final Stopwatch totalWatch = Stopwatch()..start();
    final String cleanHost = host.trim();
    final int safePort = port.clamp(1, 65535);
    int attempts = 0;

    // 若指定经 SSH 中继探测，预先建立单次连接在轮询期间复用，避免高频重复握手
    SshConnectedBundle? relayBundle;
    final bool useRelayProbe =
        relayHost != null &&
        repository != null &&
        onSaveTrustedHostKey != null;
    if (useRelayProbe) {
      try {
        relayBundle = await SshClientConnector.connectHost(
          host: relayHost,
          allHosts: allSshHosts,
          repository: repository,
          onSaveTrustedHostKey: onSaveTrustedHostKey,
          onHostKeyMismatch: onHostKeyMismatch,
          lookupActiveClient: lookupActiveClient,
          reuseActiveClient: true,
          isCancelled: () => token.isCancelled,
        );
      } catch (_) {
        // 中继连接失败时回退至本机直连探测
        relayBundle = null;
      }
    }

    try {
      while (!token.isCancelled && totalWatch.elapsed < maxDuration) {
        attempts += 1;
        final int elapsedSec = totalWatch.elapsed.inSeconds;
        onAttempt?.call(attempts, elapsedSec);

        if (relayBundle != null && !relayBundle.client.isClosed) {
          final int? relayLatencyMs = await _probeTcpViaSsh(
            bundle: relayBundle,
            host: cleanHost,
            port: safePort,
            timeout: perAttemptTimeout,
          );
          if (relayLatencyMs != null) {
            return WolProbeResult(
              online: true,
              attempts: attempts,
              elapsedSeconds: totalWatch.elapsed.inSeconds,
              latencyMs: relayLatencyMs,
            );
          }
        } else {
          final int? latencyMs = await _probeTcpLocal(
            host: cleanHost,
            port: safePort,
            timeout: perAttemptTimeout,
          );
          if (latencyMs != null) {
            return WolProbeResult(
              online: true,
              attempts: attempts,
              elapsedSeconds: totalWatch.elapsed.inSeconds,
              latencyMs: latencyMs,
            );
          }
        }

        if (token.isCancelled || totalWatch.elapsed >= maxDuration) {
          break;
        }

        // 分段等待以保证取消响应迅速
        const Duration step = Duration(milliseconds: 250);
        Duration waited = Duration.zero;
        while (!token.isCancelled && waited < interval) {
          await Future<void>.delayed(step);
          waited += step;
        }
      }
    } finally {
      relayBundle?.closeOwned();
    }

    return WolProbeResult(
      online: false,
      attempts: attempts,
      elapsedSeconds: totalWatch.elapsed.inSeconds,
      cancelled: token.isCancelled,
    );
  }

  /// 执行单次设备在线端口探测（不发送魔术包，不进行长轮询）
  ///
  /// 当 [relayHost] 非空且提供 [repository] 时，经由中继 SSH 主机（含跳板链）
  /// 在远端内网发起单次 TCP 转发探测，中继连接异常会直接抛出供调用方提示；
  /// 否则由本机直接发起 TCP 握手探测。
  static Future<WolProbeResult> probeOnlineOnce({
    required String host,
    required int port,
    WolProbeCancellationToken? cancellationToken,
    Duration timeout = const Duration(milliseconds: 2500),
    SshHost? relayHost,
    List<SshHost> allSshHosts = const <SshHost>[],
    TerminalRepository? repository,
    SaveTrustedHostKeyCallback? onSaveTrustedHostKey,
    HostKeyMismatchCallback? onHostKeyMismatch,
    ActiveSshClientLookup? lookupActiveClient,
  }) async {
    final WolProbeCancellationToken token =
        cancellationToken ?? WolProbeCancellationToken();
    final Stopwatch totalWatch = Stopwatch()..start();
    final String cleanHost = host.trim();
    final int safePort = port.clamp(1, 65535);
    final bool useRelayProbe =
        relayHost != null &&
        repository != null &&
        onSaveTrustedHostKey != null;

    // 1. 中继模式先建立或复用 SSH 连接，再由远端发起单次转发探测
    if (useRelayProbe) {
      final SshConnectedBundle relayBundle =
          await SshClientConnector.connectHost(
            host: relayHost,
            allHosts: allSshHosts,
            repository: repository,
            onSaveTrustedHostKey: onSaveTrustedHostKey,
            onHostKeyMismatch: onHostKeyMismatch,
            lookupActiveClient: lookupActiveClient,
            reuseActiveClient: true,
            isCancelled: () => token.isCancelled,
          );
      try {
        if (token.isCancelled) {
          return WolProbeResult(
            online: false,
            attempts: 0,
            elapsedSeconds: totalWatch.elapsed.inSeconds,
            cancelled: true,
          );
        }

        final int? relayLatencyMs = await _probeTcpViaSsh(
          bundle: relayBundle,
          host: cleanHost,
          port: safePort,
          timeout: timeout,
        );
        return WolProbeResult(
          online: relayLatencyMs != null && !token.isCancelled,
          attempts: 1,
          elapsedSeconds: totalWatch.elapsed.inSeconds,
          latencyMs: relayLatencyMs,
          cancelled: token.isCancelled,
        );
      } finally {
        relayBundle.closeOwned();
      }
    }

    // 2. 局域网模式由本机直接执行单次 TCP 握手探测
    final int? localLatencyMs = await _probeTcpLocal(
      host: cleanHost,
      port: safePort,
      timeout: timeout,
    );
    return WolProbeResult(
      online: localLatencyMs != null && !token.isCancelled,
      attempts: 1,
      elapsedSeconds: totalWatch.elapsed.inSeconds,
      latencyMs: localLatencyMs,
      cancelled: token.isCancelled,
    );
  }

  /// 解析目标地址为 IPv4（支持字面 IPv4 与域名 DNS 解析）
  static Future<InternetAddress> _resolveTargetIpv4(String rawTarget) async {
    final InternetAddress? direct = InternetAddress.tryParse(rawTarget);
    if (direct != null && direct.type == InternetAddressType.IPv4) {
      return direct;
    }

    final List<InternetAddress> resolved = await InternetAddress.lookup(
      rawTarget,
      type: InternetAddressType.IPv4,
    ).timeout(const Duration(seconds: 5));
    if (resolved.isEmpty) {
      throw SocketException('Unable to resolve IPv4 address for $rawTarget');
    }

    return resolved.first;
  }

  /// 本机发起单次 TCP 握手探测，成功返回往返延迟毫秒数，失败返回 `null`
  static Future<int?> _probeTcpLocal({
    required String host,
    required int port,
    required Duration timeout,
  }) async {
    final Stopwatch sw = Stopwatch()..start();
    try {
      final Socket socket = await Socket.connect(host, port, timeout: timeout);
      sw.stop();
      socket.destroy();
      return sw.elapsedMilliseconds;
    } catch (_) {
      return null;
    }
  }

  /// 通过已建立的 SSH 中继连接探测远端局域网目标 TCP 端口是否开放
  ///
  /// 优先使用 SSH 原生 `direct-tcpip`（`forwardLocal`）直接由远端内核发起 TCP 握手，
  /// 不依赖远端是否安装 GNU/BSD `nc` 或 `python3`（兼容 OpenWrt BusyBox）；若远端禁用
  /// 端口转发则回退至 Shell 命令探测。
  static Future<int?> _probeTcpViaSsh({
    required SshConnectedBundle bundle,
    required String host,
    required int port,
    required Duration timeout,
  }) async {
    final Stopwatch sw = Stopwatch()..start();
    try {
      final SSHForwardChannel channel = await bundle.client
          .forwardLocal(host, port)
          .timeout(timeout);
      sw.stop();
      // 必须使用 destroy 双向立即关闭探测通道，避免 close() 无限等待对端服务主动断开
      try {
        channel.destroy();
      } catch (_) {
        // 忽略关闭探测通道时的异常
      }
      return sw.elapsedMilliseconds;
    } catch (_) {
      // 远端未开放端口或禁用转发时尝试 Shell 回退探测
    }

    try {
      sw.reset();
      sw.start();
      final SshExecResult result = await RemoteSshExec.execOnClient(
        client: bundle.client,
        command: buildSshTcpProbeCommand(host: host, port: port),
        timeout: const Duration(seconds: 5),
      );
      sw.stop();
      if (result.exitCode == 0) {
        return sw.elapsedMilliseconds;
      }

      return null;
    } catch (_) {
      return null;
    }
  }

  /// 整理远端命令标准输出与标准错误，保留换行并限制最大展示长度
  static String _extractOutputSnippet(String stdoutText, String stderrText) {
    final String raw = stdoutText.trim().isNotEmpty
        ? stdoutText.trim()
        : stderrText.trim();
    if (raw.isEmpty) {
      return '';
    }

    final List<String> lines = raw
        .split(RegExp(r'\r?\n'))
        .map((String line) => line.trimRight())
        .where((String line) => line.trim().isNotEmpty)
        .toList();
    if (lines.isEmpty) {
      return '';
    }

    final String joined = lines.join('\n');
    const int maxChars = 2000;
    if (joined.length <= maxChars) {
      return joined;
    }

    return '${joined.substring(0, maxChars - 3)}...';
  }
}
