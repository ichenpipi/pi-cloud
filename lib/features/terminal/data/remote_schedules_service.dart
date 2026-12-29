import 'dart:convert';

import '../../../core/logging/app_logger.dart';
import '../../../core/utils/format_utils.dart';
import '../models/remote_ops_models.dart';
import '../terminal_session.dart';
import 'remote_ssh_exec.dart';

/// 基于 SSH 非交互通道的远程 Systemd Timers 与 Crontab 定时任务运维服务
final class RemoteSchedulesService {
  /// 禁止实例化
  RemoteSchedulesService._();

  /// 构造采集 Systemd Timers 的远端命令（兼容 `sudo -n` 提权）
  static const String timersCommand =
      'sh -c \'LC_ALL=C; export LC_ALL; '
      'if command -v systemctl >/dev/null 2>&1; then '
      'if systemctl list-timers --all --no-pager --output=json 2>/dev/null; then :; '
      'else systemctl list-timers --all --no-pager --no-legend; fi; '
      'else echo "__NO_SYSTEMD__"; fi\'';

  /// 构造采集系统级与 root Crontab 的远端命令（兼容 `sudo -n` 提权）
  static const String systemCronCommand =
      'sh -c \'LC_ALL=C; export LC_ALL; '
      'if [ "\$(id -u)" = "0" ]; then '
      'echo "===CRON_SECTION:root|0==="; '
      'crontab -l 2>/dev/null || true; '
      'fi; '
      'if [ -r /etc/crontab ]; then '
      'echo "===CRON_SECTION:/etc/crontab|1==="; '
      'cat /etc/crontab 2>/dev/null || true; '
      'fi; '
      'for f in /etc/cron.d/*; do '
      'if [ -f "\$f" ] && [ -r "\$f" ]; then '
      'echo "===CRON_SECTION:\$f|1==="; '
      'cat "\$f" 2>/dev/null || true; '
      'fi; '
      'done\'';

  /// 返回采集当前登录用户 Crontab 的固定常量命令（不拼接任何用户名字符串）
  static String buildUserCronCommand() {
    return 'sh -c \'LC_ALL=C; export LC_ALL; crontab -l 2>/dev/null || true\'';
  }

  /// 在本地为当前用户 Crontab 输出拼装来源分节头
  static String assembleUserCronSection(String loginUser, String stdoutText) {
    final String safeUser = loginUser
        .replaceAll('\n', '')
        .replaceAll('\r', '')
        .trim();
    final String sectionSource = safeUser.isEmpty ? 'user' : safeUser;
    return '===CRON_SECTION:$sectionSource|0===\n$stdoutText';
  }

  /// 将 systemd 微秒级 Unix 时间戳格式化为本地 `YYYY-MM-DD HH:mm:ss`
  static String _formatSystemdTimestampUsec(Object? rawValue) {
    if (rawValue is! num) {
      return '-';
    }

    final int usec = rawValue.toInt();
    if (usec <= 0) {
      return '-';
    }

    return FormatUtils.formatLocalDateTime(
      DateTime.fromMicrosecondsSinceEpoch(usec),
    );
  }

  /// 将两个时刻的差值格式化为简短相对时间文本（如 `2d 4h`、`3h 15m`、`45s`）
  static String _formatRelativeDuration(Duration diff) {
    final Duration abs = diff.isNegative ? -diff : diff;
    if (abs.inDays >= 1) {
      final int hours = abs.inHours % 24;
      return '${abs.inDays}d ${hours}h';
    }

    if (abs.inHours >= 1) {
      final int minutes = abs.inMinutes % 60;
      return '${abs.inHours}h ${minutes}m';
    }

    if (abs.inMinutes >= 1) {
      final int seconds = abs.inSeconds % 60;
      return '${abs.inMinutes}m ${seconds}s';
    }

    return '${abs.inSeconds}s';
  }

