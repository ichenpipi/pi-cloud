import 'dart:io';

import 'package:flutter/services.dart';

import 'punycode_utils.dart';

/// 通用网络地址、端口、网卡名与表单输入格式化及校验工具
///
/// 统一约束远程唤醒、SSH 主机、端口转发、服务地址与诊断工具中的
/// 实时输入字符集、长度上限与基础格式合法性，减少无效输入进入网络层。
final class NetworkInputValidators {
  /// 禁止实例化
  NetworkInputValidators._();

  /// 纯数字匹配正则
  static final RegExp _digitsOnlyPattern = RegExp(r'^\d+$');

  /// 纯数字与点号组成（用于识别格式错误的疑似 IPv4）
  static final RegExp _dottedDigitsOnlyPattern = RegExp(r'^[0-9.]+$');

  /// 空白字符匹配正则
  static final RegExp _whitespacePattern = RegExp(r'\s');

  /// RFC 1123 ASCII 主机标签正则（1~63 位字母、数字与非首尾连字符）
  static final RegExp _asciiHostLabelPattern = RegExp(
    r'^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$',
  );

  /// 多级域名原始标签中禁止出现的 ASCII 字符（除字母、数字与连字符外全部拒绝）
  static final RegExp _disallowedAsciiInLabelPattern = RegExp(
    r'[\x00-\x2C\x2E-\x2F\x3A-\x40\x5B-\x60\x7B-\x7F]',
  );

  /// Linux / OpenWrt 网络接口名称合法性正则（`IFNAMSIZ - 1 = 15`）
  static final RegExp _networkInterfacePattern = RegExp(
    r'^[A-Za-z0-9][A-Za-z0-9_.:@-]{0,14}$',
  );

  /// 端口号输入框格式化器（仅允许 0~9，最多 5 位）
  static List<TextInputFormatter> portFormatters() {
    return <TextInputFormatter>[
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(5),
    ];
  }

  /// 主机 IP / 域名输入框格式化器（禁止空白符，最长 253 字符）
  static List<TextInputFormatter> hostFormatters() {
    return <TextInputFormatter>[
      FilteringTextInputFormatter.deny(_whitespacePattern),
      LengthLimitingTextInputFormatter(253),
    ];
  }

  /// URL 输入框格式化器（禁止空白符，最长 2048 字符）
  static List<TextInputFormatter> urlFormatters() {
    return <TextInputFormatter>[
      FilteringTextInputFormatter.deny(_whitespacePattern),
      LengthLimitingTextInputFormatter(2048),
    ];
  }

  /// MAC 地址输入框格式化器（允许十六进制与常见分隔符，最长 24 字符）
  static List<TextInputFormatter> macFormatters() {
    return <TextInputFormatter>[
      FilteringTextInputFormatter.allow(RegExp(r'[0-9a-fA-F:.\-\s]')),
      LengthLimitingTextInputFormatter(24),
    ];
  }

  /// SecureON 密码输入框格式化器（允许十六进制、点分 IPv4 与常见分隔符，最长 24 字符）
  static List<TextInputFormatter> secureOnFormatters() {
    return <TextInputFormatter>[
      FilteringTextInputFormatter.allow(RegExp(r'[0-9a-fA-F:.\-\s]')),
      LengthLimitingTextInputFormatter(24),
    ];
  }

