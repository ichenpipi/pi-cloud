import 'dart:io';

import '../../../core/l10n/app_l10n.dart';
import '../../../core/utils/format_utils.dart';
import '../../../data/network/online_tool_urls.dart';

/// TLS 证书检查详情
class TlsCertificateDetails {
  /// 构造 TLS 证书详情
  const TlsCertificateDetails({
    required this.host,
    required this.port,
    required this.subject,
    required this.issuer,
    required this.startValidity,
    required this.endValidity,
    required this.daysRemaining,
    required this.sha1Hex,
    required this.protocol,
    required this.handshakeMs,
    required this.trustedBySystem,
  });

  /// 检查目标域名
  final String host;

  /// 检查目标端口
  final int port;

  /// 证书主体（Subject）
  final String subject;

  /// 颁发机构（Issuer）
  final String issuer;

  /// 证书生效时间
  final DateTime startValidity;

  /// 证书过期时间
  final DateTime endValidity;

  /// 距离过期的剩余天数（可为负值表示已过期）
  final int daysRemaining;

  /// 证书 SHA-1 摘要（冒号分隔十六进制）
  final String sha1Hex;

  /// 协商使用的应用协议（若无则为 `TLS`）
  final String protocol;

  /// TLS 握手耗时（毫秒）
  final int handshakeMs;

  /// 系统根证书链是否直接信任该证书
  final bool trustedBySystem;
}

/// HTTPS / TLS 服务端证书探测与详情解析服务
final class TlsInspectService {
  /// 禁止实例化
  TlsInspectService._();

  /// 探测目标域名端口的对端 TLS 证书详情
  static Future<TlsCertificateDetails> inspectTlsCertificate({
    required String host,
    int port = 443,
    Duration timeout = const Duration(seconds: 6),
  }) async {
    final String normalizedHost = OnlineToolUrls.normalizeHostInput(host);
    if (normalizedHost.isEmpty || port < 1 || port > 65535) {
      throw FormatException(AppL10n.current.toolsInvalidDomainPort);
    }

    bool trustedBySystem = true;
    final Stopwatch sw = Stopwatch()..start();
    final SecureSocket socket = await SecureSocket.connect(
      normalizedHost,
      port,
      timeout: timeout,
      onBadCertificate: (X509Certificate _) {
        trustedBySystem = false;
        return true;
      },
    );
    sw.stop();

    try {
      final X509Certificate? cert = socket.peerCertificate;
      if (cert == null) {
        throw StateError(AppL10n.current.toolsNoTlsCert);
      }

      final DateTime now = DateTime.now();
      final int daysRemaining = FormatUtils.computeDaysUntilExpiry(
        cert.endValidity,
        now: now,
      );
      final String sha1Hex = cert.sha1
          .map((int byte) => byte.toRadixString(16).padLeft(2, '0').toUpperCase())
          .join(':');

      return TlsCertificateDetails(
        host: normalizedHost,
        port: port,
        subject: cert.subject,
        issuer: cert.issuer,
        startValidity: cert.startValidity,
        endValidity: cert.endValidity,
        daysRemaining: daysRemaining,
        sha1Hex: sha1Hex,
        protocol: socket.selectedProtocol ?? 'TLS',
        handshakeMs: sw.elapsedMilliseconds,
        trustedBySystem: trustedBySystem,
      );
    } finally {
      socket.destroy();
    }
  }
}
