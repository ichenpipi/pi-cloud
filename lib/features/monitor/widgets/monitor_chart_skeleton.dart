import 'package:material_ui/material_ui.dart';

/// 监控详情页首次加载时的趋势图骨架占位卡片组
///
/// 按真实折线图卡片的标题栏、均值峰值行、120dp 绘图区与时间轴高度比例渲染四张占位卡片，
/// 在数据拉取完成切换为真实图表时保持版面稳定，并响应系统无障碍减少动画设置。
class MonitorChartSkeletonGroup extends StatefulWidget {
  /// 构造趋势图骨架占位卡片组
  const MonitorChartSkeletonGroup({super.key});

  @override
  State<MonitorChartSkeletonGroup> createState() =>
      _MonitorChartSkeletonGroupState();
}

/// 趋势图骨架占位卡片组状态类
class _MonitorChartSkeletonGroupState extends State<MonitorChartSkeletonGroup>
    with SingleTickerProviderStateMixin {
  /// 驱动骨架呼吸透明度的动画控制器
  late final AnimationController _pulseController;

  /// 映射后的平滑透明度动画
  late final Animation<double> _opacityAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
    _opacityAnimation = Tween<double>(begin: 0.45, end: 0.92).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 根据系统与应用的无障碍减少动画状态启停呼吸动画
    final bool disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      if (_pulseController.isAnimating) {
        _pulseController.stop();
      }
      _pulseController.value = 0.7;
    } else if (!_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  /// 构建单条圆角占位色块
  Widget _buildBar({
    required double height,
    required Color color,
    double? width,
    double radius = 5,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }

  /// 构建单张与趋势折线图卡片等比例的骨架卡片
  Widget _buildSkeletonCard({
    required Color barColor,
    required Color canvasColor,
    required double titleWidth,
    bool showTrafficFooter = false,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                _buildBar(width: titleWidth, height: 14, color: barColor),
                const Spacer(),
                _buildBar(width: 68, height: 13, color: barColor),
              ],
            ),
            const SizedBox(height: 6),
            _buildBar(width: 136, height: 11, color: barColor),
            const SizedBox(height: 10),
            _buildBar(height: 120, color: canvasColor, radius: 10),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                _buildBar(width: 34, height: 10, color: barColor, radius: 4),
                _buildBar(width: 34, height: 10, color: barColor, radius: 4),
                _buildBar(width: 34, height: 10, color: barColor, radius: 4),
              ],
            ),
            if (showTrafficFooter) ...<Widget>[
              const SizedBox(height: 10),
              _buildBar(height: 48, color: canvasColor, radius: 10),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 按浅色与深色模式提取柔和的骨架条与画布底色
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isDark = theme.brightness == Brightness.dark;
    final Color barColor = colorScheme.surfaceContainerHighest.withValues(
      alpha: isDark ? 0.65 : 0.9,
    );
    final Color canvasColor = colorScheme.surfaceContainerHighest.withValues(
      alpha: isDark ? 0.35 : 0.55,
    );

    // 按 CPU、内存、磁盘、网络四张图表的版面顺序渲染呼吸骨架卡片
    return FadeTransition(
      opacity: _opacityAnimation,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _buildSkeletonCard(
            barColor: barColor,
            canvasColor: canvasColor,
            titleWidth: 168,
          ),
          const SizedBox(height: 10),
          _buildSkeletonCard(
            barColor: barColor,
            canvasColor: canvasColor,
            titleWidth: 86,
          ),
          const SizedBox(height: 10),
          _buildSkeletonCard(
            barColor: barColor,
            canvasColor: canvasColor,
            titleWidth: 86,
          ),
          const SizedBox(height: 10),
          _buildSkeletonCard(
            barColor: barColor,
            canvasColor: canvasColor,
            titleWidth: 74,
            showTrafficFooter: true,
          ),
        ],
      ),
    );
  }
}
