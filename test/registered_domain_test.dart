import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/core/storage/app_storage.dart';
import 'package:pi_cloud_app/data/models/registered_domain.dart';
import 'package:pi_cloud_app/data/models/server_category.dart';
import 'package:pi_cloud_app/data/models/service_item.dart';
import 'package:pi_cloud_app/data/repositories/catalog_repository.dart';
import 'package:pi_cloud_app/data/repositories/domain_repository.dart';
import 'package:pi_cloud_app/features/domains/domains_tab_view.dart';
import 'package:pi_cloud_app/data/models/ssh_host.dart';

void main() {
  group('RegisteredDomain 规范化、校验与推断', () {
    test('normalizeDomain 能剥离协议、路径、端口与末尾点号并转小写', () {
      expect(
        RegisteredDomain.normalizeDomain('  HTTPS://Blog.Example.COM:8443/a?b=1  '),
        'blog.example.com',
      );
      expect(
        RegisteredDomain.normalizeDomain('Example.Org.'),
        'example.org',
      );
      expect(
        RegisteredDomain.normalizeDomain('panel.example.net/admin'),
        'panel.example.net',
      );
    });

    test('isValidDomain 拒绝空串、纯 IP 与非法标签并接受合法域名', () {
      expect(RegisteredDomain.isValidDomain('example.com'), isTrue);
      expect(RegisteredDomain.isValidDomain('sub-1.example.co.uk'), isTrue);
      expect(RegisteredDomain.isValidDomain('https://api.example.io/v1'), isTrue);

      expect(RegisteredDomain.isValidDomain(''), isFalse);
      expect(RegisteredDomain.isValidDomain('localhost'), isFalse);
      expect(RegisteredDomain.isValidDomain('192.168.1.1'), isFalse);
      expect(RegisteredDomain.isValidDomain('2001:db8::1'), isFalse);
      expect(RegisteredDomain.isValidDomain('-bad.example.com'), isFalse);
      expect(RegisteredDomain.isValidDomain('bad-.example.com'), isFalse);
      expect(RegisteredDomain.isValidDomain('example.123'), isFalse);
    });

    test('extractCandidateApexDomain 正确提取普通根域与常见二级公共后缀根域', () {
      expect(
        RegisteredDomain.extractCandidateApexDomain('https://monitor.example.com/'),
        'example.com',
      );
      expect(
        RegisteredDomain.extractCandidateApexDomain('a.b.service.example.co.uk'),
        'example.co.uk',
      );
      expect(
        RegisteredDomain.extractCandidateApexDomain('portal.demo.com.cn'),
        'demo.com.cn',
      );
      expect(
        RegisteredDomain.extractCandidateApexDomain('10.0.0.1'),
        isEmpty,
      );
    });

    test('inferDnsProviderFromNameservers 能识别常见 DNS 服务商', () {
      expect(
        RegisteredDomain.inferDnsProviderFromNameservers(<String>[
          'alice.ns.cloudflare.com',
          'bob.ns.cloudflare.com',
        ]),
        'Cloudflare',
      );
      expect(
        RegisteredDomain.inferDnsProviderFromNameservers(<String>[
          'f1g1ns1.dnspod.net',
        ]),
        'DNSPod',
      );
      expect(
        RegisteredDomain.inferDnsProviderFromNameservers(<String>[
          'ns-123.awsdns-45.com',
        ]),
        'AWS Route 53',
      );
      expect(
        RegisteredDomain.inferDnsProviderFromNameservers(<String>[
          'ns1.unknown-custom-host.invalid',
        ]),
        isEmpty,
      );
    });

    test('daysUntilExpiry 按本地自然日准确计算剩余与过期天数', () {
      final DateTime now = DateTime.now();
      final RegisteredDomain tomorrow = RegisteredDomain(
        id: 'd1',
        domain: 'tomorrow.example.com',
        order: 0,
        expiresAt: DateTime(now.year, now.month, now.day + 1, 1, 0),
      );
      final RegisteredDomain yesterday = RegisteredDomain(
        id: 'd2',
        domain: 'yesterday.example.com',
        order: 1,
        expiresAt: DateTime(now.year, now.month, now.day - 1, 23, 0),
      );
      const RegisteredDomain unset = RegisteredDomain(
        id: 'd3',
        domain: 'unset.example.com',
        order: 2,
      );

      expect(tomorrow.daysUntilExpiry, 1);
      expect(yesterday.daysUntilExpiry, -1);
      expect(unset.daysUntilExpiry, isNull);
    });
  });

  group('DomainRepository 与候选域名提取', () {
    late Directory tempDir;
    late DomainRepository repo;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('picloud_domain_test_');
      final AppStorage storage = AppStorage(
        directoryProvider: () async => tempDir,
      );
      repo = DomainRepository(storage: storage);
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('首次加载默认空列表，保存与重载保留全部字段及顺序', () async {
      expect(await repo.loadDomains(), isEmpty);

      final DateTime expiry = DateTime.utc(2027, 11, 20, 23, 59, 59);
      await repo.saveDomains(<RegisteredDomain>[
        RegisteredDomain(
          id: 'dom_a',
          domain: 'first.example.com',
          order: 5,
          note: '核心业务域',
          registrar: 'Cloudflare',
          dnsProvider: 'Cloudflare',
          expiresAt: expiry,
        ),
        const RegisteredDomain(
          id: 'dom_b',
          domain: 'second.example.org',
          order: 9,
        ),
      ]);

      final List<RegisteredDomain> loaded = await repo.loadDomains();
      expect(loaded.length, 2);
      expect(loaded[0].domain, 'first.example.com');
      expect(loaded[0].order, 0);
      expect(loaded[0].note, '核心业务域');
      expect(loaded[0].registrar, 'Cloudflare');
      expect(loaded[0].dnsProvider, 'Cloudflare');
      expect(loaded[0].expiresAt, expiry);
      expect(loaded[1].domain, 'second.example.org');
      expect(loaded[1].order, 1);
    });

    test('collectExtractableDomains 过滤纯 IP、已登记域名并按根域去重', () {
      const CatalogData catalog = CatalogData(
        categories: <ServerCategory>[
          ServerCategory(
            id: 'c1',
            name: '主应用机',
            badge: 'MAIN',
            colorValue: 0xFF0F766E,
            order: 0,
          ),
        ],
        services: <ServiceItem>[
          ServiceItem(
            id: 's1',
            categoryId: 'c1',
            name: 'Auth',
            url: 'https://auth.example.com/',
            order: 0,
          ),
          ServiceItem(
            id: 's2',
            categoryId: 'c1',
            name: 'Docs',
            url: 'https://docs.example.com/',
            order: 1,
          ),
          ServiceItem(
            id: 's3',
            categoryId: 'c1',
            name: 'Local',
            url: 'http://192.168.1.10:8080/',
            order: 2,
          ),
          ServiceItem(
            id: 's4',
            categoryId: 'c1',
            name: 'Blog',
            url: 'https://blog.registered.org/',
            order: 3,
          ),
        ],
      );

      final List<SshHost> hosts = <SshHost>[
        const SshHost(
          id: 'h1',
          name: 'SSH IP',
          badge: 'IP',
          colorValue: 0xFF0F766E,
          host: '203.0.113.10',
          port: 22,
          username: 'root',
        ),
        const SshHost(
          id: 'h2',
          name: 'SSH Domain',
          badge: 'DOM',
          colorValue: 0xFF0F766E,
          host: 'ssh.infra.example.co.uk',
          port: 22,
          username: 'ubuntu',
        ),
      ];

      const List<RegisteredDomain> existing = <RegisteredDomain>[
        RegisteredDomain(
          id: 'd1',
          domain: 'registered.org',
          order: 0,
        ),
      ];

      final List<String> candidates = collectExtractableDomains(
        catalog: catalog,
        sshHosts: hosts,
        existingDomains: existing,
      );
      expect(candidates, <String>['example.com', 'example.co.uk']);
    });
  });
}
