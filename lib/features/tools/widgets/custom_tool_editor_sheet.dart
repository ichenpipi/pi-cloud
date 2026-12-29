import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_l10n.dart';
import '../../../core/utils/network_input_validators.dart';
import '../../../data/models/tools_config.dart';
import '../../../data/presets/default_catalog.dart';

/// 自定义在线工具表单提交结果
class CustomToolFormResult {
  /// 构造自定义在线工具表单结果
  const CustomToolFormResult({
    required this.name,
    required this.url,
    required this.subtitle,
    required this.iconKey,
    required this.targetUrlTemplate,
    required this.targetKindPreset,
  });

  /// 工具名称
  final String name;

  /// 工具首页 URL
  final String url;

  /// 可选简短说明
  final String subtitle;

  /// 图标键名
  final String iconKey;

  /// 可选目标直达模板
  final String targetUrlTemplate;

  /// 目标类型过滤预设
  final String targetKindPreset;
}

/// 自定义在线工具新建与编辑底部表单
class CustomToolEditorSheet extends StatefulWidget {
  /// 构造自定义在线工具表单
  const CustomToolEditorSheet({super.key, this.initial});

  /// 编辑时的原自定义工具条目（新建时为 `null`）
  final CustomOnlineTool? initial;

  /// 弹出自定义在线工具编辑底部表单
  static Future<CustomToolFormResult?> show(
    BuildContext context, {
    CustomOnlineTool? initial,
  }) {
    return showModalBottomSheet<CustomToolFormResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (BuildContext _) => CustomToolEditorSheet(initial: initial),
    );
  }

  @override
  State<CustomToolEditorSheet> createState() => _CustomToolEditorSheetState();
}

/// 自定义在线工具表单状态类
class _CustomToolEditorSheetState extends State<CustomToolEditorSheet> {
  /// 表单校验键
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  /// 名称输入控制器
  late final TextEditingController _nameController;

  /// 首页 URL 输入控制器
  late final TextEditingController _urlController;

  /// 简短说明输入控制器
  late final TextEditingController _subtitleController;

  /// 目标直达模板输入控制器
  late final TextEditingController _templateController;

  /// 当前选中的图标键名
  late String _selectedIconKey;

  /// 当前选中的目标类型过滤预设
  late String _targetKindPreset;

  @override
  void initState() {
    super.initState();
    final CustomOnlineTool? initial = widget.initial;
    _nameController = TextEditingController(text: initial?.name ?? '');
    _urlController = TextEditingController(text: initial?.url ?? '');
    _subtitleController = TextEditingController(text: initial?.subtitle ?? '');
    _templateController = TextEditingController(
      text: initial?.targetUrlTemplate ?? '',
    );
    _selectedIconKey = initial?.iconKey ?? 'public';
    if (!ServiceIconRegistry.icons.containsKey(_selectedIconKey)) {
      _selectedIconKey = 'public';
    }
    _targetKindPreset = initial?.targetKindPreset ?? CustomToolTargetPreset.all;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _urlController.dispose();
    _subtitleController.dispose();
    _templateController.dispose();
    super.dispose();
  }

  /// 规范化用户输入的 URL（未写协议头时自动补全 `https://`）
  String _normalizeEnteredUrl(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return '';
    }

    if (trimmed.contains('://')) {
      return trimmed;
    }

