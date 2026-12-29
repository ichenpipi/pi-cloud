import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/core/utils/network_input_validators.dart';

void main() {
  group('NetworkInputValidators.isValidHostOrIp', () {
    test('应接受合法 IPv4、IPv6、内网主机名、多级域名与 IDN 域名', () {
      expect(NetworkInputValidators.isValidHostOrIp('192.168.10.100'), isTrue);
      expect(NetworkInputValidators.isValidHostOrIp('255.255.255.255'), isTrue);
      expect(NetworkInputValidators.isValidHostOrIp('127.0.0.1'), isTrue);
      expect(NetworkInputValidators.isValidHostOrIp('::1'), isTrue);
      expect(NetworkInputValidators.isValidHostOrIp('fe80::1'), isTrue);
      expect(NetworkInputValidators.isValidHostOrIp('[2001:db8::1]'), isTrue);
      expect(NetworkInputValidators.isValidHostOrIp('localhost'), isTrue);
      expect(NetworkInputValidators.isValidHostOrIp('my-workstation'), isTrue);
      expect(NetworkInputValidators.isValidHostOrIp('nas.local'), isTrue);
      expect(
        NetworkInputValidators.isValidHostOrIp('sub-1.example.com.'),
        isTrue,
      );
      expect(NetworkInputValidators.isValidHostOrIp('例子.中国'), isTrue);
    });

    test('应拒绝非法 IPv4、带协议或端口地址、空白字符与非法标签', () {
      expect(NetworkInputValidators.isValidHostOrIp(''), isFalse);
      expect(NetworkInputValidators.isValidHostOrIp('   '), isFalse);
      expect(NetworkInputValidators.isValidHostOrIp('999.999.999.999'), isFalse);
      expect(NetworkInputValidators.isValidHostOrIp('192.168.1'), isFalse);
      expect(NetworkInputValidators.isValidHostOrIp('192.168.1.256'), isFalse);
      expect(NetworkInputValidators.isValidHostOrIp('192.168.1.1.1'), isFalse);
      expect(NetworkInputValidators.isValidHostOrIp('12345'), isFalse);
      expect(
        NetworkInputValidators.isValidHostOrIp('https://example.com'),
        isFalse,
      );
      expect(
        NetworkInputValidators.isValidHostOrIp('example.com/path'),
        isFalse,
      );
      expect(
        NetworkInputValidators.isValidHostOrIp('example.com:443'),
        isFalse,
      );
      expect(
        NetworkInputValidators.isValidHostOrIp('192.168.1.1:22'),
        isFalse,
      );
      expect(NetworkInputValidators.isValidHostOrIp('user@host'), isFalse);
      expect(NetworkInputValidators.isValidHostOrIp('foo bar.com'), isFalse);
      expect(NetworkInputValidators.isValidHostOrIp('测试主机'), isFalse);
      expect(NetworkInputValidators.isValidHostOrIp('-badhost'), isFalse);
      expect(NetworkInputValidators.isValidHostOrIp('badhost-'), isFalse);
      expect(NetworkInputValidators.isValidHostOrIp('.example.com'), isFalse);
      expect(NetworkInputValidators.isValidHostOrIp('a..b.com'), isFalse);
      expect(NetworkInputValidators.isValidHostOrIp('example.123'), isFalse);
      expect(NetworkInputValidators.isValidHostOrIp('[::1'), isFalse);
      expect(
        NetworkInputValidators.isValidHostOrIp(
          'localhost',
          allowSingleLabelHost: false,
        ),
        isFalse,
      );
    });
  });

  group('NetworkInputValidators.isValidPort', () {
    test('应校验端口区间与纯数字约束', () {
      expect(NetworkInputValidators.isValidPort('1'), isTrue);
      expect(NetworkInputValidators.isValidPort('9'), isTrue);
      expect(NetworkInputValidators.isValidPort('65535'), isTrue);
      expect(NetworkInputValidators.isValidPort('18080', min: 1024), isTrue);

      expect(NetworkInputValidators.isValidPort(''), isFalse);
      expect(NetworkInputValidators.isValidPort('0'), isFalse);
      expect(NetworkInputValidators.isValidPort('65536'), isFalse);
      expect(NetworkInputValidators.isValidPort('-1'), isFalse);
      expect(NetworkInputValidators.isValidPort('80.5'), isFalse);
      expect(NetworkInputValidators.isValidPort('80a'), isFalse);
      expect(NetworkInputValidators.isValidPort('80', min: 1024), isFalse);
    });
  });

  group('NetworkInputValidators.isValidNetworkInterface', () {
    test('应接受常见 Linux/OpenWrt 网卡名并拒绝越长或含非法字符的输入', () {
      expect(NetworkInputValidators.isValidNetworkInterface('eth0'), isTrue);
      expect(NetworkInputValidators.isValidNetworkInterface('br-lan'), isTrue);
      expect(
        NetworkInputValidators.isValidNetworkInterface('eth0.100'),
        isTrue,
      );
      expect(NetworkInputValidators.isValidNetworkInterface('eth0:0'), isTrue);
      expect(
        NetworkInputValidators.isValidNetworkInterface('veth1@if2'),
        isTrue,
      );
      expect(
        NetworkInputValidators.isValidNetworkInterface('a12345678901234'),
        isTrue,
      );

      expect(NetworkInputValidators.isValidNetworkInterface(''), isFalse);
      expect(NetworkInputValidators.isValidNetworkInterface('-eth0'), isFalse);
      expect(
        NetworkInputValidators.isValidNetworkInterface('a123456789012345'),
        isFalse,
      );
      expect(
        NetworkInputValidators.isValidNetworkInterface('eth0;rm'),
        isFalse,
      );
      expect(NetworkInputValidators.isValidNetworkInterface('eth 0'), isFalse);
    });
  });

  group('NetworkInputValidators 格式化器', () {
    TextEditingValue applyFormatters(
      String input,
      List<TextInputFormatter> formatters,
    ) {
      TextEditingValue value = TextEditingValue.empty;
      final TextEditingValue incoming = TextEditingValue(text: input);
      for (final TextInputFormatter formatter in formatters) {
        value = formatter.formatEditUpdate(
          TextEditingValue.empty,
          value.text.isEmpty ? incoming : value,
        );
      }
      return value;
    }

    test('端口与网卡格式化器应实时过滤非法字符并限制长度', () {
      expect(
        applyFormatters(
          '12a3456',
          NetworkInputValidators.portFormatters(),
        ).text,
        '12345',
      );
      expect(
        applyFormatters(
          'br-lan;id',
          NetworkInputValidators.networkInterfaceFormatters(),
        ).text,
        'br-lanid',
      );
      expect(
        applyFormatters(
          ' 192.168.1.1 ',
          NetworkInputValidators.hostFormatters(),
        ).text,
        '192.168.1.1',
      );
    });
  });
}
