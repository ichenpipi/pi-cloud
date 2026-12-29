import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/widgets/app_notice_banner.dart';
import '../services/lan_scanner_service.dart';

/// 拓扑画布中可选中节点的类型枚举
enum _TopologyNodeKind {
  /// 位于默认网关上游的上级路由器或运营商 CGNAT 跃点
  upstreamGateway,

  /// 当前目标网段或默认网关根节点
  subnetHub,

  /// 当前运行本应用的本机终端节点
  thisDevice,

  /// 全部活跃网络接口总览面板（由左上角网卡计数胶囊触发）
  allInterfaces,

  /// 扫描发现的局域网远端设备节点
  discoveredHost,
}

/// 拓扑画布中的节点唯一标识
class _TopologyNodeSelection {
  /// 构造节点选中标识
  const _TopologyNodeSelection({required this.kind, required this.id});

  /// 节点类型
  final _TopologyNodeKind kind;

  /// 节点标识（主机 IP 或固定键）
  final String id;

  @override
  bool operator ==(Object other) {
    return other is _TopologyNodeSelection &&
        other.kind == kind &&
        other.id == id;
  }

  @override
  int get hashCode => Object.hash(kind, id);
}

/// 网关下挂的单个终端占位项（本机节点、远端设备或未扫描引导槽）
enum _TerminalSlotKind {
  /// 本机设备终端
  selfDevice,

  /// 扫描发现的远端局域网设备
  remoteHost,

  /// 未扫描时的可点击扫描引导槽
  scanPrompt,
}

/// 网关下挂终端槽位描述
class _TerminalSlot {
  /// 构造网关下挂终端槽位
  const _TerminalSlot({required this.kind, this.host});

  /// 槽位类型
  final _TerminalSlotKind kind;

  /// 远端设备探测结果（仅 [kind] 为 [_TerminalSlotKind.remoteHost] 时非空）
  final LanHostProbeResult? host;

  /// 返回槽位唯一布局键
  String get key {
    switch (kind) {
      case _TerminalSlotKind.selfDevice:
        return 'self';
      case _TerminalSlotKind.scanPrompt:
        return 'scan_prompt';
      case _TerminalSlotKind.remoteHost:
        return 'host:${host!.ip}';
    }
  }
}

/// 以默认网关为顶层根节点的局域网拓扑几何布局快照
class _TopologyLayout {
  /// 构造拓扑几何布局快照
  const _TopologyLayout({
    required this.canvasSize,
    required this.contentBounds,
    required this.centerX,
    required this.orderedUpstreams,
    required this.upstreamRects,
    required this.hubRect,
    required this.terminalSlots,
    required this.slotRects,
    required this.selfRect,
    required this.scanPromptRect,
    required this.hostRects,
    required this.gatewayHost,
    required this.selfHost,
    required this.matchedInterface,
    required this.otherInterfaces,
    required this.useSpineLayout,
    required this.spineTopY,
    required this.spineBottomY,
  });

  /// 虚拟画布总尺寸（含底部悬浮详情栏预留滚动余量）
  final Size canvasSize;

  /// 拓扑主体内容边界（用于首次打开与一键居中的自适应缩放）
  final Rect contentBounds;

  /// 画布水平中轴线横坐标
  final double centerX;

  /// 按自顶向下（最远上游 → 最近上级）排列的上级网关列表
  final List<UpstreamGatewayHop> orderedUpstreams;

  /// 按上级网关 IP 索引的节点区域映射
  final Map<String, Rect> upstreamRects;

  /// 当前网段核心节点：默认网关或目标网段汇聚卡片区域
  final Rect? hubRect;

  /// 网关下挂的全部终端槽位列表（按渲染顺序排列）
  final List<_TerminalSlot> terminalSlots;

  /// 按槽位键索引的终端卡片区域映射
  final Map<String, Rect> slotRects;

  /// 本机终端节点区域（手动输入非本机网段时为 `null`）
  final Rect? selfRect;

  /// 未扫描或暂无其他设备时的可点击扫描引导槽区域
  final Rect? scanPromptRect;

  /// 按远端主机 IP 索引的设备卡片区域映射
  final Map<String, Rect> hostRects;

  /// 若扫描命中当前网关 IP，保存其探测结果并入根节点展示
  final LanHostProbeResult? gatewayHost;

  /// 若扫描命中本机 IP，保存其探测结果并入本机节点展示
  final LanHostProbeResult? selfHost;

  /// 归属当前网段的本机网络接口（手动输入未知网段时为 `null`）
  final LocalNetworkInterfaceInfo? matchedInterface;

  /// 除当前网段接口外的其余活跃网卡列表
  final List<LocalNetworkInterfaceInfo> otherInterfaces;

  /// 终端层是否采用中央垂直总线双列排布（3 个及以上槽位启用）
  final bool useSpineLayout;

  /// 中央总线顶部起点纵坐标
  final double spineTopY;

  /// 中央总线底部终点纵坐标
  final double spineBottomY;
}

/// 局域网星型分层拓扑视图
///
/// 以「上级网关 / 运营商 NAT → 默认网关 / 目标网段」为顶部链路，将「本机设备」与扫描发现的局域网主机作为平级终端
/// 向下挂载，点选远端设备时高亮真实通信路径（本机 ↔ 默认网关 ↔ 目标设备），并支持
/// 铺满视口点阵底图、缩放居中控制与不挤压画布的悬浮底部详情卡片。
class LanTopologyView extends StatefulWidget {
  /// 构造局域网拓扑视图
  const LanTopologyView({
    super.key,
    required this.interfaces,
    required this.detectedSubnets,
    required this.selectedSubnetPrefix,
    required this.discoveredHosts,
    this.upstreamGateways = const <UpstreamGatewayHop>[],
    required this.loadingInterfaces,
    required this.interfacesError,
    required this.scanning,
    required this.hasScanned,
    required this.scanCancelled,
    required this.scannedHosts,
    required this.totalHosts,
    required this.scanError,
    this.filteredHijackedPorts = const <int>[],
    this.onDismissHijackNotice,
    required this.webHintPorts,
    required this.onSelectSubnet,
    required this.onStartScan,
    required this.onStopScan,
    required this.onOpenScanSettings,
    required this.onRefreshInterfaces,
    required this.onOpenPortInWorkbench,
    required this.onCopyText,
  });

  /// 当前设备活跃网络接口列表
  final List<LocalNetworkInterfaceInfo> interfaces;

  /// 自动识别出的私有 IPv4 `/24` 网段列表
  final List<String> detectedSubnets;

  /// 当前选中的目标 `/24` 网段前缀（如 `192.168.1`）
  final String selectedSubnetPrefix;

  /// 当前已发现的局域网活跃设备列表
  final List<LanHostProbeResult> discoveredHosts;

  /// 当前网段上游探测到的私网路由及 CGNAT 跃点列表（由近及远）
  final List<UpstreamGatewayHop> upstreamGateways;

  /// 是否正在读取本机网卡列表
  final bool loadingInterfaces;

  /// 本机网卡读取错误文案
  final String interfacesError;

  /// 是否正在扫描局域网
  final bool scanning;

  /// 是否已执行过至少一次扫描
  final bool hasScanned;

  /// 上次扫描是否被手动中止
  final bool scanCancelled;

  /// 已扫描主机数量
  final int scannedHosts;

  /// 扫描目标总主机数
  final int totalHosts;

  /// 扫描错误信息
  final String scanError;

  /// 最近一次扫描中被自动过滤的疑似透明劫持端口列表
  final List<int> filteredHijackedPorts;

  /// 关闭透明劫持过滤提示条回调
  final VoidCallback? onDismissHijackNotice;

  /// 可在内置工作台直接打开的 Web 端口集合
  final Set<int> webHintPorts;

  /// 切换目标网段前缀回调
  final ValueChanged<String> onSelectSubnet;

  /// 开始扫描回调
  final VoidCallback onStartScan;

  /// 停止扫描回调
  final VoidCallback onStopScan;

  /// 打开扫描参数与端口配置抽屉回调
  final VoidCallback onOpenScanSettings;

  /// 刷新本机网卡回调
  final VoidCallback onRefreshInterfaces;

  /// 在内置工作台打开指定 Web 端口回调
  final void Function(String ip, int port) onOpenPortInWorkbench;

  /// 复制文本到剪贴板回调
  final void Function(String text, String label) onCopyText;

  @override
  State<LanTopologyView> createState() => _LanTopologyViewState();
}

