import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/app/providers.dart';
import 'package:pi_cloud_app/core/storage/app_storage.dart';
import 'package:pi_cloud_app/data/models/app_settings.dart';
import 'package:pi_cloud_app/data/models/auth_session_state.dart';
import 'package:pi_cloud_app/data/models/beszel_system.dart';
import 'package:pi_cloud_app/data/models/server_category.dart';
import 'package:pi_cloud_app/data/models/service_item.dart';
import 'package:pi_cloud_app/data/repositories/auth_repository.dart';
import 'package:pi_cloud_app/data/repositories/beszel_repository.dart';
import 'package:pi_cloud_app/data/repositories/catalog_repository.dart';

/// 可控延迟与返回值的测试认证仓库
class _ControlledAuthRepository extends AuthRepository {
  /// 构造可控测试认证仓库
  _ControlledAuthRepository({this.onCheckSession});

  /// 自定义会话检测回调
  final Future<AuthSessionState> Function(String categoryId, String portalUrl)?
  onCheckSession;

  @override
  Future<AuthSessionState> checkSession({
    required String categoryId,
    required String portalUrl,
  }) async {
    final Future<AuthSessionState> Function(String, String)? handler =
        onCheckSession;
    if (handler != null) {
      return handler(categoryId, portalUrl);
    }

    return AuthSessionState(
      categoryId: categoryId,
      portalUrl: portalUrl,
      status: AuthSessionStatus.authenticated,
      checkedAt: DateTime.now(),
    );
  }

  @override
  Future<void> logoutPortal(String portalUrl) async {}

  @override
  Future<void> clearAllCookies() async {}
}

/// 可观测刷新次数的测试 Beszel 监控仓库
class _CountingBeszelRepository extends BeszelRepository {
  /// 构造测试监控仓库
  _CountingBeszelRepository({required super.authRepository});

  /// 已触发的 `fetchSystems` 次数
  int fetchCount = 0;

  @override
  Future<BeszelFetchResult> fetchSystems(String hubUrl) async {
    fetchCount += 1;
    return BeszelFetchResult(
      status: BeszelFetchStatus.success,
      fetchedAt: DateTime.now(),
      systems: <BeszelSystem>[
        BeszelSystem(
          id: 'sys_1',
          name: 'srv-01',
          host: '10.0.0.10',
          status: 'up',
          cpuPercent: 12.5,
          memoryPercent: 34.0,
          diskPercent: 45.0,
          bandwidthMbps: 1.2,
          uptimeSeconds: 3600,
          updatedAt: DateTime.now(),
          cores: 4,
        ),
      ],
    );
  }
}

/// 允许阻塞指定文件读取的存储包装器，用于构造读盘与写入竞态场景
class _DelayedReadAppStorage extends AppStorage {
  /// 构造可控延迟读盘存储
  _DelayedReadAppStorage({
    required super.directoryProvider,
    required this.delayedFileName,
    required this.readGate,
  });

  /// 需要等待闸门放行的目标文件名
  final String delayedFileName;

  /// 控制读盘返回时机的闸门
  final Completer<void> readGate;

  @override
  Future<Map<String, dynamic>?> readJsonObject(String fileName) async {
    if (fileName == delayedFileName) {
      await readGate.future;
    }

    return super.readJsonObject(fileName);
  }
}

