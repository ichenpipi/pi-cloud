import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/service_launch_helper.dart';
import '../../app/theme.dart';
import '../../core/l10n/app_l10n.dart';
import '../../data/models/app_settings.dart';
import '../../data/models/beszel_system.dart';
import '../../data/models/server_category.dart';
import '../../data/models/service_item.dart';
import '../../data/repositories/beszel_repository.dart';
import '../../data/repositories/catalog_repository.dart';
import '../../data/models/ssh_host.dart';
import 'widgets/metric_line_chart.dart';
import 'widgets/monitor_auto_refresh_controller.dart';
import 'widgets/monitor_chart_skeleton.dart';
import 'widgets/monitor_compact_actions.dart';
import 'widgets/monitor_container_section.dart';
import 'widgets/monitor_ssh_launcher.dart';

/// 单台监控服务器实时与历史趋势联动运维详情页
///
/// 展示 1m（1 秒级实时流）与 1h / 12h / 24h / 7d / 30d CPU、内存、磁盘、网络上下行折线图、
/// 窗口流量估算与容器级资源占用，并提供一键直连该服务器的 SSH 终端、SFTP 文件、
/// 容器与服务面板及同服务器 Web 服务列表。
class MonitorSystemDetailPage extends ConsumerStatefulWidget {
  /// 构造服务器监控详情页
  const MonitorSystemDetailPage({super.key, required this.system});

  /// 当前查看的 Beszel 服务器快照
  final BeszelSystem system;

  /// 打开服务器详情页
  static Future<void> open(BuildContext context, BeszelSystem system) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => MonitorSystemDetailPage(system: system),
      ),
    );
  }

  @override
  ConsumerState<MonitorSystemDetailPage> createState() =>
      _MonitorSystemDetailPageState();
}

