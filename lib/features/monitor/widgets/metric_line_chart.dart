import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_l10n.dart';

/// 折线图单点采样数据
class MetricChartPoint {
  /// 构造图表采样点
  const MetricChartPoint({required this.timestamp, required this.value});

  /// 采样时间戳
  final DateTime timestamp;

  /// 采样数值
  final double value;
}

/// 折线图单条曲线序列定义
class MetricChartSeries {
  /// 构造单条曲线序列
  const MetricChartSeries({
    required this.label,
    required this.color,
    required this.points,
    this.prefix = '',
  });

  /// 序列图例名称（如 `下载`、`上传`）
  final String label;

  /// 折线与渐变填充颜色
  final Color color;

  /// 按时间升序排列的数据点
  final List<MetricChartPoint> points;

  /// 数值展示前缀符号（如 `↓`、`↑`）
  final String prefix;
}

/// 纯 Flutter 原生交互式折线图卡片组件
///
/// 使用 [CustomPainter] 绘制网格、渐变面积与单条或多条折线，支持点击与横向滑动查看任意时间点数值。
class MetricLineChartCard extends StatefulWidget {
  /// 构造单序列折线图卡片
  const MetricLineChartCard({
    super.key,
    required this.title,
    required this.unit,
    required this.points,
    required this.accentColor,
    this.fixedMaxY,
    this.fractionDigits = 1,
    this.showSeconds = false,
    this.footer,
  }) : series = const <MetricChartSeries>[];

  /// 构造多序列折线图卡片（适用于上下行双曲线等对比场景）
  const MetricLineChartCard.multiSeries({
    super.key,
    required this.title,
    required this.unit,
    required this.series,
    this.fixedMaxY,
    this.fractionDigits = 1,
    this.showSeconds = false,
    this.footer,
  }) : points = const <MetricChartPoint>[],
       accentColor = Colors.transparent;

  /// 卡片标题（如 `CPU 使用率`）
  final String title;

  /// 数值单位（如 `%`、`MB/s`）
  final String unit;

  /// 单序列模式下的采样点列表
  final List<MetricChartPoint> points;

  /// 单序列模式下的折线与渐变主题色
  final Color accentColor;

  /// 多序列模式下的曲线列表（非空时启用多序列渲染）
  final List<MetricChartSeries> series;

  /// 可选固定纵轴最大值（例如百分比固定 `100.0`）
  final double? fixedMaxY;

  /// 数值保留小数位
  final int fractionDigits;

  /// 横轴与触摸读数时间戳是否显示到秒（适用于 1 分钟秒级实时视图）
  final bool showSeconds;

  /// 卡片底部的可选扩展区域（例如窗口流量统计摘要）
  final Widget? footer;

  /// 是否处于多序列渲染模式
  bool get isMultiSeries => series.isNotEmpty;

  @override
  State<MetricLineChartCard> createState() => _MetricLineChartCardState();
}

/// 折线图卡片状态类
class _MetricLineChartCardState extends State<MetricLineChartCard> {
  /// 当前触摸选中的点索引（`null` 表示未选中）
  int? _selectedIndex;

  /// 当前触摸选中点对应的时间戳（用于秒级滑窗推进时锚定同一时刻）
  DateTime? _selectedTimestamp;

  /// 解析当前用于渲染的全部曲线序列
  List<MetricChartSeries> _resolvedSeries() {
    if (widget.isMultiSeries) {
      return widget.series;
    }

    return <MetricChartSeries>[
      MetricChartSeries(
        label: widget.title,
        color: widget.accentColor,
        points: widget.points,
      ),
    ];
  }

  /// 获取用于横轴定位的主采样点列表
  List<MetricChartPoint> _primaryPoints(List<MetricChartSeries> allSeries) {
    for (final MetricChartSeries item in allSeries) {
      if (item.points.isNotEmpty) {
        return item.points;
      }
    }

    return const <MetricChartPoint>[];
  }

  @override
  void didUpdateWidget(covariant MetricLineChartCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final List<MetricChartPoint> oldPts = _primaryPoints(
      oldWidget.isMultiSeries
          ? oldWidget.series
          : <MetricChartSeries>[
              MetricChartSeries(
                label: oldWidget.title,
                color: oldWidget.accentColor,
                points: oldWidget.points,
              ),
            ],
    );
    final List<MetricChartPoint> newPts = _primaryPoints(_resolvedSeries());
    final bool changed =
        oldPts.length != newPts.length ||
        (oldPts.isNotEmpty &&
            newPts.isNotEmpty &&
            (oldPts.first.timestamp != newPts.first.timestamp ||
                oldPts.last.timestamp != newPts.last.timestamp));
    if (changed && _selectedIndex != null) {
      // 滑窗推进时按原选中时间戳重新定位索引，找不到时再清空高亮
      final DateTime? targetTs = _selectedTimestamp;
      int? matchedIndex;
      if (targetTs != null) {
        for (int i = 0; i < newPts.length; i += 1) {
          if (newPts[i].timestamp == targetTs) {
            matchedIndex = i;
            break;
          }
        }
      }

      _selectedIndex = matchedIndex;
      if (matchedIndex == null) {
        _selectedTimestamp = null;
      }
    }
  }

