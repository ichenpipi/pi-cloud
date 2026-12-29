import 'package:material_ui/material_ui.dart';

import '../l10n/app_l10n.dart';
import '../theme/app_status_colors.dart';

/// 弹出危险操作二次确认对话框；用户点击确认返回 `true`，其余情况返回 `false`
Future<bool> showDestructiveConfirmDialog({
  required BuildContext context,
  required String title,
  required String content,
  required String confirmLabel,
  String? cancelLabel,
}) async {
  final String resolvedCancel = cancelLabel ?? context.l10n.commonCancel;
  final bool? confirmed = await showDialog<bool>(
    context: context,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(resolvedCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppStatusColors.error,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );

  return confirmed == true;
}
