import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../data/models/tools_config.dart';
import '../../../data/presets/default_catalog.dart';
import '../built_in_tools_registry.dart';
import 'custom_tool_editor_sheet.dart';

/// 弹出自定义在线工具新建表单并写入工具箱配置
Future<void> showAddCustomToolFlow(BuildContext context, WidgetRef ref) async {
  final CustomToolFormResult? result = await CustomToolEditorSheet.show(
    context,
  );
  if (result == null) {
    return;
  }

  await ref
      .read(toolsConfigProvider.notifier)
      .addCustomOnlineTool(
        name: result.name,
        url: result.url,
        subtitle: result.subtitle,
        iconKey: result.iconKey,
        targetUrlTemplate: result.targetUrlTemplate,
        targetKindPreset: result.targetKindPreset,
      );
}

/// 工具箱管理底部抽屉
///
/// 集中管理全部内置工具的启用/禁用状态（不可删除）、自定义在线工具的增删改与启用开关，
/// 并支持一键恢复内置工具默认排序与显示状态。
class ToolsManageSheet extends ConsumerWidget {
  /// 构造工具箱管理抽屉
  const ToolsManageSheet({super.key});

  /// 弹出工具箱管理抽屉
  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (BuildContext _) => const ToolsManageSheet(),
    );
  }

  /// 编辑指定自定义在线工具
  Future<void> _handleEditCustomTool(
    BuildContext context,
    WidgetRef ref,
    CustomOnlineTool tool,
  ) async {
    final CustomToolFormResult? result = await CustomToolEditorSheet.show(
      context,
      initial: tool,
    );
    if (result == null) {
      return;
    }

    await ref
        .read(toolsConfigProvider.notifier)
        .updateCustomOnlineTool(
          tool.copyWith(
            name: result.name,
            url: result.url,
            subtitle: result.subtitle,
            iconKey: result.iconKey,
            targetUrlTemplate: result.targetUrlTemplate,
            targetKindPreset: result.targetKindPreset,
          ),
        );
  }

  /// 二次确认后删除指定自定义在线工具
  Future<void> _handleDeleteCustomTool(
    BuildContext context,
    WidgetRef ref,
    CustomOnlineTool tool,
  ) async {
    final bool confirmed = await showDestructiveConfirmDialog(
      context: context,
      title: context.l10n.toolsCustomDeleteTitle,
      content: context.l10n.toolsCustomDeleteContent(tool.name),
      confirmLabel: context.l10n.commonDelete,
    );
    if (confirmed) {
      await ref
          .read(toolsConfigProvider.notifier)
          .deleteCustomOnlineTool(tool.id);
    }
  }

  /// 构建内置/自定义来源小标签
  Widget _buildOriginChip(BuildContext context, {required bool isCustom}) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color bgColor = isCustom
        ? colorScheme.primaryContainer.withValues(alpha: 0.72)
        : colorScheme.surfaceContainerHighest;
    final Color fgColor = isCustom
        ? colorScheme.primary
        : colorScheme.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        isCustom
            ? context.l10n.toolsBadgeCustom
            : context.l10n.toolsBadgeBuiltIn,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: fgColor,
        ),
      ),
    );
  }

  /// 构建单条工具管理行
  Widget _buildToolRow(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required bool enabled,
    required bool isCustom,
    required ValueChanged<bool> onChanged,
    VoidCallback? onEdit,
    VoidCallback? onDelete,
  }) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color iconColor = enabled
        ? colorScheme.primary
        : colorScheme.onSurfaceVariant.withValues(alpha: 0.5);
    final Color titleColor = enabled
        ? colorScheme.onSurface
        : colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      child: Row(
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: enabled
                  ? colorScheme.primaryContainer.withValues(alpha: 0.65)
                  : colorScheme.surfaceContainerHighest.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 17, color: iconColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: titleColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _buildOriginChip(context, isCustom: isCustom),
                  ],
                ),
                if (subtitle.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 11.5,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onEdit != null)
            IconButton(
              tooltip: context.l10n.commonEdit,
              constraints: const BoxConstraints.tightFor(width: 34, height: 34),
              padding: EdgeInsets.zero,
              iconSize: 18,
              color: colorScheme.onSurfaceVariant,
              icon: const Icon(Icons.edit_outlined),
              onPressed: onEdit,
            ),
          if (onDelete != null)
            IconButton(
              tooltip: context.l10n.commonDelete,
              constraints: const BoxConstraints.tightFor(width: 34, height: 34),
              padding: EdgeInsets.zero,
              iconSize: 18,
              color: AppTheme.statusError,
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: onDelete,
            ),
          Transform.scale(
            scale: 0.85,
            child: Switch(value: enabled, onChanged: onChanged),
          ),
        ],
      ),
    );
  }

  /// 构建分组标题
  Widget _buildSectionTitle(BuildContext context, String label) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ToolsConfig config =
        ref.watch(toolsConfigProvider).value ?? const ToolsConfig();
    final Map<String, BuiltInToolMeta> localMeta =
        BuiltInToolsRegistry.buildLocalMetaMap(context.l10n);
    final Map<String, BuiltInToolMeta> onlineMeta =
        BuiltInToolsRegistry.buildOnlineMetaMap(context.l10n);
    final Map<String, CustomOnlineTool> customById = <String, CustomOnlineTool>{
      for (final CustomOnlineTool item in config.customOnlineTools)
        item.id: item,
    };

    final List<String> orderedLocalIds = config.resolveOrderedLocalIds();
    final List<String> orderedOnlineIds = config.resolveOrderedOnlineIds();
    final bool canResetBuiltIn =
        config.localOrder.isNotEmpty ||
        config.disabledLocalIds.isNotEmpty ||
        config.onlineOrder.isNotEmpty ||
        config.disabledOnlineIds.any(BuiltInToolIds.onlineIdSet.contains);

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.78,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              // 顶部标题、恢复默认与新增自定义工具操作栏
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      context.l10n.toolsManageSheetTitle,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (canResetBuiltIn)
                    TextButton(
                      onPressed: () async {
                        await ref
                            .read(toolsConfigProvider.notifier)
                            .resetBuiltInDefaults();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(context.l10n.toolsResetDone),
                            ),
                          );
                        }
                      },
                      child: Text(context.l10n.toolsResetDefaultsButton),
                    ),
                  TextButton.icon(
                    onPressed: () => showAddCustomToolFlow(context, ref),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(context.l10n.commonAdd),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 0, 2, 6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    context.l10n.toolsManageHint,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: <Widget>[
                    _buildSectionTitle(context, context.l10n.toolsSectionLocal),
                    Card(
                      child: Column(
                        children: <Widget>[
                          for (int i = 0; i < orderedLocalIds.length; i += 1)
                            if (localMeta[orderedLocalIds[i]] != null) ...<Widget>[
                              if (i > 0) const Divider(height: 1, indent: 54),
                              _buildToolRow(
                                context,
                                icon: localMeta[orderedLocalIds[i]]!.icon,
                                title: localMeta[orderedLocalIds[i]]!.title,
                                subtitle:
                                    localMeta[orderedLocalIds[i]]!.subtitle,
                                enabled: config.isLocalToolEnabled(
                                  orderedLocalIds[i],
                                ),
                                isCustom: false,
                                onChanged: (bool value) {
                                  ref
                                      .read(toolsConfigProvider.notifier)
                                      .setLocalToolEnabled(
                                        orderedLocalIds[i],
                                        value,
                                      );
                                },
                              ),
                            ],
                        ],
                      ),
                    ),
                    _buildSectionTitle(
                      context,
                      context.l10n.toolsSectionOnline,
                    ),
                    Card(
                      child: Column(
                        children: <Widget>[
                          for (int i = 0; i < orderedOnlineIds.length; i += 1)
                            ..._buildOnlineRowEntry(
                              context: context,
                              ref: ref,
                              index: i,
                              toolId: orderedOnlineIds[i],
                              config: config,
                              onlineMeta: onlineMeta,
                              customById: customById,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 按 ID 解析并构建单条在线工具管理行（区分内置与自定义）
  List<Widget> _buildOnlineRowEntry({
    required BuildContext context,
    required WidgetRef ref,
    required int index,
    required String toolId,
    required ToolsConfig config,
    required Map<String, BuiltInToolMeta> onlineMeta,
    required Map<String, CustomOnlineTool> customById,
  }) {
    final BuiltInToolMeta? builtIn = onlineMeta[toolId];
    if (builtIn != null) {
      return <Widget>[
        if (index > 0) const Divider(height: 1, indent: 54),
        _buildToolRow(
          context,
          icon: builtIn.icon,
          title: builtIn.title,
          subtitle: builtIn.badge ?? builtIn.subtitle,
          enabled: config.isOnlineToolEnabled(toolId),
          isCustom: false,
          onChanged: (bool value) {
            ref
                .read(toolsConfigProvider.notifier)
                .setOnlineToolEnabled(toolId, value);
          },
        ),
      ];
    }

    final CustomOnlineTool? custom = customById[toolId];
    if (custom == null) {
      return const <Widget>[];
    }

    return <Widget>[
      if (index > 0) const Divider(height: 1, indent: 54),
      _buildToolRow(
        context,
        icon: ServiceIconRegistry.resolveIcon(custom.iconKey),
        title: custom.name,
        subtitle: custom.displayHost,
        enabled: config.isOnlineToolEnabled(custom.id),
        isCustom: true,
        onEdit: () => _handleEditCustomTool(context, ref, custom),
        onDelete: () => _handleDeleteCustomTool(context, ref, custom),
        onChanged: (bool value) {
          ref
              .read(toolsConfigProvider.notifier)
              .setOnlineToolEnabled(custom.id, value);
        },
      ),
    ];
  }
}
