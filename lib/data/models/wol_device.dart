import 'json_field_reader.dart';

/// 局域网唤醒执行模式枚举
enum WolMode {
  /// 手机本机直接发送 UDP 魔术包（适用于同局域网或广域网转发）
  localUdp,

  /// 通过已保存的 SSH 主机在远端执行唤醒发包（适用于跨网段与反向隧道）
  sshRelay,
}

/// SSH 中继唤醒下发方式枚举
enum WolRelayMethod {
  /// 自动探测远端可用发包工具（依次尝试 `etherwake`、`wakeonlan` 与 `python3`）
  autoTool,

  /// 执行用户自定义的远端脚本或命令模板
  customCommand,
}

/// 局域网唤醒（Wake-on-LAN）设备配置模型
///
/// 持久化至本地 `wol_devices_v1.json` 并参与统一配置包备份；
/// 可选 SecureON 密码仅独立保存在 Android Keystore 中，不写入普通 JSON。
class WolDevice {
  /// 构造局域网唤醒设备配置
  const WolDevice({
    required this.id,
    required this.name,
    required this.macAddress,
    this.mode = WolMode.localUdp,
    this.broadcastAddress = defaultBroadcastAddress,
    this.port = defaultPort,
    this.packetCount = defaultPacketCount,
    this.sshHostId,
    this.relayMethod = WolRelayMethod.autoTool,
    this.relayInterface = '',
    this.customCommand = '',
    this.probeHost = '',
    this.probePort,
    this.probeSshHostId,
    this.note = '',
    this.order = 0,
    this.lastWokenAtIso,
  });

  /// 从 JSON 映射表反序列化唤醒设备
  factory WolDevice.fromJson(Map<String, dynamic> json) {
    final String rawMode = JsonFieldReader.optionalString(
      json,
      'mode',
      fallback: WolMode.localUdp.name,
    );
    final WolMode parsedMode = rawMode == WolMode.sshRelay.name
        ? WolMode.sshRelay
        : WolMode.localUdp;

    final String rawRelayMethod = JsonFieldReader.optionalString(
      json,
      'relayMethod',
      fallback: WolRelayMethod.autoTool.name,
    );
    final WolRelayMethod parsedRelayMethod =
        rawRelayMethod == WolRelayMethod.customCommand.name
        ? WolRelayMethod.customCommand
        : WolRelayMethod.autoTool;

    final int parsedPort = JsonFieldReader.optionalInt(
      json,
      'port',
      fallback: defaultPort,
    ).clamp(1, 65535);
    final int parsedPacketCount = JsonFieldReader.optionalInt(
      json,
      'packetCount',
      fallback: defaultPacketCount,
    ).clamp(1, maxPacketCount);

    final int? rawProbePort = json['probePort'] is int
        ? json['probePort'] as int
        : null;
    final int? validProbePort =
        rawProbePort != null && rawProbePort >= 1 && rawProbePort <= 65535
        ? rawProbePort
        : null;

    final String rawBroadcast = JsonFieldReader.optionalString(
      json,
      'broadcastAddress',
      fallback: defaultBroadcastAddress,
    );

    return WolDevice(
      id: JsonFieldReader.requireString(json, 'id', modelName: 'WolDevice'),
      name: JsonFieldReader.requireString(json, 'name', modelName: 'WolDevice'),
      macAddress: JsonFieldReader.requireString(
        json,
        'macAddress',
        modelName: 'WolDevice',
      ),
      mode: parsedMode,
      broadcastAddress: rawBroadcast.isEmpty
          ? defaultBroadcastAddress
          : rawBroadcast,
      port: parsedPort,
      packetCount: parsedPacketCount,
      sshHostId: JsonFieldReader.nullableString(json, 'sshHostId'),
      relayMethod: parsedRelayMethod,
      relayInterface: JsonFieldReader.optionalString(json, 'relayInterface'),
      customCommand: JsonFieldReader.optionalString(json, 'customCommand'),
      probeHost: JsonFieldReader.optionalString(json, 'probeHost'),
      probePort: validProbePort,
      probeSshHostId: JsonFieldReader.nullableString(json, 'probeSshHostId'),
      note: JsonFieldReader.optionalString(json, 'note'),
      order: JsonFieldReader.optionalInt(json, 'order', fallback: 0),
      lastWokenAtIso: JsonFieldReader.nullableString(json, 'lastWokenAtIso'),
    );
  }

