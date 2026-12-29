import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/utils/diagnostic_error_formatter.dart';
import '../../core/widgets/reorderable_helpers.dart';
import '../../data/models/network_target_filter.dart';
import '../../data/models/tools_config.dart';
import '../../data/network/online_tool_urls.dart';
import '../../data/presets/default_catalog.dart';
import 'built_in_tools_registry.dart';
import 'pages/dns_tool_page.dart';
import 'pages/lan_scanner_page.dart';
import 'pages/rdap_lookup_page.dart';
import 'pages/tcping_tool_page.dart';
import 'pages/tls_tool_page.dart';
import 'pages/wol_tool_page.dart';
import 'services/public_ip_service.dart';
import 'widgets/public_ip_overview_card.dart';
import 'widgets/tool_common_widgets.dart';
import 'widgets/tools_manage_sheet.dart';

/// 内置网络诊断工具箱标签视图
///
/// 挂接在首页顶部「工具」标签下，展示当前本机出口 IP 摘要及「本地诊断」「在线检测」两列紧凑卡片：
/// 本地诊断推入独立子页，在线检测在内置多标签工作台中保活打开，并在标签切换期间避免重复拉取出口 IP；
/// 支持按顶栏搜索词实时过滤已启用的本地与在线工具卡片，过滤态自动收起出口 IP 卡片、空分组并禁用拖拽排序。
class NetworkToolsTabView extends ConsumerStatefulWidget {
  /// 构造网络诊断工具箱标签视图
  const NetworkToolsTabView({super.key, this.searchQuery = ''});

  /// 当前顶栏搜索词（已转为小写，空串表示未处于搜索过滤态）
  final String searchQuery;

  @override
  ConsumerState<NetworkToolsTabView> createState() =>
      _NetworkToolsTabViewState();
}

