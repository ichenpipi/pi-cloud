/// RFC 3492 国际化域名（IDN）Punycode A-label 编码工具
///
/// 将包含非 ASCII 字符的域名标签转换为 `xn--` 前缀的 ACE 形式，
/// 供 IANA RDAP 引导表匹配、HTTPS RDAP 路径拼接及 TCP 43 WHOIS 查询使用。
final class PunycodeUtils {
  /// 禁止实例化
  PunycodeUtils._();

  /// Punycode 基数常量
  static const int _base = 36;

  /// 最小阈值常量
  static const int _tMin = 1;

  /// 最大阈值常量
  static const int _tMax = 26;

  /// 偏移校正斜率常量
  static const int _skew = 38;

  /// 初始阻尼因子
  static const int _damp = 700;

  /// 初始偏置值
  static const int _initialBias = 72;

  /// 初始非基础码点下界（ASCII 上界 + 1）
  static const int _initialN = 128;

  /// 基础码点与扩展编码分隔符（`-`）
  static const int _delimiter = 0x2D;

  /// ACE 国际化标签前缀
  static const String _acePrefix = 'xn--';

  /// 常见全角域名分隔符匹配正则
  static final RegExp _dotSeparatorPattern = RegExp(r'[\u3002\uFF0E\uFF61]');

  /// 将完整域名转换为 ASCII（A-label）形式
  ///
  /// 全角点号会归一化为标准 `.`，纯 ASCII 标签保持小写原样，含非 ASCII 字符的标签编码为 `xn--...`。
  static String domainToAscii(String rawDomain) {
    // 归一化空白、全角点号与大小写
    final String trimmed = rawDomain.trim();
    if (trimmed.isEmpty) {
      return '';
    }

    final String normalizedDots = trimmed.replaceAll(_dotSeparatorPattern, '.');
    final List<String> labels = normalizedDots.split('.');
    final List<String> encodedLabels = <String>[];
    for (final String label in labels) {
      if (label.isEmpty) {
        encodedLabels.add('');
        continue;
      }

      encodedLabels.add(labelToAscii(label));
    }

    return encodedLabels.join('.');
  }

  /// 将单个域名标签转换为 ASCII（A-label）形式
  static String labelToAscii(String rawLabel) {
    // 纯 ASCII 标签直接转小写返回
    final String lower = rawLabel.toLowerCase();
    bool hasNonAscii = false;
    for (final int codePoint in lower.runes) {
      if (codePoint >= _initialN) {
        hasNonAscii = true;
        break;
      }
    }

    if (!hasNonAscii) {
      return lower;
    }

    return '$_acePrefix${_encodePunycode(lower)}';
  }

  /// 按 RFC 3492 算法将含非 ASCII 字符的单个标签编码为 Punycode 负载串
  static String _encodePunycode(String input) {
    // 收集基础 ASCII 码点并记录总码点数
    final List<int> codePoints = input.runes.toList(growable: false);
    final StringBuffer output = StringBuffer();
    for (final int cp in codePoints) {
      if (cp < _initialN) {
        output.writeCharCode(cp);
      }
    }

    int handled = output.length;
    final int basicCount = handled;
    if (basicCount > 0) {
      output.writeCharCode(_delimiter);
    }

    // 迭代编码所有非基础码点增量
    int n = _initialN;
    int delta = 0;
    int bias = _initialBias;
    while (handled < codePoints.length) {
      // 查找大于等于当前 n 的最小码点 m
      int m = 0x110000;
      for (final int cp in codePoints) {
        if (cp >= n && cp < m) {
          m = cp;
        }
      }

      delta += (m - n) * (handled + 1);
      n = m;

      for (final int cp in codePoints) {
        if (cp < n) {
          delta += 1;
        } else if (cp == n) {
          int q = delta;
          for (int k = _base; ; k += _base) {
            final int t;
            if (k <= bias) {
              t = _tMin;
            } else if (k >= bias + _tMax) {
              t = _tMax;
            } else {
              t = k - bias;
            }

            if (q < t) {
              break;
            }

            final int digit = t + ((q - t) % (_base - t));
            output.writeCharCode(_encodeDigit(digit));
            q = (q - t) ~/ (_base - t);
          }

          output.writeCharCode(_encodeDigit(q));
          bias = _adaptBias(
            delta: delta,
            numPoints: handled + 1,
            firstTime: handled == basicCount,
          );
          delta = 0;
          handled += 1;
        }
      }

      delta += 1;
      n += 1;
    }

    return output.toString();
  }

  /// 按 RFC 3492 规范自适应调整偏置值
  static int _adaptBias({
    required int delta,
    required int numPoints,
    required bool firstTime,
  }) {
    int adjusted = firstTime ? delta ~/ _damp : delta ~/ 2;
    adjusted += adjusted ~/ numPoints;

    int k = 0;
    while (adjusted > ((_base - _tMin) * _tMax) ~/ 2) {
      adjusted ~/= (_base - _tMin);
      k += _base;
    }

    return k + (((_base - _tMin + 1) * adjusted) ~/ (adjusted + _skew));
  }

  /// 将 0..35 的数值映射为 Punycode 字符码点（`a`..`z`, `0`..`9`）
  static int _encodeDigit(int digit) {
    if (digit < 26) {
      return digit + 0x61;
    }

    return digit - 26 + 0x30;
  }
}
