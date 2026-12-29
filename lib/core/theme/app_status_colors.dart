import 'package:material_ui/material_ui.dart';

/// 应用全局语义状态色常量
///
/// 独立定义于 `core` 层供基础组件与主题配置共同引用，避免底层通用组件反向依赖 `app/theme.dart`。
final class AppStatusColors {
  /// 禁止实例化
  AppStatusColors._();

  /// 正常在线状态色
  static const Color online = Color(0xFF16A34A);

  /// 需登录或待鉴权状态色
  static const Color authRequired = Color(0xFF2563EB);

  /// 预警状态色（如 TLS 证书不足 14 天、资源高负载）
  static const Color warning = Color(0xFFD97706);

  /// 异常错误状态色
  static const Color error = Color(0xFFDC2626);

  /// 中性未知状态色
  static const Color neutral = Color(0xFF64748B);
}
