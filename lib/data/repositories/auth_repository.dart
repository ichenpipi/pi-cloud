import 'dart:async';
import 'dart:convert';
import 'dart:io' as io;

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/logging/app_logger.dart';
import '../../core/utils/public_suffix_utils.dart';
import '../models/auth_session_state.dart';

/// 保存在系统 Keystore 中的登录门户加密凭据
class SavedAutheliaCredential {
  /// 构造凭据对象
  const SavedAutheliaCredential({
    required this.username,
    required this.password,
    this.keepMeLoggedIn = true,
  });

  /// 从 JSON 映射表反序列化凭据
  factory SavedAutheliaCredential.fromJson(Map<String, dynamic> json) {
    return SavedAutheliaCredential(
      username: (json['username'] as String?) ?? '',
      password: (json['password'] as String?) ?? '',
      keepMeLoggedIn: (json['keepMeLoggedIn'] as bool?) ?? true,
    );
  }

  /// Authelia 登录用户名
  final String username;

  /// Authelia 登录密码（仅保存在 Keystore 加密存储，不写入普通 JSON 与日志）
  final String password;

  /// 是否请求“记住登录”长会话
  final bool keepMeLoggedIn;

  /// 序列化为 JSON 映射表
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'username': username,
      'password': password,
      'keepMeLoggedIn': keepMeLoggedIn,
    };
  }
}

/// Authelia 原生登录结果
class AutheliaLoginResult {
  /// 构造原生登录结果
  const AutheliaLoginResult({
    required this.success,
    required this.message,
    this.injectedCookieCount = 0,
  });

  /// 是否登录并成功注入会话 Cookie
  final bool success;

  /// 结果说明或错误提示
  final String message;

  /// 写入 WebView CookieManager 的 Cookie 条数
  final int injectedCookieCount;
}

/// 登录门户会话查询、原生登录与凭据管理仓库
///
/// 复用全局 Android WebView `CookieManager` 中的域内 Cookie，
/// 调用 Authelia `/api/state`、`/api/firstfactor` 与 `/api/logout` 接口完成会话全生命周期管理。
class AuthRepository {
  /// 构造认证仓库
  AuthRepository({
    this.timeout = const Duration(seconds: 8),
    FlutterSecureStorage? secureStorage,
  }) : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  /// 单次会话请求超时时间
  final Duration timeout;

  /// 系统安全存储（Android Keystore 加密）
  final FlutterSecureStorage _secureStorage;

  /// 解析 Authelia 错误响应正文中的可读提示
  static String extractErrorMessage({
    required int statusCode,
    required String body,
  }) {
    try {
      final Object? decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final Object? rawMessage = decoded['message'];
        if (rawMessage is String && rawMessage.trim().isNotEmpty) {
          return rawMessage.trim();
        }
      }
    } catch (_) {
      // 非 JSON 错误体直接回退到状态码文案
    }

    if (statusCode == 401 || statusCode == 403) {
      return AppL10n.current.authInvalidCredentials;
    }

    if (statusCode == 429) {
      return AppL10n.current.authRateLimited;
    }

