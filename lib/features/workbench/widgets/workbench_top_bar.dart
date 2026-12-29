import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_l10n.dart';
import '../workbench_controller.dart';

/// 常规模式下的单行 `44dp` 紧凑顶部工作栏
class WorkbenchTopBar extends StatelessWidget {
  /// 构造工作台顶部工作栏
  const WorkbenchTopBar({
    super.key,
    required this.activeTab,
    required this.onMinimize,
    required this.onEditUrl,
    required this.onReload,
    this.onPickTarget,
  });

  /// 顶栏操作按钮统一尺寸约束
  static const BoxConstraints _actionConstraints = BoxConstraints.tightFor(
    width: 38,
    height: 38,
  );

  /// 当前激活标签
  final WorkbenchTab activeTab;

  /// 点击左上角收起工作台至悬浮胶囊回调
  final VoidCallback onMinimize;

  /// 点击标题区打开地址跳转栏回调
  final VoidCallback onEditUrl;

  /// 刷新页面回调
  final VoidCallback onReload;

  /// 点击在线工具「选择目标」胶囊按钮回调（非工具标签为 `null`）
  final VoidCallback? onPickTarget;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: colorScheme.surface,
      child: Container(
        height: 44,
        padding: const EdgeInsets.only(left: 2, right: 4),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: colorScheme.outlineVariant.withValues(alpha: 0.45),
              width: 0.6,
            ),
          ),
        ),
        child: Row(
          children: <Widget>[
            IconButton(
              tooltip: context.l10n.workbenchMinimizeTooltip,
              constraints: _actionConstraints,
              padding: EdgeInsets.zero,
              iconSize: 23,
              color: colorScheme.onSurface,
              icon: const Icon(Icons.keyboard_arrow_down_rounded),
              onPressed: onMinimize,
            ),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: onEditUrl,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
                  child: Row(
                    children: <Widget>[
                      if (activeTab.isDesktopMode) ...<Widget>[
                        Icon(
                          Icons.desktop_windows_rounded,
                          size: 15,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 5),
                      ],
                      if (activeTab.forceDarkMode) ...<Widget>[
                        Icon(
                          Icons.dark_mode_rounded,
                          size: 15,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 4),
                      ],
                      if (activeTab.hasUserAgentOverride) ...<Widget>[
                        Icon(
                          Icons.devices_other_rounded,
                          size: 15,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Expanded(
                        child: Text(
                          activeTab.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (activeTab.toolTargetConfig != null && onPickTarget != null)
              Padding(
                padding: const EdgeInsets.only(right: 2),
                child: Material(
                  color: colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(8),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onPickTarget,
                    child: SizedBox(
                      height: 30,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(7, 0, 10, 0),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.bookmark_border_rounded,
                              size: 14,
                              color: colorScheme.onSecondaryContainer,
                            ),
                            const SizedBox(width: 3.5),
                            Text(
                              context.l10n.toolsPickTargetButton,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSecondaryContainer,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            IconButton(
              tooltip: context.l10n.commonRefresh,
              constraints: _actionConstraints,
              padding: EdgeInsets.zero,
              iconSize: 23,
              color: colorScheme.onSurface,
              icon: const Icon(Icons.refresh_rounded),
              onPressed: onReload,
            ),
          ],
        ),
      ),
    );
  }
}

/// 工作台顶部原地展开的 URL 地址编辑栏
///
/// 与 [WorkbenchTopBar] 保持完全一致的 `44dp` 高度，原地切换时不触发底层
/// `InAppWebView` 尺寸变化；内含清晰描边输入框、一键清空/粘贴按钮及快捷跳转按钮。
class WorkbenchAddressBar extends StatelessWidget {
  /// 构造顶部原地地址编辑栏
  const WorkbenchAddressBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onCancel,
    required this.onSubmit,
  });

  /// 顶部地址编辑栏固定高度
  static const double barHeight = 44.0;

  /// 顶栏返回按钮尺寸约束
  static const BoxConstraints _leadingConstraints = BoxConstraints.tightFor(
    width: 38,
    height: 38,
  );

  /// 输入框内联清空/粘贴按钮尺寸约束
  static const BoxConstraints _inlineActionConstraints = BoxConstraints.tightFor(
    width: 30,
    height: 30,
  );

  /// URL 文本控制器
  final TextEditingController controller;

  /// URL 输入框焦点节点
  final FocusNode focusNode;

  /// 退出地址编辑回调
  final VoidCallback onCancel;

  /// 提交当前地址跳转回调
  final VoidCallback onSubmit;

  /// 从系统剪贴板粘贴文本至输入框并定位光标至末尾
  Future<void> _pasteFromClipboard(BuildContext context) async {
    final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
    final String pasted = data?.text?.trim() ?? '';
    if (pasted.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.commonClipboardEmpty)),
        );
      }
      return;
    }

    controller.value = TextEditingValue(
      text: pasted,
      selection: TextSelection.collapsed(offset: pasted.length),
    );
    focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color fieldFill = isDark
        ? colorScheme.surfaceContainerLow
        : colorScheme.surfaceContainerLowest;

    return Material(
      color: colorScheme.surface,
      child: Container(
        height: barHeight,
        padding: const EdgeInsets.only(left: 2, right: 6),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: colorScheme.outlineVariant.withValues(alpha: 0.45),
              width: 0.6,
            ),
          ),
        ),
        child: Row(
          children: <Widget>[
            IconButton(
              tooltip: context.l10n.commonBack,
              constraints: _leadingConstraints,
              padding: EdgeInsets.zero,
              iconSize: 20,
              color: colorScheme.onSurface,
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: onCancel,
            ),
            Expanded(
              child: Container(
                height: 36,
                padding: const EdgeInsets.only(left: 12, right: 4),
                decoration: BoxDecoration(
                  color: fieldFill,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: colorScheme.primary.withValues(alpha: 0.85),
                    width: 1.4,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: controller,
                        focusNode: focusNode,
                        maxLines: 1,
                        textAlignVertical: TextAlignVertical.center,
                        keyboardType: TextInputType.url,
                        textInputAction: TextInputAction.go,
                        autocorrect: false,
                        enableSuggestions: false,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          fontSize: 15,
                          height: 1.25,
                          leadingDistribution: TextLeadingDistribution.even,
                        ),
                        strutStyle: const StrutStyle(
                          fontSize: 15,
                          height: 1.25,
                          forceStrutHeight: true,
                          leadingDistribution: TextLeadingDistribution.even,
                        ),
                        decoration: const InputDecoration(
                          isDense: true,
                          isCollapsed: true,
                          contentPadding: EdgeInsets.zero,
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          hintText: 'https://example.com',
                        ),
                        onSubmitted: (_) => onSubmit(),
                      ),
                    ),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: controller,
                      builder:
                          (
                            BuildContext innerCtx,
                            TextEditingValue value,
                            Widget? _,
                          ) {
                            if (value.text.isNotEmpty) {
                              return IconButton(
                                tooltip: innerCtx.l10n.commonClear,
                                constraints: _inlineActionConstraints,
                                padding: EdgeInsets.zero,
                                iconSize: 17,
                                color: colorScheme.onSurfaceVariant,
                                icon: const Icon(Icons.cancel_rounded),
                                onPressed: () {
                                  controller.clear();
                                  focusNode.requestFocus();
                                },
                              );
                            }

                            return IconButton(
                              tooltip: innerCtx.l10n.commonPaste,
                              constraints: _inlineActionConstraints,
                              padding: EdgeInsets.zero,
                              iconSize: 17,
                              color: colorScheme.onSurfaceVariant,
                              icon: const Icon(Icons.content_paste_rounded),
                              onPressed: () => _pasteFromClipboard(innerCtx),
                            );
                          },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 6),
            SizedBox(
              width: 34,
              height: 34,
              child: IconButton.filled(
                tooltip: context.l10n.workbenchNavigateAction,
                padding: EdgeInsets.zero,
                iconSize: 18,
                icon: const Icon(Icons.arrow_forward_rounded),
                onPressed: onSubmit,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
