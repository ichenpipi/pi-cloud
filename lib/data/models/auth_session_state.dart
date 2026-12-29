/// 登录会话认证状态枚举
enum AuthSessionStatus {
  /// 尚未检测
  unknown,
  /// 正在查询 `/api/state`
  checking,
  /// 会话有效（`authentication_level >= 1`）
  authenticated,
  /// 未登录或会话已过期（`authentication_level == 0`）
  unauthenticated,
  /// 网络错误或门户不可达
  error,
}

/// 单个服务器分类绑定的登录会话状态快照
class AuthSessionState {
  /// 构造会话状态快照
  const AuthSessionState({
    required this.categoryId,
    required this.portalUrl,
    required this.status,
    required this.checkedAt,
    this.username = '',
    this.authenticationLevel = 0,
    this.errorMessage = '',
  });

  /// 创建“检测中”状态
  factory AuthSessionState.checking({
    required String categoryId,
    required String portalUrl,
  }) {
    return AuthSessionState(
      categoryId: categoryId,
      portalUrl: portalUrl,
      status: AuthSessionStatus.checking,
      checkedAt: DateTime.now(),
    );
  }

  /// 关联的分类 ID
  final String categoryId;

  /// 关联的登录门户地址
  final String portalUrl;

  /// 当前会话状态
  final AuthSessionStatus status;

  /// 最近一次检测时间
  final DateTime checkedAt;

  /// 已登录用户名（未登录为空字符串）
  final String username;

  /// 认证门户返回的认证级别（0 未认证，1 单因子，2 双因子）
  final int authenticationLevel;

  /// 异常时的简短错误说明
  final String errorMessage;

  /// 是否已通过认证
  bool get isAuthenticated {
    return status == AuthSessionStatus.authenticated;
  }
}
