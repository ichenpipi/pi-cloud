import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/di_providers.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/platform/privacy_channel.dart';
import '../../data/models/app_settings.dart';

/// 全局应用设置状态控制器
class SettingsNotifier extends AsyncNotifier<AppSettings> {
  /// 串行变更队列尾指针，防止快速连续开关互相覆盖落盘
  Future<void> _mutationQueue = Future<void>.value();

  @override
  Future<AppSettings> build() async {
    final AppSettings loaded = await ref
        .read(settingsRepositoryProvider)
        .load();
    AppL10n.syncFromLocaleCode(loaded.localeCode);
    await PrivacyChannel.setSecureWindowEnabled(loaded.privacyScreenEnabled);
    return loaded;
  }

  /// 将写操作接入串行队列，保证状态更新与持久化顺序一致
  Future<void> _enqueueMutation(Future<void> Function() action) {
    final Completer<void> completer = Completer<void>();
    _mutationQueue = _mutationQueue.then((_) async {
      try {
        await action();
        completer.complete();
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  /// 保存更新后的应用设置，并实时同步系统窗口隐私标记与应用语言
  Future<void> updateSettings(AppSettings updated) {
    return _enqueueMutation(() async {
      await ref.read(settingsRepositoryProvider).save(updated);
      AppL10n.syncFromLocaleCode(updated.localeCode);
      await PrivacyChannel.setSecureWindowEnabled(updated.privacyScreenEnabled);
      if (ref.mounted) {
        state = AsyncData<AppSettings>(updated);
      }
    });
  }
}

/// 全局应用设置 Provider
final AsyncNotifierProvider<SettingsNotifier, AppSettings> settingsProvider =
    AsyncNotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);
