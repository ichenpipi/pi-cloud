import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/platform/biometric_helper.dart';

/// 生物识别与设备锁屏门控覆盖页
///
/// 在应用冷启动或从后台超时返回时遮挡界面内容，认证通过后放行。
class LockScreen extends StatefulWidget {
  /// 构造锁屏门控页
  const LockScreen({super.key, required this.onUnlocked});

  /// 身份验证通过回调
  final VoidCallback onUnlocked;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

/// 锁屏门控页状态类
class _LockScreenState extends State<LockScreen> {
  /// 是否正在等待系统鉴权弹窗返回
  bool _isAuthenticating = false;

  /// 最近一次认证失败说明
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _authenticate();
    });
  }

  /// 拉起系统生物识别或设备锁屏密码验证
  Future<void> _authenticate() async {
    if (_isAuthenticating) {
      return;
    }

    setState(() {
      _isAuthenticating = true;
      _errorMessage = '';
    });

    try {
      final BiometricAuthOutcome outcome = await BiometricHelper.authenticate(
        localizedReason: AppL10n.current.lockBiometricReason,
      );
      if (outcome.authenticated) {
        widget.onUnlocked();
        return;
      }

      if (mounted) {
        setState(() {
          _errorMessage = outcome.errorMessage.isNotEmpty
              ? outcome.errorMessage
              : context.l10n.lockCancelledHint;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isAuthenticating = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.shield_outlined,
                    size: 36,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  context.l10n.lockTitle,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  context.l10n.lockSubtitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                if (_errorMessage.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 14),
                  Text(
                    _errorMessage,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 13,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _isAuthenticating ? null : _authenticate,
                  icon: const Icon(Icons.fingerprint_rounded),
                  label: Text(
                    _isAuthenticating
                        ? context.l10n.lockAuthenticating
                        : context.l10n.lockUnlockNow,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
