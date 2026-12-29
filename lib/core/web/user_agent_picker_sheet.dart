import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_l10n.dart';
import 'webview_user_agent.dart';

/// User-Agent 选择抽屉返回的选择结果
class UserAgentSelectionResult {
  /// 构造 User-Agent 选择结果
  const UserAgentSelectionResult({
    required this.followGlobal,
    required this.preset,
    required this.customUserAgent,
  });

  /// 是否清除单标签覆盖并恢复跟随全局设置（仅单标签模式有效）
  final bool followGlobal;

  /// 所选预设标识（[followGlobal] 为真时忽略）
  final String preset;

  /// 清洗后的自定义 User-Agent 文本
  final String customUserAgent;
}

/// 弹出内置浏览器 User-Agent 预设与自定义编辑抽屉
///
/// 当 [allowFollowGlobal] 为真时，顶部额外展示“跟随全局设置”选项，
/// 用于工作台单标签临时覆盖；为假时用于全局设置编辑。
Future<UserAgentSelectionResult?> showUserAgentPickerSheet({
  required BuildContext context,
  required String title,
  required String? initialPreset,
  required String initialCustomUserAgent,
  bool allowFollowGlobal = false,
  String? globalPresetSummary,
}) {
  return showModalBottomSheet<UserAgentSelectionResult>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (BuildContext sheetContext) {
      return _UserAgentPickerSheetBody(
        title: title,
        initialPreset: initialPreset,
        initialCustomUserAgent: initialCustomUserAgent,
        allowFollowGlobal: allowFollowGlobal,
        globalPresetSummary: globalPresetSummary,
      );
    },
  );
}

/// User-Agent 选择抽屉内部状态容器（独立持有并安全释放文本输入控制器）
class _UserAgentPickerSheetBody extends StatefulWidget {
  /// 构造抽屉内容组件
  const _UserAgentPickerSheetBody({
    required this.title,
    required this.initialPreset,
    required this.initialCustomUserAgent,
    required this.allowFollowGlobal,
    required this.globalPresetSummary,
  });

  /// 抽屉标题
  final String title;

  /// 初始选中预设；在 [allowFollowGlobal] 为真且为 `null` 时表示跟随全局
  final String? initialPreset;

  /// 初始自定义 User-Agent 文本
  final String initialCustomUserAgent;

  /// 是否允许选择“跟随全局设置”
  final bool allowFollowGlobal;

  /// 跟随全局选项的副标题摘要（当前全局生效预设名称）
  final String? globalPresetSummary;

  @override
  State<_UserAgentPickerSheetBody> createState() =>
      _UserAgentPickerSheetBodyState();
}

/// User-Agent 选择抽屉状态类
class _UserAgentPickerSheetBodyState extends State<_UserAgentPickerSheetBody> {
  /// 跟随全局选项对应的内部单选哨兵值
  static const String _followGlobalOption = '__follow_global__';

  /// 当前选中的预设标识或 [_followGlobalOption]
  late String _selectedOption;

  /// 自定义 User-Agent 输入框控制器
  late final TextEditingController _customController;

  /// 自定义输入框校验错误提示
  String? _errorText;

  @override
  void initState() {
    super.initState();
    if (widget.allowFollowGlobal && widget.initialPreset == null) {
      _selectedOption = _followGlobalOption;
    } else {
      _selectedOption = WebViewUserAgent.normalizePreset(widget.initialPreset);
    }

    _customController = TextEditingController(
      text: widget.initialCustomUserAgent,
    );
  }

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  /// 切换当前选中的预设项并清理过期校验提示
  void _selectOption(String option) {
    setState(() {
      _selectedOption = option;
      _errorText = null;
    });
  }

