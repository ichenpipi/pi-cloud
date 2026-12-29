import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../data/models/probe_result.dart';

/// 测活耗时与 TLS 证书到期标签行
class ProbeBadgesRow extends StatelessWidget {
  /// 构造探测标签行
  const ProbeBadgesRow({super.key, required this.result});

  /// 单条探测结果
  final ProbeResult result;

  @override
  Widget build(BuildContext context) {
    final Color statusColor;
    final String statusText;

    if (result.healthStatus == ProbeHealthStatus.probing) {
      statusColor = AppTheme.statusNeutral;
      statusText = context.l10n.probeStatusChecking;
    } else if (result.healthStatus == ProbeHealthStatus.online) {
      statusColor = AppTheme.statusOnline;
      statusText = result.latencyMs != null
          ? context.l10n.probeStatusOkLatency(result.latencyMs!)
          : context.l10n.probeStatusOk;
    } else if (result.healthStatus == ProbeHealthStatus.authRequired) {
      statusColor = AppTheme.statusAuthRequired;
      statusText = result.latencyMs != null
          ? context.l10n.probeStatusAuthLatency(result.latencyMs!)
          : context.l10n.probeStatusAuth;
    } else if (result.healthStatus == ProbeHealthStatus.error) {
      statusColor = AppTheme.statusError;
      statusText = result.httpStatusCode != null
          ? 'HTTP ${result.httpStatusCode}'
          : result.detailMessage;
    } else {
      statusColor = AppTheme.statusNeutral;
      statusText = context.l10n.probeStatusUnchecked;
    }

    Widget? certBadge;
    if (result.certificateStatus != CertificateHealthStatus.none) {
      final Color certColor;
      final String certText;

      if (result.certificateStatus == CertificateHealthStatus.valid) {
        certColor = AppTheme.statusOnline;
        certText = context.l10n.probeCertDays(
          result.certificateDaysRemaining ?? 0,
        );
      } else if (result.certificateStatus ==
          CertificateHealthStatus.expiringSoon) {
        certColor = AppTheme.statusWarning;
        certText = context.l10n.probeCertExpiringDays(
          result.certificateDaysRemaining ?? 0,
        );
      } else {
        certColor = AppTheme.statusError;
        certText = context.l10n.probeCertError;
      }

      certBadge = _MiniStatusPill(color: certColor, text: certText);
    }

    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: <Widget>[
        _MiniStatusPill(color: statusColor, text: statusText),
        ?certBadge,
      ],
    );
  }
}

/// 紧凑型状态胶囊组件
class _MiniStatusPill extends StatelessWidget {
  /// 构造状态胶囊
  const _MiniStatusPill({required this.color, required this.text});

  /// 状态色
  final Color color;

  /// 状态文字
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
