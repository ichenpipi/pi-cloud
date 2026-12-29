import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../core/logging/app_logger.dart';

/// Beszel 实时流连接所需的认证凭据快照
class BeszelRealtimeAuth {
  /// 构造实时流认证快照
  const BeszelRealtimeAuth({
    required this.baseUri,
    required this.cookieHeader,
    this.bearerToken,
  });

  /// Beszel Hub 根地址
  final Uri baseUri;

  /// 同域门户会话 Cookie 头
  final String cookieHeader;

  /// 通过受信任认证头换取的 PocketBase JWT 令牌
  final String? bearerToken;
}

/// 单条 Server-Sent Events（SSE）解析事件
class BeszelSseEvent {
  /// 构造 SSE 事件对象
  const BeszelSseEvent({
    required this.event,
    required this.data,
    this.id = '',
  });

  /// 事件标识（来自 `id:` 字段）
  final String id;

  /// 事件名称（来自 `event:` 字段，默认 `message`）
  final String event;

  /// 事件载荷文本（来自一个或多个 `data:` 字段换行拼接）
  final String data;
}

/// 流式 W3C Server-Sent Events（SSE）协议解析器
///
/// 支持任意 UTF-8 分块边界、`\r\n` 与 `\n` 换行、多行 `data:` 拼接及 `:` 心跳注释识别。
class BeszelSseParser {
  /// 构造 SSE 协议解析器
  BeszelSseParser({required this.onEvent, this.onActivity});

  /// 完整事件到达回调
  final void Function(BeszelSseEvent event) onEvent;

  /// 收到任意有效行或心跳注释时的活跃通知回调
  final void Function()? onActivity;

  /// 跨分块尚未遇到换行符的半行残留缓冲
  String _pendingLine = '';

  /// 当前事件的 `id` 字段缓冲
  String _eventId = '';

  /// 当前事件的 `event` 字段缓冲
  String _eventType = 'message';

  /// 当前事件的 `data` 行集合
  final List<String> _dataLines = <String>[];

  /// 喂入一段 UTF-8 文本分块并实时派发其中已完整的 SSE 事件
  void addChunk(String chunk) {
    if (chunk.isEmpty) {
      return;
    }

    // 拼接残留半行并逐行切分处理
    final String combined = '$_pendingLine$chunk';
    int lineStart = 0;
    for (int i = 0; i < combined.length; i += 1) {
      if (combined.codeUnitAt(i) == 0x0A) {
        String line = combined.substring(lineStart, i);
        if (line.endsWith('\r')) {
          line = line.substring(0, line.length - 1);
        }
        _processLine(line);
        lineStart = i + 1;
      }
    }

    _pendingLine = combined.substring(lineStart);
  }

  /// 冲洗残留缓冲并在存在未派发数据时触发一次事件派发
  void flush() {
    if (_pendingLine.isNotEmpty) {
      String line = _pendingLine;
      if (line.endsWith('\r')) {
        line = line.substring(0, line.length - 1);
      }
      _pendingLine = '';
      _processLine(line);
    }

    _dispatchIfReady();
  }

  /// 重置解析器全部内部缓冲状态
  void reset() {
    _pendingLine = '';
    _eventId = '';
    _eventType = 'message';
    _dataLines.clear();
  }

  /// 解析单行 SSE 协议文本
  void _processLine(String line) {
    // 空行标志当前事件结束并派发
    if (line.isEmpty) {
      _dispatchIfReady();
      return;
    }

    // 冒号起始行为心跳注释，刷新活跃状态后忽略内容
    onActivity?.call();
    if (line.startsWith(':')) {
      return;
    }

    // 拆分字段名与字段值（按规范剥离紧随冒号的单个前导空格）
    final int colonIndex = line.indexOf(':');
    final String field;
    String value;
    if (colonIndex < 0) {
      field = line;
      value = '';
    } else {
      field = line.substring(0, colonIndex);
      value = line.substring(colonIndex + 1);
      if (value.startsWith(' ')) {
        value = value.substring(1);
      }
    }

    // 按字段类型更新当前事件缓冲
    if (field == 'event') {
      _eventType = value.isEmpty ? 'message' : value;
    } else if (field == 'data') {
      _dataLines.add(value);
    } else if (field == 'id') {
      _eventId = value;
    }
  }

