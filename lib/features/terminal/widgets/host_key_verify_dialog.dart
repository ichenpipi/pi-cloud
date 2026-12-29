import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../data/models/ssh_host.dart';

/// 主机公钥指纹发生变更时弹出安全警示并等待用户人工确认
///
/// 返回 `true` 表示用户显式信任新指纹并继续连接，返回 `false` 表示中止连接。
Future<bool> showHostKeyMismatchDialog({
  required BuildContext context,
  required SshHost host,
  required String keyType,
  required String receivedFingerprint,
  required String previousFingerprint,
}) async {
  final bool? accepted = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        title: Row(
          children: <Widget>[
            const Icon(Icons.warning_amber_rounded, color: AppTheme.statusError),
            const SizedBox(width: 8),
            Expanded(
              child: Text(dialogContext.l10n.sshHostFingerprintChangedTitle),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                dialogContext.l10n.sshHostFingerprintChangedDesc(
                  host.name,
                  host.host,
                  host.port,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                dialogContext.l10n.sshHostKeyType(keyType),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                dialogContext.l10n.sshHostPreviousFingerprint,
                style: const TextStyle(fontSize: 12),
              ),
              SelectableText(
                previousFingerprint,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
              ),
              const SizedBox(height: 6),
              Text(
                dialogContext.l10n.sshHostReceivedFingerprint,
                style: const TextStyle(fontSize: 12),
              ),
              SelectableText(
                receivedFingerprint,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  color: AppTheme.statusError,
                ),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(dialogContext.l10n.sshHostAbortConnection),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.statusError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(dialogContext.l10n.sshHostTrustNewFingerprint),
          ),
        ],
      );
    },
  );

  return accepted == true;
}

/// 构造绑定页面 [context] 的主机公钥指纹变更确认回调
///
/// 统一封装 `context.mounted` 保护并复用 [showHostKeyMismatchDialog]，供终端、隧道与监控页面共享。
Future<bool> Function({
  required SshHost host,
  required String keyType,
  required String receivedFingerprint,
  required String previousFingerprint,
})
buildHostKeyMismatchConfirmCallback(BuildContext context) {
  return ({
    required SshHost host,
    required String keyType,
    required String receivedFingerprint,
    required String previousFingerprint,
  }) async {
    if (!context.mounted) {
      return false;
    }

    return showHostKeyMismatchDialog(
      context: context,
      host: host,
      keyType: keyType,
      receivedFingerprint: receivedFingerprint,
      previousFingerprint: previousFingerprint,
    );
  };
}
