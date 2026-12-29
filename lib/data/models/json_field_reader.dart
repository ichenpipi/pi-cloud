/// 模型 JSON 反序列化字段类型校验工具
///
/// 在解析持久化或外部导入 JSON 映射表时替代裸 `as` 强转，
/// 遇到缺失或类型不匹配的必填字段时统一抛出带字段名的 [FormatException]。
final class JsonFieldReader {
  /// 禁止实例化
  JsonFieldReader._();

  /// 读取必填字符串字段；缺失或类型不为 [String] 时抛出 [FormatException]
  static String requireString(
    Map<String, dynamic> json,
    String key, {
    required String modelName,
  }) {
    final Object? value = json[key];
    if (value is! String) {
      throw FormatException(
        'Invalid or missing string field "$key" in $modelName',
      );
    }

    return value;
  }

  /// 读取必填整数字段；缺失或类型不为 [int] 时抛出 [FormatException]
  static int requireInt(
    Map<String, dynamic> json,
    String key, {
    required String modelName,
  }) {
    final Object? value = json[key];
    if (value is! int) {
      throw FormatException(
        'Invalid or missing integer field "$key" in $modelName',
      );
    }

    return value;
  }

  /// 读取可选字符串字段，缺失或非字符串时返回默认值
  static String optionalString(
    Map<String, dynamic> json,
    String key, {
    String fallback = '',
  }) {
    final Object? value = json[key];
    if (value is String) {
      return value;
    }

    return fallback;
  }

  /// 读取可空字符串字段，非字符串或空值返回 `null`
  static String? nullableString(Map<String, dynamic> json, String key) {
    final Object? value = json[key];
    if (value is String) {
      return value;
    }

    return null;
  }

  /// 读取可选整数字段，缺失或非整数时返回默认值
  static int optionalInt(
    Map<String, dynamic> json,
    String key, {
    required int fallback,
  }) {
    final Object? value = json[key];
    if (value is int) {
      return value;
    }

    return fallback;
  }

  /// 读取可选布尔字段，缺失或非布尔值时返回默认值
  static bool optionalBool(
    Map<String, dynamic> json,
    String key, {
    required bool fallback,
  }) {
    final Object? value = json[key];
    if (value is bool) {
      return value;
    }

    return fallback;
  }
}
