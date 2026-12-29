import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/di_providers.dart';
import '../../core/utils/id_generator.dart';
import '../../data/models/tools_config.dart';

/// 网络诊断工具箱配置状态控制器
///
/// 负责串行维护本地诊断与在线检测的展示顺序、启用/禁用开关、自定义在线工具的增删改
/// 以及一键恢复内置工具默认状态。
class ToolsConfigNotifier extends AsyncNotifier<ToolsConfig> {
  /// 串行化持久化写入队列，防止连续操作互相覆盖
  Future<void> _mutationQueue = Future<void>.value();

  @override
  Future<ToolsConfig> build() async {
    return ref.read(toolsRepositoryProvider).loadConfig();
  }

  /// 将涉及读写提交的变更排入串行队列执行
  Future<T> _enqueueMutation<T>(Future<T> Function() action) {
    final Future<T> task = _mutationQueue.then((_) => action());
    _mutationQueue = task.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return task;
  }

  /// 在工具 ID 列表中将 [draggedId] 移动至 [targetId] 当前所在的槽位
  ///
  /// 任一标识不存在或两者相同时返回 `null`。
  List<String>? _moveIdToTarget(
    List<String> orderedIds,
    String draggedId,
    String targetId,
  ) {
    if (draggedId == targetId) {
      return null;
    }

    final int fromIndex = orderedIds.indexOf(draggedId);
    final int toIndex = orderedIds.indexOf(targetId);
    if (fromIndex < 0 || toIndex < 0) {
      return null;
    }

    final List<String> next = List<String>.from(orderedIds);
    final String moved = next.removeAt(fromIndex);
    next.insert(toIndex, moved);
    return next;
  }

  /// 将本地诊断工具 [draggedId] 拖拽移动至 [targetId] 所在位置并持久化
  Future<bool> reorderLocalTools({
    required String draggedId,
    required String targetId,
  }) {
    return _enqueueMutation<bool>(() async {
      final ToolsConfig current = await future;
      final List<String>? nextOrder = _moveIdToTarget(
        current.resolveOrderedLocalIds(),
        draggedId,
        targetId,
      );
      if (nextOrder == null) {
        return false;
      }

      await _commit(current.copyWith(localOrder: nextOrder));
      return true;
    });
  }

  /// 将在线检测工具 [draggedId] 拖拽移动至 [targetId] 所在位置并持久化
  Future<bool> reorderOnlineTools({
    required String draggedId,
    required String targetId,
  }) {
    return _enqueueMutation<bool>(() async {
      final ToolsConfig current = await future;
      final List<String>? nextOrder = _moveIdToTarget(
        current.resolveOrderedOnlineIds(),
        draggedId,
        targetId,
      );
      if (nextOrder == null) {
        return false;
      }

      await _commit(current.copyWith(onlineOrder: nextOrder));
      return true;
    });
  }

  /// 启用或禁用指定的内置本地诊断工具
  Future<void> setLocalToolEnabled(String toolId, bool enabled) {
    return _enqueueMutation<void>(() async {
      if (!BuiltInToolIds.localIdSet.contains(toolId)) {
        return;
      }

      final ToolsConfig current = await future;
      final Set<String> nextDisabled = Set<String>.from(
        current.disabledLocalIds,
      );
      if (enabled) {
        nextDisabled.remove(toolId);
      } else {
        nextDisabled.add(toolId);
      }

      if (nextDisabled.length == current.disabledLocalIds.length) {
        return;
      }

      await _commit(current.copyWith(disabledLocalIds: nextDisabled));
    });
  }

  /// 启用或禁用指定的在线检测工具（同时支持内置与自定义工具）
  Future<void> setOnlineToolEnabled(String toolId, bool enabled) {
    return _enqueueMutation<void>(() async {
      final ToolsConfig current = await future;
      final bool isKnown =
          BuiltInToolIds.onlineIdSet.contains(toolId) ||
          current.customOnlineTools.any(
            (CustomOnlineTool item) => item.id == toolId,
          );
      if (!isKnown) {
        return;
      }

      final Set<String> nextDisabled = Set<String>.from(
        current.disabledOnlineIds,
      );
      if (enabled) {
        nextDisabled.remove(toolId);
      } else {
        nextDisabled.add(toolId);
      }

      if (nextDisabled.length == current.disabledOnlineIds.length) {
        return;
      }

      await _commit(current.copyWith(disabledOnlineIds: nextDisabled));
    });
  }