  /// 默认受限广播地址
  static const String defaultBroadcastAddress = '255.255.255.255';

  /// 默认 WoL UDP 端口
  static const int defaultPort = 9;

  /// 默认连续发送魔术包次数
  static const int defaultPacketCount = 3;

  /// 单次唤醒允许的最大连发次数
  static const int maxPacketCount = 5;

  /// 将任意常见格式的 MAC 地址规范化为大写冒号格式（`AA:BB:CC:DD:EE:FF`），非法时返回 `null`
  ///
  /// 兼容冒号、连字符、思科点分及无分隔符 12 位十六进制字符串。
  static String? normalizeMacAddress(String rawInput) {
    final String stripped = rawInput
        .trim()
        .replaceAll(RegExp(r'[\s:\-\.]'), '')
        .toUpperCase();
    if (stripped.length != 12 ||
        !RegExp(r'^[0-9A-F]{12}$').hasMatch(stripped)) {
      return null;
    }

    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < 12; i += 2) {
      if (i > 0) {
        buffer.write(':');
      }
      buffer.write(stripped.substring(i, i + 2));
    }
    return buffer.toString();
  }

  /// 将规范化或常见格式的 MAC 地址解析为 6 字节数组，非法时返回 `null`
  static List<int>? parseMacBytes(String rawInput) {
    final String? normalized = normalizeMacAddress(rawInput);
    if (normalized == null) {
      return null;
    }

    return normalized
        .split(':')
        .map((String hex) => int.parse(hex, radix: 16))
        .toList(growable: false);
  }

  /// 解析可选 SecureON 密码（支持 4 字节 IPv4 / 8 位十六进制或 6 字节 MAC / 12 位十六进制）
  ///
  /// 传入空串返回空列表，格式非法返回 `null`。
  static List<int>? parseSecureOnPassword(String rawInput) {
    final String trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      return const <int>[];
    }

    // 优先匹配 IPv4 风格的 4 段十进制密码（如 `192.168.1.10`）
    final List<String> dotParts = trimmed.split('.');
    if (dotParts.length == 4) {
      final List<int> ipv4Bytes = <int>[];
      bool validIpv4 = true;
      for (final String part in dotParts) {
        final int? value = int.tryParse(part);
        if (value == null || value < 0 || value > 255) {
          validIpv4 = false;
          break;
        }
        ipv4Bytes.add(value);
      }
      if (validIpv4) {
        return ipv4Bytes;
      }
    }

    // 其次匹配 4 字节（8 位）或 6 字节（12 位）十六进制密码
    final String hex = trimmed
        .replaceAll(RegExp(r'[\s:\-\.]'), '')
        .toUpperCase();
    if ((hex.length == 8 || hex.length == 12) &&
        RegExp(r'^[0-9A-F]+$').hasMatch(hex)) {
      final List<int> bytes = <int>[];
      for (int i = 0; i < hex.length; i += 2) {
        bytes.add(int.parse(hex.substring(i, i + 2), radix: 16));
      }
      return bytes;
    }

    return null;
  }

  /// 设备唯一标识
  final String id;

  /// 设备展示名称
  final String name;

  /// 规范化大写冒号格式 MAC 地址（如 `AA:BB:CC:DD:EE:FF`）
  final String macAddress;

  /// 唤醒执行模式
  final WolMode mode;

  /// 目标广播地址、IP 或域名（用于本机直发及部分中继模板）
  final String broadcastAddress;

  /// 目标 UDP 端口（`1..65535`，常用 `9` 或 `7`）
  final int port;

  /// 本机直发时单次连续发送的魔术包数量（`1..5`）
  final int packetCount;

  /// SSH 中继模式关联的 SSH 主机 ID
  final String? sshHostId;

  /// SSH 中继模式下的远端发包方式
  final WolRelayMethod relayMethod;

  /// SSH 中继自动工具模式下指定的出站网卡名（如 `br-lan`、`eth0`，可留空）
  final String relayInterface;

  /// SSH 中继自定义命令模式下的命令或脚本路径（支持 `{{mac}}`/`{{iface}}`/`{{broadcast}}`/`{{port}}`）
  final String customCommand;

  /// 可选的唤醒后在线探测主机地址（IP 或域名）
  final String probeHost;

  /// 可选的唤醒后在线探测 TCP 端口（`1..65535`）
  final int? probePort;

  /// 可选的独立在线探测中继 SSH 主机 ID；为空时默认跟随唤醒模式
  final String? probeSshHostId;

  /// 可选备注说明
  final String note;

  /// 列表展示顺序索引
  final int order;

  /// 最近一次触发唤醒的 UTC ISO-8601 时间戳（仅本地记录，不导出至跨设备配置包）
  final String? lastWokenAtIso;

  /// 是否已配置有效的唤醒后在线探测目标
  bool get hasProbeTarget =>
      probeHost.trim().isNotEmpty &&
      probePort != null &&
      probePort! >= 1 &&
      probePort! <= 65535;

  /// 解析最近一次唤醒的本地时间对象，缺失或格式非法时返回 `null`
  DateTime? get lastWokenAt {
    final String? raw = lastWokenAtIso;
    if (raw == null || raw.isEmpty) {
      return null;
    }

    return DateTime.tryParse(raw)?.toLocal();
  }

  /// 序列化为 JSON 映射表（[includeLocalRuntime] 为 `false` 时剥离本机最近唤醒时间）
  Map<String, dynamic> toJson({bool includeLocalRuntime = true}) {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'macAddress': macAddress,
      'mode': mode.name,
      'broadcastAddress': broadcastAddress,
      'port': port,
      'packetCount': packetCount,
      if (sshHostId != null && sshHostId!.isNotEmpty) 'sshHostId': sshHostId,
      'relayMethod': relayMethod.name,
      if (relayInterface.isNotEmpty) 'relayInterface': relayInterface,
      if (customCommand.isNotEmpty) 'customCommand': customCommand,
      if (probeHost.isNotEmpty) 'probeHost': probeHost,
      if (probePort != null) 'probePort': probePort,
      if (probeSshHostId != null && probeSshHostId!.isNotEmpty)
        'probeSshHostId': probeSshHostId,
      if (note.isNotEmpty) 'note': note,
      'order': order,
      if (includeLocalRuntime &&
          lastWokenAtIso != null &&
          lastWokenAtIso!.isNotEmpty)
        'lastWokenAtIso': lastWokenAtIso,
    };
  }

  /// 返回修改指定字段后的副本
  WolDevice copyWith({
    String? id,
    String? name,
    String? macAddress,
    WolMode? mode,
    String? broadcastAddress,
    int? port,
    int? packetCount,
    String? sshHostId,
    bool clearSshHostId = false,
    WolRelayMethod? relayMethod,
    String? relayInterface,
    String? customCommand,
    String? probeHost,
    int? probePort,
    bool clearProbePort = false,
    String? probeSshHostId,
    bool clearProbeSshHostId = false,
    String? note,
    int? order,
    String? lastWokenAtIso,
    bool clearLastWokenAt = false,
  }) {
    return WolDevice(
      id: id ?? this.id,
      name: name ?? this.name,
      macAddress: macAddress ?? this.macAddress,
      mode: mode ?? this.mode,
      broadcastAddress: broadcastAddress ?? this.broadcastAddress,
      port: port ?? this.port,
      packetCount: packetCount ?? this.packetCount,
      sshHostId: clearSshHostId ? null : (sshHostId ?? this.sshHostId),
      relayMethod: relayMethod ?? this.relayMethod,
      relayInterface: relayInterface ?? this.relayInterface,
      customCommand: customCommand ?? this.customCommand,
      probeHost: probeHost ?? this.probeHost,
      probePort: clearProbePort ? null : (probePort ?? this.probePort),
      probeSshHostId: clearProbeSshHostId
          ? null
          : (probeSshHostId ?? this.probeSshHostId),
      note: note ?? this.note,
      order: order ?? this.order,
      lastWokenAtIso: clearLastWokenAt
          ? null
          : (lastWokenAtIso ?? this.lastWokenAtIso),
    );
  }
}