    return 'https://$trimmed';
  }

  /// 校验并提交表单结果
  void _submit() {
    final FormState? form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }

    final String normalizedUrl = _normalizeEnteredUrl(_urlController.text);
    final String rawTemplate = _templateController.text.trim();
    final String normalizedTemplate = rawTemplate.isEmpty
        ? ''
        : _normalizeEnteredUrl(rawTemplate);

    Navigator.of(context).pop(
      CustomToolFormResult(
        name: _nameController.text.trim(),
        url: normalizedUrl,
        subtitle: _subtitleController.text.trim(),
        iconKey: _selectedIconKey,
        targetUrlTemplate: normalizedTemplate,
        targetKindPreset: _targetKindPreset,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final double bottomPadding = bottomInset > 0
        ? 20
        : 20 + MediaQuery.paddingOf(context).bottom;
    final bool hasTemplate = _templateController.text.trim().isNotEmpty;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, bottomPadding),
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                widget.initial == null
                    ? context.l10n.toolsCustomAddTitle
                    : context.l10n.toolsCustomEditTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
                inputFormatters: NetworkInputValidators.nameFormatters(),
                decoration: InputDecoration(
                  labelText: context.l10n.toolsCustomNameLabel,
                  hintText: context.l10n.toolsCustomNameHint,
                ),
                validator: (String? value) {
                  if (value == null || value.trim().isEmpty) {
                    return context.l10n.toolsCustomNameRequired;
                  }

                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _urlController,
                keyboardType: TextInputType.url,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                inputFormatters: NetworkInputValidators.urlFormatters(),
                decoration: InputDecoration(
                  labelText: context.l10n.toolsCustomUrlLabel,
                  hintText: 'https://www.ssllabs.com/ssltest/',
                ),
                validator: (String? value) {
                  final String normalized = _normalizeEnteredUrl(value ?? '');
                  if (!CustomOnlineTool.isValidHttpUrl(normalized)) {
                    return context.l10n.commonInvalidHttpUrlFull;
                  }

                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _subtitleController,
                textInputAction: TextInputAction.next,
                inputFormatters: NetworkInputValidators.noteFormatters(),
                decoration: InputDecoration(
                  labelText: context.l10n.toolsCustomDescLabel,
                  hintText: context.l10n.toolsCustomDescHint,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                context.l10n.serviceIconLabel,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ServiceIconRegistry.icons.entries.map((
                  MapEntry<String, IconData> entry,
                ) {
                  final bool selected = entry.key == _selectedIconKey;
                  return ChoiceChip(
                    selected: selected,
                    showCheckmark: false,
                    avatar: Icon(entry.value, size: 17),
                    label: Text(
                      ServiceIconRegistry.resolveLabel(entry.key, context.l10n),
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    onSelected: (_) {
                      setState(() {
                        _selectedIconKey = entry.key;
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _templateController,
                keyboardType: TextInputType.url,
                autocorrect: false,
                inputFormatters: NetworkInputValidators.urlFormatters(),
                decoration: InputDecoration(
                  labelText: context.l10n.toolsCustomTemplateLabel,
                  hintText: context.l10n.toolsCustomTemplateHint,
                  helperText: context.l10n.toolsCustomTemplateHelper,
                  helperMaxLines: 2,
                ),
                onChanged: (_) => setState(() {}),
                validator: (String? value) {
                  final String trimmed = (value ?? '').trim();
                  if (trimmed.isEmpty) {
                    return null;
                  }

                  final String normalized = _normalizeEnteredUrl(trimmed);
                  if (!CustomOnlineTool.isValidTargetTemplate(normalized)) {
                    return context.l10n.commonInvalidHttpUrlFull;
                  }

                  return null;
                },
              ),
              if (hasTemplate) ...<Widget>[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _targetKindPreset,
                  decoration: InputDecoration(
                    labelText: context.l10n.toolsCustomTargetKindLabel,
                  ),
                  items: <DropdownMenuItem<String>>[
                    DropdownMenuItem<String>(
                      value: CustomToolTargetPreset.all,
                      child: Text(context.l10n.toolsCustomTargetKindAll),
                    ),
                    DropdownMenuItem<String>(
                      value: CustomToolTargetPreset.ipAndDomain,
                      child: Text(
                        context.l10n.toolsCustomTargetKindIpAndDomain,
                      ),
                    ),
                    DropdownMenuItem<String>(
                      value: CustomToolTargetPreset.domainOnly,
                      child: Text(context.l10n.toolsCustomTargetKindDomainOnly),
                    ),
                    DropdownMenuItem<String>(
                      value: CustomToolTargetPreset.ipOnly,
                      child: Text(context.l10n.toolsCustomTargetKindIpOnly),
                    ),
                    DropdownMenuItem<String>(
                      value: CustomToolTargetPreset.urlOnly,
                      child: Text(context.l10n.toolsCustomTargetKindUrlOnly),
                    ),
                  ],
                  onChanged: (String? next) {
                    if (next != null) {
                      setState(() {
                        _targetKindPreset = next;
                      });
                    }
                  },
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _submit,
                  child: Text(context.l10n.commonSave),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
