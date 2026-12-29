import 'dart:convert';

import 'package:dartssh2/dartssh2.dart';

import '../../../core/logging/app_logger.dart';
import '../models/remote_ops_models.dart';
import '../terminal_session.dart';
import 'remote_ssh_exec.dart';

/// 基于 SSH 非交互通道的远程 Systemd 服务管理服务
final class RemoteSystemdService {
  /// 禁止实例化
  RemoteSystemdService._();

  /// 规范化 Systemd 服务单元名（缺省补 `.service` 后缀）
  static String normalizeServiceUnit(String rawName) {
    final String trimmed = rawName.trim();
    if (trimmed.isEmpty) {
      return '';
    }

    if (trimmed.contains('.')) {
      return trimmed;
    }

    return '$trimmed.service';
  }

  /// 解析 `systemctl show` 多单元输出（按空行分块）
  static List<SystemdUnitInfo> parseSystemdShowOutput(String rawStdout) {
    final List<SystemdUnitInfo> units = <SystemdUnitInfo>[];
    final List<String> lines = const LineSplitter().convert(rawStdout);
    Map<String, String> current = <String, String>{};

    /// 将当前收集的键值对块转换为 [SystemdUnitInfo] 并重置缓冲
    void flushBlock() {
      final String id = (current['Id'] ?? '').trim();
      if (id.isEmpty) {
        current = <String, String>{};
        return;
      }

      int? memBytes;
      final String rawMem = (current['MemoryCurrent'] ?? '').trim();
      if (rawMem.isNotEmpty && rawMem != '[not set]') {
        final int? parsed = int.tryParse(rawMem);
        // systemd 用 uint64 最大值表示未设置限制/未采样，过滤超大哨兵值
        if (parsed != null && parsed >= 0 && parsed < (1 << 50)) {
          memBytes = parsed;
        }
      }

      units.add(
        SystemdUnitInfo(
          unitName: id,
          activeState: (current['ActiveState'] ?? 'unknown').trim(),
          subState: (current['SubState'] ?? 'unknown').trim(),
          unitFileState: (current['UnitFileState'] ?? '').trim(),
          description: (current['Description'] ?? '').trim(),
          memoryBytes: memBytes,
        ),
      );
      current = <String, String>{};
    }

    // 逐行按空行切分各个单元的属性段
    for (final String line in lines) {
      if (line.trim().isEmpty) {
        flushBlock();
        continue;
      }

      final int eqIdx = line.indexOf('=');
      if (eqIdx > 0) {
        final String key = line.substring(0, eqIdx).trim();
        final String value = line.substring(eqIdx + 1);
        current[key] = value;
      }
    }
    flushBlock();

    return units;
  }

  /// 批量查询一组关注的 Systemd 服务运行态
  static Future<List<SystemdUnitInfo>> listTrackedSystemdUnits({
    required TerminalSession session,
    required List<String> unitNames,
    bool useSudo = false,
  }) async {
    final List<String> normalized = unitNames
        .map(normalizeServiceUnit)
        .where((String s) => s.isNotEmpty)
        .toList();
    if (normalized.isEmpty) {
      return const <SystemdUnitInfo>[];
    }

    final String joinedUnits = normalized
        .map(RemoteSshExec.shellQuote)
        .join(' ');
    final SshExecResult res = await RemoteSshExec.execCommand(
      session: session,
      command:
          'systemctl show $joinedUnits '
          '--property=Id,ActiveState,SubState,UnitFileState,Description,MemoryCurrent '
          '--no-pager',
      useSudo: useSudo,
    );
    if (!res.isSuccess && res.stdoutText.trim().isEmpty) {
      throw StateError(res.errorSummary);
    }

    return parseSystemdShowOutput(res.stdoutText);
  }

