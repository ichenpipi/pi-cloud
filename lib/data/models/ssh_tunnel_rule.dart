import 'json_field_reader.dart';

/// SSH 本地端口转发（隧道）规则模型
///
/// 描述将本机回环端口 `127.0.0.1:localPort` 经由指定 SSH 主机安全转发至
/// 远端 `remoteHost:remotePort` 的持久配置。
class SshTunnelRule {
  /// 构造端口转发规则
  const SshTunnelRule({
    required this.id,
    required this.hostId,
    required this.name,
    required this.localPort,
    this.remoteHost = '127.0.0.1',
    required this.remotePort,
    this.scheme = 'http',
    this.note = '',
  });

  /// 从 JSON 映射表反序列化规则
  factory SshTunnelRule.fromJson(Map<String, dynamic> json) {
    final String rawScheme = JsonFieldReader.optionalString(
      json,
      'scheme',
      fallback: 'http',
    );
    final String safeScheme = rawScheme == 'https' ? 'https' : 'http';

    return SshTunnelRule(
      id: JsonFieldReader.requireString(json, 'id', modelName: 'SshTunnelRule'),
      hostId: JsonFieldReader.requireString(
        json,
        'hostId',
        modelName: 'SshTunnelRule',
      ),
      name: JsonFieldReader.requireString(
        json,
        'name',
        modelName: 'SshTunnelRule',
      ),
      localPort: JsonFieldReader.requireInt(
        json,
        'localPort',
        modelName: 'SshTunnelRule',
      ),
      remoteHost: JsonFieldReader.optionalString(
        json,
        'remoteHost',
        fallback: '127.0.0.1',
      ),
      remotePort: JsonFieldReader.requireInt(
        json,
        'remotePort',
        modelName: 'SshTunnelRule',
      ),
      scheme: safeScheme,
      note: JsonFieldReader.optionalString(json, 'note'),
    );
  }

  /// 规则唯一标识
  final String id;

  /// 关联的 SSH 主机 ID
  final String hostId;

  /// 规则展示名称（如 `本地面板`、`数据库管理`）
  final String name;

  /// 手机本机回环监听端口（`1024..65535`）
  final int localPort;

  /// 远端目标主机（通常为 `127.0.0.1` 或内网 IP）
  final String remoteHost;

  /// 远端目标端口（`1..65535`）
  final int remotePort;

  /// 用于在工作台一键打开时的协议头（`http` 或 `https`）
  final String scheme;

  /// 备注说明
  final String note;

  /// 本地访问 URL
  String get localUrl => '$scheme://127.0.0.1:$localPort/';

  /// 简明转发方向摘要
  String get mappingSummary => '127.0.0.1:$localPort → $remoteHost:$remotePort';

  /// 序列化为 JSON 映射表
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'hostId': hostId,
      'name': name,
      'localPort': localPort,
      'remoteHost': remoteHost,
      'remotePort': remotePort,
      'scheme': scheme,
      'note': note,
    };
  }

  /// 返回修改指定字段后的副本
  SshTunnelRule copyWith({
    String? hostId,
    String? name,
    int? localPort,
    String? remoteHost,
    int? remotePort,
    String? scheme,
    String? note,
  }) {
    return SshTunnelRule(
      id: id,
      hostId: hostId ?? this.hostId,
      name: name ?? this.name,
      localPort: localPort ?? this.localPort,
      remoteHost: remoteHost ?? this.remoteHost,
      remotePort: remotePort ?? this.remotePort,
      scheme: scheme ?? this.scheme,
      note: note ?? this.note,
    );
  }
}
