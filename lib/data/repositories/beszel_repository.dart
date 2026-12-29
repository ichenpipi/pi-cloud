import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../core/l10n/app_l10n.dart';
import '../../core/logging/app_logger.dart';
import '../../core/storage/app_storage.dart';
import '../models/beszel_system.dart';
import '../network/beszel_realtime_client.dart';
import 'auth_repository.dart';

/// Beszel 监控拉取状态枚举
enum BeszelFetchStatus {
  /// 尚未配置 Beszel Hub 地址
  unconfigured,

  /// 成功拉取到服务器指标
  success,

  /// 登录会话未建立或已过期，需先完成对应登录门户认证
  authRequired,

  /// 网络失败或接口返回异常
  error,
}

/// Beszel 监控拉取结果封装
class BeszelFetchResult {
  /// 构造拉取结果
  const BeszelFetchResult({
    required this.status,
    required this.fetchedAt,
    this.systems = const <BeszelSystem>[],
    this.message = '',
  });

  /// 拉取结果状态
  final BeszelFetchStatus status;

  /// 拉取完成时间
  final DateTime fetchedAt;

  /// 受监控服务器列表
  final List<BeszelSystem> systems;

  /// 错误或提示说明
  final String message;
}

/// Beszel 服务器历史指标拉取结果封装
class BeszelHistoryFetchResult {
  /// 构造历史指标拉取结果
  const BeszelHistoryFetchResult({
    required this.status,
    this.points = const <BeszelStatPoint>[],
    this.latestContainers = const <BeszelContainerMetric>[],
    this.message = '',
  });

  /// 拉取状态
  final BeszelFetchStatus status;

  /// 按时间升序排列的历史采样点
  final List<BeszelStatPoint> points;

  /// 最新一个采样点携带的容器指标列表
  final List<BeszelContainerMetric> latestContainers;

  /// 错误或提示说明
  final String message;
}

/// PocketBase `systems/*` 实时集合变更事件解析结果
class BeszelSystemRealtimeEvent {
  /// 构造集合变更事件
  const BeszelSystemRealtimeEvent({
    required this.action,
    required this.system,
  });

  /// 变更动作（`create`、`update`、`delete`）
  final String action;

  /// 事件携带的服务器记录快照
  final BeszelSystem system;
}

/// 内存缓存的 PocketBase Bearer 令牌条目
class _CachedBearerToken {
  /// 构造令牌缓存条目
  const _CachedBearerToken({required this.token, required this.expiresAt});

  /// PocketBase JWT 令牌文本
  final String token;

  /// 本地判定的缓存失效时间
  final DateTime expiresAt;
}

/// Beszel Hub 监控数据仓库
///
/// 复用同域登录 Cookie 与 Nginx `Remote-Email` 信任头机制，
/// 拉取 Beszel PocketBase `systems` 集合实时指标。
class BeszelRepository {
  /// 构造 Beszel 仓库
  BeszelRepository({
    required this._authRepository,
    this.timeout = const Duration(seconds: 8),
  });

  /// 监控服务器与 SSH 主机手工绑定持久化文件名
  static const String hostBindingsFileName = 'monitor_host_bindings_v1.json';

  /// 当前本地存储 Schema 版本号
  static const int currentSchemaVersion = 1;

  /// 读取已持久化的监控服务器与 SSH 主机绑定映射（`systemId -> sshHostId`）
  static Future<Map<String, String>> loadHostBindings(
    AppStorage storage,
  ) async {
    final Map<String, dynamic>? stored = await storage.readJsonObject(
      hostBindingsFileName,
    );
    if (stored == null || stored['bindings'] is! Map<String, dynamic>) {
      return const <String, String>{};
    }

    final Map<String, dynamic> rawMap =
        stored['bindings'] as Map<String, dynamic>;
    final Map<String, String> parsed = <String, String>{};
    for (final MapEntry<String, dynamic> entry in rawMap.entries) {
      if (entry.value is String && (entry.value as String).isNotEmpty) {
        parsed[entry.key] = entry.value as String;
      }
    }

    return parsed;
  }

