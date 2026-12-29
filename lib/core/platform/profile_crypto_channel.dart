import 'dart:convert';

import 'package:flutter/services.dart';

import '../logging/app_logger.dart';

/// 备份凭据解密口令错误或密文校验失败异常
class ProfilePassphraseInvalidException implements Exception {
  /// 构造口令校验失败异常
  const ProfilePassphraseInvalidException([this.detail = '']);

  /// 底层失败补充信息
  final String detail;

  @override
  String toString() {
    if (detail.isEmpty) {
      return 'ProfilePassphraseInvalidException';
    }

    return 'ProfilePassphraseInvalidException: $detail';
  }
}

/// 统一配置敏感凭据块 Android 原生加解密通道
///
/// 通过 Android 原生 `javax.crypto`（PBKDF2-HMAC-SHA256 + AES-256-GCM）对可选的
/// `credentials` JSON 块执行口令加密与解密，避免引入第三方纯 Dart 加密库。
final class ProfileCryptoChannel {
  /// 禁止实例化
  ProfileCryptoChannel._();

  /// 与 Android 原生层约定的配置加解密 MethodChannel 名称
  static const MethodChannel channel = MethodChannel(
    'com.ichenpipi.picloud/profile_crypto',
  );

  /// 默认密钥派生算法标识
  static const String kdfPbkdf2HmacSha256 = 'PBKDF2-HMAC-SHA256';

  /// 默认对称认证加密算法标识
  static const String cipherAes256Gcm = 'AES-256-GCM';

  /// 默认 PBKDF2 迭代次数
  static const int defaultIterations = 120000;

  /// 使用 [passphrase] 加密凭据 JSON 映射表，返回含算法参数与密文的 JSON 信封
  static Future<Map<String, dynamic>> encryptCredentials({
    required Map<String, dynamic> credentials,
    required String passphrase,
  }) async {
    // 校验非空口令后再调用原生加密通道
    if (passphrase.isEmpty) {
      throw ArgumentError.value(passphrase, 'passphrase', 'Must not be empty');
    }

    // 调用原生通道执行 PBKDF2 密钥派生与 AES-256-GCM 加密
    try {
      final Map<Object?, Object?>? raw = await channel
          .invokeMapMethod<Object?, Object?>('encryptJson', <String, Object>{
            'plaintext': jsonEncode(credentials),
            'passphrase': passphrase,
            'iterations': defaultIterations,
          });
      if (raw == null) {
        throw const FormatException('Native encryption returned empty result.');
      }

      final Map<String, dynamic> envelope = <String, dynamic>{};
      for (final MapEntry<Object?, Object?> entry in raw.entries) {
        if (entry.key is String) {
          envelope[entry.key as String] = entry.value;
        }
      }
      return envelope;
    } on MissingPluginException {
      throw UnsupportedError(
        'Native profile encryption is only supported on Android.',
      );
    } on PlatformException catch (error) {
      AppLogger.warn(
        modulePath: 'core/platform',
        className: 'ProfileCryptoChannel',
        methodName: 'encryptCredentials',
        message: 'Native profile credentials encryption failed.',
        params: <String, Object?>{'code': error.code},
      );
      rethrow;
    }
  }

  /// 使用 [passphrase] 解密密文凭据信封，还原原始凭据 JSON 映射表
  ///
  /// 口令错误或密文认证标签校验失败时抛出 [ProfilePassphraseInvalidException]。
  static Future<Map<String, dynamic>> decryptCredentials({
    required Map<String, dynamic> envelope,
    required String passphrase,
  }) async {
    // 校验口令与密文信封必填字段
    if (passphrase.isEmpty) {
      throw const ProfilePassphraseInvalidException('Empty passphrase');
    }

    final String kdf = (envelope['kdf'] as String?) ?? '';
    final String cipher = (envelope['cipher'] as String?) ?? '';
    final int iterations = (envelope['iterations'] as num?)?.toInt() ?? 0;
    final String salt = (envelope['salt'] as String?) ?? '';
    final String iv = (envelope['iv'] as String?) ?? '';
    final String ciphertext = (envelope['ciphertext'] as String?) ?? '';

    if (kdf != kdfPbkdf2HmacSha256 ||
        cipher != cipherAes256Gcm ||
        iterations < 10000 ||
        salt.isEmpty ||
        iv.isEmpty ||
        ciphertext.isEmpty) {
      throw const ProfilePassphraseInvalidException(
        'Malformed encrypted credentials envelope',
      );
    }

    // 调用原生通道校验 GCM 认证标签并解密明文 JSON
    try {
      final String? plaintext = await channel.invokeMethod<String>(
        'decryptJson',
        <String, Object>{
          'passphrase': passphrase,
          'iterations': iterations,
          'salt': salt,
          'iv': iv,
          'ciphertext': ciphertext,
        },
      );
      if (plaintext == null || plaintext.isEmpty) {
        throw const ProfilePassphraseInvalidException(
          'Empty decrypted payload',
        );
      }

      final Object? decoded = jsonDecode(plaintext);
      if (decoded is! Map<String, dynamic>) {
        throw const ProfilePassphraseInvalidException(
          'Decrypted credentials root is not an object',
        );
      }

      return decoded;
    } on MissingPluginException {
      throw UnsupportedError(
        'Native profile decryption is only supported on Android.',
      );
    } on PlatformException catch (error) {
      if (error.code == 'INVALID_PASSPHRASE') {
        throw const ProfilePassphraseInvalidException();
      }

      AppLogger.warn(
        modulePath: 'core/platform',
        className: 'ProfileCryptoChannel',
        methodName: 'decryptCredentials',
        message: 'Native profile credentials decryption failed.',
        params: <String, Object?>{'code': error.code},
      );
      rethrow;
    } on FormatException {
      throw const ProfilePassphraseInvalidException(
        'Decrypted credentials JSON is invalid',
      );
    }
  }
}
