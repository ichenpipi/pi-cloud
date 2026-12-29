import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../core/l10n/app_l10n.dart';
import '../../core/logging/app_logger.dart';
import 'http_response_reader.dart';
import 'rdap_bootstrap_service.dart';
import 'rdap_models.dart';
import 'whois_fallback_service.dart';

/// 标准 HTTPS RDAP 查询与解析服务（支持子域回退根域与 WHOIS 回退）
final class RdapWhoisService {
  /// 禁止实例化
  RdapWhoisService._();

  /// 从 RDAP `vcardArray` 提取首个匹配属性名的文本值（如 `fn`、`org`、`email`）
  static String _extractVcardValue(Object? rawVcardArray, String fieldName) {
    if (rawVcardArray is! List<dynamic> || rawVcardArray.length < 2) {
      return '';
    }

    final Object? entries = rawVcardArray[1];
    if (entries is! List<dynamic>) {
      return '';
    }

    // 遍历 vCard 属性列表并提取首个非空字符串或字符串数组值
    for (final Object? item in entries) {
      if (item is! List<dynamic> || item.length < 4) {
        continue;
      }

      final String propName = '${item[0]}'.trim().toLowerCase();
      if (propName != fieldName) {
        continue;
      }

      final Object? rawValue = item[3];
      if (rawValue is String) {
        final String trimmed = rawValue.trim();
        if (trimmed.isNotEmpty) {
          return trimmed;
        }
      } else if (rawValue is List<dynamic>) {
        final String joined = rawValue
            .map((Object? e) => '$e'.trim())
            .where((String s) => s.isNotEmpty)
            .join(' ');
        if (joined.isNotEmpty) {
          return joined;
        }
      }
    }

    return '';
  }

  /// 递归扫描 RDAP `entities` 数组，提取注册商、组织名及 Abuse 联系邮箱
  static void _collectRdapEntityFields(
    Object? rawEntities, {
    required void Function(String value) onRegistrar,
    required void Function(String value) onOrganization,
    required void Function(String value) onAbuseEmail,
  }) {
    if (rawEntities is! List<dynamic>) {
      return;
    }

    for (final Object? entry in rawEntities) {
      if (entry is! Map<String, dynamic>) {
        continue;
      }

      // 归一化当前实体的角色列表与 vCard 关键属性
      final List<String> roles = <String>[];
      final Object? rawRoles = entry['roles'];
      if (rawRoles is List<dynamic>) {
        for (final Object? role in rawRoles) {
          roles.add('$role'.trim().toLowerCase());
        }
      }

      final Object? vcard = entry['vcardArray'];
      final String fn = _extractVcardValue(vcard, 'fn');
      final String org = _extractVcardValue(vcard, 'org');
      final String email = _extractVcardValue(vcard, 'email');
      final String entityName = fn.isNotEmpty ? fn : org;

      // 按实体角色分发注册商、组织与 Abuse 邮箱
      if (roles.contains('registrar') && entityName.isNotEmpty) {
        onRegistrar(entityName);
      }

      if ((roles.contains('registrant') ||
              roles.contains('administrative') ||
              roles.contains('technical') ||
              roles.contains('noc')) &&
          entityName.isNotEmpty) {
        onOrganization(entityName);
      }

      if (roles.contains('abuse') && email.isNotEmpty) {
        onAbuseEmail(email);
      }

      // 部分 RIR 将 abuse 实体嵌套在父实体下，递归提取
      if (entry['entities'] is List<dynamic>) {
        _collectRdapEntityFields(
          entry['entities'],
          onRegistrar: onRegistrar,
          onOrganization: onOrganization,
          onAbuseEmail: onAbuseEmail,
        );
      }
    }
  }

