import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../services/lan_scanner_service.dart';

/// 局域网探测端口可视化编辑器
///
/// 以可移除端口标签（附带常见服务名提示）、场景一键预设、纯数字快捷添加框与可展开常用端口速选池
/// 替代手写逗号分隔文本，适用于列表扫描卡片与拓扑模式参数抽屉。
class LanPortSelector extends StatefulWidget {
  /// 构造可视化端口编辑器
  const LanPortSelector({
    super.key,
    required this.selectedPorts,
    required this.enabled,
    required this.onChanged,
  });

  /// 当前已选中的去重端口列表
  final List<int> selectedPorts;

  /// 是否允许编辑（扫描进行中时禁用交互）
  final bool enabled;

  /// 端口集合变更回调（返回升序去重后的新列表）
  final ValueChanged<List<int>> onChanged;

  @override
  State<LanPortSelector> createState() => _LanPortSelectorState();
}

/// 可视化端口编辑器状态类
class _LanPortSelectorState extends State<LanPortSelector> {
  /// 自定义端口号输入框控制器
  final TextEditingController _inputController = TextEditingController();

  /// 是否展开常用端口速选目录
  bool _catalogExpanded = false;

  /// 自定义添加框的校验错误文案
  String _inputError = '';

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  /// 格式化端口号及其可选的常见服务简称（如 `22 SSH`）
  String _formatPortChipLabel(int port) {
    final String? serviceName = LanScannerService.wellKnownPortLabel(port);
    if (serviceName == null || serviceName.isEmpty) {
      return '$port';
    }

    return '$port $serviceName';
  }

  /// 更新已选端口并保持升序去重
  void _emitSortedPorts(Iterable<int> ports) {
    final List<int> next = ports.toSet().toList()..sort();
    widget.onChanged(next);
  }

  /// 移除单个已选端口
  void _removePort(int port) {
    if (!widget.enabled) {
      return;
    }

    _emitSortedPorts(
      widget.selectedPorts.where((int item) => item != port),
    );
  }

  /// 切换常用速选目录中某个端口的勾选状态
  void _toggleCatalogPort(int port) {
    if (!widget.enabled) {
      return;
    }

    final Set<int> next = widget.selectedPorts.toSet();
    if (next.contains(port)) {
      next.remove(port);
    } else {
      next.add(port);
    }

    setState(() {
      _inputError = '';
    });
    _emitSortedPorts(next);
  }

  /// 应用指定场景预设端口集合
  void _applyPreset(List<int> presetPorts) {
    if (!widget.enabled) {
      return;
    }

    setState(() {
      _inputError = '';
    });
    _emitSortedPorts(presetPorts);
  }