  /// 新增一条自定义在线检测工具并追加至在线工具列表末尾
  Future<CustomOnlineTool?> addCustomOnlineTool({
    required String name,
    required String url,
    String subtitle = '',
    String iconKey = 'public',
    String targetUrlTemplate = '',
    String targetKindPreset = CustomToolTargetPreset.all,
  }) {
    // 校验名称、首页 URL 与目标跳转模板合法性
    final String cleanName = name.trim();
    final String cleanUrl = url.trim();
    final String cleanTemplate = targetUrlTemplate.trim();
    if (cleanName.isEmpty ||
        !CustomOnlineTool.isValidHttpUrl(cleanUrl) ||
        !CustomOnlineTool.isValidTargetTemplate(cleanTemplate)) {
      return Future<CustomOnlineTool?>.value(null);
    }

    // 串行生成唯一标识并追加至在线工具列表末尾落盘
    return _enqueueMutation<CustomOnlineTool?>(() async {
      final ToolsConfig current = await future;
      final CustomOnlineTool created = CustomOnlineTool(
        id: IdGenerator.uuidV4(),
        name: cleanName,
        url: cleanUrl,
        subtitle: subtitle.trim(),
        iconKey: iconKey.trim().isEmpty ? 'public' : iconKey.trim(),
        targetUrlTemplate: cleanTemplate,
        targetKindPreset: CustomToolTargetPreset.normalize(targetKindPreset),
      );

      final List<String> nextOrder = <String>[
        ...current.resolveOrderedOnlineIds(),
        created.id,
      ];
      await _commit(
        current.copyWith(
          customOnlineTools: <CustomOnlineTool>[
            ...current.customOnlineTools,
            created,
          ],
          onlineOrder: nextOrder,
        ),
      );
      return created;
    });
  }

  /// 更新已有自定义在线检测工具（内置工具不可通过此接口修改）
  Future<bool> updateCustomOnlineTool(CustomOnlineTool updated) {
    // 校验更新后的名称、URL 与目标模板合法性
    final String cleanName = updated.name.trim();
    final String cleanUrl = updated.url.trim();
    final String cleanTemplate = updated.targetUrlTemplate.trim();
    if (cleanName.isEmpty ||
        !CustomOnlineTool.isValidHttpUrl(cleanUrl) ||
        !CustomOnlineTool.isValidTargetTemplate(cleanTemplate)) {
      return Future<bool>.value(false);
    }

    // 在串行队列中替换目标自定义工具条目并持久化
    return _enqueueMutation<bool>(() async {
      final ToolsConfig current = await future;
      bool found = false;
      final List<CustomOnlineTool> nextCustom = current.customOnlineTools.map((
        CustomOnlineTool item,
      ) {
        if (item.id == updated.id) {
          found = true;
          return updated.copyWith(
            name: cleanName,
            url: cleanUrl,
            subtitle: updated.subtitle.trim(),
            iconKey: updated.iconKey.trim().isEmpty
                ? 'public'
                : updated.iconKey.trim(),
            targetUrlTemplate: cleanTemplate,
            targetKindPreset: CustomToolTargetPreset.normalize(
              updated.targetKindPreset,
            ),
          );
        }

        return item;
      }).toList();

      if (!found) {
        return false;
      }

      await _commit(current.copyWith(customOnlineTools: nextCustom));
      return true;
    });
  }

  /// 删除指定自定义在线工具（拒绝删除内置工具，同时清理排序与禁用残留引用）
  Future<bool> deleteCustomOnlineTool(String toolId) {
    // 内置工具仅支持禁用与排序，禁止删除
    if (BuiltInToolIds.localIdSet.contains(toolId) ||
        BuiltInToolIds.onlineIdSet.contains(toolId)) {
      return Future<bool>.value(false);
    }

    // 串行移除目标工具并清理排序与禁用列表中的残留引用
    return _enqueueMutation<bool>(() async {
      final ToolsConfig current = await future;
      final List<CustomOnlineTool> remaining = current.customOnlineTools
          .where((CustomOnlineTool item) => item.id != toolId)
          .toList();
      if (remaining.length == current.customOnlineTools.length) {
        return false;
      }

      final List<String> nextOrder = current.onlineOrder
          .where((String id) => id != toolId)
          .toList();
      final Set<String> nextDisabled = Set<String>.from(
        current.disabledOnlineIds,
      )..remove(toolId);

      await _commit(
        current.copyWith(
          customOnlineTools: remaining,
          onlineOrder: nextOrder,
          disabledOnlineIds: nextDisabled,
        ),
      );
      return true;
    });
  }

  /// 恢复全部内置工具的默认顺序并重新启用所有内置工具（保留用户自定义在线工具）
  Future<void> resetBuiltInDefaults() {
    return _enqueueMutation<void>(() async {
      final ToolsConfig current = await future;
      final Set<String> customIds = current.customOnlineTools
          .map((CustomOnlineTool item) => item.id)
          .toSet();
      final Set<String> keptDisabledCustom = current.disabledOnlineIds
          .where(customIds.contains)
          .toSet();

      await _commit(
        ToolsConfig(
          localOrder: const <String>[],
          disabledLocalIds: const <String>{},
          onlineOrder: const <String>[],
          disabledOnlineIds: keptDisabledCustom,
          customOnlineTools: current.customOnlineTools,
        ),
      );
    });
  }

  /// 持久化最新配置并同步内存状态
  Future<void> _commit(ToolsConfig next) async {
    await ref.read(toolsRepositoryProvider).saveConfig(next);
    state = AsyncData<ToolsConfig>(next);
  }
}

/// 网络诊断工具箱配置 Provider
final AsyncNotifierProvider<ToolsConfigNotifier, ToolsConfig>
toolsConfigProvider = AsyncNotifierProvider<ToolsConfigNotifier, ToolsConfig>(
  ToolsConfigNotifier.new,
);