  /// 在已收集到至少一行 `data` 时向上层派发事件并清空缓冲
  void _dispatchIfReady() {
    if (_dataLines.isEmpty) {
      _eventId = '';
      _eventType = 'message';
      return;
    }

    final BeszelSseEvent event = BeszelSseEvent(
      id: _eventId,
      event: _eventType,
      data: _dataLines.join('\n'),
    );
    _eventId = '';
    _eventType = 'message';
    _dataLines.clear();
    onEvent(event);
  }
}

/// Beszel PocketBase `/api/realtime` 单连接多主题 SSE 实时流客户端
///
/// 负责维护单条 SSE 长连接、`PB_CONNECT` 握手、同连接 `POST /api/realtime` 订阅热切换、
/// 404 目标剔除降级、401/403 令牌刷新重试、静默看门狗与指数退避重连。
class BeszelRealtimeClient {
  /// 构造 Beszel 实时流客户端
  BeszelRealtimeClient({
    required this._authResolver,
    required this._onEvent,
    required this._onConnectionChanged,
    required this._onAuthRequired,
    required this._onSubscriptionRejected,
    this.connectTimeout = const Duration(seconds: 8),
  });

  /// PocketBase `systems` 集合全量变更订阅主题
  static const String systemsWildcardTopic = 'systems/*';

  /// 实时指标流订阅前缀
  static const String realtimeMetricsPrefix = 'rt_metrics';

  /// 断线重连指数退避间隔序列
  static const List<Duration> _reconnectBackoffs = <Duration>[
    Duration(milliseconds: 300),
    Duration(seconds: 1),
    Duration(seconds: 2),
    Duration(seconds: 5),
  ];

  /// 含秒级 `rt_metrics` 主题时的静默断流检测超时
  static const Duration _realtimeWatchdogTimeout = Duration(seconds: 12);

  /// 仅订阅低频 `systems/*` 时的静默断流检测超时
  static const Duration _systemsOnlyWatchdogTimeout = Duration(seconds: 180);

  /// 构造与 Beszel 官方前端一致的 `rt_metrics` 订阅主题字符串
  static String buildRealtimeMetricsTopic(String systemId) {
    final String optionsJson = jsonEncode(<String, Object>{
      'query': <String, String>{'system': systemId},
    });
    return '$realtimeMetricsPrefix?options=${Uri.encodeComponent(optionsJson)}';
  }

  /// 从 SSE 事件名中提取 `rt_metrics` 对应的服务器 ID（非实时指标事件返回 `null`）
  static String? extractRealtimeMetricsSystemId(String eventName) {
    if (eventName != realtimeMetricsPrefix &&
        !eventName.startsWith('$realtimeMetricsPrefix?')) {
      return null;
    }

    // 解析查询参数中的 options JSON 并读取 query.system
    final Uri? parsedUri = Uri.tryParse(eventName);
    final String? rawOptions = parsedUri?.queryParameters['options'];
    if (rawOptions == null || rawOptions.isEmpty) {
      return null;
    }

    try {
      final Object? decoded = jsonDecode(rawOptions);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }

      final Object? rawQuery = decoded['query'];
      if (rawQuery is! Map<String, dynamic>) {
        return null;
      }

      final Object? systemId = rawQuery['system'];
      if (systemId is String && systemId.isNotEmpty) {
        return systemId;
      }
    } catch (_) {
      return null;
    }