/// 服务器详情页状态类
class _MonitorSystemDetailPageState
    extends ConsumerState<MonitorSystemDetailPage>
    with WidgetsBindingObserver {
  /// 1 分钟实时视图首帧等待超时时长
  static const Duration _realtimeFirstFrameTimeout = Duration(seconds: 8);

  /// 实时滑窗保留点位的最大年龄（超过该时长视为过期缓冲）
  static const Duration _liveBufferMaxAge = Duration(seconds: 65);

  /// 当前选中的时间窗口
  late BeszelTimeRange _selectedRange;

  /// 当前已展示历史图表对应的时间窗口
  late BeszelTimeRange _loadedRange;

  /// 是否已成功完成过至少一次历史数据加载
  bool _hasLoadedOnce = false;

  /// 是否处于首次空白加载状态（展示顶部细进度线与图表骨架占位）
  bool _loading = true;

  /// 是否正在保留现有图表原地拉取或刷新历史指标
  bool _refreshing = false;

  /// 是否因会话失效暂停自动刷新与实时订阅
  bool _authRequired = false;

  /// 1 分钟实时视图是否已等待首帧超时
  bool _realtimeTimedOut = false;

  /// 是否已安排向 1 小时历史视图的自动回退，防止重复触发
  bool _realtimeFallbackScheduled = false;

  /// 历史请求递增序号，用于丢弃晚到的过期响应
  int _loadRequestSeq = 0;

  /// 详情页自动轮询定时器管理器（仅历史视图生效）
  final MonitorAutoRefreshController _autoRefresh =
      MonitorAutoRefreshController();

  /// 1 分钟实时视图等待首帧的超时定时器
  Timer? _realtimeWaitTimer;

  /// 缓存的监控状态控制器句柄，供销毁阶段安全注销实时作用域
  late final BeszelMonitorNotifier _monitorNotifier;

  /// 当前详情页实例专用的实时订阅作用域标识
  late final String _realtimeScopeId;

  /// 最近一次已同步给控制器的实时作用域签名，避免重复注册
  String _lastRealtimeScopeSignature = '';

  /// 应用当前是否处于前台可见态
  bool _appResumed = true;

  /// 上一次构建时详情页是否位于路由栈顶
  bool _wasRouteCurrent = true;

  /// 历史采样点列表
  List<BeszelStatPoint> _points = const <BeszelStatPoint>[];

  /// 最新采样携带的容器统计
  List<BeszelContainerMetric> _containers = const <BeszelContainerMetric>[];

  /// 容器资源占用列表当前排序方式
  BeszelContainerSortBy _containerSortBy = BeszelContainerSortBy.name;

  /// 拉取错误消息
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _monitorNotifier = ref.read(beszelMonitorProvider.notifier);
    _realtimeScopeId = 'monitor_detail_${widget.system.id}_$hashCode';
    WidgetsBinding.instance.addObserver(this);

    // 在线且 Agent >= 0.13.0 的服务器默认进入 1 分钟秒级实时视图，其余默认 1 小时历史视图
    if (widget.system.supportsRealtimeMetrics) {
      _selectedRange = BeszelTimeRange.minute1;
      _loadedRange = BeszelTimeRange.minute1;
      _loading = false;
      final List<BeszelStatPoint> seeded = _freshLivePoints(
        ref.read(beszelMonitorProvider).livePointsBySystem[widget.system.id],
      );
      if (seeded.isEmpty) {
        _startRealtimeWaitTimer();
      }
    } else {
      _selectedRange = BeszelTimeRange.hour1;
      _loadedRange = BeszelTimeRange.hour1;
      _loadHistory();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _realtimeWaitTimer?.cancel();
    _autoRefresh.dispose();
    _monitorNotifier.removeRealtimeScope(_realtimeScopeId);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final bool resumed = state == AppLifecycleState.resumed;
    if (_appResumed != resumed) {
      _appResumed = resumed;
      final BeszelMonitorState monitorState = ref.read(beszelMonitorProvider);
      final AppSettings settings =
          ref.read(settingsProvider).value ?? const AppSettings();
      final BeszelSystem currentSystem = monitorState.systems.firstWhere(
        (BeszelSystem item) => item.id == widget.system.id,
        orElse: () => widget.system,
      );
      final int intervalSeconds = monitorState.autoRefreshSeconds;
      final bool isRouteCurrent = ModalRoute.of(context)?.isCurrent ?? true;
      final bool isAppLocked = ref.read(appLockProvider).isLocked;
      _syncAutoRefreshTimer(
        intervalSeconds: intervalSeconds,
        isRouteCurrent: isRouteCurrent,
        isAppLocked: isAppLocked,
      );
      _syncRealtimeScope(
        monitorState: monitorState,
        currentSystem: currentSystem,
        hubUrl: settings.beszelHubUrl,
        isRouteCurrent: isRouteCurrent,
        isAppLocked: isAppLocked,
      );
      if (resumed &&
          !isAppLocked &&
          isRouteCurrent &&
          intervalSeconds > 0 &&
          !_authRequired &&
          !_selectedRange.isRealtime) {
        _loadHistory(isBackgroundPoll: true, refreshSummary: true);
      }
    }
  }

  /// 过滤并返回当前服务器 65 秒内的有效实时采样点
  List<BeszelStatPoint> _freshLivePoints(List<BeszelStatPoint>? rawPoints) {
    if (rawPoints == null || rawPoints.isEmpty) {
      return const <BeszelStatPoint>[];
    }

    final DateTime cutoff = DateTime.now().subtract(_liveBufferMaxAge);
    return <BeszelStatPoint>[
      for (final BeszelStatPoint item in rawPoints)
        if (!item.timestamp.isBefore(cutoff)) item,
    ];
  }

  /// 启动 1 分钟实时视图首帧等待超时定时器
  void _startRealtimeWaitTimer() {
    _realtimeWaitTimer?.cancel();
    _realtimeWaitTimer = Timer(_realtimeFirstFrameTimeout, () {
      if (!mounted || !_selectedRange.isRealtime) {
        return;
      }

      final List<BeszelStatPoint> livePoints = _freshLivePoints(
        ref.read(beszelMonitorProvider).livePointsBySystem[widget.system.id],
      );
      if (livePoints.isEmpty && !_authRequired) {
        setState(() {
          _realtimeTimedOut = true;
        });
      }
    });
  }

  /// 取消 1 分钟实时视图首帧等待定时器
  void _cancelRealtimeWaitTimer() {
    _realtimeWaitTimer?.cancel();
    _realtimeWaitTimer = null;
  }

  /// 同步详情页实时订阅作用域（1 分钟视图订阅单机 rt_metrics，历史实时模式仅订阅 systems/*）
  void _syncRealtimeScope({
    required BeszelMonitorState monitorState,
    required BeszelSystem currentSystem,
    required String hubUrl,
    required bool isRouteCurrent,
    required bool isAppLocked,
  }) {
    final bool canConnect =
        _appResumed &&
        !isAppLocked &&
        isRouteCurrent &&
        !_authRequired &&
        hubUrl.trim().isNotEmpty &&
        monitorState.status != BeszelFetchStatus.authRequired &&
        monitorState.status != BeszelFetchStatus.unconfigured;

    final bool subscribeRtMetrics =
        canConnect &&
        _selectedRange.isRealtime &&
        currentSystem.supportsRealtimeMetrics;
    final bool subscribeSystems =
        subscribeRtMetrics ||
        (canConnect &&
            monitorState.autoRefreshSeconds ==
                AppSettings.monitorRealtimeSeconds);

    final String signature = subscribeRtMetrics
        ? 'rt:${hubUrl.trim()}:${widget.system.id}'
        : subscribeSystems
        ? 'sys:${hubUrl.trim()}'
        : 'off';
    if (signature == _lastRealtimeScopeSignature) {
      return;
    }

    _lastRealtimeScopeSignature = signature;
    if (subscribeRtMetrics) {
      _monitorNotifier.setRealtimeScope(
        scopeId: _realtimeScopeId,
        subscribeSystemsWildcard: true,
        realtimeSystemIds: <String>{widget.system.id},
      );
    } else if (subscribeSystems) {
      _monitorNotifier.setRealtimeScope(
        scopeId: _realtimeScopeId,
        subscribeSystemsWildcard: true,
        realtimeSystemIds: const <String>{},
      );
    } else {
      _monitorNotifier.removeRealtimeScope(_realtimeScopeId);
    }
  }

  /// 根据刷新配置、路由栈顶状态、锁屏状态与前后台状态同步历史视图自动轮询定时器
  void _syncAutoRefreshTimer({
    required int intervalSeconds,
    required bool isRouteCurrent,
    required bool isAppLocked,
  }) {
    // 1 分钟实时视图完全由 SSE 驱动，不启用 HTTP 轮询；历史视图在实时流档位下折算为 60 秒轮询
    final int effectiveSeconds;
    if (_selectedRange.isRealtime || intervalSeconds <= 0) {
      effectiveSeconds = 0;
    } else if (intervalSeconds == AppSettings.monitorRealtimeSeconds) {
      effectiveSeconds = 60;
    } else {
      effectiveSeconds = intervalSeconds;
    }

    final int desired =
        (_appResumed &&
            !isAppLocked &&
            isRouteCurrent &&
            effectiveSeconds > 0 &&
            !_authRequired)
        ? effectiveSeconds
        : 0;
    _autoRefresh.sync(
      desiredSeconds: desired,
      onTick: () {
        if (!mounted || _selectedRange.isRealtime) {
          return;
        }

        _loadHistory(isBackgroundPoll: true, refreshSummary: true);
      },
    );
  }

  /// 触发 1 分钟实时视图重连并同步刷新服务器摘要
  Future<void> _refreshRealtimeView() async {
    setState(() {
      _realtimeTimedOut = false;
      _errorMessage = '';
    });
    _startRealtimeWaitTimer();
    _monitorNotifier.reconnectRealtime();
    await _monitorNotifier.refresh();
  }

  /// 在服务器离线或 Agent 不兼容时自动从 1 分钟视图回退到 1 小时历史视图
  void _fallbackFromRealtimeToHour1({required bool notifyUser}) {
    _cancelRealtimeWaitTimer();
    setState(() {
      _selectedRange = BeszelTimeRange.hour1;
      _loadedRange = BeszelTimeRange.hour1;
      _realtimeTimedOut = false;
      _realtimeFallbackScheduled = false;
    });
    _loadHistory();
    if (notifyUser && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(context.l10n.monitorRealtimeUnsupportedFallback),
          ),
        );
    }
  }

  /// 从 Beszel Hub 拉取当前选中时间窗口的历史采样数据
  ///
  /// [isBackgroundPoll] 为真时表示定时器或回前台触发的后台轮询，遇到在途请求或鉴权失效时直接跳过；
  /// [refreshSummary] 为真时同步刷新服务器实时快照。
  Future<void> _loadHistory({
    bool isBackgroundPoll = false,
    bool refreshSummary = false,
  }) async {
    // 仅在非实时历史时间窗口下请求落库历史接口
    if (_selectedRange.isRealtime) {
      return;
    }

    // 后台定时轮询遇到在途请求或鉴权失效时跳过，不抢占用户主动切换或刷新请求
    if (isBackgroundPoll && (_loading || _refreshing || _authRequired)) {
      return;
    }

    // 锁定本次请求序号与目标时间窗口，已加载过图表时走原地刷新以保留滚动位置
    final int requestSeq = ++_loadRequestSeq;
    final BeszelTimeRange targetRange = _selectedRange;
    if (_hasLoadedOnce) {
      setState(() {
        _loading = false;
        _refreshing = true;
        if (!isBackgroundPoll) {
          _authRequired = false;
          _errorMessage = '';
        }
      });
    } else {
      setState(() {
        _loading = true;
        _refreshing = false;
        _authRequired = false;
        _errorMessage = '';
      });
    }

    // 按需并发刷新服务器实时快照（顶部状态、运行时长与列表缓存）
    Future<void>? summaryFuture;
    if (refreshSummary) {
      final BeszelMonitorState currentMonitor = ref.read(beszelMonitorProvider);
      if (!currentMonitor.isLoading &&
          currentMonitor.status != BeszelFetchStatus.authRequired) {
        summaryFuture = ref.read(beszelMonitorProvider.notifier).refresh();
      }
    }

    // 请求目标时间窗口的历史采样指标并等待关联快照完成
    final AppSettings settings =
        ref.read(settingsProvider).value ?? const AppSettings();
    final BeszelHistoryFetchResult result = await ref
        .read(beszelRepositoryProvider)
        .fetchSystemHistory(
          hubUrl: settings.beszelHubUrl,
          systemId: widget.system.id,
          range: targetRange,
        );
    if (summaryFuture != null) {
      await summaryFuture;
    }

    // 丢弃已被后续切换或刷新取代的过期响应
    if (!mounted || requestSeq != _loadRequestSeq) {
      return;
    }

    // 按响应结果原地更新图表数据，失败时保留既有图表并回退失败的时间窗标签
    if (result.status == BeszelFetchStatus.success) {
      setState(() {
        _points = result.points;
        _loadedRange = targetRange;
        _hasLoadedOnce = true;
        if (result.latestContainers.isNotEmpty ||
            _containers.isEmpty ||
            targetRange == BeszelTimeRange.hour1) {
          _containers = result.latestContainers;
        }
        _errorMessage = '';
        _authRequired = false;
        _loading = false;
        _refreshing = false;
      });
    } else {
      final bool isAuthErr = result.status == BeszelFetchStatus.authRequired;
      final bool showInlineErrorCard = !_hasLoadedOnce || isAuthErr;
      setState(() {
        _authRequired = isAuthErr;
        if (showInlineErrorCard) {
          _errorMessage = result.message;
        } else if (!isBackgroundPoll) {
          _selectedRange = _loadedRange;
        }
        _loading = false;
        _refreshing = false;
      });
      if (!showInlineErrorCard && !isBackgroundPoll) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(result.message)));
      }
    }
  }

  /// 弹窗手动绑定或切换当前监控服务器对应的 SSH 主机
  Future<SshHost?> _pickAndBindSshHost(List<SshHost> hosts) {
    return MonitorSshLauncher.pickAndBindSshHost(
      context: context,
      ref: ref,
      system: widget.system,
      allHosts: hosts,
      sheetTitle: context.l10n.monitorDetailBindSshTitle(widget.system.name),
    );
  }

  /// 一键打开绑定主机的 SSH 终端
  Future<void> _openSsh(SshHost? matched, List<SshHost> hosts) {
    return MonitorSshLauncher.launchTool(
      context: context,
      ref: ref,
      system: widget.system,
      matchedHost: matched,
      allHosts: hosts,
      tool: MonitorSshToolKind.ssh,
      pickerTitle: context.l10n.monitorDetailBindSshTitle(widget.system.name),
      popToRootOnSsh: true,
    );
  }

  /// 一键打开绑定主机的 SFTP 文件浏览页
  Future<void> _openSftp(SshHost? matched, List<SshHost> hosts) {
    return MonitorSshLauncher.launchTool(
      context: context,
      ref: ref,
      system: widget.system,
      matchedHost: matched,
      allHosts: hosts,
      tool: MonitorSshToolKind.sftp,
      pickerTitle: context.l10n.monitorDetailBindSshTitle(widget.system.name),
    );
  }

  /// 一键打开绑定主机的容器、服务、定时任务与系统快览面板
  Future<void> _openRemoteOps(SshHost? matched, List<SshHost> hosts) {
    return MonitorSshLauncher.launchTool(
      context: context,
      ref: ref,
      system: widget.system,
      matchedHost: matched,
      allHosts: hosts,
      tool: MonitorSshToolKind.remoteOps,
      pickerTitle: context.l10n.monitorDetailBindSshTitle(widget.system.name),
    );
  }

  /// 下载曲线与指示色
  static const Color _downloadColor = Color(0xFF059669);

  /// 上传曲线与指示色
  static const Color _uploadColor = Color(0xFF7C3AED);

  /// 按峰值字节速率计算适配的单位、换算除数与小数位
  ({String unit, double divisor, int fractionDigits}) _resolveRateUnit(
    double peakBytes,
  ) {
    const double kb = 1024.0;
    const double mb = 1024.0 * 1024.0;
    const double gb = 1024.0 * 1024.0 * 1024.0;

    if (peakBytes >= gb) {
      return (unit: 'GB/s', divisor: gb, fractionDigits: 2);
    }

    if (peakBytes >= mb) {
      return (unit: 'MB/s', divisor: mb, fractionDigits: 2);
    }

    if (peakBytes >= kb) {
      return (unit: 'KB/s', divisor: kb, fractionDigits: 1);
    }

    return (unit: 'B/s', divisor: 1.0, fractionDigits: 0);
  }

  /// 构建网络图底部的窗口流量估算摘要条
  Widget _buildTrafficSummaryBanner(
    BuildContext context,
    BeszelTrafficSummary summary,
    BeszelTimeRange activeRange,
  ) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final String rangeLabel = activeRange.localizedLabel(context.l10n);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            context.l10n.monitorNetTrafficEstimateTitle(rangeLabel),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              if (summary.hasDirectionalData) ...<Widget>[
                Text(
                  '↓ ${summary.formattedDownload}',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: _downloadColor,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'monospace',
                  ),
                ),
                Text(
                  '↑ ${summary.formattedUpload}',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: _uploadColor,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
              Text(
                context.l10n.monitorNetTrafficTotal(summary.formattedTotal),
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 构建按峰值吞吐自适应量级单位的网络折线图卡片（支持上下行双曲线与窗口流量估算）
  Widget _buildNetworkChartCard(
    BuildContext context,
    List<BeszelStatPoint> points,
    BeszelTimeRange activeRange,
  ) {
    final BeszelTrafficSummary summary = BeszelTrafficSummary.fromPoints(
      points,
      activeRange,
    );
    final Widget? footer = points.isEmpty
        ? null
        : _buildTrafficSummaryBanner(context, summary, activeRange);
    final bool showSeconds = activeRange.isRealtime;

    if (summary.hasDirectionalData) {
      double peakBytes = 0.0;
      for (final BeszelStatPoint p in points) {
        if (p.recvBytesPerSec > peakBytes) {
          peakBytes = p.recvBytesPerSec;
        }
        if (p.sentBytesPerSec > peakBytes) {
          peakBytes = p.sentBytesPerSec;
        }
      }

      final ({String unit, double divisor, int fractionDigits}) scale =
          _resolveRateUnit(peakBytes);
      return MetricLineChartCard.multiSeries(
        title: context.l10n.monitorChartNetTitle,
        unit: scale.unit,
        fractionDigits: scale.fractionDigits,
        showSeconds: showSeconds,
        footer: footer,
        series: <MetricChartSeries>[
          MetricChartSeries(
            label: context.l10n.monitorNetDownload,
            prefix: '↓',
            color: _downloadColor,
            points: points
                .map(
                  (BeszelStatPoint p) => MetricChartPoint(
                    timestamp: p.timestamp,
                    value: p.recvBytesPerSec / scale.divisor,
                  ),
                )
                .toList(),
          ),
          MetricChartSeries(
            label: context.l10n.monitorNetUpload,
            prefix: '↑',
            color: _uploadColor,
            points: points
                .map(
                  (BeszelStatPoint p) => MetricChartPoint(
                    timestamp: p.timestamp,
                    value: p.sentBytesPerSec / scale.divisor,
                  ),
                )
                .toList(),
          ),
        ],
      );
    }

    double peakBytes = 0.0;
    for (final BeszelStatPoint p in points) {
      final double bytes = p.bandwidthBytesPerSec;
      if (bytes > peakBytes) {
        peakBytes = bytes;
      }
    }

    final ({String unit, double divisor, int fractionDigits}) scale =
        _resolveRateUnit(peakBytes);

    return MetricLineChartCard(
      title: context.l10n.monitorChartNetTitle,
      unit: scale.unit,
      fractionDigits: scale.fractionDigits,
      showSeconds: showSeconds,
      accentColor: _downloadColor,
      footer: footer,
      points: points
          .map(
            (BeszelStatPoint p) => MetricChartPoint(
              timestamp: p.timestamp,
              value: p.bandwidthBytesPerSec / scale.divisor,
            ),
          )
          .toList(),
    );
  }

  /// 构建顶部固定的服务器概要操作卡片与时间窗口切换栏
  Widget _buildPinnedHeader({
    required BuildContext context,
    required BeszelSystem currentSystem,
    required Color statusColor,
    required SshHost? matchedHost,
    required List<SshHost> sshHosts,
    required bool showProgressBar,
  }) {
    // 解析主题色阶、元信息字样与关联主机展示名称
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final TextStyle? metaTextStyle = theme.textTheme.bodySmall?.copyWith(
      fontSize: 12,
      color: colorScheme.onSurfaceVariant,
    );
    final String linkedHostLabel = matchedHost != null
        ? matchedHost.displayTitle
        : context.l10n.monitorDetailUnboundHost;
    const List<BeszelTimeRange> ranges = BeszelTimeRange.values;

    // 组装固定背景容器、服务器概要卡片、通栏时间窗口栏与底部分隔线
    return ColoredBox(
      color: theme.scaffoldBackgroundColor,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: statusColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${currentSystem.name}'
                            '${currentSystem.cores > 0 ? context.l10n.monitorDetailCores(currentSystem.cores) : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        MonitorStatusBadge(
                          isUp: currentSystem.isUp,
                          status: currentSystem.status,
                          statusColor: statusColor,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${context.l10n.monitorDetailUptime(currentSystem.formattedUptime)}'
                      '${currentSystem.agentVersion.isNotEmpty ? '  Agent ${currentSystem.agentVersion}' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: metaTextStyle,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.l10n.monitorDetailLinkedHost(linkedHostLabel),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: metaTextStyle,
                    ),
                    const SizedBox(height: 10),
                    MonitorCompactActionRow(
                      hasMatchedHost: matchedHost != null,
                      onOpenSsh: () => _openSsh(matchedHost, sshHosts),
                      onOpenSftp: () => _openSftp(matchedHost, sshHosts),
                      onOpenOps: () => _openRemoteOps(matchedHost, sshHosts),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: List<Widget>.generate(ranges.length, (int index) {
                final BeszelTimeRange range = ranges[index];
                final double rightGap = index + 1 < ranges.length ? 8 : 0;
                return Padding(
                  padding: EdgeInsets.only(right: rightGap),
                  child: ChoiceChip(
                    label: Text(range.localizedLabel(context.l10n)),
                    selected: _selectedRange == range,
                    onSelected: (_) {
                      if (_selectedRange == range) {
                        return;
                      }

                      if (range.isRealtime) {
                        if (!currentSystem.supportsRealtimeMetrics) {
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              SnackBar(
                                content: Text(
                                  context
                                      .l10n
                                      .monitorRealtimeUnsupportedFallback,
                                ),
                              ),
                            );
                          return;
                        }

                        final List<BeszelStatPoint> seeded = _freshLivePoints(
                          ref
                              .read(beszelMonitorProvider)
                              .livePointsBySystem[widget.system.id],
                        );
                        setState(() {
                          _selectedRange = range;
                          _loadedRange = range;
                          _loading = false;
                          _refreshing = false;
                          _errorMessage = '';
                          _realtimeTimedOut = false;
                        });
                        if (seeded.isEmpty) {
                          _startRealtimeWaitTimer();
                        } else {
                          _cancelRealtimeWaitTimer();
                        }
                        return;
                      }

                      _cancelRealtimeWaitTimer();
                      setState(() {
                        _selectedRange = range;
                        _realtimeTimedOut = false;
                      });
                      _loadHistory();
                    },
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 1.5,
            child: showProgressBar
                ? const LinearProgressIndicator(minHeight: 1.5)
                : Align(
                    alignment: Alignment.bottomCenter,
                    child: Divider(
                      height: 1,
                      thickness: 0.6,
                      color: colorScheme.outlineVariant.withValues(alpha: 0.45),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 监听监控快照、全局设置、SSH 主机列表与服务目录状态
    final BeszelMonitorState monitorState = ref.watch(beszelMonitorProvider);
    final AppSettings settings =
        ref.watch(settingsProvider).value ?? const AppSettings();
    final List<SshHost> sshHosts =
        ref.watch(sshHostsProvider).value ?? const <SshHost>[];
    final CatalogData? catalog = ref.watch(catalogProvider).value;

    // 定位当前详情页对应的最新服务器快照
    final BeszelSystem currentSystem = monitorState.systems.firstWhere(
      (BeszelSystem item) => item.id == widget.system.id,
      orElse: () => widget.system,
    );

    // 解析 1 分钟实时视图的有效滑窗点位与容器列表，离线时自动回退至 1 小时视图
    final bool isRealtimeMode = _selectedRange.isRealtime;
    final List<BeszelStatPoint> livePoints = isRealtimeMode
        ? _freshLivePoints(monitorState.livePointsBySystem[widget.system.id])
        : const <BeszelStatPoint>[];
    if (isRealtimeMode && livePoints.isNotEmpty) {
      _cancelRealtimeWaitTimer();
      if (_realtimeTimedOut) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _realtimeTimedOut) {
            setState(() {
              _realtimeTimedOut = false;
            });
          }
        });
      }
    }
    if (isRealtimeMode &&
        !currentSystem.supportsRealtimeMetrics &&
        !_realtimeFallbackScheduled) {
      _realtimeFallbackScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selectedRange.isRealtime) {
          _fallbackFromRealtimeToHour1(notifyUser: true);
        }
      });
    }

    final BeszelTimeRange effectiveRange = isRealtimeMode
        ? BeszelTimeRange.minute1
        : _loadedRange;
    final List<BeszelStatPoint> effectivePoints = isRealtimeMode
        ? livePoints
        : _points;
    final List<BeszelContainerMetric>? liveContainers =
        monitorState.liveContainersBySystem[widget.system.id];
    final List<BeszelContainerMetric> effectiveContainers =
        (isRealtimeMode &&
            liveContainers != null &&
            liveContainers.isNotEmpty)
        ? liveContainers
        : _containers;

    // 匹配关联的 SSH 主机、服务器分类与同服务器 Web 服务列表
    final SshHost? matchedHost = MonitorNodeMatcher.matchSshHost(
      system: currentSystem,
      hosts: sshHosts,
      manualBindings: monitorState.hostBindings,
    );
    final ServerCategory? matchedCategory = catalog == null
        ? null
        : MonitorNodeMatcher.matchCategory(
            system: currentSystem,
            categories: catalog.categories,
            matchedHost: matchedHost,
          );
    final List<ServiceItem> relatedServices =
        (catalog != null && matchedCategory != null)
        ? catalog.servicesInCategory(matchedCategory.id)
        : const <ServiceItem>[];

    // 跟踪路由栈顶可见性并同步详情页自动刷新定时器与实时订阅作用域
    final bool isRouteCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    final bool returnedToForegroundRoute = !_wasRouteCurrent && isRouteCurrent;
    _wasRouteCurrent = isRouteCurrent;

    final bool isAppLocked = ref.watch(
      appLockProvider.select((AppLockState lockState) => lockState.isLocked),
    );
    _syncAutoRefreshTimer(
      intervalSeconds: monitorState.autoRefreshSeconds,
      isRouteCurrent: isRouteCurrent,
      isAppLocked: isAppLocked,
    );
    _syncRealtimeScope(
      monitorState: monitorState,
      currentSystem: currentSystem,
      hubUrl: settings.beszelHubUrl,
      isRouteCurrent: isRouteCurrent,
      isAppLocked: isAppLocked,
    );

    // 从子页面返回栈顶且处于历史自动刷新模式时触发一次静默刷新
    if (returnedToForegroundRoute &&
        !isAppLocked &&
        !isRealtimeMode &&
        monitorState.autoRefreshSeconds > 0 &&
        !_authRequired) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _loadHistory(isBackgroundPoll: true, refreshSummary: true);
        }
      });
    }

    // 汇总当前视图的骨架占位、进度细线与错误提示状态
    final bool showSkeleton = isRealtimeMode
        ? (livePoints.isEmpty &&
              !_realtimeTimedOut &&
              monitorState.status != BeszelFetchStatus.authRequired)
        : _loading;
    final bool showProgressBar = isRealtimeMode
        ? (showSkeleton || monitorState.isLoading)
        : (_loading || _refreshing);
    final String effectiveErrorMessage;
    if (isRealtimeMode) {
      if (monitorState.status == BeszelFetchStatus.authRequired) {
        effectiveErrorMessage = monitorState.message.isNotEmpty
            ? monitorState.message
            : context.l10n.monitorSessionExpiredView;
      } else if (livePoints.isEmpty && _realtimeTimedOut) {
        effectiveErrorMessage = context.l10n.monitorRealtimeConnectTimeout;
      } else {
        effectiveErrorMessage = '';
      }
    } else {
      effectiveErrorMessage = _errorMessage;
    }

    // 构建顶部固定概览栏与下方独立滚动趋势图页面
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color statusColor = currentSystem.isUp
        ? AppTheme.statusOnline
        : AppTheme.statusError;

    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        title: Text(currentSystem.name),
        actions: <Widget>[
          MonitorAutoRefreshMenuButton(
            autoRefreshSeconds: monitorState.autoRefreshSeconds,
            onSelected: (int seconds) {
              ref
                  .read(beszelMonitorProvider.notifier)
                  .setAutoRefreshSeconds(seconds);
              if (seconds > 0 && !_authRequired && !isRealtimeMode) {
                _loadHistory(refreshSummary: true);
              }
            },
          ),
          IconButton(
            tooltip: context.l10n.monitorDetailBindSshTooltip,
            icon: const Icon(Icons.link_rounded),
            onPressed: () => _pickAndBindSshHost(sshHosts),
          ),
          IconButton(
            tooltip: context.l10n.monitorDetailRefreshTrendsTooltip,
            icon: const Icon(Icons.refresh_rounded, size: 23),
            onPressed: showProgressBar
                ? null
                : () {
                    if (isRealtimeMode) {
                      _refreshRealtimeView();
                    } else {
                      _loadHistory(refreshSummary: true);
                    }
                  },
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          _buildPinnedHeader(
            context: context,
            currentSystem: currentSystem,
            statusColor: statusColor,
            matchedHost: matchedHost,
            sshHosts: sshHosts,
            showProgressBar: showProgressBar,
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () {
                if (isRealtimeMode) {
                  return _refreshRealtimeView();
                }

                return _loadHistory(refreshSummary: true);
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
                children: <Widget>[
                  if (showSkeleton)
                    const MonitorChartSkeletonGroup()
                  else if (effectiveErrorMessage.isNotEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              effectiveErrorMessage,
                              style: const TextStyle(
                                color: AppTheme.statusError,
                              ),
                            ),
                            const SizedBox(height: 10),
                            FilledButton.tonal(
                              onPressed: () {
                                if (isRealtimeMode) {
                                  _refreshRealtimeView();
                                } else {
                                  _loadHistory();
                                }
                              },
                              child: Text(context.l10n.commonRetry),
                            ),
                          ],
                        ),
                      ),
                    )
                  else ...<Widget>[
                    MetricLineChartCard(
                      title: context.l10n.monitorChartCpuTitle,
                      unit: '%',
                      fixedMaxY: 100.0,
                      showSeconds: effectiveRange.isRealtime,
                      accentColor: colorScheme.primary,
                      points: effectivePoints
                          .map(
                            (BeszelStatPoint p) => MetricChartPoint(
                              timestamp: p.timestamp,
                              value: p.cpuPercent,
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 10),
                    MetricLineChartCard(
                      title: context.l10n.monitorChartMemoryTitle,
                      unit: '%',
                      fixedMaxY: 100.0,
                      showSeconds: effectiveRange.isRealtime,
                      accentColor: const Color(0xFF2563EB),
                      points: effectivePoints
                          .map(
                            (BeszelStatPoint p) => MetricChartPoint(
                              timestamp: p.timestamp,
                              value: p.memoryPercent,
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 10),
                    MetricLineChartCard(
                      title: context.l10n.monitorChartDiskTitle,
                      unit: '%',
                      fixedMaxY: 100.0,
                      showSeconds: effectiveRange.isRealtime,
                      accentColor: const Color(0xFFD97706),
                      points: effectivePoints
                          .map(
                            (BeszelStatPoint p) => MetricChartPoint(
                              timestamp: p.timestamp,
                              value: p.diskPercent,
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 10),
                    _buildNetworkChartCard(
                      context,
                      effectivePoints,
                      effectiveRange,
                    ),
                  ],
                  if (effectiveContainers.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 16),
                    MonitorContainerMetricsSection(
                      containers: effectiveContainers,
                      sortBy: _containerSortBy,
                      downloadColor: _downloadColor,
                      uploadColor: _uploadColor,
                      onSortChanged: (BeszelContainerSortBy nextSort) {
                        setState(() {
                          _containerSortBy = nextSort;
                        });
                      },
                    ),
                  ],
                  if (relatedServices.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 16),
                    Text(
                      context.l10n.monitorRelatedServicesTitle(
                        matchedCategory!.name,
                      ),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Card(
                      child: Column(
                        children: <Widget>[
                          for (
                            int i = 0;
                            i < relatedServices.length;
                            i += 1
                          ) ...<Widget>[
                            if (i > 0) const Divider(height: 1),
                            ListTile(
                              dense: true,
                              leading: const Icon(
                                Icons.public_rounded,
                                size: 19,
                              ),
                              title: Text(relatedServices[i].name),
                              subtitle: Text(
                                relatedServices[i].displayHost,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () async {
                                final ServiceItem svc = relatedServices[i];
                                await ServiceLaunchHelper.openService(
                                  context,
                                  ref,
                                  service: svc,
                                  category: matchedCategory,
                                );
                                if (svc.openMode !=
                                        ServiceOpenMode.externalBrowser &&
                                    context.mounted) {
                                  Navigator.of(context).popUntil(
                                    (Route<dynamic> route) => route.isFirst,
                                  );
                                }
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
