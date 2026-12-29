import 'json_field_reader.dart';

/// 服务打开方式枚举
enum ServiceOpenMode {
  /// 在应用内置多标签工作台中打开
  inApp,
  /// 调用系统外部浏览器打开
  externalBrowser,
}

/// 单个服务器托管服务条目模型
///
/// 描述服务 URL、所属分类、图标标识及打开偏好。
class ServiceItem {
  /// 构造服务条目实例
  const ServiceItem({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.url,
    required this.order,
    this.note = '',
    this.iconKey = 'public',
    this.pinned = false,
    this.openMode = ServiceOpenMode.inApp,
    this.preferDesktopMode = false,
  });

  /// 从 JSON 映射表反序列化服务条目
  factory ServiceItem.fromJson(Map<String, dynamic> json) {
    final String rawMode = JsonFieldReader.optionalString(
      json,
      'openMode',
      fallback: 'inApp',
    );
    final ServiceOpenMode parsedMode;
    if (rawMode == 'externalBrowser') {
      parsedMode = ServiceOpenMode.externalBrowser;
    } else {
      parsedMode = ServiceOpenMode.inApp;
    }

    return ServiceItem(
      id: JsonFieldReader.requireString(json, 'id', modelName: 'ServiceItem'),
      categoryId: JsonFieldReader.requireString(
        json,
        'categoryId',
        modelName: 'ServiceItem',
      ),
      name: JsonFieldReader.requireString(
        json,
        'name',
        modelName: 'ServiceItem',
      ),
      url: JsonFieldReader.requireString(json, 'url', modelName: 'ServiceItem'),
      order: JsonFieldReader.requireInt(
        json,
        'order',
        modelName: 'ServiceItem',
      ),
      note: JsonFieldReader.optionalString(json, 'note'),
      iconKey: JsonFieldReader.optionalString(
        json,
        'iconKey',
        fallback: 'public',
      ),
      pinned: JsonFieldReader.optionalBool(json, 'pinned', fallback: false),
      openMode: parsedMode,
      preferDesktopMode: JsonFieldReader.optionalBool(
        json,
        'preferDesktopMode',
        fallback: false,
      ),
    );
  }

  /// 服务唯一标识
  final String id;

  /// 所属分类 ID
  final String categoryId;

  /// 服务展示名称
  final String name;

  /// 服务完整访问地址（仅允许 `http` 或 `https`）
  final String url;

  /// 分类内展示顺序（升序排列）
  final int order;

  /// 服务备注说明
  final String note;

  /// 预设图标键名（如 `shield`、`monitor`、`cloud`、`speed`）
  final String iconKey;

  /// 是否置顶收藏（同时参与 Android 桌面长按快捷方式同步）
  final bool pinned;

  /// 点击服务卡片时的默认打开方式
  final ServiceOpenMode openMode;

  /// 在内置工作台打开时是否默认启用桌面版模式
  final bool preferDesktopMode;

  /// 提取用于列表展示的域名与路径摘要
  String get displayHost {
    final Uri? parsed = Uri.tryParse(url);
    if (parsed == null || parsed.host.isEmpty) {
      return url;
    }

    final bool hasMeaningfulPath = parsed.path.isNotEmpty && parsed.path != '/';
    if (hasMeaningfulPath) {
      return '${parsed.host}${parsed.path}';
    }

    return parsed.host;
  }

  /// 序列化为 JSON 映射表
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'categoryId': categoryId,
      'name': name,
      'url': url,
      'order': order,
      'note': note,
      'iconKey': iconKey,
      'pinned': pinned,
      'openMode': openMode.name,
      'preferDesktopMode': preferDesktopMode,
    };
  }

  /// 返回修改指定字段后的副本
  ServiceItem copyWith({
    String? id,
    String? categoryId,
    String? name,
    String? url,
    int? order,
    String? note,
    String? iconKey,
    bool? pinned,
    ServiceOpenMode? openMode,
    bool? preferDesktopMode,
  }) {
    return ServiceItem(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      name: name ?? this.name,
      url: url ?? this.url,
      order: order ?? this.order,
      note: note ?? this.note,
      iconKey: iconKey ?? this.iconKey,
      pinned: pinned ?? this.pinned,
      openMode: openMode ?? this.openMode,
      preferDesktopMode: preferDesktopMode ?? this.preferDesktopMode,
    );
  }
}
