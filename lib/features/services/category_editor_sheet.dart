import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/utils/network_input_validators.dart';
import '../../core/widgets/color_swatch_picker.dart';
import '../../data/models/server_category.dart';
import '../../data/presets/default_catalog.dart';
import '../../data/repositories/catalog_repository.dart';

/// 分类表单提交结果
class CategoryFormResult {
  /// 构造表单提交结果
  const CategoryFormResult({
    required this.name,
    required this.badge,
    required this.colorValue,
    this.authPortalUrl,
    required this.note,
  });

  /// 分类名称
  final String name;

  /// 简短徽章文字
  final String badge;

  /// 主题色 ARGB 值
  final int colorValue;

  /// 可选登录门户 URL
  final String? authPortalUrl;

  /// 备注
  final String note;
}

/// 服务器分类新增与编辑底部弹窗
class CategoryEditorSheet extends StatefulWidget {
  /// 构造分类编辑弹窗，[initial] 为空时表示新增模式
  const CategoryEditorSheet({
    super.key,
    this.initial,
    this.existingCategories = const <ServerCategory>[],
  });

  /// 编辑时的原始分类对象
  final ServerCategory? initial;

  /// 当前已存在的分类列表（用于校验分类名称唯一）
  final List<ServerCategory> existingCategories;

  /// 弹出分类编辑表单并返回用户输入结果
  static Future<CategoryFormResult?> show(
    BuildContext context, {
    ServerCategory? initial,
    List<ServerCategory> existingCategories = const <ServerCategory>[],
  }) {
    return showModalBottomSheet<CategoryFormResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (BuildContext context) {
        return CategoryEditorSheet(
          initial: initial,
          existingCategories: existingCategories,
        );
      },
    );
  }

  @override
  State<CategoryEditorSheet> createState() => _CategoryEditorSheetState();
}

/// 分类编辑表单状态类
class _CategoryEditorSheetState extends State<CategoryEditorSheet> {
  /// 表单校验键
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  /// 分类名称输入控制器
  late final TextEditingController _nameController;

  /// 徽章文字输入控制器
  late final TextEditingController _badgeController;

  /// 认证门户地址输入控制器
  late final TextEditingController _authPortalController;

  /// 备注输入控制器
  late final TextEditingController _noteController;

  /// 当前选中的主题色值
  late int _selectedColorValue;

  @override
  void initState() {
    super.initState();
    final ServerCategory? init = widget.initial;
    _nameController = TextEditingController(text: init?.name ?? '');
    _badgeController = TextEditingController(text: init?.badge ?? '');
    _authPortalController = TextEditingController(
      text: init?.authPortalUrl ?? '',
    );
    _noteController = TextEditingController(text: init?.note ?? '');
    _selectedColorValue =
        init?.colorValue ?? ServiceIconRegistry.categoryColors.first;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _badgeController.dispose();
    _authPortalController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  /// 校验表单并返回构造好的提交结果
  void _submit() {
    final FormState? form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }

    final String rawName = _nameController.text.trim();
    final String rawBadge = _badgeController.text.trim();
    final String resolvedBadge = rawBadge.isNotEmpty
        ? rawBadge.toUpperCase()
        : rawName.characters.take(2).toString().toUpperCase();
    final String rawAuthUrl = _authPortalController.text.trim();

    Navigator.of(context).pop(
      CategoryFormResult(
        name: rawName,
        badge: resolvedBadge,
        colorValue: _selectedColorValue,
        authPortalUrl: rawAuthUrl.isEmpty ? null : rawAuthUrl,
        note: _noteController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final double bottomPadding = bottomInset > 0
        ? 20
        : 20 + MediaQuery.paddingOf(context).bottom;
    final bool isEditing = widget.initial != null;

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
                isEditing
                    ? context.l10n.categoryEditTitle
                    : context.l10n.categoryCreateTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      controller: _nameController,
                      inputFormatters: NetworkInputValidators.nameFormatters(),
                      decoration: InputDecoration(
                        labelText: context.l10n.categoryNameLabel,
                        hintText: context.l10n.categoryNameHint,
                      ),
                      validator: (String? value) {
                        final String trimmed = (value ?? '').trim();
                        if (trimmed.isEmpty) {
                          return context.l10n.categoryNameRequired;
                        }

                        final String normalized = trimmed.toLowerCase();
                        final bool duplicate = widget.existingCategories.any(
                          (ServerCategory item) =>
                              item.id != widget.initial?.id &&
                              item.name.trim().toLowerCase() == normalized,
                        );
                        if (duplicate) {
                          return context.l10n.categoryNameDuplicate;
                        }

                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _badgeController,
                      maxLength: 4,
                      decoration: InputDecoration(
                        labelText: context.l10n.categoryBadgeLabel,
                        hintText: context.l10n.categoryBadgeHint,
                        counterText: '',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _authPortalController,
                keyboardType: TextInputType.url,
                autocorrect: false,
                inputFormatters: NetworkInputValidators.urlFormatters(),
                decoration: InputDecoration(
                  labelText: context.l10n.categoryPortalUrlLabel,
                  hintText: 'https://auth.example.com/',
                  helperText: context.l10n.categoryPortalUrlHelper,
                ),
                validator: (String? value) {
                  final String trimmed = (value ?? '').trim();
                  if (trimmed.isEmpty) {
                    return null;
                  }

                  if (!CatalogRepository.isValidHttpUrl(trimmed)) {
                    return context.l10n.commonInvalidHttpUrl;
                  }

                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteController,
                inputFormatters: NetworkInputValidators.noteFormatters(),
                decoration: InputDecoration(
                  labelText: context.l10n.commonNoteOptional,
                  hintText: context.l10n.categoryNoteHint,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                context.l10n.categoryColorLabel,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              ColorSwatchPicker(
                options: ServiceIconRegistry.categoryColors
                    .map((int val) => ColorSwatchOption(colorValue: val))
                    .toList(),
                selectedColorValue: _selectedColorValue,
                onSelected: (int colorVal) {
                  setState(() {
                    _selectedColorValue = colorVal;
                  });
                },
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _submit,
                  child: Text(
                    isEditing
                        ? context.l10n.commonSaveChanges
                        : context.l10n.categoryCreateButton,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
