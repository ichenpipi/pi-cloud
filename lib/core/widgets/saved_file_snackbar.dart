import 'package:material_ui/material_ui.dart';

import '../l10n/app_l10n.dart';
import '../platform/document_picker_channel.dart';

/// 展示文件已保存至 `Download/PiCloud` 的统一提示条，并附带一键系统分享动作
void showSavedDownloadSnackBar({
  required BuildContext context,
  required SavedDownloadFile saved,
  String? shareText,
}) {
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      persist: false,
      duration: const Duration(seconds: 4),
      content: Text(context.l10n.downloadSavedToPath(saved.relativePath)),
      action: SnackBarAction(
        label: context.l10n.commonShare,
        onPressed: () {
          DocumentPickerChannel.shareSavedFile(
            file: saved,
            text: shareText,
          );
        },
      ),
    ),
  );
}