  /// 解析标准 RFC 7483 RDAP JSON 响应为结构化 [RdapLookupResult]
  static RdapLookupResult parseRdapJson({
    required Map<String, dynamic> json,
    required String query,
    required String resolvedTarget,
    required RdapQueryType queryType,
    required bool fallbackToApex,
    required String sourceServer,
    required int latencyMs,
  }) {
    // 提取核心标识与 IP 范围字段
    final String handle = ((json['handle'] as String?) ?? '').trim();
    final String ldhName = ((json['ldhName'] as String?) ?? '').trim();
    final String rawName = ((json['name'] as String?) ?? '').trim();
    final String country = ((json['country'] as String?) ?? '').trim();

    String displayName = ldhName.isNotEmpty ? ldhName : rawName;
    if (displayName.isEmpty) {
      displayName = handle.isNotEmpty ? handle : resolvedTarget;
    }

    final String startAddr = ((json['startAddress'] as String?) ?? '').trim();
    final String endAddr = ((json['endAddress'] as String?) ?? '').trim();
    final String ipRange = (startAddr.isNotEmpty && endAddr.isNotEmpty)
        ? '$startAddr - $endAddr'
        : '';

    // 提取 CIDR、名称服务器、状态标签与 DNSSEC 签名状态
    final List<String> cidrList = <String>[];
    final Object? rawCidrs = json['cidr0_cidrs'];
    if (rawCidrs is List<dynamic>) {
      for (final Object? entry in rawCidrs) {
        if (entry is! Map<String, dynamic>) {
          continue;
        }

        final String prefix =
            ((entry['v4prefix'] as String?) ??
                    (entry['v6prefix'] as String?) ??
                    '')
                .trim();
        final Object? length = entry['length'];
        if (prefix.isNotEmpty && length is int) {
          cidrList.add('$prefix/$length');
        }
      }
    }

    final List<String> nameservers = <String>[];
    final Object? rawNs = json['nameservers'];
    if (rawNs is List<dynamic>) {
      for (final Object? entry in rawNs) {
        if (entry is! Map<String, dynamic>) {
          continue;
        }

        final String ns = ((entry['ldhName'] as String?) ?? '').trim();
        if (ns.isNotEmpty) {
          nameservers.add(ns.toLowerCase());
        }
      }
    }

    final List<String> statuses = <String>[];
    final Object? rawStatus = json['status'];
    if (rawStatus is List<dynamic>) {
      for (final Object? entry in rawStatus) {
        final String status = '$entry'.trim();
        if (status.isNotEmpty) {
          statuses.add(status);
        }
      }
    }

    bool? dnssecSigned;
    final Object? rawSecureDns = json['secureDNS'];
    if (rawSecureDns is Map<String, dynamic> &&
        rawSecureDns['delegationSigned'] is bool) {
      dnssecSigned = rawSecureDns['delegationSigned'] as bool;
    }

    // 解析注册、更新与到期时间事件
    DateTime? registeredAt;
    DateTime? updatedAt;
    DateTime? expiresAt;
    final Object? rawEvents = json['events'];
    if (rawEvents is List<dynamic>) {
      for (final Object? entry in rawEvents) {
        if (entry is! Map<String, dynamic>) {
          continue;
        }

        final String action = ((entry['eventAction'] as String?) ?? '')
            .trim()
            .toLowerCase();
        final String dateText = ((entry['eventDate'] as String?) ?? '').trim();
        final DateTime? parsed = DateTime.tryParse(dateText);
        if (parsed == null) {
          continue;
        }

        if (action == 'registration') {
          registeredAt ??= parsed.toLocal();
        } else if (action == 'expiration') {
          expiresAt ??= parsed.toLocal();
        } else if (action == 'last changed' ||
            action == 'last update of rdap database') {
          if (action == 'last changed' || updatedAt == null) {
            updatedAt = parsed.toLocal();
          }
        }
      }
    }

    // 递归提取注册商、归属组织与 Abuse 邮箱
    String registrar = '';
    String organization = '';
    String abuseEmail = '';
    _collectRdapEntityFields(
      json['entities'],
      onRegistrar: (String value) {
        if (registrar.isEmpty) {
          registrar = value;
        }
      },
      onOrganization: (String value) {
        if (organization.isEmpty) {
          organization = value;
        }
      },
      onAbuseEmail: (String value) {
        if (abuseEmail.isEmpty) {
          abuseEmail = value;
        }
      },
    );

    final String prettyJson = const JsonEncoder.withIndent('  ').convert(json);

    return RdapLookupResult(
      query: query,
      resolvedTarget: resolvedTarget,
      queryType: queryType,
      fallbackToApex: fallbackToApex,
      handle: handle,
      displayName: displayName,
      registrar: registrar,
      organization: organization,
      abuseEmail: abuseEmail,
      country: country,
      cidrList: cidrList,
      ipRange: ipRange,
      nameservers: nameservers,
      statuses: statuses,
      dnssecSigned: dnssecSigned,
      registeredAt: registeredAt,
      updatedAt: updatedAt,
      expiresAt: expiresAt,
      sourceServer: sourceServer,
      latencyMs: latencyMs,
      rawPrettyJson: prettyJson,
    );
  }