  /// 出站网卡名输入框格式化器（遵循 Linux `IFNAMSIZ - 1` 上限 15 字符）
  static List<TextInputFormatter> networkInterfaceFormatters() {
    return <TextInputFormatter>[
      FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9_.:@-]')),
      LengthLimitingTextInputFormatter(15),
    ];
  }

  /// SSH 用户名输入框格式化器（禁止空白符，最长 64 字符）
  static List<TextInputFormatter> usernameFormatters() {
    return <TextInputFormatter>[
      FilteringTextInputFormatter.deny(_whitespacePattern),
      LengthLimitingTextInputFormatter(64),
    ];
  }

  /// 名称类输入框长度限制格式化器
  static List<TextInputFormatter> nameFormatters({int maxLength = 60}) {
    return <TextInputFormatter>[LengthLimitingTextInputFormatter(maxLength)];
  }

  /// 备注类输入框长度限制格式化器
  static List<TextInputFormatter> noteFormatters({int maxLength = 200}) {
    return <TextInputFormatter>[LengthLimitingTextInputFormatter(maxLength)];
  }

  /// 校验端口号文本是否为指定闭区间内的纯数字端口
  static bool isValidPort(String raw, {int min = 1, int max = 65535}) {
    final String trimmed = raw.trim();
    if (!_digitsOnlyPattern.hasMatch(trimmed)) {
      return false;
    }

    final int? port = int.tryParse(trimmed);
    return port != null && port >= min && port <= max;
  }

  /// 校验输入文本是否为合法 IPv4、IPv6、内网主机名或域名
  ///
  /// 拒绝带协议头（`http://`）、路径、端口后缀（非 IPv6 冒号）、空白字符以及
  /// 超界 IPv4 段（如 `999.1.1.1`）等无效格式；支持多级国际化域名（IDN）。
  static bool isValidHostOrIp(String raw, {bool allowSingleLabelHost = true}) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty || _whitespacePattern.hasMatch(trimmed)) {
      return false;
    }

    // 明确拒绝 URL 协议头、路径、查询、片段与认证前缀
    if (trimmed.contains('://') ||
        trimmed.contains('/') ||
        trimmed.contains('?') ||
        trimmed.contains('#') ||
        trimmed.contains('@') ||
        trimmed.contains('\\')) {
      return false;
    }

    // 校验带方括号或原生 IPv6 地址，同时拦截非 IPv6 的 `host:port` 写法
    if (trimmed.startsWith('[') || trimmed.endsWith(']')) {
      if (!trimmed.startsWith('[') || !trimmed.endsWith(']')) {
        return false;
      }

      final String inner = trimmed.substring(1, trimmed.length - 1);
      final InternetAddress? parsed = InternetAddress.tryParse(inner);
      return parsed != null && parsed.type == InternetAddressType.IPv6;
    }

    if (trimmed.contains(':')) {
      final InternetAddress? parsed = InternetAddress.tryParse(trimmed);
      return parsed != null && parsed.type == InternetAddressType.IPv6;
    }

    // 校验标准 IPv4 地址，并拦截形如 `999.1.1.1` / `192.168.1` 的非法点分数字串
    final InternetAddress? parsedIpv4 = InternetAddress.tryParse(trimmed);
    if (parsedIpv4 != null && parsedIpv4.type == InternetAddressType.IPv4) {
      return true;
    }

    if (_dottedDigitsOnlyPattern.hasMatch(trimmed)) {
      return false;
    }

    // 剥离单个尾部根域名点号后逐标签校验主机名与域名
    final String candidate = trimmed.endsWith('.')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
    if (candidate.isEmpty || candidate.length > 253) {
      return false;
    }

    final List<String> labels = candidate.split('.');
    if (labels.length == 1) {
      if (!allowSingleLabelHost) {
        return false;
      }

      final String lower = labels.first.toLowerCase();
      return _asciiHostLabelPattern.hasMatch(lower) &&
          !_digitsOnlyPattern.hasMatch(lower);
    }

    // 多级域名逐标签做字符过滤与 Punycode ASCII 转换校验
    final List<String> asciiLabels = <String>[];
    for (final String label in labels) {
      if (label.isEmpty || _disallowedAsciiInLabelPattern.hasMatch(label)) {
        return false;
      }

      final String asciiLabel = PunycodeUtils.labelToAscii(label);
      if (!_asciiHostLabelPattern.hasMatch(asciiLabel)) {
        return false;
      }

      asciiLabels.add(asciiLabel);
    }

    final String asciiDomain = asciiLabels.join('.');
    if (asciiDomain.length > 253) {
      return false;
    }

    final String tld = asciiLabels.last;
    return tld.length >= 2 && !_digitsOnlyPattern.hasMatch(tld);
  }

  /// 校验网络接口名称是否符合 Linux / OpenWrt 命名规范
  static bool isValidNetworkInterface(String raw) {
    final String trimmed = raw.trim();
    return _networkInterfacePattern.hasMatch(trimmed);
  }
}
