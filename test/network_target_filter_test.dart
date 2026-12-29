import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/data/models/registered_domain.dart';
import 'package:pi_cloud_app/data/models/server_category.dart';
import 'package:pi_cloud_app/data/models/service_item.dart';
import 'package:pi_cloud_app/data/repositories/catalog_repository.dart';
import 'package:pi_cloud_app/data/models/ssh_host.dart';
import 'package:pi_cloud_app/data/models/network_target_filter.dart';

void main() {
  const List<RegisteredDomain> sampleDomains = <RegisteredDomain>[
    RegisteredDomain(id: 'd1', domain: 'example.com', order: 0),
    RegisteredDomain(id: 'd2', domain: 'example.cn', order: 1),
  ];

  const List<SshHost> sampleHosts = <SshHost>[
    SshHost(
      id: 'h_ipv4',
      name: 'IPv4 Server',
      badge: 'V4',
      colorValue: 0xFF0F766E,
      host: '203.0.113.10',
      port: 22,
      username: 'root',
    ),
    SshHost(
      id: 'h_ipv6',
      name: 'IPv6 Server',
      badge: 'V6',
      colorValue: 0xFF0F766E,
      host: '[2001:db8::10]',
      port: 22,
      username: 'root',
    ),
    SshHost(
      id: 'h_domain',
      name: 'Domain Server',
      badge: 'DM',
      colorValue: 0xFF0F766E,
      host: 'ssh.example.com',
      port: 2222,
      username: 'ubuntu',
    ),
  ];

  const CatalogData sampleCatalog = CatalogData(
    categories: <ServerCategory>[
      ServerCategory(
        id: 'cat_domain',
        name: '域名服务',
        badge: 'WEB',
        colorValue: 0xFF0F766E,
        order: 0,
      ),
      ServerCategory(
        id: 'cat_ip',
        name: '内网 IP 服务',
        badge: 'LAN',
        colorValue: 0xFF2563EB,
        order: 1,
      ),
    ],
    services: <ServiceItem>[
      ServiceItem(
        id: 'svc_web',
        categoryId: 'cat_domain',
        name: 'Dashboard',
        url: 'https://panel.example.com/',
        order: 0,
      ),
      ServiceItem(
        id: 'svc_ip',
        categoryId: 'cat_ip',
        name: 'Router',
        url: 'http://192.168.1.1:8080/',
        order: 0,
      ),
    ],
  );

  group('NetworkTargetKind 分类与组合过滤', () {
    test('准确识别 IPv4、方括号 IPv6、纯域名与服务网址的多标签类型', () {
      expect(isIpAddressHost('203.0.113.10'), isTrue);
      expect(isIpAddressHost('[2001:db8::10]'), isTrue);
      expect(isIpAddressHost('example.com'), isFalse);

      expect(
        classifyHostTargetKinds('203.0.113.10'),
        const <NetworkTargetKind>{NetworkTargetKind.ip},
      );
      expect(
        classifyHostTargetKinds('ssh.example.com'),
        const <NetworkTargetKind>{NetworkTargetKind.domain},
      );
      expect(
        classifyServiceTargetKinds(sampleCatalog.services[0]),
        const <NetworkTargetKind>{
          NetworkTargetKind.url,
          NetworkTargetKind.domain,
        },
      );
      expect(
        classifyServiceTargetKinds(sampleCatalog.services[1]),
        const <NetworkTargetKind>{
          NetworkTargetKind.url,
          NetworkTargetKind.ip,
        },
      );
    });

    test('ipOnly 仅保留 IPv4/IPv6 主机与 IP 服务并自动隐藏域名和纯域名分类', () {
      final FilteredNetworkTargets result = filterSavedNetworkTargets(
        registeredDomains: sampleDomains,
        sshHosts: sampleHosts,
        catalog: sampleCatalog,
        allowedKinds: NetworkTargetFilterPresets.ipOnly,
      );

      expect(result.domains, isEmpty);
      expect(
        result.sshHosts.map((SshHost h) => h.id).toList(),
        <String>['h_ipv4', 'h_ipv6'],
      );
      expect(result.serviceGroups.length, 1);
      expect(result.serviceGroups.first.category.id, 'cat_ip');
      expect(
        result.serviceGroups.first.services.map((ServiceItem s) => s.id),
        <String>['svc_ip'],
      );
    });

    test('domainOnly 仅保留已登记域名、域名主机与域名服务并过滤纯 IP 分类', () {
      final FilteredNetworkTargets result = filterSavedNetworkTargets(
        registeredDomains: sampleDomains,
        sshHosts: sampleHosts,
        catalog: sampleCatalog,
        allowedKinds: NetworkTargetFilterPresets.domainOnly,
      );

      expect(result.domains.length, 2);
      expect(
        result.sshHosts.map((SshHost h) => h.id).toList(),
        <String>['h_domain'],
      );
      expect(result.serviceGroups.length, 1);
      expect(result.serviceGroups.first.category.id, 'cat_domain');
      expect(
        result.serviceGroups.first.services.map((ServiceItem s) => s.id),
        <String>['svc_web'],
      );
    });

    test('urlOnly 仅保留已配置的 Web 网址服务并排除域名条目与 SSH 主机', () {
      final FilteredNetworkTargets result = filterSavedNetworkTargets(
        registeredDomains: sampleDomains,
        sshHosts: sampleHosts,
        catalog: sampleCatalog,
        allowedKinds: NetworkTargetFilterPresets.urlOnly,
      );

      expect(result.domains, isEmpty);
      expect(result.sshHosts, isEmpty);
      expect(result.serviceGroups.length, 2);
      expect(result.hasServices, isTrue);
    });

    test('ip + domain 组合同时保留 IP 与域名目标，自定义组合 url + ip 仅保留网址与 IP', () {
      final FilteredNetworkTargets ipAndDomain = filterSavedNetworkTargets(
        registeredDomains: sampleDomains,
        sshHosts: sampleHosts,
        catalog: sampleCatalog,
        allowedKinds: NetworkTargetFilterPresets.ipAndDomain,
      );
      expect(ipAndDomain.domains.length, 2);
      expect(ipAndDomain.sshHosts.length, 3);
      expect(ipAndDomain.serviceGroups.length, 2);

      final FilteredNetworkTargets urlAndIp = filterSavedNetworkTargets(
        registeredDomains: sampleDomains,
        sshHosts: sampleHosts,
        catalog: sampleCatalog,
        allowedKinds: const <NetworkTargetKind>{
          NetworkTargetKind.url,
          NetworkTargetKind.ip,
        },
      );
      expect(urlAndIp.domains, isEmpty);
      expect(
        urlAndIp.sshHosts.map((SshHost h) => h.id).toList(),
        <String>['h_ipv4', 'h_ipv6'],
      );
      expect(urlAndIp.serviceGroups.length, 2);
    });
  });
}
