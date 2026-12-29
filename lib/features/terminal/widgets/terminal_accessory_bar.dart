import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xterm3/xterm.dart';

import '../../../core/l10n/app_l10n.dart';

/// 手机终端专属快捷按键条
///
/// 提供软键盘缺失的控制键（`ESC`、`TAB`、粘滞 `CTRL`/`ALT`、方向键、
/// `HOME`/`END`/`PGUP`/`PGDN`、常用中断与符号及粘贴），方向键支持长按连发。
class TerminalAccessoryBar extends StatelessWidget {
  /// 构造快捷按键条
  const TerminalAccessoryBar({
    super.key,
    required this.ctrlActive,
    required this.altActive,
    required this.onToggleCtrl,
    required this.onToggleAlt,
    required this.onSendKey,
    required this.onSendRawText,
    required this.onPasteText,
  });

  /// `CTRL` 粘滞键当前是否激活
  final bool ctrlActive;

  /// `ALT` 粘滞键当前是否激活
  final bool altActive;

  /// 切换 `CTRL` 粘滞状态回调
  final VoidCallback onToggleCtrl;

  /// 切换 `ALT` 粘滞状态回调
  final VoidCallback onToggleAlt;

  /// 发送特殊功能键回调
  final void Function(TerminalKey key, {bool ctrl, bool alt}) onSendKey;

  /// 发送原始字符/控制序列回调
  final void Function(String text) onSendRawText;

  /// 粘贴剪贴板文本回调
  final void Function(String text) onPasteText;

  /// 读取系统剪贴板并粘贴至终端
  Future<void> _handlePaste(BuildContext context) async {
    final ClipboardData? clip = await Clipboard.getData(Clipboard.kTextPlain);
    final String text = clip?.text ?? '';
    if (text.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.commonClipboardEmpty)),
        );
      }
      return;
    }

    onPasteText(text);
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        border: Border(
          top: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.35),
            width: 0.6,
          ),
        ),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        children: <Widget>[
          _KeyChip(
            label: 'ESC',
            onTap: () => onSendKey(TerminalKey.escape),
          ),
          _KeyChip(
            label: 'TAB',
            onTap: () => onSendKey(TerminalKey.tab),
          ),
          _KeyChip(
            label: 'CTRL',
            active: ctrlActive,
            onTap: onToggleCtrl,
          ),
          _KeyChip(
            label: 'ALT',
            active: altActive,
            onTap: onToggleAlt,
          ),
          _KeyChip(
            label: '^C',
            onTap: () => onSendRawText('\x03'),
          ),
          _KeyChip(
            label: '^D',
            onTap: () => onSendRawText('\x04'),
          ),
          _KeyChip(
            label: '^L',
            onTap: () => onSendRawText('\x0c'),
          ),
          _KeyChip(
            label: '↑',
            repeatable: true,
            onTap: () => onSendKey(TerminalKey.arrowUp),
          ),
          _KeyChip(
            label: '↓',
            repeatable: true,
            onTap: () => onSendKey(TerminalKey.arrowDown),
          ),
          _KeyChip(
            label: '←',
            repeatable: true,
            onTap: () => onSendKey(TerminalKey.arrowLeft),
          ),
          _KeyChip(
            label: '→',
            repeatable: true,
            onTap: () => onSendKey(TerminalKey.arrowRight),
          ),
          _KeyChip(
            label: 'HOME',
            onTap: () => onSendKey(TerminalKey.home),
          ),
          _KeyChip(
            label: 'END',
            onTap: () => onSendKey(TerminalKey.end),
          ),
          _KeyChip(
            label: 'PGUP',
            onTap: () => onSendKey(TerminalKey.pageUp),
          ),
          _KeyChip(
            label: 'PGDN',
            onTap: () => onSendKey(TerminalKey.pageDown),
          ),
          _KeyChip(label: '-', onTap: () => onSendRawText('-')),
          _KeyChip(label: '/', onTap: () => onSendRawText('/')),
          _KeyChip(label: '|', onTap: () => onSendRawText('|')),
          _KeyChip(label: '~', onTap: () => onSendRawText('~')),
          _KeyChip(
            label: context.l10n.commonPaste,
            onTap: () => _handlePaste(context),
          ),
        ],
      ),
    );
  }
}

/// 单个紧凑终端按键胶囊（可选长按连续触发）
class _KeyChip extends StatefulWidget {
  /// 构造终端按键胶囊
  const _KeyChip({
    required this.label,
    required this.onTap,
    this.active = false,
    this.repeatable = false,
  });

  /// 按键展示文本
  final String label;

  /// 点击或连发触发回调
  final VoidCallback onTap;

  /// 是否处于粘滞高亮状态
  final bool active;

  /// 是否支持长按连续触发
  final bool repeatable;

  @override
  State<_KeyChip> createState() => _KeyChipState();
}

/// 终端按键胶囊状态类
class _KeyChipState extends State<_KeyChip> {
  /// 长按连发定时器
  Timer? _repeatTimer;

  @override
  void dispose() {
    _stopRepeat();
    super.dispose();
  }

  /// 开启长按连发定时器
  void _startRepeat() {
    if (!widget.repeatable) {
      return;
    }

    _stopRepeat();
    widget.onTap();
    _repeatTimer = Timer.periodic(const Duration(milliseconds: 110), (_) {
      widget.onTap();
    });
  }

  /// 停止长按连发定时器
  void _stopRepeat() {
    _repeatTimer?.cancel();
    _repeatTimer = null;
  }

  @override
  Widget build(BuildContext context) {
    final Color activeBg = Theme.of(context).colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.only(right: 5),
      child: GestureDetector(
        onLongPressStart: widget.repeatable ? (_) => _startRepeat() : null,
        onLongPressEnd: widget.repeatable ? (_) => _stopRepeat() : null,
        onLongPressCancel: widget.repeatable ? _stopRepeat : null,
        child: Material(
          color: widget.active ? activeBg : const Color(0xFF242B35),
          borderRadius: BorderRadius.circular(6),
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: widget.onTap,
            child: Container(
              constraints: const BoxConstraints(minWidth: 36),
              padding: const EdgeInsets.symmetric(horizontal: 9),
              alignment: Alignment.center,
              child: Text(
                widget.label,
                style: TextStyle(
                  color: widget.active ? Colors.white : const Color(0xFFE6EDF3),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