/// 网络诊断工具箱标签视图状态类
class _NetworkToolsTabViewState extends ConsumerState<NetworkToolsTabView>
    with AutomaticKeepAliveClientMixin<NetworkToolsTabView> {
  /// 是否正在查询公网出口 IP
  bool _loadingIp = false;

  /// 顶部出口 IP 卡片是否已手动展开
  bool _ipCardExpanded = false;

  /// 最近一次公网 IP 结果
  PublicIpInfo? _ipInfo;

  /// 公网 IP 查询错误信息
  String _ipError = '';

  /// 工具列表滚动控制器（用于跨屏拖拽时的上下边缘自动滚动）
  final ScrollController _scrollController = ScrollController();

  /// 工具列表视口定位键
  final GlobalKey _listKey = GlobalKey();

  /// 拖拽边缘自动滚动控制器
  late final ReorderEdgeAutoScroller _edgeAutoScroller;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _edgeAutoScroller = ReorderEdgeAutoScroller(
      scrollController: _scrollController,
      viewportKey: _listKey,
      edgeThreshold: 76,
    );
    _fetchPublicIp();
  }

  @override
  void dispose() {
    _edgeAutoScroller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// 拉取当前本机出口 IP 信息
  Future<void> _fetchPublicIp() async {
    if (_loadingIp) {
      return;
    }

    setState(() {
      _loadingIp = true;
      _ipError = '';
    });

    try {
      final PublicIpInfo info = await PublicIpService.fetchPublicIpInfo();
      if (mounted) {
        setState(() {
          _ipInfo = info;
          _loadingIp = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _ipError = DiagnosticErrorFormatter.format(error);
          _loadingIp = false;
        });
      }
    }
  }

  /// 构建分组标题行（[compactTop] 为真时缩减顶部留白以紧贴搜索栏）
  Widget _buildSectionHeader(
    BuildContext context,
    String title, {
    bool compactTop = false,
  }) {
    return Padding(
      padding: EdgeInsets.fromLTRB(4, compactTop ? 4 : 14, 4, 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  /// 构建分组全禁用时的引导卡片
  Widget _buildEmptySectionCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                context.l10n.toolsSectionAllDisabled,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            TextButton(
              onPressed: () => ToolsManageSheet.show(context),
              child: Text(context.l10n.toolsManageSheetTitle),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建两列自适应卡片网格（[allowReordering] 为真时启用 2D 长按拖拽排序）
  Widget _buildTwoColumnGrid({
    required BuildContext context,
    required String group,
    required List<_ToolEntrySpec> entries,
    required bool allowReordering,
    required void Function(String draggedId, String targetId) onReorder,
  }) {
    if (entries.isEmpty) {
      return _buildEmptySectionCard(context);
    }

    final List<Widget> rows = <Widget>[];
    for (int i = 0; i < entries.length; i += 2) {
      final _ToolEntrySpec left = entries[i];
      final _ToolEntrySpec? right = i + 1 < entries.length
          ? entries[i + 1]
          : null;
      if (i > 0) {
        rows.add(const SizedBox(height: 8));
      }

      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: allowReordering
                    ? _DraggableToolCard(
                        key: ValueKey<String>('tool_${group}_${left.id}'),
                        group: group,
                        spec: left,
                        onAcceptDrop: (String draggedId) =>
                            onReorder(draggedId, left.id),
                        onDragUpdate: _edgeAutoScroller.handleGlobalPosition,
                        onDragEnd: _edgeAutoScroller.stop,
                      )
                    : _ToolEntryCard(
                        key: ValueKey<String>('tool_${group}_${left.id}'),
                        spec: left,
                      ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: right != null
                    ? (allowReordering
                          ? _DraggableToolCard(
                              key: ValueKey<String>(
                                'tool_${group}_${right.id}',
                              ),
                              group: group,
                              spec: right,
                              onAcceptDrop: (String draggedId) =>
                                  onReorder(draggedId, right.id),
                              onDragUpdate:
                                  _edgeAutoScroller.handleGlobalPosition,
                              onDragEnd: _edgeAutoScroller.stop,
                            )
                          : _ToolEntryCard(
                              key: ValueKey<String>(
                                'tool_${group}_${right.id}',
                              ),
                              spec: right,
                            ))
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    }

    return Column(children: rows);
  }

  /// 根据内置本地工具 ID 打开对应原生诊断页面
  void _openBuiltInLocalTool(BuildContext context, String toolId) {
    if (toolId == BuiltInToolIds.localTcping) {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (BuildContext _) => const TcpingToolPage(),
        ),
      );
    } else if (toolId == BuiltInToolIds.localDns) {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (BuildContext _) => const DnsToolPage(),
        ),
      );
    } else if (toolId == BuiltInToolIds.localTls) {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (BuildContext _) => const TlsToolPage(),
        ),
      );
    } else if (toolId == BuiltInToolIds.localLan) {
      LanScannerPage.open(context);
    } else if (toolId == BuiltInToolIds.localRdap) {
      RdapLookupPage.open(context);
    } else if (toolId == BuiltInToolIds.localWol) {
      WolToolPage.open(context);
    }
  }

  /// 根据内置在线工具 ID 在内置工作台打开对应站点
  void _openBuiltInOnlineTool(BuildContext context, String toolId) {
    if (toolId == BuiltInToolIds.onlineIpCoffee) {
      openOnlineToolInWorkbench(
        context,
        ref,
        title: context.l10n.toolsTabIpCoffee,
        homeUrl: OnlineToolUrls.ipNetCoffeeUrl,
        initialUrl: OnlineToolUrls.ipNetCoffeeUrl,
      );
    } else if (toolId == BuiltInToolIds.onlineTcpPingPe) {
      openOnlineToolInWorkbench(
        context,
        ref,
        title: context.l10n.toolsTabTcpPingPe,
        homeUrl: OnlineToolUrls.tcpPingPeHomeUrl,
        initialUrl: OnlineToolUrls.tcpPingPeHomeUrl,
        targetUrlBuilder: (String host, int port) =>
            OnlineToolUrls.buildTcpPingPeUrl(host: host, port: port),
      );
    } else if (toolId == BuiltInToolIds.onlinePingPe) {
      openOnlineToolInWorkbench(
        context,
        ref,
        title: context.l10n.toolsTabPingPe,
        homeUrl: OnlineToolUrls.pingPeHomeUrl,
        initialUrl: OnlineToolUrls.pingPeHomeUrl,
        targetUrlBuilder: (String host, int _) =>
            OnlineToolUrls.buildPingPeUrl(host: host),
        targetKinds: NetworkTargetFilterPresets.ipAndDomain,
      );
    } else if (toolId == BuiltInToolIds.onlineItDog) {
      openOnlineToolInWorkbench(
        context,
        ref,
        title: context.l10n.toolsTabItDog,
        homeUrl: OnlineToolUrls.itDogPingHomeUrl,
        initialUrl: OnlineToolUrls.itDogPingHomeUrl,
        targetUrlBuilder: (String host, int _) =>
            OnlineToolUrls.buildItDogPingUrl(host: host),
        targetKinds: NetworkTargetFilterPresets.ipAndDomain,
      );
    } else if (toolId == BuiltInToolIds.onlineDnsChecker) {
      openOnlineToolInWorkbench(
        context,
        ref,
        title: context.l10n.toolsTabDnsChecker,
        homeUrl: OnlineToolUrls.dnsCheckerHomeUrl,
        initialUrl: OnlineToolUrls.dnsCheckerHomeUrl,
        targetUrlBuilder: (String host, int _) =>
            OnlineToolUrls.buildDnsCheckerUrl(host: host),
        targetKinds: NetworkTargetFilterPresets.domainOnly,
      );
    } else if (toolId == BuiltInToolIds.onlineCloudflareSpeed) {
      openOnlineToolInWorkbench(
        context,
        ref,
        title: context.l10n.toolsTabCloudflareSpeed,
        homeUrl: OnlineToolUrls.cloudflareSpeedUrl,
        initialUrl: OnlineToolUrls.cloudflareSpeedUrl,
      );
    } else if (toolId == BuiltInToolIds.onlineBgpTools) {
      openOnlineToolInWorkbench(
        context,
        ref,
        title: context.l10n.toolsTabBgpTools,
        homeUrl: OnlineToolUrls.bgpToolsHomeUrl,
        initialUrl: OnlineToolUrls.bgpToolsHomeUrl,
        targetUrlBuilder: (String host, int _) =>
            OnlineToolUrls.buildBgpToolsUrl(host: host),
        targetKinds: NetworkTargetFilterPresets.ipOnly,
      );
    } else if (toolId == BuiltInToolIds.onlineCheckHost) {
      openOnlineToolInWorkbench(
        context,
        ref,
        title: context.l10n.toolsTabCheckHost,
        homeUrl: OnlineToolUrls.checkHostHomeUrl,
        initialUrl: OnlineToolUrls.checkHostHomeUrl,
        targetUrlBuilder: (String host, int port) =>
            OnlineToolUrls.buildCheckHostHttpUrl(host: host, port: port),
        targetKinds: NetworkTargetFilterPresets.urlOnly,
      );
    } else if (toolId == BuiltInToolIds.onlineHttp3Check) {
      openOnlineToolInWorkbench(
        context,
        ref,
        title: context.l10n.toolsTabHttp3Check,
        homeUrl: OnlineToolUrls.http3CheckHomeUrl,
        initialUrl: OnlineToolUrls.http3CheckHomeUrl,
        targetUrlBuilder: (String host, int port) =>
            OnlineToolUrls.buildHttp3CheckUrl(host: host, port: port),
        targetKinds: NetworkTargetFilterPresets.domainOnly,
      );
    } else if (toolId == BuiltInToolIds.onlineTestIpv6) {
      openOnlineToolInWorkbench(
        context,
        ref,
        title: context.l10n.toolsTabTestIpv6,
        homeUrl: OnlineToolUrls.testIpv6CnUrl,
        initialUrl: OnlineToolUrls.testIpv6CnUrl,
      );
    } else if (toolId == BuiltInToolIds.onlineIpLeak) {
      openOnlineToolInWorkbench(
        context,
        ref,
        title: context.l10n.toolsTabIpLeak,
        homeUrl: OnlineToolUrls.ipLeakNetUrl,
        initialUrl: OnlineToolUrls.ipLeakNetUrl,
      );
    }
  }

  /// 打开用户自定义在线检测工具
  void _openCustomOnlineTool(BuildContext context, CustomOnlineTool tool) {
    openOnlineToolInWorkbench(
      context,
      ref,
      title: tool.name,
      homeUrl: tool.url,
      initialUrl: tool.url,
      targetUrlBuilder: tool.hasTargetTemplate
          ? (String host, int port) =>
                tool.renderTargetUrl(host: host, port: port)
          : null,
      targetKinds: BuiltInToolsRegistry.resolveTargetKinds(
        tool.targetKindPreset,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final ToolsConfig config =
        ref.watch(toolsConfigProvider).value ?? const ToolsConfig();
    final Map<String, BuiltInToolMeta> localMetaMap =
        BuiltInToolsRegistry.buildLocalMetaMap(context.l10n);
    final Map<String, BuiltInToolMeta> onlineMetaMap =
        BuiltInToolsRegistry.buildOnlineMetaMap(context.l10n);
    final Map<String, CustomOnlineTool> customById = <String, CustomOnlineTool>{
      for (final CustomOnlineTool item in config.customOnlineTools)
        item.id: item,
    };

    // 按当前排序与启用状态构造本地诊断卡片清单
    final List<_ToolEntrySpec> localTools = <_ToolEntrySpec>[];
    for (final String id in config.resolveOrderedLocalIds()) {
      final BuiltInToolMeta? meta = localMetaMap[id];
      if (meta == null || !config.isLocalToolEnabled(id)) {
        continue;
      }

      localTools.add(
        _ToolEntrySpec(
          id: id,
          icon: meta.icon,
          title: meta.title,
          subtitle: meta.subtitle,
          searchKeywords: id,
          onTap: () => _openBuiltInLocalTool(context, id),
        ),
      );
    }

    // 按当前排序与启用状态构造在线检测卡片清单（内置与自定义混排）
    final List<_ToolEntrySpec> onlineTools = <_ToolEntrySpec>[];
    for (final String id in config.resolveOrderedOnlineIds()) {
      if (!config.isOnlineToolEnabled(id)) {
        continue;
      }

      final BuiltInToolMeta? meta = onlineMetaMap[id];
      if (meta != null) {
        onlineTools.add(
          _ToolEntrySpec(
            id: id,
            icon: meta.icon,
            title: meta.title,
            subtitle: meta.subtitle,
            badge: meta.badge,
            searchKeywords: id,
            onTap: () => _openBuiltInOnlineTool(context, id),
          ),
        );
        continue;
      }

      final CustomOnlineTool? custom = customById[id];
      if (custom != null) {
        onlineTools.add(
          _ToolEntrySpec(
            id: custom.id,
            icon: ServiceIconRegistry.resolveIcon(custom.iconKey),
            title: custom.name,
            subtitle: custom.subtitle.isNotEmpty
                ? custom.subtitle
                : custom.displayHost,
            badge: custom.displayHost,
            isCustom: true,
            searchKeywords: custom.url,
            onTap: () => _openCustomOnlineTool(context, custom),
          ),
        );
      }
    }

    // 按顶栏搜索词自规范化后过滤本地诊断与在线检测卡片
    final String query = widget.searchQuery.trim().toLowerCase();
    final bool isFiltering = query.isNotEmpty;
    final List<_ToolEntrySpec> visibleLocalTools = isFiltering
        ? localTools
              .where((_ToolEntrySpec item) => item.matchesQuery(query))
              .toList()
        : localTools;
    final List<_ToolEntrySpec> visibleOnlineTools = isFiltering
        ? onlineTools
              .where((_ToolEntrySpec item) => item.matchesQuery(query))
              .toList()
        : onlineTools;

    // 搜索过滤态下两个分组均无命中时展示居中空态提示
    if (isFiltering &&
        visibleLocalTools.isEmpty &&
        visibleOnlineTools.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.search_off_rounded,
                size: 48,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                context.l10n.toolsNoMatch,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
          ),
        ),
      );
    }

    // 组装正常总览或按需收起出口 IP 卡片与空分组的过滤结果列表
    final bool showLocalSection = !isFiltering || visibleLocalTools.isNotEmpty;
    final bool showOnlineSection =
        !isFiltering || visibleOnlineTools.isNotEmpty;
    return RefreshIndicator(
      key: _listKey,
      onRefresh: _fetchPublicIp,
      child: ListView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: <Widget>[
          if (!isFiltering)
            PublicIpOverviewCard(
              info: _ipInfo,
              loading: _loadingIp,
              expanded: _ipCardExpanded,
              errorText: _ipError,
              onToggleExpanded: () {
                setState(() {
                  _ipCardExpanded = !_ipCardExpanded;
                });
              },
              onRefresh: _fetchPublicIp,
              onOpenDeepCheck: () {
                openOnlineToolInWorkbench(
                  context,
                  ref,
                  title: context.l10n.toolsTabIpCoffee,
                  homeUrl: OnlineToolUrls.ipNetCoffeeUrl,
                  initialUrl: OnlineToolUrls.ipNetCoffeeUrl,
                );
              },
            ),
          if (showLocalSection) ...<Widget>[
            _buildSectionHeader(
              context,
              context.l10n.toolsSectionLocal,
              compactTop: isFiltering,
            ),
            _buildTwoColumnGrid(
              context: context,
              group: 'local',
              entries: visibleLocalTools,
              allowReordering: !isFiltering,
              onReorder: (String draggedId, String targetId) {
                ref
                    .read(toolsConfigProvider.notifier)
                    .reorderLocalTools(
                      draggedId: draggedId,
                      targetId: targetId,
                    );
              },
            ),
          ],
          if (showOnlineSection) ...<Widget>[
            _buildSectionHeader(
              context,
              context.l10n.toolsSectionOnline,
              compactTop: isFiltering && !showLocalSection,
            ),
            _buildTwoColumnGrid(
              context: context,
              group: 'online',
              entries: visibleOnlineTools,
              allowReordering: !isFiltering,
              onReorder: (String draggedId, String targetId) {
                ref
                    .read(toolsConfigProvider.notifier)
                    .reorderOnlineTools(
                      draggedId: draggedId,
                      targetId: targetId,
                    );
              },
            ),
          ],
        ],
      ),
    );
  }
}