  /// 解析输入框中的单个或多个端口号并合并进已选列表
  void _addPortsFromInput() {
    if (!widget.enabled) {
      return;
    }

    final String raw = _inputController.text.trim();
    if (raw.isEmpty) {
      return;
    }

    final List<int> parsed = LanScannerService.parsePortList(raw);
    if (parsed.isEmpty) {
      setState(() {
        _inputError = context.l10n.toolsLanInvalidPorts;
      });
      return;
    }

    _inputController.clear();
    setState(() {
      _inputError = '';
    });
    _emitSortedPorts(<int>[...widget.selectedPorts, ...parsed]);
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Set<int> selectedSet = widget.selectedPorts.toSet();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // 标题行：已选端口计数、展开速选开关与清空动作
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                context.l10n.toolsLanSelectedPortsLabel(
                  widget.selectedPorts.length,
                ),
                style: textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                minimumSize: const Size(0, 28),
              ),
              onPressed: () {
                setState(() {
                  _catalogExpanded = !_catalogExpanded;
                });
              },
              icon: Icon(
                _catalogExpanded
                    ? Icons.expand_less_rounded
                    : Icons.grid_view_rounded,
                size: 15,
              ),
              label: Text(
                context.l10n.toolsLanQuickPortsCatalog,
                style: const TextStyle(fontSize: 12),
              ),
            ),
            if (widget.selectedPorts.isNotEmpty)
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: const Size(0, 28),
                  foregroundColor: colorScheme.onSurfaceVariant,
                ),
                onPressed: widget.enabled
                    ? () => _emitSortedPorts(const <int>[])
                    : null,
                child: Text(
                  context.l10n.toolsLanClearPorts,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),

        // 场景一键预设栏
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            ActionChip(
              visualDensity: const VisualDensity(horizontal: -3, vertical: -3),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              label: Text(
                context.l10n.toolsLanPresetCommon,
                style: const TextStyle(fontSize: 11.5),
              ),
              onPressed: widget.enabled
                  ? () => _applyPreset(LanScannerService.defaultLanScanPorts)
                  : null,
            ),
            ActionChip(
              visualDensity: const VisualDensity(horizontal: -3, vertical: -3),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              label: Text(
                context.l10n.toolsLanPresetWeb,
                style: const TextStyle(fontSize: 11.5),
              ),
              onPressed: widget.enabled
                  ? () => _applyPreset(LanScannerService.webManagePorts)
                  : null,
            ),
            ActionChip(
              visualDensity: const VisualDensity(horizontal: -3, vertical: -3),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              label: Text(
                context.l10n.toolsLanPresetRemote,
                style: const TextStyle(fontSize: 11.5),
              ),
              onPressed: widget.enabled
                  ? () => _applyPreset(LanScannerService.remoteAccessPorts)
                  : null,
            ),
            ActionChip(
              visualDensity: const VisualDensity(horizontal: -3, vertical: -3),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              label: Text(
                context.l10n.toolsLanPresetStorageMedia,
                style: const TextStyle(fontSize: 11.5),
              ),
              onPressed: widget.enabled
                  ? () => _applyPreset(LanScannerService.storageMediaPorts)
                  : null,
            ),
          ],
        ),
        const SizedBox(height: 8),

        // 已选端口可视化标签容器（支持一键删除单个端口）
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: colorScheme.outlineVariant.withValues(alpha: 0.7),
            ),
          ),
          child: widget.selectedPorts.isEmpty
              ? Text(
                  context.l10n.toolsLanEmptyPortsHint,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                )
              : Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: widget.selectedPorts.map((int port) {
                    return InputChip(
                      label: Text(
                        _formatPortChipLabel(port),
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      visualDensity: const VisualDensity(
                        horizontal: -3,
                        vertical: -3,
                      ),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      deleteIcon: const Icon(Icons.close_rounded, size: 14),
                      onDeleted: widget.enabled
                          ? () => _removePort(port)
                          : null,
                      isEnabled: widget.enabled,
                    );
                  }).toList(),
                ),
        ),
        const SizedBox(height: 8),

        // 纯数字快速添加端口行
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Expanded(
              child: TextField(
                controller: _inputController,
                enabled: widget.enabled,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  hintText: context.l10n.toolsLanAddPortHint,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                onChanged: (_) {
                  if (_inputError.isNotEmpty) {
                    setState(() {
                      _inputError = '';
                    });
                  }
                },
                onSubmitted: (_) => _addPortsFromInput(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                minimumSize: const Size(0, 40),
              ),
              onPressed: widget.enabled ? _addPortsFromInput : null,
              icon: const Icon(Icons.add_rounded, size: 17),
              label: Text(context.l10n.toolsLanAddPortButton),
            ),
          ],
        ),
        if (_inputError.isNotEmpty) ...<Widget>[
          const SizedBox(height: 4),
          Text(
            _inputError,
            style: textTheme.bodySmall?.copyWith(
              color: AppTheme.statusError,
              fontSize: 11.5,
            ),
          ),
        ],

        // 可展开的常用端口一键勾选目录
        if (_catalogExpanded) ...<Widget>[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: colorScheme.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: LanScannerService.quickTogglePortCatalog.map((
                int port,
              ) {
                final bool selected = selectedSet.contains(port);
                return FilterChip(
                  label: Text(
                    _formatPortChipLabel(port),
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                    ),
                  ),
                  selected: selected,
                  showCheckmark: false,
                  visualDensity: const VisualDensity(
                    horizontal: -3,
                    vertical: -3,
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onSelected: widget.enabled
                      ? (_) => _toggleCatalogPort(port)
                      : null,
                );
              }).toList(),
            ),
          ),
        ],
      ],
    );
  }
}
