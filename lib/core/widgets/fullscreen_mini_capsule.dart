import 'package:material_ui/material_ui.dart';

import 'tab_count_badge.dart';

/// 沉浸全屏模式下的右下角半透明迷你悬浮胶囊
///
/// 统一供工作台与 SSH 终端在全屏态下快速打开切换抽屉或退出全屏。
class FullscreenMiniCapsule extends StatelessWidget {
  /// 构造全屏悬浮胶囊
  const FullscreenMiniCapsule({
    super.key,
    required this.count,
    required this.onOpenSwitcher,
    required this.onExitFullscreen,
  });

  /// 当前已打开标签或会话数量
  final int count;

  /// 打开多标签或会话管理抽屉回调
  final VoidCallback onOpenSwitcher;

  /// 退出沉浸全屏回调
  final VoidCallback onExitFullscreen;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.86),
      elevation: 3,
      borderRadius: BorderRadius.circular(20),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          InkWell(
            borderRadius: const BorderRadius.horizontal(
              left: Radius.circular(20),
            ),
            onTap: onOpenSwitcher,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
              child: TabCountBadge(count: count),
            ),
          ),
          InkWell(
            borderRadius: const BorderRadius.horizontal(
              right: Radius.circular(20),
            ),
            onTap: onExitFullscreen,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 12, 8),
              child: Icon(
                Icons.fullscreen_exit_rounded,
                size: 22,
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
