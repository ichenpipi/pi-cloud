import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/widgets/category_badge.dart';
import '../../data/models/auth_session_state.dart';
import '../../data/models/server_category.dart';

/// 单分类会话操作抽屉可返回的关闭动作类型
enum AuthCategorySessionAction {
  /// 打开登录抽屉执行重新登录或切换账号
  relogin,

  /// 注销当前分类的登录会话
  logout,
}

/// 单个服务器分类的登录会话状态与操作抽屉
///
/// 实时订阅指定分类的认证门户会话状态，展示当前账号与门户地址，
/// 支持原地刷新检测、重新登录及退出登录。
class AuthCategorySessionSheet extends ConsumerWidget {
  /// 构造单分类登录会话操作抽屉
  const AuthCategorySessionSheet({
    super.key,
    required this.category,
    required this.portalUrl,
  });

  /// 目标服务器分类
  final ServerCategory category;

  /// 目标认证门户 URL
  final String portalUrl;

  /// 弹出单分类会话操作抽屉并返回用户选择的后续动作（取消关闭返回 `null`）
  static Future<AuthCategorySessionAction?> show(
    BuildContext context, {
    required ServerCategory category,
    required String portalUrl,
  }) {
    if (portalUrl.trim().isEmpty) {
      return Future<AuthCategorySessionAction?>.value(null);
    }

    return showModalBottomSheet<AuthCategorySessionAction>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (BuildContext _) {
        return AuthCategorySessionSheet(
          category: category,
          portalUrl: portalUrl,
        );
      },
    );
  }

  /// 解析当前会话状态对应的展示颜色与文案
  ({Color color, String text}) _resolveStatusDisplay(
    BuildContext context,
    AuthSessionState? sessionState,
  ) {
    final AuthSessionStatus status =
        sessionState?.status ?? AuthSessionStatus.unknown;

    if (status == AuthSessionStatus.authenticated) {
      final String user = sessionState?.username ?? '';
      final String label = user.isNotEmpty
          ? context.l10n.authStatusLoggedInUser(user)
          : context.l10n.authStatusLoggedIn;
      return (color: AppTheme.statusOnline, text: label);
    }

    if (status == AuthSessionStatus.checking) {
      return (
        color: AppTheme.statusNeutral,
        text: context.l10n.authStatusChecking,
      );
    }

    if (status == AuthSessionStatus.unauthenticated) {
      return (
        color: AppTheme.statusWarning,
        text: context.l10n.authStatusExpired,
      );
    }

    if (status == AuthSessionStatus.error) {
      final String detail = sessionState?.errorMessage ?? '';
      return (
        color: AppTheme.statusError,
        text: detail.isNotEmpty ? detail : context.l10n.authStatusCheckFailed,
      );
    }

    return (
      color: AppTheme.statusNeutral,
      text: context.l10n.authStatusUnchecked,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 订阅目标分类的最新登录会话状态以实时反馈检测结果
    final AuthSessionState? sessionState = ref.watch(
      authSessionsProvider.select(
        (Map<String, AuthSessionState> map) => map[category.id],
      ),
    );
    final AuthSessionStatus status =
        sessionState?.status ?? AuthSessionStatus.unknown;
    final bool isChecking = status == AuthSessionStatus.checking;
    final bool isAuthenticated = status == AuthSessionStatus.authenticated;
    final ({Color color, String text}) statusDisplay = _resolveStatusDisplay(
      context,
      sessionState,
    );
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    // 渲染分类头信息、实时状态摘要与就地操作卡片
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: <Widget>[
                  CategoryBadge(
                    label: category.badge,
                    colorValue: category.colorValue,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          category.name,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          portalUrl,
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: statusDisplay.color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: statusDisplay.color.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: statusDisplay.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      statusDisplay.text,
                      style: textTheme.bodyMedium?.copyWith(
                        color: statusDisplay.color,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (isChecking)
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: statusDisplay.color,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Card(
              margin: EdgeInsets.zero,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  ListTile(
                    leading: const Icon(Icons.refresh_rounded),
                    title: Text(context.l10n.authSessionRefreshStatus),
                    enabled: !isChecking,
                    onTap: () {
                      ref
                          .read(authSessionsProvider.notifier)
                          .checkCategory(category);
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.login_rounded),
                    title: Text(
                      isAuthenticated
                          ? context.l10n.authSessionRelogin
                          : context.l10n.authLogin,
                    ),
                    onTap: () {
                      Navigator.of(
                        context,
                      ).pop(AuthCategorySessionAction.relogin);
                    },
                  ),
                  if (isAuthenticated) ...<Widget>[
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.logout_rounded,
                        color: AppTheme.statusError,
                      ),
                      title: Text(
                        context.l10n.authLogoutTooltip,
                        style: const TextStyle(color: AppTheme.statusError),
                      ),
                      onTap: () {
                        Navigator.of(
                          context,
                        ).pop(AuthCategorySessionAction.logout);
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
