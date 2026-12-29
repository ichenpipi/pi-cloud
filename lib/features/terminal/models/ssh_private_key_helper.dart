import 'dart:isolate';
import 'dart:ui';

import 'package:dartssh2/dartssh2.dart';

import '../../../core/l10n/app_l10n.dart';
import '../../../core/logging/app_logger.dart';

/// SSH 私钥预检结果
class SshPrivateKeyInspection {
  /// 构造私钥预检结果
  const SshPrivateKeyInspection({
    required this.cleanedPem,
    required this.pemType,
    required this.isEncrypted,
    required this.isSupportedFormat,
    this.unsupportedReason = '',
  });

  /// 清洗后的标准 PEM 文本（已去除 UTF-8 BOM 与首尾非 PEM 杂行）
  final String cleanedPem;

  /// PEM 头标识类型（如 `OPENSSH PRIVATE KEY`、`RSA PRIVATE KEY`、`ENCRYPTED PRIVATE KEY`）
  final String pemType;

  /// 该私钥是否需要保护口令才能解密
  final bool isEncrypted;

  /// 当前底层 `dartssh2` 是否支持该封装格式与加密算法
  final bool isSupportedFormat;

  /// 不支持时的本地化说明与转换建议
  final String unsupportedReason;
}

/// SSH 私钥清洗、格式检测与容错解析助手
///
/// 统一处理 Windows UTF-8 BOM、首尾多余文本、未加密私钥误填口令导致的报错，
/// 并为 PKCS#8 或 3DES 等不支持格式输出明确的本地化诊断提示。
final class SshPrivateKeyHelper {
  /// 禁止实例化
  SshPrivateKeyHelper._();

  /// 匹配完整 PEM 私钥块的正则表达式
  static final RegExp _pemBlockPattern = RegExp(
    r'-----BEGIN ([A-Z0-9 ]+PRIVATE KEY)-----[\s\S]*?-----END \1-----',
    multiLine: true,
  );

  /// 匹配传统 PEM `DEK-Info` 加密算法头的正则表达式
  static final RegExp _dekInfoPattern = RegExp(
    r'^DEK-Info:\s*([^,\r\n]+)',
    multiLine: true,
    caseSensitive: false,
  );

  /// `dartssh2` 原生支持的传统 PKCS#1/SEC1 PEM 加密算法集合
  static const Set<String> _supportedLegacyCiphers = <String>{
    'AES-128-CBC',
    'AES-192-CBC',
    'AES-256-CBC',
    'AES-128-CTR',
    'AES-192-CTR',
    'AES-256-CTR',
  };

  /// 清洗私钥文本：剥离 UTF-8 BOM、规范换行符并提取标准 PEM 区块
  static String cleanPem(String raw) {
    String normalized = raw.replaceAll('\uFEFF', '').replaceAll('\r\n', '\n');
    normalized = normalized.replaceAll('\r', '\n').trim();
    if (normalized.isEmpty) {
      return '';
    }

    final RegExpMatch? match = _pemBlockPattern.firstMatch(normalized);
    if (match != null) {
      return match.group(0)!.trim();
    }

    return normalized;
  }

  /// 预检私钥封装格式、是否加密以及底层支持情况
  static SshPrivateKeyInspection inspect(String rawPem) {
    final String cleaned = cleanPem(rawPem);
    if (cleaned.isEmpty) {
      return const SshPrivateKeyInspection(
        cleanedPem: '',
        pemType: '',
        isEncrypted: false,
        isSupportedFormat: true,
      );
    }

    final RegExpMatch? blockMatch = _pemBlockPattern.firstMatch(cleaned);
    final String pemType = (blockMatch?.group(1) ?? '').trim();

    if (pemType == 'ENCRYPTED PRIVATE KEY' || pemType == 'PRIVATE KEY') {
      return SshPrivateKeyInspection(
        cleanedPem: cleaned,
        pemType: pemType,
        isEncrypted: pemType == 'ENCRYPTED PRIVATE KEY',
        isSupportedFormat: false,
        unsupportedReason: AppL10n.current.sshKeyPkcs8Unsupported(pemType),
      );
    }

    if (pemType == 'RSA PRIVATE KEY' || pemType == 'EC PRIVATE KEY') {
      final RegExpMatch? dekMatch = _dekInfoPattern.firstMatch(cleaned);
      if (dekMatch != null) {
        final String cipher = (dekMatch.group(1) ?? '').trim().toUpperCase();
        if (!_supportedLegacyCiphers.contains(cipher)) {
          return SshPrivateKeyInspection(
            cleanedPem: cleaned,
            pemType: pemType,
            isEncrypted: true,
            isSupportedFormat: false,
            unsupportedReason: AppL10n.current.sshKeyLegacyCipherUnsupported(
              cipher,
            ),
          );
        }
      }
    }

    if (pemType.isNotEmpty &&
        pemType != 'OPENSSH PRIVATE KEY' &&
        pemType != 'RSA PRIVATE KEY' &&
        pemType != 'EC PRIVATE KEY') {
      return SshPrivateKeyInspection(
        cleanedPem: cleaned,
        pemType: pemType,
        isEncrypted: false,
        isSupportedFormat: false,
        unsupportedReason: AppL10n.current.sshKeyPemUnsupported(pemType),
      );
    }

    bool encrypted = false;
    try {
      encrypted = SSHKeyPair.isEncryptedPem(cleaned);
    } catch (_) {
      encrypted = false;
    }

    return SshPrivateKeyInspection(
      cleanedPem: cleaned,
      pemType: pemType,
      isEncrypted: encrypted,
      isSupportedFormat: true,
    );
  }

