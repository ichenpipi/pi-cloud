import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/logging/app_logger.dart';
import '../../core/platform/biometric_helper.dart';
import '../../core/widgets/category_badge.dart';
import '../../data/models/server_category.dart';
import '../../data/repositories/auth_repository.dart';

/// 登录门户原生登录与指纹续期弹窗
///
/// 通过标准 Flutter [AutofillGroup] 支持 Google / 系统密码管理器自动填充，
/// 并支持将凭据加密保存至 Android Keystore，后续通过指纹一键登录并将
/// `authelia_session` Cookie 自动写入内置 WebView 与监控数据链路。
class AutheliaLoginSheet extends ConsumerStatefulWidget {
  /// 构造原生登录弹窗
  const AutheliaLoginSheet({
    super.key,
    required this.category,
    required this.portalUrl,
  });

  /// 目标服务器分类
  final ServerCategory category;

  /// 目标登录门户 URL
  final String portalUrl;

  /// 弹出原生登录弹窗；登录成功返回 `true`，用户取消返回 `false`
  static Future<bool> show(
    BuildContext context, {
    required ServerCategory category,
    required String portalUrl,
  }) async {
    final bool? result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (BuildContext context) {
        return AutheliaLoginSheet(category: category, portalUrl: portalUrl);
      },
    );
    return result == true;
  }

  @override
  ConsumerState<AutheliaLoginSheet> createState() => _AutheliaLoginSheetState();
}

/// 原生登录弹窗状态类
class _AutheliaLoginSheetState extends ConsumerState<AutheliaLoginSheet> {
  /// 表单校验键
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  /// 用户名控制器
  final TextEditingController _usernameController = TextEditingController();

  /// 密码控制器
  final TextEditingController _passwordController = TextEditingController();

  /// 是否隐藏密码明文
  bool _obscurePassword = true;

  /// 是否启用记住登录状态
  bool _keepMeLoggedIn = true;

  /// 是否加密保存到本机 Keystore
  bool _saveToKeystore = true;

  /// 是否正在请求登录
  bool _isSubmitting = false;

  /// 当前门户是否已有已存 Keystore 凭据
  SavedAutheliaCredential? _savedCredential;

  /// 错误提示文案
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _loadSavedCredential();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// 读取当前门户已保存的加密凭据（仅回显用户名，不直接填回明文密码）
  Future<void> _loadSavedCredential() async {
    final SavedAutheliaCredential? cred = await ref
        .read(authRepositoryProvider)
        .readSavedCredential(widget.portalUrl);
    if (!mounted) {
      return;
    }

    setState(() {
      _savedCredential = cred;
      if (cred != null && cred.username.isNotEmpty) {
        _usernameController.text = cred.username;
        _keepMeLoggedIn = cred.keepMeLoggedIn;
      }
    });
  }

  /// 通过指纹或系统锁屏验证后使用 Keystore 已存凭据一键登录
  Future<void> _loginWithBiometricAndKeystore() async {
    final SavedAutheliaCredential? cred = _savedCredential;
    if (cred == null || _isSubmitting) {
      return;
    }

    setState(() {
      _errorMessage = '';
    });

    final bool deviceSupported = await BiometricHelper.isDeviceAuthSupported();
    if (deviceSupported) {
      final BiometricAuthOutcome outcome = await BiometricHelper.authenticate(
        localizedReason: AppL10n.current.authBiometricLoginReason(
          widget.category.name,
        ),
      );
      if (!outcome.authenticated) {
        if (outcome.errorMessage.isNotEmpty && mounted) {
          setState(() {
            _errorMessage = outcome.errorMessage;
          });
        }
        return;
      }
    }

    await _executeLogin(
      username: cred.username,
      password: cred.password,
      keepMeLoggedIn: cred.keepMeLoggedIn,
      persistCredential: false,
    );
  }

  /// 校验表单并执行手动账号密码登录
  Future<void> _submitForm() async {
    final FormState? form = _formKey.currentState;
    if (form == null || !form.validate() || _isSubmitting) {
      return;
    }

    FocusScope.of(context).unfocus();
    await _executeLogin(
      username: _usernameController.text.trim(),
      password: _passwordController.text,
      keepMeLoggedIn: _keepMeLoggedIn,
      persistCredential: _saveToKeystore,
    );
  }

