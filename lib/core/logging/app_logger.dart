import 'dart:collection';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

/// 应用日志级别枚举
enum AppLogLevel {
  /// 常规信息日志
  info,

  /// 警告日志
  warn,

  /// 错误日志
  error,
}

/// 单条内存诊断日志记录
class AppLogEntry {
  /// 构造日志记录
  const AppLogEntry({
    required this.timestamp,
    required this.level,
    required this.modulePath,
    required this.formattedLine,
    this.errorText,
  });

  /// 记录时间戳
  final DateTime timestamp;

  /// 日志级别
  final AppLogLevel level;

  /// 来源模块路径
  final String modulePath;

  /// 已脱敏的完整日志文本
  final String formattedLine;

  /// 可选异常描述（已脱敏）
  final String? errorText;

  /// 级别大写标签
  String get levelLabel {
    if (level == AppLogLevel.error) {
      return 'ERROR';
    }

    if (level == AppLogLevel.warn) {
      return 'WARN';
    }

    return 'INFO';
  }

  /// 格式化为单行可导出日志文本
  String toExportLine() {
    final String time =
        '${timestamp.year}-${timestamp.month.toString().padLeft(2, '0')}-'
        '${timestamp.day.toString().padLeft(2, '0')} '
        '${timestamp.hour.toString().padLeft(2, '0')}:'
        '${timestamp.minute.toString().padLeft(2, '0')}:'
        '${timestamp.second.toString().padLeft(2, '0')}.'
        '${timestamp.millisecond.toString().padLeft(3, '0')}';
    if (errorText != null && errorText!.isNotEmpty) {
      return '$time [$levelLabel] $formattedLine | error=$errorText';
    }

    return '$time [$levelLabel] $formattedLine';
  }
}

/// 应用统一日志记录器
///
/// 按 `[模块路径][类名] 函数名() > 日志内容` 格式输出英文日志，
/// 并在内存中维护脱敏环形日志缓冲供诊断页查看与导出。
final class AppLogger {
  /// 禁止实例化工具类
  AppLogger._();

  /// 内存环形缓冲保留的最大日志条数
  static const int maxBufferedEntries = 500;

  /// 需要自动掩码脱敏的敏感参数键名关键词（小写匹配）
  static const List<String> _sensitiveKeyFragments = <String>[
    'password',
    'passwd',
    'passphrase',
    'token',
    'cookie',
    'secret',
    'privatekey',
    'private_key',
    'authorization',
    'authheader',
    'credential',
    'apikey',
    'api_key',
  ];

  /// 匹配 Bearer 令牌的正则
  static final RegExp _bearerPattern = RegExp(
    r'Bearer\s+[A-Za-z0-9\-._~+/]+=*',
    caseSensitive: false,
  );

  /// 匹配 Basic 认证头的正则
  static final RegExp _basicAuthPattern = RegExp(
    r'Basic\s+[A-Za-z0-9\-._~+/]+=*',
    caseSensitive: false,
  );

  /// 匹配行内 Cookie 与 Set-Cookie 头部赋值片段的正则
  static final RegExp _cookieHeaderPattern = RegExp(
    r'(Set-Cookie|Cookie)\s*[:=]\s*[^\r\n"]+',
    caseSensitive: false,
  );

  /// 匹配 URL 查询串中敏感参数值的正则
  static final RegExp _sensitiveQueryParamPattern = RegExp(
    r'''([?&](?:token|access_token|refresh_token|api_key|apikey|password|passwd|secret|auth|session|sid)=)([^&#\s"')]+)''',
    caseSensitive: false,
  );

  /// 匹配 PEM 私钥块头尾的正则
  static final RegExp _pemBlockPattern = RegExp(
    r'-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----[\s\S]*?-----END [A-Z0-9 ]*PRIVATE KEY-----',
    multiLine: true,
  );

  /// 内存环形日志队列
  static final ListQueue<AppLogEntry> _buffer = ListQueue<AppLogEntry>();

  /// 日志变化通知计数器（供诊断查看器订阅刷新）
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  /// 读取当前内存缓冲中的全部日志（按时间从旧到新排列）
  static List<AppLogEntry> entries() {
    return List<AppLogEntry>.unmodifiable(_buffer);
  }

  /// 清空内存日志缓冲
  static void clear() {
    _buffer.clear();
    revision.value += 1;
  }

  /// 将缓冲日志或指定条目列表导出为纯文本
  static String exportPlainText({
    Iterable<AppLogEntry>? entries,
    AppLogLevel? levelFilter,
  }) {
    final Iterable<AppLogEntry> source = entries ?? _buffer;
    final StringBuffer out = StringBuffer();
    for (final AppLogEntry entry in source) {
      if (levelFilter != null && entry.level != levelFilter) {
        continue;
      }

      out.writeln(entry.toExportLine());
    }

    return out.toString();
  }

  /// 对单段文本执行敏感凭据脱敏
  static String redactText(String input) {
    if (input.isEmpty) {
      return input;
    }

    // 依次替换 PEM 私钥块、Authorization 令牌、Cookie 头部及敏感 URL 查询参数
    String sanitized = input.replaceAll(_pemBlockPattern, '[REDACTED_KEY]');
    sanitized = sanitized.replaceAll(_bearerPattern, 'Bearer [REDACTED]');
    sanitized = sanitized.replaceAll(_basicAuthPattern, 'Basic [REDACTED]');
    sanitized = sanitized.replaceAllMapped(_cookieHeaderPattern, (
      Match match,
    ) {
      final String headerName = match.group(1) ?? 'Cookie';
      return '$headerName: [REDACTED]';
    });
    sanitized = sanitized.replaceAllMapped(_sensitiveQueryParamPattern, (
      Match match,
    ) {
      final String prefix = match.group(1) ?? '';
      return '$prefix[REDACTED]';
    });
    return sanitized;
  }

