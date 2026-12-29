import '../../core/utils/id_generator.dart';
import '../../core/utils/url_utils.dart';

/// 内置网络诊断工具固定标识常量表
final class BuiltInToolIds {
  /// 禁止实例化
  BuiltInToolIds._();

  /// 本地 TCPing 延迟探测工具标识
  static const String localTcping = 'tcping';

  /// 本地 DNS 记录查询工具标识
  static const String localDns = 'dns';

  /// 本地 TLS 证书检查工具标识
  static const String localTls = 'tls';

  /// 本地局域网设备扫描工具标识
  static const String localLan = 'lan';

  /// 本地 RDAP / WHOIS 查询工具标识
  static const String localRdap = 'rdap';

  /// 本地局域网唤醒（Wake-on-LAN）工具标识
  static const String localWol = 'wol';

  /// 默认本地诊断工具顺序
  static const List<String> defaultLocalOrder = <String>[
    localTcping,
    localDns,
    localTls,
    localLan,
    localRdap,
    localWol,
  ];

  /// 内置本地诊断工具合法标识集合
  static const Set<String> localIdSet = <String>{
    localTcping,
    localDns,
    localTls,
    localLan,
    localRdap,
    localWol,
  };

  /// 在线工具：ip.net.coffee 综合检测
  static const String onlineIpCoffee = 'ip_coffee';

  /// 在线工具：tcp.ping.pe 全球 TCP 探测
  static const String onlineTcpPingPe = 'tcp_ping_pe';

  /// 在线工具：ping.pe 全球 ICMP/MTR 探测
  static const String onlinePingPe = 'ping_pe';

  /// 在线工具：ITDog 国内多线 Ping
  static const String onlineItDog = 'itdog';

  /// 在线工具：DNSChecker 全球传播查询
  static const String onlineDnsChecker = 'dnschecker';

  /// 在线工具：Cloudflare 网络测速
  static const String onlineCloudflareSpeed = 'cloudflare_speed';

  /// 在线工具：BGP.tools 路由与 ASN 查询
  static const String onlineBgpTools = 'bgp_tools';

  /// 在线工具：Check-Host 全球多节点检测
  static const String onlineCheckHost = 'check_host';

  /// 在线工具：HTTP3Check HTTP/3 与 QUIC 检测
  static const String onlineHttp3Check = 'http3_check';

  /// 在线工具：TestIPv6.cn IPv6 连通性检测
  static const String onlineTestIpv6 = 'test_ipv6';

  /// 在线工具：IPLeak.net DNS 与 WebRTC 泄露检测
  static const String onlineIpLeak = 'ip_leak';

  /// 默认在线检测工具顺序
  static const List<String> defaultOnlineOrder = <String>[
    onlineIpCoffee,
    onlineTcpPingPe,
    onlinePingPe,
    onlineItDog,
    onlineDnsChecker,
    onlineCloudflareSpeed,
    onlineBgpTools,
    onlineCheckHost,
    onlineHttp3Check,
    onlineTestIpv6,
    onlineIpLeak,
  ];

  /// 内置在线检测工具合法标识集合
  static const Set<String> onlineIdSet = <String>{
    onlineIpCoffee,
    onlineTcpPingPe,
    onlinePingPe,
    onlineItDog,
    onlineDnsChecker,
    onlineCloudflareSpeed,
    onlineBgpTools,
    onlineCheckHost,
    onlineHttp3Check,
    onlineTestIpv6,
    onlineIpLeak,
  };
}

/// 自定义在线工具支持的目标类型预设常量
final class CustomToolTargetPreset {
  /// 禁止实例化
  CustomToolTargetPreset._();

  /// 全部目标类型（IP、域名、网址）
  static const String all = 'all';

  /// 仅 IP 与域名
  static const String ipAndDomain = 'ipAndDomain';

  /// 仅域名
  static const String domainOnly = 'domainOnly';

  /// 仅 IP 地址
  static const String ipOnly = 'ipOnly';

  /// 仅服务网址
  static const String urlOnly = 'urlOnly';

  /// 受支持的全部预设标识集合
  static const Set<String> supported = <String>{
    all,
    ipAndDomain,
    domainOnly,
    ipOnly,
    urlOnly,
  };

  /// 规范化目标类型预设值，未知取值安全回退至 [all]
  static String normalize(String? raw) {
    final String trimmed = (raw ?? '').trim();
    if (supported.contains(trimmed)) {
      return trimmed;
    }

    return all;
  }
}