/// 创建自动清理的临时测试目录
Future<Directory> _createTempDir(String prefix) async {
  final Directory tempDir = await Directory.systemTemp.createTemp(prefix);
  addTearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });
  return tempDir;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlutterSecureStorage.setMockInitialValues(<String, String>{});

  group('AuthSessionsNotifier 会话同步、广播与竞态防护', () {
    test('目录删除分类或更改门户源时应自动裁剪过期会话缓存', () async {
      final Directory tempDir = await _createTempDir('picloud_auth_sync_');
      final AppStorage storage = AppStorage(
        directoryProvider: () async => tempDir,
      );
      final CatalogRepository catalogRepo = CatalogRepository(storage: storage);
      const ServerCategory catA = ServerCategory(
        id: 'cat_a',
        name: 'Cluster A',
        badge: 'CA',
        colorValue: 0xFF0F766E,
        order: 0,
        authPortalUrl: 'https://auth-a.example.com',
      );
      const ServerCategory catB = ServerCategory(
        id: 'cat_b',
        name: 'Cluster B',
        badge: 'CB',
        colorValue: 0xFF2563EB,
        order: 1,
        authPortalUrl: 'https://auth-b.example.com',
      );
      await catalogRepo.save(
        const CatalogData(
          categories: <ServerCategory>[catA, catB],
          services: <ServiceItem>[],
        ),
      );

      final ProviderContainer container = ProviderContainer(
        overrides: [
          appStorageProvider.overrideWithValue(storage),
          authRepositoryProvider.overrideWithValue(_ControlledAuthRepository()),
        ],
      );
      addTearDown(container.dispose);

      // 初始化目录与会话缓存
      await container.read(catalogProvider.future);
      final AuthSessionsNotifier sessions = container.read(
        authSessionsProvider.notifier,
      );
      await sessions.markPortalAuthenticated(
        primaryCategory: catA,
        portalUrl: catA.authPortalUrl!,
      );
      await sessions.markPortalAuthenticated(
        primaryCategory: catB,
        portalUrl: catB.authPortalUrl!,
      );
      expect(container.read(authSessionsProvider).keys, containsAll(<String>['cat_a', 'cat_b']));

      // 更改 catA 门户源并删除 catB，预期两侧旧会话均被自动裁剪
      await container
          .read(catalogProvider.notifier)
          .updateCategory(
            catA.copyWith(authPortalUrl: 'https://auth-new.example.com'),
          );
      expect(container.read(authSessionsProvider).containsKey('cat_a'), isFalse);
      expect(container.read(authSessionsProvider).containsKey('cat_b'), isTrue);

      await container.read(catalogProvider.notifier).deleteCategory('cat_b');
      expect(container.read(authSessionsProvider), isEmpty);
    });

    test('在途 checkCategory 返回前执行 clearAllSessions 应丢弃过期登录态且不广播', () async {
      final Directory tempDir = await _createTempDir('picloud_auth_race_');
      final AppStorage storage = AppStorage(
        directoryProvider: () async => tempDir,
      );
      final Completer<AuthSessionState> checkGate =
          Completer<AuthSessionState>();
      const ServerCategory cat = ServerCategory(
        id: 'cat_race',
        name: 'Server',
        badge: 'SV',
        colorValue: 0xFF0F766E,
        order: 0,
        authPortalUrl: 'https://auth.example.com',
      );

      final ProviderContainer container = ProviderContainer(
        overrides: [
          appStorageProvider.overrideWithValue(storage),
          authRepositoryProvider.overrideWithValue(
            _ControlledAuthRepository(
              onCheckSession: (String _, String _) => checkGate.future,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      // 等待目录异步初始化落盘完成，避免测试结束后与临时目录清理并发
      await container.read(catalogProvider.future);
      final AuthSessionsNotifier notifier = container.read(
        authSessionsProvider.notifier,
      );
      final Future<void> pendingCheck = notifier.checkCategory(cat);

      // 检测请求尚未返回时用户清空全部会话
      await notifier.clearAllSessions(const <ServerCategory>[cat]);
      expect(
        container.read(authSessionsProvider)[cat.id]?.status,
        AuthSessionStatus.unauthenticated,
      );

      // 旧检测结果延迟到达后应被忽略，状态维持未登录且不发出认证成功事件
      checkGate.complete(
        AuthSessionState(
          categoryId: cat.id,
          portalUrl: cat.authPortalUrl!,
          status: AuthSessionStatus.authenticated,
          checkedAt: DateTime.now(),
        ),
      );
      await pendingCheck;

      expect(
        container.read(authSessionsProvider)[cat.id]?.status,
        AuthSessionStatus.unauthenticated,
      );
      expect(container.read(authAuthenticatedEventProvider), isNull);
    });
  });

  group('BeszelMonitorNotifier 异步绑定防覆写与认证事件联动', () {
    test('初始读盘延迟返回不应覆盖用户提前保存的手工主机绑定', () async {
      final Directory tempDir = await _createTempDir('picloud_mon_bind_');
      final AppStorage seedStorage = AppStorage(
        directoryProvider: () async => tempDir,
      );
      await seedStorage.writeJsonObject(
        'monitor_host_bindings_v1.json',
        <String, dynamic>{
          'schemaVersion': 1,
          'bindings': <String, String>{
            'sys_1': 'old_host',
            'sys_2': 'persisted_host',
          },
        },
      );

      final Completer<void> readGate = Completer<void>();
      final _DelayedReadAppStorage delayedStorage = _DelayedReadAppStorage(
        directoryProvider: () async => tempDir,
        delayedFileName: 'monitor_host_bindings_v1.json',
        readGate: readGate,
      );

      final ProviderContainer container = ProviderContainer(
        overrides: [appStorageProvider.overrideWithValue(delayedStorage)],
      );
      addTearDown(container.dispose);

      // 触发 build() 启动异步读盘，在读盘放行前发起更新 sys_1 绑定
      final BeszelMonitorNotifier monitor = container.read(
        beszelMonitorProvider.notifier,
      );
      final Future<void> bindFuture = monitor.bindSshHost(
        systemId: 'sys_1',
        sshHostId: 'new_host',
      );

      // 放行初始读盘完成并等待写入落盘，验证新绑定生效且既有 sys_2 绑定不丢失
      readGate.complete();
      await bindFuture;

      final Map<String, String> bindings = container
          .read(beszelMonitorProvider)
          .hostBindings;
      expect(bindings['sys_1'], 'new_host');
      expect(bindings['sys_2'], 'persisted_host');

      final Map<String, dynamic>? persisted = await seedStorage.readJsonObject(
        'monitor_host_bindings_v1.json',
      );
      final Map<String, dynamic> persistedBindings =
          persisted!['bindings'] as Map<String, dynamic>;
      expect(persistedBindings['sys_1'], 'new_host');
      expect(persistedBindings['sys_2'], 'persisted_host');
    });

    test('收到同源门户登录成功广播时应自动触发监控刷新', () async {
      final Directory tempDir = await _createTempDir('picloud_mon_auth_');
      final AppStorage storage = AppStorage(
        directoryProvider: () async => tempDir,
      );
      await storage.writeJsonObject(
        'settings_v1.json',
        const AppSettings(
          beszelHubUrl: 'https://monitor.example.com',
          beszelAuthPortalUrl: 'https://auth.example.com',
        ).toJson(),
      );

      final _ControlledAuthRepository authRepo = _ControlledAuthRepository();
      final _CountingBeszelRepository beszelRepo = _CountingBeszelRepository(
        authRepository: authRepo,
      );
      final ProviderContainer container = ProviderContainer(
        overrides: [
          appStorageProvider.overrideWithValue(storage),
          authRepositoryProvider.overrideWithValue(authRepo),
          beszelRepositoryProvider.overrideWithValue(beszelRepo),
        ],
      );
      addTearDown(container.dispose);

      await container.read(settingsProvider.future);
      container.read(beszelMonitorProvider);

      // 发出非同源门户广播不应触发刷新
      container
          .read(authAuthenticatedEventProvider.notifier)
          .emit('https://other.example.com');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(beszelRepo.fetchCount, 0);

      // 发出同源门户广播应自动刷新并拉回服务器列表
      container
          .read(authAuthenticatedEventProvider.notifier)
          .emit('https://auth.example.com/login');
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(beszelRepo.fetchCount, 1);
      expect(container.read(beszelMonitorProvider).systems.length, 1);
      expect(container.read(beszelMonitorProvider).systems.first.id, 'sys_1');
    });

    test('收到同源门户退出或全量清空会话事件时应自动重置监控缓存态', () async {
      final Directory tempDir = await _createTempDir('picloud_mon_logout_');
      final AppStorage storage = AppStorage(
        directoryProvider: () async => tempDir,
      );
      await storage.writeJsonObject(
        'settings_v1.json',
        const AppSettings(
          beszelHubUrl: 'https://monitor.example.com',
          beszelAuthPortalUrl: 'https://auth.example.com',
        ).toJson(),
      );

      final _ControlledAuthRepository authRepo = _ControlledAuthRepository();
      final _CountingBeszelRepository beszelRepo = _CountingBeszelRepository(
        authRepository: authRepo,
      );
      final ProviderContainer container = ProviderContainer(
        overrides: [
          appStorageProvider.overrideWithValue(storage),
          authRepositoryProvider.overrideWithValue(authRepo),
          beszelRepositoryProvider.overrideWithValue(beszelRepo),
        ],
      );
      addTearDown(container.dispose);

      // 等待设置与目录异步初始化落盘完成，避免退出清理时临时目录仍被写入
      await container.read(settingsProvider.future);
      await container.read(catalogProvider.future);
      final BeszelMonitorNotifier monitor = container.read(
        beszelMonitorProvider.notifier,
      );
      await monitor.refresh();
      expect(container.read(beszelMonitorProvider).systems.length, 1);

      // 退出非同源门户不应影响监控缓存
      final AuthSessionsNotifier authSessions = container.read(
        authSessionsProvider.notifier,
      );
      await authSessions.logoutCategory(
        const ServerCategory(
          id: 'cat_other',
          name: 'Other',
          badge: 'OT',
          colorValue: 0xFF0F766E,
          order: 0,
          authPortalUrl: 'https://other.example.com',
        ),
      );
      expect(container.read(beszelMonitorProvider).systems.length, 1);

      // 退出同源门户应自动重置监控系统列表
      await authSessions.logoutCategory(
        const ServerCategory(
          id: 'cat_same',
          name: 'Same',
          badge: 'SM',
          colorValue: 0xFF0F766E,
          order: 1,
          authPortalUrl: 'https://auth.example.com',
        ),
      );
      expect(container.read(beszelMonitorProvider).systems, isEmpty);

      // 再次拉取后执行全量清空会话，同样应自动重置监控状态
      await monitor.refresh();
      expect(container.read(beszelMonitorProvider).systems.length, 1);
      await authSessions.clearAllSessions(const <ServerCategory>[]);
      expect(container.read(beszelMonitorProvider).systems, isEmpty);
    });
  });
}
