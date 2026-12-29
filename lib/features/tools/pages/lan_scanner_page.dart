import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/utils/diagnostic_error_formatter.dart';
import '../../../core/widgets/app_notice_banner.dart';
import '../services/lan_scanner_service.dart';
import '../widgets/lan_port_selector.dart';
import '../widgets/lan_topology_view.dart';
import '../widgets/tool_common_widgets.dart';

/// 局域网拓扑页面展示模式枚举
enum _LanPageViewMode {
  /// 分层交互式网络拓扑视图
  topology,

  /// 纵向卡片列表视图
  list,
}

/// 局域网扫描常用端口预设集合
const Set<int> _kHttpsHintPorts = <int>{443, 5001, 8006, 8443};

/// 局域网扫描常见 Web 管理端口集合（点击可直接跳转工作台打开）
const Set<int> _kWebHintPorts = <int>{
  80,
  443,
  3000,
  5000,
  5001,
  8000,
  8006,
  8080,
  8443,
  9000,
};

/// 本机网络接口与局域网设备快查页面
///
/// 展示当前设备的活跃网卡、系统默认网关、DNS 与 IPv4/IPv6 地址，支持对选定 `/24` 局域网网段进行
/// 常见运维端口快速并发探测，并在卡片列表视图与分层网络拓扑视图间实时切换。
class LanScannerPage extends ConsumerStatefulWidget {
  /// 构造本机网络与局域网设备快查页面
  const LanScannerPage({super.key});

  /// 推入本机网络与局域网设备快查页面
  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => const LanScannerPage(),
      ),
    );
  }

  @override
  ConsumerState<LanScannerPage> createState() => _LanScannerPageState();
}

/// 本机网络与局域网设备快查页面状态类
class _LanScannerPageState extends ConsumerState<LanScannerPage> {
  /// 网段前缀输入控制器（形如 `192.168.1`）
  final TextEditingController _subnetController = TextEditingController();

  /// 当前已启用的局域网探测端口列表（升序去重）
  List<int> _selectedPorts = List<int>.of(
    LanScannerService.defaultLanScanPorts,
  );

  /// 是否正在读取本机网络接口
  bool _loadingInterfaces = true;

  /// 本机网卡读取错误文案
  String _interfacesError = '';

  /// 是否显示 IPv6 链路本地地址（`fe80::`）
  bool _includeLinkLocal = false;

  /// 当前读取到的活跃网络接口列表
  List<LocalNetworkInterfaceInfo> _interfaces =
      const <LocalNetworkInterfaceInfo>[];

  /// 自动提取的可扫描私有 IPv4 `/24` 网段列表
  List<String> _detectedSubnets = const <String>[];

  /// 本机全部 IPv4 地址集合（用于标记扫描结果中的本机条目）
  Set<String> _localIpv4Set = const <String>{};

  /// 是否正在执行局域网扫描
  bool _scanning = false;

  /// 当前扫描取消令牌
  LanScanCancellationToken? _cancelToken;

  /// 当前已扫描主机计数（`0..254`）
  int _scannedHosts = 0;

  /// 扫描总主机数
  int _totalHosts = 254;

  /// 是否至少完成过一次扫描
  bool _hasScanned = false;

  /// 上次扫描是否被用户手动中止
  bool _scanCancelled = false;

  /// 局域网扫描错误信息
  String _scanError = '';

  /// 最近一次扫描中因疑似透明劫持而被自动过滤的端口列表
  List<int> _filteredHijackedPorts = const <int>[];

  /// 已发现的局域网活跃设备列表
  List<LanHostProbeResult> _discoveredHosts = <LanHostProbeResult>[];

  /// 当前网段探测到的上级网关与运营商 CGNAT 链路跃点列表（由近及远）
  List<UpstreamGatewayHop> _upstreamGateways = const <UpstreamGatewayHop>[];

  /// 异步上级网关探测代次计数（避免切换网段或重复刷新时旧结果覆盖新状态）
  int _upstreamProbeGeneration = 0;

  /// 当前激活的页面展示模式（默认展示分层拓扑，可随时切换卡片列表）
  _LanPageViewMode _viewMode = _LanPageViewMode.topology;

  @override
  void initState() {
    super.initState();
    _loadInterfaces();
  }