/// 用户自定义的在线网络工具条目模型
///
/// 持久化至本地工具配置并参与统一配置包备份，仅允许合法的 `http`/`https` 首页地址；
/// 可选配置含 `{{host}}` / `{{port}}` 占位符的目标直达模板以启用内置工作台「选择目标」按钮。
class CustomOnlineTool {
  /// 构造自定义在线工具条目
  const CustomOnlineTool({
    required this.id,
    required this.name,
    required this.url,
    this.subtitle = '',
    this.iconKey = 'public',
    this.targetUrlTemplate = '',
    this.targetKindPreset = CustomToolTargetPreset.all,
  });

  /// 从 JSON 映射表反序列化自定义在线工具
  factory CustomOnlineTool.fromJson(Map<String, dynamic> json) {
    final String rawTemplate = ((json['targetUrlTemplate'] as String?) ?? '')
        .trim();
    return CustomOnlineTool(
      id: ((json['id'] as String?) ?? '').trim(),
      name: ((json['name'] as String?) ?? '').trim(),
      url: ((json['url'] as String?) ?? '').trim(),
      subtitle: ((json['subtitle'] as String?) ?? '').trim(),
      iconKey: ((json['iconKey'] as String?) ?? 'public').trim(),
      targetUrlTemplate: rawTemplate,
      targetKindPreset: CustomToolTargetPreset.normalize(
        json['targetKindPreset'] as String?,
      ),
    );
  }

  /// 工具唯一标识（非内置 ID）
  final String id;

  /// 工具展示名称
  final String name;

  /// 工具首页完整 URL（仅允许 `http` / `https`）
  final String url;

  /// 可选简短说明（卡片副标题展示）
  final String subtitle;

  /// 预设图标键名（复用服务图标注册表）
  final String iconKey;

  /// 可选带目标参数的跳转模板（如 `https://example.com/?host={{host}}&port={{port}}`）
  final String targetUrlTemplate;

  /// 启用目标直达模板时对应的目标类型过滤预设（见 [CustomToolTargetPreset]）
  final String targetKindPreset;

  /// 校验 [rawUrl] 是否为合法的 `http` 或 `https` 地址
  static bool isValidHttpUrl(String rawUrl) {
    return UrlUtils.isValidHttpUrl(rawUrl);
  }

  /// 校验目标跳转模板是否有效（允许留空；非空时替换占位符后须为合法 `http`/`https` URL）
  static bool isValidTargetTemplate(String rawTemplate) {
    final String trimmed = rawTemplate.trim();
    if (trimmed.isEmpty) {
      return true;
    }

    final String sample = trimmed
        .replaceAll('{{host}}', 'example.com')
        .replaceAll('{{port}}', '443');
    return isValidHttpUrl(sample);
  }

  /// 是否配置了可用的目标直达模板
  bool get hasTargetTemplate =>
      targetUrlTemplate.trim().isNotEmpty &&
      isValidTargetTemplate(targetUrlTemplate);

  /// 提取用于卡片底部展示的站点域名摘要
  String get displayHost {
    final Uri? parsed = Uri.tryParse(url);
    if (parsed == null || parsed.host.isEmpty) {
      return url;
    }

    return parsed.host;
  }

  /// 使用选中的目标主机与端口渲染最终跳转地址，模板无效或主机为空时回退首页 [url]
  String renderTargetUrl({required String host, required int port}) {
    String cleanHost = host.trim();
    if (cleanHost.startsWith('[') &&
        cleanHost.endsWith(']') &&
        cleanHost.length > 2) {
      cleanHost = cleanHost.substring(1, cleanHost.length - 1).trim();
    }

    if (!hasTargetTemplate || cleanHost.isEmpty) {
      return url;
    }

    final String rendered = targetUrlTemplate
        .trim()
        .replaceAll('{{host}}', cleanHost)
        .replaceAll('{{port}}', '$port');
    if (!isValidHttpUrl(rendered)) {
      return url;
    }

    return rendered;
  }

