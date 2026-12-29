import 'dart:math';

/// 业务持久化实体唯一标识生成器
///
/// 使用加密安全随机源生成标准 RFC 4122 UUID v4（小写连字符格式），
/// 用于服务分类、服务项、已登记域名、SSH 主机、常用指令、端口转发、自定义在线工具
/// 与局域网唤醒设备等跨模块引用实体。
final class IdGenerator {
  /// 禁止实例化
  IdGenerator._();

  /// 加密安全随机源
  static final Random _secureRandom = Random.secure();

  /// 十六进制小写字符表
  static const String _hexDigits = '0123456789abcdef';

  /// 标准小写 RFC 4122 UUID v4 正则表达式
  static final RegExp uuidV4Pattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  /// 生成一个标准 RFC 4122 UUID v4 字符串（如 `550e8400-e29b-41d4-a716-446655440000`）
  static String uuidV4() {
    final List<int> bytes = List<int>.generate(
      16,
      (int _) => _secureRandom.nextInt(256),
      growable: false,
    );

    // 按 RFC 4122 第 4.4 节写入版本号（4）与变体位（10xx）
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;

    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < 16; i += 1) {
      if (i == 4 || i == 6 || i == 8 || i == 10) {
        buffer.write('-');
      }
      final int value = bytes[i];
      buffer.write(_hexDigits[(value >> 4) & 0x0f]);
      buffer.write(_hexDigits[value & 0x0f]);
    }
    return buffer.toString();
  }

  /// 判断给定字符串是否符合标准小写 UUID v4 格式
  static bool isUuidV4(String value) {
    return uuidV4Pattern.hasMatch(value);
  }
}
