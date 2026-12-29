import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../data/models/network_target_filter.dart';

/// 复制网络诊断文本到剪贴板并弹出轻量提示
Future<void> copyToolText(
  BuildContext context,
  String text,
  String label,
) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.toolsCopiedItem(label))),
    );
  }
}

/// 在内置多标签工作台中打开在线网络诊断工具
///
/// 以 `tool:<homeUrl>` 作为稳定标识，重复点击同一在线工具时直接复用保活标签；
/// 当 [navigateOnReuse] 为 `true`（如从本地 TCPing 带入目标跳转全球测通）时，
/// 复用标签后立即加载新 [initialUrl]，若当前位于二级子页则自动回退至主壳展示工作台。
void openOnlineToolInWorkbench(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  required String homeUrl,
  required String initialUrl,
  String Function(String host, int port)? targetUrlBuilder,
  Set<NetworkTargetKind> targetKinds = NetworkTargetFilterPresets.all,
  bool navigateOnReuse = false,
}) {
  final WorkbenchToolTargetConfig? targetConfig = targetUrlBuilder != null
      ? WorkbenchToolTargetConfig(
          targetUrlBuilder: targetUrlBuilder,
          targetKinds: targetKinds,
        )
      : null;

  ref
      .read(workbenchProvider.notifier)
      .openTab(
        title: title,
        url: initialUrl,
        homeUrl: homeUrl,
        serviceId: 'tool:$homeUrl',
        toolTargetConfig: targetConfig,
        navigateOnReuse: navigateOnReuse,
      );

  final NavigatorState navigator = Navigator.of(context);
  if (navigator.canPop()) {
    navigator.popUntil((Route<dynamic> route) => route.isFirst);
  }
}

/// 网络诊断结果键值展示行
class ToolKeyValueLine extends StatelessWidget {
  /// 构造键值展示行
  const ToolKeyValueLine({
    super.key,
    required this.label,
    required this.value,
  });

  /// 字段名
  final String label;

  /// 字段值
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 82,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
