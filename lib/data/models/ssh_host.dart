import 'json_field_reader.dart';

/// SSH 主机认证方式枚举
enum SshAuthType {
  /// 用户名密码认证
  password,

  /// OpenSSH 私钥（可选私钥口令）认证
  privateKey,
}

/// SSH 主机配置模型（不含任何明文密码或私钥）
///
/// 持久化到本地普通 JSON 存储中；敏感凭据按 [id] 独立保存在 Android Keystore。
class SshHost {
  /// 构造 SSH 主机配置
  const SshHost({
    required this.id,
    required this.name,
    required this.badge,
    required this.colorValue,
    required this.host,
    this.port = 22,
    required this.username,
    this.authType = SshAuthType.password,
    this.note = '',
    this.order = 0,
    this.jumpHostId,
    this.trustedHostKeyType,
    this.trustedFingerprint,
  });

  /// 从 JSON 映射表反序列化主机配置
  factory SshHost.fromJson(Map<String, dynamic> json) {
    final String rawAuth = JsonFieldReader.optionalString(
      json,
      'authType',
      fallback: 'password',
    );
    final SshAuthType parsedAuth = rawAuth == 'privateKey'
        ? SshAuthType.privateKey
        : SshAuthType.password;

    return SshHost(
      id: JsonFieldReader.requireString(json, 'id', modelName: 'SshHost'),
      name: JsonFieldReader.requireString(json, 'name', modelName: 'SshHost'),
      badge: JsonFieldReader.optionalString(json, 'badge', fallback: 'SSH'),
      colorValue: JsonFieldReader.optionalInt(
        json,
        'colorValue',
        fallback: 0xFF0F766E,
      ),
      host: JsonFieldReader.requireString(json, 'host', modelName: 'SshHost'),
      port: JsonFieldReader.optionalInt(json, 'port', fallback: 22),
      username: JsonFieldReader.requireString(
        json,
        'username',
        modelName: 'SshHost',
      ),
      authType: parsedAuth,
      note: JsonFieldReader.optionalString(json, 'note'),
      order: JsonFieldReader.optionalInt(json, 'order', fallback: 0),
      jumpHostId: JsonFieldReader.nullableString(json, 'jumpHostId'),
      trustedHostKeyType: JsonFieldReader.nullableString(
        json,
        'trustedHostKeyType',
      ),
      trustedFingerprint: JsonFieldReader.nullableString(
        json,
        'trustedFingerprint',
      ),
    );
  }

  /// 主机唯一标识
  final String id;

  /// 主机展示别名
  final String name;

  /// 简短徽章文字（如 `WEB`、`DB`、`PROD`）
  final String badge;

  /// 主题标识色 ARGB 值
  final int colorValue;

  /// 主机域名或 IP 地址
  final String host;

  /// SSH 端口号（默认 `22`）
  final int port;

  /// SSH 登录用户名
  final String username;

  /// 默认认证方式
  final SshAuthType authType;

  /// 备注说明
  final String note;

  /// 列表排列序号
  final int order;

  /// 可选上游跳板 SSH 主机标识（ProxyJump，支持多跳链式穿透）
  final String? jumpHostId;

  /// 已信任的服务端主机公钥算法类型（TOFU）
  final String? trustedHostKeyType;

  /// 已信任的服务端主机公钥 SHA-256 指纹（TOFU）
  final String? trustedFingerprint;

  /// 是否配置了上游跳板 SSH 主机
  bool get hasJumpHost => jumpHostId != null && jumpHostId!.isNotEmpty;

  /// 用于展示的连接目标摘要（`user@host:port`）
  String get connectionSummary {
    if (port == 22) {
      return '$username@$host';
    }

    return '$username@$host:$port';
  }

  /// 用于顶栏、会话抽屉与关联提示的统一展示标题
  String get displayTitle => name;

  /// 序列化为 JSON 映射表
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'badge': badge,
      'colorValue': colorValue,
      'host': host,
      'port': port,
      'username': username,
      'authType': authType.name,
      'note': note,
      'order': order,
      if (jumpHostId != null && jumpHostId!.isNotEmpty)
        'jumpHostId': jumpHostId,
      'trustedHostKeyType': trustedHostKeyType,
      'trustedFingerprint': trustedFingerprint,
    };
  }

  /// 返回修改指定字段后的副本
  SshHost copyWith({
    String? id,
    String? name,
    String? badge,
    int? colorValue,
    String? host,
    int? port,
    String? username,
    SshAuthType? authType,
    String? note,
    int? order,
    String? jumpHostId,
    bool clearJumpHostId = false,
    String? trustedHostKeyType,
    String? trustedFingerprint,
    bool clearTrustedHostKey = false,
  }) {
    return SshHost(
      id: id ?? this.id,
      name: name ?? this.name,
      badge: badge ?? this.badge,
      colorValue: colorValue ?? this.colorValue,
      host: host ?? this.host,
      port: port ?? this.port,
      username: username ?? this.username,
      authType: authType ?? this.authType,
      note: note ?? this.note,
      order: order ?? this.order,
      jumpHostId: clearJumpHostId ? null : (jumpHostId ?? this.jumpHostId),
      trustedHostKeyType: clearTrustedHostKey
          ? null
          : (trustedHostKeyType ?? this.trustedHostKeyType),
      trustedFingerprint: clearTrustedHostKey
          ? null
          : (trustedFingerprint ?? this.trustedFingerprint),
    );
  }

  /// 首次初始化时预置的默认 SSH 主机列表（默认为空，按需通过统一配置 JSON 导入）
  static List<SshHost> defaultPresets() {
    return const <SshHost>[];
  }
}

/// 存储在系统 Keystore 中的单台 SSH 主机敏感凭据
///
/// 仅在加密安全存储与内存中短时流转，禁止写入普通配置或日志。
class SshHostCredential {
  /// 构造 SSH 主机凭据
  const SshHostCredential({
    this.password = '',
    this.privateKeyPem = '',
    this.passphrase = '',
  });

  /// 从 JSON 映射表反序列化凭据
  factory SshHostCredential.fromJson(Map<String, dynamic> json) {
    return SshHostCredential(
      password: (json['password'] as String?) ?? '',
      privateKeyPem: (json['privateKeyPem'] as String?) ?? '',
      passphrase: (json['passphrase'] as String?) ?? '',
    );
  }

  /// 密码认证使用的登录密码
  final String password;

  /// 私钥认证使用的 PEM / OpenSSH 私钥全文
  final String privateKeyPem;

  /// 加密私钥的可选保护口令
  final String passphrase;

  /// 判断凭据是否已包含非空密码
  bool get hasPassword => password.isNotEmpty;

  /// 判断凭据是否已包含非空私钥内容
  bool get hasPrivateKey => privateKeyPem.trim().isNotEmpty;

  /// 序列化为 JSON 映射表（仅用于写入 Keystore）
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'password': password,
      'privateKeyPem': privateKeyPem,
      'passphrase': passphrase,
    };
  }
}