/// 工具总览卡片数据定义
class _ToolEntrySpec {
  /// 构造工具卡片定义
  const _ToolEntrySpec({
    required this.id,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge,
    this.isCustom = false,
    this.searchKeywords = '',
  });

  /// 工具唯一标识（内置常量 ID 或自定义工具 ID）
  final String id;

  /// 图标
  final IconData icon;

  /// 工具名称
  final String title;

  /// 一句话说明
  final String subtitle;

  /// 可选站点标识（在线检测工具卡片底部展示）
  final String? badge;

  /// 是否为用户自定义在线工具
  final bool isCustom;

  /// 附加检索文本（内置工具标识或自定义工具完整 URL）
  final String searchKeywords;

  /// 点击打开回调
  final VoidCallback onTap;

  /// 判断当前工具卡片是否命中已转为小写的搜索词 [query]
  bool matchesQuery(String query) {
    // 空搜索词默认视为全部匹配
    if (query.isEmpty) {
      return true;
    }

    // 优先匹配卡片标题与功能说明
    if (title.toLowerCase().contains(query) ||
        subtitle.toLowerCase().contains(query)) {
      return true;
    }

    // 匹配在线工具底部站点域名徽章
    final String? currentBadge = badge;
    if (currentBadge != null && currentBadge.toLowerCase().contains(query)) {
      return true;
    }

    // 匹配内置标识或自定义工具完整 URL
    return searchKeywords.toLowerCase().contains(query);
  }
}

