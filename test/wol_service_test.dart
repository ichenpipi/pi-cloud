import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/data/models/wol_device.dart';
import 'package:pi_cloud_app/features/tools/services/lan_scanner_service.dart';
import 'package:pi_cloud_app/features/tools/services/wol_service.dart';

void main() {
  group('WolDevice MAC 与 SecureON 规范化校验', () {
    test('兼容冒号、连字符、点分与无分隔格式并输出大写冒号格式', () {
      expect(
        WolDevice.normalizeMacAddress('aa:bb:cc:dd:ee:ff'),
        'AA:BB:CC:DD:EE:FF',
      );
      expect(
        WolDevice.normalizeMacAddress('00-00-5e-00-53-01'),
        '00:00:5E:00:53:01',
      );
      expect(
        WolDevice.normalizeMacAddress('aabb.ccdd.eeff'),
        'AA:BB:CC:DD:EE:FF',
      );
      expect(
        WolDevice.normalizeMacAddress('  001122334455  '),
        '00:11:22:33:44:55',
      );
      expect(WolDevice.normalizeMacAddress('AA:BB:CC:DD:EE'), isNull);
      expect(WolDevice.normalizeMacAddress('GG:BB:CC:DD:EE:FF'), isNull);
    });

    test('正确解析 4 字节 IPv4 / 8 位十六进制与 6 字节 MAC SecureON 密码', () {
      expect(WolDevice.parseSecureOnPassword(''), isEmpty);
      expect(
        WolDevice.parseSecureOnPassword('192.168.1.10'),
        <int>[192, 168, 1, 10],
      );
      expect(
        WolDevice.parseSecureOnPassword('DE:AD:BE:EF'),
        <int>[0xDE, 0xAD, 0xBE, 0xEF],
      );
      expect(
        WolDevice.parseSecureOnPassword('01-23-45-67-89-AB'),
        <int>[0x01, 0x23, 0x45, 0x67, 0x89, 0xAB],
      );
      expect(WolDevice.parseSecureOnPassword('123456'), isNull);
      expect(WolDevice.parseSecureOnPassword('256.1.1.1'), isNull);
    });
  });

  group('WolService 魔术包、子网广播与 SSH 中继命令', () {
    test('构造标准 102 字节与带 SecureON 的 106/108 字节魔术包', () {
      final Uint8List packet = WolService.buildMagicPacket(
        macAddress: '00-00-5e-00-53-01',
      );
      expect(packet.length, 102);
      expect(packet.sublist(0, 6), <int>[0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]);

      const List<int> expectedMac = <int>[0x00, 0x00, 0x5E, 0x00, 0x53, 0x01];
      for (int i = 0; i < 16; i += 1) {
        final int start = 6 + i * 6;
        expect(packet.sublist(start, start + 6), expectedMac);
      }

      final Uint8List with4BytePass = WolService.buildMagicPacket(
        macAddress: '00:00:5E:00:53:01',
        secureOnBytes: const <int>[10, 20, 30, 40],
      );
      expect(with4BytePass.length, 106);
      expect(with4BytePass.sublist(102, 106), <int>[10, 20, 30, 40]);

      final Uint8List with6BytePass = WolService.buildMagicPacket(
        macAddress: '00:00:5E:00:53:01',
        secureOnBytes: const <int>[1, 2, 3, 4, 5, 6],
      );
      expect(with6BytePass.length, 108);
      expect(with6BytePass.sublist(102, 108), <int>[1, 2, 3, 4, 5, 6]);

      expect(
        () => WolService.buildMagicPacket(
          macAddress: '00:00:5E:00:53:01',
          secureOnBytes: const <int>[1, 2, 3],
        ),
        throwsFormatException,
      );
    });

    test('仅从活跃 Wi-Fi 与有线私有 IPv4 网卡推导去重后的子网广播地址', () {
      const List<LocalNetworkInterfaceInfo> interfaces =
          <LocalNetworkInterfaceInfo>[
            LocalNetworkInterfaceInfo(
              name: 'wlan0',
              type: LocalInterfaceType.wifi,
              addresses: <LocalNetworkAddressInfo>[
                LocalNetworkAddressInfo(
                  address: '192.168.10.101',
                  isIpv6: false,
                  isPrivateIpv4: true,
                  ipv4SubnetPrefix: '192.168.10',
                ),
                LocalNetworkAddressInfo(
                  address: 'fe80::1',
                  isIpv6: true,
                  isPrivateIpv4: false,
                ),
              ],
            ),
            LocalNetworkInterfaceInfo(
              name: 'tun0',
              type: LocalInterfaceType.vpn,
              addresses: <LocalNetworkAddressInfo>[
                LocalNetworkAddressInfo(
                  address: '100.64.0.2',
                  isIpv6: false,
                  isPrivateIpv4: true,
                  ipv4SubnetPrefix: '100.64.0',
                ),
              ],
            ),
            LocalNetworkInterfaceInfo(
              name: 'eth0',
              type: LocalInterfaceType.ethernet,
              addresses: <LocalNetworkAddressInfo>[
                LocalNetworkAddressInfo(
                  address: '10.0.1.50',
                  isIpv6: false,
                  isPrivateIpv4: true,
                  ipv4SubnetPrefix: '10.0.1',
                ),
              ],
            ),
          ];

      final List<WolBroadcastCandidate> candidates =
          WolService.deriveBroadcastCandidates(interfaces);
      expect(candidates.length, 2);
      expect(candidates[0].broadcastAddress, '192.168.10.255');
      expect(candidates[0].localIpv4, '192.168.10.101');
      expect(candidates[1].broadcastAddress, '10.0.1.255');
      expect(candidates[1].localIpv4, '10.0.1.50');
    });

    test('SSH 中继自动工具命令正确转义接口名并包含回退工具链', () {
      const WolDevice device = WolDevice(
        id: 'wol_1',
        name: 'Desktop',
        macAddress: '00-00-5e-00-53-01',
        mode: WolMode.sshRelay,
        broadcastAddress: '192.168.10.255',
        port: 9,
        sshHostId: 'ssh_1',
        relayMethod: WolRelayMethod.autoTool,
        relayInterface: "br-lan;id'",
      );

      final String cmd = WolService.buildSshRelayCommand(device);
      expect(cmd, contains("etherwake -b -i 'br-lan;id'\\''' '00:00:5E:00:53:01'"));
      expect(cmd, contains('wakeonlan -i'));
      expect(cmd, contains('python3 -c'));
    });

    test('SSH 中继自定义命令正确替换占位符并校验空命令', () {
      const WolDevice withTemplate = WolDevice(
        id: 'wol_2',
        name: 'Desktop',
        macAddress: '00-00-5e-00-53-01',
        mode: WolMode.sshRelay,
        broadcastAddress: '192.168.10.255',
        port: 7,
        sshHostId: 'ssh_1',
        relayMethod: WolRelayMethod.customCommand,
        relayInterface: 'br-lan',
        customCommand: '/opt/wake.sh {{mac}} {{iface}} {{broadcast}} {{port}}',
      );
      expect(
        WolService.buildSshRelayCommand(withTemplate),
        '/opt/wake.sh 00:00:5E:00:53:01 br-lan 192.168.10.255 7',
      );

      const WolDevice emptyCustom = WolDevice(
        id: 'wol_3',
        name: 'Desktop',
        macAddress: '00:00:5E:00:53:01',
        mode: WolMode.sshRelay,
        sshHostId: 'ssh_1',
        relayMethod: WolRelayMethod.customCommand,
        customCommand: '   ',
      );
      expect(
        () => WolService.buildSshRelayCommand(emptyCustom),
        throwsFormatException,
      );
    });
  });
}