  /// 执行单次 RDAP HTTP 请求并自动跟随权威服务器重定向（带 2 MB 体积上限保护）
  static Future<({int statusCode, String body, String finalHost})>
  _fetchRdapEndpoint({
    required Uri uri,
    required Duration timeout,
  }) async {
    final HttpClient client = HttpClient();
    client.connectionTimeout = timeout;
    client.autoUncompress = true;

    try {
      // 发送带标准 RDAP Accept 头的 GET 请求
      final HttpClientRequest request = await client
          .getUrl(uri)
          .timeout(timeout);
      request.followRedirects = true;
      request.maxRedirects = 6;
      request.headers.set(
        HttpHeaders.acceptHeader,
        'application/rdap+json, application/json',
      );
      request.headers.set(HttpHeaders.userAgentHeader, 'PiCloudTools/1.0');

      // 按体积上限读取响应正文并选取末次携带有效 host 的重定向来源
      final HttpClientResponse response = await request.close().timeout(
        timeout,
      );
      final String body = await HttpResponseReader.readUtf8Body(
        response,
        timeout: timeout,
      );

      String finalHost = uri.host;
      for (int i = response.redirects.length - 1; i >= 0; i -= 1) {
        final String redirectHost = response.redirects[i].location.host.trim();
        if (redirectHost.isNotEmpty) {
          finalHost = redirectHost;
          break;
        }
      }

      return (
        statusCode: response.statusCode,
        body: body,
        finalHost: finalHost,
      );
    } finally {
      client.close(force: true);
    }
  }

  /// 按总超时上限与已消耗时间计算下一阶段保底超时预算
  static Duration _computeStepTimeout({
    required Duration totalTimeout,
    required Duration elapsed,
    required Duration floor,
  }) {
    final Duration effectiveFloor = totalTimeout < floor ? totalTimeout : floor;
    final Duration remaining = totalTimeout - elapsed;
    if (remaining > effectiveFloor) {
      return remaining;
    }

    return effectiveFloor;
  }

