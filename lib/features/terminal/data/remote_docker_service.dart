import 'dart:convert';

import 'package:dartssh2/dartssh2.dart';

import '../../../core/logging/app_logger.dart';
import '../models/remote_ops_models.dart';
import '../terminal_session.dart';
import 'remote_ssh_exec.dart';

/// 基于 SSH 非交互通道的远程 Docker 容器运维服务
final class RemoteDockerService {
  /// 禁止实例化
  RemoteDockerService._();

  /// 解析 `docker ps -a --format '{{json .}}'` 的逐行 JSON 输出
  static List<DockerContainerInfo> parseDockerPsJsonLines(String rawStdout) {
    final List<DockerContainerInfo> result = <DockerContainerInfo>[];

    // 逐行解析 JSON 容器摘要并跳过非 JSON 噪声输出
    for (final String rawLine in const LineSplitter().convert(rawStdout)) {
      final String line = rawLine.trim();
      if (line.isEmpty || !line.startsWith('{')) {
        continue;
      }

      try {
        final Object? decoded = jsonDecode(line);
        if (decoded is! Map<String, dynamic>) {
          continue;
        }

        final String id = (decoded['ID'] as String?) ?? '';
        final String name = (decoded['Names'] as String?) ?? id;
        final String image = (decoded['Image'] as String?) ?? '';
        final String state = (decoded['State'] as String?) ?? 'unknown';
        final String statusText = (decoded['Status'] as String?) ?? state;
        final String ports = (decoded['Ports'] as String?) ?? '';

        result.add(
          DockerContainerInfo(
            id: id,
            name: name,
            image: image,
            state: state,
            statusText: statusText,
            ports: ports,
          ),
        );
      } catch (_) {
        // 跳过格式异常的输出行
      }
    }

    // 运行中容器排在前面，同组按容器名称升序排列
    result.sort((DockerContainerInfo a, DockerContainerInfo b) {
      if (a.isRunning != b.isRunning) {
        return a.isRunning ? -1 : 1;
      }

      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return result;
  }

  /// 解析 `docker stats --no-stream --format '{{json .}}'` 的逐行 JSON 输出
  static Map<String, DockerContainerStats> parseDockerStatsJsonLines(
    String rawStdout,
  ) {
    final Map<String, DockerContainerStats> statsMap =
        <String, DockerContainerStats>{};
    for (final String rawLine in const LineSplitter().convert(rawStdout)) {
      final String line = rawLine.trim();
      if (line.isEmpty || !line.startsWith('{')) {
        continue;
      }

      try {
        final Object? decoded = jsonDecode(line);
        if (decoded is! Map<String, dynamic>) {
          continue;
        }

        final String name = (decoded['Name'] as String?)?.trim() ?? '';
        if (name.isEmpty) {
          continue;
        }

        statsMap[name] = DockerContainerStats(
          name: name,
          cpuPercent: (decoded['CPUPerc'] as String?) ?? '',
          memoryUsage: (decoded['MemUsage'] as String?) ?? '',
        );
      } catch (_) {
        // 跳过格式异常的输出行
      }
    }

    return statsMap;
  }

  /// 拉取远程主机全部 Docker 容器列表（可选附带瞬时 CPU 与内存占用）
  static Future<List<DockerContainerInfo>> listDockerContainers({
    required TerminalSession session,
    bool useSudo = false,
    bool includeStats = false,
  }) async {
    // 查询容器主列表
    final SshExecResult psRes = await RemoteSshExec.execCommand(
      session: session,
      command: "docker ps -a --format '{{json .}}'",
      useSudo: useSudo,
    );
    if (!psRes.isSuccess) {
      throw StateError(psRes.errorSummary);
    }

    List<DockerContainerInfo> containers = parseDockerPsJsonLines(
      psRes.stdoutText,
    );

    // 按需补拉运行中容器的瞬时资源占用，统计失败不阻断列表展示
    if (includeStats &&
        containers.any((DockerContainerInfo item) => item.isRunning)) {
      try {
        final SshExecResult statsRes = await RemoteSshExec.execCommand(
          session: session,
          command: "docker stats --no-stream --format '{{json .}}'",
          useSudo: useSudo,
          timeout: const Duration(seconds: 15),
        );
        if (statsRes.isSuccess) {
          final Map<String, DockerContainerStats> statsMap =
              parseDockerStatsJsonLines(statsRes.stdoutText);
          containers = containers.map((DockerContainerInfo item) {
            final DockerContainerStats? stat = statsMap[item.name];
            if (stat == null) {
              return item;
            }

            return item.copyWithStats(
              cpuPercent: stat.cpuPercent,
              memoryUsage: stat.memoryUsage,
            );
          }).toList();
        }
      } catch (_) {
        // 忽略资源统计拉取失败，保留容器主列表
      }
    }

    return containers;
  }

  /// 对指定 Docker 容器执行启停或重启操作
  static Future<void> runDockerAction({
    required TerminalSession session,
    required String containerName,
    required String action,
    bool useSudo = false,
  }) async {
    const Set<String> allowed = <String>{'start', 'stop', 'restart'};
    if (!allowed.contains(action)) {
      throw ArgumentError.value(action, 'action', 'Unsupported docker action');
    }

    final SshExecResult res = await RemoteSshExec.execCommand(
      session: session,
      command: 'docker $action ${RemoteSshExec.shellQuote(containerName)}',
      useSudo: useSudo,
      timeout: const Duration(seconds: 25),
    );
    if (!res.isSuccess) {
      throw StateError(res.errorSummary);
    }

    AppLogger.info(
      modulePath: 'features/terminal/data',
      className: 'RemoteDockerService',
      methodName: 'runDockerAction',
      message: 'Executed docker container action.',
      params: <String, Object?>{
        'container': containerName,
        'action': action,
      },
    );
  }

  /// 拉取指定 Docker 容器近期日志文本
  static Future<String> fetchDockerLogs({
    required TerminalSession session,
    required String containerName,
    int tailLines = 150,
    bool useSudo = false,
  }) async {
    final SshExecResult res = await RemoteSshExec.execCommand(
      session: session,
      command:
          'docker logs --tail $tailLines --timestamps '
          '${RemoteSshExec.shellQuote(containerName)}',
      useSudo: useSudo,
      timeout: const Duration(seconds: 15),
    );
    if (!res.isSuccess && res.stdoutText.isEmpty && res.stderrText.isEmpty) {
      throw StateError(res.errorSummary);
    }

    // docker logs 会把部分容器日志输出至 stderr，需要合并展示
    if (res.stdoutText.isNotEmpty && res.stderrText.isNotEmpty) {
      return '${res.stdoutText}\n${res.stderrText}';
    }

    return res.stdoutText.isNotEmpty ? res.stdoutText : res.stderrText;
  }

  /// 打开 Docker 容器实时流式日志通道（由调用方关闭返回的 [SSHSession]）
  static Future<SSHSession> openDockerLogStream({
    required TerminalSession session,
    required String containerName,
    int tailLines = 80,
    bool useSudo = false,
  }) {
    final String cmd =
        'docker logs -f --tail $tailLines --timestamps '
        '${RemoteSshExec.shellQuote(containerName)}';
    return RemoteSshExec.openStream(
      session: session,
      command: cmd,
      useSudo: useSudo,
    );
  }

  /// 生成一键进入容器交互式 Shell 的命令文本
  static String buildDockerExecCommand(String containerName) {
    final String quoted = RemoteSshExec.shellQuote(containerName);
    return "docker exec -it $quoted sh -c 'command -v bash >/dev/null 2>&1 && exec bash || exec sh'";
  }
}