  /// 序列化为 JSON 映射表
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'url': url,
      if (subtitle.isNotEmpty) 'subtitle': subtitle,
      'iconKey': iconKey,
      if (targetUrlTemplate.isNotEmpty) 'targetUrlTemplate': targetUrlTemplate,
      if (targetUrlTemplate.isNotEmpty) 'targetKindPreset': targetKindPreset,
    };
  }

  /// 返回修改指定字段后的副本
  CustomOnlineTool copyWith({
    String? id,
    String? name,
    String? url,
    String? subtitle,
    String? iconKey,
    String? targetUrlTemplate,
    String? targetKindPreset,
  }) {
    return CustomOnlineTool(
      id: id ?? this.id,
      name: name ?? this.name,
      url: url ?? this.url,
      subtitle: subtitle ?? this.subtitle,
      iconKey: iconKey ?? this.iconKey,
      targetUrlTemplate: targetUrlTemplate ?? this.targetUrlTemplate,
      targetKindPreset: targetKindPreset ?? this.targetKindPreset,
    );
  }
}

/// 网络诊断工具箱整体配置模型
///
/// 维护本地诊断与在线检测的展示顺序、禁用状态及用户自定义在线工具列表；
/// 内置工具仅允许禁用与调整顺序，不可删除。
class ToolsConfig {
  /// 构造工具箱配置快照
  const ToolsConfig({
    this.localOrder = const <String>[],
    this.disabledLocalIds = const <String>{},
    this.onlineOrder = const <String>[],
    this.disabledOnlineIds = const <String>{},
    this.customOnlineTools = const <CustomOnlineTool>[],
  });

  /// 从 JSON 映射表反序列化并清洗非法或重复项
  factory ToolsConfig.fromJson(Map<String, dynamic> json) {
    // 解析自定义在线工具并排除非法 URL 或与内置标识冲突的条目
    final List<CustomOnlineTool> customTools = <CustomOnlineTool>[];
    final Set<String> seenCustomIds = <String>{};
    final Object? rawCustom = json['customOnlineTools'];
    if (rawCustom is List<dynamic>) {
      for (int i = 0; i < rawCustom.length; i += 1) {
        final Object? entry = rawCustom[i];
        if (entry is! Map<String, dynamic>) {
          continue;
        }

        final CustomOnlineTool parsed = CustomOnlineTool.fromJson(entry);
        if (parsed.name.isEmpty ||
            !CustomOnlineTool.isValidHttpUrl(parsed.url)) {
          continue;
        }

        final String resolvedId =
            (parsed.id.isNotEmpty &&
                !BuiltInToolIds.onlineIdSet.contains(parsed.id) &&
                !BuiltInToolIds.localIdSet.contains(parsed.id))
            ? parsed.id
            : IdGenerator.uuidV4();
        if (seenCustomIds.contains(resolvedId)) {
          continue;
        }

        seenCustomIds.add(resolvedId);
        customTools.add(
          parsed.copyWith(
            id: resolvedId,
            iconKey: parsed.iconKey.isEmpty ? 'public' : parsed.iconKey,
            targetUrlTemplate: CustomOnlineTool.isValidTargetTemplate(
              parsed.targetUrlTemplate,
            )
                ? parsed.targetUrlTemplate
                : '',
          ),
        );
      }
    }

    final Set<String> validOnlineIds = <String>{
      ...BuiltInToolIds.onlineIdSet,
      ...seenCustomIds,
    };

    // 清洗本地与在线工具排序与禁用集合
    final List<String> parsedLocalOrder = _sanitizeIdList(
      json['localOrder'],
      BuiltInToolIds.localIdSet,
    );
    final Set<String> parsedDisabledLocal = _sanitizeIdSet(
      json['disabledLocalIds'],
      BuiltInToolIds.localIdSet,
    );
    final List<String> parsedOnlineOrder = _sanitizeIdList(
      json['onlineOrder'],
      validOnlineIds,
    );
    final Set<String> parsedDisabledOnline = _sanitizeIdSet(
      json['disabledOnlineIds'],
      validOnlineIds,
    );

    return ToolsConfig(
      localOrder: parsedLocalOrder,
      disabledLocalIds: parsedDisabledLocal,
      onlineOrder: parsedOnlineOrder,
      disabledOnlineIds: parsedDisabledOnline,
      customOnlineTools: customTools,
    );
  }

  /// 本地诊断工具自定义顺序（为空时使用内置默认顺序）
  final List<String> localOrder;

  /// 已禁用的本地诊断工具标识集合
  final Set<String> disabledLocalIds;

  /// 在线检测工具自定义顺序（含内置与自定义工具 ID，为空时使用默认顺序）
  final List<String> onlineOrder;

  /// 已禁用的在线检测工具标识集合（统一覆盖内置与自定义工具）
  final Set<String> disabledOnlineIds;

  /// 用户自定义在线检测工具列表
  final List<CustomOnlineTool> customOnlineTools;