  /// 尝试通过权威 RDAP 端点查询单个候选域名
  static Future<
    ({
      RdapLookupResult? result,
      bool authoritativeMatched,
      bool unsupportedTld,
      bool notFound,
      bool timedOut,
      int? httpStatusCode,
    })
  >
  _tryDomainRdap({
    required String originalQuery,
    required String candidate,
    required bool fallbackToApex,
    required Stopwatch stopwatch,
    required Duration bootstrapTimeout,
    required Duration requestTimeout,
  }) async {
    // 优先通过 IANA 官方引导表解析域名权威 RDAP 端点
    final RdapDomainEndpointResolution resolution =
        await RdapBootstrapService.resolveDomainEndpoint(
          domain: candidate,
          timeout: bootstrapTimeout,
        );
    if (resolution.status == RdapDomainBootstrapStatus.unsupportedTld) {
      return (
        result: null,
        authoritativeMatched: false,
        unsupportedTld: true,
        notFound: false,
        timedOut: false,
        httpStatusCode: null,
      );
    }

    final bool authoritativeMatched =
        resolution.status == RdapDomainBootstrapStatus.matched;
    final Uri targetUri =
        resolution.uri ?? Uri.https('rdap.org', '/domain/$candidate');

    // 向权威 RDAP 端点发起 HTTPS 查询并分类记录异常状态
    try {
      final ({int statusCode, String body, String finalHost}) resp =
          await _fetchRdapEndpoint(uri: targetUri, timeout: requestTimeout);

      if (resp.statusCode == 200) {
        final Object? decoded = jsonDecode(resp.body);
        if (decoded is! Map<String, dynamic>) {
          throw const FormatException(
            'RDAP response root must be a JSON object',
          );
        }

        final RdapLookupResult parsed = parseRdapJson(
          json: decoded,
          query: originalQuery,
          resolvedTarget: candidate,
          queryType: RdapQueryType.domain,
          fallbackToApex: fallbackToApex,
          sourceServer: resp.finalHost,
          latencyMs: stopwatch.elapsedMilliseconds,
        );
        return (
          result: parsed,
          authoritativeMatched: authoritativeMatched,
          unsupportedTld: false,
          notFound: false,
          timedOut: false,
          httpStatusCode: null,
        );
      }

      if (resp.statusCode == 404) {
        return (
          result: null,
          authoritativeMatched: authoritativeMatched,
          unsupportedTld: false,
          notFound: true,
          timedOut: false,
          httpStatusCode: null,
        );
      }

      AppLogger.warn(
        modulePath: 'data/network',
        className: 'RdapWhoisService',
        methodName: '_tryDomainRdap',
        message: 'Domain RDAP endpoint returned non-200 status.',
        params: <String, Object?>{
          'target': candidate,
          'host': targetUri.host,
          'statusCode': resp.statusCode,
        },
      );
      return (
        result: null,
        authoritativeMatched: authoritativeMatched,
        unsupportedTld: false,
        notFound: false,
        timedOut: false,
        httpStatusCode: resp.statusCode,
      );
    } on TimeoutException {
      AppLogger.warn(
        modulePath: 'data/network',
        className: 'RdapWhoisService',
        methodName: '_tryDomainRdap',
        message: 'Domain RDAP request timed out.',
        params: <String, Object?>{
          'target': candidate,
          'host': targetUri.host,
          'elapsedMs': stopwatch.elapsedMilliseconds,
        },
      );
      return (
        result: null,
        authoritativeMatched: authoritativeMatched,
        unsupportedTld: false,
        notFound: false,
        timedOut: true,
        httpStatusCode: null,
      );
    } catch (error) {
      AppLogger.warn(
        modulePath: 'data/network',
        className: 'RdapWhoisService',
        methodName: '_tryDomainRdap',
        message: 'Domain RDAP request failed.',
        params: <String, Object?>{
          'target': candidate,
          'host': targetUri.host,
          'error': error.toString(),
        },
      );
      return (
        result: null,
        authoritativeMatched: authoritativeMatched,
        unsupportedTld: false,
        notFound: false,
        timedOut: false,
        httpStatusCode: null,
      );
    }
  }