  /// 从剪贴板粘贴文本至自定义 User-Agent 输入框
  Future<void> _pasteCustomUserAgent() async {
    final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
    final String pasted = WebViewUserAgent.sanitizeCustomUserAgent(data?.text);
    if (pasted.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.commonClipboardEmpty)),
        );
      }
      return;
    }

    _customController.value = TextEditingValue(
      text: pasted,
      selection: TextSelection.collapsed(offset: pasted.length),
    );
    if (_errorText != null) {
      setState(() {
        _errorText = null;
      });
    }
  }

  /// 填入标准 Android Chrome User-Agent 作为自定义修改起点
  void _fillChromeTemplate() {
    const String template = WebViewUserAgent.chromeMobileUserAgent;
    _customController.value = const TextEditingValue(
      text: template,
      selection: TextSelection.collapsed(offset: template.length),
    );
    if (_errorText != null) {
      setState(() {
        _errorText = null;
      });
    }
  }

  /// 校验输入并回传最终选择结果
  void _submit() {
    if (_selectedOption == _followGlobalOption) {
      Navigator.of(context).pop(
        const UserAgentSelectionResult(
          followGlobal: true,
          preset: WebViewUserAgent.presetSystem,
          customUserAgent: '',
        ),
      );
      return;
    }

    final String sanitizedCustom = WebViewUserAgent.sanitizeCustomUserAgent(
      _customController.text,
    );
    if (_selectedOption == WebViewUserAgent.presetCustom &&
        sanitizedCustom.isEmpty) {
      setState(() {
        _errorText = context.l10n.browserUaCustomRequired;
      });
      return;
    }

    Navigator.of(context).pop(
      UserAgentSelectionResult(
        followGlobal: false,
        preset: _selectedOption,
        customUserAgent: sanitizedCustom,
      ),
    );
  }

  /// 构建单个预设单选条目
  Widget _buildOptionTile({
    required BuildContext context,
    required String value,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final bool selected = _selectedOption == value;
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return ListTile(
      dense: true,
      selected: selected,
      leading: Icon(
        icon,
        color: selected ? colorScheme.primary : colorScheme.onSurfaceVariant,
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: selected
          ? Icon(Icons.check_circle_rounded, color: colorScheme.primary)
          : Icon(
              Icons.radio_button_unchecked_rounded,
              color: colorScheme.outline,
            ),
      onTap: () => _selectOption(value),
    );
  }

  /// 返回预设对应的展示图标
  IconData _iconForPreset(String preset) {
    switch (preset) {
      case WebViewUserAgent.presetChromeMobile:
        return Icons.phone_android_rounded;
      case WebViewUserAgent.presetChromeDesktop:
        return Icons.desktop_windows_rounded;
      case WebViewUserAgent.presetSafariIos:
        return Icons.phone_iphone_rounded;
      case WebViewUserAgent.presetSafariMacos:
        return Icons.laptop_mac_rounded;
      case WebViewUserAgent.presetCustom:
        return Icons.edit_note_rounded;
      case WebViewUserAgent.presetSystem:
      default:
        return Icons.settings_suggest_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final bool showCustomField =
        _selectedOption == WebViewUserAgent.presetCustom;
    final String selectedTemplate = WebViewUserAgent.presetTemplate(
      _selectedOption,
    );

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.82,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                widget.title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (widget.allowFollowGlobal) ...<Widget>[
                      _buildOptionTile(
                        context: context,
                        value: _followGlobalOption,
                        title: context.l10n.browserUaFollowGlobal,
                        subtitle: context.l10n.browserUaFollowGlobalDesc(
                          widget.globalPresetSummary ??
                              context.l10n.browserUaPresetSystem,
                        ),
                        icon: Icons.public_rounded,
                      ),
                      const Divider(height: 1),
                    ],
                    for (final String preset in WebViewUserAgent.supportedPresets)
                      _buildOptionTile(
                        context: context,
                        value: preset,
                        title: WebViewUserAgent.resolvePresetLabel(
                          preset,
                          context.l10n,
                        ),
                        subtitle: WebViewUserAgent.resolvePresetDescription(
                          preset,
                          context.l10n,
                        ),
                        icon: _iconForPreset(preset),
                      ),
                    if (selectedTemplate.isNotEmpty) ...<Widget>[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Theme.of(
                              context,
                            ).colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: SelectableText(
                            selectedTemplate,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(fontFamily: 'monospace'),
                          ),
                        ),
                      ),
                    ],
                    if (showCustomField) ...<Widget>[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                        child: TextField(
                          controller: _customController,
                          minLines: 2,
                          maxLines: 4,
                          maxLength: WebViewUserAgent.maxCustomLength,
                          autocorrect: false,
                          enableSuggestions: false,
                          decoration: InputDecoration(
                            labelText: context.l10n.browserUaCustomFieldLabel,
                            hintText: context.l10n.browserUaCustomFieldHint,
                            errorText: _errorText,
                          ),
                          onChanged: (_) {
                            if (_errorText != null) {
                              setState(() {
                                _errorText = null;
                              });
                            }
                          },
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: <Widget>[
                            ActionChip(
                              avatar: const Icon(
                                Icons.auto_fix_high_rounded,
                                size: 16,
                              ),
                              label: Text(context.l10n.browserUaFillTemplate),
                              onPressed: _fillChromeTemplate,
                            ),
                            ActionChip(
                              avatar: const Icon(
                                Icons.content_paste_rounded,
                                size: 16,
                              ),
                              label: Text(context.l10n.commonPaste),
                              onPressed: _pasteCustomUserAgent,
                            ),
                            ActionChip(
                              avatar: const Icon(
                                Icons.clear_rounded,
                                size: 16,
                              ),
                              label: Text(context.l10n.commonClear),
                              onPressed: () {
                                _customController.clear();
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _submit,
                  child: Text(context.l10n.browserUaApplyAction),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
