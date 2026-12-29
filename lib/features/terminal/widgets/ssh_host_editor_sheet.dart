import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../../core/platform/document_picker_channel.dart';
import '../../../core/utils/network_input_validators.dart';
import '../../../core/widgets/color_swatch_picker.dart';
import '../../../data/models/server_category.dart';
import '../../../data/presets/default_catalog.dart';
import '../../../data/models/ssh_host.dart';
import '../data/ssh_client_connector.dart';
import '../models/ssh_private_key_helper.dart';

/// SSH 主机编辑表单提交结果
class SshHostFormResult {
  /// 构造主机表单结果
  const SshHostFormResult({
    required this.name,
    required this.badge,
    required this.colorValue,
    required this.host,
    required this.port,
    required this.username,
    required this.authType,
    required this.note,
    this.jumpHostId,
    this.updatedCredential,
  });

  /// 主机别名
  final String name;

  /// 徽章短文字
  final String badge;

  /// 主题色 ARGB 值
  final int colorValue;

  /// 主机地址（域名或 IP）
  final String host;

  /// SSH 端口号
  final int port;

  /// SSH 用户名
  final String username;

  /// 认证方式
  final SshAuthType authType;

  /// 备注
  final String note;

  /// 可选上游跳板 SSH 主机 ID
  final String? jumpHostId;

  /// 新录入的敏感凭据；编辑模式下若未重新输入则为 `null`（沿用 Keystore 原凭据）
  final SshHostCredential? updatedCredential;
}

/// SSH 主机新增与编辑底部弹窗
class SshHostEditorSheet extends StatefulWidget {
  /// 构造主机编辑弹窗
  const SshHostEditorSheet({
    super.key,
    required this.categories,
    this.allHosts = const <SshHost>[],
    this.initialHost,
    this.hasSavedKey = false,
    this.existingKeyEncrypted = false,
    this.hasSavedPassphrase = false,
  });

  /// 已有服务器分类（用于快捷带入徽章、名称与配色）
  final List<ServerCategory> categories;

  /// 已有全部 SSH 主机列表（用于筛选合法上游跳板候选）
  final List<SshHost> allHosts;

  /// 编辑时的原始主机对象
  final SshHost? initialHost;

  /// Keystore 中是否已保存该主机的私钥
  final bool hasSavedKey;

  /// Keystore 中已保存的私钥是否为加密格式
  final bool existingKeyEncrypted;

  /// Keystore 中是否已保存私钥保护口令
  final bool hasSavedPassphrase;

  /// 弹出主机编辑表单并返回用户输入
  static Future<SshHostFormResult?> show(
    BuildContext context, {
    required List<ServerCategory> categories,
    List<SshHost> allHosts = const <SshHost>[],
    SshHost? initialHost,
    bool hasSavedKey = false,
    bool existingKeyEncrypted = false,
    bool hasSavedPassphrase = false,
  }) {
    return showModalBottomSheet<SshHostFormResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (BuildContext _) {
        return SshHostEditorSheet(
          categories: categories,
          allHosts: allHosts,
          initialHost: initialHost,
          hasSavedKey: hasSavedKey,
          existingKeyEncrypted: existingKeyEncrypted,
          hasSavedPassphrase: hasSavedPassphrase,
        );
      },
    );
  }

  @override
  State<SshHostEditorSheet> createState() => _SshHostEditorSheetState();
}

/// SSH 主机编辑表单状态类
class _SshHostEditorSheetState extends State<SshHostEditorSheet> {
  /// 表单校验键
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  /// 别名控制器
  late final TextEditingController _nameController;

  /// 徽章控制器
  late final TextEditingController _badgeController;

  /// 主机地址控制器
  late final TextEditingController _hostController;

  /// 端口控制器
  late final TextEditingController _portController;

  /// 用户名控制器
  late final TextEditingController _usernameController;

  /// 密码控制器（编辑模式默认留空，不回显旧明文）
  final TextEditingController _passwordController = TextEditingController();

  /// 私钥 PEM 控制器
  final TextEditingController _privateKeyController = TextEditingController();

  /// 私钥口令控制器
  final TextEditingController _passphraseController = TextEditingController();

  /// 备注控制器
  late final TextEditingController _noteController;

  /// 当前选中的认证方式
  late SshAuthType _authType;

  /// 当前选中的主题色值
  late int _selectedColorValue;

  /// 当前选中的上游跳板主机 ID（`null` 表示直连）
  String? _selectedJumpHostId;