    return null;
  }

  /// 认证凭据解析回调
  final Future<BeszelRealtimeAuth?> Function({bool forceRefreshToken})
  _authResolver;

  /// SSE 事件到达回调
  final void Function(BeszelSseEvent event) _onEvent;

  /// 实时连接就绪状态变更回调
  final void Function(bool connected) _onConnectionChanged;

  /// 鉴权失效回调
  final void Function() _onAuthRequired;

  /// 批量订阅遭 Hub 返回 404 拒绝时的回调（用于触发快照刷新）
  final void Function() _onSubscriptionRejected;

  /// 连接与订阅提交超时
  final Duration connectTimeout;

  /// 当前期望订阅的主题集合
  Set<String> _desiredTopics = const <String>{};

  /// 是否已释放
  bool _disposed = false;

  /// 当前是否已完成握手并成功提交订阅
  bool _connected = false;

  /// 连接代次号，用于隔离过期的异步流与重试回调
  int _connectionGeneration = 0;

  /// 连续重连次数计数
  int _reconnectAttempt = 0;

  /// 当前 PocketBase SSE 分配的客户端标识
  String? _clientId;

  /// 当前连接使用的认证快照
  BeszelRealtimeAuth? _currentAuth;

  /// 承载 SSE 长连接的 HTTP 客户端
  HttpClient? _streamClient;

  /// 当前 SSE 文本流订阅句柄
  StreamSubscription<String>? _streamSubscription;

  /// 断线退避重连定时器
  Timer? _reconnectTimer;

  /// 静默无数据看门狗定时器
  Timer? _watchdogTimer;

  /// 串行化订阅提交请求的 Future 链，防止并发热切换乱序
  Future<void> _subscriptionChain = Future<void>.value();

  /// 当前连接周期内是否已通知过 404 订阅拒绝，避免重复触发快照刷新
  bool _rejectedNotifiedInCycle = false;

  /// 当前连接是否处于已就绪状态
  bool get isConnected => _connected;

  /// 更新目标订阅主题集合（空集合时立即关闭连接，已连接时原地热切换订阅）
  void updateTopics(Set<String> topics) {
    if (_disposed) {
      return;
    }

    // 主题集合未变化且连接或重连已处于活跃态时直接跳过
    if (_setEquals(_desiredTopics, topics)) {
      if (topics.isNotEmpty &&
          _streamClient == null &&
          _reconnectTimer == null) {
        unawaited(_connect());
      }
      return;
    }

    _desiredTopics = Set<String>.unmodifiable(topics);
    if (_desiredTopics.isEmpty) {
      _disconnect(resetBackoff: true);
      return;
    }

    // 已有活跃握手连接时直接复用通道热切换订阅集，否则启动新连接
    if (_clientId != null && _streamSubscription != null) {
      _rejectedNotifiedInCycle = false;
      _resetWatchdog(_connectionGeneration);
      final int activeGeneration = _connectionGeneration;
      _subscriptionChain = _subscriptionChain.then(
        (_) => _submitSubscriptions(generation: activeGeneration),
      );
    } else if (_streamClient == null && _reconnectTimer == null) {
      unawaited(_connect());
    }
  }

  /// 在存在目标主题时强制断开并立即重建 SSE 连接
  void reconnect() {
    if (_disposed || _desiredTopics.isEmpty) {
      return;
    }

    _disconnect(resetBackoff: true);
    unawaited(_connect());
  }

  /// 彻底释放客户端连接与全部定时器
  void dispose() {
    if (_disposed) {
      return;
    }

    _disposed = true;
    _desiredTopics = const <String>{};
    _disconnect(resetBackoff: true);
  }

  /// 启动一轮新的 `/api/realtime` SSE 连接与握手流程
  Future<void> _connect() async {
    if (_disposed || _desiredTopics.isEmpty) {
      return;
    }

    // 推进连接代次并清理前序定时器
    final int generation = ++_connectionGeneration;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _watchdogTimer?.cancel();
    _watchdogTimer = null;

    // 获取当前门户 Cookie 与 PocketBase Bearer Token
    final BeszelRealtimeAuth? auth = await _authResolver(
      forceRefreshToken: false,
    );
    if (_disposed ||
        generation != _connectionGeneration ||
        _desiredTopics.isEmpty) {
      return;
    }

    if (auth == null || auth.cookieHeader.isEmpty) {
      _setConnected(false);
      _onAuthRequired();
      return;
    }

    // 建立 GET /api/realtime 长连接请求
    final HttpClient client = HttpClient();
    client.connectionTimeout = connectTimeout;
    _streamClient = client;
    _currentAuth = auth;
    _clientId = null;
    _rejectedNotifiedInCycle = false;

    try {
      final Uri realtimeUri = auth.baseUri.resolve('/api/realtime');
      final HttpClientRequest request = await client
          .getUrl(realtimeUri)
          .timeout(connectTimeout);
      request.followRedirects = false;
      request.headers.set(HttpHeaders.acceptHeader, 'text/event-stream');
      request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
      request.headers.set(HttpHeaders.cookieHeader, auth.cookieHeader);
      if (auth.bearerToken != null && auth.bearerToken!.isNotEmpty) {
        request.headers.set(
          HttpHeaders.authorizationHeader,
          'Bearer ${auth.bearerToken}',
        );
      }

      final HttpClientResponse response = await request.close().timeout(
        connectTimeout,
      );
      if (_disposed ||
          generation != _connectionGeneration ||
          _desiredTopics.isEmpty) {
        client.close(force: true);
        return;
      }

      if (response.statusCode == 302 ||
          response.statusCode == 401 ||
          response.statusCode == 403) {
        AppLogger.warn(
          modulePath: 'data/network',
          className: 'BeszelRealtimeClient',
          methodName: '_connect',
          message: 'Realtime SSE stream rejected due to authentication.',
          params: <String, Object?>{'statusCode': response.statusCode},
        );
        _disconnect(resetBackoff: true);
        _onAuthRequired();
        return;
      }

      if (response.statusCode != 200) {
        AppLogger.warn(
          modulePath: 'data/network',
          className: 'BeszelRealtimeClient',
          methodName: '_connect',
          message: 'Realtime SSE stream returned non-200 status.',
          params: <String, Object?>{'statusCode': response.statusCode},
        );
        _handleTransportFailure(generation);
        return;
      }

      // 挂载流式 SSE 解析器并监听事件与断流回调
      _resetWatchdog(generation);
      final BeszelSseParser parser = BeszelSseParser(
        onActivity: () {
          if (generation == _connectionGeneration) {
            _resetWatchdog(generation);
          }
        },
        onEvent: (BeszelSseEvent event) {
          if (_disposed || generation != _connectionGeneration) {
            return;
          }

          _handleSseEvent(event, generation);
        },
      );

      _streamSubscription = response
          .transform(utf8.decoder)
          .listen(
            (String chunk) {
              if (_disposed || generation != _connectionGeneration) {
                return;
              }

              parser.addChunk(chunk);
            },
            onError: (Object error) {
              if (_disposed || generation != _connectionGeneration) {
                return;
              }

              AppLogger.warn(
                modulePath: 'data/network',
                className: 'BeszelRealtimeClient',
                methodName: '_connect',
                message: 'Realtime SSE stream errored.',
                params: <String, Object?>{'error': error.toString()},
              );
              _handleTransportFailure(generation);
            },
            onDone: () {
              if (_disposed || generation != _connectionGeneration) {
                return;
              }

              parser.flush();
              _handleTransportFailure(generation);
            },
            cancelOnError: true,
          );
    } catch (error) {
      if (_disposed || generation != _connectionGeneration) {
        client.close(force: true);
        return;
      }

      AppLogger.warn(
        modulePath: 'data/network',
        className: 'BeszelRealtimeClient',
        methodName: '_connect',
        message: 'Failed to open realtime SSE stream.',
        params: <String, Object?>{'error': error.toString()},
      );
      _handleTransportFailure(generation);
    }
  }

  /// 处理单条已解析的 SSE 事件
  void _handleSseEvent(BeszelSseEvent event, int generation) {
    // 处理 PocketBase 初始握手事件并立即提交当前主题集合
    if (event.event == 'PB_CONNECT') {
      try {
        final Object? decoded = jsonDecode(event.data);
        if (decoded is Map<String, dynamic>) {
          final Object? rawClientId = decoded['clientId'];
          if (rawClientId is String && rawClientId.isNotEmpty) {
            _clientId = rawClientId;
            _reconnectAttempt = 0;
            _subscriptionChain = _subscriptionChain.then(
              (_) => _submitSubscriptions(generation: generation),
            );
            return;
          }
        }
      } catch (_) {
        // 握手载荷损坏时触发重建连接
      }

      _handleTransportFailure(generation);
      return;
    }

    _onEvent(event);
  }

  /// 通过 `POST /api/realtime` 为当前 `clientId` 提交或更新订阅列表
  Future<void> _submitSubscriptions({
    required int generation,
    bool retriedWithFreshToken = false,
  }) async {
    final String? clientId = _clientId;
    final BeszelRealtimeAuth? auth = _currentAuth;
    if (_disposed ||
        generation != _connectionGeneration ||
        clientId == null ||
        auth == null ||
        _desiredTopics.isEmpty) {
      return;
    }

    final List<String> topicsList = _desiredTopics.toList(growable: false);
    final int? statusCode = await _postSubscriptionPayload(
      auth: auth,
      clientId: clientId,
      subscriptions: topicsList,
    );
    if (_disposed || generation != _connectionGeneration) {
      return;
    }

    // 订阅提交成功，标记已连接并重置看门狗
    if (statusCode != null && statusCode >= 200 && statusCode < 300) {
      if (!_connected) {
        AppLogger.info(
          modulePath: 'data/network',
          className: 'BeszelRealtimeClient',
          methodName: '_submitSubscriptions',
          message: 'Subscribed to Beszel realtime topics.',
          params: <String, Object?>{'topicCount': topicsList.length},
        );
      }
      _setConnected(true);
      _resetWatchdog(generation);
      return;
    }

    // 遇到 302/401/403 时强制刷新一次令牌重试，仍失败则通知重新登录
    if (statusCode == 302 || statusCode == 401 || statusCode == 403) {
      if (!retriedWithFreshToken) {
        final BeszelRealtimeAuth? refreshed = await _authResolver(
          forceRefreshToken: true,
        );
        if (_disposed || generation != _connectionGeneration) {
          return;
        }

        if (refreshed != null && refreshed.cookieHeader.isNotEmpty) {
          _currentAuth = refreshed;
          await _submitSubscriptions(
            generation: generation,
            retriedWithFreshToken: true,
          );
          return;
        }
      }

      AppLogger.warn(
        modulePath: 'data/network',
        className: 'BeszelRealtimeClient',
        methodName: '_submitSubscriptions',
        message: 'Realtime subscription rejected due to authentication.',
        params: <String, Object?>{'statusCode': statusCode},
      );
      _disconnect(resetBackoff: true);
      _onAuthRequired();
      return;
    }

    // 批量订阅含 rt_metrics 返回 404 时降级保留 systems/* 并通知上层刷新快照
    final bool hasRealtimeMetrics = topicsList.any(
      (String topic) => topic.startsWith(realtimeMetricsPrefix),
    );
    if (statusCode == 404 &&
        hasRealtimeMetrics &&
        topicsList.contains(systemsWildcardTopic)) {
      final int? fallbackCode = await _postSubscriptionPayload(
        auth: auth,
        clientId: clientId,
        subscriptions: const <String>[systemsWildcardTopic],
      );
      if (_disposed || generation != _connectionGeneration) {
        return;
      }

      if (fallbackCode != null && fallbackCode >= 200 && fallbackCode < 300) {
        _setConnected(true);
        _resetWatchdog(generation);
        if (!_rejectedNotifiedInCycle) {
          _rejectedNotifiedInCycle = true;
          _onSubscriptionRejected();
        }
        return;
      }
    }

    AppLogger.warn(
      modulePath: 'data/network',
      className: 'BeszelRealtimeClient',
      methodName: '_submitSubscriptions',
      message: 'Failed to submit Beszel realtime subscriptions.',
      params: <String, Object?>{'statusCode': statusCode},
    );
    _handleTransportFailure(generation);
  }

  /// 执行一次 `POST /api/realtime` 订阅请求并返回 HTTP 状态码（网络异常返回 `null`）
  Future<int?> _postSubscriptionPayload({
    required BeszelRealtimeAuth auth,
    required String clientId,
    required List<String> subscriptions,
  }) async {
    final HttpClient postClient = HttpClient();
    postClient.connectionTimeout = connectTimeout;

    try {
      final Uri uri = auth.baseUri.resolve('/api/realtime');
      final HttpClientRequest req = await postClient
          .postUrl(uri)
          .timeout(connectTimeout);
      req.followRedirects = false;
      req.headers.set(HttpHeaders.cookieHeader, auth.cookieHeader);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      req.headers.contentType = ContentType.json;
      if (auth.bearerToken != null && auth.bearerToken!.isNotEmpty) {
        req.headers.set(
          HttpHeaders.authorizationHeader,
          'Bearer ${auth.bearerToken}',
        );
      }

      req.write(
        jsonEncode(<String, Object>{
          'clientId': clientId,
          'subscriptions': subscriptions,
        }),
      );
      final HttpClientResponse res = await req.close().timeout(connectTimeout);
      await res.drain<void>().timeout(connectTimeout);
      return res.statusCode;
    } catch (_) {
      return null;
    } finally {
      postClient.close(force: true);
    }
  }

  /// 重置静默断流看门狗定时器（依据是否包含秒级 `rt_metrics` 选择超时阈值）
  void _resetWatchdog(int generation) {
    _watchdogTimer?.cancel();
    if (_disposed || _desiredTopics.isEmpty) {
      return;
    }

    final bool hasRealtimeMetrics = _desiredTopics.any(
      (String topic) => topic.startsWith(realtimeMetricsPrefix),
    );
    final Duration timeout = hasRealtimeMetrics
        ? _realtimeWatchdogTimeout
        : _systemsOnlyWatchdogTimeout;
    _watchdogTimer = Timer(timeout, () {
      if (_disposed || generation != _connectionGeneration) {
        return;
      }

      AppLogger.warn(
        modulePath: 'data/network',
        className: 'BeszelRealtimeClient',
        methodName: '_resetWatchdog',
        message: 'Realtime SSE stream timed out without activity.',
        params: <String, Object?>{'timeoutSeconds': timeout.inSeconds},
      );
      _handleTransportFailure(generation);
    });
  }

  /// 在传输失败或断流后清理当前连接并按指数退避安排重连
  void _handleTransportFailure(int generation) {
    if (_disposed || generation != _connectionGeneration) {
      return;
    }

    _disconnect(resetBackoff: false);
    if (_desiredTopics.isEmpty) {
      return;
    }

    final int backoffIndex = _reconnectAttempt < _reconnectBackoffs.length
        ? _reconnectAttempt
        : _reconnectBackoffs.length - 1;
    final Duration delay = _reconnectBackoffs[backoffIndex];
    _reconnectAttempt += 1;

    _reconnectTimer = Timer(delay, () {
      _reconnectTimer = null;
      if (!_disposed && _desiredTopics.isNotEmpty) {
        unawaited(_connect());
      }
    });
  }

  /// 立即关闭当前 SSE 流与定时器，并按需清零重连退避计数
  void _disconnect({required bool resetBackoff}) {
    _connectionGeneration += 1;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _watchdogTimer?.cancel();
    _watchdogTimer = null;

    final StreamSubscription<String>? sub = _streamSubscription;
    _streamSubscription = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }

    final HttpClient? client = _streamClient;
    _streamClient = null;
    if (client != null) {
      client.close(force: true);
    }

    _clientId = null;
    _currentAuth = null;
    _rejectedNotifiedInCycle = false;
    if (resetBackoff) {
      _reconnectAttempt = 0;
    }
    _setConnected(false);
  }

  /// 更新连接就绪状态并在变化时回调通知上层
  void _setConnected(bool next) {
    if (_connected == next) {
      return;
    }

    _connected = next;
    if (!_disposed) {
      _onConnectionChanged(next);
    }
  }

  /// 判断两个字符串集合是否包含完全相同的元素
  static bool _setEquals(Set<String> a, Set<String> b) {
    if (a.length != b.length) {
      return false;
    }

    for (final String item in a) {
      if (!b.contains(item)) {
        return false;
      }
    }

    return true;
  }
}
