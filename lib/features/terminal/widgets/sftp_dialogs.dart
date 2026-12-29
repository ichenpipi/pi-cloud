import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_l10n.dart';

/// 通用单行文本输入对话框（用于 SFTP 新建文件夹与重命名）
///
/// 使用独立 [State] 安全托管 [TextEditingController]，避免退场动画期提前释放。
class SftpTextInputDialog extends StatefulWidget {
  /// 构造单行文本输入对话框
  const SftpTextInputDialog({
    super.key,
    required this.title,
    required this.labelText,
    required this.confirmLabel,
    this.initialValue = '',
  });

  /// 对话框标题
  final String title;

  /// 输入框标签
  final String labelText;

  /// 确认按钮文案
  final String confirmLabel;

  /// 初始值
  final String initialValue;

  /// 弹出单行输入对话框，取消返回 `null`
  static Future<String?> show(
    BuildContext context, {
    required String title,
    required String labelText,
    required String confirmLabel,
    String initialValue = '',
  }) {
    return showDialog<String>(
      context: context,
      builder: (BuildContext _) {
        return SftpTextInputDialog(
          title: title,
          labelText: labelText,
          confirmLabel: confirmLabel,
          initialValue: initialValue,
        );
      },
    );
  }

  @override
  State<SftpTextInputDialog> createState() => _SftpTextInputDialogState();
}

/// 单行文本输入对话框状态类
class _SftpTextInputDialogState extends State<SftpTextInputDialog> {
  /// 文本控制器
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(labelText: widget.labelText),
        onSubmitted: (_) => Navigator.of(context).pop(_controller.text.trim()),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// Unix 文件权限（chmod）交互设置对话框
///
/// 支持三位八进制数字输入与 Owner / Group / Other 读、写、执行权限复选框双向同步。
class SftpChmodDialog extends StatefulWidget {
  /// 构造权限修改对话框
  const SftpChmodDialog({
    super.key,
    required this.fileName,
    required this.initialModeBits,
  });

  /// 目标文件或目录名
  final String fileName;

  /// 初始 9 位权限掩码（例如 `0x1A4` 对应 `644`）
  final int initialModeBits;

  /// 弹出权限修改对话框，确认返回新权限位掩码，取消返回 `null`
  static Future<int?> show(
    BuildContext context, {
    required String fileName,
    required int initialModeBits,
  }) {
    return showDialog<int>(
      context: context,
      builder: (BuildContext _) => SftpChmodDialog(
        fileName: fileName,
        initialModeBits: initialModeBits,
      ),
    );
  }

  @override
  State<SftpChmodDialog> createState() => _SftpChmodDialogState();
}

/// 权限修改对话框状态类
class _SftpChmodDialogState extends State<SftpChmodDialog> {
  /// 当前 9 位权限值
  late int _bits;

  /// 八进制输入框控制器
  late final TextEditingController _octalController;

  @override
  void initState() {
    super.initState();
    _bits = widget.initialModeBits & 0x1FF;
    _octalController = TextEditingController(
      text: _bits.toRadixString(8).padLeft(3, '0'),
    );
  }

  @override
  void dispose() {
    _octalController.dispose();
    super.dispose();
  }

  /// 切换指定位并同步更新八进制输入框
  void _toggleBit(int mask) {
    setState(() {
      _bits ^= mask;
      _octalController.text = _bits.toRadixString(8).padLeft(3, '0');
    });
  }

  /// 从三位八进制文本更新权限位
  void _onOctalChanged(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.length != 3) {
      return;
    }

    final int? parsed = int.tryParse(trimmed, radix: 8);
    if (parsed == null || parsed < 0 || parsed > 0x1FF) {
      return;
    }

    setState(() {
      _bits = parsed;
    });
  }

  /// 构建单组角色（所有者/用户组/其他）的 r/w/x 勾选行
  Widget _buildRoleRow({
    required String label,
    required int readMask,
    required int writeMask,
    required int execMask,
  }) {
    return Row(
      children: <Widget>[
        SizedBox(width: 60, child: Text(label)),
        Checkbox(
          value: (_bits & readMask) != 0,
          visualDensity: VisualDensity.compact,
          onChanged: (_) => _toggleBit(readMask),
        ),
        Text(context.l10n.sftpChmodRead),
        Checkbox(
          value: (_bits & writeMask) != 0,
          visualDensity: VisualDensity.compact,
          onChanged: (_) => _toggleBit(writeMask),
        ),
        Text(context.l10n.sftpChmodWrite),
        Checkbox(
          value: (_bits & execMask) != 0,
          visualDensity: VisualDensity.compact,
          onChanged: (_) => _toggleBit(execMask),
        ),
        Text(context.l10n.sftpChmodExec),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.l10n.sftpChmodTitle(widget.fileName)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            controller: _octalController,
            keyboardType: TextInputType.number,
            maxLength: 3,
            style: const TextStyle(fontFamily: 'monospace'),
            decoration: InputDecoration(
              labelText: context.l10n.sftpChmodOctalLabel,
              counterText: '',
              isDense: true,
            ),
            onChanged: _onOctalChanged,
          ),
          const SizedBox(height: 12),
          _buildRoleRow(
            label: context.l10n.sftpChmodOwner,
            readMask: 1 << 8,
            writeMask: 1 << 7,
            execMask: 1 << 6,
          ),
          _buildRoleRow(
            label: context.l10n.sftpChmodGroup,
            readMask: 1 << 5,
            writeMask: 1 << 4,
            execMask: 1 << 3,
          ),
          _buildRoleRow(
            label: context.l10n.sftpChmodOthers,
            readMask: 1 << 2,
            writeMask: 1 << 1,
            execMask: 1 << 0,
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_bits),
          child: Text(context.l10n.sftpChmodApply),
        ),
      ],
    );
  }
}
