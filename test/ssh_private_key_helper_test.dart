import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pi_cloud_app/features/terminal/models/ssh_private_key_helper.dart';

void main() {
  /// 构造测试用合法 OpenSSH Ed25519 私钥（未加密 / 加密）
  OpenSSHEd25519KeyPair createSampleKeyPair() {
    final Uint8List pub = Uint8List.fromList(List<int>.generate(32, (i) => i + 1));
    final Uint8List priv = Uint8List.fromList(
      List<int>.generate(64, (i) => (i + 1) % 256),
    );
    return OpenSSHEd25519KeyPair(pub, priv, 'test@picloud');
  }

  group('SshPrivateKeyHelper 清洗、格式检测与容错解析', () {
    test('自动去除 UTF-8 BOM 与首尾杂注释并正确解析未加密私钥', () {
      final String rawPem = createSampleKeyPair().toPem();
      final String dirtyPem = '\uFEFF# exported key\r\n$rawPem\r\n# end\r\n';

      final SshPrivateKeyInspection info = SshPrivateKeyHelper.inspect(dirtyPem);
      expect(info.isSupportedFormat, isTrue);
      expect(info.isEncrypted, isFalse);
      expect(info.pemType, 'OPENSSH PRIVATE KEY');

      // 即使误传非空口令，未加密私钥也应自动忽略并解析成功（不抛 ArgumentError）
      final List<SSHKeyPair> pairs = SshPrivateKeyHelper.parseKeyPairs(
        dirtyPem,
        passphrase: 'accidentally-entered-password',
      );
      expect(pairs.length, 1);
      expect(pairs.first.type, 'ssh-ed25519');
    });

    test('加密 OpenSSH 私钥使用正确口令可解密，错误口令抛出明确中文提示', () {
      final String encryptedPem = createSampleKeyPair().toPem(
        passphrase: 'CorrectPass#2026',
        rounds: 2,
      );

      final SshPrivateKeyInspection info = SshPrivateKeyHelper.inspect(
        encryptedPem,
      );
      expect(info.isSupportedFormat, isTrue);
      expect(info.isEncrypted, isTrue);

      final List<SSHKeyPair> pairs = SshPrivateKeyHelper.parseKeyPairs(
        encryptedPem,
        passphrase: 'CorrectPass#2026',
      );
      expect(pairs.length, 1);

      expect(
        () => SshPrivateKeyHelper.parseKeyPairs(
          encryptedPem,
          passphrase: 'WrongPass',
        ),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            contains('口令错误'),
          ),
        ),
      );
    });

    test('识别 PKCS#8 与 3DES 传统加密私钥并给出转换指引', () {
      const String pkcs8 =
          '-----BEGIN ENCRYPTED PRIVATE KEY-----\nAAAA\n-----END ENCRYPTED PRIVATE KEY-----';
      final SshPrivateKeyInspection pkcs8Info = SshPrivateKeyHelper.inspect(
        pkcs8,
      );
      expect(pkcs8Info.isSupportedFormat, isFalse);
      expect(pkcs8Info.unsupportedReason, contains('PKCS#8'));
      expect(pkcs8Info.unsupportedReason, contains('ssh-keygen'));

      const String legacy3Des =
          '-----BEGIN RSA PRIVATE KEY-----\n'
          'Proc-Type: 4,ENCRYPTED\n'
          'DEK-Info: DES-EDE3-CBC,0123456789ABCDEF\n\n'
          'AAAA\n'
          '-----END RSA PRIVATE KEY-----';
      final SshPrivateKeyInspection desInfo = SshPrivateKeyHelper.inspect(
        legacy3Des,
      );
      expect(desInfo.isSupportedFormat, isFalse);
      expect(desInfo.unsupportedReason, contains('DES-EDE3-CBC'));
    });

    test('后台 Isolate 校验加密私钥可正常通过并按语言返回口令错误提示', () async {
      final String encryptedPem = createSampleKeyPair().toPem(
        passphrase: 'IsolatePass#2026',
        rounds: 2,
      );

      await expectLater(
        SshPrivateKeyHelper.validateKeyPairsInIsolate(
          cleanedPem: encryptedPem,
          passphrase: 'IsolatePass#2026',
          localeCode: 'zh',
        ),
        completes,
      );

      await expectLater(
        SshPrivateKeyHelper.validateKeyPairsInIsolate(
          cleanedPem: encryptedPem,
          passphrase: 'WrongPass',
          localeCode: 'zh',
        ),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            contains('口令错误'),
          ),
        ),
      );

      await expectLater(
        SshPrivateKeyHelper.validateKeyPairsInIsolate(
          cleanedPem: encryptedPem,
          passphrase: 'WrongPass',
          localeCode: 'en',
        ),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            contains('Incorrect passphrase'),
          ),
        ),
      );
    });
  });
}