  /// 判断参数键名是否属于敏感字段
  static bool isSensitiveKey(String key) {
    final String normalized = key.trim().toLowerCase();
    for (final String fragment in _sensitiveKeyFragments) {
      if (normalized.contains(fragment)) {
        return true;
      }
    }

    return false;
  }

  /// 对单个非敏感键名对应的参数值执行递归脱敏
  static Object? _redactValue(Object? value) {
    if (value == null || value is num || value is bool) {
      return value;
    }

    if (value is String) {
      return redactText(value);
    }

    if (value is Map<Object?, Object?>) {
      final Map<String, Object?> sanitizedMap = <String, Object?>{};
      for (final MapEntry<Object?, Object?> entry in value.entries) {
        final String key = '${entry.key}';
        sanitizedMap[key] = isSensitiveKey(key)
            ? '[REDACTED]'
            : _redactValue(entry.value);
      }
      return sanitizedMap;
    }

    if (value is Iterable<Object?>) {
      return value.map(_redactValue).toList(growable: false);
    }

    return redactText('$value');
  }

  /// 对附加参数表执行键名与值双重脱敏
  static Map<String, Object?> redactParams(Map<String, Object?> params) {
    if (params.isEmpty) {
      return const <String, Object?>{};
    }

    final Map<String, Object?> result = <String, Object?>{};
    for (final MapEntry<String, Object?> entry in params.entries) {
      if (isSensitiveKey(entry.key)) {
        result[entry.key] = '[REDACTED]';
      } else {
        result[entry.key] = _redactValue(entry.value);
      }
    }

    return result;
  }

  /// 输出信息级日志
  ///
  /// [modulePath] 为模块路径，[className] 与 [methodName] 可按场景省略，
  /// [message] 为英文描述，[params] 为附加键值对。
  static void info({
    required String modulePath,
    String? className,
    String? methodName,
    required String message,
    Map<String, Object?> params = const <String, Object?>{},
  }) {
    _emit(
      level: AppLogLevel.info,
      levelName: 'INFO',
      levelValue: 800,
      modulePath: modulePath,
      className: className,
      methodName: methodName,
      message: message,
      params: params,
    );
  }

  /// 输出警告级日志
  static void warn({
    required String modulePath,
    String? className,
    String? methodName,
    required String message,
    Map<String, Object?> params = const <String, Object?>{},
  }) {
    _emit(
      level: AppLogLevel.warn,
      levelName: 'WARN',
      levelValue: 900,
      modulePath: modulePath,
      className: className,
      methodName: methodName,
      message: message,
      params: params,
    );
  }

  /// 输出错误级日志
  static void error({
    required String modulePath,
    String? className,
    String? methodName,
    required String message,
    Object? error,
    StackTrace? stackTrace,
    Map<String, Object?> params = const <String, Object?>{},
  }) {
    _emit(
      level: AppLogLevel.error,
      levelName: 'ERROR',
      levelValue: 1000,
      modulePath: modulePath,
      className: className,
      methodName: methodName,
      message: message,
      params: params,
      error: error,
      stackTrace: stackTrace,
    );
  }

  /// 格式化并写入底层日志通道与内存环形缓冲
  static void _emit({
    required AppLogLevel level,
    required String levelName,
    required int levelValue,
    required String modulePath,
    String? className,
    String? methodName,
    required String message,
    required Map<String, Object?> params,
    Object? error,
    StackTrace? stackTrace,
  }) {
    // 组装模块、类名与函数前缀
    final StringBuffer buffer = StringBuffer();
    for (final String segment in modulePath.split('/')) {
      if (segment.isNotEmpty) {
        buffer.write('[$segment]');
      }
    }

    if (className != null && className.isNotEmpty) {
      buffer.write('[$className]');
    }

    if (methodName != null && methodName.isNotEmpty) {
      buffer.write(' $methodName()');
    }

    buffer.write(' > ${redactText(message)}');

    // 对参数执行脱敏并按统一键值格式拼接
    final Map<String, Object?> safeParams = redactParams(params);
    if (safeParams.isNotEmpty) {
      final List<String> formattedEntries = <String>[];
      for (final MapEntry<String, Object?> entry in safeParams.entries) {
        final Object? rawValue = entry.value;
        final String formattedValue;
        if (rawValue is String) {
          formattedValue = '"$rawValue"';
        } else {
          formattedValue = '$rawValue';
        }
        formattedEntries.add('${entry.key}: $formattedValue');
      }
      buffer.write(' ${formattedEntries.join(', ')}');
    }

    final String line = buffer.toString();
    final String? safeError = error == null ? null : redactText('$error');

    // 写入内存环形缓冲并维持上限
    _buffer.addLast(
      AppLogEntry(
        timestamp: DateTime.now(),
        level: level,
        modulePath: modulePath,
        formattedLine: line,
        errorText: safeError,
      ),
    );
    while (_buffer.length > maxBufferedEntries) {
      _buffer.removeFirst();
    }
    revision.value += 1;

    developer.log(
      line,
      name: 'PiCloud.$levelName',
      level: levelValue,
      error: safeError,
      stackTrace: stackTrace,
    );

    if (kDebugMode) {
      debugPrint('[$levelName] $line');
    }
  }
}