  /// 根据手指水平坐标映射到最近的采样点索引并记录锚定时间戳
  void _selectByDx(
    double localDx,
    double chartWidth,
    List<MetricChartPoint> primaryPts,
  ) {
    final int pointCount = primaryPts.length;
    if (pointCount <= 0 || chartWidth <= 0) {
      return;
    }

    if (pointCount == 1) {
      setState(() {
        _selectedIndex = 0;
        _selectedTimestamp = primaryPts.first.timestamp;
      });
      return;
    }

    final double ratio = (localDx / chartWidth).clamp(0.0, 1.0);
    final int idx = (ratio * (pointCount - 1)).round();
    final DateTime ts = primaryPts[idx].timestamp;
    if (_selectedIndex != idx || _selectedTimestamp != ts) {
      setState(() {
        _selectedIndex = idx;
        _selectedTimestamp = ts;
      });
    }
  }

  /// 格式化时间戳为 `HH:mm` / `HH:mm:ss` 或附带 `MM-DD` 日期前缀
  String _formatTime(
    DateTime dt, {
    bool includeDate = false,
    bool includeSeconds = false,
  }) {
    final String hms = includeSeconds
        ? '${dt.hour.toString().padLeft(2, '0')}:'
              '${dt.minute.toString().padLeft(2, '0')}:'
              '${dt.second.toString().padLeft(2, '0')}'
        : '${dt.hour.toString().padLeft(2, '0')}:'
              '${dt.minute.toString().padLeft(2, '0')}';
    if (!includeDate) {
      return hms;
    }

    return '${dt.month.toString().padLeft(2, '0')}-'
        '${dt.day.toString().padLeft(2, '0')} $hms';
  }

  /// 计算单条序列的均值、峰值与最新值
  ({double avg, double peak, double latest}) _computeSeriesStats(
    List<MetricChartPoint> pts,
  ) {
    double peak = 0.0;
    double sum = 0.0;
    for (final MetricChartPoint p in pts) {
      if (p.value > peak) {
        peak = p.value;
      }
      sum += p.value;
    }
    final double avg = pts.isEmpty ? 0.0 : sum / pts.length;
    final double latest = pts.isEmpty ? 0.0 : pts.last.value;
    return (avg: avg, peak: peak, latest: latest);
  }