  /// 解析 `systemctl list-units --type=service --all --no-pager --no-legend --plain` 输出
  static List<DiscoveredSystemdUnit> parseSystemdListUnitsOutput(
    String rawStdout,
  ) {
    final List<DiscoveredSystemdUnit> list = <DiscoveredSystemdUnit>[];
    final RegExp rowRegex = RegExp(r'^(\S+)\s+(\S+)\s+(\S+)\s+(\S+)\s*(.*)$');

    for (final String rawLine in const LineSplitter().convert(rawStdout)) {
      final String line = rawLine.trim();
      if (line.isEmpty) {
        continue;
      }

      final RegExpMatch? match = rowRegex.firstMatch(line);
      if (match == null) {
        continue;
      }

      final String rawUnit = match.group(1) ?? '';
      if (!rawUnit.endsWith('.service')) {
        continue;
      }

      final String shortName = rawUnit.substring(
        0,
        rawUnit.length - '.service'.length,
      );
      final String activeState = match.group(3) ?? '';
      final String desc = (match.group(5) ?? '').trim();
      list.add(
        DiscoveredSystemdUnit(
          unitName: shortName,
          activeState: activeState,
          description: desc,
        ),
      );
    }

    return list;
  }

  /// 扫描远程主机所有 Systemd `.service` 单元用于搜索添加
  static Future<List<DiscoveredSystemdUnit>> discoverSystemdServices({
    required TerminalSession session,
    bool useSudo = false,
  }) async {
    final SshExecResult res = await RemoteSshExec.execCommand(
      session: session,
      command:
          'systemctl list-units --type=service --all --no-pager --no-legend --plain',
      useSudo: useSudo,
    );
    if (!res.isSuccess && res.stdoutText.trim().isEmpty) {
      throw StateError(res.errorSummary);
    }

    return parseSystemdListUnitsOutput(res.stdoutText);
  }

  /// 对指定 Systemd 服务执行启动、停止、重启或重载操作
  static Future<void> runSystemdAction({
    required TerminalSession session,
    required String unitName,
    required String action,
    bool useSudo = false,
  }) async {
    const Set<String> allowed = <String>{'start', 'stop', 'restart', 'reload'};
    if (!allowed.contains(action)) {
      throw ArgumentError.value(action, 'action', 'Unsupported systemd action');
    }

    final String unit = normalizeServiceUnit(unitName);
    final SshExecResult res = await RemoteSshExec.execCommand(
      session: session,
      command: 'systemctl $action ${RemoteSshExec.shellQuote(unit)}',
      useSudo: useSudo,
      timeout: const Duration(seconds: 25),
    );
    if (!res.isSuccess) {
      throw StateError(res.errorSummary);
    }

    AppLogger.info(
      modulePath: 'features/terminal/data',
      className: 'RemoteSystemdService',
      methodName: 'runSystemdAction',
      message: 'Executed systemd unit action.',
      params: <String, Object?>{'unit': unit, 'action': action},
    );
  }

  /// 拉取指定 Systemd 服务最近的 `journalctl` 日志
  static Future<String> fetchSystemdLogs({
    required TerminalSession session,
    required String unitName,
    int tailLines = 120,
    bool useSudo = false,
  }) async {
    final String unit = normalizeServiceUnit(unitName);
    final SshExecResult res = await RemoteSshExec.execCommand(
      session: session,
      command:
          'journalctl -u ${RemoteSshExec.shellQuote(unit)} -n $tailLines --no-pager',
      useSudo: useSudo,
      timeout: const Duration(seconds: 15),
    );
    if (!res.isSuccess && res.stdoutText.trim().isEmpty) {
      throw StateError(res.errorSummary);
    }

    return res.stdoutText.isNotEmpty ? res.stdoutText : res.stderrText;
  }

  /// 打开指定 Systemd 服务的实时流式 `journalctl` 日志通道（由调用方关闭返回的 [SSHSession]）
  static Future<SSHSession> openSystemdLogStream({
    required TerminalSession session,
    required String unitName,
    int tailLines = 80,
    bool useSudo = false,
  }) {
    final String unit = normalizeServiceUnit(unitName);
    final String cmd =
        'journalctl -u ${RemoteSshExec.shellQuote(unit)} -f -n $tailLines --no-pager';
    return RemoteSshExec.openStream(
      session: session,
      command: cmd,
      useSudo: useSudo,
    );
  }
}
