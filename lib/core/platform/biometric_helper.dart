import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

import '../l10n/app_l10n.dart';
import '../logging/app_logger.dart';

/// 本地生物识别与系统锁屏鉴权结果
class BiometricAuthOutcome {
  /// 构造鉴权结果
  const BiometricAuthOutcome({
    required this.authenticated,
    this.unavailable = false,
    this.errorMessage = '',
  });

  /// 是否已通过本人身份验证
  final bool authenticated;

  /// 当前设备是否不支持生物识别与系统锁屏
  final bool unavailable;

  /// 可直接展示给用户的错误说明（取消或成功时为空）
  final String errorMessage;
}

/// 本地生物识别与系统锁屏鉴权统一工具
///
/// 集中封装 `local_auth` 设备能力检测、身份校验与平台异常转译，
/// 避免各业务页面重复处理 `PlatformException`。
final class BiometricHelper {
  /// 禁止实例化
  BiometricHelper._();

  /// 检测当前设备是否支持生物识别或系统锁屏认证
  static Future<bool> isDeviceAuthSupported() async {
    final LocalAuthentication auth = LocalAuthentication();
    try {
      final bool canCheck = await auth.canCheckBiometrics;
      if (canCheck) {
        return true;
      }

      return await auth.isDeviceSupported();
    } catch (error) {
      AppLogger.warn(
        modulePath: 'core/platform',
        className: 'BiometricHelper',
        methodName: 'isDeviceAuthSupported',
        message: 'Failed to query device biometric capability.',
        params: <String, Object?>{'error': error.toString()},
      );
      return false;
    }
  }

  /// 触发系统生物识别或设备锁屏密码验证并捕获平台异常
  static Future<BiometricAuthOutcome> authenticate({
    required String localizedReason,
    bool checkSupportFirst = false,
  }) async {
    final LocalAuthentication auth = LocalAuthentication();

    if (checkSupportFirst) {
      final bool supported = await isDeviceAuthSupported();
      if (!supported) {
        return BiometricAuthOutcome(
          authenticated: false,
          unavailable: true,
          errorMessage: AppL10n.current.biometricUnavailable,
        );
      }
    }

    try {
      final bool verified = await auth.authenticate(
        localizedReason: localizedReason,
        persistAcrossBackgrounding: true,
      );
      return BiometricAuthOutcome(authenticated: verified);
    } on PlatformException catch (error) {
      AppLogger.warn(
        modulePath: 'core/platform',
        className: 'BiometricHelper',
        methodName: 'authenticate',
        message: 'Local authentication threw PlatformException.',
        params: <String, Object?>{
          'code': error.code,
          'message': error.message,
        },
      );
      return BiometricAuthOutcome(
        authenticated: false,
        errorMessage: _describePlatformError(error),
      );
    } catch (error) {
      AppLogger.warn(
        modulePath: 'core/platform',
        className: 'BiometricHelper',
        methodName: 'authenticate',
        message: 'Local authentication failed unexpectedly.',
        params: <String, Object?>{'error': error.toString()},
      );
      return BiometricAuthOutcome(
        authenticated: false,
        errorMessage: AppL10n.current.biometricAuthException('$error'),
      );
    }
  }

  /// 将常见平台错误码转为简明本地化提示
  static String _describePlatformError(PlatformException error) {
    final String code = error.code.toLowerCase();
    if (code.contains('lockedout') || code.contains('locked_out')) {
      return AppL10n.current.biometricLockedOut;
    }

    if (code.contains('notenrolled') ||
        code.contains('passcode') ||
        code.contains('notavailable')) {
      return AppL10n.current.biometricNotEnrolled;
    }

    final String detail = error.message ?? error.code;
    return AppL10n.current.biometricAuthFailed(detail);
  }
}
