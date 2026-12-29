import 'dart:async';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// 按 `ReorderableListView.onReorderItem` 索引约定重排列表元素并返回新列表
///
/// [oldIndex] 与 [newIndex] 均为 `0 .. source.length - 1` 范围内的最终下标
/// （`onReorderItem` 已预先完成移除项偏移修正）。任一索引越界或未产生位移时返回 `null`。
List<T>? reorderListItem<T>(List<T> source, int oldIndex, int newIndex) {
  // 校验起止索引合法性及是否发生实际位移
  if (oldIndex < 0 ||
      oldIndex >= source.length ||
      newIndex < 0 ||
      newIndex >= source.length ||
      oldIndex == newIndex) {
    return null;
  }

  // 构造重排后的副本，避免原地修改入参列表
  final List<T> reordered = List<T>.from(source);
  final T moved = reordered.removeAt(oldIndex);
  reordered.insert(newIndex, moved);
  return reordered;
}

/// 触发长按起拖时的中等强度触觉反馈
void triggerReorderHaptic() {
  HapticFeedback.mediumImpact();
}

/// 构建统一的 Material 3 拖拽浮起代理装饰器
///
/// 当 [elevateCard] 为 `true`（默认）时，通过临时覆盖子树的 `CardThemeData`
/// 为卡片本身平滑增加阴影与轻微缩放，避免在卡片底部间距处露出额外阴影或直角底色；
/// 当 [elevateCard] 为 `false` 时，直接在带圆角的表面 `Material` 上应用浮起阴影，
/// 适用于非 `Card` 包装的紧凑列表项。
Widget buildAppReorderProxyDecorator(
  Widget child,
  int index,
  Animation<double> animation, {
  double borderRadius = 16,
  bool elevateCard = true,
  Color? surfaceColor,
}) {
  return AnimatedBuilder(
    animation: animation,
    builder: (BuildContext context, Widget? animatedChild) {
      // 计算平滑动画进度并尊重系统减少动画偏好
      final double progress = Curves.easeInOut.transform(animation.value);
      final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
      final double elevation = lerpDouble(0, 8, progress) ?? 8;
      final double scale = reduceMotion
          ? 1.0
          : (lerpDouble(1.0, 1.015, progress) ?? 1.015);
      final ThemeData theme = Theme.of(context);
      final Color shadowColor = theme.colorScheme.shadow.withValues(
        alpha: 0.32,
      );

      // 对卡片型列表项通过覆盖 CardTheme 在卡片本体呈现圆角阴影
      if (elevateCard) {
        final ThemeData liftedTheme = theme.copyWith(
          cardTheme: theme.cardTheme.copyWith(
            elevation: elevation,
            shadowColor: shadowColor,
          ),
        );
        return Transform.scale(
          scale: scale,
          child: Theme(
            data: liftedTheme,
            child: Material(
              type: MaterialType.transparency,
              child: animatedChild,
            ),
          ),
        );
      }

      // 对非卡片型紧凑行直接以圆角 Material 承载浮起阴影
      final Color resolvedColor =
          surfaceColor ?? theme.colorScheme.surfaceContainerHigh;
      return Transform.scale(
        scale: scale,
        child: Material(
          color: resolvedColor,
          elevation: elevation,
          shadowColor: shadowColor,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
          ),
          child: animatedChild,
        ),
      );
    },
    child: child,
  );
}

/// 拖拽接近列表视口上下边缘时的自动平滑滚动控制器
///
/// 供跨分类服务拖拽与二维工具网格拖拽共用，在指针靠近容器上下边缘时以 60fps
/// 驱动绑定 [ScrollController] 滚动，松手或离开边缘区自动停止定时器。
class ReorderEdgeAutoScroller {
  /// 构造边缘自动滚动控制器
  ReorderEdgeAutoScroller({
    required this.scrollController,
    required this.viewportKey,
    this.edgeThreshold = 80.0,
    this.maxStepPerFrame = 14.0,
  });

  /// 被驱动滚动的列表控制器
  final ScrollController scrollController;

  /// 目标可滚动视口区域的全局 Key
  final GlobalKey viewportKey;

  /// 触发自动滚动的上下边缘热区高度（逻辑像素）
  final double edgeThreshold;

  /// 每帧允许的最大滚动步进（逻辑像素）
  final double maxStepPerFrame;

  /// 自动滚动定时器
  Timer? _timer;

  /// 当前每帧滚动增量（负值向上，正值向下，`0` 表示停止）
  double _velocity = 0;

  /// 根据当前拖拽事件更新自动滚动速度
  void handleDragUpdate(DragUpdateDetails details) {
    handleGlobalPosition(details.globalPosition);
  }

  /// 根据当前拖拽指针全局坐标更新自动滚动速度
  void handleGlobalPosition(Offset globalPosition) {
    // 校验滚动视图与渲染盒是否就绪
    if (!scrollController.hasClients) {
      stop();
      return;
    }

    final RenderBox? renderBox =
        viewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) {
      stop();
      return;
    }

    // 计算指针在视口内的相对纵向位置并映射到边缘滚动速率
    final double localY = renderBox.globalToLocal(globalPosition).dy;
    final double height = renderBox.size.height;
    double nextVelocity = 0;

    if (localY < edgeThreshold) {
      final double factor = ((edgeThreshold - localY) / edgeThreshold).clamp(
        0.15,
        1.0,
      );
      nextVelocity = -maxStepPerFrame * factor;
    } else if (localY > height - edgeThreshold) {
      final double factor = ((localY - (height - edgeThreshold)) / edgeThreshold)
          .clamp(0.15, 1.0);
      nextVelocity = maxStepPerFrame * factor;
    }

    _velocity = nextVelocity;
    if (_velocity == 0) {
      stop();
      return;
    }

    // 启动周期定时器执行平滑滚动
    _timer ??= Timer.periodic(
      const Duration(milliseconds: 16),
      (_) => _tick(),
    );
  }

  /// 单帧推进一步滚动偏移，到达边界后自动停止
  void _tick() {
    if (!scrollController.hasClients || _velocity == 0) {
      stop();
      return;
    }

    final ScrollPosition position = scrollController.position;
    final double target = (position.pixels + _velocity).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((target - position.pixels).abs() < 0.5) {
      return;
    }

    scrollController.jumpTo(target);
  }

  /// 立即停止边缘自动滚动并清理定时器
  void stop() {
    _velocity = 0;
    _timer?.cancel();
    _timer = null;
  }

  /// 释放内部定时器资源
  void dispose() {
    stop();
  }
}