  /// 解析 SSH 私钥为 [SSHKeyPair] 列表
  ///
  /// 自动清洗 BOM 与杂行；对未加密私钥忽略多余口令避免触发 `dartssh2` 参数异常；
  /// 解析失败时抛出带明确本地化说明的 [FormatException]。
  static List<SSHKeyPair> parseKeyPairs(String rawPem, {String? passphrase}) {
    final SshPrivateKeyInspection info = inspect(rawPem);
    if (info.cleanedPem.isEmpty) {
      throw FormatException(AppL10n.current.sshKeyEmpty);
    }

    if (!info.isSupportedFormat) {
      throw FormatException(info.unsupportedReason);
    }

    final String? effectivePassphrase;
    if (!info.isEncrypted) {
      // 未加密私钥禁止传入非空 passphrase，否则 dartssh2 会抛出 ArgumentError
      effectivePassphrase = null;
    } else {
      if (passphrase == null || passphrase.isEmpty) {
        throw FormatException(AppL10n.current.sshKeyPassphraseNeeded);
      }

      effectivePassphrase = passphrase;
    }

    try {
      return SSHKeyPair.fromPem(info.cleanedPem, effectivePassphrase);
    } on SSHKeyDecryptError catch (error) {
      AppLogger.warn(
        modulePath: 'features/terminal/models',
        className: 'SshPrivateKeyHelper',
        methodName: 'parseKeyPairs',
        message: 'Failed to decrypt encrypted SSH private key.',
        params: <String, Object?>{
          'pemType': info.pemType,
          'errorType': error.runtimeType.toString(),
        },
      );
      throw FormatException(AppL10n.current.sshKeyPassphraseWrong);
    } on UnsupportedError catch (error) {
      AppLogger.warn(
        modulePath: 'features/terminal/models',
        className: 'SshPrivateKeyHelper',
        methodName: 'parseKeyPairs',
        message: 'Unsupported SSH private key cipher or algorithm.',
        params: <String, Object?>{
          'pemType': info.pemType,
          'detail': error.message ?? '',
        },
      );
      throw FormatException(
        AppL10n.current.sshKeyAlgorithmUnsupported(error.message ?? 'unknown'),
      );
    } catch (error) {
      AppLogger.warn(
        modulePath: 'features/terminal/models',
        className: 'SshPrivateKeyHelper',
        methodName: 'parseKeyPairs',
        message: 'Failed to decode SSH private key PEM.',
        params: <String, Object?>{
          'pemType': info.pemType,
          'encrypted': info.isEncrypted,
          'errorType': error.runtimeType.toString(),
        },
      );
      if (info.isEncrypted) {
        throw FormatException(AppL10n.current.sshKeyDecryptFailed);
      }

      throw FormatException(AppL10n.current.sshKeyFormatInvalid);
    }
  }

  /// 在独立后台 Isolate 中执行私钥解密校验，避免耗时的 PBKDF 运算阻塞 UI 线程
  ///
  /// 定义在静态作用域内且仅捕获纯基本类型参数，防止闭包误捕获 `State` / `BuildContext`
  /// 等不可跨 Isolate 传递对象。
  static Future<void> validateKeyPairsInIsolate({
    required String cleanedPem,
    String? passphrase,
    required String localeCode,
  }) {
    return Isolate.run<void>(() {
      AppL10n.syncFromLocaleCode(
        localeCode,
        platformLocale: const Locale('zh'),
      );
      parseKeyPairs(cleanedPem, passphrase: passphrase);
    });
  }
}