  /// 执行域名 RDAP 直连查询，在无 RDAP 端点、超时或服务端异常时自动回退至 TCP 43 WHOIS
  static Future<RdapLookupResult> _lookupDomain({
    required String target,
    required Stopwatch stopwatch,
    required Duration timeout,
  }) async {
    // 分配引导与单步 RDAP 超时预算，为 WHOIS 兜底预留充足时间
    final Duration bootstrapTimeout = timeout < const Duration(seconds: 4)
        ? timeout
        : const Duration(seconds: 4);
    final Duration rdapStepTimeout = timeout > const Duration(seconds: 6)
        ? Duration(milliseconds: (timeout.inMilliseconds * 0.6).round())
        : timeout;

    bool hadTimeout = false;
    bool hadNotFound = false;
    int? lastHttpStatusCode;

    // 优先通过权威 RDAP 端点查询目标域名
    final ({
      RdapLookupResult? result,
      bool authoritativeMatched,
      bool unsupportedTld,
      bool notFound,
      bool timedOut,
      int? httpStatusCode,
    })
    primaryAttempt = await _tryDomainRdap(
      originalQuery: target,
      candidate: target,
      fallbackToApex: false,
      stopwatch: stopwatch,
      bootstrapTimeout: bootstrapTimeout,
      requestTimeout: rdapStepTimeout,
    );
    if (primaryAttempt.result != null) {
      stopwatch.stop();
      final RdapLookupResult hit = primaryAttempt.result!;
      AppLogger.info(
        modulePath: 'data/network',
        className: 'RdapWhoisService',
        methodName: '_lookupDomain',
        message: 'Completed RDAP lookup.',
        params: <String, Object?>{
          'type': RdapQueryType.domain.name,
          'target': hit.resolvedTarget,
          'fallbackToApex': hit.fallbackToApex,
          'server': hit.sourceServer,
          'latencyMs': hit.latencyMs,
        },
      );
      return hit;
    }

    hadTimeout = primaryAttempt.timedOut;
    hadNotFound = primaryAttempt.notFound;
    lastHttpStatusCode = primaryAttempt.httpStatusCode;

    // 首次 RDAP 返回 404 时，子域名回退根域再查一次；权威根域明确 404 时直接判定未注册
    if (primaryAttempt.notFound && !primaryAttempt.unsupportedTld) {
      final String? apex = RdapTargetHelper.extractApexDomainCandidate(target);
      if (apex == null) {
        if (primaryAttempt.authoritativeMatched) {
          stopwatch.stop();
          throw RdapLookupException(AppL10n.current.toolsRdapNotFound(target));
        }
      } else {
        final ({
          RdapLookupResult? result,
          bool authoritativeMatched,
          bool unsupportedTld,
          bool notFound,
          bool timedOut,
          int? httpStatusCode,
        })
        apexAttempt = await _tryDomainRdap(
          originalQuery: target,
          candidate: apex,
          fallbackToApex: true,
          stopwatch: stopwatch,
          bootstrapTimeout: bootstrapTimeout,
          requestTimeout: rdapStepTimeout,
        );
        if (apexAttempt.result != null) {
          stopwatch.stop();
          final RdapLookupResult hit = apexAttempt.result!;
          AppLogger.info(
            modulePath: 'data/network',
            className: 'RdapWhoisService',
            methodName: '_lookupDomain',
            message: 'Completed RDAP lookup.',
            params: <String, Object?>{
              'type': RdapQueryType.domain.name,
              'target': hit.resolvedTarget,
              'fallbackToApex': hit.fallbackToApex,
              'server': hit.sourceServer,
              'latencyMs': hit.latencyMs,
            },
          );
          return hit;
        }

        if (apexAttempt.authoritativeMatched && apexAttempt.notFound) {
          stopwatch.stop();
          throw RdapLookupException(AppL10n.current.toolsRdapNotFound(target));
        }

        if (apexAttempt.timedOut) {
          hadTimeout = true;
          hadNotFound = false;
        }
        if (apexAttempt.httpStatusCode != null) {
          lastHttpStatusCode = apexAttempt.httpStatusCode;
          hadNotFound = false;
        }
      }
    }

    // RDAP 无公开端点、转发源未命中、超时或服务端错误时，回退至标准 TCP 43 WHOIS
    final Duration whoisTimeout = _computeStepTimeout(
      totalTimeout: timeout,
      elapsed: stopwatch.elapsed,
      floor: const Duration(seconds: 5),
    );
    try {
      final RdapLookupResult? whoisResult =
          await WhoisFallbackService.lookupWhoisDomain(
            query: target,
            target: target,
            stopwatch: stopwatch,
            timeout: whoisTimeout,
          );
      if (whoisResult != null) {
        stopwatch.stop();
        AppLogger.info(
          modulePath: 'data/network',
          className: 'RdapWhoisService',
          methodName: '_lookupDomain',
          message: 'Completed WHOIS fallback lookup.',
          params: <String, Object?>{
            'target': whoisResult.resolvedTarget,
            'fallbackToApex': whoisResult.fallbackToApex,
            'server': whoisResult.sourceServer,
            'latencyMs': whoisResult.latencyMs,
          },
        );
        return whoisResult;
      }
    } on TimeoutException {
      hadTimeout = true;
      AppLogger.warn(
        modulePath: 'data/network',
        className: 'RdapWhoisService',
        methodName: '_lookupDomain',
        message: 'WHOIS fallback lookup timed out.',
        params: <String, Object?>{
          'target': target,
          'elapsedMs': stopwatch.elapsedMilliseconds,
        },
      );
    } catch (error) {
      AppLogger.warn(
        modulePath: 'data/network',
        className: 'RdapWhoisService',
        methodName: '_lookupDomain',
        message: 'WHOIS fallback lookup failed.',
        params: <String, Object?>{
          'target': target,
          'error': error.toString(),
        },
      );
    }

    stopwatch.stop();

    // 按实际主失败原因抛出可直接展示的本地化业务异常
    if (hadTimeout && !hadNotFound) {
      throw RdapLookupException(AppL10n.current.toolsRdapTimeout(target));
    }

    if (lastHttpStatusCode != null) {
      throw RdapLookupException(
        AppL10n.current.toolsRdapHttpError(lastHttpStatusCode),
      );
    }

    throw RdapLookupException(AppL10n.current.toolsRdapNotFound(target));
  }

