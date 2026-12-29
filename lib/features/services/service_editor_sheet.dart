import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/utils/network_input_validators.dart';
import '../../data/models/server_category.dart';
import '../../data/models/service_item.dart';
import '../../data/presets/default_catalog.dart';
import '../../data/repositories/catalog_repository.dart';

/// 服务编辑表单提交结果
class ServiceFormResult {
  /// 构造服务表单提交结果
  const ServiceFormResult({
    required this.categoryId,
    required this.name,
    required this.url,
    required this.note,
    required this.iconKey,
    required this.pinned,
    required this.openMode,
    required this.preferDesktopMode,
  });

  /// 所属分类 ID
  final String categoryId;

  /// 服务名称
  final String name;

  /// 服务 URL
  final String url;

  /// 服务备注
  final String note;

  /// 图标键名
  final String iconKey;

  /// 是否置顶收藏
  final bool pinned;

  /// 打开方式
  final ServiceOpenMode openMode;

  /// 是否默认使用桌面版模式
  final bool preferDesktopMode;
}

/// 服务 URL 新增与编辑底部弹窗
class ServiceEditorSheet extends StatefulWidget {
  /// 构造服务编辑弹窗
  const ServiceEditorSheet({
    super.key,
    required this.categories,
    this.initialCategoryId,
    this.initialService,
  });

  /// 可选分类列表
  final List<ServerCategory> categories;

  /// 新增时预选的分类 ID
  final String? initialCategoryId;

  /// 编辑时的原始服务条目
  final ServiceItem? initialService;

  /// 弹出服务编辑表单并返回结果
  static Future<ServiceFormResult?> show(
    BuildContext context, {
    required List<ServerCategory> categories,
    String? initialCategoryId,
    ServiceItem? initialService,
  }) {
    return showModalBottomSheet<ServiceFormResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (BuildContext context) {
        return ServiceEditorSheet(
          categories: categories,
          initialCategoryId: initialCategoryId,
          initialService: initialService,
        );
      },
    );
  }

  @override
  State<ServiceEditorSheet> createState() => _ServiceEditorSheetState();
}

/// 服务编辑表单状态类
class _ServiceEditorSheetState extends State<ServiceEditorSheet> {
  /// 表单校验键
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  /// 服务名称控制器
  late final TextEditingController _nameController;

  /// 服务 URL 控制器
  late final TextEditingController _urlController;

  /// 备注控制器
  late final TextEditingController _noteController;

  /// 当前选中的分类 ID
  late String _categoryId;

  /// 当前选中的图标键
  late String _iconKey;

  /// 是否置顶收藏
  late bool _pinned;

  /// 打开方式
  late ServiceOpenMode _openMode;

  /// 是否默认开启桌面版模式
  late bool _preferDesktopMode;

