import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/logging/app_logger.dart';
import '../../core/storage/app_storage.dart';
import '../models/app_settings.dart';

/// 应用设置持久化仓库
///
/// 常规偏好保存在本地 JSON 文件中，生物识别锁开关同步镜像到系统安全存储，
/// 防止普通配置文件被篡改绕过锁屏设置。
class SettingsRepository {
  /// 构造设置仓库
  SettingsRepository({
    required this._storage,
    FlutterSecureStorage? secureStorage,
  }) : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  /// 设置文件名
  static const String storageFileName = 'settings_v1.json';

  /// 当前本地存储 Schema 版本号
  static const int currentSchemaVersion = 1;

  /// 安全存储中保存锁屏开关的键名
  static const String _biometricLockKey = 'pi_cloud_biometric_lock_enabled';

  /// 常规 JSON 存储
  final AppStorage _storage;

  /// 系统安全存储（Android Keystore）
  final FlutterSecureStorage _secureStorage;

  /// 加载当前应用设置
  Future<AppSettings> load() async {
    // 隔离普通设置文件的读取与解析异常，确保损坏文件不会阻断后续安全存储校验
    AppSettings settings = const AppSettings();
    try {
      final Map<String, dynamic>? stored = await _storage.readJsonObject(
        storageFileName,
      );
      if (stored != null) {
        settings = AppSettings.fromJson(stored);
      }
    } catch (error) {
      AppLogger.warn(
        modulePath: 'data/repositories',
        className: 'SettingsRepository',
        methodName: 'load',
        message: 'Failed to load settings JSON, falling back to defaults.',
        params: <String, Object?>{'error': error.toString()},
      );
    }

    // 优先以系统安全存储中的生物识别锁开关为准
    try {
      final String? secureFlag = await _secureStorage.read(
        key: _biometricLockKey,
      );
      if (secureFlag != null) {
        settings = settings.copyWith(biometricLockEnabled: secureFlag == 'true');
      }
    } catch (error) {
      AppLogger.warn(
        modulePath: 'data/repositories',
        className: 'SettingsRepository',
        methodName: 'load',
        message: 'Secure storage unavailable, using JSON preference.',
        params: <String, Object?>{'error': error.toString()},
      );
    }

    return settings;
  }

  /// 保存应用设置
  Future<void> save(AppSettings settings) async {
    await _storage.writeJsonObject(storageFileName, <String, dynamic>{
      'schemaVersion': currentSchemaVersion,
      ...settings.toJson(),
    });
    try {
      await _secureStorage.write(
        key: _biometricLockKey,
        value: settings.biometricLockEnabled ? 'true' : 'false',
      );
    } catch (error) {
      AppLogger.warn(
        modulePath: 'data/repositories',
        className: 'SettingsRepository',
        methodName: 'save',
        message: 'Failed to mirror biometric flag into secure storage.',
        params: <String, Object?>{'error': error.toString()},
      );
    }
  }
}
