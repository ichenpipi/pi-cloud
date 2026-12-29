import 'json_field_reader.dart';

/// 服务器分类模型
///
/// 用于按业务或主机分组管理服务入口，并可绑定对应的登录门户地址。
class ServerCategory {
  /// 构造服务器分类实例
  const ServerCategory({
    required this.id,
    required this.name,
    required this.badge,
    required this.colorValue,
    required this.order,
    this.authPortalUrl,
    this.note = '',
    this.collapsed = false,
  });

  /// 从 JSON 映射表反序列化分类对象
  factory ServerCategory.fromJson(Map<String, dynamic> json) {
    final String? rawAuthUrl = JsonFieldReader.nullableString(
      json,
      'authPortalUrl',
    );
    final String? normalizedAuthUrl =
        (rawAuthUrl == null || rawAuthUrl.trim().isEmpty)
            ? null
            : rawAuthUrl.trim();

    return ServerCategory(
      id: JsonFieldReader.requireString(json, 'id', modelName: 'ServerCategory'),
      name: JsonFieldReader.requireString(
        json,
        'name',
        modelName: 'ServerCategory',
      ),
      badge: JsonFieldReader.requireString(
        json,
        'badge',
        modelName: 'ServerCategory',
      ),
      colorValue: JsonFieldReader.requireInt(
        json,
        'colorValue',
        modelName: 'ServerCategory',
      ),
      order: JsonFieldReader.requireInt(
        json,
        'order',
        modelName: 'ServerCategory',
      ),
      authPortalUrl: normalizedAuthUrl,
      note: JsonFieldReader.optionalString(json, 'note'),
      collapsed: JsonFieldReader.optionalBool(
        json,
        'collapsed',
        fallback: false,
      ),
    );
  }

  /// 分类唯一标识
  final String id;

  /// 分类展示名称（如“主力服务器”）
  final String name;

  /// 简短徽章文字（如 `PROD`、`DEV`、`APP`）
  final String badge;

  /// 分类主题色 ARGB 整数值
  final int colorValue;

  /// 分类展示顺序（升序排列）
  final int order;

  /// 可选的登录门户 URL（如 `https://auth.example.com/`）
  final String? authPortalUrl;

  /// 分类说明或服务器备注
  final String note;

  /// 在服务列表中是否处于折叠状态
  final bool collapsed;

  /// 序列化为 JSON 映射表
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'badge': badge,
      'colorValue': colorValue,
      'order': order,
      'authPortalUrl': authPortalUrl,
      'note': note,
      'collapsed': collapsed,
    };
  }

  /// 返回修改指定字段后的副本
  ///
  /// [clearAuthPortalUrl] 为 `true` 时显式清空认证门户绑定。
  ServerCategory copyWith({
    String? id,
    String? name,
    String? badge,
    int? colorValue,
    int? order,
    String? authPortalUrl,
    bool clearAuthPortalUrl = false,
    String? note,
    bool? collapsed,
  }) {
    final String? resolvedAuthUrl;
    if (clearAuthPortalUrl) {
      resolvedAuthUrl = null;
    } else if (authPortalUrl != null) {
      resolvedAuthUrl = authPortalUrl;
    } else {
      resolvedAuthUrl = this.authPortalUrl;
    }

    return ServerCategory(
      id: id ?? this.id,
      name: name ?? this.name,
      badge: badge ?? this.badge,
      colorValue: colorValue ?? this.colorValue,
      order: order ?? this.order,
      authPortalUrl: resolvedAuthUrl,
      note: note ?? this.note,
      collapsed: collapsed ?? this.collapsed,
    );
  }
}