    return AppL10n.current.authHttpFailed(statusCode);
  }

  /// 从 WebView CookieManager 读取目标 URL 对应的 Cookie 请求头
  Future<String> buildCookieHeaderForUri(Uri uri) async {
    try {
      final List<Cookie> cookies = await CookieManager.instance().getCookies(
        url: WebUri.uri(uri),
      );
      if (cookies.isEmpty) {
        return '';
      }

      return cookies
          .map((Cookie item) => '${item.name}=${item.value}')
          .join('; ');
    } catch (error) {
      AppLogger.warn(
        modulePath: 'data/repositories',
        className: 'AuthRepository',
        methodName: 'buildCookieHeaderForUri',
        message: 'Failed to read cookies from WebView CookieManager.',
        params: <String, Object?>{'host': uri.host, 'error': error.toString()},
      );
      return '';
    }
  }

  /// 读取指定认证门户保存在 Keystore 的凭据
  Future<SavedAutheliaCredential?> readSavedCredential(String portalUrl) async {
    final String? key = _credentialStorageKey(portalUrl);
    if (key == null) {
      return null;
    }

    try {
      final String? raw = await _secureStorage.read(key: key);
      if (raw == null || raw.trim().isEmpty) {
        return null;
      }

      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }

      return SavedAutheliaCredential.fromJson(decoded);
    } catch (error) {
      AppLogger.warn(
        modulePath: 'data/repositories',
        className: 'AuthRepository',
        methodName: 'readSavedCredential',
        message: 'Failed to read saved credential from secure storage.',
        params: <String, Object?>{'error': error.toString()},
      );
      return null;
    }
  }

  /// 将指定门户的登录凭据加密保存至 Keystore
  Future<void> saveCredential({
    required String portalUrl,
    required SavedAutheliaCredential credential,
  }) async {
    final String? key = _credentialStorageKey(portalUrl);
    if (key == null) {
      return;
    }

    await _secureStorage
        .write(key: key, value: jsonEncode(credential.toJson()))
        .timeout(const Duration(seconds: 5));
    AppLogger.info(
      modulePath: 'data/repositories',
      className: 'AuthRepository',
      methodName: 'saveCredential',
      message: 'Saved Authelia credential into secure storage.',
      params: <String, Object?>{'key': key},
    );
  }

  /// 删除指定认证门户保存在 Keystore 的凭据
  Future<void> deleteSavedCredential(String portalUrl) async {
    final String? key = _credentialStorageKey(portalUrl);
    if (key == null) {
      return;
    }

    await _secureStorage.delete(key: key);
    AppLogger.info(
      modulePath: 'data/repositories',
      className: 'AuthRepository',
      methodName: 'deleteSavedCredential',
      message: 'Deleted Authelia credential from secure storage.',
      params: <String, Object?>{'key': key},
    );
  }

  /// 通过 Authelia 原生 `/api/firstfactor` 接口登录并将返回的会话 Cookie 注入 WebView
  Future<AutheliaLoginResult> loginFirstFactor({
    required String portalUrl,
    required String username,
    required String password,
    bool keepMeLoggedIn = true,
  }) async {
    final Uri? baseUri = Uri.tryParse(portalUrl);
    if (baseUri == null || baseUri.host.isEmpty) {
      return AutheliaLoginResult(
        success: false,
        message: AppL10n.current.authPortalUrlInvalid,
      );
    }

    final Uri loginUri = baseUri.resolve('/api/firstfactor');
    // 门户登录经反向代理与 Argon2 口令校验耗时高于普通探测，单独给 15 秒超时余量
    final Duration loginTimeout = timeout < const Duration(seconds: 15)
        ? const Duration(seconds: 15)
        : timeout;
    final io.HttpClient client = io.HttpClient();
    client.connectionTimeout = loginTimeout;
    String stage = 'connect';

    try {
      final io.HttpClientRequest request = await client
          .postUrl(loginUri)
          .timeout(loginTimeout);
      request.followRedirects = false;
      request.headers.set(
        io.HttpHeaders.contentTypeHeader,
        'application/json; charset=utf-8',
      );
      request.headers.set(io.HttpHeaders.acceptHeader, 'application/json');
      request.headers.set('Origin', '${baseUri.scheme}://${baseUri.host}');

      final String payload = jsonEncode(<String, Object>{
        'username': username.trim(),
        'password': password,
        'keepMeLoggedIn': keepMeLoggedIn,
      });
      final List<int> payloadBytes = utf8.encode(payload);
      request.contentLength = payloadBytes.length;
      request.add(payloadBytes);

      stage = 'response';
      final io.HttpClientResponse response = await request.close().timeout(
        loginTimeout,
      );
      stage = 'body';
      final String body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(loginTimeout);

      AppLogger.info(
        modulePath: 'data/repositories',
        className: 'AuthRepository',
        methodName: 'loginFirstFactor',
        message: 'Received Authelia firstfactor HTTP response.',
        params: <String, Object?>{
          'host': baseUri.host,
          'status': response.statusCode,
          'cookieCount': response.cookies.length,
        },
      );

      if (response.statusCode != 200) {
        final String errMsg = extractErrorMessage(
          statusCode: response.statusCode,
          body: body,
        );
        AppLogger.warn(
          modulePath: 'data/repositories',
          className: 'AuthRepository',
          methodName: 'loginFirstFactor',
          message: 'Authelia firstfactor login rejected.',
          params: <String, Object?>{
            'host': baseUri.host,
            'status': response.statusCode,
          },
        );
        return AutheliaLoginResult(success: false, message: errMsg);
      }

      // 将服务端下发的所有 Set-Cookie 写入 WebView CookieManager 并刷盘
      final List<io.Cookie> returnedCookies = response.cookies;
      if (returnedCookies.isEmpty) {
        return AutheliaLoginResult(
          success: false,
          message: AppL10n.current.authMissingCookie,
        );
      }

      final CookieManager cookieManager = CookieManager.instance();
      int injected = 0;
      for (final io.Cookie item in returnedCookies) {
        final String? cookieDomain =
            (item.domain != null && item.domain!.isNotEmpty)
            ? item.domain!
            : resolveFallbackCookieDomain(baseUri.host);
        final WebUri cookieUrl = WebUri.uri(baseUri);

        int? expiresMillis;
        if (item.expires != null) {
          expiresMillis = item.expires!.millisecondsSinceEpoch;
        } else if (item.maxAge != null) {
          expiresMillis = DateTime.now()
              .add(Duration(seconds: item.maxAge!))
              .millisecondsSinceEpoch;
        }

        stage = 'set_cookie';
        await cookieManager
            .setCookie(
              url: cookieUrl,
              name: item.name,
              value: item.value,
              domain: cookieDomain,
              path: (item.path != null && item.path!.isNotEmpty)
                  ? item.path!
                  : '/',
              expiresDate: expiresMillis,
              maxAge: item.maxAge,
              isSecure: item.secure,
              isHttpOnly: item.httpOnly,
              sameSite: HTTPCookieSameSitePolicy.LAX,
            )
            .timeout(const Duration(seconds: 5));
        injected += 1;
      }

      // Android 侧 flutter_inappwebview 的 setCookie 已内部执行原生 flush；
      // 显式调用 cookieManager.flush() 会因插件未回调 MethodChannel.Result 而永久挂起。
      AppLogger.info(
        modulePath: 'data/repositories',
        className: 'AuthRepository',
        methodName: 'loginFirstFactor',
        message: 'Completed native Authelia login and injected WebView cookies.',
        params: <String, Object?>{
          'host': baseUri.host,
          'cookies': injected,
        },
      );

      return AutheliaLoginResult(
        success: true,
        message: AppL10n.current.authLoginSuccess,
        injectedCookieCount: injected,
      );
    } on TimeoutException {
      AppLogger.warn(
        modulePath: 'data/repositories',
        className: 'AuthRepository',
        methodName: 'loginFirstFactor',
        message: 'Native Authelia login timed out.',
        params: <String, Object?>{'host': baseUri.host, 'stage': stage},
      );
      return AutheliaLoginResult(
        success: false,
        message: AppL10n.current.authPortalTimeout,
      );
    } catch (error) {
      AppLogger.warn(
        modulePath: 'data/repositories',
        className: 'AuthRepository',
        methodName: 'loginFirstFactor',
        message: 'Native Authelia login threw exception.',
        params: <String, Object?>{
          'host': baseUri.host,
          'error': error.toString(),
        },
      );
      return AutheliaLoginResult(
        success: false,
        message: AppL10n.current.authLoginFailed('$error'),
      );
    } finally {
      client.close(force: true);
    }
  }

  /// 检测指定分类绑定的 Authelia 会话状态
  Future<AuthSessionState> checkSession({
    required String categoryId,
    required String portalUrl,
  }) async {
    final Uri? baseUri = Uri.tryParse(portalUrl);
    if (baseUri == null || baseUri.host.isEmpty) {
      return AuthSessionState(
        categoryId: categoryId,
        portalUrl: portalUrl,
        status: AuthSessionStatus.error,
        checkedAt: DateTime.now(),
        errorMessage: AppL10n.current.authPortalUrlInvalid,
      );
    }

    final Uri stateUri = baseUri.resolve('/api/state');
    final io.HttpClient client = io.HttpClient();
    client.connectionTimeout = timeout;

    try {
      final String cookieHeader = await buildCookieHeaderForUri(baseUri);
      final io.HttpClientRequest request = await client
          .getUrl(stateUri)
          .timeout(timeout);
      request.followRedirects = false;
      request.headers.set(io.HttpHeaders.acceptHeader, 'application/json');
      if (cookieHeader.isNotEmpty) {
        request.headers.set(io.HttpHeaders.cookieHeader, cookieHeader);
      }

      final io.HttpClientResponse response = await request.close().timeout(
        timeout,
      );
      final String body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(timeout);

      if (response.statusCode != 200) {
        return AuthSessionState(
          categoryId: categoryId,
          portalUrl: portalUrl,
          status: AuthSessionStatus.error,
          checkedAt: DateTime.now(),
          errorMessage: 'HTTP ${response.statusCode}',
        );
      }

      final Object? decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        return AuthSessionState(
          categoryId: categoryId,
          portalUrl: portalUrl,
          status: AuthSessionStatus.error,
          checkedAt: DateTime.now(),
          errorMessage: AppL10n.current.authResponseFormatError,
        );
      }

      final Object? rawData = decoded['data'];
      if (rawData is! Map<String, dynamic>) {
        return AuthSessionState(
          categoryId: categoryId,
          portalUrl: portalUrl,
          status: AuthSessionStatus.error,
          checkedAt: DateTime.now(),
          errorMessage: AppL10n.current.authMissingSessionField,
        );
      }

      final int level = (rawData['authentication_level'] as num?)?.toInt() ?? 0;
      final String username = (rawData['username'] as String?) ?? '';
      final AuthSessionStatus status = level >= 1
          ? AuthSessionStatus.authenticated
          : AuthSessionStatus.unauthenticated;

      AppLogger.info(
        modulePath: 'data/repositories',
        className: 'AuthRepository',
        methodName: 'checkSession',
        message: 'Checked Authelia session state.',
        params: <String, Object?>{
          'host': baseUri.host,
          'authenticated': status == AuthSessionStatus.authenticated,
          'level': level,
        },
      );

      return AuthSessionState(
        categoryId: categoryId,
        portalUrl: portalUrl,
        status: status,
        checkedAt: DateTime.now(),
        username: username,
        authenticationLevel: level,
      );
    } on TimeoutException {
      return AuthSessionState(
        categoryId: categoryId,
        portalUrl: portalUrl,
        status: AuthSessionStatus.error,
        checkedAt: DateTime.now(),
        errorMessage: AppL10n.current.authConnectionTimeout,
      );
    } catch (error) {
      return AuthSessionState(
        categoryId: categoryId,
        portalUrl: portalUrl,
        status: AuthSessionStatus.error,
        checkedAt: DateTime.now(),
        errorMessage: error.toString(),
      );
    } finally {
      client.close(force: true);
    }
  }

  /// 注销指定登录门户并清理该主域下的本地 Cookie
  Future<void> logoutPortal(String portalUrl) async {
    final Uri? baseUri = Uri.tryParse(portalUrl);
    if (baseUri == null || baseUri.host.isEmpty) {
      return;
    }

    // 先通知服务端吊销会话，再清理本地 WebView Cookie
    final io.HttpClient client = io.HttpClient();
    client.connectionTimeout = timeout;
    try {
      final String cookieHeader = await buildCookieHeaderForUri(baseUri);
      if (cookieHeader.isNotEmpty) {
        final Uri logoutUri = baseUri.resolve('/api/logout');
        final io.HttpClientRequest request = await client
            .postUrl(logoutUri)
            .timeout(timeout);
        request.followRedirects = false;
        request.headers.set(io.HttpHeaders.cookieHeader, cookieHeader);
        request.headers.set(
          io.HttpHeaders.contentTypeHeader,
          'application/json',
        );
        request.write('{}');
        final io.HttpClientResponse response = await request.close().timeout(
          timeout,
        );
        await response.drain<void>();
      }
    } catch (error) {
      AppLogger.warn(
        modulePath: 'data/repositories',
        className: 'AuthRepository',
        methodName: 'logoutPortal',
        message: 'Server-side logout request failed, continuing local cookie cleanup.',
        params: <String, Object?>{
          'host': baseUri.host,
          'error': error.toString(),
        },
      );
    } finally {
      client.close(force: true);
    }

    try {
      await CookieManager.instance().deleteCookies(url: WebUri.uri(baseUri));
      final String? rootDomain = resolveFallbackCookieDomain(baseUri.host);
      if (rootDomain != null && rootDomain != baseUri.host.toLowerCase()) {
        await CookieManager.instance().deleteCookies(
          url: WebUri('https://$rootDomain/'),
          domain: '.$rootDomain',
        );
      }
      // deleteCookies 在 Android 插件内部已执行原生 flush，无需重复调用会挂起的 flush()
      AppLogger.info(
        modulePath: 'data/repositories',
        className: 'AuthRepository',
        methodName: 'logoutPortal',
        message: 'Cleared local cookies for portal.',
        params: <String, Object?>{'host': baseUri.host},
      );
    } catch (error) {
      AppLogger.warn(
        modulePath: 'data/repositories',
        className: 'AuthRepository',
        methodName: 'logoutPortal',
        message: 'Failed to delete local cookies.',
        params: <String, Object?>{
          'host': baseUri.host,
          'error': error.toString(),
        },
      );
    }
  }

  /// 清空应用内置 WebView 的全部 Cookie
  Future<void> clearAllCookies() async {
    // deleteAllCookies 在 Android 插件内部已执行原生 flush，不调用会挂起的 flush()
    await CookieManager.instance().deleteAllCookies();
    AppLogger.info(
      modulePath: 'data/repositories',
      className: 'AuthRepository',
      methodName: 'clearAllCookies',
      message: 'Deleted all WebView cookies.',
    );
  }

  /// 生成用于 Keystore 存储的认证门户唯一键名
  String? _credentialStorageKey(String portalUrl) {
    final Uri? uri = Uri.tryParse(portalUrl);
    if (uri == null || uri.host.isEmpty) {
      return null;
    }

    return 'pi_cloud_authelia_cred_${uri.host.toLowerCase()}';
  }

  /// 计算无显式 `Domain` 属性的认证 Cookie 回退作用域
  ///
  /// 当门户主机为纯 IPv4/IPv6 地址、单标签主机或本身不具备独立可注册根域时返回 `null`
  /// （保持 Host-only Cookie，避免触发浏览器 PSL 拦截或域名不匹配丢弃）；
  /// 常规多级域名返回可注册根域（如 `auth.example.com.cn` -> `example.com.cn`）。
  static String? resolveFallbackCookieDomain(String host) {
    final String normalized = host.trim().toLowerCase();
    if (normalized.isEmpty) {
      return null;
    }

    if (io.InternetAddress.tryParse(normalized) != null) {
      return null;
    }

    return PublicSuffixUtils.extractRegistrableDomain(normalized);
  }
}