  /// 解析 `systemctl list-timers --all --output=json` 或纯文本回退输出为 Timer 列表
  static List<SystemdTimerInfo> parseSystemdTimersOutput(
    String rawStdout, {
    DateTime? nowOverride,
  }) {
    final String trimmed = rawStdout.trim();
    if (trimmed.isEmpty || trimmed == '__NO_SYSTEMD__') {
      return const <SystemdTimerInfo>[];
    }

    // 优先解析 systemd 247+ 提供的结构化 JSON 输出
    if (trimmed.startsWith('[')) {
      try {
        final Object? decoded = jsonDecode(trimmed);
        if (decoded is List<dynamic>) {
          final DateTime now = nowOverride ?? DateTime.now();
          final List<SystemdTimerInfo> timers = <SystemdTimerInfo>[];
          for (final Object? entry in decoded) {
            if (entry is! Map<String, dynamic>) {
              continue;
            }

            final String unit = ((entry['unit'] as String?) ?? '').trim();
            if (unit.isEmpty) {
              continue;
            }

            final String activates = ((entry['activates'] as String?) ?? '')
                .trim();
            final Object? rawNext = entry['next'];
            final Object? rawLast = entry['last'];
            final String nextRun = _formatSystemdTimestampUsec(rawNext);
            final String lastRun = _formatSystemdTimestampUsec(rawLast);

            String leftText = '-';
            if (rawNext is num && rawNext.toInt() > 0) {
              final DateTime nextDt = DateTime.fromMicrosecondsSinceEpoch(
                rawNext.toInt(),
              );
              final Duration diff = nextDt.difference(now);
              leftText = diff.isNegative
                  ? 'now'
                  : '${_formatRelativeDuration(diff)} left';
            }

            String passedText = '-';
            if (rawLast is num && rawLast.toInt() > 0) {
              final DateTime lastDt = DateTime.fromMicrosecondsSinceEpoch(
                rawLast.toInt(),
              );
              final Duration diff = now.difference(lastDt);
              passedText = diff.isNegative
                  ? 'now'
                  : '${_formatRelativeDuration(diff)} ago';
            }

            timers.add(
              SystemdTimerInfo(
                unit: unit,
                activates: activates,
                nextRun: nextRun,
                leftText: leftText,
                lastRun: lastRun,
                passedText: passedText,
              ),
            );
          }

          return _sortSystemdTimers(timers);
        }
      } catch (_) {
        // JSON 解析失败时降级为纯文本行解析
      }
    }

    // 回退解析 `systemctl list-timers --all --no-pager --no-legend` 文本表格
    final List<SystemdTimerInfo> timers = <SystemdTimerInfo>[];
    final RegExp timerUnitRegex = RegExp(r'(\S+\.timer)(?:\s+(\S+))?\s*$');
    final RegExp multiSpaceRegex = RegExp(r'\s{2,}');

    for (final String rawLine in const LineSplitter().convert(rawStdout)) {
      final String line = rawLine.trim();
      if (line.isEmpty ||
          line.startsWith('NEXT') ||
          line.endsWith('timers listed.')) {
        continue;
      }

      final RegExpMatch? match = timerUnitRegex.firstMatch(line);
      if (match == null) {
        continue;
      }

      final String unit = (match.group(1) ?? '').trim();
      final String activates = (match.group(2) ?? '').trim();
      final String prefix = line.substring(0, match.start).trim();
      final List<String> cols = prefix.isEmpty
          ? const <String>[]
          : prefix.split(multiSpaceRegex);

      /// 按列下标安全读取文本列，缺失或空白返回 `-`
      String readCol(int index) {
        if (index >= cols.length) {
          return '-';
        }

        final String value = cols[index].trim();
        return value.isEmpty ? '-' : value;
      }

      timers.add(
        SystemdTimerInfo(
          unit: unit,
          activates: activates,
          nextRun: readCol(0),
          leftText: readCol(1),
          lastRun: readCol(2),
          passedText: readCol(3),
        ),
      );
    }

    return _sortSystemdTimers(timers);
  }

  /// 对 Systemd Timers 排序：已调度的排前，同组按单元名升序
  static List<SystemdTimerInfo> _sortSystemdTimers(
    List<SystemdTimerInfo> list,
  ) {
    final List<SystemdTimerInfo> sorted = List<SystemdTimerInfo>.of(list);
    sorted.sort((SystemdTimerInfo a, SystemdTimerInfo b) {
      if (a.isScheduled != b.isScheduled) {
        return a.isScheduled ? -1 : 1;
      }

      return a.unit.compareTo(b.unit);
    });
    return sorted;
  }