  /// 执行 `/api/firstfactor` 登录并在成功后联动刷新会话、工作台与监控
  Future<void> _executeLogin({
    required String username,
    required String password,
    required bool keepMeLoggedIn,
    required bool persistCredential,
  }) async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = '';
    });

    try {
      final AuthRepository authRepo = ref.read(authRepositoryProvider);
      final AutheliaLoginResult result = await authRepo.loginFirstFactor(
        portalUrl: widget.portalUrl,
        username: username,
        password: password,
        keepMeLoggedIn: keepMeLoggedIn,
      );

      if (!result.success) {
        if (mounted) {
          setState(() {
            _errorMessage = result.message;
          });
        }
        return;
      }

      // 登录成功后通知系统自动填充框架可保存凭据
      TextInput.finishAutofillContext();

      // 按用户选择加密保存凭据至系统 Keystore（异常时仅告警，不阻断登录成功关闭）
      String? keystoreWarn;
      if (persistCredential) {
        try {
          await authRepo.saveCredential(
            portalUrl: widget.portalUrl,
            credential: SavedAutheliaCredential(
              username: username,
              password: password,
              keepMeLoggedIn: keepMeLoggedIn,
            ),
          );
        } catch (error) {
          keystoreWarn = AppL10n.current.authKeystoreSaveWarn;
          AppLogger.warn(
            modulePath: 'features/auth',
            className: '_AutheliaLoginSheetState',
            methodName: '_executeLogin',
            message: 'Failed to save portal credential to Keystore.',
            params: <String, Object?>{'error': error.toString()},
          );
        }
      }

      // 立即标记登录成功并跨页联动刷新工作台、监控与服务探测状态
      await ref
          .read(authSessionsProvider.notifier)
          .markPortalAuthenticated(
            primaryCategory: widget.category,
            portalUrl: widget.portalUrl,
            username: username,
          );

      if (mounted) {
        final String suffix = keystoreWarn ?? '';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${widget.category.name} ${result.message}$suffix'),
          ),
        );
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      AppLogger.error(
        modulePath: 'features/auth',
        className: '_AutheliaLoginSheetState',
        methodName: '_executeLogin',
        message: 'Unexpected error during native portal login.',
        error: error,
      );
      if (mounted) {
        setState(() {
          _errorMessage = context.l10n.authLoginException('$error');
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  /// 清除当前门户保存在 Keystore 的加密凭据
  Future<void> _clearSavedCredential() async {
    await ref
        .read(authRepositoryProvider)
        .deleteSavedCredential(widget.portalUrl);
    if (mounted) {
      setState(() {
        _savedCredential = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.authCredentialsCleared)),
      );
    }
  }

  /// 回退至内置工作台网页门户手动登录
  void _fallbackToWebPortal() {
    final String tabTitle = context.l10n.authPortalTabTitle(
      widget.category.badge,
    );
    Navigator.of(context).pop(false);
    ref
        .read(workbenchProvider.notifier)
        .openTab(
          title: tabTitle,
          url: widget.portalUrl,
          authCategoryId: widget.category.id,
        );
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final double bottomPadding = bottomInset > 0
        ? 20
        : 20 + MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, bottomPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                CategoryBadge(
                  label: widget.category.badge,
                  colorValue: widget.category.colorValue,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        context.l10n.authSheetTitle(widget.category.name),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        widget.portalUrl,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_savedCredential != null) ...<Widget>[
              Card(
                color: Theme.of(
                  context,
                ).colorScheme.primaryContainer.withValues(alpha: 0.45),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Icon(
                            Icons.fingerprint_rounded,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              context.l10n.authSavedAccount(
                                _savedCredential!.username,
                              ),
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                          IconButton(
                            tooltip: context.l10n.authDeleteSavedCredentials,
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                            ),
                            onPressed: _isSubmitting
                                ? null
                                : _clearSavedCredential,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _isSubmitting
                              ? null
                              : _loginWithBiometricAndKeystore,
                          icon: _isSubmitting
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.fingerprint_rounded),
                          label: Text(context.l10n.authOneTapBiometric),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  const Expanded(child: Divider()),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      context.l10n.authOrManualInput,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 12),
            ],
            AutofillGroup(
              child: Form(
                key: _formKey,
                child: Column(
                  children: <Widget>[
                    TextFormField(
                      controller: _usernameController,
                      autofillHints: const <String>[AutofillHints.username],
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: context.l10n.authUsernameLabel,
                        prefixIcon: const Icon(Icons.person_outline_rounded),
                      ),
                      validator: (String? value) {
                        if (value == null || value.trim().isEmpty) {
                          return context.l10n.authUsernameRequired;
                        }

                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _passwordController,
                      autofillHints: const <String>[AutofillHints.password],
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submitForm(),
                      decoration: InputDecoration(
                        labelText: context.l10n.authPasswordLabel,
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                        ),
                      ),
                      validator: (String? value) {
                        if (value == null || value.isEmpty) {
                          return context.l10n.authPasswordRequired;
                        }

                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(context.l10n.authKeepLoggedIn),
              value: _keepMeLoggedIn,
              onChanged: (bool value) {
                setState(() {
                  _keepMeLoggedIn = value;
                });
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(context.l10n.authSaveCredentials),
              subtitle: Text(context.l10n.authSaveCredentialsSubtitle),
              value: _saveToKeystore,
              onChanged: (bool value) {
                setState(() {
                  _saveToKeystore = value;
                });
              },
            ),
            if (_errorMessage.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _errorMessage,
                style: const TextStyle(
                  color: AppTheme.statusError,
                  fontSize: 13,
                ),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _isSubmitting ? null : _submitForm,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.login_rounded, size: 18),
                label: Text(
                  _isSubmitting
                      ? context.l10n.authLoggingIn
                      : context.l10n.authLogin,
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: _isSubmitting ? null : _fallbackToWebPortal,
                icon: const Icon(Icons.web_rounded, size: 18),
                label: Text(context.l10n.authUseWebLogin),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