/// 局域网星型分层拓扑视图状态类
class _LanTopologyViewState extends State<LanTopologyView>
    with TickerProviderStateMixin {
  /// 画布最小缩放倍率
  static const double _minScale = 0.45;

  /// 画布最大缩放倍率
  static const double _maxScale = 2.5;

  /// 画布缩放与平移变换控制器
  final TransformationController _transformController =
      TransformationController();

  /// 扫描脉冲波纹动画控制器
  late final AnimationController _pulseController;

  /// 画布视角平滑过渡动画控制器
  late final AnimationController _cameraController;

  /// 当前视角过渡补间动画
  Animation<Matrix4>? _cameraAnimation;

  /// 当前选中的拓扑节点（为空时收起悬浮详情卡）
  _TopologyNodeSelection? _selectedNode;

  /// 最近一次执行自适应居中的视口宽度
  double? _lastFittedViewportWidth;

  /// 最近一次执行自适应居中的主体内容宽度
  double? _lastFittedContentWidth;

  /// 最近一次执行自适应居中时的上级网关数量（异步返回上游链且用户未手动移动时自动微调视角）
  int _lastFittedUpstreamCount = 0;

  /// 用户是否已手动平移或缩放过画布（重置视角后清零）
  bool _userHasInteracted = false;

  /// 当前是否正处于手指按住交互状态
  bool _isInteracting = false;

  /// 最近一次布局的视口尺寸（供惯性静止后软边界回弹使用）
  Size? _latestViewportSize;

  /// 最近一次布局的拓扑快照（供惯性静止后软边界回弹使用）
  _TopologyLayout? _latestLayout;

  /// 最近一次读取的系统减少动效标记
  bool _latestDisableAnimations = false;

  /// 监听惯性动画彻底静止后的尾随防抖定时器
  Timer? _inertiaSettleTimer;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    _cameraController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    )..addListener(_onCameraTick);
    _transformController.addListener(_onTransformChanged);

    if (widget.scanning) {
      _pulseController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant LanTopologyView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 同步扫描脉冲波纹动画启停
    if (widget.scanning != oldWidget.scanning) {
      if (widget.scanning) {
        _pulseController.repeat();
      } else {
        _pulseController.stop();
        _pulseController.reset();
      }
    }

    // 清理刷新或重扫后已失效的节点选中态
    if (_selectedNode != null) {
      final _TopologyNodeSelection current = _selectedNode!;
      if (current.kind == _TopologyNodeKind.discoveredHost) {
        final bool exists = widget.discoveredHosts.any(
          (LanHostProbeResult item) => item.ip == current.id,
        );
        if (!exists) {
          _selectedNode = null;
        }
      } else if (current.kind == _TopologyNodeKind.upstreamGateway) {
        final bool exists = widget.upstreamGateways.any(
          (UpstreamGatewayHop item) => item.ip == current.id,
        );
        if (!exists) {
          _selectedNode = null;
        }
      }
    }
  }

  @override
  void dispose() {
    _inertiaSettleTimer?.cancel();
    _transformController.removeListener(_onTransformChanged);
    _cameraController.removeListener(_onCameraTick);
    _cameraController.dispose();
    _pulseController.dispose();
    _transformController.dispose();
    super.dispose();
  }

  /// 监听矩阵变化以追踪 InteractiveViewer 内部惯性滑行是否已完全停止
  void _onTransformChanged() {
    if (_isInteracting || _cameraController.isAnimating) {
      return;
    }

    if (_inertiaSettleTimer != null) {
      _scheduleReachableCheckAfterSettle();
    }
  }

  /// 预约在画布变换连续静止 120ms 后执行一次越界软回弹，确保不与系统惯性动画竞争
  void _scheduleReachableCheckAfterSettle() {
    _inertiaSettleTimer?.cancel();
    _inertiaSettleTimer = Timer(const Duration(milliseconds: 120), () {
      _inertiaSettleTimer = null;
      if (!mounted || _isInteracting || _cameraController.isAnimating) {
        return;
      }

      final Size? viewportSize = _latestViewportSize;
      final _TopologyLayout? layout = _latestLayout;
      if (viewportSize == null || layout == null) {
        return;
      }

      _ensureContentReachable(
        viewportSize,
        layout,
        disableAnimations: _latestDisableAnimations,
      );
    });
  }

  /// 将视角补间动画当前帧写回 [TransformationController]
  void _onCameraTick() {
    final Animation<Matrix4>? anim = _cameraAnimation;
    if (anim != null) {
      _transformController.value = anim.value;
    }
  }

  /// 计算使拓扑根节点置顶且水平居中完整可见的适配变换矩阵
  Matrix4 _buildFitMatrix(Size viewportSize, _TopologyLayout layout) {
    const double horizontalMargin = 16.0;
    final double availableWidth = math.max(
      viewportSize.width - horizontalMargin * 2.0,
      200.0,
    );
    final double contentWidth = math.max(layout.contentBounds.width, 1.0);
    final double fitScale = (availableWidth / contentWidth).clamp(0.65, 1.0);
    final double scaledContentCenterX = layout.centerX * fitScale;
    final double offsetX = viewportSize.width / 2.0 - scaledContentCenterX;

    // 顶部留出 HUD 状态条空间，整体内容优先从顶部自然展开
    const double topSafeOffset = 58.0;
    final double contentHeight = layout.contentBounds.height * fitScale;
    final double spareHeight =
        viewportSize.height - topSafeOffset - contentHeight - 40.0;
    final double offsetY = spareHeight > 80.0
        ? topSafeOffset + math.min(spareHeight * 0.14, 32.0)
        : topSafeOffset;

    final Matrix4 matrix = Matrix4.identity();
    matrix.translateByDouble(offsetX, offsetY, 0.0, 1.0);
    matrix.scaleByDouble(fitScale, fitScale, 1.0, 1.0);
    return matrix;
  }

  /// 以动画（或遵守减少动效设置直接切换）将画布过渡到目标变换矩阵
  void _animateToMatrix(
    Matrix4 target, {
    required bool disableAnimations,
  }) {
    _cameraController.stop();
    if (disableAnimations) {
      _transformController.value = target;
      return;
    }

    _cameraAnimation = Matrix4Tween(
      begin: Matrix4.copy(_transformController.value),
      end: target,
    ).animate(
      CurvedAnimation(parent: _cameraController, curve: Curves.easeOutCubic),
    );
    _cameraController.forward(from: 0.0);
  }

  /// 围绕当前视口中心按比例放大或缩小画布
  void _zoomByFactor(
    double factor,
    Size viewportSize, {
    required bool disableAnimations,
  }) {
    final Matrix4 current = _transformController.value;
    final double currentScale = current.getMaxScaleOnAxis();
    final double nextScale = (currentScale * factor).clamp(
      _minScale,
      _maxScale,
    );
    final double ratio = nextScale / currentScale;
    if ((ratio - 1.0).abs() < 0.005) {
      return;
    }

    final double focalX = viewportSize.width / 2.0;
    final double focalY = viewportSize.height / 2.0;
    final Matrix4 scaleAroundFocal = Matrix4.identity();
    scaleAroundFocal.translateByDouble(focalX, focalY, 0.0, 1.0);
    scaleAroundFocal.scaleByDouble(ratio, ratio, 1.0, 1.0);
    scaleAroundFocal.translateByDouble(-focalX, -focalY, 0.0, 1.0);
    final Matrix4 target = scaleAroundFocal * current;
    _animateToMatrix(target, disableAnimations: disableAnimations);
  }

  /// 手势松手后检查拓扑主体是否几乎完全移出视口，仅在越界时轻柔拉回可视区边缘
  void _ensureContentReachable(
    Size viewportSize,
    _TopologyLayout layout, {
    required bool disableAnimations,
  }) {
    final Matrix4 current = _transformController.value;
    final Rect screenBounds = MatrixUtils.transformRect(
      current,
      layout.contentBounds,
    );
    const double minVisibleEdge = 88.0;
    const double topHudClearance = 56.0;

    double deltaX = 0.0;
    if (screenBounds.right < minVisibleEdge) {
      deltaX = minVisibleEdge - screenBounds.right;
    } else if (screenBounds.left > viewportSize.width - minVisibleEdge) {
      deltaX = (viewportSize.width - minVisibleEdge) - screenBounds.left;
    }

    double deltaY = 0.0;
    if (screenBounds.bottom < topHudClearance + minVisibleEdge) {
      deltaY = (topHudClearance + minVisibleEdge) - screenBounds.bottom;
    } else if (screenBounds.top > viewportSize.height - minVisibleEdge) {
      deltaY = (viewportSize.height - minVisibleEdge) - screenBounds.top;
    }

    if (deltaX.abs() < 1.0 && deltaY.abs() < 1.0) {
      return;
    }

    final Matrix4 shift = Matrix4.translationValues(deltaX, deltaY, 0.0);
    _animateToMatrix(
      shift * current,
      disableAnimations: disableAnimations,
    );
  }

  /// 首次布局、主体宽度变化或异步补齐上游路由链且用户未操作时自动执行适配居中
  void _ensureInitialFitted(Size viewportSize, _TopologyLayout layout) {
    final bool viewportChanged =
        _lastFittedViewportWidth == null ||
        (_lastFittedViewportWidth! - viewportSize.width).abs() > 2.0;
    final bool contentWidthChanged =
        _lastFittedContentWidth == null ||
        (_lastFittedContentWidth! - layout.contentBounds.width).abs() > 2.0;
    final bool upstreamArrived =
        !_userHasInteracted &&
        _lastFittedUpstreamCount != layout.orderedUpstreams.length;
    if (!viewportChanged && !contentWidthChanged && !upstreamArrived) {
      return;
    }

    _lastFittedViewportWidth = viewportSize.width;
    _lastFittedContentWidth = layout.contentBounds.width;
    _lastFittedUpstreamCount = layout.orderedUpstreams.length;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _transformController.value = _buildFitMatrix(viewportSize, layout);
      }
    });
  }

  /// 计算以默认网关为顶层根节点的完整拓扑坐标与画布尺寸
  _TopologyLayout _computeLayout({
    required Size viewportSize,
    required SubnetGatewayInfo gatewayInfo,
    required String normalizedSubnet,
  }) {
    // 拆分扫描结果：网关主机并入顶层根节点，本机主机并入本机终端节点，其余为远端设备
    LanHostProbeResult? gatewayHost;
    LanHostProbeResult? selfHost;
    final List<LanHostProbeResult> remoteHosts = <LanHostProbeResult>[];
    for (final LanHostProbeResult host in widget.discoveredHosts) {
      if (gatewayInfo.gatewayIp != null &&
          host.ip == gatewayInfo.gatewayIp &&
          gatewayHost == null) {
        gatewayHost = host;
      } else if (host.isSelf && selfHost == null) {
        selfHost = host;
      } else {
        remoteHosts.add(host);
      }
    }

    // 区分当前目标网段所属的本机接口与其余活跃网卡
    final LocalNetworkInterfaceInfo? matchedInterface =
        gatewayInfo.interfaceInfo;
    final List<LocalNetworkInterfaceInfo> otherInterfaces =
        <LocalNetworkInterfaceInfo>[];
    for (final LocalNetworkInterfaceInfo iface in widget.interfaces) {
      if (matchedInterface == null || iface.name != matchedInterface.name) {
        otherInterfaces.add(iface);
      }
    }

    // 组装网关下挂终端列表：本机（若归属当前网段）+ 远端设备（未扫描且无远端设备时附带可点击扫描槽）
    final List<_TerminalSlot> terminalSlots = <_TerminalSlot>[];
    if (matchedInterface != null || selfHost != null) {
      terminalSlots.add(
        const _TerminalSlot(kind: _TerminalSlotKind.selfDevice),
      );
    }

    for (final LanHostProbeResult host in remoteHosts) {
      terminalSlots.add(
        _TerminalSlot(kind: _TerminalSlotKind.remoteHost, host: host),
      );
    }

    if (normalizedSubnet.isNotEmpty &&
        remoteHosts.isEmpty &&
        !widget.scanning) {
      terminalSlots.add(
        const _TerminalSlot(kind: _TerminalSlotKind.scanPrompt),
      );
    }

    // 计算卡片与画布宽度，确保在竖屏手机下以 1.0x 原生清晰度展示
    const double sidePadding = 16.0;
    const double spineGap = 32.0;
    const double pairGap = 16.0;
    final double terminalCardWidth =
        ((viewportSize.width - sidePadding * 2.0 - spineGap) / 2.0).clamp(
          154.0,
          184.0,
        );
    final double pairRowWidth = terminalCardWidth * 2.0 + spineGap;
    final double maxContentWidth = math.max(304.0, pairRowWidth);
    final double canvasWidth = math.max(
      viewportSize.width,
      maxContentWidth + sidePadding * 2.0,
    );
    final double centerX = canvasWidth / 2.0;

    // 上游路由链（自顶向下：最远端 CGNAT / 上级路由 → 最近上级路由）
    const double topStartY = 20.0;
    double cursorY = topStartY;
    final List<UpstreamGatewayHop> orderedUpstreams =
        widget.upstreamGateways.reversed.toList();
    final Map<String, Rect> upstreamRects = <String, Rect>{};
    if (normalizedSubnet.isNotEmpty && orderedUpstreams.isNotEmpty) {
      for (int i = 0; i < orderedUpstreams.length; i += 1) {
        final UpstreamGatewayHop hop = orderedUpstreams[i];
        final double width = hop.isCgnat
            ? math.min(maxContentWidth, 248.0)
            : math.min(maxContentWidth, 276.0);
        final double height = hop.isCgnat ? 54.0 : 62.0;
        final Rect rect = Rect.fromLTWH(
          centerX - width / 2.0,
          cursorY,
          width,
          height,
        );
        upstreamRects[hop.ip] = rect;
        cursorY = rect.bottom + (i == orderedUpstreams.length - 1 ? 34.0 : 26.0);
      }
    }

    // 核心汇聚层：当前网段默认网关 / 目标网段卡片
    Rect? hubRect;
    if (normalizedSubnet.isNotEmpty) {
      final double hubWidth = math.min(maxContentWidth, 308.0);
      const double hubHeight = 90.0;
      hubRect = Rect.fromLTWH(
        centerX - hubWidth / 2.0,
        cursorY,
        hubWidth,
        hubHeight,
      );
      cursorY = hubRect.bottom;
    }

    // 第 2 层（下挂终端层）：1～2 个槽位水平并排直连，3 个及以上走中央垂直总线双列排布
    final Map<String, Rect> slotRects = <String, Rect>{};
    final Map<String, Rect> hostRects = <String, Rect>{};
    Rect? selfRect;
    Rect? scanPromptRect;
    final bool useSpineLayout = terminalSlots.length >= 3;
    double spineTopY = hubRect?.bottom ?? cursorY;
    double spineBottomY = spineTopY;
    const double terminalHeight = 90.0;

    /// 将计算好的槽位坐标写入对应类型索引表
    void registerSlotRect(_TerminalSlot slot, Rect rect) {
      slotRects[slot.key] = rect;
      switch (slot.kind) {
        case _TerminalSlotKind.selfDevice:
          selfRect = rect;
        case _TerminalSlotKind.scanPrompt:
          scanPromptRect = rect;
        case _TerminalSlotKind.remoteHost:
          hostRects[slot.host!.ip] = rect;
      }
    }

    if (terminalSlots.isNotEmpty) {
      if (!useSpineLayout) {
        final double rowTop = hubRect != null ? hubRect.bottom + 50.0 : topStartY;
        if (terminalSlots.length == 1) {
          final double singleWidth = math.min(maxContentWidth, 232.0);
          registerSlotRect(
            terminalSlots.first,
            Rect.fromLTWH(
              centerX - singleWidth / 2.0,
              rowTop,
              singleWidth,
              terminalHeight,
            ),
          );
        } else {
          final double totalWidth = terminalCardWidth * 2.0 + pairGap;
          final double leftX = centerX - totalWidth / 2.0;
          registerSlotRect(
            terminalSlots[0],
            Rect.fromLTWH(leftX, rowTop, terminalCardWidth, terminalHeight),
          );
          registerSlotRect(
            terminalSlots[1],
            Rect.fromLTWH(
              leftX + terminalCardWidth + pairGap,
              rowTop,
              terminalCardWidth,
              terminalHeight,
            ),
          );
        }
        cursorY = rowTop + terminalHeight;
      } else {
        const double rowGap = 16.0;
        final double firstRowTop = hubRect != null
            ? hubRect.bottom + 42.0
            : topStartY;
        final int pairCount = terminalSlots.length ~/ 2;
        final bool hasOddTail = terminalSlots.length.isOdd;
        spineTopY = hubRect?.bottom ?? topStartY;

        for (int row = 0; row < pairCount; row += 1) {
          final double top = firstRowTop + row * (terminalHeight + rowGap);
          final _TerminalSlot leftSlot = terminalSlots[row * 2];
          final _TerminalSlot rightSlot = terminalSlots[row * 2 + 1];
          registerSlotRect(
            leftSlot,
            Rect.fromLTWH(
              centerX - spineGap / 2.0 - terminalCardWidth,
              top,
              terminalCardWidth,
              terminalHeight,
            ),
          );
          registerSlotRect(
            rightSlot,
            Rect.fromLTWH(
              centerX + spineGap / 2.0,
              top,
              terminalCardWidth,
              terminalHeight,
            ),
          );
          spineBottomY = top + terminalHeight / 2.0;
          cursorY = top + terminalHeight;
        }

        if (hasOddTail) {
          final double tailTop = cursorY + 28.0;
          final double tailWidth = math.min(maxContentWidth, 224.0);
          registerSlotRect(
            terminalSlots.last,
            Rect.fromLTWH(
              centerX - tailWidth / 2.0,
              tailTop,
              tailWidth,
              terminalHeight,
            ),
          );
          spineBottomY = tailTop;
          cursorY = tailTop + terminalHeight;
        }
      }
    }

    final Rect contentBounds = Rect.fromLTRB(
      centerX - maxContentWidth / 2.0,
      topStartY,
      centerX + maxContentWidth / 2.0,
      cursorY,
    );

    final double canvasHeight = math.max(
      viewportSize.height,
      cursorY + 240.0,
    );

    return _TopologyLayout(
      canvasSize: Size(canvasWidth, canvasHeight),
      contentBounds: contentBounds,
      centerX: centerX,
      orderedUpstreams: orderedUpstreams,
      upstreamRects: upstreamRects,
      hubRect: hubRect,
      terminalSlots: terminalSlots,
      slotRects: slotRects,
      selfRect: selfRect,
      scanPromptRect: scanPromptRect,
      hostRects: hostRects,
      gatewayHost: gatewayHost,
      selfHost: selfHost,
      matchedInterface: matchedInterface,
      otherInterfaces: otherInterfaces,
      useSpineLayout: useSpineLayout,
      spineTopY: spineTopY,
      spineBottomY: spineBottomY,
    );
  }

  /// 返回网卡类型对应的展示图标
  IconData _interfaceIcon(LocalInterfaceType type) {
    switch (type) {
      case LocalInterfaceType.wifi:
        return Icons.wifi_rounded;
      case LocalInterfaceType.ethernet:
        return Icons.settings_ethernet_rounded;
      case LocalInterfaceType.vpn:
        return Icons.vpn_lock_rounded;
      case LocalInterfaceType.cellular:
        return Icons.signal_cellular_alt_rounded;
      case LocalInterfaceType.loopback:
        return Icons.loop_rounded;
      case LocalInterfaceType.other:
        return Icons.device_hub_rounded;
    }
  }

  /// 返回网卡类型对应的本地化标签文本
  String _interfaceTypeLabel(BuildContext context, LocalInterfaceType type) {
    switch (type) {
      case LocalInterfaceType.wifi:
        return context.l10n.toolsLanTypeWifi;
      case LocalInterfaceType.ethernet:
        return context.l10n.toolsLanTypeEthernet;
      case LocalInterfaceType.vpn:
        return 'VPN';
      case LocalInterfaceType.cellular:
        return context.l10n.toolsLanTypeCellular;
      case LocalInterfaceType.loopback:
        return 'Loopback';
      case LocalInterfaceType.other:
        return context.l10n.toolsLanTypeOther;
    }
  }

  /// 返回局域网设备角色对应的展示图标
  IconData _roleIcon(LanDeviceRole role) {
    switch (role) {
      case LanDeviceRole.gateway:
        return Icons.router_rounded;
      case LanDeviceRole.self:
        return Icons.smartphone_rounded;
      case LanDeviceRole.virtualization:
        return Icons.dns_rounded;
      case LanDeviceRole.nas:
        return Icons.storage_rounded;
      case LanDeviceRole.sshServer:
        return Icons.terminal_rounded;
      case LanDeviceRole.remoteDesktop:
        return Icons.desktop_windows_rounded;
      case LanDeviceRole.webService:
        return Icons.language_rounded;
      case LanDeviceRole.host:
        return Icons.devices_other_rounded;
    }
  }

  /// 返回局域网设备角色对应的本地化标签
  String _roleLabel(BuildContext context, LanDeviceRole role) {
    switch (role) {
      case LanDeviceRole.gateway:
        return context.l10n.toolsLanRoleGateway;
      case LanDeviceRole.self:
        return context.l10n.toolsLanRoleSelf;
      case LanDeviceRole.virtualization:
        return context.l10n.toolsLanRoleVirtualization;
      case LanDeviceRole.nas:
        return context.l10n.toolsLanRoleNas;
      case LanDeviceRole.sshServer:
        return context.l10n.toolsLanRoleSsh;
      case LanDeviceRole.remoteDesktop:
        return context.l10n.toolsLanRoleRemoteDesktop;
      case LanDeviceRole.webService:
        return context.l10n.toolsLanRoleWeb;
      case LanDeviceRole.host:
        return context.l10n.toolsLanRoleHost;
    }
  }

  /// 返回局域网设备角色对应的语义强调色
  Color _roleAccentColor(LanDeviceRole role, ColorScheme colorScheme) {
    switch (role) {
      case LanDeviceRole.self:
        return AppTheme.statusOnline;
      case LanDeviceRole.gateway:
      case LanDeviceRole.webService:
      case LanDeviceRole.remoteDesktop:
        return colorScheme.primary;
      case LanDeviceRole.virtualization:
        return colorScheme.tertiary;
      case LanDeviceRole.nas:
        return AppTheme.statusWarning;
      case LanDeviceRole.sshServer:
        return colorScheme.secondary;
      case LanDeviceRole.host:
        return colorScheme.onSurfaceVariant;
    }
  }

  /// 根据响应延迟返回对应的语义状态色
  Color _latencyColor(int latencyMs, ColorScheme colorScheme) {
    if (latencyMs <= 15) {
      return AppTheme.statusOnline;
    }

    if (latencyMs <= 60) {
      return AppTheme.statusWarning;
    }

    return colorScheme.onSurfaceVariant;
  }

  /// 提取网卡的首个可扫描私有 IPv4 `/24` 网段前缀，不存在时返回 `null`
  String? _firstPrivateSubnetPrefix(LocalNetworkInterfaceInfo iface) {
    for (final LocalNetworkAddressInfo addr in iface.addresses) {
      if (addr.isPrivateIpv4 && addr.ipv4SubnetPrefix != null) {
        return addr.ipv4SubnetPrefix;
      }
    }

    return null;
  }

  /// 提取网卡匹配当前网段的 IPv4 地址（未命中时回退首条地址）
  String _resolvePrimaryInterfaceIp(
    LocalNetworkInterfaceInfo? iface,
    String normalizedSubnet,
    LanHostProbeResult? selfHost,
  ) {
    if (selfHost != null) {
      return selfHost.ip;
    }

    if (iface == null || iface.addresses.isEmpty) {
      return '-';
    }

    for (final LocalNetworkAddressInfo addr in iface.addresses) {
      if (!addr.isIpv6 && addr.ipv4SubnetPrefix == normalizedSubnet) {
        return addr.address;
      }
    }

    return iface.addresses.first.address;
  }

  /// 构建顶部紧凑扫描控制条（网段切换、扫描参数设置与开始/停止按钮）
  Widget _buildTopControlBar(
    BuildContext context,
    String normalizedSubnet,
  ) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final double progress = widget.totalHosts > 0
        ? (widget.scannedHosts / widget.totalHosts).clamp(0.0, 1.0)
        : 0.0;

    final List<String> chipSubnets = <String>[...widget.detectedSubnets];
    if (normalizedSubnet.isNotEmpty && !chipSubnets.contains(normalizedSubnet)) {
      chipSubnets.insert(0, normalizedSubnet);
    }

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color ?? colorScheme.surface,
        border: Border(
          bottom: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: chipSubnets.isEmpty
                    ? Text(
                        context.l10n.toolsLanNoInterfaces,
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      )
                    : ShaderMask(
                        shaderCallback: (Rect bounds) {
                          return const LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: <Color>[
                              Colors.white,
                              Colors.white,
                              Colors.transparent,
                            ],
                            stops: <double>[0.0, 0.88, 1.0],
                          ).createShader(bounds);
                        },
                        blendMode: BlendMode.dstIn,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.only(right: 16),
                          child: Row(
                            children: chipSubnets.map((String prefix) {
                              final bool selected = prefix == normalizedSubnet;
                              return Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  label: Text(
                                    '$prefix.0/24',
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 12,
                                    ),
                                  ),
                                  selected: selected,
                                  visualDensity: const VisualDensity(
                                    horizontal: -2,
                                    vertical: -3,
                                  ),
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  onSelected: widget.scanning
                                      ? null
                                      : (_) => widget.onSelectSubnet(prefix),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: context.l10n.toolsLanScanConfigTooltip,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 36,
                  height: 36,
                ),
                padding: EdgeInsets.zero,
                iconSize: 20,
                icon: const Icon(Icons.tune_rounded),
                onPressed: widget.onOpenScanSettings,
              ),
              const SizedBox(width: 4),
              if (widget.scanning)
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    minimumSize: const Size(0, 36),
                  ),
                  onPressed: widget.onStopScan,
                  icon: const Icon(Icons.stop_rounded, size: 17),
                  label: Text(
                    context.l10n.commonStop,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                )
              else
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    minimumSize: const Size(0, 36),
                  ),
                  onPressed: widget.onStartScan,
                  icon: const Icon(Icons.radar_rounded, size: 17),
                  label: Text(
                    context.l10n.toolsLanStartScan,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
            ],
          ),
          if (widget.scanning || widget.hasScanned) ...<Widget>[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 4,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              widget.scanning
                  ? context.l10n.toolsLanScanProgress(
                      widget.scannedHosts,
                      widget.totalHosts,
                      widget.discoveredHosts.length,
                    )
                  : widget.scanCancelled
                  ? context.l10n.toolsLanScanStopped(
                      widget.scannedHosts,
                      widget.totalHosts,
                      widget.discoveredHosts.length,
                    )
                  : context.l10n.toolsLanScanFinished(
                      widget.discoveredHosts.length,
                    ),
              style: textTheme.bodySmall?.copyWith(
                fontSize: 11.5,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          if (widget.scanError.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              widget.scanError,
              style: textTheme.bodySmall?.copyWith(
                color: AppTheme.statusError,
                fontSize: 11.5,
              ),
            ),
          ],
          if (widget.filteredHijackedPorts.isNotEmpty)
            AppNoticeBanner(
              margin: const EdgeInsets.only(top: 6),
              tone: AppNoticeTone.warning,
              icon: Icons.shield_outlined,
              message: context.l10n.toolsLanHijackedPortsNotice(
                widget.filteredHijackedPorts.join(', '),
              ),
              dismissTooltip: MaterialLocalizations.of(
                context,
              ).closeButtonTooltip,
              onDismiss: widget.onDismissHijackNotice,
            ),
        ],
      ),
    );
  }

  /// 构建统一的拓扑节点容器外壳（提供分层阴影、选中高光与水波纹反馈）
  Widget _buildNodeShell({
    required BuildContext context,
    required Rect rect,
    required bool selected,
    required bool accented,
    required VoidCallback onTap,
    required Widget child,
    double borderRadius = 15.0,
    Color? accentColor,
    EdgeInsetsGeometry padding = const EdgeInsets.symmetric(
      horizontal: 11,
      vertical: 9,
    ),
  }) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color cardBg = Theme.of(context).cardTheme.color ?? colorScheme.surface;
    final Color effectiveAccent = accentColor ?? colorScheme.primary;
    final Color fillColor = selected
        ? Color.alphaBlend(
            effectiveAccent.withValues(alpha: isDark ? 0.18 : 0.08),
            cardBg,
          )
        : cardBg;
    final Color borderColor = selected
        ? effectiveAccent
        : accented
        ? effectiveAccent.withValues(alpha: isDark ? 0.58 : 0.48)
        : colorScheme.outlineVariant.withValues(alpha: isDark ? 0.5 : 0.72);

    return Positioned(
      left: rect.left,
      top: rect.top,
      width: rect.width,
      height: rect.height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: selected
                  ? effectiveAccent.withValues(alpha: isDark ? 0.24 : 0.16)
                  : colorScheme.shadow.withValues(alpha: isDark ? 0.28 : 0.07),
              blurRadius: selected ? 14 : 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Material(
          color: fillColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
            side: BorderSide(
              color: borderColor,
              width: selected ? 2.0 : 1.15,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }

  /// 构建位于默认网关上方的单个上级网关或运营商 CGNAT 跃点卡片
  Widget _buildUpstreamGatewayNode(
    BuildContext context,
    UpstreamGatewayHop hop,
    Rect rect,
  ) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool selected =
        _selectedNode?.kind == _TopologyNodeKind.upstreamGateway &&
        _selectedNode?.id == hop.ip;
    final String badgeText = hop.isCgnat
        ? context.l10n.toolsLanCgnatGatewayBadge
        : context.l10n.toolsLanUpstreamGatewayBadge;
    final String hopText = context.l10n.toolsLanHopNumber(hop.hop);
    final List<int> previewPorts = hop.openPorts.take(3).toList();

    return _buildNodeShell(
      context: context,
      rect: rect,
      selected: selected,
      accented: !hop.isCgnat,
      borderRadius: 14,
      accentColor: hop.isCgnat
          ? colorScheme.outline
          : colorScheme.primary,
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      onTap: () {
        setState(() {
          _selectedNode = _TopologyNodeSelection(
            kind: _TopologyNodeKind.upstreamGateway,
            id: hop.ip,
          );
        });
      },
      child: Row(
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: hop.isCgnat
                  ? colorScheme.surfaceContainerHighest
                  : colorScheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              hop.isCgnat ? Icons.public_rounded : Icons.hub_rounded,
              size: 18,
              color: hop.isCgnat
                  ? colorScheme.onSurfaceVariant
                  : colorScheme.primary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5.5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: hop.isCgnat
                            ? colorScheme.surfaceContainerHighest
                            : colorScheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        badgeText,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: hop.isCgnat
                              ? colorScheme.onSurfaceVariant
                              : colorScheme.onSecondaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      hopText,
                      style: textTheme.bodySmall?.copyWith(
                        fontSize: 10.5,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (hop.latencyMs != null) ...<Widget>[
                      const Spacer(),
                      Text(
                        '${hop.latencyMs}ms',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: _latencyColor(hop.latencyMs!, colorScheme),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        hop.ip,
                        style: textTheme.titleSmall?.copyWith(
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          height: 1.15,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    for (final int port in previewPorts)
                      Container(
                        margin: const EdgeInsets.only(left: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: widget.webHintPorts.contains(port)
                              ? colorScheme.primaryContainer.withValues(
                                  alpha: 0.75,
                                )
                              : colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          ':$port',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: widget.webHintPorts.contains(port)
                                ? colorScheme.onPrimaryContainer
                                : colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 构建顶层根节点：默认网关 / 目标网段汇聚卡片
  Widget _buildSubnetHubNode(
    BuildContext context,
    Rect rect,
    String normalizedSubnet,
    SubnetGatewayInfo gatewayInfo,
    LanHostProbeResult? gatewayHost,
  ) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool selected = _selectedNode?.kind == _TopologyNodeKind.subnetHub;
    final bool hasGateway = gatewayInfo.gatewayIp != null;
    final String titleText = hasGateway
        ? (gatewayInfo.isSystemDetected
              ? context.l10n.toolsLanSystemGatewayBadge
              : context.l10n.toolsLanInferredGatewayBadge)
        : context.l10n.toolsLanSubnetHubLabel;
    final String primaryIp = hasGateway
        ? gatewayInfo.gatewayIp!
        : '$normalizedSubnet.0/24';
    final String dnsLine = gatewayInfo.dnsServers.isNotEmpty
        ? '${context.l10n.toolsLanDnsLabel} ${gatewayInfo.dnsServers.take(2).join(', ')}'
        : context.l10n.toolsLanTopologyDevicesSummary(
            widget.discoveredHosts.length,
          );

    return _buildNodeShell(
      context: context,
      rect: rect,
      selected: selected,
      accented: true,
      borderRadius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: () {
        setState(() {
          _selectedNode = const _TopologyNodeSelection(
            kind: _TopologyNodeKind.subnetHub,
            id: 'hub',
          );
        });
      },
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              hasGateway ? Icons.router_rounded : Icons.lan_rounded,
              size: 23,
              color: colorScheme.primary,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer.withValues(
                          alpha: 0.9,
                        ),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        titleText,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                    if (gatewayHost != null) ...<Widget>[
                      const SizedBox(width: 6),
                      Text(
                        '${gatewayHost.latencyMs}ms',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _latencyColor(
                            gatewayHost.latencyMs,
                            colorScheme,
                          ),
                        ),
                      ),
                    ],
                    const Spacer(),
                    if (hasGateway)
                      Text(
                        '$normalizedSubnet.0/24',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 10.5,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  primaryIp,
                  style: textTheme.titleSmall?.copyWith(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                    height: 1.15,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  dnsLine,
                  style: textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    color: colorScheme.onSurfaceVariant,
                    height: 1.15,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 构建网关下挂的本机终端节点卡片（展示本机 IP、接入网卡与其余网卡计数徽标）
  Widget _buildSelfTerminalNode(
    BuildContext context,
    _TopologyLayout layout,
    String normalizedSubnet,
  ) {
    final Rect rect = layout.selfRect!;
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool selected = _selectedNode?.kind == _TopologyNodeKind.thisDevice;
    final LocalNetworkInterfaceInfo? iface = layout.matchedInterface;
    final String selfIp = _resolvePrimaryInterfaceIp(
      iface,
      normalizedSubnet,
      layout.selfHost,
    );
    final int otherCount = layout.otherInterfaces.length;

    return _buildNodeShell(
      context: context,
      rect: rect,
      selected: selected,
      accented: true,
      accentColor: AppTheme.statusOnline,
      padding: EdgeInsets.zero,
      onTap: () {
        setState(() {
          _selectedNode = const _TopologyNodeSelection(
            kind: _TopologyNodeKind.thisDevice,
            id: 'self',
          );
        });
      },
      child: Stack(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: AppTheme.statusOnline.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: const Icon(
                        Icons.smartphone_rounded,
                        size: 13.5,
                        color: AppTheme.statusOnline,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(right: 14),
                        child: Text(
                          context.l10n.toolsLanThisDevice,
                          style: textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  selfIp,
                  style: textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: colorScheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 5),
                Row(
                  children: <Widget>[
                    if (iface != null)
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.primaryContainer.withValues(
                              alpha: 0.8,
                            ),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            '${iface.name} · ${_interfaceTypeLabel(context, iface.type)}',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onPrimaryContainer,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    if (otherCount > 0) ...<Widget>[
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          context.l10n.toolsLanMoreNicsBadge(otherCount),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          // 卡片右上角固定在线指示绿点
          Positioned(
            top: 9,
            right: 9,
            child: Container(
              width: 11,
              height: 11,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppTheme.statusOnline.withValues(alpha: 0.22),
                shape: BoxShape.circle,
              ),
              child: Container(
                width: 6.5,
                height: 6.5,
                decoration: const BoxDecoration(
                  color: AppTheme.statusOnline,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建网关下挂的单个局域网远端设备节点卡片
  Widget _buildDiscoveredHostNode(
    BuildContext context,
    LanHostProbeResult host,
    Rect rect,
    String? gatewayIp,
  ) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool selected =
        _selectedNode?.kind == _TopologyNodeKind.discoveredHost &&
        _selectedNode?.id == host.ip;
    final LanDeviceRole role = LanScannerService.inferDeviceRole(
      host,
      gatewayIp: gatewayIp,
    );
    final Color roleColor = _roleAccentColor(role, colorScheme);
    final Color latencyTint = _latencyColor(host.latencyMs, colorScheme);
    final List<int> previewPorts = host.openPorts.take(2).toList();
    final int remainingPorts = host.openPorts.length - previewPorts.length;

    return _buildNodeShell(
      context: context,
      rect: rect,
      selected: selected,
      accented: false,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      onTap: () {
        setState(() {
          _selectedNode = _TopologyNodeSelection(
            kind: _TopologyNodeKind.discoveredHost,
            id: host.ip,
          );
        });
      },
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: roleColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Icon(_roleIcon(role), size: 13.5, color: roleColor),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  host.ip,
                  style: textTheme.labelLarge?.copyWith(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  host.hostname.isNotEmpty
                      ? host.hostname
                      : _roleLabel(context, role),
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 11,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '${host.latencyMs}ms',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: latencyTint,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              for (final int port in previewPorts)
                Container(
                  margin: const EdgeInsets.only(right: 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: widget.webHintPorts.contains(port)
                        ? colorScheme.primaryContainer.withValues(alpha: 0.8)
                        : colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    ':$port',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: widget.webHintPorts.contains(port)
                          ? colorScheme.onPrimaryContainer
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              if (remainingPorts > 0)
                Text(
                  '+$remainingPorts',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10.5,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// 构建未扫描或暂无其他远端设备时的可点击扫描引导槽位卡片
  Widget _buildScanPromptNode(BuildContext context, Rect rect) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Positioned(
      left: rect.left,
      top: rect.top,
      width: rect.width,
      height: rect.height,
      child: Material(
        color: colorScheme.surfaceContainerLow.withValues(alpha: 0.92),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
          side: BorderSide(
            color: colorScheme.primary.withValues(alpha: 0.42),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onStartScan,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  Icons.radar_rounded,
                  size: 22,
                  color: colorScheme.primary,
                ),
                const SizedBox(height: 5),
                Text(
                  context.l10n.toolsLanTopologyScanSlotTitle,
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                    color: colorScheme.primary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  context.l10n.toolsLanTopologyScanSlotSubtitle,
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 11,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 构建画布左上角可点击网卡状态浮标与右上角缩放居中工具条
  List<Widget> _buildCanvasOverlayHud(
    BuildContext context,
    Size viewportSize,
    _TopologyLayout layout,
    bool disableAnimations,
  ) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Color surfaceTint =
        (Theme.of(context).cardTheme.color ?? colorScheme.surface).withValues(
          alpha: 0.92,
        );
    final BorderSide borderSide = BorderSide(
      color: colorScheme.outlineVariant.withValues(alpha: 0.6),
    );
    final bool interfacesPanelOpen =
        _selectedNode?.kind == _TopologyNodeKind.allInterfaces;
    final String summaryText =
        '${context.l10n.toolsLanActiveInterfacesCount(widget.interfaces.length)}'
        ' · ${context.l10n.toolsLanTopologyDevicesSummary(widget.discoveredHosts.length)}';

    /// 构建画布控制条内的单个小尺寸图标按钮
    Widget buildToolButton({
      required IconData icon,
      required String tooltip,
      required VoidCallback onPressed,
    }) {
      return IconButton(
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints.tightFor(width: 34, height: 34),
        padding: EdgeInsets.zero,
        iconSize: 18,
        icon: Icon(icon),
        onPressed: onPressed,
      );
    }

    return <Widget>[
      Positioned(
        left: 12,
        top: 10,
        child: Material(
          color: interfacesPanelOpen
              ? colorScheme.primaryContainer.withValues(alpha: 0.92)
              : surfaceTint,
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
            side: interfacesPanelOpen
                ? BorderSide(color: colorScheme.primary, width: 1.2)
                : borderSide,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              setState(() {
                if (interfacesPanelOpen) {
                  _selectedNode = null;
                } else {
                  _selectedNode = const _TopologyNodeSelection(
                    kind: _TopologyNodeKind.allInterfaces,
                    id: 'all_interfaces',
                  );
                }
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.layers_rounded,
                    size: 14,
                    color: interfacesPanelOpen
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    summaryText,
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: interfacesPanelOpen
                          ? colorScheme.onPrimaryContainer
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      Positioned(
        right: 12,
        top: 10,
        child: Material(
          color: surfaceTint,
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
            side: borderSide,
          ),
          clipBehavior: Clip.antiAlias,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              buildToolButton(
                icon: Icons.remove_rounded,
                tooltip: '-',
                onPressed: () => _zoomByFactor(
                  0.82,
                  viewportSize,
                  disableAnimations: disableAnimations,
                ),
              ),
              Container(
                width: 1,
                height: 18,
                color: colorScheme.outlineVariant.withValues(alpha: 0.45),
              ),
              buildToolButton(
                icon: Icons.add_rounded,
                tooltip: '+',
                onPressed: () => _zoomByFactor(
                  1.22,
                  viewportSize,
                  disableAnimations: disableAnimations,
                ),
              ),
              Container(
                width: 1,
                height: 18,
                color: colorScheme.outlineVariant.withValues(alpha: 0.45),
              ),
              buildToolButton(
                icon: Icons.center_focus_strong_rounded,
                tooltip: context.l10n.toolsLanResetViewTooltip,
                onPressed: () {
                  _userHasInteracted = false;
                  _animateToMatrix(
                    _buildFitMatrix(viewportSize, layout),
                    disableAnimations: disableAnimations,
                  );
                },
              ),
            ],
          ),
        ),
      ),
    ];
  }

  /// 构建悬浮在画布底部的节点详情卡片（不挤压画布尺寸并完整适配底部安全区）
  Widget _buildFloatingInspector(
    BuildContext context,
    _TopologyLayout layout,
    String normalizedSubnet,
    SubnetGatewayInfo gatewayInfo,
  ) {
    final double bottomSafeInset = MediaQuery.paddingOf(context).bottom;
    final _TopologyNodeSelection? selection = _selectedNode;
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    Widget? content;
    if (selection != null) {
      switch (selection.kind) {
        case _TopologyNodeKind.upstreamGateway:
          final UpstreamGatewayHop? hop = widget.upstreamGateways
              .cast<UpstreamGatewayHop?>()
              .firstWhere(
                (UpstreamGatewayHop? item) => item?.ip == selection.id,
                orElse: () => null,
              );
          if (hop != null) {
            content = _buildUpstreamInspectorContent(
              context,
              hop,
              colorScheme,
              textTheme,
            );
          }
        case _TopologyNodeKind.subnetHub:
          content = _buildHubInspectorContent(
            context,
            normalizedSubnet,
            gatewayInfo,
            layout.gatewayHost,
            colorScheme,
            textTheme,
          );
        case _TopologyNodeKind.thisDevice:
          content = _buildSelfInspectorContent(
            context,
            layout,
            colorScheme,
            textTheme,
          );
        case _TopologyNodeKind.allInterfaces:
          content = _buildAllInterfacesInspectorContent(
            context,
            colorScheme,
            textTheme,
          );
        case _TopologyNodeKind.discoveredHost:
          final LanHostProbeResult? host = widget.discoveredHosts
              .cast<LanHostProbeResult?>()
              .firstWhere(
                (LanHostProbeResult? item) => item?.ip == selection.id,
                orElse: () => null,
              );
          if (host != null) {
            content = _buildHostInspectorContent(
              context,
              host,
              gatewayInfo.gatewayIp,
              colorScheme,
              textTheme,
            );
          }
      }
    }

    return Positioned(
      left: 12,
      right: 12,
      bottom: bottomSafeInset + 12,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (Widget child, Animation<double> animation) {
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.14),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        child: content == null
            ? const SizedBox.shrink(key: ValueKey<String>('empty'))
            : DecoratedBox(
                key: ValueKey<String>('${selection!.kind}:${selection.id}'),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: colorScheme.shadow.withValues(
                        alpha: isDark ? 0.45 : 0.14,
                      ),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Material(
                  color: Theme.of(context).cardTheme.color ?? colorScheme.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.65),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 10, 14),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 260),
                      child: SingleChildScrollView(child: content),
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  /// 构建详情卡片通用标题栏（含徽章与关闭按钮）
  Widget _buildInspectorHeader({
    required BuildContext context,
    required IconData icon,
    required String title,
    String? badge,
    Color? badgeColor,
    Widget? trailingAction,
  }) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Row(
      children: <Widget>[
        Icon(icon, size: 19, color: badgeColor ?? colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: <Widget>[
              Text(
                title,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (badge != null && badge.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: (badgeColor ?? colorScheme.primary).withValues(
                      alpha: 0.14,
                    ),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    badge,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: badgeColor ?? colorScheme.primary,
                    ),
                  ),
                ),
            ],
          ),
        ),
        ?trailingAction,
        _buildCompactIconButton(
          tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
          icon: Icons.close_rounded,
          iconSize: 18,
          buttonSize: 32,
          onPressed: () {
            setState(() {
              _selectedNode = null;
            });
          },
        ),
      ],
    );
  }

  /// 构建不触发 Material 3 默认 48dp 触控盒膨胀的紧凑图标按钮
  Widget _buildCompactIconButton({
    required String tooltip,
    required IconData icon,
    required double iconSize,
    required double buttonSize,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        minimumSize: Size(buttonSize, buttonSize),
        fixedSize: Size(buttonSize, buttonSize),
        padding: EdgeInsets.zero,
      ),
      constraints: BoxConstraints.tightFor(
        width: buttonSize,
        height: buttonSize,
      ),
      padding: EdgeInsets.zero,
      iconSize: iconSize,
      icon: Icon(icon),
      onPressed: onPressed,
    );
  }

  /// 构建本机终端节点详情内容（包含当前接入网卡地址、开放端口及全部其余网卡切换入口）
  Widget _buildSelfInspectorContent(
    BuildContext context,
    _TopologyLayout layout,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    final LocalNetworkInterfaceInfo? iface = layout.matchedInterface;
    final LanHostProbeResult? selfHost = layout.selfHost;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _buildInspectorHeader(
          context: context,
          icon: Icons.smartphone_rounded,
          title: context.l10n.toolsLanThisDevice,
          badge: iface != null
              ? '${iface.name} · ${_interfaceTypeLabel(context, iface.type)}'
              : context.l10n.toolsLanSelfBadge,
          badgeColor: AppTheme.statusOnline,
          trailingAction: TextButton.icon(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 30),
            ),
            onPressed: widget.loadingInterfaces
                ? null
                : widget.onRefreshInterfaces,
            icon: const Icon(Icons.refresh_rounded, size: 15),
            label: Text(
              context.l10n.commonRefresh,
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ),
        if (iface != null) ...<Widget>[
          const SizedBox(height: 8),
          for (final LocalNetworkAddressInfo addr in iface.addresses)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Row(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: addr.isIpv6
                          ? colorScheme.tertiaryContainer.withValues(alpha: 0.7)
                          : colorScheme.primaryContainer.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      addr.isIpv6 ? 'IPv6' : 'IPv4',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: addr.isIpv6
                            ? colorScheme.onTertiaryContainer
                            : colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      addr.address,
                      style: textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        fontSize: 12,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  _buildCompactIconButton(
                    tooltip: context.l10n.commonCopy,
                    icon: Icons.copy_rounded,
                    iconSize: 15,
                    buttonSize: 28,
                    onPressed: () =>
                        widget.onCopyText(addr.address, addr.address),
                  ),
                ],
              ),
            ),
        ],
        if (selfHost != null && selfHost.openPorts.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          _buildPortChips(context, selfHost.ip, selfHost.openPorts),
        ],
        if (layout.otherInterfaces.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Divider(
            height: 1,
            color: colorScheme.outlineVariant.withValues(alpha: 0.45),
          ),
          const SizedBox(height: 8),
          Text(
            context.l10n.toolsLanOtherInterfacesTitle(
              layout.otherInterfaces.length,
            ),
            style: textTheme.labelMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          for (int i = 0; i < layout.otherInterfaces.length; i += 1) ...<Widget>[
            if (i > 0)
              Divider(
                height: 10,
                color: colorScheme.outlineVariant.withValues(alpha: 0.35),
              ),
            _buildCompactInterfaceRow(
              context,
              layout.otherInterfaces[i],
              colorScheme,
              textTheme,
            ),
          ],
        ],
      ],
    );
  }

  /// 构建全部活跃网卡速览面板（支持快速复制与一键切换目标扫描网段）
  Widget _buildAllInterfacesInspectorContent(
    BuildContext context,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _buildInspectorHeader(
          context: context,
          icon: Icons.layers_rounded,
          title: context.l10n.toolsLanInterfacesSection(
            widget.interfaces.length,
          ),
          trailingAction: TextButton.icon(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 30),
            ),
            onPressed: widget.loadingInterfaces
                ? null
                : widget.onRefreshInterfaces,
            icon: const Icon(Icons.refresh_rounded, size: 15),
            label: Text(
              context.l10n.commonRefresh,
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ),
        const SizedBox(height: 8),
        for (int i = 0; i < widget.interfaces.length; i += 1) ...<Widget>[
          if (i > 0)
            Divider(
              height: 12,
              color: colorScheme.outlineVariant.withValues(alpha: 0.4),
            ),
          _buildCompactInterfaceRow(
            context,
            widget.interfaces[i],
            colorScheme,
            textTheme,
          ),
        ],
      ],
    );
  }

  /// 构建网卡速览面板内的单张网卡紧凑展示行
  Widget _buildCompactInterfaceRow(
    BuildContext context,
    LocalNetworkInterfaceInfo iface,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    final String? privatePrefix = _firstPrivateSubnetPrefix(iface);
    final String primaryAddress = iface.addresses.isNotEmpty
        ? iface.addresses.first.address
        : '-';
    final String currentSubnet =
        LanScannerService.extractIpv4SubnetPrefix(
          widget.selectedSubnetPrefix,
        ) ??
        '';
    final bool isCurrentSubnet =
        privatePrefix != null && privatePrefix == currentSubnet;

    return Row(
      children: <Widget>[
        Icon(
          _interfaceIcon(iface.type),
          size: 16,
          color: isCurrentSubnet
              ? AppTheme.statusOnline
              : colorScheme.primary,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                children: <Widget>[
                  Text(
                    iface.name,
                    style: textTheme.labelMedium?.copyWith(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      _interfaceTypeLabel(context, iface.type),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                  if (iface.isActiveDefault)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        context.l10n.toolsLanDefaultInterfaceBadge,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                iface.ipv4Gateway != null
                    ? '$primaryAddress · ${context.l10n.toolsLanGatewayLabel} ${iface.ipv4Gateway}'
                    : primaryAddress,
                style: textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                  fontSize: 11.5,
                  color: colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        if (privatePrefix != null && !isCurrentSubnet)
          TextButton(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 30),
            ),
            onPressed: widget.scanning
                ? null
                : () {
                    widget.onSelectSubnet(privatePrefix);
                    setState(() {
                      _selectedNode = null;
                    });
                  },
            child: Text(
              context.l10n.toolsLanUseSubnet,
              style: const TextStyle(fontSize: 11.5),
            ),
          ),
        _buildCompactIconButton(
          tooltip: context.l10n.commonCopy,
          icon: Icons.copy_rounded,
          iconSize: 15,
          buttonSize: 30,
          onPressed: () => widget.onCopyText(primaryAddress, primaryAddress),
        ),
      ],
    );
  }

  /// 构建上级网关或运营商 CGNAT 跃点详情内容
  Widget _buildUpstreamInspectorContent(
    BuildContext context,
    UpstreamGatewayHop hop,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    final String? subnetPrefix = LanScannerService.extractIpv4SubnetPrefix(
      hop.ip,
    );
    final String badgeText =
        '${hop.isCgnat ? context.l10n.toolsLanCgnatGatewayBadge : context.l10n.toolsLanUpstreamGatewayBadge}'
        ' · ${context.l10n.toolsLanHopNumber(hop.hop)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _buildInspectorHeader(
          context: context,
          icon: hop.isCgnat ? Icons.public_rounded : Icons.hub_rounded,
          title: hop.ip,
          badge: badgeText,
          badgeColor: hop.isCgnat ? colorScheme.onSurfaceVariant : null,
          trailingAction: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (!hop.isCgnat && subnetPrefix != null)
                FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    minimumSize: const Size(0, 30),
                  ),
                  onPressed: widget.scanning
                      ? null
                      : () {
                          widget.onSelectSubnet(subnetPrefix);
                          setState(() {
                            _selectedNode = null;
                          });
                        },
                  child: Text(
                    context.l10n.toolsLanUseSubnet,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              _buildCompactIconButton(
                tooltip: context.l10n.commonCopy,
                icon: Icons.copy_rounded,
                iconSize: 16,
                buttonSize: 30,
                onPressed: () => widget.onCopyText(hop.ip, hop.ip),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: <Widget>[
            if (subnetPrefix != null)
              Text(
                '$subnetPrefix.0/24',
                style: textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            if (hop.latencyMs != null)
              Text(
                '${hop.latencyMs} ms',
                style: textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w700,
                  color: _latencyColor(hop.latencyMs!, colorScheme),
                ),
              ),
            if (hop.hostname.isNotEmpty)
              Text(
                hop.hostname,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        if (hop.isCgnat) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            context.l10n.toolsLanCgnatNote,
            style: textTheme.bodySmall?.copyWith(
              fontSize: 12,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ] else if (hop.openPorts.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          _buildPortChips(context, hop.ip, hop.openPorts),
        ] else ...<Widget>[
          const SizedBox(height: 6),
          Text(
            context.l10n.toolsLanUpstreamNoOpenPorts,
            style: textTheme.bodySmall?.copyWith(
              fontSize: 12,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }

  /// 构建网段与网关根节点详情内容
  Widget _buildHubInspectorContent(
    BuildContext context,
    String normalizedSubnet,
    SubnetGatewayInfo gatewayInfo,
    LanHostProbeResult? gatewayHost,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    final bool hasGateway = gatewayInfo.gatewayIp != null;
    final String primaryTitle = hasGateway
        ? gatewayInfo.gatewayIp!
        : '$normalizedSubnet.0/24';
    final String badgeText = hasGateway
        ? (gatewayInfo.isSystemDetected
              ? context.l10n.toolsLanSystemGatewayBadge
              : context.l10n.toolsLanInferredGatewayBadge)
        : context.l10n.toolsLanSubnetHubLabel;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _buildInspectorHeader(
          context: context,
          icon: hasGateway ? Icons.router_rounded : Icons.lan_rounded,
          title: primaryTitle,
          badge: badgeText,
          trailingAction: hasGateway
              ? _buildCompactIconButton(
                  tooltip: context.l10n.commonCopy,
                  icon: Icons.copy_rounded,
                  iconSize: 16,
                  buttonSize: 30,
                  onPressed: () => widget.onCopyText(
                    gatewayInfo.gatewayIp!,
                    gatewayInfo.gatewayIp!,
                  ),
                )
              : null,
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: <Widget>[
            Text(
              '$normalizedSubnet.0/24',
              style: textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            if (gatewayHost != null)
              Text(
                '${gatewayHost.latencyMs} ms',
                style: textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                  color: _latencyColor(gatewayHost.latencyMs, colorScheme),
                  fontWeight: FontWeight.w700,
                ),
              ),
            if (gatewayHost != null && gatewayHost.hostname.isNotEmpty)
              Text(
                gatewayHost.hostname,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            if (gatewayInfo.dnsServers.isNotEmpty)
              Text(
                '${context.l10n.toolsLanDnsLabel}: ${gatewayInfo.dnsServers.join(', ')}',
                style: textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        if (gatewayHost != null && gatewayHost.openPorts.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          _buildPortChips(context, gatewayHost.ip, gatewayHost.openPorts),
        ] else if (hasGateway &&
            widget.hasScanned &&
            !widget.scanning) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            context.l10n.toolsLanNoOpenPortsHint,
            style: textTheme.bodySmall?.copyWith(
              fontSize: 12,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }

  /// 构建局域网活跃设备节点详情内容
  Widget _buildHostInspectorContent(
    BuildContext context,
    LanHostProbeResult host,
    String? gatewayIp,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    final LanDeviceRole role = LanScannerService.inferDeviceRole(
      host,
      gatewayIp: gatewayIp,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _buildInspectorHeader(
          context: context,
          icon: _roleIcon(role),
          title: host.ip,
          badge: _roleLabel(context, role),
          badgeColor: _roleAccentColor(role, colorScheme),
          trailingAction: _buildCompactIconButton(
            tooltip: context.l10n.commonCopy,
            icon: Icons.copy_rounded,
            iconSize: 16,
            buttonSize: 30,
            onPressed: () => widget.onCopyText(host.ip, host.ip),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: <Widget>[
            Text(
              '${host.latencyMs} ms',
              style: textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
                fontWeight: FontWeight.w700,
                color: _latencyColor(host.latencyMs, colorScheme),
              ),
            ),
            if (host.hostname.isNotEmpty)
              Text(
                host.hostname,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        _buildPortChips(context, host.ip, host.openPorts),
      ],
    );
  }

  /// 构建可交互的开放端口标签组（Web 端口直达工作台，其他端口复制 `IP:端口`）
  Widget _buildPortChips(BuildContext context, String ip, List<int> ports) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: ports.map((int port) {
        final bool isWebPort = widget.webHintPorts.contains(port);
        return ActionChip(
          visualDensity: const VisualDensity(horizontal: -3, vertical: -3),
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          avatar: Icon(
            isWebPort ? Icons.open_in_browser_rounded : Icons.lan_outlined,
            size: 14,
          ),
          label: Text(
            ':$port',
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
          onPressed: () {
            if (isWebPort) {
              widget.onOpenPortInWorkbench(ip, port);
            } else {
              widget.onCopyText('$ip:$port', '$ip:$port');
            }
          },
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final String normalizedSubnet =
        LanScannerService.extractIpv4SubnetPrefix(
          widget.selectedSubnetPrefix,
        ) ??
        '';
    final SubnetGatewayInfo gatewayInfo = normalizedSubnet.isNotEmpty
        ? LanScannerService.resolveSubnetGateway(
            subnetPrefix: normalizedSubnet,
            interfaces: widget.interfaces,
            discoveredHosts: widget.discoveredHosts,
          )
        : const SubnetGatewayInfo();
    final bool disableAnimations = MediaQuery.disableAnimationsOf(context);
    final Color cardBg = Theme.of(context).cardTheme.color ?? colorScheme.surface;

    return Column(
      children: <Widget>[
        _buildTopControlBar(context, normalizedSubnet),
        Expanded(
          child: widget.loadingInterfaces && widget.interfaces.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : widget.interfacesError.isNotEmpty && widget.interfaces.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      widget.interfacesError,
                      style: const TextStyle(color: AppTheme.statusError),
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    final Size viewportSize = Size(
                      constraints.maxWidth > 0 ? constraints.maxWidth : 360.0,
                      constraints.maxHeight > 0 ? constraints.maxHeight : 480.0,
                    );
                    final _TopologyLayout layout = _computeLayout(
                      viewportSize: viewportSize,
                      gatewayInfo: gatewayInfo,
                      normalizedSubnet: normalizedSubnet,
                    );
                    _latestViewportSize = viewportSize;
                    _latestLayout = layout;
                    _latestDisableAnimations = disableAnimations;
                    _ensureInitialFitted(viewportSize, layout);

                    return Stack(
                      children: <Widget>[
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _DotGridBackgroundPainter(
                              transformController: _transformController,
                              dotColor: colorScheme.outlineVariant.withValues(
                                alpha: 0.36,
                              ),
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: InteractiveViewer(
                            transformationController: _transformController,
                            constrained: false,
                            boundaryMargin: const EdgeInsets.all(
                              double.infinity,
                            ),
                            minScale: _minScale,
                            maxScale: _maxScale,
                            interactionEndFrictionCoefficient: 0.00001,
                            onInteractionStart: (_) {
                              _isInteracting = true;
                              _userHasInteracted = true;
                              _inertiaSettleTimer?.cancel();
                              _inertiaSettleTimer = null;
                              // 用户双指缩放或拖拽起手时立即停止自动镜头动画，防止手势与动画抢控制权
                              if (_cameraController.isAnimating) {
                                _cameraController.stop();
                              }
                            },
                            onInteractionEnd: (_) {
                              _isInteracting = false;
                              _scheduleReachableCheckAfterSettle();
                            },
                            child: GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onTap: () {
                                if (_selectedNode != null) {
                                  setState(() {
                                    _selectedNode = null;
                                  });
                                }
                              },
                              child: SizedBox(
                                width: layout.canvasSize.width,
                                height: layout.canvasSize.height,
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: <Widget>[
                                    Positioned.fill(
                                      child: AnimatedBuilder(
                                        animation: _pulseController,
                                        builder: (BuildContext _, Widget? _) {
                                          return CustomPaint(
                                            painter: _TopologyEdgesPainter(
                                              layout: layout,
                                              selectedNode: _selectedNode,
                                              primaryColor: colorScheme.primary,
                                              selfAccentColor:
                                                  AppTheme.statusOnline,
                                              mutedEdgeColor:
                                                  colorScheme.outlineVariant,
                                              surfaceColor: cardBg,
                                              scanning:
                                                  widget.scanning &&
                                                  !disableAnimations,
                                              pulseProgress:
                                                  _pulseController.value,
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    for (final UpstreamGatewayHop hop
                                        in layout.orderedUpstreams)
                                      if (layout.upstreamRects.containsKey(
                                        hop.ip,
                                      ))
                                        _buildUpstreamGatewayNode(
                                          context,
                                          hop,
                                          layout.upstreamRects[hop.ip]!,
                                        ),
                                    if (layout.hubRect != null)
                                      _buildSubnetHubNode(
                                        context,
                                        layout.hubRect!,
                                        normalizedSubnet,
                                        gatewayInfo,
                                        layout.gatewayHost,
                                      ),
                                    if (layout.selfRect != null)
                                      _buildSelfTerminalNode(
                                        context,
                                        layout,
                                        normalizedSubnet,
                                      ),
                                    for (final MapEntry<String, Rect> entry
                                        in layout.hostRects.entries)
                                      _buildDiscoveredHostNode(
                                        context,
                                        widget.discoveredHosts.firstWhere(
                                          (LanHostProbeResult item) =>
                                              item.ip == entry.key,
                                        ),
                                        entry.value,
                                        gatewayInfo.gatewayIp,
                                      ),
                                    if (layout.scanPromptRect != null)
                                      _buildScanPromptNode(
                                        context,
                                        layout.scanPromptRect!,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        ..._buildCanvasOverlayHud(
                          context,
                          viewportSize,
                          layout,
                          disableAnimations,
                        ),
                        _buildFloatingInspector(
                          context,
                          layout,
                          normalizedSubnet,
                          gatewayInfo,
                        ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }
}

/// 铺满视口并随画布平移缩放同步跟随的点阵网格背景绘制器
class _DotGridBackgroundPainter extends CustomPainter {
  /// 构造视口点阵网格绘制器
  _DotGridBackgroundPainter({
    required this.transformController,
    required this.dotColor,
  }) : super(repaint: transformController);

  /// 画布变换控制器（用于实时同步网格相位与间距）
  final TransformationController transformController;

  /// 点阵圆点颜色
  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Matrix4 matrix = transformController.value;
    final double scale = matrix.getMaxScaleOnAxis().clamp(0.45, 2.5);
    final double spacing = (22.0 * scale).clamp(12.0, 48.0);
    final double tx = matrix.storage[12];
    final double ty = matrix.storage[13];
    final double startX = ((tx % spacing) + spacing) % spacing;
    final double startY = ((ty % spacing) + spacing) % spacing;

    final Paint dotPaint = Paint()..color = dotColor;
    final double radius = (1.15 * math.sqrt(scale)).clamp(0.9, 1.8);
    for (double x = startX; x < size.width; x += spacing) {
      for (double y = startY; y < size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), radius, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotGridBackgroundPainter oldDelegate) {
    return oldDelegate.dotColor != dotColor ||
        oldDelegate.transformController != transformController;
  }
}

/// 以默认网关为根节点的平滑贝塞尔连线、中央总线、端环与扫描脉冲绘制器
class _TopologyEdgesPainter extends CustomPainter {
  /// 构造拓扑连线与脉冲绘制器
  const _TopologyEdgesPainter({
    required this.layout,
    required this.selectedNode,
    required this.primaryColor,
    required this.selfAccentColor,
    required this.mutedEdgeColor,
    required this.surfaceColor,
    required this.scanning,
    required this.pulseProgress,
  });

  /// 当前拓扑几何布局
  final _TopologyLayout layout;

  /// 当前选中的节点标识
  final _TopologyNodeSelection? selectedNode;

  /// 选中链路与脉冲主色
  final Color primaryColor;

  /// 本机在线链路强调色
  final Color selfAccentColor;

  /// 常规未选中连线颜色
  final Color mutedEdgeColor;

  /// 节点卡片底色（用于绘制空心端环内芯）
  final Color surfaceColor;

  /// 是否绘制扫描脉冲动效
  final bool scanning;

  /// 扫描脉冲当前进度（`0.0..1.0`）
  final double pulseProgress;

  /// 绘制垂直出射、曲线舒展的三次贝塞尔连线
  void _drawVerticalBezier(
    Canvas canvas,
    Offset start,
    Offset end,
    Paint paint,
  ) {
    final double dy = end.dy - start.dy;
    final double cp1Y = start.dy + dy * 0.54;
    final double cp2Y = end.dy - dy * 0.46;
    final Path path = Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(start.dx, cp1Y, end.dx, cp2Y, end.dx, end.dy);
    canvas.drawPath(path, paint);
  }

  /// 绘制指向未扫描引导槽位的虚线贝塞尔连线
  void _drawDashedBezier(
    Canvas canvas,
    Offset start,
    Offset end,
    Paint paint,
  ) {
    final double dy = end.dy - start.dy;
    final Path path = Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(
        start.dx,
        start.dy + dy * 0.54,
        end.dx,
        end.dy - dy * 0.46,
        end.dx,
        end.dy,
      );
    for (final PathMetric metric in path.computeMetrics()) {
      double distance = 4.0;
      while (distance < metric.length - 4.0) {
        final double next = math.min(distance + 5.0, metric.length - 4.0);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + 4.5;
      }
    }
  }

  /// 绘制带卡片底色内芯的端点圆环
  void _drawTerminalRing(Canvas canvas, Offset center, Color strokeColor) {
    final Paint fillPaint = Paint()..color = surfaceColor;
    final Paint ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = strokeColor;
    canvas.drawCircle(center, 3.6, fillPaint);
    canvas.drawCircle(center, 3.6, ringPaint);
  }

  /// 绘制从向下延伸的中央总线折向左右或底部终端节点的圆角分支线
  void _drawSpineBranch(
    Canvas canvas,
    double spineX,
    Rect targetRect,
    Paint paint,
  ) {
    final bool isCenteredTail = (targetRect.center.dx - spineX).abs() < 4.0;
    if (isCenteredTail) {
      canvas.drawLine(
        Offset(spineX, layout.spineBottomY - 14.0),
        targetRect.topCenter,
        paint,
      );
      return;
    }

    final bool isLeft = targetRect.center.dx < spineX;
    final Offset target = isLeft
        ? targetRect.centerRight
        : targetRect.centerLeft;
    final double elbowY = target.dy;
    const double radius = 14.0;
    final double curveStartY = math.max(layout.spineTopY, elbowY - radius);
    final double curveEndX = isLeft ? spineX - radius : spineX + radius;
    final Path path = Path()
      ..moveTo(spineX, curveStartY)
      ..quadraticBezierTo(spineX, elbowY, curveEndX, elbowY)
      ..lineTo(target.dx, target.dy);
    canvas.drawPath(path, paint);
  }

  /// 绘制从根节点出发到指定终端槽位的高亮链路与端环
  void _drawHighlightedTerminalPath(
    Canvas canvas,
    Rect hubRect,
    Rect targetRect,
    Color color,
  ) {
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = color;

    if (!layout.useSpineLayout) {
      _drawVerticalBezier(
        canvas,
        hubRect.bottomCenter,
        targetRect.topCenter,
        paint,
      );
      _drawTerminalRing(canvas, hubRect.bottomCenter, color);
      _drawTerminalRing(canvas, targetRect.topCenter, color);
      return;
    }

    final bool isCenteredTail =
        (targetRect.center.dx - layout.centerX).abs() < 4.0;
    final double segmentEndY = isCenteredTail
        ? targetRect.top
        : math.max(layout.spineTopY, targetRect.center.dy - 14.0);
    canvas.drawLine(
      Offset(layout.centerX, layout.spineTopY),
      Offset(layout.centerX, segmentEndY),
      paint,
    );
    _drawSpineBranch(canvas, layout.centerX, targetRect, paint);
    _drawTerminalRing(canvas, hubRect.bottomCenter, color);
    final Offset endCenter = isCenteredTail
        ? targetRect.topCenter
        : (targetRect.center.dx < layout.centerX
              ? targetRect.centerRight
              : targetRect.centerLeft);
    _drawTerminalRing(canvas, endCenter, color);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final Rect? hubRect = layout.hubRect;
    if (hubRect == null) {
      return;
    }

    // 扫描期间围绕顶层网关根节点绘制双波纹扩散脉冲
    if (scanning) {
      for (int wave = 0; wave < 2; wave += 1) {
        final double t = (pulseProgress + wave * 0.5) % 1.0;
        final double inflateX = t * 32.0;
        final double inflateY = t * 24.0;
        final double alpha = (1.0 - t) * 0.44;
        final RRect rrect = RRect.fromRectAndRadius(
          Rect.fromLTRB(
            hubRect.left - inflateX,
            hubRect.top - inflateY,
            hubRect.right + inflateX,
            hubRect.bottom + inflateY,
          ),
          Radius.circular(18.0 + t * 10.0),
        );
        final Paint pulsePaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..color = primaryColor.withValues(alpha: alpha);
        canvas.drawRRect(rrect, pulsePaint);
      }
    }

    final Paint basePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..color = mutedEdgeColor.withValues(alpha: 0.8);

    // 绘制默认网关上方的上级路由连线（由远及近串联，选中上级节点时高亮完整上行链路）
    final int selectedUpstreamIndex =
        selectedNode?.kind == _TopologyNodeKind.upstreamGateway
        ? layout.orderedUpstreams.indexWhere(
            (UpstreamGatewayHop item) => item.ip == selectedNode!.id,
          )
        : -1;
    if (layout.orderedUpstreams.isNotEmpty) {
      for (int i = 0; i < layout.orderedUpstreams.length; i += 1) {
        final UpstreamGatewayHop hop = layout.orderedUpstreams[i];
        final Rect? upperRect = layout.upstreamRects[hop.ip];
        final Rect? lowerRect = i < layout.orderedUpstreams.length - 1
            ? layout.upstreamRects[layout.orderedUpstreams[i + 1].ip]
            : hubRect;
        if (upperRect == null || lowerRect == null) {
          continue;
        }

        final bool highlighted =
            selectedUpstreamIndex >= 0 && i >= selectedUpstreamIndex;
        final Paint linkPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = highlighted ? 2.4 : (hop.isCgnat ? 1.4 : 1.8)
          ..strokeCap = StrokeCap.round
          ..color = highlighted
              ? primaryColor
              : hop.isCgnat
              ? mutedEdgeColor.withValues(alpha: 0.75)
              : primaryColor.withValues(alpha: 0.55);

        if (hop.isCgnat && !highlighted) {
          _drawDashedBezier(
            canvas,
            upperRect.bottomCenter,
            lowerRect.topCenter,
            linkPaint,
          );
        } else {
          canvas.drawLine(
            upperRect.bottomCenter,
            lowerRect.topCenter,
            linkPaint,
          );
          if (highlighted) {
            _drawTerminalRing(canvas, upperRect.bottomCenter, primaryColor);
            _drawTerminalRing(canvas, lowerRect.topCenter, primaryColor);
          }
        }
      }
    }

    // 绘制所有未高亮的下挂连线或中央垂直总线
    if (!layout.useSpineLayout) {
      for (final _TerminalSlot slot in layout.terminalSlots) {
        final Rect? rect = layout.slotRects[slot.key];
        if (rect == null) {
          continue;
        }

        if (slot.kind == _TerminalSlotKind.scanPrompt) {
          _drawDashedBezier(canvas, hubRect.bottomCenter, rect.topCenter, basePaint);
        } else if (slot.kind != _TerminalSlotKind.selfDevice) {
          _drawVerticalBezier(
            canvas,
            hubRect.bottomCenter,
            rect.topCenter,
            basePaint,
          );
        }
      }
    } else {
      canvas.drawLine(
        Offset(layout.centerX, layout.spineTopY),
        Offset(layout.centerX, layout.spineBottomY),
        basePaint,
      );
      for (final _TerminalSlot slot in layout.terminalSlots) {
        final Rect? rect = layout.slotRects[slot.key];
        if (rect != null && slot.kind != _TerminalSlotKind.selfDevice) {
          _drawSpineBranch(canvas, layout.centerX, rect, basePaint);
        }
      }
    }

    // 本机到网关的链路保持常亮强调，选中远端设备或上级网关时同步高亮完整通信路径
    final Rect? selfRect = layout.selfRect;
    if (selfRect != null) {
      final bool emphasizeAsRoute =
          selectedNode?.kind == _TopologyNodeKind.discoveredHost ||
          selectedNode?.kind == _TopologyNodeKind.upstreamGateway;
      _drawHighlightedTerminalPath(
        canvas,
        hubRect,
        selfRect,
        emphasizeAsRoute ? primaryColor : selfAccentColor,
      );
    }

    if (selectedNode?.kind == _TopologyNodeKind.discoveredHost) {
      final Rect? hostRect = layout.hostRects[selectedNode!.id];
      if (hostRect != null) {
        _drawHighlightedTerminalPath(canvas, hubRect, hostRect, primaryColor);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TopologyEdgesPainter oldDelegate) {
    return oldDelegate.layout != layout ||
        oldDelegate.selectedNode != selectedNode ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.selfAccentColor != selfAccentColor ||
        oldDelegate.mutedEdgeColor != mutedEdgeColor ||
        oldDelegate.surfaceColor != surfaceColor ||
        oldDelegate.scanning != scanning ||
        oldDelegate.pulseProgress != pulseProgress;
  }
}
