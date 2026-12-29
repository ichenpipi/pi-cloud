/// 通用日期、时间与容量文本格式化工具
final class FormatUtils {
  /// 禁止实例化
  FormatUtils._();

  /// 将时间转换为本地日期字符串（`YYYY-MM-DD`）
  static String formatLocalDate(DateTime dt) {
    final DateTime local = dt.toLocal();
    final String year = local.year.toString().padLeft(4, '0');
    final String month = local.month.toString().padLeft(2, '0');
    final String day = local.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// 将时间转换为本地日期时间字符串（`YYYY-MM-DD HH:mm:ss`）
  static String formatLocalDateTime(DateTime dt) {
    final DateTime local = dt.toLocal();
    final String hour = local.hour.toString().padLeft(2, '0');
    final String minute = local.minute.toString().padLeft(2, '0');
    final String second = local.second.toString().padLeft(2, '0');
    return '${formatLocalDate(local)} $hour:$minute:$second';
  }

  /// 将字节数格式化为人类可读的容量字符串（B / KB / MB / GB）
  static String formatBytes(int? bytes) {
    if (bytes == null || bytes < 0) {
      return '-';
    }

    if (bytes < 1024) {
      return '$bytes B';
    }

    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }

    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }

    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  /// 计算目标到期时间距离当前时刻的剩余整天数（已过期不足 24 小时记为 `-1`）
  static int computeDaysUntilExpiry(DateTime expiresAt, {DateTime? now}) {
    final Duration diff = expiresAt.difference(now ?? DateTime.now());
    if (diff.isNegative) {
      final int absMicros = -diff.inMicroseconds;
      return -((absMicros + Duration.microsecondsPerDay - 1) ~/
          Duration.microsecondsPerDay);
    }

    return diff.inDays;
  }
}
