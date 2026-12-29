import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/utils/id_generator.dart';
import '../../core/widgets/reorderable_helpers.dart';
import '../../data/models/ssh_host.dart';
import '../../data/models/terminal_snippet.dart';
import '../../data/repositories/terminal_repository.dart';

/// SSH 主机清单状态控制器
class SshHostsNotifier extends AsyncNotifier<List<SshHost>> {
  /// 串行变更队列尾指针，防止并发 TOFU 写回或连续编辑覆盖彼此快照
  Future<void> _mutationQueue = Future<void>.value();

  /// 将主机写操作接入串行队列
  Future<T> _enqueueMutation<T>(Future<T> Function() action) {
    final Completer<T> completer = Completer<T>();
    _mutationQueue = _mutationQueue.then((_) async {
      try {
        final T result = await action();
        completer.complete(result);
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  @override
  Future<List<SshHost>> build() async {
    return ref.read(terminalRepositoryProvider).loadHosts();
  }

  /// 校验 SSH 主机别名在现有主机列表中唯一（去首尾空白且忽略大小写）
  void _assertUniqueHostName(
    List<SshHost> existing,
    String candidateName, {
    String? excludeId,
  }) {
    final String normalized = candidateName.trim().toLowerCase();
    final bool duplicate = existing.any(
      (SshHost item) =>
          item.id != excludeId && item.name.trim().toLowerCase() == normalized,
    );
    if (duplicate) {
      throw FormatException(AppL10n.current.sshHostAliasDuplicate);
    }
  }

  /// 新增 SSH 主机并将敏感凭据写入 Keystore
  Future<SshHost> addHost({
    required String name,
    required String badge,
    required int colorValue,
    required String host,
    required int port,
    required String username,
    required SshAuthType authType,
    required SshHostCredential credential,
    String? jumpHostId,
    String note = '',
  }) {
    return _enqueueMutation<SshHost>(() async {
      final List<SshHost> current = await future;
      final String trimmedName = name.trim();
      _assertUniqueHostName(current, trimmedName);

      final String id = IdGenerator.uuidV4();
      final String? cleanJumpHostId =
          (jumpHostId ?? '').trim().isEmpty ? null : jumpHostId!.trim();
      final SshHost created = SshHost(
        id: id,
        name: trimmedName,
        badge: badge.trim().toUpperCase(),
        colorValue: colorValue,
        host: host.trim(),
        port: port,
        username: username.trim(),
        authType: authType,
        jumpHostId: cleanJumpHostId,
        note: note.trim(),
        order: current.length,
      );

      final TerminalRepository repo = ref.read(terminalRepositoryProvider);
      await repo.saveCredential(id, credential);
      final List<SshHost> next = <SshHost>[...current, created];
      await repo.saveHosts(next);
      state = AsyncData<List<SshHost>>(next);
      return created;
    });
  }

  /// 更新 SSH 主机信息，按需覆盖或增量合并 Keystore 中的凭据
  Future<void> updateHost({
    required SshHost updated,
    SshHostCredential? updatedCredential,
  }) {
    return _enqueueMutation<void>(() async {
      final List<SshHost> current = await future;
      _assertUniqueHostName(current, updated.name, excludeId: updated.id);

      final TerminalRepository repo = ref.read(terminalRepositoryProvider);
      if (updatedCredential != null) {
        SshHostCredential resolved = updatedCredential;

        // 编辑私钥主机时若仅补填/修改保护口令而未重新选择私钥，保留原私钥内容
        if (updated.authType == SshAuthType.privateKey &&
            !updatedCredential.hasPrivateKey &&
            updatedCredential.passphrase.isNotEmpty) {
          final SshHostCredential? existing = await repo.readCredential(
            updated.id,
          );
          if (existing != null && existing.hasPrivateKey) {
            resolved = SshHostCredential(
              password: existing.password,
              privateKeyPem: existing.privateKeyPem,
              passphrase: updatedCredential.passphrase,
            );
          }
        }

        await repo.saveCredential(updated.id, resolved);
      }

      final SshHost normalizedUpdated = updated.copyWith(
        name: updated.name.trim(),
        badge: updated.badge.trim().toUpperCase(),
        host: updated.host.trim(),
        username: updated.username.trim(),
        note: updated.note.trim(),
      );
      final List<SshHost> next = current
          .map((SshHost item) => item.id == updated.id ? normalizedUpdated : item)
          .toList();
      await repo.saveHosts(next);
      state = AsyncData<List<SshHost>>(next);
    });
  }

  /// 记录或更新指定主机已信任的公钥指纹（TOFU）
  Future<void> saveTrustedHostKey({
    required String hostId,
    required String keyType,
    required String fingerprint,
  }) {
    return _enqueueMutation<void>(() async {
      final List<SshHost> current = await future;
      final List<SshHost> next = current.map((SshHost item) {
        if (item.id == hostId) {
          return item.copyWith(
            trustedHostKeyType: keyType,
            trustedFingerprint: fingerprint,
          );
        }

        return item;
      }).toList();
      await ref.read(terminalRepositoryProvider).saveHosts(next);
      state = AsyncData<List<SshHost>>(next);
    });
  }

  /// 删除 SSH 主机并同步清除其 Keystore 凭据与关联隧道、书签、关注服务及监控绑定
  Future<void> deleteHost(String hostId) {
    return _enqueueMutation<void>(() async {
      final List<SshHost> current = await future;
      final List<SshHost> remaining = <SshHost>[];
      for (final SshHost item in current) {
        if (item.id != hostId) {
          remaining.add(
            item.copyWith(
              order: remaining.length,
              clearJumpHostId: item.jumpHostId == hostId,
            ),
          );
        }
      }

      final TerminalRepository repo = ref.read(terminalRepositoryProvider);
      await repo.deleteCredential(hostId);
      await repo.deleteHostConfigs(hostId);
      await repo.saveHosts(remaining);
      state = AsyncData<List<SshHost>>(remaining);

      // 级联停止并清理关联端口转发规则与监控绑定
      await ref.read(sshTunnelsProvider.notifier).deleteRulesForHost(hostId);
      await ref.read(beszelMonitorProvider.notifier).unbindSshHost(hostId);
    });
  }

  /// 按拖拽起止下标重排 SSH 主机顺序并持久化
  Future<void> reorderHosts(int oldIndex, int newIndex) {
    return _enqueueMutation<void>(() async {
      // 计算拖拽重排后的主机序列
      final List<SshHost> current = await future;
      final List<SshHost>? reordered = reorderListItem<SshHost>(
        current,
        oldIndex,
        newIndex,
      );
      if (reordered == null) {
        return;
      }

      // 连续重编展示序号并落盘同步状态
      final List<SshHost> reindexed = <SshHost>[
        for (int i = 0; i < reordered.length; i += 1)
          reordered[i].copyWith(order: i),
      ];
      await ref.read(terminalRepositoryProvider).saveHosts(reindexed);
      state = AsyncData<List<SshHost>>(reindexed);
    });
  }
}

/// SSH 主机清单 Provider
final AsyncNotifierProvider<SshHostsNotifier, List<SshHost>> sshHostsProvider =
    AsyncNotifierProvider<SshHostsNotifier, List<SshHost>>(
      SshHostsNotifier.new,
    );

/// 终端常用指令控制器
class TerminalSnippetsNotifier extends AsyncNotifier<List<TerminalSnippet>> {
  /// 串行变更队列尾指针
  Future<void> _mutationQueue = Future<void>.value();

  /// 将常用指令写操作接入串行队列
  Future<void> _enqueueMutation(Future<void> Function() action) {
    final Completer<void> completer = Completer<void>();
    _mutationQueue = _mutationQueue.then((_) async {
      try {
        await action();
        completer.complete();
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  @override
  Future<List<TerminalSnippet>> build() async {
    return ref.read(terminalRepositoryProvider).loadSnippets();
  }

  /// 新增常用指令
  Future<void> addSnippet({
    required String title,
    required String command,
    required bool autoExecute,
  }) {
    return _enqueueMutation(() async {
      final List<TerminalSnippet> current = await future;
      final TerminalSnippet created = TerminalSnippet(
        id: IdGenerator.uuidV4(),
        title: title.trim(),
        command: command.trim(),
        autoExecute: autoExecute,
      );
      final List<TerminalSnippet> next = <TerminalSnippet>[...current, created];
      await ref.read(terminalRepositoryProvider).saveSnippets(next);
      state = AsyncData<List<TerminalSnippet>>(next);
    });
  }

  /// 删除常用指令
  Future<void> deleteSnippet(String snippetId) {
    return _enqueueMutation(() async {
      final List<TerminalSnippet> current = await future;
      final List<TerminalSnippet> next = current
          .where((TerminalSnippet item) => item.id != snippetId)
          .toList();
      await ref.read(terminalRepositoryProvider).saveSnippets(next);
      state = AsyncData<List<TerminalSnippet>>(next);
    });
  }

  /// 按拖拽起止下标重排常用指令顺序并持久化
  Future<void> reorderSnippets(int oldIndex, int newIndex) {
    return _enqueueMutation(() async {
      // 计算拖拽重排后的指令序列
      final List<TerminalSnippet> current = await future;
      final List<TerminalSnippet>? reordered = reorderListItem<TerminalSnippet>(
        current,
        oldIndex,
        newIndex,
      );
      if (reordered == null) {
        return;
      }

      // 持久化并刷新内存列表
      await ref.read(terminalRepositoryProvider).saveSnippets(reordered);
      state = AsyncData<List<TerminalSnippet>>(reordered);
    });
  }
}

/// 终端常用指令 Provider
final AsyncNotifierProvider<TerminalSnippetsNotifier, List<TerminalSnippet>>
terminalSnippetsProvider =
    AsyncNotifierProvider<TerminalSnippetsNotifier, List<TerminalSnippet>>(
      TerminalSnippetsNotifier.new,
    );
