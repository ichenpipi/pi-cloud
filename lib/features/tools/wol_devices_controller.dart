import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/di_providers.dart';
import '../../core/utils/id_generator.dart';
import '../../core/widgets/reorderable_helpers.dart';
import '../../data/models/wol_device.dart';
import '../../data/repositories/wol_repository.dart';

/// 局域网唤醒设备清单状态控制器
///
/// 串行维护 WoL 设备的增删改、拖拽排序、最近唤醒时间记录以及 Keystore SecureON 密码同步。
class WolDevicesNotifier extends AsyncNotifier<List<WolDevice>> {
  /// 串行写队列尾指针，防止并发操作覆盖彼此状态
  Future<void> _mutationQueue = Future<void>.value();

  @override
  Future<List<WolDevice>> build() async {
    return ref.read(wolRepositoryProvider).loadDevices();
  }

  /// 将写操作接入串行执行队列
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

  /// 新增局域网唤醒设备并按需写入 SecureON 密码
  Future<WolDevice> addDevice({
    required String name,
    required String macAddress,
    required WolMode mode,
    String broadcastAddress = WolDevice.defaultBroadcastAddress,
    int port = WolDevice.defaultPort,
    int packetCount = WolDevice.defaultPacketCount,
    String? sshHostId,
    WolRelayMethod relayMethod = WolRelayMethod.autoTool,
    String relayInterface = '',
    String customCommand = '',
    String probeHost = '',
    int? probePort,
    String? probeSshHostId,
    String note = '',
    String? secureOnPassword,
  }) {
    return _enqueueMutation<WolDevice>(() async {
      final List<WolDevice> current = await future;
      final String id = IdGenerator.uuidV4();
      final WolDevice created = WolDevice(
        id: id,
        name: name.trim(),
        macAddress: macAddress.trim().toUpperCase(),
        mode: mode,
        broadcastAddress: broadcastAddress.trim().isEmpty
            ? WolDevice.defaultBroadcastAddress
            : broadcastAddress.trim(),
        port: port.clamp(1, 65535),
        packetCount: packetCount.clamp(1, WolDevice.maxPacketCount),
        sshHostId: (sshHostId ?? '').trim().isEmpty ? null : sshHostId!.trim(),
        relayMethod: relayMethod,
        relayInterface: relayInterface.trim(),
        customCommand: customCommand.trim(),
        probeHost: probeHost.trim(),
        probePort: probePort,
        probeSshHostId: (probeSshHostId ?? '').trim().isEmpty
            ? null
            : probeSshHostId!.trim(),
        note: note.trim(),
        order: current.length,
      );

      final WolRepository repo = ref.read(wolRepositoryProvider);
      if (secureOnPassword != null && secureOnPassword.trim().isNotEmpty) {
        await repo.saveSecureOnPassword(id, secureOnPassword);
      }

      final List<WolDevice> next = <WolDevice>[...current, created];
      await repo.saveDevices(next);
      state = AsyncData<List<WolDevice>>(next);
      return created;
    });
  }

  /// 更新已有唤醒设备配置；[clearSecureOnPassword] 为真时清除已存 SecureON 密码，
  /// [updatedSecureOnPassword] 非空时覆盖写入新密码
  Future<void> updateDevice({
    required WolDevice updated,
    String? updatedSecureOnPassword,
    bool clearSecureOnPassword = false,
  }) {
    return _enqueueMutation<void>(() async {
      final List<WolDevice> current = await future;
      final WolRepository repo = ref.read(wolRepositoryProvider);

      if (clearSecureOnPassword) {
        await repo.deleteSecureOnPassword(updated.id);
      } else if (updatedSecureOnPassword != null &&
          updatedSecureOnPassword.trim().isNotEmpty) {
        await repo.saveSecureOnPassword(updated.id, updatedSecureOnPassword);
      }

      final List<WolDevice> next = current
          .map((WolDevice item) => item.id == updated.id ? updated : item)
          .toList();
      await repo.saveDevices(next);
      state = AsyncData<List<WolDevice>>(next);
    });
  }

  /// 记录指定设备最近一次触发唤醒的 UTC 时间戳
  Future<void> recordWakeTimestamp(String deviceId) {
    return _enqueueMutation<void>(() async {
      final List<WolDevice> current = await future;
      final String nowIso = DateTime.now().toUtc().toIso8601String();
      bool changed = false;
      final List<WolDevice> next = current.map((WolDevice item) {
        if (item.id == deviceId) {
          changed = true;
          return item.copyWith(lastWokenAtIso: nowIso);
        }

        return item;
      }).toList();

      if (!changed) {
        return;
      }

      await ref.read(wolRepositoryProvider).saveDevices(next);
      state = AsyncData<List<WolDevice>>(next);
    });
  }

  /// 删除指定唤醒设备并同步清除其 Keystore 中的 SecureON 密码
  Future<void> deleteDevice(String deviceId) {
    return _enqueueMutation<void>(() async {
      final List<WolDevice> current = await future;
      final List<WolDevice> remaining = <WolDevice>[];
      for (final WolDevice item in current) {
        if (item.id != deviceId) {
          remaining.add(item.copyWith(order: remaining.length));
        }
      }

      final WolRepository repo = ref.read(wolRepositoryProvider);
      await repo.deleteSecureOnPassword(deviceId);
      await repo.saveDevices(remaining);
      state = AsyncData<List<WolDevice>>(remaining);
    });
  }

  /// 按拖拽起止下标重排唤醒设备顺序并持久化
  Future<void> reorderDevices(int oldIndex, int newIndex) {
    return _enqueueMutation<void>(() async {
      final List<WolDevice> current = await future;
      final List<WolDevice>? reordered = reorderListItem<WolDevice>(
        current,
        oldIndex,
        newIndex,
      );
      if (reordered == null) {
        return;
      }

      final List<WolDevice> reindexed = <WolDevice>[
        for (int i = 0; i < reordered.length; i += 1)
          reordered[i].copyWith(order: i),
      ];
      await ref.read(wolRepositoryProvider).saveDevices(reindexed);
      state = AsyncData<List<WolDevice>>(reindexed);
    });
  }
}

/// 局域网唤醒设备列表 Provider
final AsyncNotifierProvider<WolDevicesNotifier, List<WolDevice>>
wolDevicesProvider =
    AsyncNotifierProvider<WolDevicesNotifier, List<WolDevice>>(
      WolDevicesNotifier.new,
    );
