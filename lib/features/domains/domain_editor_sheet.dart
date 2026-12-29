import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/utils/format_utils.dart';
import '../../core/utils/network_input_validators.dart';
import '../../data/models/registered_domain.dart';
import '../../data/network/rdap_models.dart';
import '../../data/network/rdap_whois_service.dart';

/// 域名新增与编辑表单提交结果
class DomainFormResult {
  /// 构造域名表单提交结果
  const DomainFormResult({
    required this.domain,
    required this.note,
    required this.registrar,
    required this.dnsProvider,
    this.expiresAt,
  });

  /// 规范化后的小写域名
  final String domain;

  /// 用途或补充备注
  final String note;

  /// 注册商名称
  final String registrar;

  /// DNS 托管服务商名称
  final String dnsProvider;

  /// 可选域名到期时间
  final DateTime? expiresAt;
}

/// 域名资产新增与编辑底部抽屉
///
/// 支持手动录入域名、用途备注、注册商、DNS 服务商与到期日期，
/// 并提供按需调用 RDAP 自动填充注册商、推断 DNS 服务商与到期日期的能力。
class DomainEditorSheet extends StatefulWidget {
  /// 构造域名编辑抽屉，[initial] 为空时表示新增模式
  const DomainEditorSheet({
    super.key,
    this.initial,
    this.existingDomains = const <String>{},
  });

  /// 编辑时的原始域名条目
  final RegisteredDomain? initial;

  /// 当前已登记的规范化域名集合（用于前端即时判重校验）
  final Set<String> existingDomains;

  /// 弹出域名编辑底部抽屉并返回表单提交结果
  static Future<DomainFormResult?> show(
    BuildContext context, {
    RegisteredDomain? initial,
    Set<String> existingDomains = const <String>{},
  }) {
    return showModalBottomSheet<DomainFormResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (BuildContext _) {
        return DomainEditorSheet(
          initial: initial,
          existingDomains: existingDomains,
        );
      },
    );
  }

  @override
  State<DomainEditorSheet> createState() => _DomainEditorSheetState();
}

/// 域名编辑抽屉状态类
class _DomainEditorSheetState extends State<DomainEditorSheet> {
  /// 表单校验键
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  /// 域名输入控制器
  late final TextEditingController _domainController;

  /// 用途/备注输入控制器
  late final TextEditingController _noteController;

  /// 注册商输入控制器
  late final TextEditingController _registrarController;

  /// DNS 服务商输入控制器
  late final TextEditingController _dnsProviderController;

  /// 当前选中的可选到期时间
  DateTime? _expiresAt;

  /// 是否正在通过 RDAP 查询域名信息
  bool _lookingUpRdap = false;

  /// 最近一次 RDAP 自动填充提示信息
  String _lookupNotice = '';

  /// 最近一次 RDAP 自动填充是否失败
  bool _lookupNoticeIsError = false;

  @override
  void initState() {
    super.initState();
    final RegisteredDomain? init = widget.initial;
    _domainController = TextEditingController(text: init?.domain ?? '');
    _noteController = TextEditingController(text: init?.note ?? '');
    _registrarController = TextEditingController(text: init?.registrar ?? '');
    _dnsProviderController = TextEditingController(
      text: init?.dnsProvider ?? '',
    );
    _expiresAt = init?.expiresAt;
  }

  @override
  void dispose() {
    _domainController.dispose();
    _noteController.dispose();
    _registrarController.dispose();
    _dnsProviderController.dispose();
    super.dispose();
  }

  /// 按需通过 RDAP 查询当前输入域名并自动回填注册商、DNS 服务商与到期日
  Future<void> _lookupAndFillFromRdap() async {
    if (_lookingUpRdap) {
      return;
    }

    final String normalized = RegisteredDomain.normalizeDomain(
      _domainController.text,
    );
    if (!RegisteredDomain.isValidDomain(normalized)) {
      setState(() {
        _lookupNotice = context.l10n.domainEditorDomainInvalid;
        _lookupNoticeIsError = true;
      });
      return;
    }

    // 回写规范化域名，方便用户核对
    if (_domainController.text.trim() != normalized) {
      _domainController.text = normalized;
    }

    setState(() {
      _lookingUpRdap = true;
      _lookupNotice = '';
      _lookupNoticeIsError = false;
    });

    try {
      final RdapLookupResult result = await RdapWhoisService.lookupRdap(
        rawInput: normalized,
      );
      if (!mounted) {
        return;
      }

      final String inferredDns =
          RegisteredDomain.inferDnsProviderFromNameservers(result.nameservers);
      bool updatedAny = false;

      if (result.registrar.isNotEmpty) {
        _registrarController.text = result.registrar;
        updatedAny = true;
      }
      if (inferredDns.isNotEmpty) {
        _dnsProviderController.text = inferredDns;
        updatedAny = true;
      }
      if (result.expiresAt != null) {
        _expiresAt = result.expiresAt;
        updatedAny = true;
      }

      setState(() {
        _lookingUpRdap = false;
        _lookupNotice = updatedAny
            ? context.l10n.domainEditorLookupFilled
            : context.l10n.domainsRdapRefreshNoData;
        _lookupNoticeIsError = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _lookingUpRdap = false;
        _lookupNotice = context.l10n.domainEditorLookupFailed(
          RdapTargetHelper.formatLookupError(error),
        );
        _lookupNoticeIsError = true;
      });
    }
  }

