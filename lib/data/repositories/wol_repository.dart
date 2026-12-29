import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/logging/app_logger.dart';
import '../../core/storage/app_storage.dart';
import '../models/wol_device.dart';

/// 局域网唤醒设备与可选 SecureON 密码持久化仓库
///
/// 设备基础信息原子写入 `wol_devices_v1.json`；可选 SecureON 密码按设备 ID
/// 隔离存储在 Android Keystore 中，确保明文密码不落盘普通 JSON 或统一配置包。
class WolRepository {
  /// 构造局域网唤醒设备仓库
  WolRepository({
    required this._storage,
    FlutterSecureStorage? secureStorage,
  }) : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  /// 设备清单本地持久化文件名
  static const String storageFileName = 'wol_devices_v1.json';

  /// 当前本地存储 Schema 版本号
  static const int currentSchemaVersion = 1;

  /// SecureON 密码安全存储键前缀
  static const String _secureOnKeyPrefix = 'wol_secureon_';

  /// 底层原子文件存储实例
  final AppStorage _storage;

  /// 系统安全存储（Android Keystore 加密）
  final FlutterSecureStorage _secureStorage;

  /// 加载全部已保存的局域网唤醒设备（按 `order` 升序）
  Future<List<WolDevice>> loadDevices() async {
    try {
      final Map<String, dynamic>? stored = await _storage.readJsonObject(
        storageFileName,
      );
      if (stored == null) {
        return const <WolDevice>[];
      }

      final Object? rawList = stored['devices'];
      if (rawList is! List<dynamic>) {
        return const <WolDevice>[];
      }

      final List<WolDevice> devices = <WolDevice>[];
      for (final Object? entry in rawList) {
        if (entry is Map<String, dynamic>) {
          try {
            devices.add(WolDevice.fromJson(entry));
          } catch (error) {
            AppLogger.warn(
              modulePath: 'data/repositories',
              className: 'WolRepository',
              methodName: 'loadDevices',
              message: 'Skipped malformed WoL device entry.',
              params: <String, Object?>{'error': error.toString()},
            );
          }
        }
      }

      devices.sort((WolDevice a, WolDevice b) => a.order.compareTo(b.order));
      return devices;
    } catch (error) {
      AppLogger.warn(
        modulePath: 'data/repositories',
        className: 'WolRepository',
        methodName: 'loadDevices',
        message: 'Failed to load WoL devices, falling back to empty list.',
        params: <String, Object?>{'error': error.toString()},
      );
      return const <WolDevice>[];
    }
  }

  /// 原子持久化全部局域网唤醒设备列表
  Future<void> saveDevices(List<WolDevice> devices) async {
    await _storage.writeJsonObject(storageFileName, <String, dynamic>{
      'schemaVersion': currentSchemaVersion,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
      'devices': devices
          .map((WolDevice item) => item.toJson(includeLocalRuntime: true))
          .toList(),
    });
  }

  /// 读取指定设备保存在 Keystore 中的 SecureON 密码，未配置时返回 `null`
  Future<String?> readSecureOnPassword(String deviceId) async {
    try {
      final String? value = await _secureStorage.read(
        key: '$_secureOnKeyPrefix$deviceId',
      );
      if (value == null || value.trim().isEmpty) {
        return null;
      }

      return value.trim();
    } catch (error) {
      AppLogger.warn(
        modulePath: 'data/repositories',
        className: 'WolRepository',
        methodName: 'readSecureOnPassword',
        message: 'Failed to read SecureON password from secure storage.',
        params: <String, Object?>{
          'deviceId': deviceId,
          'error': error.toString(),
        },
      );
      return null;
    }
  }

  /// 写入或清空指定设备的 SecureON 密码（传入空串或 `null` 时移除）
  Future<void> saveSecureOnPassword(String deviceId, String? password) async {
    final String trimmed = (password ?? '').trim();
    if (trimmed.isEmpty) {
      await deleteSecureOnPassword(deviceId);
      return;
    }

    await _secureStorage.write(
      key: '$_secureOnKeyPrefix$deviceId',
      value: trimmed,
    );
  }

  /// 删除指定设备在 Keystore 中的 SecureON 密码
  Future<void> deleteSecureOnPassword(String deviceId) async {
    try {
      await _secureStorage.delete(key: '$_secureOnKeyPrefix$deviceId');
    } catch (error) {
      AppLogger.warn(
        modulePath: 'data/repositories',
        className: 'WolRepository',
        methodName: 'deleteSecureOnPassword',
        message: 'Failed to delete SecureON password from secure storage.',
        params: <String, Object?>{
          'deviceId': deviceId,
          'error': error.toString(),
        },
      );
    }
  }
}