/// 支持 2D 长按拖拽重排的工具卡片包装器
class _DraggableToolCard extends StatefulWidget {
  /// 构造可拖拽工具卡片
  const _DraggableToolCard({
    super.key,
    required this.group,
    required this.spec,
    required this.onAcceptDrop,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  /// 所属分组标识（`local` 或 `online`，防止跨分组误放）
  final String group;

  /// 工具卡片描述
  final _ToolEntrySpec spec;

  /// 接收同组另一张工具卡片落入当前槽位的回调
  final void Function(String draggedId) onAcceptDrop;

  /// 拖拽位移全局坐标回调
  final void Function(Offset globalPosition) onDragUpdate;

  /// 拖拽结束回调
  final VoidCallback onDragEnd;

  @override
  State<_DraggableToolCard> createState() => _DraggableToolCardState();
}

/// 可拖拽工具卡片状态类
class _DraggableToolCardState extends State<_DraggableToolCard> {
  /// 当前是否有同组另一张工具卡片悬停在本槽位上
  bool _isDropHovering = false;

  /// 更新落点边框高亮态
  void _setDropHovering(bool hovering) {
    if (_isDropHovering != hovering) {
      setState(() {
        _isDropHovering = hovering;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Widget card = _ToolEntryCard(
      spec: widget.spec,
      highlighted: _isDropHovering,
    );

    return DragTarget<({String group, String id})>(
      onWillAcceptWithDetails:
          (DragTargetDetails<({String group, String id})> details) {
            final bool accept =
                details.data.group == widget.group &&
                details.data.id != widget.spec.id;
            if (accept) {
              _setDropHovering(true);
            }
            return accept;
          },
      onLeave: (_) => _setDropHovering(false),
      onAcceptWithDetails:
          (DragTargetDetails<({String group, String id})> details) {
            _setDropHovering(false);
            widget.onAcceptDrop(details.data.id);
          },
      builder:
          (
            BuildContext _,
            List<({String group, String id})?> candidateData,
            List<dynamic> rejectedData,
          ) {
            return LongPressDraggable<({String group, String id})>(
              data: (group: widget.group, id: widget.spec.id),
              onDragStarted: triggerReorderHaptic,
              onDragUpdate: (DragUpdateDetails details) {
                widget.onDragUpdate(details.globalPosition);
              },
              onDragEnd: (_) => widget.onDragEnd(),
              onDraggableCanceled: (_, _) => widget.onDragEnd(),
              feedback: Builder(
                builder: (BuildContext _) {
                  // 在起拖瞬间读取已布局卡片的精确宽高，兼容外层 IntrinsicHeight
                  final RenderObject? renderObject = context.findRenderObject();
                  final Size size =
                      renderObject is RenderBox && renderObject.hasSize
                      ? renderObject.size
                      : const Size(168, 112);
                  return SizedBox(
                    width: size.width,
                    height: size.height,
                    child: Material(
                      type: MaterialType.transparency,
                      elevation: 0,
                      child: Theme(
                        data: Theme.of(context).copyWith(
                          cardTheme: Theme.of(context).cardTheme.copyWith(
                            elevation: 8,
                            shadowColor: colorScheme.shadow.withValues(
                              alpha: 0.34,
                            ),
                          ),
                        ),
                        child: IgnorePointer(
                          child: _ToolEntryCard(
                            spec: widget.spec,
                            highlighted: true,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              childWhenDragging: Opacity(opacity: 0.25, child: card),
              child: card,
            );
          },
    );
  }
}

/// 总览页内的紧凑工具入口卡片
///
/// 顶行并排展示图标、最多两行省略的标题与右箭头，下方展示功能说明、在线站点标识及自定义徽章。
class _ToolEntryCard extends StatelessWidget {
  /// 构造紧凑工具入口卡片
  const _ToolEntryCard({super.key, required this.spec, this.highlighted = false});

  /// 工具卡片描述
  final _ToolEntrySpec spec;

  /// 是否处于拖拽悬停或浮起高亮态
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ShapeBorder? highlightShape = highlighted
        ? RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: colorScheme.primary, width: 1.8),
          )
        : null;

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: highlightShape,
      child: InkWell(
        onTap: spec.onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer.withValues(
                        alpha: 0.7,
                      ),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      spec.icon,
                      size: 18,
                      color: colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      spec.title,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                spec.subtitle,
                style: textTheme.bodySmall?.copyWith(
                  fontSize: 11.5,
                  color: colorScheme.onSurfaceVariant,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if ((spec.badge != null && spec.badge!.isNotEmpty) ||
                  spec.isCustom) ...<Widget>[
                const Spacer(),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: spec.badge != null && spec.badge!.isNotEmpty
                          ? Text(
                              spec.badge!,
                              style: textTheme.labelSmall?.copyWith(
                                fontFamily: 'monospace',
                                fontSize: 10.5,
                                color: colorScheme.primary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            )
                          : const SizedBox.shrink(),
                    ),
                    if (spec.isCustom) ...<Widget>[
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer.withValues(
                            alpha: 0.75,
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          context.l10n.toolsBadgeCustom,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
