import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/platform/biometric_helper.dart';
import '../../core/platform/document_picker_channel.dart';
import '../../core/platform/keepalive_channel.dart';
import '../../core/web/user_agent_picker_sheet.dart';
import '../../core/web/webview_ad_blocker.dart';
import '../../core/web/webview_user_agent.dart';
import '../../core/widgets/app_notice_banner.dart';
import '../../core/widgets/color_swatch_picker.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/saved_file_snackbar.dart';
import '../../data/models/app_settings.dart';
import '../../data/models/server_category.dart';
import '../../data/repositories/catalog_repository.dart';
import 'log_viewer_page.dart';
import '../../app/profile_import_helper.dart';

/// 一级页面：外观、交互、安全隐私、内置浏览器、后台运行、备份恢复与诊断日志设置
class SettingsPage extends ConsumerWidget {
  /// 构造设置页面
  const SettingsPage({super.key});

  /// 可选的切后台重新锁定延迟（秒）
  static const List<int> _allowedLockTimeouts = <int>[0, 60, 300];

  /// 可选的工作台最大保活标签数量
  static const List<int> _allowedMaxActiveTabs = <int>[4, 6, 8, 12];

  /// 弹出底部单选抽屉供用户选择设置项值
  Future<T?> _showOptionSheet<T>({
    required BuildContext context,
    required String title,
    required T currentValue,
    required List<_SettingsChoiceOption<T>> options,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        final ColorScheme colorScheme = Theme.of(sheetContext).colorScheme;

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  title,
                  style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              for (final _SettingsChoiceOption<T> option in options)
                ListTile(
                  leading: option.icon != null ? Icon(option.icon) : null,
                  title: Text(
                    option.label,
                    style: option.value == currentValue
                        ? TextStyle(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          )
                        : null,
                  ),
                  trailing: option.value == currentValue
                      ? Icon(Icons.check_rounded, color: colorScheme.primary)
                      : null,
                  onTap: () => Navigator.of(sheetContext).pop(option.value),
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  /// 查找当前设置值对应的展示文案
  String _resolveChoiceLabel<T>(
    List<_SettingsChoiceOption<T>> options,
    T currentValue,
  ) {
    for (final _SettingsChoiceOption<T> option in options) {
      if (option.value == currentValue) {
        return option.label;
      }
    }

    return options.first.label;
  }

  /// 构建设置选择行右侧的当前值与箭头指示器
  Widget _buildChoiceTrailing(BuildContext context, String valueLabel) {
    final Color mutedColor = Theme.of(context).colorScheme.onSurfaceVariant;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          valueLabel,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: mutedColor),
        ),
        const SizedBox(width: 4),
        Icon(Icons.chevron_right_rounded, color: mutedColor),
      ],
    );
  }

  /// 弹出统一配置导出选项抽屉，支持切换是否含凭据、可选口令加密以及本地保存或系统分享
  Future<void> _exportCatalogFile(BuildContext context, WidgetRef ref) async {
    final _ProfileExportRequest? request = await showModalBottomSheet<
      _ProfileExportRequest
    >(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (BuildContext sheetContext) {
        return const _ProfileExportOptionsSheet(isCopyMode: false);
      },
    );
    if (request == null || !context.mounted) {
      return;
    }

    await _executeProfileExport(
      context: context,
      ref: ref,
      request: request,
    );
  }

  /// 弹出统一配置复制选项抽屉，按所选选项生成 JSON 并写入系统剪贴板
  Future<void> _copyCatalogJson(BuildContext context, WidgetRef ref) async {
    final _ProfileExportRequest? request = await showModalBottomSheet<
      _ProfileExportRequest
    >(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (BuildContext sheetContext) {
        return const _ProfileExportOptionsSheet(isCopyMode: true);
      },
    );
    if (request == null || !context.mounted) {
      return;
    }

    await _executeProfileExport(
      context: context,
      ref: ref,
      request: request,
    );
  }

  /// 执行配置生成与输出（含凭据且开启生物识别锁时先校验本人身份）
  Future<void> _executeProfileExport({
    required BuildContext context,
    required WidgetRef ref,
    required _ProfileExportRequest request,
  }) async {
    // 1. 若包含敏感凭据且本机已启用生物识别锁，先执行一次本人身份验证
    final AppSettings currentSettings =
        ref.read(settingsProvider).value ?? const AppSettings();
    if (request.includeSecrets && currentSettings.biometricLockEnabled) {
      final BiometricAuthOutcome outcome = await BiometricHelper.authenticate(
        localizedReason: AppL10n.current.settingsExportSecretsAuthReason,
      );
      if (!outcome.authenticated) {
        if (outcome.errorMessage.isNotEmpty && context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(outcome.errorMessage)));
        }
        return;
      }
    }

    // 2. 生成统一配置 JSON 并按目标方式保存到本地文件、系统分享或复制到剪贴板
    try {
      final String jsonText = await ref
          .read(unifiedProfileServiceProvider)
          .exportProfileJson(
            includeSecrets: request.includeSecrets,
            encryptionPassphrase: request.encryptionPassphrase,
          );

      if (request.target == _ProfileExportTarget.clipboard) {
        await Clipboard.setData(ClipboardData(text: jsonText));
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.settingsCopiedProfile)),
          );
        }
        return;
      }

      final String fileName = _buildExportFileName(
        includeSecrets: request.includeSecrets,
      );
      if (request.target == _ProfileExportTarget.saveLocalFile) {
        final SavedDownloadFile? saved =
            await DocumentPickerChannel.saveTextToDownloads(
              fileName: fileName,
              content: jsonText,
              mimeType: 'application/json',
            );
        if (saved != null && context.mounted) {
          showSavedDownloadSnackBar(
            context: context,
            saved: saved,
            shareText: AppL10n.current.settingsExportShareText,
          );
        }
        return;
      }

      final Directory tempDir = await getTemporaryDirectory();
      final File outFile = File(
        '${tempDir.path}${Platform.pathSeparator}$fileName',
      );
      await outFile.writeAsString(jsonText, flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(outFile.path)],
          text: AppL10n.current.settingsExportShareText,
        ),
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.settingsExportFailed('$error'))),
        );
      }
    }
  }

  /// 生成带时间戳与凭据标识的导出文件名
  String _buildExportFileName({required bool includeSecrets}) {
    final DateTime now = DateTime.now();
    final String stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}'
        '${now.minute.toString().padLeft(2, '0')}';
    final String suffix = includeSecrets ? '-secrets' : '';
    return 'pi-cloud-profile$suffix-$stamp.json';
  }

  /// 选择本地 JSON 文件并按所选策略导入
  Future<void> _importCatalogFile(BuildContext context, WidgetRef ref) async {
    try {
      final String? rawJson =
          await DocumentPickerChannel.pickJsonFileContent();
      if (rawJson == null || rawJson.trim().isEmpty || !context.mounted) {
        return;
      }

      await ProfileImportHelper.importFromRawJson(
        context: context,
        ref: ref,
        rawJson: rawJson,
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.profileImportFailed('$error'))),
        );
      }
    }
  }

  /// 弹窗粘贴统一配置 JSON 文本并导入
  Future<void> _importCatalogFromText(
    BuildContext context,
    WidgetRef ref,
  ) async {
    await ProfileImportHelper.importFromPaste(context, ref);
  }

  /// 二次确认后清空全部分类与服务配置，重置为空列表
  Future<void> _confirmClearCatalog(BuildContext context, WidgetRef ref) async {
    final bool confirmed = await showDestructiveConfirmDialog(
      context: context,
      title: context.l10n.settingsClearCatalogTitle,
      content: context.l10n.settingsClearCatalogContent,
      confirmLabel: context.l10n.settingsClearCatalogConfirm,
    );
    if (!confirmed) {
      return;
    }

    await ref.read(catalogProvider.notifier).clearCatalog();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.settingsClearCatalogDone)),
      );
    }
  }

  /// 二次确认后清空全部 WebView 会话 Cookie 并同步重置监控状态
  Future<void> _confirmClearAllCookies(
    BuildContext context,
    WidgetRef ref,
    List<ServerCategory> categories,
  ) async {
    final bool confirmed = await showDestructiveConfirmDialog(
      context: context,
      title: context.l10n.settingsClearSessionsTitle,
      content: context.l10n.settingsClearSessionsContent,
      confirmLabel: context.l10n.settingsClearSessionsConfirm,
    );
    if (!confirmed) {
      return;
    }

    await ref.read(authSessionsProvider.notifier).clearAllSessions(categories);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.settingsClearSessionsDone)),
      );
    }
  }

  /// 开启生物识别锁前验证设备支持并完成一次本人鉴权
  Future<void> _toggleBiometricLock({
    required BuildContext context,
    required WidgetRef ref,
    required AppSettings current,
    required bool enabled,
  }) async {
    if (enabled) {
      final BiometricAuthOutcome outcome = await BiometricHelper.authenticate(
        localizedReason: AppL10n.current.settingsEnableLockReason,
        checkSupportFirst: true,
      );
      if (!outcome.authenticated) {
        if (outcome.errorMessage.isNotEmpty && context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(outcome.errorMessage)));
        }
        return;
      }
    }

    await ref
        .read(settingsProvider.notifier)
        .updateSettings(current.copyWith(biometricLockEnabled: enabled));
  }

  /// 切换 SSH 后台保活前台通知开关（开启时在 Android 13+ 请求通知权限）
  Future<void> _toggleSshKeepAlive({
    required BuildContext context,
    required WidgetRef ref,
    required AppSettings current,
    required bool enabled,
  }) async {
    if (enabled) {
      final bool granted =
          await KeepAliveChannel.requestNotificationPermission();
      if (!granted && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.settingsNotificationPermissionDenied),
          ),
        );
      }
    }

    await ref
        .read(settingsProvider.notifier)
        .updateSettings(current.copyWith(sshKeepAliveEnabled: enabled));
    await ref.read(terminalWorkspaceProvider.notifier).syncKeepAliveService();
  }

  /// 弹出内置浏览器广告屏蔽放行站点管理抽屉
  Future<void> _showAdBlockAllowlistSheet(
    BuildContext context,
    WidgetRef ref,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (BuildContext sheetContext) {
        return Consumer(
          builder: (BuildContext innerContext, WidgetRef sheetRef, Widget? _) {
            final AppSettings current =
                sheetRef.watch(settingsProvider).value ?? const AppSettings();
            final List<String> hosts = current.adBlockAllowlist;

            return SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(innerContext).size.height * 0.55,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              innerContext.l10n.settingsAdBlockAllowlistTitle,
                              style: Theme.of(innerContext)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                          if (hosts.isNotEmpty)
                            TextButton(
                              onPressed: () async {
                                await sheetRef
                                    .read(settingsProvider.notifier)
                                    .updateSettings(
                                      current.copyWith(
                                        adBlockAllowlist: const <String>[],
                                      ),
                                    );
                                if (innerContext.mounted) {
                                  Navigator.of(innerContext).pop();
                                }
                              },
                              child: Text(innerContext.l10n.commonClear),
                            ),
                        ],
                      ),
                    ),
                    if (hosts.isEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                        child: Text(
                          innerContext.l10n.settingsAdBlockAllowlistEmpty,
                          style: Theme.of(innerContext).textTheme.bodyMedium
                              ?.copyWith(
                                color: Theme.of(
                                  innerContext,
                                ).colorScheme.onSurfaceVariant,
                              ),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.only(bottom: 16),
                          itemCount: hosts.length,
                          separatorBuilder: (BuildContext _, int _) =>
                              const Divider(height: 1),
                          itemBuilder: (BuildContext _, int index) {
                            final String host = hosts[index];
                            return ListTile(
                              dense: true,
                              leading: const Icon(Icons.public_rounded),
                              title: Text(
                                host,
                                style: const TextStyle(fontFamily: 'monospace'),
                              ),
                              trailing: IconButton(
                                tooltip: innerContext.l10n.commonDelete,
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () async {
                                  final List<String> updated =
                                      WebViewAdBlocker.toggleAllowlistHost(
                                        hosts,
                                        host,
                                      );
                                  await sheetRef
                                      .read(settingsProvider.notifier)
                                      .updateSettings(
                                        current.copyWith(
                                          adBlockAllowlist: updated,
                                        ),
                                      );
                                },
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// 打开全局内置浏览器 User-Agent 选择与自定义编辑抽屉
  Future<void> _showBrowserUserAgentSheet(
    BuildContext context,
    WidgetRef ref,
    AppSettings current,
  ) async {
    final UserAgentSelectionResult? result = await showUserAgentPickerSheet(
      context: context,
      title: context.l10n.browserUaGlobalSheetTitle,
      initialPreset: current.browserUserAgentPreset,
      initialCustomUserAgent: current.browserCustomUserAgent,
    );
    if (result == null) {
      return;
    }

    await ref
        .read(settingsProvider.notifier)
        .updateSettings(
          current.copyWith(
            browserUserAgentPreset: result.preset,
            browserCustomUserAgent: result.customUserAgent,
          ),
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppSettings settings =
        ref.watch(settingsProvider).value ?? const AppSettings();
    final CatalogData? catalog = ref.watch(catalogProvider).value;

    final int safeLockTimeout =
        _allowedLockTimeouts.contains(settings.lockTimeoutSeconds)
        ? settings.lockTimeoutSeconds
        : 60;
    final String currentLocaleCode = AppL10n.normalizeLocaleCode(
      settings.localeCode,
    );

    final List<_SettingsChoiceOption<int>> lockTimeoutOptions =
        <_SettingsChoiceOption<int>>[
          _SettingsChoiceOption<int>(
            value: 0,
            label: context.l10n.settingsLockImmediate,
          ),
          _SettingsChoiceOption<int>(
            value: 60,
            label: context.l10n.settingsLock1Min,
          ),
          _SettingsChoiceOption<int>(
            value: 300,
            label: context.l10n.settingsLock5Min,
          ),
        ];

    final List<_SettingsChoiceOption<int>> maxActiveTabsOptions =
        _allowedMaxActiveTabs
            .map(
              (int count) => _SettingsChoiceOption<int>(
                value: count,
                label: context.l10n.settingsMaxActiveTabsOption(count),
              ),
            )
            .toList(growable: false);

    final List<_SettingsChoiceOption<String>> languageOptions =
        <_SettingsChoiceOption<String>>[
          _SettingsChoiceOption<String>(
            value: AppL10n.localeSystem,
            label: context.l10n.settingsLanguageSystem,
          ),
          _SettingsChoiceOption<String>(
            value: AppL10n.localeZh,
            label: context.l10n.settingsLanguageZh,
          ),
          _SettingsChoiceOption<String>(
            value: AppL10n.localeEn,
            label: context.l10n.settingsLanguageEn,
          ),
        ];

    final List<_SettingsChoiceOption<ThemeMode>> themeModeOptions =
        <_SettingsChoiceOption<ThemeMode>>[
          _SettingsChoiceOption<ThemeMode>(
            value: ThemeMode.system,
            label: context.l10n.settingsThemeSystem,
            icon: Icons.brightness_auto_outlined,
          ),
          _SettingsChoiceOption<ThemeMode>(
            value: ThemeMode.light,
            label: context.l10n.settingsThemeLight,
            icon: Icons.light_mode_outlined,
          ),
          _SettingsChoiceOption<ThemeMode>(
            value: ThemeMode.dark,
            label: context.l10n.settingsThemeDark,
            icon: Icons.dark_mode_outlined,
          ),
        ];

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.navSettings)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: <Widget>[
          _SectionHeader(title: context.l10n.settingsSectionAppearance),
          Card(
            child: Column(
              children: <Widget>[
                ListTile(
                  leading: const Icon(Icons.language_rounded),
                  title: Text(context.l10n.settingsLanguageTitle),
                  trailing: _buildChoiceTrailing(
                    context,
                    _resolveChoiceLabel<String>(
                      languageOptions,
                      currentLocaleCode,
                    ),
                  ),
                  onTap: () async {
                    final String? code = await _showOptionSheet<String>(
                      context: context,
                      title: context.l10n.settingsLanguageTitle,
                      currentValue: currentLocaleCode,
                      options: languageOptions,
                    );
                    if (code == null || code == currentLocaleCode) {
                      return;
                    }

                    AppL10n.syncFromLocaleCode(code);
                    await ref
                        .read(settingsProvider.notifier)
                        .updateSettings(settings.copyWith(localeCode: code));
                    await ref
                        .read(terminalWorkspaceProvider.notifier)
                        .syncKeepAliveService();
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.brightness_6_outlined),
                  title: Text(context.l10n.settingsThemeModeTitle),
                  trailing: _buildChoiceTrailing(
                    context,
                    _resolveChoiceLabel<ThemeMode>(
                      themeModeOptions,
                      settings.themeMode,
                    ),
                  ),
                  onTap: () async {
                    final ThemeMode? mode = await _showOptionSheet<ThemeMode>(
                      context: context,
                      title: context.l10n.settingsThemeModeTitle,
                      currentValue: settings.themeMode,
                      options: themeModeOptions,
                    );
                    if (mode != null && mode != settings.themeMode) {
                      await ref
                          .read(settingsProvider.notifier)
                          .updateSettings(settings.copyWith(themeMode: mode));
                    }
                  },
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Icon(
                            Icons.palette_outlined,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              context.l10n.settingsThemeColorTitle,
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                          ),
                          Text(
                            AppTheme.resolvePresetName(
                              settings.themeSeedColor,
                              context.l10n,
                            ),
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ColorSwatchPicker(
                        itemSize: 32,
                        options: AppTheme.colorPresets
                            .map(
                              (ThemeColorPreset preset) => ColorSwatchOption(
                                colorValue: preset.colorValue,
                                tooltip: preset.localizedName(context.l10n),
                              ),
                            )
                            .toList(),
                        selectedColorValue: settings.themeSeedColor,
                        onSelected: (int colorValue) {
                          ref
                              .read(settingsProvider.notifier)
                              .updateSettings(
                                settings.copyWith(themeSeedColor: colorValue),
                              );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _SectionHeader(title: context.l10n.settingsSectionInteraction),
          Card(
            child: Column(
              children: <Widget>[
                SwitchListTile(
                  secondary: const Icon(Icons.motion_photos_off_outlined),
                  title: Text(context.l10n.settingsReduceMotionTitle),
                  subtitle: Text(context.l10n.settingsReduceMotionSub),
                  value: settings.reduceMotion,
                  onChanged: (bool value) {
                    ref
                        .read(settingsProvider.notifier)
                        .updateSettings(settings.copyWith(reduceMotion: value));
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _SectionHeader(title: context.l10n.settingsSectionSecurity),
          Card(
            child: Column(
              children: <Widget>[
                SwitchListTile(
                  secondary: const Icon(Icons.fingerprint_rounded),
                  title: Text(context.l10n.settingsBiometricTitle),
                  subtitle: Text(context.l10n.settingsBiometricSub),
                  value: settings.biometricLockEnabled,
                  onChanged: (bool value) {
                    _toggleBiometricLock(
                      context: context,
                      ref: ref,
                      current: settings,
                      enabled: value,
                    );
                  },
                ),
                if (settings.biometricLockEnabled) ...<Widget>[
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.timer_outlined),
                    title: Text(context.l10n.settingsLockTimeoutTitle),
                    trailing: _buildChoiceTrailing(
                      context,
                      _resolveChoiceLabel<int>(
                        lockTimeoutOptions,
                        safeLockTimeout,
                      ),
                    ),
                    onTap: () async {
                      final int? selected = await _showOptionSheet<int>(
                        context: context,
                        title: context.l10n.settingsLockTimeoutTitle,
                        currentValue: safeLockTimeout,
                        options: lockTimeoutOptions,
                      );
                      if (selected != null && selected != safeLockTimeout) {
                        await ref
                            .read(settingsProvider.notifier)
                            .updateSettings(
                              settings.copyWith(lockTimeoutSeconds: selected),
                            );
                      }
                    },
                  ),
                ],
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.visibility_off_outlined),
                  title: Text(context.l10n.settingsPrivacyTitle),
                  subtitle: Text(context.l10n.settingsPrivacySub),
                  value: settings.privacyScreenEnabled,
                  onChanged: (bool value) {
                    ref
                        .read(settingsProvider.notifier)
                        .updateSettings(
                          settings.copyWith(privacyScreenEnabled: value),
                        );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _SectionHeader(title: context.l10n.settingsSectionBrowser),
          Card(
            child: Column(
              children: <Widget>[
                SwitchListTile(
                  secondary: const Icon(Icons.shield_outlined),
                  title: Text(context.l10n.settingsAdBlockTitle),
                  subtitle: Text(context.l10n.settingsAdBlockSub),
                  value: settings.adBlockEnabled,
                  onChanged: (bool value) {
                    ref
                        .read(settingsProvider.notifier)
                        .updateSettings(
                          settings.copyWith(adBlockEnabled: value),
                        );
                  },
                ),
                if (settings.adBlockEnabled &&
                    settings.adBlockAllowlist.isNotEmpty) ...<Widget>[
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.playlist_add_check_rounded),
                    title: Text(context.l10n.settingsAdBlockAllowlistTitle),
                    trailing: _buildChoiceTrailing(
                      context,
                      context.l10n.settingsAdBlockAllowlistCount(
                        settings.adBlockAllowlist.length,
                      ),
                    ),
                    onTap: () => _showAdBlockAllowlistSheet(context, ref),
                  ),
                ],
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.devices_other_rounded),
                  title: Text(context.l10n.settingsBrowserUaTitle),
                  subtitle: Text(context.l10n.settingsBrowserUaSub),
                  trailing: _buildChoiceTrailing(
                    context,
                    WebViewUserAgent.resolvePresetLabel(
                      settings.browserUserAgentPreset,
                      context.l10n,
                    ),
                  ),
                  onTap: () =>
                      _showBrowserUserAgentSheet(context, ref, settings),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.tab_rounded),
                  title: Text(context.l10n.settingsMaxActiveTabsTitle),
                  subtitle: Text(context.l10n.settingsMaxActiveTabsSubtitle),
                  trailing: _buildChoiceTrailing(
                    context,
                    context.l10n.settingsMaxActiveTabsOption(
                      settings.maxActiveTabs,
                    ),
                  ),
                  onTap: () async {
                    final int? selected = await _showOptionSheet<int>(
                      context: context,
                      title: context.l10n.settingsMaxActiveTabsTitle,
                      currentValue: settings.maxActiveTabs,
                      options: maxActiveTabsOptions,
                    );
                    if (selected != null && selected != settings.maxActiveTabs) {
                      await ref
                          .read(settingsProvider.notifier)
                          .updateSettings(
                            settings.copyWith(maxActiveTabs: selected),
                          );
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.cleaning_services_outlined,
                    color: AppTheme.statusError,
                  ),
                  title: Text(
                    context.l10n.settingsClearSessionsTitle,
                    style: const TextStyle(color: AppTheme.statusError),
                  ),
                  subtitle: Text(context.l10n.settingsClearAllSessionsSub),
                  onTap: () => _confirmClearAllCookies(
                    context,
                    ref,
                    catalog?.categories ?? const <ServerCategory>[],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _SectionHeader(title: context.l10n.settingsSectionBackground),
          Card(
            child: Column(
              children: <Widget>[
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_active_outlined),
                  title: Text(context.l10n.settingsKeepAliveTitle),
                  subtitle: Text(context.l10n.settingsKeepAliveSub),
                  value: settings.sshKeepAliveEnabled,
                  onChanged: (bool value) {
                    _toggleSshKeepAlive(
                      context: context,
                      ref: ref,
                      current: settings,
                      enabled: value,
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _SectionHeader(title: context.l10n.settingsSectionBackup),
          Card(
            child: Column(
              children: <Widget>[
                ListTile(
                  leading: const Icon(Icons.ios_share_rounded),
                  title: Text(context.l10n.settingsExportFileTitle),
                  subtitle: Text(context.l10n.settingsExportFileSub),
                  onTap: () => _exportCatalogFile(context, ref),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.copy_all_rounded),
                  title: Text(context.l10n.settingsCopyProfileTitle),
                  onTap: () => _copyCatalogJson(context, ref),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.file_open_outlined),
                  title: Text(context.l10n.settingsImportFileTitle),
                  subtitle: Text(context.l10n.settingsImportFileSub),
                  onTap: () => _importCatalogFile(context, ref),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.paste_rounded),
                  title: Text(context.l10n.settingsPasteImportTitle),
                  subtitle: Text(context.l10n.settingsPasteImportSub),
                  onTap: () => _importCatalogFromText(context, ref),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.delete_sweep_outlined,
                    color: AppTheme.statusError,
                  ),
                  title: Text(
                    context.l10n.settingsClearCatalogTitle,
                    style: const TextStyle(color: AppTheme.statusError),
                  ),
                  subtitle: Text(context.l10n.settingsClearCatalogSub),
                  onTap: () => _confirmClearCatalog(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _SectionHeader(title: context.l10n.settingsSectionTools),
          Card(
            child: Column(
              children: <Widget>[
                ListTile(
                  leading: const Icon(Icons.article_outlined),
                  title: Text(context.l10n.settingsDiagnosticLogsTitle),
                  subtitle: Text(context.l10n.settingsDiagnosticLogsSub),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => LogViewerPage.open(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 设置单选抽屉的可选项描述
class _SettingsChoiceOption<T> {
  /// 构造单选抽屉选项
  const _SettingsChoiceOption({
    required this.value,
    required this.label,
    this.icon,
  });

  /// 选项对应的配置值
  final T value;

  /// 展示给用户的选项名称
  final String label;

  /// 可选的前置图标
  final IconData? icon;
}

/// 统一配置导出输出目标枚举
enum _ProfileExportTarget {
  /// 通过系统 SAF 保存为本地 JSON 文件
  saveLocalFile,

  /// 通过系统分享面板转发临时 JSON 文件
  shareFile,

  /// 复制到系统剪贴板
  clipboard,
}

/// 统一配置导出选项抽屉返回请求
class _ProfileExportRequest {
  /// 构造导出请求参数
  const _ProfileExportRequest({
    required this.target,
    required this.includeSecrets,
    this.encryptionPassphrase,
  });

  /// 导出输出目标
  final _ProfileExportTarget target;

  /// 是否一并导出敏感凭据
  final bool includeSecrets;

  /// 可选的凭据块加密口令（为空表示明文导出）
  final String? encryptionPassphrase;
}

/// 统一配置导出选项底部抽屉
///
/// 支持切换是否包含密码与私钥、设置可选加密口令，以及选择本地保存、系统分享或复制文本。
class _ProfileExportOptionsSheet extends StatefulWidget {
  /// 构造导出选项底部抽屉
  const _ProfileExportOptionsSheet({required this.isCopyMode});

  /// 是否为复制到剪贴板模式（否则为文件导出/分享模式）
  final bool isCopyMode;

  @override
  State<_ProfileExportOptionsSheet> createState() =>
      _ProfileExportOptionsSheetState();
}

class _ProfileExportOptionsSheetState
    extends State<_ProfileExportOptionsSheet> {
  /// 可选备份加密口令输入控制器
  final TextEditingController _passphraseController = TextEditingController();

  /// 确认加密口令输入控制器
  final TextEditingController _confirmController = TextEditingController();

  /// 是否包含敏感凭据（默认关闭）
  bool _includeSecrets = false;

  /// 是否隐藏口令明文
  bool _obscurePassphrase = true;

  /// 两次口令不一致时的错误提示
  String? _mismatchError;

  @override
  void dispose() {
    _passphraseController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  /// 校验可选加密口令后返回导出请求
  void _submit(_ProfileExportTarget target) {
    final String passphrase = _passphraseController.text;
    if (_includeSecrets &&
        passphrase.isNotEmpty &&
        passphrase != _confirmController.text) {
      setState(() {
        _mismatchError = context.l10n.settingsExportPassphraseMismatch;
      });
      return;
    }

    Navigator.of(context).pop(
      _ProfileExportRequest(
        target: target,
        includeSecrets: _includeSecrets,
        encryptionPassphrase: _includeSecrets && passphrase.isNotEmpty
            ? passphrase
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool hasPassphrase = _passphraseController.text.isNotEmpty;
    final EdgeInsets viewInsets = MediaQuery.of(context).viewInsets;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              widget.isCopyMode
                  ? context.l10n.settingsCopySheetTitle
                  : context.l10n.settingsExportSheetTitle,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Card(
              margin: EdgeInsets.zero,
              child: SwitchListTile(
                secondary: const Icon(Icons.key_outlined),
                title: Text(context.l10n.settingsExportIncludeSecretsTitle),
                subtitle: Text(context.l10n.settingsExportIncludeSecretsSub),
                value: _includeSecrets,
                onChanged: (bool value) {
                  setState(() {
                    _includeSecrets = value;
                    if (!value) {
                      _mismatchError = null;
                    }
                  });
                },
              ),
            ),
            if (_includeSecrets) ...<Widget>[
              const SizedBox(height: 12),
              TextField(
                controller: _passphraseController,
                obscureText: _obscurePassphrase,
                onChanged: (_) {
                  setState(() {
                    _mismatchError = null;
                  });
                },
                decoration: InputDecoration(
                  labelText: context.l10n.settingsExportPassphraseLabel,
                  hintText: context.l10n.settingsExportPassphraseHint,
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
              ),
              if (hasPassphrase) ...<Widget>[
                const SizedBox(height: 10),
                TextField(
                  controller: _confirmController,
                  obscureText: _obscurePassphrase,
                  onChanged: (_) {
                    if (_mismatchError != null) {
                      setState(() {
                        _mismatchError = null;
                      });
                    }
                  },
                  decoration: InputDecoration(
                    labelText: context.l10n.settingsExportPassphraseConfirmLabel,
                    errorText: _mismatchError,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              AppNoticeBanner(
                tone: hasPassphrase
                    ? AppNoticeTone.info
                    : AppNoticeTone.warning,
                icon: hasPassphrase
                    ? Icons.enhanced_encryption_outlined
                    : Icons.warning_amber_rounded,
                message: hasPassphrase
                    ? context.l10n.settingsExportEncryptedInfo
                    : context.l10n.settingsExportPlaintextWarning,
              ),
            ],
            const SizedBox(height: 16),
            if (widget.isCopyMode)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => _submit(_ProfileExportTarget.clipboard),
                  icon: const Icon(Icons.copy_all_rounded),
                  label: Text(context.l10n.settingsExportCopyButton),
                ),
              )
            else
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _submit(_ProfileExportTarget.shareFile),
                      icon: const Icon(Icons.ios_share_rounded),
                      label: Text(context.l10n.settingsExportShareButton),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () =>
                          _submit(_ProfileExportTarget.saveLocalFile),
                      icon: const Icon(Icons.save_alt_rounded),
                      label: Text(context.l10n.settingsExportSaveLocalButton),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// 设置分组标题行
class _SectionHeader extends StatelessWidget {
  /// 构造分组标题行
  const _SectionHeader({required this.title});

  /// 分组标题
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: SizedBox(
        height: 24,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
      ),
    );
  }
}