  /// 经过防自环、防成环与跳数校验后的可选跳板主机列表
  late final List<SshHost> _jumpHostCandidates;

  /// 是否隐藏密码明文
  bool _obscurePassword = true;

  /// 是否隐藏私钥口令明文
  bool _obscurePassphrase = true;

  /// 当前输入框内的私钥是否为加密私钥（通过 OpenSSH/PEM 头自动检测）
  bool _draftKeyEncrypted = false;

  /// 当前输入框内的私钥是否已确认为未加密有效 PEM 区块
  bool _draftKeyExplicitlyUnencrypted = false;

  /// 当前输入框内检测到不支持的私钥格式时的提示
  String _draftKeyUnsupportedReason = '';

  /// 校验私钥解密失败时的行内提示
  String _keyValidationError = '';

  /// 是否正在后台 Isolate 中执行私钥试解校验
  bool _isValidatingKey = false;

  @override
  void initState() {
    super.initState();
    final SshHost? init = widget.initialHost;
    _nameController = TextEditingController(text: init?.name ?? '');
    _badgeController = TextEditingController(text: init?.badge ?? '');
    _hostController = TextEditingController(text: init?.host ?? '');
    _portController = TextEditingController(text: '${init?.port ?? 22}');
    _usernameController = TextEditingController(text: init?.username ?? 'root');
    _noteController = TextEditingController(text: init?.note ?? '');
    _authType = init?.authType ?? SshAuthType.password;
    _selectedColorValue =
        init?.colorValue ?? ServiceIconRegistry.categoryColors.first;
    _jumpHostCandidates = widget.allHosts
        .where(
          (SshHost candidate) => SshClientConnector.canUseAsJumpHost(
            editingHostId: init?.id,
            candidate: candidate,
            allHosts: widget.allHosts,
          ),
        )
        .toList();
    final String? initialJumpId = init?.jumpHostId;
    if (initialJumpId != null &&
        _jumpHostCandidates.any((SshHost item) => item.id == initialJumpId)) {
      _selectedJumpHostId = initialJumpId;
    }
    _privateKeyController.addListener(_inspectDraftKeyEncryption);
  }

  /// 检测当前已输入或刚导入的私钥文本是否已加密或属于不支持格式
  void _inspectDraftKeyEncryption() {
    final String raw = _privateKeyController.text.trim();
    if (raw.isEmpty || !raw.contains('PRIVATE KEY')) {
      if (_draftKeyEncrypted ||
          _draftKeyExplicitlyUnencrypted ||
          _draftKeyUnsupportedReason.isNotEmpty ||
          _keyValidationError.isNotEmpty) {
        setState(() {
          _draftKeyEncrypted = false;
          _draftKeyExplicitlyUnencrypted = false;
          _draftKeyUnsupportedReason = '';
          _keyValidationError = '';
        });
      }
      return;
    }

    final SshPrivateKeyInspection info = SshPrivateKeyHelper.inspect(raw);
    final bool encrypted = info.isEncrypted;
    final bool explicitlyUnencrypted =
        info.isSupportedFormat && !info.isEncrypted && info.pemType.isNotEmpty;
    final String unsupportedReason = info.isSupportedFormat
        ? ''
        : info.unsupportedReason;

    if (encrypted != _draftKeyEncrypted ||
        explicitlyUnencrypted != _draftKeyExplicitlyUnencrypted ||
        unsupportedReason != _draftKeyUnsupportedReason ||
        _keyValidationError.isNotEmpty) {
      setState(() {
        _draftKeyEncrypted = encrypted;
        _draftKeyExplicitlyUnencrypted = explicitlyUnencrypted;
        _draftKeyUnsupportedReason = unsupportedReason;
        _keyValidationError = '';
      });
    }
  }