  @override
  void dispose() {
    _cancelToken?.cancel();
    _subnetController.dispose();
    super.dispose();
  }

  /// 读取当前设备的活跃网络接口，并自动填充首个私有 IPv4 `/24` 网段
  Future<void> _loadInterfaces() async {
    setState(() {
      _loadingInterfaces = true;
      _interfacesError = '';
    });

    try {
      final List<LocalNetworkInterfaceInfo> list =
          await LanScannerService.listLocalNetworkInterfaces(
            includeLinkLocal: _includeLinkLocal,
          );
      if (!mounted) {
        return;
      }

      final List<String> subnets = <String>[];
      final Set<String> subnetSet = <String>{};
      final Set<String> ipv4s = <String>{};

      for (final LocalNetworkInterfaceInfo iface in list) {
        for (final LocalNetworkAddressInfo addr in iface.addresses) {
          if (!addr.isIpv6) {
            ipv4s.add(addr.address);
          }

          final String? prefix = addr.ipv4SubnetPrefix;
          if (addr.isPrivateIpv4 && prefix != null && subnetSet.add(prefix)) {
            subnets.add(prefix);
          }
        }
      }

      setState(() {
        _interfaces = list;
        _detectedSubnets = subnets;
        _localIpv4Set = ipv4s;
        _loadingInterfaces = false;
        if (_subnetController.text.trim().isEmpty && subnets.isNotEmpty) {
          _subnetController.text = subnets.first;
        }
      });

      unawaited(_probeUpstreamGatewaysForCurrentSubnet());
    } catch (error) {
      if (mounted) {
        setState(() {
          _interfacesError = DiagnosticErrorFormatter.format(error);
          _loadingInterfaces = false;
        });
      }
    }
  }

  /// 异步探测当前目标 `/24` 网段对应的上级路由与 CGNAT 链路，不阻塞网卡列表与局域网扫描
  Future<void> _probeUpstreamGatewaysForCurrentSubnet() async {
    final int generation = ++_upstreamProbeGeneration;
    final String? subnetPrefix = LanScannerService.extractIpv4SubnetPrefix(
      _subnetController.text,
    );
    if (subnetPrefix == null) {
      if (mounted && _upstreamGateways.isNotEmpty) {
        setState(() {
          _upstreamGateways = const <UpstreamGatewayHop>[];
        });
      }
      return;
    }

    final SubnetGatewayInfo gatewayInfo =
        LanScannerService.resolveSubnetGateway(
          subnetPrefix: subnetPrefix,
          interfaces: _interfaces,
          discoveredHosts: _discoveredHosts,
        );
    final List<UpstreamGatewayHop> hops =
        await LanScannerService.discoverUpstreamGateways(
          localSubnetPrefix: subnetPrefix,
          localGatewayIp: gatewayInfo.gatewayIp,
        );
    if (!mounted || generation != _upstreamProbeGeneration) {
      return;
    }

    setState(() {
      _upstreamGateways = hops;
    });
  }

  /// 切换目标网段前缀并同步刷新对应的上级路由链路
  void _selectSubnetPrefix(String prefix) {
    setState(() {
      _subnetController.text = prefix;
      _scanError = '';
      _filteredHijackedPorts = const <int>[];
      _upstreamGateways = const <UpstreamGatewayHop>[];
    });
    unawaited(_probeUpstreamGatewaysForCurrentSubnet());
  }