  @override
  void initState() {
    super.initState();
    final ServiceItem? init = widget.initialService;
    _nameController = TextEditingController(text: init?.name ?? '');
    _urlController = TextEditingController(text: init?.url ?? 'https://');
    _noteController = TextEditingController(text: init?.note ?? '');
    _categoryId =
        init?.categoryId ??
        widget.initialCategoryId ??
        widget.categories.first.id;
    _iconKey = init?.iconKey ?? 'public';
    _pinned = init?.pinned ?? false;
    _openMode = init?.openMode ?? ServiceOpenMode.inApp;
    _preferDesktopMode = init?.preferDesktopMode ?? false;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _urlController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  /// 校验输入并返回服务表单提交结果
  void _submit() {
    final FormState? form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }

    Navigator.of(context).pop(
      ServiceFormResult(
        categoryId: _categoryId,
        name: _nameController.text.trim(),
        url: CatalogRepository.normalizeUrl(_urlController.text),
        note: _noteController.text.trim(),
        iconKey: _iconKey,
        pinned: _pinned,
        openMode: _openMode,
        preferDesktopMode: _preferDesktopMode,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final double bottomPadding = bottomInset > 0
        ? 20
        : 20 + MediaQuery.paddingOf(context).bottom;
    final bool isEditing = widget.initialService != null;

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
                    ? context.l10n.serviceEditTitle
                    : context.l10n.serviceAddTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _categoryId,
                decoration: InputDecoration(
                  labelText: context.l10n.serviceCategoryLabel,
                ),
                items: widget.categories.map((ServerCategory cat) {
                  final String label =
                      cat.badge.isEmpty ||
                          cat.name.toUpperCase().startsWith(
                            cat.badge.toUpperCase(),
                          )
                      ? cat.name
                      : '${cat.badge} ${cat.name}';
                  return DropdownMenuItem<String>(
                    value: cat.id,
                    child: Text(label),
                  );
                }).toList(),
                onChanged: (String? value) {
                  if (value != null) {
                    setState(() {
                      _categoryId = value;
                    });
                  }
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameController,
                inputFormatters: NetworkInputValidators.nameFormatters(),
                decoration: InputDecoration(
                  labelText: context.l10n.serviceNameLabel,
                  hintText: context.l10n.serviceNameHint,
                ),
                validator: (String? value) {
                  if (value == null || value.trim().isEmpty) {
                    return context.l10n.serviceNameRequired;
                  }

                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _urlController,
                keyboardType: TextInputType.url,
                autocorrect: false,
                inputFormatters: NetworkInputValidators.urlFormatters(),
                decoration: InputDecoration(
                  labelText: context.l10n.serviceUrlLabel,
                  hintText: 'https://service.example.com/',
                ),
                validator: (String? value) {
                  final String trimmed = (value ?? '').trim();
                  if (!CatalogRepository.isValidHttpUrl(trimmed)) {
                    return context.l10n.commonInvalidHttpUrlFull;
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
                  hintText: context.l10n.serviceNoteHint,
                ),
              ),
              const SizedBox(height: 16),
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
                  final bool selected = entry.key == _iconKey;
                  final String label = ServiceIconRegistry.resolveLabel(
                    entry.key,
                    context.l10n,
                  );
                  return ChoiceChip(
                    avatar: Icon(entry.value, size: 16),
                    label: Text(label),
                    selected: selected,
                    onSelected: (_) {
                      setState(() {
                        _iconKey = entry.key;
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Text(
                context.l10n.serviceOpenModeLabel,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              SegmentedButton<ServiceOpenMode>(
                segments: <ButtonSegment<ServiceOpenMode>>[
                  ButtonSegment<ServiceOpenMode>(
                    value: ServiceOpenMode.inApp,
                    icon: const Icon(Icons.web_asset_rounded),
                    label: Text(context.l10n.serviceOpenModeInApp),
                  ),
                  ButtonSegment<ServiceOpenMode>(
                    value: ServiceOpenMode.externalBrowser,
                    icon: const Icon(Icons.open_in_new_rounded),
                    label: Text(context.l10n.serviceOpenModeExternal),
                  ),
                ],
                selected: <ServiceOpenMode>{_openMode},
                onSelectionChanged: (Set<ServiceOpenMode> selection) {
                  if (selection.isNotEmpty) {
                    setState(() {
                      _openMode = selection.first;
                    });
                  }
                },
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.l10n.servicePreferDesktopTitle),
                subtitle: Text(context.l10n.servicePreferDesktopSubtitle),
                value: _preferDesktopMode,
                onChanged: _openMode == ServiceOpenMode.inApp
                    ? (bool value) {
                        setState(() {
                          _preferDesktopMode = value;
                        });
                      }
                    : null,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.l10n.servicePinnedTitle),
                subtitle: Text(context.l10n.servicePinnedSubtitle),
                value: _pinned,
                onChanged: (bool value) {
                  setState(() {
                    _pinned = value;
                  });
                },
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _submit,
                  child: Text(
                    isEditing
                        ? context.l10n.commonSaveChanges
                        : context.l10n.serviceAddTitle,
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
