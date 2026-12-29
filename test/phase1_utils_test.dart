import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/core/logging/app_logger.dart';
import 'package:pi_cloud_app/core/utils/format_utils.dart';
import 'package:pi_cloud_app/core/utils/public_suffix_utils.dart';
import 'package:pi_cloud_app/core/utils/punycode_utils.dart';
import 'package:pi_cloud_app/data/models/terminal_snippet.dart';
import 'package:pi_cloud_app/data/network/online_tool_urls.dart';
import 'package:pi_cloud_app/data/network/rdap_bootstrap_service.dart';
import 'package:pi_cloud_app/data/network/rdap_models.dart';
import 'package:pi_cloud_app/data/network/rdap_whois_service.dart';
import 'package:pi_cloud_app/data/network/whois_fallback_service.dart';
import 'package:pi_cloud_app/data/repositories/auth_repository.dart';
import 'package:pi_cloud_app/features/tools/services/dns_lookup_service.dart';
import 'package:pi_cloud_app/features/tools/services/lan_scanner_service.dart';
import 'package:pi_cloud_app/features/tools/services/public_ip_service.dart';
import 'package:pi_cloud_app/features/tools/services/tcping_service.dart';

void main() {
  group('AppLogger 脱敏与内存缓冲', () {
    setUp(AppLogger.clear);

    test('自动掩码敏感键名、Bearer 令牌与 PEM 私钥块', () {
      AppLogger.info(
        modulePath: 'test/security',
        className: 'SecurityCheck',
        methodName: 'run',
        message: 'Using Bearer secret_token_12345 for request.',
        params: <String, Object?>{
          'cookie': 'session=abc',
          'password': 'my-password',
          'host': 'example.com',
          'rawPem':
              '-----BEGIN OPENSSH PRIVATE KEY-----\nabc123\n-----END OPENSSH PRIVATE KEY-----',
        },
      );

      final List<AppLogEntry> logs = AppLogger.entries();
      expect(logs.length, 1);
      final String line = logs.first.formattedLine;
      expect(line.contains('secret_token_12345'), isFalse);
      expect(line.contains('session=abc'), isFalse);
      expect(line.contains('my-password'), isFalse);
      expect(line.contains('abc123'), isFalse);
      expect(line.contains('[REDACTED]'), isTrue);
      expect(line.contains('[REDACTED_KEY]'), isTrue);
      expect(line.contains('host: "example.com"'), isTrue);
    });

    test('对非字符串参数、Basic、Cookie 及 URL 查询令牌执行脱敏', () {
      AppLogger.error(
        modulePath: 'test/security',
        className: 'SecurityCheck',
        methodName: 'extended',
        message: 'Header Basic dXNlcjpwYXNz and Cookie: sid=secret123 failed.',
        params: <String, Object?>{
          'uri': Uri.parse(
            'https://panel.example.com/api?token=abc999&api_key=key888&page=2',
          ),
          'nested': <String, Object?>{
            'url': 'https://a.example.com?password=pwd777&ok=1',
            'secretField': 'hidden-val',
          },
          'statusCode': 401,
        },
        error: Exception('Set-Cookie: authelia_session=xyz789; HttpOnly'),
      );

      final AppLogEntry entry = AppLogger.entries().single;
      final String exported = entry.toExportLine();
      expect(exported.contains('dXNlcjpwYXNz'), isFalse);
      expect(exported.contains('secret123'), isFalse);
      expect(exported.contains('abc999'), isFalse);
      expect(exported.contains('key888'), isFalse);
      expect(exported.contains('pwd777'), isFalse);
      expect(exported.contains('hidden-val'), isFalse);
      expect(exported.contains('xyz789'), isFalse);
      expect(exported.contains('Basic [REDACTED]'), isTrue);
      expect(exported.contains('page=2'), isTrue);
      expect(exported.contains('statusCode: 401'), isTrue);
    });

    test('内存缓冲超过上限时按 FIFO 淘汰旧记录', () {
      for (int i = 0; i < AppLogger.maxBufferedEntries + 25; i += 1) {
        AppLogger.info(
          modulePath: 'test/ring',
          message: 'Entry $i.',
        );
      }

      final List<AppLogEntry> logs = AppLogger.entries();
      expect(logs.length, AppLogger.maxBufferedEntries);
      expect(logs.first.formattedLine.contains('Entry 25.'), isTrue);
      expect(
        logs.last.formattedLine.contains(
          'Entry ${AppLogger.maxBufferedEntries + 24}.',
        ),
        isTrue,
      );
    });
  });

  group('TerminalSnippet 模板变量解析与渲染', () {
    test('提取去重保序变量及默认值并准确渲染命令', () {
      const String template =
          'docker logs --tail {{行数:100}} {{容器名}} && echo {{容器名}}';
      final List<SnippetVariable> vars = TerminalSnippet.extractVariables(
        template,
      );

      expect(vars.length, 2);
      expect(vars[0].name, '行数');
      expect(vars[0].defaultValue, '100');
      expect(vars[1].name, '容器名');
      expect(vars[1].defaultValue, '');

      final String rendered = TerminalSnippet.renderCommand(
        template,
        <String, String>{'行数': '200', '容器名': 'nginx'},
      );
      expect(rendered, 'docker logs --tail 200 nginx && echo nginx');

      final String withFallback = TerminalSnippet.renderCommand(
        template,
        <String, String>{'容器名': 'authelia'},
      );
      expect(withFallback, 'docker logs --tail 100 authelia && echo authelia');
    });
  });

  group('网络诊断服务解析与统计', () {
    test('规范化主机地址输入自动剥离协议、路径、查询、用户信息、端口与尾点', () {
      expect(
        OnlineToolUrls.normalizeHostInput('https://auth.example.com:8443/login'),
        'auth.example.com',
      );
      expect(
        OnlineToolUrls.normalizeHostInput('1.1.1.1:443'),
        '1.1.1.1',
      );
      expect(
        OnlineToolUrls.normalizeHostInput('  example.org/status '),
        'example.org',
      );
      expect(
        OnlineToolUrls.normalizeHostInput('https://2606:4700::1111/test'),
        '2606:4700::1111',
      );
      expect(
        OnlineToolUrls.normalizeHostInput(
          'https://user:pass@example.com.:8443/a?b=1#top',
        ),
        'example.com',
      );
      expect(
        OnlineToolUrls.normalizeHostInput('user@example.org.?q=1#frag'),
        'example.org',
      );
    });

    test('正确构造 tcp.ping.pe 与 tcp6.ping.pe 直达探测地址', () {
      expect(
        OnlineToolUrls.buildTcpPingPeUrl(host: ''),
        'https://tcp.ping.pe/',
      );
      expect(
        OnlineToolUrls.buildTcpPingPeUrl(
          host: 'https://example.com:8443/path',
          port: 443,
        ),
        'https://tcp.ping.pe/example.com:443',
      );
      expect(
        OnlineToolUrls.buildTcpPingPeUrl(host: '1.1.1.1', port: 22),
        'https://tcp.ping.pe/1.1.1.1:22',
      );
      expect(
        OnlineToolUrls.buildTcpPingPeUrl(
          host: '[2606:4700:4700::1111]:443',
          port: 443,
        ),
        'https://tcp6.ping.pe/[2606:4700:4700::1111]:443',
      );
      expect(
        OnlineToolUrls.buildTcpPingPeUrl(host: '2606:4700:4700::1111'),
        'https://tcp6.ping.pe/[2606:4700:4700::1111]',
      );
    });

    test('兼容解析 ip.sb 与 ipwho.is 两种 GeoIP 载荷', () {
      final PublicIpInfo sb = PublicIpService.parseGeoIpJson(
        json: <String, dynamic>{
          'ip': '203.0.113.10',
          'country': 'Singapore',
          'region': 'Central',
          'city': 'Singapore',
          'isp': 'Example Cloud',
          'asn': 64512,
        },
        sourceName: 'ip.sb',
        latencyMs: 88,
      );
      expect(sb.ip, '203.0.113.10');
      expect(sb.location, 'Singapore, Central');
      expect(sb.isp, 'Example Cloud');
      expect(sb.asn, 'AS64512');

      final PublicIpInfo who = PublicIpService.parseGeoIpJson(
        json: <String, dynamic>{
          'ip': '198.51.100.2',
          'country': 'United States',
          'city': 'Los Angeles',
          'connection': <String, dynamic>{
            'asn': 64513,
            'isp': 'Sample Transit',
          },
        },
        sourceName: 'ipwho.is',
        latencyMs: 120,
      );
      expect(who.asn, 'AS64513');
      expect(who.isp, 'Sample Transit');
    });

    test('解析 DoH JSON Answer 数组并计算 TCPing 统计指标', () {
      const String dohPayload = '''
{
  "Status": 0,
  "Answer": [
    {"name": "example.com.", "type": 1, "TTL": 300, "data": "93.184.216.34"},
    {"name": "example.com.", "type": 28, "TTL": 300, "data": "2606:2800:220:1:248:1893:25c8:1946"}
  ]
}
''';
      final List<DnsAnswerRecord> records = DnsLookupService.parseDohJson(
        dohPayload,
      );
      expect(records.length, 2);
      expect(records[0].type, 'A');
      expect(records[0].ttl, 300);
      expect(records[1].type, 'AAAA');

      const TcpingSummary summary = TcpingSummary(
        host: 'example.com',
        port: 443,
        samples: <TcpingSample>[
          TcpingSample(sequence: 1, success: true, latencyMs: 20),
          TcpingSample(sequence: 2, success: false, errorMessage: 'timeout'),
          TcpingSample(sequence: 3, success: true, latencyMs: 40),
          TcpingSample(sequence: 4, success: true, latencyMs: 30),
        ],
      );
      expect(summary.successCount, 3);
      expect(summary.lossPercent, 25.0);
      expect(summary.minLatencyMs, 20);
      expect(summary.maxLatencyMs, 40);
      expect(summary.avgLatencyMs, 30.0);
    });

    test('正确构造新增在线检测站点直达 URL', () {
      expect(
        OnlineToolUrls.buildPingPeUrl(host: ''),
        'https://ping.pe/',
      );
      expect(
        OnlineToolUrls.buildPingPeUrl(host: 'https://example.com:8443/app'),
        'https://ping.pe/example.com',
      );
      expect(
        OnlineToolUrls.buildPingPeUrl(host: '2606:4700:4700::1111'),
        'https://ping6.ping.pe/2606:4700:4700::1111',
      );
      expect(
        OnlineToolUrls.buildItDogPingUrl(host: 'example.com:443'),
        'https://www.itdog.cn/ping/example.com',
      );
      expect(
        OnlineToolUrls.buildItDogPingUrl(host: '2606:4700:4700::1111'),
        'https://www.itdog.cn/ping_ipv6/2606:4700:4700::1111',
      );
      expect(
        OnlineToolUrls.buildDnsCheckerUrl(
          host: 'sub.example.com',
          recordType: 'aaaa',
        ),
        'https://dnschecker.org/#AAAA/sub.example.com',
      );
      expect(
        OnlineToolUrls.buildBgpToolsUrl(host: '1.1.1.1'),
        'https://bgp.tools/prefix/1.1.1.1',
      );
      expect(
        OnlineToolUrls.buildBgpToolsUrl(host: 'AS13335'),
        'https://bgp.tools/as/13335',
      );
      expect(
        OnlineToolUrls.buildBgpToolsUrl(host: 'example.com'),
        'https://bgp.tools/',
      );
      expect(
        OnlineToolUrls.buildCheckHostHttpUrl(host: ''),
        'https://check-host.net/',
      );
      expect(
        OnlineToolUrls.buildCheckHostHttpUrl(
          host: 'https://example.com/status',
          port: 443,
        ),
        'https://check-host.net/check-http?host=example.com',
      );
      expect(
        OnlineToolUrls.buildCheckHostHttpUrl(
          host: 'example.com',
          port: 8443,
        ),
        'https://check-host.net/check-http?host=example.com%3A8443',
      );
      expect(
        OnlineToolUrls.buildHttp3CheckUrl(host: ''),
        'https://http3check.net/',
      );
      expect(
        OnlineToolUrls.buildHttp3CheckUrl(
          host: 'example.com',
          port: 443,
        ),
        'https://http3check.net/?host=example.com',
      );
      expect(
        OnlineToolUrls.buildHttp3CheckUrl(
          host: 'example.com',
          port: 8443,
        ),
        'https://http3check.net/?host=example.com&port=8443',
      );
    });

    test('正确识别网卡类型、私有 IPv4 网段前缀与端口列表', () {
      expect(
        LanScannerService.classifyInterfaceType('wlan0'),
        LocalInterfaceType.wifi,
      );
      expect(
        LanScannerService.classifyInterfaceType('wg0'),
        LocalInterfaceType.vpn,
      );
      expect(
        LanScannerService.classifyInterfaceType('rmnet_data0'),
        LocalInterfaceType.cellular,
      );
      expect(
        LanScannerService.classifyInterfaceType('eth0'),
        LocalInterfaceType.ethernet,
      );

      expect(LanScannerService.isPrivateIpv4('192.168.1.20'), isTrue);
      expect(LanScannerService.isPrivateIpv4('10.0.0.5'), isTrue);
      expect(LanScannerService.isPrivateIpv4('172.20.1.1'), isTrue);
      expect(LanScannerService.isPrivateIpv4('100.64.0.8'), isTrue);
      expect(LanScannerService.isPrivateIpv4('8.8.8.8'), isFalse);

      expect(
        LanScannerService.extractIpv4SubnetPrefix('192.168.31.100'),
        '192.168.31',
      );
      expect(
        LanScannerService.extractIpv4SubnetPrefix('10.10.20.0/24'),
        '10.10.20',
      );
      expect(
        LanScannerService.extractIpv4SubnetPrefix('192.168.31'),
        '192.168.31',
      );
      expect(
        LanScannerService.extractIpv4SubnetPrefix('999.1.1'),
        isNull,
      );

      expect(
        LanScannerService.parsePortList('22, 80, 443, 80, 70000, abc, 8006'),
        <int>[22, 80, 443, 8006],
      );
    });

    test('正确汇总多解析器 DNS 一致性与分歧标记（忽略中间 CNAME 链差异）', () {
      final DnsCompareSummary consistent =
          DnsLookupService.buildDnsCompareSummary(
            domain: 'example.com',
            recordType: 'A',
            entries: <DnsCompareEntry>[
              const DnsCompareEntry(
                mode: DnsResolverMode.system,
                resolverLabel: 'System',
                result: DnsQueryResult(
                  domain: 'example.com',
                  recordType: 'A',
                  resolverLabel: 'System',
                  latencyMs: 18,
                  records: <DnsAnswerRecord>[
                    DnsAnswerRecord(
                      name: 'example.com',
                      type: 'A',
                      data: '93.184.216.34',
                    ),
                  ],
                ),
              ),
              const DnsCompareEntry(
                mode: DnsResolverMode.cloudflareDoh,
                resolverLabel: 'Cloudflare DoH',
                result: DnsQueryResult(
                  domain: 'example.com',
                  recordType: 'A',
                  resolverLabel: 'Cloudflare DoH',
                  latencyMs: 42,
                  records: <DnsAnswerRecord>[
                    DnsAnswerRecord(
                      name: 'example.com.',
                      type: 'CNAME',
                      data: 'edge.example.net.',
                      ttl: 300,
                    ),
                    DnsAnswerRecord(
                      name: 'edge.example.net.',
                      type: 'A',
                      data: '93.184.216.34',
                      ttl: 300,
                    ),
                  ],
                ),
              ),
            ],
          );
      expect(consistent.isConsistent, isTrue);
      expect(consistent.hasDivergence, isFalse);
      expect(consistent.fastestEntry?.mode, DnsResolverMode.system);

      final DnsCompareSummary divergent =
          DnsLookupService.buildDnsCompareSummary(
            domain: 'example.com',
            recordType: 'A',
            entries: <DnsCompareEntry>[
              const DnsCompareEntry(
                mode: DnsResolverMode.cloudflareDoh,
                resolverLabel: 'Cloudflare DoH',
                result: DnsQueryResult(
                  domain: 'example.com',
                  recordType: 'A',
                  resolverLabel: 'Cloudflare DoH',
                  latencyMs: 35,
                  records: <DnsAnswerRecord>[
                    DnsAnswerRecord(
                      name: 'example.com',
                      type: 'A',
                      data: '1.1.1.1',
                    ),
                  ],
                ),
              ),
              const DnsCompareEntry(
                mode: DnsResolverMode.googleDoh,
                resolverLabel: 'Google DoH',
                result: DnsQueryResult(
                  domain: 'example.com',
                  recordType: 'A',
                  resolverLabel: 'Google DoH',
                  latencyMs: 50,
                  records: <DnsAnswerRecord>[
                    DnsAnswerRecord(
                      name: 'example.com',
                      type: 'A',
                      data: '1.1.1.1',
                    ),
                  ],
                ),
              ),
              const DnsCompareEntry(
                mode: DnsResolverMode.system,
                resolverLabel: 'System',
                result: DnsQueryResult(
                  domain: 'example.com',
                  recordType: 'A',
                  resolverLabel: 'System',
                  latencyMs: 10,
                  records: <DnsAnswerRecord>[
                    DnsAnswerRecord(
                      name: 'example.com',
                      type: 'A',
                      data: '198.51.100.99',
                    ),
                  ],
                ),
              ),
            ],
          );
      expect(divergent.isConsistent, isFalse);
      expect(divergent.hasDivergence, isTrue);
      expect(divergent.entries[0].isDivergent, isFalse);
      expect(divergent.entries[1].isDivergent, isFalse);
      expect(divergent.entries[2].isDivergent, isTrue);
    });

    test('正确识别 RDAP 目标类型、提取根域并解析域名与 IP RDAP JSON', () {
      final ({RdapQueryType type, String target})? domainTarget =
          RdapTargetHelper.classifyRdapTarget(
            'https://panel.example.com:8443/login',
          );
      expect(domainTarget?.type, RdapQueryType.domain);
      expect(domainTarget?.target, 'panel.example.com');

      final ({RdapQueryType type, String target})? ipTarget =
          RdapTargetHelper.classifyRdapTarget('1.1.1.1');
      expect(ipTarget?.type, RdapQueryType.ip);
      expect(ipTarget?.target, '1.1.1.1');

      final ({RdapQueryType type, String target})? asnTarget =
          RdapTargetHelper.classifyRdapTarget('AS13335');
      expect(asnTarget?.type, RdapQueryType.asn);
      expect(asnTarget?.target, '13335');

      expect(
        RdapTargetHelper.extractApexDomainCandidate('panel.example.com'),
        'example.com',
      );
      expect(
        RdapTargetHelper.extractApexDomainCandidate('api.foo.co.uk'),
        'foo.co.uk',
      );
      expect(
        RdapTargetHelper.extractApexDomainCandidate('example.com'),
        isNull,
      );

      final RdapLookupResult domainResult = RdapWhoisService.parseRdapJson(
        json: <String, dynamic>{
          'ldhName': 'example.com',
          'handle': '2336799_DOMAIN_COM-VRSN',
          'status': <String>['client transfer prohibited'],
          'secureDNS': <String, dynamic>{'delegationSigned': true},
          'nameservers': <Map<String, dynamic>>[
            <String, dynamic>{'ldhName': 'NS1.EXAMPLE.COM'},
            <String, dynamic>{'ldhName': 'NS2.EXAMPLE.COM'},
          ],
          'events': <Map<String, dynamic>>[
            <String, dynamic>{
              'eventAction': 'registration',
              'eventDate': '1995-08-14T04:00:00Z',
            },
            <String, dynamic>{
              'eventAction': 'expiration',
              'eventDate': '2030-08-13T04:00:00Z',
            },
          ],
          'entities': <Map<String, dynamic>>[
            <String, dynamic>{
              'roles': <String>['registrar'],
              'vcardArray': <dynamic>[
                'vcard',
                <dynamic>[
                  <dynamic>['fn', <String, dynamic>{}, 'text', 'Example Registrar LLC'],
                ],
              ],
              'entities': <Map<String, dynamic>>[
                <String, dynamic>{
                  'roles': <String>['abuse'],
                  'vcardArray': <dynamic>[
                    'vcard',
                    <dynamic>[
                      <dynamic>['email', <String, dynamic>{}, 'text', 'abuse@registrar.example'],
                    ],
                  ],
                },
              ],
            },
          ],
        },
        query: 'panel.example.com',
        resolvedTarget: 'example.com',
        queryType: RdapQueryType.domain,
        fallbackToApex: true,
        sourceServer: 'rdap.verisign.com',
        latencyMs: 180,
      );
      expect(domainResult.displayName, 'example.com');
      expect(domainResult.registrar, 'Example Registrar LLC');
      expect(domainResult.abuseEmail, 'abuse@registrar.example');
      expect(domainResult.dnssecSigned, isTrue);
      expect(domainResult.nameservers, <String>[
        'ns1.example.com',
        'ns2.example.com',
      ]);
      expect(domainResult.registeredAt, isNotNull);
      expect(domainResult.expiresAt, isNotNull);
      expect(domainResult.fallbackToApex, isTrue);

      final RdapLookupResult ipResult = RdapWhoisService.parseRdapJson(
        json: <String, dynamic>{
          'handle': '1.1.1.0 - 1.1.1.255',
          'name': 'APNIC-LABS',
          'country': 'AU',
          'startAddress': '1.1.1.0',
          'endAddress': '1.1.1.255',
          'cidr0_cidrs': <Map<String, dynamic>>[
            <String, dynamic>{'v4prefix': '1.1.1.0', 'length': 24},
          ],
        },
        query: '1.1.1.1',
        resolvedTarget: '1.1.1.1',
        queryType: RdapQueryType.ip,
        fallbackToApex: false,
        sourceServer: 'rdap.apnic.net',
        latencyMs: 95,
      );
      expect(ipResult.displayName, 'APNIC-LABS');
      expect(ipResult.country, 'AU');
      expect(ipResult.cidrList, <String>['1.1.1.0/24']);
      expect(ipResult.ipRange, '1.1.1.0 - 1.1.1.255');
    });

    test('WHOIS 回退解析支持 .cn、通用格式、IANA 引导提取与未注册拦截', () {
      const String ianaSample = '''
% IANA WHOIS server
refer:        whois.cnnic.cn
whois:        whois.cnnic.cn
''';
      expect(
        WhoisFallbackService.extractWhoisReferralHost(ianaSample),
        'whois.cnnic.cn',
      );

      const String cnWhoisSample = '''
Domain Name: example.cn
ROID: 20190902s10001s16140916-cn
Domain Status: ok
Sponsoring Registrar: Example Cloud Registrar
Name Server: alpha.ns.cloudflare.com
Name Server: beta.ns.cloudflare.com
Registration Time: 2019-09-02 01:11:05
Expiration Time: 2032-09-02 01:11:05
DNSSEC: unsigned
''';
      final RdapLookupResult? cnResult = WhoisFallbackService.parseWhoisText(
        rawText: cnWhoisSample,
        query: 'example.cn',
        resolvedTarget: 'example.cn',
        fallbackToApex: false,
        sourceServer: 'whois.cnnic.cn',
        latencyMs: 120,
      );
      expect(cnResult, isNotNull);
      expect(cnResult!.displayName, 'example.cn');
      expect(cnResult.handle, '20190902s10001s16140916-cn');
      expect(cnResult.registrar, 'Example Cloud Registrar');
      expect(cnResult.nameservers, <String>[
        'alpha.ns.cloudflare.com',
        'beta.ns.cloudflare.com',
      ]);
      expect(cnResult.statuses, <String>['ok']);
      expect(cnResult.dnssecSigned, isFalse);
      expect(cnResult.registeredAt, isNotNull);
      expect(cnResult.expiresAt?.year, 2032);
      expect(cnResult.expiresAt?.month, 9);
      expect(cnResult.expiresAt?.day, 2);

      const String notFoundSample = 'No matching record.';
      expect(
        WhoisFallbackService.parseWhoisText(
          rawText: notFoundSample,
          query: 'unregistered-demo.cn',
          resolvedTarget: 'unregistered-demo.cn',
          fallbackToApex: false,
          sourceServer: 'whois.cnnic.cn',
          latencyMs: 80,
        ),
        isNull,
      );
    });

    test('IANA 域名引导 JSON 解析优先选择 HTTPS 并正确拼接实体查询 URI', () {
      // 同时存在 HTTP 与 HTTPS 候选地址时优先选择 HTTPS 并补齐末尾斜杠
      expect(
        RdapBootstrapService.selectPreferredBaseUrl(<dynamic>[
          'http://rdap.example.test/rdap',
          'https://rdap.example.test/rdap',
        ]),
        'https://rdap.example.test/rdap/',
      );
      expect(
        RdapBootstrapService.selectPreferredBaseUrl(<dynamic>[
          'http://rdap.cctld.kg',
        ]),
        'http://rdap.cctld.kg/',
      );
      expect(
        RdapBootstrapService.selectPreferredBaseUrl(<dynamic>[
          'ftp://invalid.example/',
          '',
        ]),
        '',
      );

      // 解析标准 RFC 9224 dns.json 条目并规范化小写顶级域键名
      const String dnsBootstrapJson = '''
{
  "version": "1.0",
  "services": [
    [
      ["COM", "net"],
      ["http://rdap.verisign.com/com/v1/", "https://rdap.verisign.com/com/v1"]
    ],
    [
      ["kg"],
      ["http://rdap.cctld.kg"]
    ]
  ]
}
''';
      final Map<String, String> dnsMap =
          RdapBootstrapService.parseDnsBootstrapJson(dnsBootstrapJson);
      expect(dnsMap['com'], 'https://rdap.verisign.com/com/v1/');
      expect(dnsMap['net'], 'https://rdap.verisign.com/com/v1/');
      expect(dnsMap['kg'], 'http://rdap.cctld.kg/');
      expect(dnsMap.containsKey('cn'), isFalse);

      // 校验域名、IPv4、IPv6（保留冒号）与 ASN 查询地址构造
      expect(
        RdapBootstrapService.buildEntityLookupUri(
          baseUrl: 'https://rdap.verisign.com/com/v1',
          type: RdapQueryType.domain,
          target: 'example.com',
        ).toString(),
        'https://rdap.verisign.com/com/v1/domain/example.com',
      );
      expect(
        RdapBootstrapService.buildEntityLookupUri(
          baseUrl: 'https://rdap.apnic.net/',
          type: RdapQueryType.ip,
          target: '1.1.1.1',
        ).toString(),
        'https://rdap.apnic.net/ip/1.1.1.1',
      );
      expect(
        RdapBootstrapService.buildEntityLookupUri(
          baseUrl: 'https://rdap.arin.net/registry/',
          type: RdapQueryType.ip,
          target: '2606:4700:4700::1111',
        ).toString(),
        'https://rdap.arin.net/registry/ip/2606:4700:4700::1111',
      );
      expect(
        RdapBootstrapService.buildEntityLookupUri(
          baseUrl: 'https://rdap.arin.net/registry',
          type: RdapQueryType.asn,
          target: '13335',
        ).toString(),
        'https://rdap.arin.net/registry/autnum/13335',
      );
    });

    test('IANA IPv4/IPv6 CIDR 最长前缀匹配与 ASN 单值/区间匹配准确', () {
      // IPv4 重叠网段应命中更长的 /24 前缀，且忽略非法地址族条目
      const String ipv4Json = '''
{
  "services": [
    [
      ["1.0.0.0/8", "2600::/12"],
      ["https://rdap.apnic.net/"]
    ],
    [
      ["1.1.1.0/24"],
      ["https://rdap.specific.example/"]
    ]
  ]
}
''';
      final List<RdapCidrBootstrapRule> ipv4Rules =
          RdapBootstrapService.parseIpBootstrapJson(
            ipv4Json,
            addressType: InternetAddressType.IPv4,
          );
      expect(ipv4Rules.length, 2);
      expect(
        RdapBootstrapService.matchIpBaseUrl(
          InternetAddress('1.1.1.1'),
          ipv4Rules,
        ),
        'https://rdap.specific.example/',
      );
      expect(
        RdapBootstrapService.matchIpBaseUrl(
          InternetAddress('1.2.3.4'),
          ipv4Rules,
        ),
        'https://rdap.apnic.net/',
      );
      expect(
        RdapBootstrapService.matchIpBaseUrl(
          InternetAddress('8.8.8.8'),
          ipv4Rules,
        ),
        '',
      );
      expect(
        RdapBootstrapService.matchIpBaseUrl(
          InternetAddress('2606:4700:4700::1111'),
          ipv4Rules,
        ),
        '',
      );

      // IPv6 重叠网段应命中更长的 /23 前缀
      const String ipv6Json = '''
{
  "services": [
    [
      ["2600::/12"],
      ["https://rdap.arin.net/registry/"]
    ],
    [
      ["2606:4700::/32"],
      ["https://rdap.specific-v6.example/"]
    ]
  ]
}
''';
      final List<RdapCidrBootstrapRule> ipv6Rules =
          RdapBootstrapService.parseIpBootstrapJson(
            ipv6Json,
            addressType: InternetAddressType.IPv6,
          );
      expect(
        RdapBootstrapService.matchIpBaseUrl(
          InternetAddress('2606:4700:4700::1111'),
          ipv6Rules,
        ),
        'https://rdap.specific-v6.example/',
      );
      expect(
        RdapBootstrapService.matchIpBaseUrl(
          InternetAddress('2600:1400::1'),
          ipv6Rules,
        ),
        'https://rdap.arin.net/registry/',
      );

      // ASN 同时支持单值与闭区间并优先命中跨度最窄规则
      const String asnJson = '''
{
  "services": [
    [
      ["13000-14000", "64512"],
      ["https://rdap.arin.net/registry/"]
    ],
    [
      ["13335"],
      ["https://rdap.exact-asn.example/"]
    ]
  ]
}
''';
      final List<RdapAsnBootstrapRule> asnRules =
          RdapBootstrapService.parseAsnBootstrapJson(asnJson);
      expect(
        RdapBootstrapService.matchAsnBaseUrl(13335, asnRules),
        'https://rdap.exact-asn.example/',
      );
      expect(
        RdapBootstrapService.matchAsnBaseUrl(13500, asnRules),
        'https://rdap.arin.net/registry/',
      );
      expect(
        RdapBootstrapService.matchAsnBaseUrl(64512, asnRules),
        'https://rdap.arin.net/registry/',
      );
      expect(RdapBootstrapService.matchAsnBaseUrl(99999, asnRules), '');
    });

    test('RDAP 错误文本格式化剥离 Dart 内部异常前缀并保留业务文案', () {
      expect(
        RdapTargetHelper.formatLookupError(
          const RdapLookupException('查询「example.com」超时，请检查网络连接后重试'),
        ),
        '查询「example.com」超时，请检查网络连接后重试',
      );
      expect(
        RdapTargetHelper.formatLookupError(
          StateError('未查询到「example.com」的 RDAP 注册记录'),
        ),
        '未查询到「example.com」的 RDAP 注册记录',
      );
      expect(
        RdapTargetHelper.formatLookupError(
          const FormatException('请输入有效的域名、IP 地址或 AS 编号'),
        ),
        '请输入有效的域名、IP 地址或 AS 编号',
      );
      expect(
        RdapTargetHelper.formatLookupError(
          const HttpException('RDAP 服务返回 HTTP 503'),
        ),
        'RDAP 服务返回 HTTP 503',
      );
    });

    test('PublicSuffixUtils、PunycodeUtils 与门户 Cookie 回退域计算准确', () {
      expect(
        PublicSuffixUtils.extractRegistrableDomain('sub.univ.edu.hk'),
        'univ.edu.hk',
      );
      expect(
        PublicSuffixUtils.extractRegistrableDomain('sub.org.ac.cn'),
        'org.ac.cn',
      );
      expect(
        PublicSuffixUtils.extractRegistrableDomain('192.168.1.10'),
        isNull,
      );

      expect(PunycodeUtils.labelToAscii('münchen'), 'xn--mnchen-3ya');
      expect(PunycodeUtils.labelToAscii('中国'), 'xn--fiqs8s');
      expect(
        PunycodeUtils.domainToAscii('中文。中国'),
        'xn--fiq228c.xn--fiqs8s',
      );

      expect(AuthRepository.resolveFallbackCookieDomain('192.168.1.10'), isNull);
      expect(
        AuthRepository.resolveFallbackCookieDomain('2001:db8::10'),
        isNull,
      );
      expect(
        AuthRepository.resolveFallbackCookieDomain('auth.example.com'),
        'example.com',
      );
      expect(
        AuthRepository.resolveFallbackCookieDomain('auth.example.com.cn'),
        'example.com.cn',
      );
      expect(
        AuthRepository.resolveFallbackCookieDomain('auth.example.co.uk'),
        'example.co.uk',
      );
    });

    test('IDN Punycode 引导、到期不足 24 小时负值、WHOIS SSRF 防护与 TCPing 取消生效', () async {
      // IDN 域名分类与 RDAP URI 构造应自动转换为 Punycode ASCII
      final ({RdapQueryType type, String target})? idnTarget =
          RdapTargetHelper.classifyRdapTarget('中文。中国');
      expect(idnTarget?.type, RdapQueryType.domain);
      expect(idnTarget?.target, 'xn--fiq228c.xn--fiqs8s');
      expect(
        RdapBootstrapService.buildEntityLookupUri(
          baseUrl: 'https://rdap.example.test/v1',
          type: RdapQueryType.domain,
          target: '中文.中国',
        ).toString(),
        'https://rdap.example.test/v1/domain/xn--fiq228c.xn--fiqs8s',
      );

      // 已过期不足 24 小时应记为 -1 而非 0
      final DateTime baseNow = DateTime.utc(2026, 12, 11, 12, 0, 0);
      expect(
        FormatUtils.computeDaysUntilExpiry(
          baseNow.subtract(const Duration(hours: 2)),
          now: baseNow,
        ),
        -1,
      );
      expect(
        FormatUtils.computeDaysUntilExpiry(
          baseNow.subtract(const Duration(hours: 25)),
          now: baseNow,
        ),
        -2,
      );
      expect(
        FormatUtils.computeDaysUntilExpiry(
          baseNow.add(const Duration(hours: 2)),
          now: baseNow,
        ),
        0,
      );
      expect(
        FormatUtils.computeDaysUntilExpiry(
          baseNow.add(const Duration(hours: 25)),
          now: baseNow,
        ),
        1,
      );

      // WHOIS 转介主机应拦截 IP 字面量、localhost 与内网保留后缀
      expect(
        WhoisFallbackService.extractWhoisReferralHost('refer: 127.0.0.1\n'),
        '',
      );
      expect(
        WhoisFallbackService.extractWhoisReferralHost('refer: [::1]\n'),
        '',
      );
      expect(
        WhoisFallbackService.extractWhoisReferralHost('refer: localhost\n'),
        '',
      );
      expect(
        WhoisFallbackService.extractWhoisReferralHost(
          'refer: whois.corp.local\nwhois: whois.internal\n',
        ),
        '',
      );
      expect(
        WhoisFallbackService.extractWhoisReferralHost(
          'refer: 10.0.0.1\nwhois: whois.cnnic.cn\n',
        ),
        'whois.cnnic.cn',
      );

      // TcpingCancellationToken 应在首个样本回调取消后立即中止后续轮次与长间隔休眠
      final ServerSocket server = await ServerSocket.bind(
        InternetAddress.loopbackIPv4,
        0,
      );
      addTearDown(server.close);
      server.listen((Socket client) => client.destroy());

      final TcpingCancellationToken token = TcpingCancellationToken();
      final Stopwatch sw = Stopwatch()..start();
      final TcpingSummary summary = await TcpingService.runTcping(
        host: InternetAddress.loopbackIPv4.address,
        port: server.port,
        count: 8,
        interval: const Duration(seconds: 5),
        cancellationToken: token,
        onSample: (_) => token.cancel(),
      );
      sw.stop();

      expect(summary.samples.length, 1);
      expect(summary.samples.first.success, isTrue);
      expect(sw.elapsedMilliseconds, lessThan(2000));
    });
  });
}