  /// 通过标准 HTTPS RDAP 接口查询域名、IP 或 ASN 的注册与归属信息
  ///
  /// 优先直连 IANA 官方引导的权威 RDAP 服务器；域名输入子域名未命中时自动回退查询根域，
  /// 当顶级域无公开 RDAP 端点或 RDAP 发生超时/错误时自动回退至 TCP 43 WHOIS。
  static Future<RdapLookupResult> lookupRdap({
    required String rawInput,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    // 识别目标类型并拦截非法输入
    final ({RdapQueryType type, String target})? classified =
        RdapTargetHelper.classifyRdapTarget(rawInput);
    if (classified == null) {
      throw FormatException(AppL10n.current.toolsRdapInvalidTarget);
    }

    final Stopwatch sw = Stopwatch()..start();

    // 域名查询走 RDAP 直连与 WHOIS 多级容错链路
    if (classified.type == RdapQueryType.domain) {
      return _lookupDomain(
        target: classified.target,
        stopwatch: sw,
        timeout: timeout,
      );
    }

    // IP 与 ASN 通过 IANA 官方引导解析权威 RIR RDAP 端点
    final Duration bootstrapTimeout = timeout < const Duration(seconds: 4)
        ? timeout
        : const Duration(seconds: 4);
    final Uri endpointUri = await RdapBootstrapService.resolveIpOrAsnEndpoint(
      type: classified.type,
      target: classified.target,
      timeout: bootstrapTimeout,
    );
    final Duration requestTimeout = _computeStepTimeout(
      totalTimeout: timeout,
      elapsed: sw.elapsed,
      floor: const Duration(seconds: 5),
    );

    final ({int statusCode, String body, String finalHost}) resp;
    try {
      resp = await _fetchRdapEndpoint(
        uri: endpointUri,
        timeout: requestTimeout,
      );
    } on TimeoutException {
      sw.stop();
      AppLogger.warn(
        modulePath: 'data/network',
        className: 'RdapWhoisService',
        methodName: 'lookupRdap',
        message: 'IP/ASN RDAP request timed out.',
        params: <String, Object?>{
          'type': classified.type.name,
          'target': classified.target,
          'host': endpointUri.host,
          'elapsedMs': sw.elapsedMilliseconds,
        },
      );
      throw RdapLookupException(
        AppL10n.current.toolsRdapTimeout(classified.target),
      );
    }

    sw.stop();

    // 校验 HTTP 状态码并解码标准 RFC 7483 JSON
    if (resp.statusCode == 404) {
      throw RdapLookupException(
        AppL10n.current.toolsRdapNotFound(classified.target),
      );
    }

    if (resp.statusCode != 200) {
      throw RdapLookupException(
        AppL10n.current.toolsRdapHttpError(resp.statusCode),
      );
    }

    final Object? decoded = jsonDecode(resp.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('RDAP response root must be a JSON object');
    }

    final RdapLookupResult result = parseRdapJson(
      json: decoded,
      query: classified.target,
      resolvedTarget: classified.target,
      queryType: classified.type,
      fallbackToApex: false,
      sourceServer: resp.finalHost,
      latencyMs: sw.elapsedMilliseconds,
    );

    AppLogger.info(
      modulePath: 'data/network',
      className: 'RdapWhoisService',
      methodName: 'lookupRdap',
      message: 'Completed RDAP lookup.',
      params: <String, Object?>{
        'type': classified.type.name,
        'target': classified.target,
        'fallbackToApex': false,
        'server': result.sourceServer,
        'latencyMs': result.latencyMs,
      },
    );

    return result;
  }
}