  /// 解析带分节标记的 Crontab 汇总文本
  ///
  /// 支持 `===CRON_SECTION:<source>|<hasUserCol>===` 头部，自动忽略注释、空行与环境变量定义，
  /// 兼容 5 段标准表达式与 `@daily`/`@reboot` 等特殊宏调度语法。
  static List<CronJobEntry> parseCrontabSectionsOutput(String rawStdout) {
    final List<CronJobEntry> jobs = <CronJobEntry>[];
    final RegExp envLineRegex = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*\s*=');
    final RegExp tokenRegex = RegExp(r'\S+');

    String currentSource = 'crontab';
    bool hasUserColumn = false;

    for (final String rawLine in const LineSplitter().convert(rawStdout)) {
      final String line = rawLine.trim();
      if (line.isEmpty) {
        continue;
      }

      // 识别分节头并切换当前任务来源与用户列模式
      if (line.startsWith('===CRON_SECTION:') && line.endsWith('===')) {
        final String payload = line.substring(
          '===CRON_SECTION:'.length,
          line.length - 3,
        );
        final int sepIndex = payload.lastIndexOf('|');
        if (sepIndex > 0) {
          currentSource = payload.substring(0, sepIndex).trim();
          hasUserColumn = payload.substring(sepIndex + 1).trim() == '1';
        } else {
          currentSource = payload.trim();
          hasUserColumn = false;
        }
        continue;
      }

      // 忽略注释与环境变量声明行
      if (line.startsWith('#') || envLineRegex.hasMatch(line)) {
        continue;
      }

      // 按标准 5 段或 `@` 宏语法切分调度表达式、用户列与命令
      final List<RegExpMatch> matches = tokenRegex.allMatches(line).toList();
      final bool isMacro = line.startsWith('@');
      final int scheduleTokenCount = isMacro ? 1 : 5;
      final int minTokens = scheduleTokenCount + (hasUserColumn ? 2 : 1);
      if (matches.length < minTokens) {
        continue;
      }

      final String schedule = line
          .substring(
            matches.first.start,
            matches[scheduleTokenCount - 1].end,
          )
          .trim();
      final String user = hasUserColumn
          ? (matches[scheduleTokenCount].group(0) ?? '').trim()
          : '';
      final int commandTokenIndex =
          scheduleTokenCount + (hasUserColumn ? 1 : 0);
      final String command = line
          .substring(matches[commandTokenIndex].start)
          .trim();
      if (command.isEmpty) {
        continue;
      }

      jobs.add(
        CronJobEntry(
          source: currentSource,
          schedule: schedule,
          user: user,
          command: command,
        ),
      );
    }

    return jobs;
  }

  /// 并发拉取远程主机的 Systemd Timers 与 Crontab 定时任务汇总快照
  static Future<ScheduledTasksSnapshot> fetchScheduledTasks({
    required TerminalSession session,
    bool useSudo = false,
  }) async {
    final String loginUser = session.host.username.trim().isEmpty
        ? 'user'
        : session.host.username.trim();
    final bool isRootLogin = loginUser.toLowerCase() == 'root';

    // 并发执行 Systemd Timers、系统 Crontab 与当前用户 Crontab 查询
    final List<Future<SshExecResult>> tasks = <Future<SshExecResult>>[
      RemoteSshExec.execCommand(
        session: session,
        command: timersCommand,
        useSudo: useSudo,
      ),
      RemoteSshExec.execCommand(
        session: session,
        command: systemCronCommand,
        useSudo: useSudo,
      ),
      if (!isRootLogin)
        RemoteSshExec.execCommand(
          session: session,
          command: buildUserCronCommand(),
          useSudo: false,
        ),
    ];

    final List<SshExecResult> results = await Future.wait<SshExecResult>(tasks);
    final SshExecResult timersRes = results[0];
    final SshExecResult systemCronRes = results[1];
    final SshExecResult? userCronRes = !isRootLogin ? results[2] : null;

    // 汇总解析 Timers 与多来源 Crontab 条目
    final bool systemdAvailable =
        timersRes.stdoutText.trim() != '__NO_SYSTEMD__';
    final List<SystemdTimerInfo> timers = systemdAvailable
        ? parseSystemdTimersOutput(timersRes.stdoutText)
        : const <SystemdTimerInfo>[];

    final StringBuffer cronBuffer = StringBuffer();
    if (userCronRes != null && userCronRes.stdoutText.trim().isNotEmpty) {
      cronBuffer.writeln(
        assembleUserCronSection(loginUser, userCronRes.stdoutText),
      );
    }

    if (systemCronRes.stdoutText.trim().isNotEmpty) {
      cronBuffer.writeln(systemCronRes.stdoutText);
    }

    final List<CronJobEntry> cronJobs = parseCrontabSectionsOutput(
      cronBuffer.toString(),
    );

    AppLogger.info(
      modulePath: 'features/terminal/data',
      className: 'RemoteSchedulesService',
      methodName: 'fetchScheduledTasks',
      message: 'Fetched remote scheduled tasks.',
      params: <String, Object?>{
        'timers': timers.length,
        'cronJobs': cronJobs.length,
        'systemdAvailable': systemdAvailable,
      },
    );

    return ScheduledTasksSnapshot(
      timers: timers,
      cronJobs: cronJobs,
      systemdAvailable: systemdAvailable,
    );
  }
}