  /// 构建单序列模式的标题与统计头部
  Widget _buildSingleHeader(
    BuildContext context,
    MetricChartSeries single,
    int? activeIdx,
  ) {
    final ({double avg, double peak, double latest}) stats =
        _computeSeriesStats(single.points);
    final MetricChartPoint? activePoint =
        activeIdx != null && activeIdx < single.points.length
        ? single.points[activeIdx]
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                widget.title,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              activePoint != null
                  ? '${_formatTime(activePoint.timestamp, includeDate: !widget.showSeconds, includeSeconds: widget.showSeconds)}  '
                        '${activePoint.value.toStringAsFixed(widget.fractionDigits)} ${widget.unit}'
                  : context.l10n.monitorChartCurrent(
                      stats.latest.toStringAsFixed(widget.fractionDigits),
                      widget.unit,
                    ),
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: single.color,
                fontWeight: FontWeight.w700,
                fontFamily: 'monospace',
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          context.l10n.monitorChartAvgPeak(
            stats.avg.toStringAsFixed(widget.fractionDigits),
            stats.peak.toStringAsFixed(widget.fractionDigits),
            widget.unit,
          ),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  /// 构建多序列模式的图例、当前/选中数值与统计头部
  Widget _buildMultiHeader(
    BuildContext context,
    List<MetricChartSeries> allSeries,
    List<MetricChartPoint> primaryPts,
    int? activeIdx,
  ) {
    final MetricChartPoint? activePrimary =
        activeIdx != null && activeIdx < primaryPts.length
        ? primaryPts[activeIdx]
        : null;
    final Color mutedColor = Theme.of(context).colorScheme.onSurfaceVariant;

    // 汇总前两条序列的均值与峰值（默认顺序：下载、上传）
    String? dualSummary;
    if (allSeries.length >= 2) {
      final ({double avg, double peak, double latest}) firstStats =
          _computeSeriesStats(allSeries[0].points);
      final ({double avg, double peak, double latest}) secondStats =
          _computeSeriesStats(allSeries[1].points);
      dualSummary = context.l10n.monitorChartDualAvgPeak(
        firstStats.avg.toStringAsFixed(widget.fractionDigits),
        firstStats.peak.toStringAsFixed(widget.fractionDigits),
        secondStats.avg.toStringAsFixed(widget.fractionDigits),
        secondStats.peak.toStringAsFixed(widget.fractionDigits),
        widget.unit,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                widget.title,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Wrap(
              spacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: allSeries.map((MetricChartSeries s) {
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: s.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      s.label,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: mutedColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 10,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            if (activePrimary != null)
              Text(
                _formatTime(
                  activePrimary.timestamp,
                  includeDate: !widget.showSeconds,
                  includeSeconds: widget.showSeconds,
                ),
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: mutedColor,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'monospace',
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
            for (final MetricChartSeries s in allSeries)
              Text(
                _formatSeriesReadout(s, activeIdx),
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: s.color,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'monospace',
                ),
              ),
          ],
        ),
        if (dualSummary != null) ...<Widget>[
          const SizedBox(height: 2),
          Text(
            dualSummary,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: mutedColor,
            ),
          ),
        ],
      ],
    );
  }

  /// 格式化单条序列在当前或选中时刻的数值文本
  String _formatSeriesReadout(MetricChartSeries series, int? activeIdx) {
    double value = 0.0;
    if (series.points.isNotEmpty) {
      if (activeIdx != null && activeIdx < series.points.length) {
        value = series.points[activeIdx].value;
      } else {
        value = series.points.last.value;
      }
    }

    final String prefix = series.prefix.isNotEmpty ? '${series.prefix} ' : '';
    return '$prefix${value.toStringAsFixed(widget.fractionDigits)} ${widget.unit}';
  }

  @override
  Widget build(BuildContext context) {
    final List<MetricChartSeries> allSeries = _resolvedSeries();
    final List<MetricChartPoint> primaryPts = _primaryPoints(allSeries);

    double globalPeak = 0.0;
    for (final MetricChartSeries s in allSeries) {
      for (final MetricChartPoint p in s.points) {
        if (p.value > globalPeak) {
          globalPeak = p.value;
        }
      }
    }

    final int? activeIdx =
        (_selectedIndex != null && _selectedIndex! < primaryPts.length)
        ? _selectedIndex
        : null;

    final double maxY = widget.fixedMaxY ?? math.max(globalPeak * 1.15, 0.5);
    final bool spanMultiDay =
        primaryPts.length >= 2 &&
        primaryPts.last.timestamp
                .difference(primaryPts.first.timestamp)
                .inHours >=
            24;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (widget.isMultiSeries)
              _buildMultiHeader(context, allSeries, primaryPts, activeIdx)
            else
              _buildSingleHeader(context, allSeries.first, activeIdx),
            const SizedBox(height: 10),
            if (primaryPts.isEmpty)
              SizedBox(
                height: 110,
                child: Center(child: Text(context.l10n.monitorChartNoSamples)),
              )
            else
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final double width = constraints.maxWidth;
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (TapDownDetails d) =>
                        _selectByDx(d.localPosition.dx, width, primaryPts),
                    onHorizontalDragUpdate: (DragUpdateDetails d) =>
                        _selectByDx(d.localPosition.dx, width, primaryPts),
                    onHorizontalDragEnd: (_) {},
                    onDoubleTap: () {
                      setState(() {
                        _selectedIndex = null;
                        _selectedTimestamp = null;
                      });
                    },
                    child: SizedBox(
                      height: 120,
                      width: width,
                      child: CustomPaint(
                        painter: _MetricLineChartPainter(
                          series: allSeries,
                          maxY: maxY,
                          gridColor: Theme.of(
                            context,
                          ).colorScheme.outlineVariant.withValues(alpha: 0.45),
                          guideColor: Theme.of(
                            context,
                          ).colorScheme.outline.withValues(alpha: 0.55),
                          selectedIndex: activeIdx,
                        ),
                      ),
                    ),
                  );
                },
              ),
            if (primaryPts.length >= 2) ...<Widget>[
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    _formatTime(
                      primaryPts.first.timestamp,
                      includeDate: spanMultiDay,
                      includeSeconds: widget.showSeconds,
                    ),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontFamily: 'monospace',
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    _formatTime(
                      primaryPts[primaryPts.length ~/ 2].timestamp,
                      includeDate: spanMultiDay,
                      includeSeconds: widget.showSeconds,
                    ),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontFamily: 'monospace',
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    _formatTime(
                      primaryPts.last.timestamp,
                      includeDate: spanMultiDay,
                      includeSeconds: widget.showSeconds,
                    ),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontFamily: 'monospace',
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
            if (widget.footer != null) ...<Widget>[
              const SizedBox(height: 10),
              widget.footer!,
            ],
          ],
        ),
      ),
    );
  }
}

