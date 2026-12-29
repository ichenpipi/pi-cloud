import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_l10n.dart';
import '../data/models/app_settings.dart';
import '../features/lock/lock_screen.dart';
import '../l10n/generated/app_localizations.dart';
import 'home_shell.dart';
import 'providers.dart';
import 'theme.dart';

/// Pi Cloud 应用根组件
///
/// 绑定全局主题模式、种子色调与多语言配置，并加载 [HomeShell]。
class PiCloudApp extends ConsumerWidget {
  /// 构造应用根组件
  const PiCloudApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ({
      ThemeMode themeMode,
      int themeSeedColor,
      String localeCode,
      bool reduceMotion,
    })
    appearance = ref.watch(
      settingsProvider.select((AsyncValue<AppSettings> async) {
        final AppSettings settings = async.value ?? const AppSettings();
        return (
          themeMode: settings.themeMode,
          themeSeedColor: settings.themeSeedColor,
          localeCode: settings.localeCode,
          reduceMotion: settings.reduceMotion,
        );
      }),
    );

    final Color seedColor = Color(appearance.themeSeedColor);
    final bool isAppLocked = ref.watch(
      appLockProvider.select((AppLockState lockState) => lockState.isLocked),
    );
    AppL10n.syncFromLocaleCode(appearance.localeCode);

    return MaterialApp(
      onGenerateTitle: (BuildContext ctx) => AppL10n.of(ctx).appTitle,
      debugShowCheckedModeBanner: false,
      locale: AppL10n.resolveAppLocale(appearance.localeCode),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: AppTheme.light(
        seedColor: seedColor,
        reduceMotion: appearance.reduceMotion,
      ),
      darkTheme: AppTheme.dark(
        seedColor: seedColor,
        reduceMotion: appearance.reduceMotion,
      ),
      themeMode: appearance.themeMode,
      builder: (BuildContext ctx, Widget? child) {
        AppL10n.of(ctx);
        Widget content = child ?? const SizedBox.shrink();
        if (isAppLocked) {
          content = Stack(
            fit: StackFit.expand,
            children: <Widget>[
              content,
              Positioned.fill(
                child: PopScope(
                  canPop: false,
                  child: LockScreen(
                    onUnlocked: () {
                      ref.read(appLockProvider.notifier).unlock();
                    },
                  ),
                ),
              ),
            ],
          );
        }

        if (!appearance.reduceMotion) {
          return content;
        }

        return MediaQuery(
          data: MediaQuery.of(ctx).copyWith(disableAnimations: true),
          child: content,
        );
      },
      home: const HomeShell(),
    );
  }
}