  /// 弹出系统日期选择器设置域名到期日期
  Future<void> _pickExpiryDate() async {
    final DateTime now = DateTime.now();
    final DateTime initialDate = (_expiresAt ?? now.add(const Duration(days: 365)))
        .toLocal();
    final DateTime clampedInitial = initialDate.year < 2000
        ? DateTime(2000, 1, 1)
        : (initialDate.year > 2100 ? DateTime(2100, 12, 31) : initialDate);

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: clampedInitial,
      firstDate: DateTime(2000, 1, 1),
      lastDate: DateTime(2100, 12, 31),
    );
    if (picked == null || !mounted) {
      return;
    }

    setState(() {
      _expiresAt = DateTime(picked.year, picked.month, picked.day, 23, 59, 59);
    });
  }

  /// 构建内嵌于域名输入框尾部的 RDAP 查询填充按钮
  Widget _buildLookupSuffixButton(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 6),
      child: Tooltip(
        message: context.l10n.domainEditorLookupFillButton,
        child: FilledButton.tonalIcon(
          onPressed: _lookingUpRdap ? null : _lookupAndFillFromRdap,
          style: FilledButton.styleFrom(
            visualDensity: VisualDensity.compact,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            minimumSize: const Size(0, 34),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            textStyle: textTheme.labelMedium,
          ),
          icon: _lookingUpRdap
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.auto_fix_high_rounded, size: 15),
          label: Text(
            _lookingUpRdap
                ? context.l10n.domainEditorLookupFilling
                : context.l10n.domainEditorLookupButton,
          ),
        ),
      ),
    );
  }

  /// 校验表单并返回域名提交结果
  void _submit() {
    final FormState? form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }

    final String normalized = RegisteredDomain.normalizeDomain(
      _domainController.text,
    );
    Navigator.of(context).pop(
      DomainFormResult(
        domain: normalized,
        note: _noteController.text.trim(),
        registrar: _registrarController.text.trim(),
        dnsProvider: _dnsProviderController.text.trim(),
        expiresAt: _expiresAt,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final double bottomPadding = bottomInset > 0
        ? 20
        : 20 + MediaQuery.paddingOf(context).bottom;
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isEditing = widget.initial != null;
    final String? originalDomain = widget.initial?.domain;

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
                    ? context.l10n.domainEditorEditTitle
                    : context.l10n.domainEditorCreateTitle,
                style: textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _domainController,
                keyboardType: TextInputType.url,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                inputFormatters: NetworkInputValidators.urlFormatters(),
                style: const TextStyle(fontFamily: 'monospace'),
                decoration: InputDecoration(
                  labelText: context.l10n.domainEditorDomainLabel,
                  hintText: context.l10n.domainEditorDomainHint,
                  suffixIcon: _buildLookupSuffixButton(context),
                  suffixIconConstraints: const BoxConstraints(
                    minHeight: 36,
                    minWidth: 36,
                  ),
                ),
                validator: (String? value) {
                  final String raw = (value ?? '').trim();
                  if (raw.isEmpty) {
                    return context.l10n.domainEditorDomainRequired;
                  }

                  final String normalized = RegisteredDomain.normalizeDomain(
                    raw,
                  );
                  if (!RegisteredDomain.isValidDomain(normalized)) {
                    return context.l10n.domainEditorDomainInvalid;
                  }

                  final bool isUnchanged =
                      originalDomain != null && normalized == originalDomain;
                  if (!isUnchanged &&
                      widget.existingDomains.contains(normalized)) {
                    return context.l10n.domainsDuplicateExists;
                  }

                  return null;
                },
              ),
              if (_lookupNotice.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  _lookupNotice,
                  style: textTheme.bodySmall?.copyWith(
                    color: _lookupNoticeIsError
                        ? AppTheme.statusError
                        : colorScheme.primary,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteController,
                textInputAction: TextInputAction.next,
                inputFormatters: NetworkInputValidators.noteFormatters(),
                decoration: InputDecoration(
                  labelText: context.l10n.commonNoteOptional,
                  hintText: context.l10n.domainEditorNoteHint,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextFormField(
                      controller: _registrarController,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: context.l10n.domainEditorRegistrarLabel,
                        hintText: context.l10n.domainEditorRegistrarHint,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _dnsProviderController,
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        labelText: context.l10n.domainEditorDnsProviderLabel,
                        hintText: context.l10n.domainEditorDnsProviderHint,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Material(
                color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _pickExpiryDate,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.event_outlined,
                          size: 20,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                context.l10n.domainEditorExpiresLabel,
                                style: textTheme.labelMedium?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _expiresAt != null
                                    ? FormatUtils.formatLocalDate(_expiresAt!)
                                    : context.l10n.domainEditorExpiresUnset,
                                style: textTheme.bodyMedium?.copyWith(
                                  fontFamily: _expiresAt != null
                                      ? 'monospace'
                                      : null,
                                  color: _expiresAt != null
                                      ? colorScheme.onSurface
                                      : colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_expiresAt != null)
                          IconButton(
                            tooltip: context.l10n.domainEditorClearDateTooltip,
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              setState(() {
                                _expiresAt = null;
                              });
                            },
                          )
                        else
                          Icon(
                            Icons.chevron_right_rounded,
                            color: colorScheme.onSurfaceVariant,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _submit,
                  child: Text(
                    isEditing
                        ? context.l10n.commonSaveChanges
                        : context.l10n.domainEditorSaveButton,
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