  /// 全量持久化监控服务器与 SSH 主机绑定映射
  static Future<void> saveHostBindings(
    AppStorage storage,
    Map<String, String> bindings,
  ) async {
    await storage.writeJsonObject(hostBindingsFileName, <String, dynamic>{
      'schemaVersion': currentSchemaVersion,
      'bindings': bindings,
    });
  }

  /// 会话 Cookie 提供方
  final AuthRepository _authRepository;

  /// 请求超时时间
  final Duration timeout;

  /// 按 Hub Origin 隔离的内存 PocketBase Bearer 令牌缓存
  final Map<String, _CachedBearerToken> _bearerTokenCache =
      <String, _CachedBearerToken>{};

  /// 清空全部已缓存的 PocketBase Bearer 令牌（登录态变更或注销时调用）
  void invalidateTokenCache([String? hubUrl]) {
    if (hubUrl == null || hubUrl.trim().isEmpty) {
      _bearerTokenCache.clear();
      return;
    }

    final Uri? parsed = Uri.tryParse(hubUrl.trim());
    if (parsed == null || parsed.host.isEmpty) {
      _bearerTokenCache.clear();
      return;
    }

    _bearerTokenCache.remove(_originKey(parsed));
  }

  /// 解析 `systems/*` SSE 事件载荷中的变更动作与服务器快照
  static BeszelSystemRealtimeEvent? parseSystemRecordEventJson(String rawJson) {
    try {
      final Object? decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }

      final String action = ((decoded['action'] as String?) ?? '')
          .trim()
          .toLowerCase();
      final Object? rawRecord = decoded['record'];
      if (action.isEmpty || rawRecord is! Map<String, dynamic>) {
        return null;
      }

      final BeszelSystem system = BeszelSystem.fromPocketBaseRecord(rawRecord);
      if (system.id.isEmpty) {
        return null;
      }

      return BeszelSystemRealtimeEvent(action: action, system: system);
    } catch (_) {
      return null;
    }
  }

  /// 解析当前 Beszel Hub 实时流连接所需的认证凭据快照
  Future<BeszelRealtimeAuth?> resolveRealtimeAuth(
    String hubUrl, {
    bool forceRefreshToken = false,
  }) async {
    final Uri? baseUri = Uri.tryParse(hubUrl.trim());
    if (baseUri == null || baseUri.host.isEmpty) {
      return null;
    }

    final String cookieHeader = await _authRepository.buildCookieHeaderForUri(
      baseUri,
    );
    if (cookieHeader.isEmpty) {
      return null;
    }

    final HttpClient client = HttpClient();
    client.connectionTimeout = timeout;
    try {
      final String? bearerToken = await _getOrExchangeBearerToken(
        client: client,
        baseUri: baseUri,
        cookieHeader: cookieHeader,
        forceRefresh: forceRefreshToken,
      );
      return BeszelRealtimeAuth(
        baseUri: baseUri,
        cookieHeader: cookieHeader,
        bearerToken: bearerToken,
      );
    } finally {
      client.close(force: true);
    }
  }

  /// 创建绑定到当前仓库认证能力的 Beszel 实时流客户端
  BeszelRealtimeClient createRealtimeClient({
    required String Function() hubUrlProvider,
    required void Function(BeszelSseEvent event) onEvent,
    required void Function(bool connected) onConnectionChanged,
    required void Function() onAuthRequired,
    required void Function() onSubscriptionRejected,
  }) {
    return BeszelRealtimeClient(
      authResolver: ({bool forceRefreshToken = false}) {
        final String hubUrl = hubUrlProvider().trim();
        if (hubUrl.isEmpty) {
          return Future<BeszelRealtimeAuth?>.value(null);
        }

        return resolveRealtimeAuth(
          hubUrl,
          forceRefreshToken: forceRefreshToken,
        );
      },
      onEvent: onEvent,
      onConnectionChanged: onConnectionChanged,
      onAuthRequired: onAuthRequired,
      onSubscriptionRejected: onSubscriptionRejected,
      connectTimeout: timeout,
    );
  }

  /// 从 PocketBase 列表响应 JSON 解析服务器数组
  static List<BeszelSystem> parseSystemsListJson(String rawJson) {
    final Object? decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Beszel response root must be a JSON object');
    }

    final Object? rawItems = decoded['items'];
    if (rawItems is! List<dynamic>) {
      throw const FormatException('Beszel response missing items array');
    }

    final List<BeszelSystem> systems = <BeszelSystem>[];
    for (final Object? entry in rawItems) {
      if (entry is Map<String, dynamic>) {
        systems.add(BeszelSystem.fromPocketBaseRecord(entry));
      }
    }

    return systems;
  }

  /// 从 PocketBase `system_stats` 列表 JSON 解析并按时间升序返回采样点
  static List<BeszelStatPoint> parseSystemStatsJson(String rawJson) {
    final Object? decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Beszel stats response root must be JSON');
    }

    final Object? rawItems = decoded['items'];
    if (rawItems is! List<dynamic>) {
      throw const FormatException('Beszel stats response missing items array');
    }

    final List<BeszelStatPoint> points = <BeszelStatPoint>[];
    for (final Object? entry in rawItems) {
      if (entry is Map<String, dynamic>) {
        points.add(BeszelStatPoint.fromPocketBaseRecord(entry));
      }
    }

    points.sort(
      (BeszelStatPoint a, BeszelStatPoint b) =>
          a.timestamp.compareTo(b.timestamp),
    );
    return points;
  }

  /// 拉取单台服务器在指定时间窗口内的历史趋势数据
  Future<BeszelHistoryFetchResult> fetchSystemHistory({
    required String hubUrl,
    required String systemId,
    required BeszelTimeRange range,
  }) async {
    final Uri? baseUri = Uri.tryParse(hubUrl);
    if (baseUri == null || baseUri.host.isEmpty) {
      return BeszelHistoryFetchResult(
        status: BeszelFetchStatus.error,
        message: AppL10n.current.monitorInvalidHubUrl,
      );
    }

    final HttpClient client = HttpClient();
    client.connectionTimeout = timeout;

    try {
      final String cookieHeader = await _authRepository.buildCookieHeaderForUri(
        baseUri,
      );
      if (cookieHeader.isEmpty) {
        return BeszelHistoryFetchResult(
          status: BeszelFetchStatus.authRequired,
          message: AppL10n.current.monitorNeedLoginHistory,
        );
      }

      String? bearerToken = await _getOrExchangeBearerToken(
        client: client,
        baseUri: baseUri,
        cookieHeader: cookieHeader,
      );

      final String escapedId = systemId.replaceAll("'", '');
      final DateTime since = DateTime.now().toUtc().subtract(range.duration);
      final String sinceIso =
          '${since.year}-${since.month.toString().padLeft(2, '0')}-'
          '${since.day.toString().padLeft(2, '0')} '
          '${since.hour.toString().padLeft(2, '0')}:'
          '${since.minute.toString().padLeft(2, '0')}:'
          '${since.second.toString().padLeft(2, '0')}';

      final List<String> candidateFilters = <String>[
        "system='$escapedId' && type='${range.statsType}' && created>='$sinceIso'",
        "system='$escapedId' && type='${range.statsType}'",
        "system='$escapedId'",
      ];

      List<BeszelStatPoint> resolvedPoints = const <BeszelStatPoint>[];
      bool retriedAuth = false;
      for (int i = 0; i < candidateFilters.length; i += 1) {
        final String filter = candidateFilters[i];
        final Uri statsUri = baseUri
            .resolve('/api/collections/system_stats/records')
            .replace(
              queryParameters: <String, String>{
                'filter': filter,
                'sort': '-created',
                'perPage': '${range.maxPoints}',
              },
            );

        final HttpClientRequest request = await client
            .getUrl(statsUri)
            .timeout(timeout);
        request.followRedirects = false;
        request.headers.set(HttpHeaders.cookieHeader, cookieHeader);
        request.headers.set(HttpHeaders.acceptHeader, 'application/json');
        if (bearerToken != null && bearerToken.isNotEmpty) {
          request.headers.set(
            HttpHeaders.authorizationHeader,
            'Bearer $bearerToken',
          );
        }

        final HttpClientResponse response = await request.close().timeout(
          timeout,
        );
        final String body = await response
            .transform(utf8.decoder)
            .join()
            .timeout(timeout);

        if (response.statusCode == 302 ||
            response.statusCode == 401 ||
            response.statusCode == 403) {
          if (!retriedAuth && response.statusCode != 302) {
            retriedAuth = true;
            bearerToken = await _getOrExchangeBearerToken(
              client: client,
              baseUri: baseUri,
              cookieHeader: cookieHeader,
              forceRefresh: true,
            );
            if (bearerToken != null && bearerToken.isNotEmpty) {
              i -= 1;
              continue;
            }
          }

          invalidateTokenCache(hubUrl);
          return BeszelHistoryFetchResult(
            status: BeszelFetchStatus.authRequired,
            message: AppL10n.current.monitorSessionExpiredView,
          );
        }

        if (response.statusCode != 200) {
          return BeszelHistoryFetchResult(
            status: BeszelFetchStatus.error,
            message: AppL10n.current.monitorHistoryHttpFailed(
              response.statusCode,
            ),
          );
        }

        final List<BeszelStatPoint> parsed = parseSystemStatsJson(body);
        if (parsed.isNotEmpty) {
          resolvedPoints = parsed;
          break;
        }
      }

      List<BeszelContainerMetric> latestContainers =
          const <BeszelContainerMetric>[];
      for (int i = resolvedPoints.length - 1; i >= 0; i -= 1) {
        if (resolvedPoints[i].containers.isNotEmpty) {
          latestContainers = resolvedPoints[i].containers;
          break;
        }
      }

      return BeszelHistoryFetchResult(
        status: BeszelFetchStatus.success,
        points: resolvedPoints,
        latestContainers: latestContainers,
      );
    } on TimeoutException {
      return BeszelHistoryFetchResult(
        status: BeszelFetchStatus.error,
        message: AppL10n.current.monitorHistoryTimeout,
      );
    } catch (error) {
      AppLogger.warn(
        modulePath: 'data/repositories',
        className: 'BeszelRepository',
        methodName: 'fetchSystemHistory',
        message: 'Failed to fetch Beszel system history.',
        params: <String, Object?>{
          'systemId': systemId,
          'error': error.toString(),
        },
      );
      return BeszelHistoryFetchResult(
        status: BeszelFetchStatus.error,
        message: AppL10n.current.monitorHistoryFailed('$error'),
      );
    } finally {
      client.close(force: true);
    }
  }

  /// 拉取 Beszel Hub 汇总的全部服务器实时状态
  Future<BeszelFetchResult> fetchSystems(String hubUrl) async {
    final Uri? baseUri = Uri.tryParse(hubUrl);
    if (baseUri == null || baseUri.host.isEmpty) {
      return BeszelFetchResult(
        status: BeszelFetchStatus.error,
        fetchedAt: DateTime.now(),
        message: AppL10n.current.monitorInvalidHubUrl,
      );
    }

    final HttpClient client = HttpClient();
    client.connectionTimeout = timeout;

    try {
      final String cookieHeader = await _authRepository.buildCookieHeaderForUri(
        baseUri,
      );
      if (cookieHeader.isEmpty) {
        return BeszelFetchResult(
          status: BeszelFetchStatus.authRequired,
          fetchedAt: DateTime.now(),
          message: AppL10n.current.monitorNeedLoginRefresh,
        );
      }

      // 第一步：读取缓存或通过门户 Cookie 触发受信任认证头换取 PocketBase JWT
      String? bearerToken = await _getOrExchangeBearerToken(
        client: client,
        baseUri: baseUri,
        cookieHeader: cookieHeader,
      );

      // 第二步：携带门户 Cookie 与 PocketBase Bearer 令牌查询服务器列表（401/403 时刷新令牌重试一次）
      final Uri systemsUri = baseUri.resolve(
        '/api/collections/systems/records?perPage=50&sort=name',
      );
      HttpClientResponse? finalResponse;
      String body = '';
      for (int attempt = 0; attempt < 2; attempt += 1) {
        final HttpClientRequest request = await client
            .getUrl(systemsUri)
            .timeout(timeout);
        request.followRedirects = false;
        request.headers.set(HttpHeaders.cookieHeader, cookieHeader);
        request.headers.set(HttpHeaders.acceptHeader, 'application/json');
        if (bearerToken != null && bearerToken.isNotEmpty) {
          request.headers.set(
            HttpHeaders.authorizationHeader,
            'Bearer $bearerToken',
          );
        }

        final HttpClientResponse response = await request.close().timeout(
          timeout,
        );
        body = await response
            .transform(utf8.decoder)
            .join()
            .timeout(timeout);
        finalResponse = response;

        if ((response.statusCode == 401 || response.statusCode == 403) &&
            attempt == 0) {
          bearerToken = await _getOrExchangeBearerToken(
            client: client,
            baseUri: baseUri,
            cookieHeader: cookieHeader,
            forceRefresh: true,
          );
          if (bearerToken != null && bearerToken.isNotEmpty) {
            continue;
          }
        }
        break;
      }

      final int statusCode = finalResponse!.statusCode;
      if (statusCode == 302 || statusCode == 401 || statusCode == 403) {
        invalidateTokenCache(hubUrl);
        return BeszelFetchResult(
          status: BeszelFetchStatus.authRequired,
          fetchedAt: DateTime.now(),
          message: AppL10n.current.monitorSessionExpiredRefresh,
        );
      }

      if (statusCode != 200) {
        return BeszelFetchResult(
          status: BeszelFetchStatus.error,
          fetchedAt: DateTime.now(),
          message: AppL10n.current.monitorApiHttpError(statusCode),
        );
      }

      final List<BeszelSystem> systems = parseSystemsListJson(body);
      final DateTime now = DateTime.now();

      AppLogger.info(
        modulePath: 'data/repositories',
        className: 'BeszelRepository',
        methodName: 'fetchSystems',
        message: 'Fetched Beszel systems successfully.',
        params: <String, Object?>{'count': systems.length},
      );

      return BeszelFetchResult(
        status: BeszelFetchStatus.success,
        fetchedAt: now,
        systems: systems,
      );
    } on TimeoutException {
      return BeszelFetchResult(
        status: BeszelFetchStatus.error,
        fetchedAt: DateTime.now(),
        message: AppL10n.current.monitorRequestTimeout,
      );
    } catch (error) {
      AppLogger.warn(
        modulePath: 'data/repositories',
        className: 'BeszelRepository',
        methodName: 'fetchSystems',
        message: 'Failed to fetch Beszel systems.',
        params: <String, Object?>{'error': error.toString()},
      );
      return BeszelFetchResult(
        status: BeszelFetchStatus.error,
        fetchedAt: DateTime.now(),
        message: AppL10n.current.monitorFetchFailed('$error'),
      );
    } finally {
      client.close(force: true);
    }
  }

  /// 优先读取同 Origin 有效内存令牌缓存，缺失或强制刷新时向 Hub 重新换取
  Future<String?> _getOrExchangeBearerToken({
    required HttpClient client,
    required Uri baseUri,
    required String cookieHeader,
    bool forceRefresh = false,
  }) async {
    final String key = _originKey(baseUri);
    if (!forceRefresh) {
      final _CachedBearerToken? cached = _bearerTokenCache[key];
      if (cached != null && DateTime.now().isBefore(cached.expiresAt)) {
        return cached.token;
      }
    } else {
      _bearerTokenCache.remove(key);
    }

    final String? exchanged = await _exchangeTrustedHeaderToken(
      client: client,
      baseUri: baseUri,
      cookieHeader: cookieHeader,
    );
    if (exchanged != null && exchanged.isNotEmpty) {
      _bearerTokenCache[key] = _CachedBearerToken(
        token: exchanged,
        expiresAt: _resolveTokenExpiry(exchanged),
      );
    }

    return exchanged;
  }

  /// 生成按协议、主机与端口区分的 Origin 缓存键
  static String _originKey(Uri uri) {
    final int port = uri.hasPort
        ? uri.port
        : (uri.scheme.toLowerCase() == 'https' ? 443 : 80);
    return '${uri.scheme.toLowerCase()}://${uri.host.toLowerCase()}:$port';
  }

  /// 解析 JWT `exp` 声明并提前 60 秒作为缓存失效时间，无法解析时默认缓存 5 分钟
  static DateTime _resolveTokenExpiry(String token) {
    final DateTime fallback = DateTime.now().add(const Duration(minutes: 5));
    final List<String> segments = token.split('.');
    if (segments.length < 2) {
      return fallback;
    }

    try {
      final String normalized = base64Url.normalize(segments[1]);
      final Object? decoded = jsonDecode(utf8.decode(base64Url.decode(normalized)));
      if (decoded is Map<String, dynamic> && decoded['exp'] is num) {
        final int expSeconds = (decoded['exp'] as num).toInt();
        final DateTime expTime = DateTime.fromMillisecondsSinceEpoch(
          expSeconds * 1000,
          isUtc: true,
        ).toLocal();
        final DateTime safeExpiry = expTime.subtract(
          const Duration(seconds: 60),
        );
        if (safeExpiry.isAfter(DateTime.now())) {
          return safeExpiry;
        }
      }
    } catch (_) {
      // 非标准 JWT 格式时回退默认 5 分钟缓存有效期
    }

    return fallback;
  }

  /// 通过 Nginx 注入的 Remote-Email 头向 Beszel 换取 PocketBase 访问令牌
  Future<String?> _exchangeTrustedHeaderToken({
    required HttpClient client,
    required Uri baseUri,
    required String cookieHeader,
  }) async {
    // 尝试 Beszel Trusted Header 认证入口（兼容不同版本的 auth-refresh / trusted auth 路由）
    final List<String> candidatePaths = <String>[
      '/api/collections/users/auth-refresh',
      '/api/beszel/auth-trusted-header',
    ];

    for (final String path in candidatePaths) {
      try {
        final Uri uri = baseUri.resolve(path);
        final HttpClientRequest req = await client
            .postUrl(uri)
            .timeout(timeout);
        req.followRedirects = false;
        req.headers.set(HttpHeaders.cookieHeader, cookieHeader);
        req.headers.set(HttpHeaders.acceptHeader, 'application/json');
        final HttpClientResponse res = await req.close().timeout(timeout);
        final String body = await res
            .transform(utf8.decoder)
            .join()
            .timeout(timeout);

        if (res.statusCode == 200) {
          final Object? decoded = jsonDecode(body);
          if (decoded is Map<String, dynamic>) {
            final Object? token = decoded['token'];
            if (token is String && token.isNotEmpty) {
              return token;
            }
          }
        }
      } catch (_) {
        // 单个探测端点失败时继续尝试下一个候选路径
      }
    }

    return null;
  }
}
