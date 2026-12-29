import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../data/models/beszel_system.dart';
import '../../../data/models/ssh_host.dart';
import '../../terminal/remote_ops_page.dart';
import '../../terminal/sftp_browser_page.dart';
import '../../terminal/widgets/host_key_verify_dialog.dart';

/// 监控服务器联动运维工具类型枚举
enum MonitorSshToolKind {
  /// 原生交互 SSH 终端
  ssh,

  /// SFTP 远程文件浏览器
  sftp,

  /// 容器、Systemd 服务、定时任务与系统快览面板
  remoteOps,
}

/// 监控页面与监控详情页共享的 SSH 主机绑定与工具跳转启动器
///
/// 统一托管未绑定主机时的底部选择抽屉、绑定关系落盘及 SSH/SFTP/远程运维页拉起逻辑。
final class MonitorSshLauncher {
  /// 禁止实例化
  MonitorSshLauncher._();

  /// 弹窗选择并绑定指定监控服务器对应的 SSH 主机
  static Future<SshHost?> pickAndBindSshHost({
    required BuildContext context,
    required WidgetRef ref,
    required BeszelSystem system,
    required List<SshHost> allHosts,
    required String sheetTitle,
  }) async {
    // 尚未配置任何 SSH 主机时直接提示引导
    if (allHosts.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.monitorConfigureSshFirst)),
        );
      }
      return null;
    }

    // 弹出底部抽屉供用户选择对应主机
    final SshHost? picked = await showModalBottomSheet<SshHost>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: <Widget>[
                    Text(
                      sheetTitle,
                      style: Theme.of(sheetContext).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              for (final SshHost host in allHosts)
                ListTile(
                  leading: const Icon(Icons.terminal_rounded),
                  title: Text(host.displayTitle),
                  subtitle: Text(host.connectionSummary),
                  onTap: () => Navigator.of(sheetContext).pop(host),
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );

    if (picked == null) {
      return null;
    }

    // 持久化新的监控服务器与 SSH 主机绑定关系
    await ref
        .read(beszelMonitorProvider.notifier)
        .bindSshHost(systemId: system.id, sshHostId: picked.id);
    return picked;
  }

  /// 解析目标主机并启动对应的 SSH、SFTP 或远程运维工具页面
  static Future<void> launchTool({
    required BuildContext context,
    required WidgetRef ref,
    required BeszelSystem system,
    required SshHost? matchedHost,
    required List<SshHost> allHosts,
    required MonitorSshToolKind tool,
    required String pickerTitle,
    bool popToRootOnSsh = false,
  }) async {
    // 未自动匹配到主机时引导手工选择并保存绑定
    final SshHost? target =
        matchedHost ??
        await pickAndBindSshHost(
          context: context,
          ref: ref,
          system: system,
          allHosts: allHosts,
          sheetTitle: pickerTitle,
        );
    if (target == null || !context.mounted) {
      return;
    }

    // 按工具类型跳转至目标交互视图
    if (tool == MonitorSshToolKind.ssh) {
      ref
          .read(navigationIndexProvider.notifier)
          .setIndex(AppTabIndex.terminal);
      if (popToRootOnSsh) {
        Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
      }
      await ref
          .read(terminalWorkspaceProvider.notifier)
          .connectHost(
            target,
            onHostKeyMismatch: buildHostKeyMismatchConfirmCallback(context),
          );
      return;
    }

    if (tool == MonitorSshToolKind.sftp) {
      await SftpBrowserPage.openForHost(
        context,
        host: target,
        connectSession: () {
          return ref
              .read(terminalWorkspaceProvider.notifier)
              .connectHost(
                target,
                onHostKeyMismatch: buildHostKeyMismatchConfirmCallback(context),
                switchToTerminalView: false,
              );
        },
      );
      return;
    }

    await RemoteOpsPage.openForHost(
      context,
      host: target,
      connectSession: () {
        return ref
            .read(terminalWorkspaceProvider.notifier)
            .connectHost(
              target,
              onHostKeyMismatch: buildHostKeyMismatchConfirmCallback(context),
              switchToTerminalView: false,
            );
      },
    );
  }
}
