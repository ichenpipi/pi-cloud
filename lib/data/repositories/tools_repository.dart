import '../../core/logging/app_logger.dart';
import '../../core/storage/app_storage.dart';
import '../models/tools_config.dart';

/// 网络诊断工具箱配置持久化仓库
///
/// 负责独立读写 `tools_config_v1.json`，维护工具自定义排序、禁用状态与自定义在线工具。
class ToolsRepository {
  /// 构造工具配置仓库
  ToolsRepository({required this._storage});

  /// 本地持久化文件名
  static const String storageFileName = 'tools_config_v1.json';

  /// 当前本地存储 Schema 版本号
  static const int currentSchemaVersion = 1;

  /// 底层原子存储实例
  final AppStorage _storage;

  /// 加载本地工具配置；首次无记录或文件损坏时安全回退默认空配置
  Future<ToolsConfig> loadConfig() async {
    try {
      final Map<String, dynamic>? stored = await _storage.readJsonObject(
        storageFileName,
      );
      if (stored == null) {
        return const ToolsConfig();
      }

      return ToolsConfig.fromJson(stored);
    } catch (error) {
      AppLogger.warn(
        modulePath: 'data/repositories',
        className: 'ToolsRepository',
        methodName: 'loadConfig',
        message: 'Failed to load tools config, falling back to defaults.',
        params: <String, Object?>{'error': error.toString()},
      );
      return const ToolsConfig();
    }
  }

  /// 原子持久化工具箱配置
  Future<void> saveConfig(ToolsConfig config) async {
    await _storage.writeJsonObject(storageFileName, <String, dynamic>{
      'schemaVersion': currentSchemaVersion,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
      ...config.toJson(),
    });
  }
}