  /// 过滤并去重合法标识列表
  static List<String> _sanitizeIdList(Object? raw, Set<String> allowed) {
    if (raw is! List<dynamic>) {
      return const <String>[];
    }

    final List<String> result = <String>[];
    final Set<String> seen = <String>{};
    for (final Object? entry in raw) {
      if (entry is String &&
          allowed.contains(entry) &&
          seen.add(entry)) {
        result.add(entry);
      }
    }

    return result;
  }

  /// 过滤合法标识集合
  static Set<String> _sanitizeIdSet(Object? raw, Set<String> allowed) {
    if (raw is! List<dynamic>) {
      return const <String>{};
    }

    final Set<String> result = <String>{};
    for (final Object? entry in raw) {
      if (entry is String && allowed.contains(entry)) {
        result.add(entry);
      }
    }

    return result;
  }

  /// 判断当前是否存在任何用户自定义配置（排序、禁用或自定义工具）
  bool get hasCustomizations {
    return localOrder.isNotEmpty ||
        disabledLocalIds.isNotEmpty ||
        onlineOrder.isNotEmpty ||
        disabledOnlineIds.isNotEmpty ||
        customOnlineTools.isNotEmpty;
  }

  /// 判断指定本地工具当前是否处于启用状态
  bool isLocalToolEnabled(String toolId) => !disabledLocalIds.contains(toolId);

  /// 判断指定在线工具（内置或自定义）当前是否处于启用状态
  bool isOnlineToolEnabled(String toolId) =>
      !disabledOnlineIds.contains(toolId);

  /// 返回按当前自定义顺序补齐后的完整本地诊断工具 ID 列表
  ///
  /// 缺失的内置工具按默认顺序追加至末尾，确保版本升级新增工具自动可见。
  List<String> resolveOrderedLocalIds() {
    final List<String> result = <String>[];
    final Set<String> seen = <String>{};
    for (final String id in localOrder) {
      if (BuiltInToolIds.localIdSet.contains(id) && seen.add(id)) {
        result.add(id);
      }
    }

    for (final String id in BuiltInToolIds.defaultLocalOrder) {
      if (seen.add(id)) {
        result.add(id);
      }
    }

    return result;
  }

  /// 返回按当前自定义顺序补齐后的完整在线检测工具 ID 列表（内置 + 自定义）
  List<String> resolveOrderedOnlineIds() {
    final Set<String> validCustomIds = customOnlineTools
        .map((CustomOnlineTool item) => item.id)
        .toSet();
    final Set<String> allValid = <String>{
      ...BuiltInToolIds.onlineIdSet,
      ...validCustomIds,
    };

    final List<String> result = <String>[];
    final Set<String> seen = <String>{};
    for (final String id in onlineOrder) {
      if (allValid.contains(id) && seen.add(id)) {
        result.add(id);
      }
    }

    for (final String id in BuiltInToolIds.defaultOnlineOrder) {
      if (seen.add(id)) {
        result.add(id);
      }
    }

    for (final CustomOnlineTool item in customOnlineTools) {
      if (seen.add(item.id)) {
        result.add(item.id);
      }
    }

    return result;
  }

  /// 序列化为 JSON 映射表
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (localOrder.isNotEmpty) 'localOrder': localOrder,
      if (disabledLocalIds.isNotEmpty)
        'disabledLocalIds': disabledLocalIds.toList(),
      if (onlineOrder.isNotEmpty) 'onlineOrder': onlineOrder,
      if (disabledOnlineIds.isNotEmpty)
        'disabledOnlineIds': disabledOnlineIds.toList(),
      if (customOnlineTools.isNotEmpty)
        'customOnlineTools': customOnlineTools
            .map((CustomOnlineTool item) => item.toJson())
            .toList(),
    };
  }

  /// 返回修改指定字段后的副本
  ToolsConfig copyWith({
    List<String>? localOrder,
    Set<String>? disabledLocalIds,
    List<String>? onlineOrder,
    Set<String>? disabledOnlineIds,
    List<CustomOnlineTool>? customOnlineTools,
  }) {
    return ToolsConfig(
      localOrder: localOrder ?? this.localOrder,
      disabledLocalIds: disabledLocalIds ?? this.disabledLocalIds,
      onlineOrder: onlineOrder ?? this.onlineOrder,
      disabledOnlineIds: disabledOnlineIds ?? this.disabledOnlineIds,
      customOnlineTools: customOnlineTools ?? this.customOnlineTools,
    );
  }
}