  @override
  void dispose() {
    _privateKeyController.removeListener(_inspectDraftKeyEncryption);
    _nameController.dispose();
    _badgeController.dispose();
    _hostController.dispose();
    _portController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _privateKeyController.dispose();
    _passphraseController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  /// 从已有服务器分类快捷填充名称、徽章、色标与根域名
  void _applyCategoryTemplate(ServerCategory cat) {
    setState(() {
      if (_nameController.text.trim().isEmpty) {
        _nameController.text = cat.name;
      }
      _badgeController.text = cat.badge;
      _selectedColorValue = cat.colorValue;

      if (_hostController.text.trim().isEmpty &&
          cat.authPortalUrl != null &&
          cat.authPortalUrl!.isNotEmpty) {
        final Uri? parsed = Uri.tryParse(cat.authPortalUrl!);
        if (parsed != null && parsed.host.isNotEmpty) {
          final List<String> parts = parsed.host.split('.');
          _hostController.text = parts.length > 2
              ? '${parts[parts.length - 2]}.${parts[parts.length - 1]}'
              : parsed.host;
        }
      }
    });
  }

  /// 通过系统文件选择器读取本地 SSH 私钥文件文本
  Future<void> _importPrivateKeyFile() async {
    try {
      final String? content = await DocumentPickerChannel.pickTextFileContent();
      if (content == null || content.trim().isEmpty || !mounted) {
        return;
      }

      setState(() {
        _privateKeyController.text = content.trim();
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.sshHostReadKeyFileFailed('$error')),
          ),
        );
      }
    }
  }

  /// 校验输入并返回主机表单提交结果
  Future<void> _submit() async {
    if (_isValidatingKey) {
      return;
    }

    final FormState? form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }

    final bool isEditing = widget.initialHost != null;
    final String rawName = _nameController.text.trim();
    final String rawBadge = _badgeController.text.trim();
    final String resolvedBadge = rawBadge.isNotEmpty
        ? rawBadge.toUpperCase()
        : rawName.characters.take(2).toString().toUpperCase();
    final int port = int.parse(_portController.text.trim());

    SshHostCredential? credential;
    if (_authType == SshAuthType.password) {
      final String pwd = _passwordController.text;
      if (pwd.isNotEmpty || !isEditing) {
        credential = SshHostCredential(password: pwd);
      }
    } else {
      final String rawPem = _privateKeyController.text.trim();
      final String cleanedPem = rawPem.isNotEmpty
          ? SshPrivateKeyHelper.cleanPem(rawPem)
          : '';
      String pass = _passphraseController.text;
      if (cleanedPem.isNotEmpty) {
        final SshPrivateKeyInspection info = SshPrivateKeyHelper.inspect(
          cleanedPem,
        );
        if (!info.isSupportedFormat) {
          setState(() {
            _keyValidationError = info.unsupportedReason;
          });
          return;
        }

        // 未加密私钥自动忽略多余口令，避免后续连接或解析报错
        if (!info.isEncrypted) {
          pass = '';
        }

        // 将可能耗时的 bcrypt_pbkdf 私钥解密放到后台 Isolate，避免阻塞 UI 渲染
        setState(() {
          _isValidatingKey = true;
          _keyValidationError = '';
        });

        // 在主 Isolate 中记录当前语言以便子 Isolate 输出本地化错误
        final String localeName = AppL10n.current.localeName;
        try {
          await SshPrivateKeyHelper.validateKeyPairsInIsolate(
            cleanedPem: cleanedPem,
            passphrase: pass.isNotEmpty ? pass : null,
            localeCode: localeName,
          );
        } catch (error) {
          if (mounted) {
            final String readable = error is FormatException
                ? error.message
                : context.l10n.sshHostKeyParseFailed('$error');
            setState(() {
              _isValidatingKey = false;
              _keyValidationError = readable;
            });
          }

          return;
        }

        if (!mounted) {
          return;
        }

        setState(() {
          _isValidatingKey = false;
        });
      }

      if (cleanedPem.isNotEmpty || pass.isNotEmpty || !isEditing) {
        credential = SshHostCredential(
          privateKeyPem: cleanedPem,
          passphrase: pass,
        );
      }
    }

    Navigator.of(context).pop(
      SshHostFormResult(
        name: rawName,
        badge: resolvedBadge,
        colorValue: _selectedColorValue,
        host: _hostController.text.trim(),
        port: port,
        username: _usernameController.text.trim(),
        authType: _authType,
        jumpHostId: _selectedJumpHostId,
        note: _noteController.text.trim(),
        updatedCredential: credential,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final double bottomPadding = bottomInset > 0
        ? 20
        : 20 + MediaQuery.paddingOf(context).bottom;
    final bool isEditing = widget.initialHost != null;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, bottomPadding),
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                isEditing
                    ? context.l10n.sshHostEditTitle
                    : context.l10n.sshHostAddTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (!isEditing && widget.categories.isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  context.l10n.sshHostQuickFillCategory,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: widget.categories.map((ServerCategory cat) {
                    final String label =
                        cat.badge.isEmpty ||
                            cat.name.toUpperCase().startsWith(
                              cat.badge.toUpperCase(),
                            )
                        ? cat.name
                        : '${cat.badge} ${cat.name}';
                    return ActionChip(
                      label: Text(label),
                      onPressed: () => _applyCategoryTemplate(cat),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      controller: _nameController,
                      inputFormatters: NetworkInputValidators.nameFormatters(),
                      decoration: InputDecoration(
                        labelText: context.l10n.sshHostAliasLabel,
                        hintText: context.l10n.sshHostAliasHint,
                      ),
                      validator: (String? value) {
                        final String trimmed = (value ?? '').trim();
                        if (trimmed.isEmpty) {
                          return context.l10n.sshHostAliasRequired;
                        }

                        final String normalized = trimmed.toLowerCase();
                        final bool duplicate = widget.allHosts.any(
                          (SshHost item) =>
                              item.id != widget.initialHost?.id &&
                              item.name.trim().toLowerCase() == normalized,
                        );
                        if (duplicate) {
                          return context.l10n.sshHostAliasDuplicate;
                        }

                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _badgeController,
                      maxLength: 4,
                      decoration: InputDecoration(
                        labelText: context.l10n.sshHostBadgeLabel,
                        hintText: context.l10n.sshHostBadgeHint,
                        counterText: '',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      controller: _hostController,
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      inputFormatters: NetworkInputValidators.hostFormatters(),
                      decoration: InputDecoration(
                        labelText: context.l10n.sshHostAddressLabel,
                        hintText: context.l10n.sshHostAddressHint,
                      ),
                      validator: (String? value) {
                        final String trimmed = (value ?? '').trim();
                        if (trimmed.isEmpty) {
                          return context.l10n.sshHostAddressRequired;
                        }

                        if (!NetworkInputValidators.isValidHostOrIp(trimmed)) {
                          return context.l10n.commonInvalidHostOrIp;
                        }

                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 1,
                    child: TextFormField(
                      controller: _portController,
                      keyboardType: TextInputType.number,
                      inputFormatters: NetworkInputValidators.portFormatters(),
                      decoration: InputDecoration(
                        labelText: context.l10n.commonPort,
                      ),
                      validator: (String? value) {
                        if (!NetworkInputValidators.isValidPort(value ?? '')) {
                          return '1~65535';
                        }

                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _usernameController,
                autocorrect: false,
                inputFormatters: NetworkInputValidators.usernameFormatters(),
                decoration: InputDecoration(
                  labelText: context.l10n.authUsernameLabel,
                  hintText: 'root',
                ),
                validator: (String? value) {
                  if (value == null || value.trim().isEmpty) {
                    return context.l10n.sshHostUsernameRequired;
                  }

                  return null;
                },
              ),
              const SizedBox(height: 14),
              Text(
                context.l10n.sshHostAuthMethodLabel,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              SegmentedButton<SshAuthType>(
                segments: <ButtonSegment<SshAuthType>>[
                  ButtonSegment<SshAuthType>(
                    value: SshAuthType.password,
                    icon: const Icon(Icons.password_rounded),
                    label: Text(context.l10n.sshHostAuthPassword),
                  ),
                  ButtonSegment<SshAuthType>(
                    value: SshAuthType.privateKey,
                    icon: const Icon(Icons.key_rounded),
                    label: Text(context.l10n.sshHostAuthPrivateKey),
                  ),
                ],
                selected: <SshAuthType>{_authType},
                onSelectionChanged: (Set<SshAuthType> selection) {
                  if (selection.isNotEmpty) {
                    setState(() {
                      _authType = selection.first;
                    });
                  }
                },
              ),
              const SizedBox(height: 12),
              if (_authType == SshAuthType.password)
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    labelText: isEditing
                        ? context.l10n.sshHostPasswordEditLabel
                        : context.l10n.sshHostPasswordLabel,
                    helperText: context.l10n.sshHostSecretHelper,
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
                    if (!isEditing && (value == null || value.isEmpty)) {
                      return context.l10n.sshHostPasswordRequired;
                    }

                    return null;
                  },
                )
              else ...<Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        isEditing && widget.hasSavedKey
                            ? context.l10n.sshHostKeyEditLabel
                            : context.l10n.sshHostKeyLabel,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _importPrivateKeyFile,
                      icon: const Icon(Icons.file_open_outlined, size: 16),
                      label: Text(context.l10n.sshHostImportFromFile),
                    ),
                  ],
                ),
                TextFormField(
                  controller: _privateKeyController,
                  maxLines: 5,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  decoration: InputDecoration(
                    hintText: '-----BEGIN OPENSSH PRIVATE KEY-----',
                    helperText: context.l10n.sshHostKeyHelper,
                  ),
                  validator: (String? value) {
                    final String trimmed = (value ?? '').trim();
                    if (!isEditing && !widget.hasSavedKey && trimmed.isEmpty) {
                      return context.l10n.sshHostKeyRequired;
                    }

                    if (trimmed.isNotEmpty && !trimmed.contains('PRIVATE KEY')) {
                      return context.l10n.sshHostKeyIncomplete;
                    }

                    return null;
                  },
                ),
                if (_draftKeyUnsupportedReason.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    _draftKeyUnsupportedReason,
                    style: const TextStyle(
                      color: AppTheme.statusError,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ] else if (_draftKeyExplicitlyUnencrypted) ...<Widget>[
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.lock_open_rounded,
                        size: 16,
                        color: AppTheme.statusOnline,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          context.l10n.sshHostKeyUnencryptedHint,
                          style: const TextStyle(
                            color: AppTheme.statusOnline,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ] else if (_draftKeyEncrypted ||
                    (isEditing &&
                        widget.existingKeyEncrypted &&
                        _privateKeyController.text.trim().isEmpty)) ...<Widget>[
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.lock_outline_rounded,
                        size: 16,
                        color: AppTheme.statusWarning,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          widget.hasSavedPassphrase &&
                                  _privateKeyController.text.trim().isEmpty
                              ? context.l10n.sshHostKeyEncryptedSavedHint
                              : context.l10n.sshHostKeyEncryptedRequiredHint,
                          style: const TextStyle(
                            color: AppTheme.statusWarning,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                TextFormField(
                  controller: _passphraseController,
                  obscureText: _obscurePassphrase,
                  decoration: InputDecoration(
                    labelText: (_draftKeyEncrypted ||
                            (isEditing &&
                                widget.existingKeyEncrypted &&
                                !widget.hasSavedPassphrase &&
                                _privateKeyController.text.trim().isEmpty))
                        ? context.l10n.sshHostPassphraseRequiredLabel
                        : context.l10n.sshHostPassphraseOptionalLabel,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassphrase
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () {
                        setState(() {
                          _obscurePassphrase = !_obscurePassphrase;
                        });
                      },
                    ),
                  ),
                  validator: (String? value) {
                    final String pass = value ?? '';
                    final bool needPassForDraft = _draftKeyEncrypted;
                    final bool needPassForSaved =
                        isEditing &&
                        widget.existingKeyEncrypted &&
                        !widget.hasSavedPassphrase &&
                        _privateKeyController.text.trim().isEmpty;
                    if ((needPassForDraft || needPassForSaved) &&
                        pass.isEmpty) {
                      return context.l10n.sshHostPassphraseRequired;
                    }

                    return null;
                  },
                ),
                if (_keyValidationError.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    _keyValidationError,
                    style: const TextStyle(
                      color: AppTheme.statusError,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
              if (_jumpHostCandidates.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  initialValue: _selectedJumpHostId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: context.l10n.sshHostJumpHostLabel,
                    helperText: context.l10n.sshHostJumpHostHelper,
                  ),
                  items: <DropdownMenuItem<String?>>[
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(context.l10n.sshHostJumpHostDirect),
                    ),
                    ..._jumpHostCandidates.map((SshHost candidate) {
                      return DropdownMenuItem<String?>(
                        value: candidate.id,
                        child: Text(
                          '${candidate.displayTitle} (${candidate.connectionSummary})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }),
                  ],
                  onChanged: (String? value) {
                    setState(() {
                      _selectedJumpHostId = value;
                    });
                  },
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteController,
                inputFormatters: NetworkInputValidators.noteFormatters(),
                decoration: InputDecoration(
                  labelText: context.l10n.commonNoteOptional,
                  hintText: context.l10n.sshHostNoteHint,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                context.l10n.sshHostColorLabel,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              ColorSwatchPicker(
                options: ServiceIconRegistry.categoryColors
                    .map((int c) => ColorSwatchOption(colorValue: c))
                    .toList(),
                selectedColorValue: _selectedColorValue,
                onSelected: (int colorVal) {
                  setState(() {
                    _selectedColorValue = colorVal;
                  });
                },
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _isValidatingKey ? null : _submit,
                  child: Text(
                    _isValidatingKey
                        ? context.l10n.sshHostValidatingKey
                        : (isEditing
                              ? context.l10n.commonSaveChanges
                              : context.l10n.sshHostSaveButton),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
