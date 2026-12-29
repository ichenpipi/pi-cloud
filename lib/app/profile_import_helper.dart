import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_l10n.dart';
import '../core/widgets/app_notice_banner.dart';
import '../core/widgets/paste_json_sheet.dart';
import '../data/repositories/catalog_repository.dart';
import '../data/repositories/unified_profile_service.dart';
import 'providers.dart';

/// 统一配置包粘贴/文件导入交互与跨模块刷新助手
///
/// 供设置页及服务、域名、终端、监控空态引导复用，导入完成后自动刷新全量应用状态。
final class ProfileImportHelper {
  /// 禁止实例化
  ProfileImportHelper._();

  /// 弹出粘贴配置 JSON 弹窗并执行导入
  static Future<bool> importFromPaste(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final String? rawJson = await PasteJsonSheet.show(context);
    if (rawJson == null || rawJson.isEmpty || !context.mounted) {
      return false;
    }

    return importFromRawJson(
      context: context,
      ref: ref,
      rawJson: rawJson,
    );
  }

  /// 预检配置包并弹窗选择导入模式（若含加密凭据则要求输入口令），随后执行导入并刷新状态
  static Future<bool> importFromRawJson({
    required BuildContext context,
    required WidgetRef ref,
    required String rawJson,
  }) async {
    // 1. 先预检 JSON 结构、版本号与凭据加密状态，格式错误立即提示
    final ProfileCredentialsInspection inspection;
    try {
      inspection = UnifiedProfileService.inspectProfileJson(rawJson);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.profileImportFailed('$error'))),
        );
      }
      return false;
    }

    // 2. 弹窗让用户选择合并或覆盖模式，并在凭据已加密时输入解密口令
    final _ProfileImportConfirmation? confirmation =
        await showDialog<_ProfileImportConfirmation>(
          context: context,
          builder: (BuildContext dialogContext) {
            return _ProfileImportDialog(inspection: inspection);
          },
        );
    if (confirmation == null) {
      return false;
    }

    // 3. 执行导入并失效重建所有关联状态控制器（含监控主机绑定内存快照）
    try {
      final UnifiedProfileImportSummary summary = await ref
          .read(unifiedProfileServiceProvider)
          .importProfileJson(
            rawJson: rawJson,
            mode: confirmation.mode,
            decryptionPassphrase: confirmation.passphrase,
          );

      ref.invalidate(catalogProvider);
      ref.invalidate(domainsProvider);
      ref.invalidate(sshHostsProvider);
      ref.invalidate(terminalSnippetsProvider);
      ref.invalidate(sshTunnelsProvider);
      ref.invalidate(settingsProvider);
      ref.invalidate(toolsConfigProvider);
      ref.invalidate(wolDevicesProvider);
      ref.invalidate(beszelMonitorProvider);

      final CatalogData refreshedCatalog = await ref.read(
        catalogProvider.future,
      );
      await ref
          .read(authSessionsProvider.notifier)
          .checkAll(refreshedCatalog.categories);
      await ref.read(beszelMonitorProvider.notifier).refresh();

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(summary.toReadableMessage(context.l10n))),
        );
      }
      return true;
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.profileImportFailed('$error'))),
        );
      }
      return false;
    }
  }
}

/// 导入确认对话框返回结果
class _ProfileImportConfirmation {
  /// 构造导入确认结果
  const _ProfileImportConfirmation({required this.mode, this.passphrase});

  /// 用户选定的导入模式
  final CatalogImportMode mode;

  /// 可选的凭据解密口令
  final String? passphrase;
}

/// 统一配置导入模式选择与可选口令解密对话框
class _ProfileImportDialog extends StatefulWidget {
  /// 构造导入确认对话框
  const _ProfileImportDialog({required this.inspection});

  /// 配置包凭据预检结果
  final ProfileCredentialsInspection inspection;

  @override
  State<_ProfileImportDialog> createState() => _ProfileImportDialogState();
}

class _ProfileImportDialogState extends State<_ProfileImportDialog> {
  /// 解密口令输入控制器
  final TextEditingController _passphraseController = TextEditingController();

  /// 是否隐藏口令明文
  bool _obscurePassphrase = true;

  /// 未输入口令时的内联校验错误文案
  String? _errorText;

  @override
  void dispose() {
    _passphraseController.dispose();
    super.dispose();
  }

  /// 校验口令（若需要）后返回所选导入模式
  void _submit(CatalogImportMode mode) {
    final String passphrase = _passphraseController.text;
    if (widget.inspection.isEncrypted && passphrase.isEmpty) {
      setState(() {
        _errorText = context.l10n.profilePassphraseRequired;
      });
      return;
    }

    Navigator.of(context).pop(
      _ProfileImportConfirmation(
        mode: mode,
        passphrase: widget.inspection.isEncrypted ? passphrase : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ProfileCredentialsInspection inspection = widget.inspection;

    return AlertDialog(
      title: Text(context.l10n.profileImportModeTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(context.l10n.profileImportModeContent),
            if (inspection.hasCredentials) ...<Widget>[
              const SizedBox(height: 12),
              AppNoticeBanner(
                tone: inspection.isEncrypted
                    ? AppNoticeTone.info
                    : AppNoticeTone.warning,
                icon: inspection.isEncrypted
                    ? Icons.lock_outline_rounded
                    : Icons.key_rounded,
                message: inspection.isEncrypted
                    ? context.l10n.profileImportHasEncryptedSecretsNotice
                    : context.l10n.profileImportHasPlainSecretsNotice,
              ),
            ],
            if (inspection.isEncrypted) ...<Widget>[
              const SizedBox(height: 12),
              TextField(
                controller: _passphraseController,
                obscureText: _obscurePassphrase,
                autofocus: true,
                onChanged: (_) {
                  if (_errorText != null) {
                    setState(() {
                      _errorText = null;
                    });
                  }
                },
                decoration: InputDecoration(
                  labelText: context.l10n.profileImportPassphraseLabel,
                  hintText: context.l10n.profileImportPassphraseHint,
                  errorText: _errorText,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassphrase
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () {
                      setState(() {
                        _obscurePassphrase = !_obscurePassphrase;
                      });
                    },
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.commonCancel),
        ),
        OutlinedButton(
          onPressed: () => _submit(CatalogImportMode.replace),
          child: Text(context.l10n.profileImportModeReplace),
        ),
        FilledButton(
          onPressed: () => _submit(CatalogImportMode.merge),
          child: Text(context.l10n.profileImportModeMerge),
        ),
      ],
    );
  }
}