  /// 启动或停止局域网 `/24` 并发扫描
  Future<void> _startScan() async {
    if (_scanning) {
      return;
    }

    final String? subnetPrefix = LanScannerService.extractIpv4SubnetPrefix(
      _subnetController.text,
    );
    if (subnetPrefix == null) {
      setState(() {
        _scanError = context.l10n.toolsLanInvalidSubnet;
      });
      return;
    }

    final List<int> ports = List<int>.of(_selectedPorts);
    if (ports.isEmpty) {
      setState(() {
        _scanError = context.l10n.toolsLanInvalidPorts;
      });
      return;
    }

    // 规范化输入框内容为 `a.b.c` 形式
    _subnetController.text = subnetPrefix;
    final LanScanCancellationToken token = LanScanCancellationToken();
    _cancelToken = token;

    setState(() {
      _scanning = true;
      _hasScanned = true;
      _scanCancelled = false;
      _scanError = '';
      _filteredHijackedPorts = const <int>[];
      _scannedHosts = 0;
      _totalHosts = 254;
      _discoveredHosts = <LanHostProbeResult>[];
    });

    try {
      await LanScannerService.scanLanSubnet(
        subnetPrefix: subnetPrefix,
        ports: ports,
        localIps: _localIpv4Set,
        cancellationToken: token,
        onProgress: (int scanned, int total) {
          if (!mounted || token.isCancelled) {
            return;
          }

          // 降低逐主机刷新频率，每 4 台或收尾时更新进度条以保持帧率平稳
          if (scanned == total || scanned % 4 == 0) {
            setState(() {
              _scannedHosts = scanned;
              _totalHosts = total;
            });
          }
        },
        onHostFound: (LanHostProbeResult host) {
          if (!mounted || token.isCancelled) {
            return;
          }

          setState(() {
            _discoveredHosts = <LanHostProbeResult>[..._discoveredHosts, host]
              ..sort((LanHostProbeResult a, LanHostProbeResult b) {
                final int aLast = int.tryParse(a.ip.split('.').last) ?? 0;
                final int bLast = int.tryParse(b.ip.split('.').last) ?? 0;
                return aLast.compareTo(bLast);
              });
          });

          // 异步反查主机名，不阻塞主扫描进度
          unawaited(_enrichHostname(host.ip, token));
        },
        onHijackedPortsFiltered: (List<int> hijackedPorts) {
          if (!mounted || token.isCancelled) {
            return;
          }

          setState(() {
            _filteredHijackedPorts = List<int>.unmodifiable(hijackedPorts);
          });
        },
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _scanError = DiagnosticErrorFormatter.format(error);
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _scanning = false;
          _scanCancelled = token.isCancelled;
          if (!token.isCancelled) {
            _scannedHosts = _totalHosts;
          }
        });
      }
    }
  }

  /// 尽力反查已发现设备的主机名并原地回填结果列表
  Future<void> _enrichHostname(
    String ip,
    LanScanCancellationToken token,
  ) async {
    final String hostname = await LanScannerService.resolveReverseHostname(
      ip,
    );
    if (!mounted || token.isCancelled || hostname.isEmpty) {
      return;
    }

    final int index = _discoveredHosts.indexWhere(
      (LanHostProbeResult item) => item.ip == ip,
    );
    if (index < 0) {
      return;
    }

    setState(() {
      final List<LanHostProbeResult> next = List<LanHostProbeResult>.of(
        _discoveredHosts,
      );
      next[index] = next[index].copyWith(hostname: hostname);
      _discoveredHosts = next;
    });
  }

  /// 中止当前正在进行的扫描任务
  void _stopScan() {
    _cancelToken?.cancel();
    if (mounted) {
      setState(() {
        _scanning = false;
        _scanCancelled = true;
      });
    }
  }

  /// 在内置工作台中打开局域网设备的指定 Web 端口
  void _openPortInWorkbench(String ip, int port) {
    final bool useHttps = _kHttpsHintPorts.contains(port);
    final String scheme = useHttps ? 'https' : 'http';
    final bool isDefaultPort =
        (useHttps && port == 443) || (!useHttps && port == 80);
    final String url = isDefaultPort ? '$scheme://$ip' : '$scheme://$ip:$port';

    ref
        .read(workbenchProvider.notifier)
        .openTab(title: '$ip:$port', url: url);
    Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
  }

  /// 在拓扑模式下弹出扫描参数与网卡显示配置底部抽屉
  Future<void> _openScanSettingsSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return StatefulBuilder(
          builder:
              (BuildContext innerContext, StateSetter setSheetState) {
                final ColorScheme colorScheme = Theme.of(
                  innerContext,
                ).colorScheme;
                final TextTheme textTheme = Theme.of(innerContext).textTheme;
                return SafeArea(
                  top: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      0,
                      16,
                      MediaQuery.viewInsetsOf(innerContext).bottom + 20,
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                innerContext.l10n.toolsLanScanConfigTitle,
                                style: textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            FilterChip(
                              label: Text(
                                innerContext.l10n.toolsLanShowLinkLocal,
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              selected: _includeLinkLocal,
                              visualDensity: const VisualDensity(
                                horizontal: -3,
                                vertical: -3,
                              ),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              onSelected: (bool value) {
                                setState(() {
                                  _includeLinkLocal = value;
                                });
                                setSheetState(() {});
                                _loadInterfaces();
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _subnetController,
                          enabled: !_scanning,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: innerContext.l10n.toolsLanSubnetLabel,
                            hintText: '192.168.1',
                            suffixText: '.0/24',
                            isDense: true,
                          ),
                          onChanged: (_) {
                            setState(() {
                              _scanError = '';
                            });
                          },
                        ),
                        const SizedBox(height: 12),
                        LanPortSelector(
                          selectedPorts: _selectedPorts,
                          enabled: !_scanning,
                          onChanged: (List<int> nextPorts) {
                            setState(() {
                              _selectedPorts = nextPorts;
                              _scanError = '';
                            });
                            setSheetState(() {});
                          },
                        ),
                        const SizedBox(height: 10),
                        Text(
                          innerContext.l10n.toolsLanTcpProbeNote,
                          style: textTheme.bodySmall?.copyWith(
                            fontSize: 11.5,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _scanning
                                ? null
                                : () {
                                    Navigator.of(innerContext).pop();
                                    _startScan();
                                  },
                            icon: const Icon(Icons.radar_rounded, size: 18),
                            label: Text(innerContext.l10n.toolsLanStartScan),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ),
                );
              },
        );
      },
    );
  }

  /// 构建顶栏「拓扑 / 列表」双态视图切换胶囊按钮
  Widget _buildViewModeToggle(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    /// 构建胶囊内单个视图模式图标按钮
    Widget buildButton({
      required _LanPageViewMode mode,
      required IconData icon,
      required String tooltip,
    }) {
      final bool selected = _viewMode == mode;
      return Tooltip(
        message: tooltip,
        child: Material(
          color: selected ? colorScheme.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              if (_viewMode != mode) {
                setState(() {
                  _viewMode = mode;
                });
              }
            },
            child: SizedBox(
              width: 34,
              height: 30,
              child: Icon(
                icon,
                size: 18,
                color: selected
                    ? colorScheme.onPrimaryContainer
                    : colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(right: 4),
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          buildButton(
            mode: _LanPageViewMode.topology,
            icon: Icons.account_tree_rounded,
            tooltip: context.l10n.toolsLanViewTopology,
          ),
          buildButton(
            mode: _LanPageViewMode.list,
            icon: Icons.view_agenda_outlined,
            tooltip: context.l10n.toolsLanViewList,
          ),
        ],
      ),
    );
  }

  /// 返回接口分类对应的展示图标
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

  /// 返回接口分类对应的本地化标签文本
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

  /// 构建单个本机网络接口卡片
  Widget _buildInterfaceCard(
    BuildContext context,
    LocalNetworkInterfaceInfo iface,
  ) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  _interfaceIcon(iface.type),
                  size: 18,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  iface.name,
                  style: textTheme.titleSmall?.copyWith(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    _interfaceTypeLabel(context, iface.type),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
                if (iface.isActiveDefault) ...<Widget>[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      context.l10n.toolsLanDefaultInterfaceBadge,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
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
                            ? colorScheme.tertiaryContainer.withValues(
                                alpha: 0.7,
                              )
                            : colorScheme.primaryContainer.withValues(
                                alpha: 0.7,
                              ),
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
                      child: SelectableText(
                        addr.address,
                        style: textTheme.bodySmall?.copyWith(
                          fontFamily: 'monospace',
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    if (addr.isPrivateIpv4 && addr.ipv4SubnetPrefix != null)
                      TextButton(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          minimumSize: const Size(0, 28),
                        ),
                        onPressed: _scanning
                            ? null
                            : () => _selectSubnetPrefix(addr.ipv4SubnetPrefix!),
                        child: Text(
                          context.l10n.toolsLanUseSubnet,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      ),
                    IconButton(
                      tooltip: context.l10n.commonCopy,
                      visualDensity: VisualDensity.compact,
                      style: IconButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        minimumSize: const Size(30, 30),
                        fixedSize: const Size(30, 30),
                        padding: EdgeInsets.zero,
                      ),
                      constraints: const BoxConstraints.tightFor(
                        width: 30,
                        height: 30,
                      ),
                      padding: EdgeInsets.zero,
                      iconSize: 16,
                      icon: const Icon(Icons.copy_rounded),
                      onPressed: () => copyToolText(context, addr.address, addr.address),
                    ),
                  ],
                ),
              ),
            if (iface.ipv4Gateway != null || iface.dnsServers.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Divider(
                height: 1,
                color: colorScheme.outlineVariant.withValues(alpha: 0.4),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: <Widget>[
                  if (iface.ipv4Gateway != null)
                    Text(
                      '${context.l10n.toolsLanGatewayLabel}: ${iface.ipv4Gateway}',
                      style: textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  if (iface.dnsServers.isNotEmpty)
                    Text(
                      '${context.l10n.toolsLanDnsLabel}: ${iface.dnsServers.take(2).join(', ')}',
                      style: textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
            ],
          ],
        ),
      ),
    );
  }

  /// 构建单个扫描命中的局域网设备卡片
  Widget _buildDiscoveredHostCard(
    BuildContext context,
    LanHostProbeResult host,
  ) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 4,
                    children: <Widget>[
                      Text(
                        host.ip,
                        style: textTheme.titleSmall?.copyWith(
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (host.isSelf)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.statusOnline.withValues(
                              alpha: 0.16,
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            context.l10n.toolsLanSelfBadge,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.statusOnline,
                            ),
                          ),
                        ),
                      Text(
                        '${host.latencyMs} ms',
                        style: textTheme.bodySmall?.copyWith(
                          fontFamily: 'monospace',
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.commonCopy,
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 30,
                    height: 30,
                  ),
                  padding: EdgeInsets.zero,
                  iconSize: 16,
                  icon: const Icon(Icons.copy_rounded),
                  onPressed: () => copyToolText(context, host.ip, host.ip),
                ),
              ],
            ),
            if (host.hostname.isNotEmpty) ...<Widget>[
              const SizedBox(height: 2),
              Text(
                host.hostname,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: host.openPorts.map((int port) {
                final bool isWebPort = _kWebHintPorts.contains(port);
                return ActionChip(
                  visualDensity: const VisualDensity(
                    horizontal: -3,
                    vertical: -3,
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  avatar: Icon(
                    isWebPort
                        ? Icons.open_in_browser_rounded
                        : Icons.lan_outlined,
                    size: 14,
                  ),
                  label: Text(
                    ':$port',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                    ),
                  ),
                  onPressed: () {
                    if (isWebPort) {
                      _openPortInWorkbench(host.ip, port);
                    } else {
                      copyToolText(context, '${host.ip}:$port', '${host.ip}:$port');
                    }
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final double progress = _totalHosts > 0
        ? (_scannedHosts / _totalHosts).clamp(0.0, 1.0)
        : 0.0;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.toolsTabLan),
        actions: <Widget>[
          _buildViewModeToggle(context),
          IconButton(
            tooltip: context.l10n.commonRefresh,
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadingInterfaces ? null : _loadInterfaces,
          ),
        ],
      ),
      body: _viewMode == _LanPageViewMode.topology
          ? LanTopologyView(
              interfaces: _interfaces,
              detectedSubnets: _detectedSubnets,
              selectedSubnetPrefix: _subnetController.text,
              discoveredHosts: _discoveredHosts,
              upstreamGateways: _upstreamGateways,
              loadingInterfaces: _loadingInterfaces,
              interfacesError: _interfacesError,
              scanning: _scanning,
              hasScanned: _hasScanned,
              scanCancelled: _scanCancelled,
              scannedHosts: _scannedHosts,
              totalHosts: _totalHosts,
              scanError: _scanError,
              filteredHijackedPorts: _filteredHijackedPorts,
              onDismissHijackNotice: () {
                setState(() {
                  _filteredHijackedPorts = const <int>[];
                });
              },
              webHintPorts: _kWebHintPorts,
              onSelectSubnet: _selectSubnetPrefix,
              onStartScan: _startScan,
              onStopScan: _stopScan,
              onOpenScanSettings: () => _openScanSettingsSheet(context),
              onRefreshInterfaces: _loadInterfaces,
              onOpenPortInWorkbench: _openPortInWorkbench,
              onCopyText: (String text, String label) =>
                  copyToolText(context, text, label),
            )
          : RefreshIndicator(
        onRefresh: _loadInterfaces,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
          children: <Widget>[
            // 本机活跃网卡分区
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    context.l10n.toolsLanInterfacesSection(_interfaces.length),
                    style: textTheme.labelLarge?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                FilterChip(
                  label: Text(
                    context.l10n.toolsLanShowLinkLocal,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  selected: _includeLinkLocal,
                  visualDensity: const VisualDensity(
                    horizontal: -3,
                    vertical: -3,
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onSelected: (bool value) {
                    setState(() {
                      _includeLinkLocal = value;
                    });
                    _loadInterfaces();
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_loadingInterfaces)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator()),
                ),
              )
            else if (_interfacesError.isNotEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    _interfacesError,
                    style: const TextStyle(color: AppTheme.statusError),
                  ),
                ),
              )
            else if (_interfaces.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(context.l10n.toolsLanNoInterfaces),
                ),
              )
            else
              for (final LocalNetworkInterfaceInfo iface in _interfaces)
                _buildInterfaceCard(context, iface),

            const SizedBox(height: 12),

            // 局域网 /24 设备快查分区
            Text(
              context.l10n.toolsLanScanSection,
              style: textTheme.labelLarge?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (_detectedSubnets.isNotEmpty) ...<Widget>[
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _detectedSubnets.map((String prefix) {
                          return ChoiceChip(
                            label: Text(
                              '$prefix.0/24',
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12,
                              ),
                            ),
                            selected: _subnetController.text.trim() == prefix,
                            visualDensity: const VisualDensity(
                              horizontal: -2,
                              vertical: -3,
                            ),
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            onSelected: _scanning
                                ? null
                                : (_) => _selectSubnetPrefix(prefix),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 10),
                    ],
                    TextField(
                      controller: _subnetController,
                      enabled: !_scanning,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: context.l10n.toolsLanSubnetLabel,
                        hintText: '192.168.1',
                        suffixText: '.0/24',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    LanPortSelector(
                      selectedPorts: _selectedPorts,
                      enabled: !_scanning,
                      onChanged: (List<int> nextPorts) {
                        setState(() {
                          _selectedPorts = nextPorts;
                          _scanError = '';
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            context.l10n.toolsLanTcpProbeNote,
                            style: textTheme.bodySmall?.copyWith(
                              fontSize: 11.5,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        if (_scanning)
                          FilledButton.tonalIcon(
                            onPressed: _stopScan,
                            icon: const Icon(Icons.stop_rounded, size: 18),
                            label: Text(context.l10n.commonStop),
                          )
                        else
                          FilledButton.icon(
                            onPressed: _startScan,
                            icon: const Icon(Icons.radar_rounded, size: 18),
                            label: Text(context.l10n.toolsLanStartScan),
                          ),
                      ],
                    ),
                    if (_scanning || _hasScanned) ...<Widget>[
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              _scanning
                                  ? context.l10n.toolsLanScanProgress(
                                      _scannedHosts,
                                      _totalHosts,
                                      _discoveredHosts.length,
                                    )
                                  : _scanCancelled
                                  ? context.l10n.toolsLanScanStopped(
                                      _scannedHosts,
                                      _totalHosts,
                                      _discoveredHosts.length,
                                    )
                                  : context.l10n.toolsLanScanFinished(
                                      _discoveredHosts.length,
                                    ),
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (_scanError.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        _scanError,
                        style: const TextStyle(color: AppTheme.statusError),
                      ),
                    ],
                    if (_filteredHijackedPorts.isNotEmpty)
                      AppNoticeBanner(
                        margin: const EdgeInsets.only(top: 8),
                        tone: AppNoticeTone.warning,
                        icon: Icons.shield_outlined,
                        message: context.l10n.toolsLanHijackedPortsNotice(
                          _filteredHijackedPorts.join(', '),
                        ),
                        dismissTooltip: MaterialLocalizations.of(
                          context,
                        ).closeButtonTooltip,
                        onDismiss: () {
                          setState(() {
                            _filteredHijackedPorts = const <int>[];
                          });
                        },
                      ),
                  ],
                ),
              ),
            ),

            if (_hasScanned && !_scanning && _discoveredHosts.isEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    context.l10n.toolsLanNoDevicesFound,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ],

            if (_discoveredHosts.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              for (final LanHostProbeResult host in _discoveredHosts)
                _buildDiscoveredHostCard(context, host),
            ],
          ],
        ),
      ),
    );
  }
}
