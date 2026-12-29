import '../../../core/l10n/app_l10n.dart';

export 'remote_system_info.dart';

/// 单次非交互 SSH 命令执行结果
class SshExecResult {
  /// 构造命令执行结果
  const SshExecResult({
    required this.exitCode,
    required this.stdoutText,
    required this.stderrText,
  });

  /// 远程进程退出码（`0` 表示成功）
  final int exitCode;

  /// 标准输出文本
  final String stdoutText;

  /// 标准错误文本
  final String stderrText;

  /// 是否成功退出
  bool get isSuccess => exitCode == 0;

  /// 返回优先用于展示的错误消息
  String get errorSummary {
    final String err = stderrText.trim();
    if (err.isNotEmpty) {
      return err;
    }

    final String out = stdoutText.trim();
    if (out.isNotEmpty) {
      return out;
    }

    return AppL10n.current.opsExitCode(exitCode);
  }
}

/// Docker 容器运行状态摘要
class DockerContainerInfo {
  /// 构造容器摘要对象
  const DockerContainerInfo({
    required this.id,
    required this.name,
    required this.image,
    required this.state,
    required this.statusText,
    required this.ports,
    this.cpuPercent = '',
    this.memoryUsage = '',
  });

  /// 容器短 ID
  final String id;

  /// 容器名称
  final String name;

  /// 镜像名称与标签
  final String image;

  /// 状态枚举字符串（如 `running`、`exited`、`restarting`）
  final String state;

  /// 人类可读状态（如 `Up 5 days (healthy)`）
  final String statusText;

  /// 端口映射摘要
  final String ports;

  /// 可选 CPU 占比文本（如 `1.24%`）
  final String cpuPercent;

  /// 可选内存占用文本（如 `42MiB / 2GiB`）
  final String memoryUsage;

  /// 是否处于运行中状态
  bool get isRunning => state.toLowerCase() == 'running';

  /// 返回附加资源占用后的副本
  DockerContainerInfo copyWithStats({
    String? cpuPercent,
    String? memoryUsage,
  }) {
    return DockerContainerInfo(
      id: id,
      name: name,
      image: image,
      state: state,
      statusText: statusText,
      ports: ports,
      cpuPercent: cpuPercent ?? this.cpuPercent,
      memoryUsage: memoryUsage ?? this.memoryUsage,
    );
  }
}

/// 单容器瞬时资源占用快照
class DockerContainerStats {
  /// 构造容器资源快照
  const DockerContainerStats({
    required this.name,
    required this.cpuPercent,
    required this.memoryUsage,
  });

  /// 容器名称
  final String name;

  /// CPU 占比文本
  final String cpuPercent;

  /// 内存占用文本
  final String memoryUsage;
}

/// Systemd 服务单元状态摘要
class SystemdUnitInfo {
  /// 构造 Systemd 服务摘要
  const SystemdUnitInfo({
    required this.unitName,
    required this.activeState,
    required this.subState,
    required this.unitFileState,
    required this.description,
    this.memoryBytes,
  });

  /// 服务单元名称（如 `nginx.service`）
  final String unitName;

  /// 激活状态（`active`、`inactive`、`failed`、`activating` 等）
  final String activeState;

  /// 子状态（`running`、`dead`、`exited`、`failed` 等）
  final String subState;

  /// 开机自启配置态（`enabled`、`disabled`、`static` 等）
  final String unitFileState;

  /// 服务描述文本
  final String description;

  /// 当前常驻内存字节数（未上报或无限制时为 `null`）
  final int? memoryBytes;

  /// 简短显示名（去掉 `.service` 后缀）
  String get shortName {
    if (unitName.endsWith('.service')) {
      return unitName.substring(0, unitName.length - '.service'.length);
    }

    return unitName;
  }

  /// 是否正在活跃运行
  bool get isActive => activeState.toLowerCase() == 'active';

  /// 是否处于异常失败状态
  bool get isFailed => activeState.toLowerCase() == 'failed';
}

/// 主机已安装的单个 Systemd 服务条目（用于扫描添加）
class DiscoveredSystemdUnit {
  /// 构造扫描服务条目
  const DiscoveredSystemdUnit({
    required this.unitName,
    required this.activeState,
    required this.description,
  });

  /// 服务短名（去掉 `.service` 后缀）
  final String unitName;

  /// 当前运行态
  final String activeState;

  /// 描述说明
  final String description;
}
