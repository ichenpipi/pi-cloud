import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/core/storage/app_storage.dart';
import 'package:pi_cloud_app/features/terminal/data/sftp_transfer_service.dart';
import 'package:pi_cloud_app/data/models/ssh_tunnel_rule.dart';
import 'package:pi_cloud_app/data/repositories/terminal_repository.dart';

void main() {
  group('SshTunnelRule 序列化与展示摘要', () {
    test('应正确序列化与反序列化端口转发规则并生成访问地址', () {
      const SshTunnelRule rule = SshTunnelRule(
        id: 't1',
        hostId: 'ssh_prod_01',
        name: '内网面板',
        localPort: 18080,
        remoteHost: '127.0.0.1',
        remotePort: 8080,
        scheme: 'http',
      );

      final SshTunnelRule restored = SshTunnelRule.fromJson(rule.toJson());
      expect(restored.id, 't1');
      expect(restored.hostId, 'ssh_prod_01');
      expect(restored.localPort, 18080);
      expect(restored.remotePort, 8080);
      expect(restored.localUrl, 'http://127.0.0.1:18080/');
      expect(restored.mappingSummary, '127.0.0.1:18080 → 127.0.0.1:8080');
    });
  });

  group('SftpTransferService 权限格式化', () {
    test('应将 SftpFileMode 正确转换为三位八进制权限字符串', () {
      const SftpFileMode mode644 = SftpFileMode.value(0x1A4);
      const SftpFileMode mode755 = SftpFileMode.value(0x1ED);

      expect(SftpTransferService.formatOctalMode(mode644), '644');
      expect(SftpTransferService.formatOctalMode(mode755), '755');
    });
  });

  group('TerminalRepository 书签与隧道持久化', () {
    late Directory tempDir;
    late TerminalRepository repository;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('picloud_phase2_test_');
      repository = TerminalRepository(
        storage: AppStorage(directoryProvider: () async => tempDir),
      );
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('按主机保存并读取 SFTP 目录书签与隧道规则', () async {
      await repository.saveSftpBookmarks('ssh_prod_01', <String>[
        '/etc/nginx',
        '/srv/docker',
      ]);
      final List<String> bookmarks = await repository.loadSftpBookmarks(
        'ssh_prod_01',
      );
      expect(bookmarks, <String>['/etc/nginx', '/srv/docker']);

      const List<SshTunnelRule> rules = <SshTunnelRule>[
        SshTunnelRule(
          id: 'r1',
          hostId: 'ssh_prod_01',
          name: 'Panel',
          localPort: 19090,
          remotePort: 9090,
        ),
      ];
      await repository.saveTunnelRules(rules);
      final List<SshTunnelRule> loadedRules = await repository.loadTunnelRules();
      expect(loadedRules.length, 1);
      expect(loadedRules.first.localPort, 19090);
    });
  });
}