/// 折线图底层画笔实现
class _MetricLineChartPainter extends CustomPainter {
  /// 构造折线图画笔
  const _MetricLineChartPainter({
    required this.series,
    required this.maxY,
    required this.gridColor,
    required this.guideColor,
    required this.selectedIndex,
  });

  /// 待绘制的曲线序列列表
  final List<MetricChartSeries> series;

  /// 纵轴最大值
  final double maxY;

  /// 网格线颜色
  final Color gridColor;

  /// 选中垂线参考颜色
  final Color guideColor;

  /// 当前高亮选中索引
  final int? selectedIndex;

  @override
  void paint(Canvas canvas, Size size) {
    if (series.isEmpty || size.width <= 0 || size.height <= 0) {
      return;
    }

    const double topPad = 6;
    const double bottomPad = 6;
    final double usableHeight = math.max(size.height - topPad - bottomPad, 1.0);

    // 绘制 3 条水平辅助网格线（0% / 50% / 100%）
    final Paint gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.8;
    for (int i = 0; i <= 2; i += 1) {
      final double y = topPad + (usableHeight * i / 2.0);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final bool isMulti = series.length > 1;
    final List<({Color color, List<Offset> coords})> computed =
        <({Color color, List<Offset> coords})>[];

    // 计算每条曲线的画布坐标并绘制面积填充与折线
    for (final MetricChartSeries item in series) {
      final List<MetricChartPoint> pts = item.points;
      if (pts.isEmpty) {
        continue;
      }

      final List<Offset> coords = <Offset>[];
      final int count = pts.length;
      for (int i = 0; i < count; i += 1) {
        final double x = count == 1
            ? size.width / 2
            : (i / (count - 1)) * size.width;
        final double normalized = (pts[i].value / maxY).clamp(0.0, 1.0);
        final double y = topPad + usableHeight * (1.0 - normalized);
        coords.add(Offset(x, y));
      }
      computed.add((color: item.color, coords: coords));

      final Path linePath = Path()..moveTo(coords.first.dx, coords.first.dy);
      for (int i = 1; i < coords.length; i += 1) {
        linePath.lineTo(coords[i].dx, coords[i].dy);
      }

      if (coords.length >= 2) {
        final Path areaPath = Path.from(linePath)
          ..lineTo(coords.last.dx, topPad + usableHeight)
          ..lineTo(coords.first.dx, topPad + usableHeight)
          ..close();

        final Paint fillPaint = Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              item.color.withValues(alpha: isMulti ? 0.16 : 0.28),
              item.color.withValues(alpha: 0.01),
            ],
          ).createShader(Rect.fromLTWH(0, topPad, size.width, usableHeight));
        canvas.drawPath(areaPath, fillPaint);
      }

      final Paint strokePaint = Paint()
        ..color = item.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(linePath, strokePaint);
    }

    // 绘制触摸选中的垂线与各曲线对应圆点高亮
    final int? idx = selectedIndex;
    if (idx != null && idx >= 0 && computed.isNotEmpty) {
      Offset? anchor;
      for (final ({Color color, List<Offset> coords}) entry in computed) {
        if (idx < entry.coords.length) {
          anchor = entry.coords[idx];
          break;
        }
      }

      if (anchor != null) {
        final Paint guidePaint = Paint()
          ..color = isMulti
              ? guideColor
              : computed.first.color.withValues(alpha: 0.5)
          ..strokeWidth = 1.0;
        canvas.drawLine(
          Offset(anchor.dx, topPad),
          Offset(anchor.dx, topPad + usableHeight),
          guidePaint,
        );

        for (final ({Color color, List<Offset> coords}) entry in computed) {
          if (idx < entry.coords.length) {
            final Offset target = entry.coords[idx];
            canvas.drawCircle(target, 4.5, Paint()..color = entry.color);
            canvas.drawCircle(target, 2.0, Paint()..color = Colors.white);
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MetricLineChartPainter oldDelegate) {
    return oldDelegate.series != series ||
        oldDelegate.maxY != maxY ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.guideColor != guideColor ||
        oldDelegate.selectedIndex != selectedIndex;
  }
}
