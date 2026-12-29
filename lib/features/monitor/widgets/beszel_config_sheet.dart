import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_l10n.dart';
import '../../../core/utils/network_input_validators.dart';
import '../../../data/repositories/catalog_repository.dart';

/// 监控源配置表单提交结果
class BeszelConfigResult {
  /// 构造配置结果
  const BeszelConfigResult({
    required this.hubUrl,
    required this.authPortalUrl,
  });

  /// Beszel Hub 根地址
  final String hubUrl;

  /// 对应的登录门户地址
  final String authPortalUrl;
}

/// 监控源地址配置底部弹窗
///
/// 配置 Beszel Hub 地址与关联登录门户地址，并在提交前校验 URL 格式。
class BeszelConfigSheet extends StatefulWidget {
  /// 构造监控源配置底部弹窗
  const BeszelConfigSheet({
    super.key,
    required this.initialHubUrl,
    required this.initialAuthPortalUrl,
  });

  /// 初始 Beszel Hub 地址
  final String initialHubUrl;

  /// 初始登录门户地址
  final String initialAuthPortalUrl;

  /// 弹出监控源配置底部表单，取消时返回 `null`
  static Future<BeszelConfigResult?> show(
    BuildContext context, {
    required String initialHubUrl,
    required String initialAuthPortalUrl,
  }) {
    return showModalBottomSheet<BeszelConfigResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (BuildContext _) {
        return BeszelConfigSheet(
          initialHubUrl: initialHubUrl,
          initialAuthPortalUrl: initialAuthPortalUrl,
        );
      },
    );
  }

  @override
  State<BeszelConfigSheet> createState() => _BeszelConfigSheetState();
}

/// 监控源配置底部弹窗状态类
class _BeszelConfigSheetState extends State<BeszelConfigSheet> {
  /// 表单校验键
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  /// Hub 地址控制器
  late final TextEditingController _hubController;

  /// 登录门户地址控制器
  late final TextEditingController _authController;

  @override
  void initState() {
    super.initState();
    _hubController = TextEditingController(text: widget.initialHubUrl);
    _authController = TextEditingController(text: widget.initialAuthPortalUrl);
  }

  @override
  void dispose() {
    _hubController.dispose();
    _authController.dispose();
    super.dispose();
  }

  /// 校验 URL 格式并返回保存结果
  void _submit() {
    final FormState? form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }

    Navigator.of(context).pop(
      BeszelConfigResult(
        hubUrl: _hubController.text.trim(),
        authPortalUrl: _authController.text.trim(),
      ),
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
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                context.l10n.monitorConfigTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                context.l10n.monitorConfigDesc,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _hubController,
                keyboardType: TextInputType.url,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                inputFormatters: NetworkInputValidators.urlFormatters(),
                decoration: InputDecoration(
                  labelText: context.l10n.monitorConfigHubLabel,
                  hintText: 'https://beszel.example.com/',
                  prefixIcon: const Icon(Icons.monitor_heart_outlined),
                ),
                validator: (String? value) {
                  if (!CatalogRepository.isValidHttpUrl(value ?? '')) {
                    return context.l10n.commonInvalidHttpUrl;
                  }

                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _authController,
                keyboardType: TextInputType.url,
                autocorrect: false,
                textInputAction: TextInputAction.done,
                inputFormatters: NetworkInputValidators.urlFormatters(),
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: context.l10n.monitorConfigPortalLabel,
                  hintText: 'https://auth.example.com/',
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                ),
                validator: (String? value) {
                  if (!CatalogRepository.isValidHttpUrl(value ?? '')) {
                    return context.l10n.commonInvalidHttpUrl;
                  }

                  return null;
                },
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _submit,
                  child: Text(context.l10n.monitorConfigSave),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
