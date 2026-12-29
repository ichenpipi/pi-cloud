/// 服务连通性探测状态枚举
enum ProbeHealthStatus {
  /// 尚未探测
  unknown,
  /// 正在探测中
  probing,
  /// 服务直接返回 2xx 成功响应
  online,
  /// 服务在线但要求通过认证门户或面板鉴权（如 302 跳转至 Authelia、401/403）
  authRequired,
  /// 服务返回 4xx/5xx 或网络超时、DNS/TLS 异常
  error,
}

/// TLS 证书健康级别枚举
enum CertificateHealthStatus {
  /// 非 HTTPS 或未取得证书
  none,
  /// 证书剩余有效期不少于 14 天
  valid,
  /// 证书剩余有效期不足 14 天（提前续期预警）
  expiringSoon,
  /// 证书已过期或 TLS 握手校验失败
  expiredOrInvalid,
}

/// 单条服务的连通性与 TLS 证书探测结果
class ProbeResult {
  /// 构造服务探测结果
  const ProbeResult({
    required this.serviceId,
    required this.healthStatus,
    required this.checkedAt,
    this.httpStatusCode,
    this.latencyMs,
    this.certificateStatus = CertificateHealthStatus.none,
    this.certificateDaysRemaining,
    this.certificateExpiresAt,
    this.detailMessage = '',
  });

  /// 创建“探测中”占位状态
  factory ProbeResult.probing(String serviceId) {
    return ProbeResult(
      serviceId: serviceId,
      healthStatus: ProbeHealthStatus.probing,
      checkedAt: DateTime.now(),
    );
  }

  /// 证书续期预警阈值（天），与服务器常规自检保持一致
  static const int certificateWarningDays = 14;

  /// 对应的服务 ID
  final String serviceId;

  /// HTTP 连通性状态
  final ProbeHealthStatus healthStatus;

  /// 本次探测完成时间
  final DateTime checkedAt;

  /// HTTP 响应状态码（网络异常时为空）
  final int? httpStatusCode;

  /// 请求响应耗时（毫秒）
  final int? latencyMs;

  /// TLS 证书状态
  final CertificateHealthStatus certificateStatus;

  /// TLS 证书剩余有效天数（可为负数表示已过期）
  final int? certificateDaysRemaining;

  /// TLS 证书到期时间
  final DateTime? certificateExpiresAt;

  /// 状态补充说明（如错误原因或重定向目标）
  final String detailMessage;

  /// 根据证书到期时间与当前参考时间计算证书健康级别
  static CertificateHealthStatus evaluateCertificateStatus({
    required DateTime expiresAt,
    required DateTime now,
  }) {
    final int remainingDays = expiresAt.difference(now).inDays;
    if (remainingDays <= 0) {
      return CertificateHealthStatus.expiredOrInvalid;
    }

    if (remainingDays < certificateWarningDays) {
      return CertificateHealthStatus.expiringSoon;
    }

    return CertificateHealthStatus.valid;
  }
}
