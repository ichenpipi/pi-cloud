// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'Pi Cloud';

  @override
  String get commonCancel => '取消';

  @override
  String get commonDelete => '删除';

  @override
  String get commonSave => '保存';

  @override
  String get commonSaveChanges => '保存修改';

  @override
  String get commonEdit => '编辑';

  @override
  String get commonAdd => '添加';

  @override
  String get commonCreate => '创建';

  @override
  String get commonRetry => '重试';

  @override
  String get commonRefresh => '刷新';

  @override
  String get commonRefreshAll => '刷新全部';

  @override
  String get commonBack => '返回';

  @override
  String get commonNext => '下一步';

  @override
  String get commonClear => '清空';

  @override
  String get commonStart => '启动';

  @override
  String get commonStop => '停止';

  @override
  String get commonRestart => '重启';

  @override
  String get commonReload => '重载';

  @override
  String get commonLogs => '日志';

  @override
  String get commonTerminal => '终端';

  @override
  String get commonClipboardEmpty => '剪贴板为空';

  @override
  String get commonCopy => '复制';

  @override
  String get commonPaste => '粘贴';

  @override
  String get commonShare => '分享';

  @override
  String downloadSavedToPath(String path) {
    return '已保存至 $path';
  }

  @override
  String get commonPasteProfileImport => '粘贴配置导入';

  @override
  String get commonInvalidHttpUrl => '请输入合法的 http/https 地址';

  @override
  String get commonInvalidHttpUrlFull => '请输入合法的 http:// 或 https:// 地址';

  @override
  String get commonInvalidHostOrIp => '请输入有效的 IP 地址或域名';

  @override
  String commonAllCount(int count) {
    return '全部 ($count)';
  }

  @override
  String commonRunningCount(int count) {
    return '运行中 ($count)';
  }

  @override
  String commonStoppedCount(int count) {
    return '已停止 ($count)';
  }

  @override
  String get commonPort => '端口';

  @override
  String get commonNoteOptional => '备注（可选）';

  @override
  String get navServices => '服务';

  @override
  String get navTerminal => '终端';

  @override
  String get navMonitor => '监控';

  @override
  String get navSettings => '设置';

  @override
  String get homePressBackAgainToExit => '再按一次退出应用';

  @override
  String get themeColorPineGreen => '青松绿';

  @override
  String get themeColorBayBlue => '海湾蓝';

  @override
  String get themeColorIndigoBlue => '靛青蓝';

  @override
  String get themeColorDeepPurple => '深空紫';

  @override
  String get themeColorCoralOrange => '珊瑚橙';

  @override
  String get themeColorAmberGold => '琥珀金';

  @override
  String get themeColorCrimsonBerry => '绯红莓';

  @override
  String get themeColorSlateGray => '石墨灰';

  @override
  String get themeColorCustom => '自定义';

  @override
  String get biometricUnavailable => '当前设备未开启生物识别或系统锁屏';

  @override
  String biometricAuthException(String error) {
    return '身份验证异常：$error';
  }

  @override
  String get biometricLockedOut => '生物识别尝试次数过多，请稍后或使用系统锁屏重试';

  @override
  String get biometricNotEnrolled => '当前设备未设置可用的生物识别或系统锁屏';

  @override
  String biometricAuthFailed(String detail) {
    return '身份验证失败：$detail';
  }

  @override
  String urlInvalidFormat(String url) {
    return '地址格式无效：$url';
  }

  @override
  String urlOpenExternalFailed(String url) {
    return '无法调用外部浏览器打开：$url';
  }

  @override
  String get iconLabelPublic => '网站';

  @override
  String get iconLabelShield => '认证';

  @override
  String get iconLabelMonitor => '监控';

  @override
  String get iconLabelCloud => '云服务';

  @override
  String get iconLabelHub => '聚合';

  @override
  String get iconLabelTune => '面板';

  @override
  String get iconLabelRouter => '网络';

  @override
  String get iconLabelDashboard => '仪表盘';

  @override
  String get iconLabelSpeed => '测速';

  @override
  String get iconLabelSwap => '转换';

  @override
  String get iconLabelTerminal => '终端';

  @override
  String get iconLabelStorage => '服务器';

  @override
  String get authInvalidCredentials => '账号或密码错误，请核对后重试';

  @override
  String get authRateLimited => '尝试过于频繁，已被暂时限流';

  @override
  String authHttpFailed(int statusCode) {
    return '登录请求失败（HTTP $statusCode）';
  }

  @override
  String get authPortalUrlInvalid => '登录门户地址无效';

  @override
  String get authMissingCookie => '认证已通过但未获取到登录状态，请改用网页登录';

  @override
  String get authLoginSuccess => '登录成功，已同步至工作台与服务器监控';

  @override
  String get authPortalTimeout => '连接登录门户超时，请检查网络后重试';

  @override
  String authLoginFailed(String error) {
    return '登录失败：$error';
  }

  @override
  String get authResponseFormatError => '响应格式异常';

  @override
  String get authMissingSessionField => '缺少会话状态字段';

  @override
  String get authConnectionTimeout => '连接超时';

  @override
  String authBiometricLoginReason(String category) {
    return '验证身份以一键登录 $category 门户';
  }

  @override
  String get authKeystoreSaveWarn => '（本地保存凭据失败，不影响本次登录）';

  @override
  String authLoginException(String error) {
    return '登录过程发生异常：$error';
  }

  @override
  String get authCredentialsCleared => '已清除保存的登录凭据';

  @override
  String authPortalTabTitle(String badge) {
    return '$badge 登录门户';
  }

  @override
  String authSheetTitle(String category) {
    return '$category 门户登录';
  }

  @override
  String authSavedAccount(String username) {
    return '已保存加密账号：$username';
  }

  @override
  String get authDeleteSavedCredentials => '删除已存凭据';

  @override
  String get authOneTapBiometric => '指纹 / 锁屏验证一键登录';

  @override
  String get authOrManualInput => '或手动输入 / 自动填充';

  @override
  String get authUsernameLabel => '用户名';

  @override
  String get authUsernameRequired => '请输入用户名';

  @override
  String get authPasswordLabel => '密码';

  @override
  String get authPasswordRequired => '请输入密码';

  @override
  String get authKeepLoggedIn => '记住登录状态';

  @override
  String get authSaveCredentials => '加密保存账号密码';

  @override
  String get authSaveCredentialsSubtitle => '仅存于本机安全存储，下次可一键登录';

  @override
  String get authLoggingIn => '正在登录…';

  @override
  String get authLogin => '登录';

  @override
  String get authUseWebLogin => '改用网页登录';

  @override
  String authStatusLoggedInUser(String user) {
    return '已登录 ($user)';
  }

  @override
  String get authStatusLoggedIn => '已登录';

  @override
  String get authStatusChecking => '检测中…';

  @override
  String get authStatusCheckingShort => '检测中';

  @override
  String get authStatusExpired => '未登录 / 已过期';

  @override
  String get authStatusRequired => '需登录';

  @override
  String get authStatusCheckFailed => '检测失败';

  @override
  String get authStatusError => '认证异常';

  @override
  String get authStatusUnchecked => '未检测';

  @override
  String get authLogoutTooltip => '退出登录';

  @override
  String get authSessionRefreshStatus => '刷新状态';

  @override
  String get authSessionRelogin => '重新登录';

  @override
  String authLoggedOutCategory(String name) {
    return '已退出 $name 登录会话';
  }

  @override
  String get lockBiometricReason => '验证身份以解锁 Pi Cloud';

  @override
  String get lockCancelledHint => '身份验证已取消，请点击下方按钮重试';

  @override
  String get lockTitle => 'Pi Cloud 已锁定';

  @override
  String get lockSubtitle => '解锁后访问服务面板、终端与登录会话';

  @override
  String get lockAuthenticating => '验证中…';

  @override
  String get lockUnlockNow => '立即解锁';

  @override
  String get catalogJsonInvalid => 'JSON 格式错误，无法解析备份文件';

  @override
  String get catalogRootMustBeObject => '备份文件根节点必须为 JSON 对象';

  @override
  String catalogUnsupportedVersion(String version) {
    return '不支持的备份版本：$version';
  }

  @override
  String catalogInvalidPortalUrl(String name) {
    return '分类「$name」的登录门户地址不合法';
  }

  @override
  String catalogInvalidServiceUrl(String name, String url) {
    return '服务「$name」的 URL 不合法：$url';
  }

  @override
  String get catalogMissingLists => '备份文件缺少 categories 或 services 列表';

  @override
  String get catalogInvalidCategoryItem => '分类条目结构无效';

  @override
  String catalogDuplicateCategoryName(String name) {
    return '导入配置中存在重复分类名称「$name」';
  }

  @override
  String get catalogInvalidServiceItem => '服务条目结构无效';

  @override
  String profileSummaryCatalog(int categories, int services) {
    return '分类 $categories / 服务 $services';
  }

  @override
  String profileSummarySshHosts(int count) {
    return 'SSH 主机 $count';
  }

  @override
  String profileSummarySnippets(int count) {
    return '指令 $count';
  }

  @override
  String profileSummaryTunnels(int count) {
    return '隧道 $count';
  }

  @override
  String profileSummaryCredentials(int count) {
    return '凭据 $count';
  }

  @override
  String get profileSummaryMonitorUpdated => '监控源已更新';

  @override
  String get profileSummarySettingsSynced => '外观与语言偏好已同步';

  @override
  String profileSummaryAllSkipped(int count) {
    return '配置已存在，跳过 $count 项重复记录';
  }

  @override
  String get profileSummaryNoChanges => '导入完成，未检测到可更新项';

  @override
  String profileSummarySkippedSuffix(int count) {
    return '（跳过重复 $count）';
  }

  @override
  String profileSummaryImported(String details, String suffix) {
    return '导入完成：$details$suffix';
  }

  @override
  String get profileJsonInvalid => 'JSON 格式错误，无法解析配置文本';

  @override
  String get profileRootMustBeObject => '配置根节点必须为 JSON 对象';

  @override
  String profileUnsupportedVersion(String version) {
    return '不支持的配置版本：$version（仅支持版本 1）';
  }

  @override
  String get profilePassphraseRequired => '请输入解密口令';

  @override
  String get profilePassphraseInvalid => '口令错误，或加密凭据已损坏';

  @override
  String profileInvalidTunnelPort(String name) {
    return '端口转发规则「$name」的端口号不合法';
  }

  @override
  String profileInvalidMonitorHubUrl(String url) {
    return '监控中心 URL 不合法：$url';
  }

  @override
  String profileInvalidMonitorAuthUrl(String url) {
    return '监控登录门户 URL 不合法：$url';
  }

  @override
  String profileSshHostMissingField(String name) {
    return 'SSH 主机「$name」缺少主机地址或用户名';
  }

  @override
  String profileSshHostInvalidPort(String name, int port) {
    return 'SSH 主机「$name」端口号不合法：$port';
  }

  @override
  String profileDuplicateSshHostName(String name) {
    return '导入配置中存在重复 SSH 主机别名「$name」';
  }

  @override
  String get profileImportModeTitle => '选择导入方式';

  @override
  String get profileImportModeContent =>
      '合并会保留本地已有项，只添加新内容；覆盖会用导入的配置替换本地对应项（不含凭据时保留本机已存密码和私钥）。';

  @override
  String get profileImportModeReplace => '覆盖替换';

  @override
  String get profileImportModeMerge => '合并去重';

  @override
  String get profileImportHasPlainSecretsNotice =>
      '这份配置包含明文密码或私钥。合并时只补全本地缺失的凭据，覆盖时会直接写入。';

  @override
  String get profileImportHasEncryptedSecretsNotice =>
      '这份配置包含加密凭据，请输入导出时设置的口令。';

  @override
  String get profileImportPassphraseLabel => '解密口令';

  @override
  String get profileImportPassphraseHint => '输入导出时设置的口令';

  @override
  String profileImportFailed(String error) {
    return '导入失败：$error';
  }

  @override
  String get pasteJsonTitle => '粘贴配置导入';

  @override
  String get pasteJsonFromClipboard => '粘贴剪贴板';

  @override
  String get pasteJsonHint => '将导出的 JSON 配置文本粘贴到此处…';

  @override
  String get servicesDeleteCategoryTitle => '删除分类';

  @override
  String servicesDeleteCategoryContent(String name) {
    return '确定删除「$name」及其下属全部服务条目吗？此操作不可撤销。';
  }

  @override
  String get servicesDeleteServiceTitle => '删除服务';

  @override
  String servicesDeleteServiceContent(String name) {
    return '确定删除服务「$name」吗？';
  }

  @override
  String get servicesCreateCategoryFirst => '请先创建一个分类';

  @override
  String get servicesSearchHint => '搜索服务名称、域名或备注…';

  @override
  String get servicesCloseSearch => '关闭搜索';

  @override
  String get servicesSearchTooltip => '搜索服务';

  @override
  String get servicesProbeAllTooltip => '检测全部服务';

  @override
  String get servicesTabTools => '工具';

  @override
  String get servicesAddService => '添加服务';

  @override
  String servicesLoadFailed(String error) {
    return '加载服务目录失败：$error';
  }

  @override
  String get servicesNoMatch => '未找到匹配的服务';

  @override
  String get servicesEmptyTitle => '还没有服务配置';

  @override
  String get servicesEmptySubtitle => '粘贴配置 JSON 导入，或手动新建分类';

  @override
  String get servicesNewCategory => '新建分类';

  @override
  String get servicesPinnedTitle => '常用直达';

  @override
  String get categoryEditTitle => '编辑分类';

  @override
  String get categoryCreateTitle => '新建分类';

  @override
  String get categoryNameLabel => '分类名称';

  @override
  String get categoryNameHint => '如：生产环境 / 常用工具';

  @override
  String get categoryNameRequired => '请输入分类名称';

  @override
  String get categoryNameDuplicate => '分类名称已存在';

  @override
  String get categoryBadgeLabel => '简写徽章';

  @override
  String get categoryBadgeHint => 'PROD';

  @override
  String get categoryPortalUrlLabel => '登录门户 URL（可选）';

  @override
  String get categoryPortalUrlHelper => '绑定后可查看登录状态并一键登录';

  @override
  String get categoryNoteHint => '如：用途说明、环境与域名备注';

  @override
  String get categoryColorLabel => '主题标识色';

  @override
  String get categoryCreateButton => '创建分类';

  @override
  String get categoryAddServiceMenu => '添加服务';

  @override
  String get categoryProbeMenu => '检测状态';

  @override
  String get categoryAuthPortalMenu => '门户登录';

  @override
  String get categoryEditMenu => '编辑分类';

  @override
  String get categoryDeleteMenu => '删除分类';

  @override
  String get categoryEmptyServices => '暂无服务';

  @override
  String get serviceEditTitle => '编辑服务';

  @override
  String get serviceAddTitle => '添加服务';

  @override
  String get serviceCategoryLabel => '所属分类';

  @override
  String get serviceNameLabel => '服务名称';

  @override
  String get serviceNameHint => '如：监控面板 / 管理后台';

  @override
  String get serviceNameRequired => '请输入服务名称';

  @override
  String get serviceUrlLabel => '服务 URL';

  @override
  String get serviceNoteHint => '如：用途说明、访问注意事项';

  @override
  String get serviceIconLabel => '图标';

  @override
  String get serviceOpenModeLabel => '打开方式';

  @override
  String get serviceOpenModeInApp => '内置工作台';

  @override
  String get serviceOpenModeExternal => '外部浏览器';

  @override
  String get servicePreferDesktopTitle => '默认使用桌面版';

  @override
  String get servicePreferDesktopSubtitle => '适合表格或宽栏较多的 Web 管理后台';

  @override
  String get servicePinnedTitle => '置顶收藏并加入桌面快捷方式';

  @override
  String get servicePinnedSubtitle => '长按桌面图标可直接打开前 4 个置顶服务';

  @override
  String get serviceUrlCopied => '已复制服务 URL';

  @override
  String serviceMovedToCategory(String categoryName) {
    return '已移至 $categoryName';
  }

  @override
  String get serviceMenuProbe => '检测状态';

  @override
  String get serviceMenuCopyUrl => '复制地址';

  @override
  String get serviceMenuUnpin => '取消置顶';

  @override
  String get serviceMenuPin => '置顶收藏';

  @override
  String get serviceMenuEdit => '编辑服务';

  @override
  String get serviceMenuDelete => '删除服务';

  @override
  String get probeStatusChecking => '检测中…';

  @override
  String probeStatusOkLatency(int ms) {
    return '正常 ${ms}ms';
  }

  @override
  String get probeStatusOk => '正常';

  @override
  String probeStatusAuthLatency(int ms) {
    return '待登录 ${ms}ms';
  }

  @override
  String get probeStatusAuth => '待登录';

  @override
  String get probeStatusUnchecked => '未检测';

  @override
  String probeCertDays(int days) {
    return 'TLS $days天';
  }

  @override
  String probeCertExpiringDays(int days) {
    return 'TLS 剩$days天';
  }

  @override
  String get probeCertError => 'TLS 异常';

  @override
  String get workbenchNavigateAction => '跳转';

  @override
  String get workbenchInvalidUrl => '请输入有效的 HTTP 或 HTTPS 网址';

  @override
  String workbenchSiteDataCleared(String host) {
    return '已清除 $host 的站点 Cookie 与缓存数据';
  }

  @override
  String get workbenchDownloading => '正在下载文件…';

  @override
  String workbenchDownloadFailed(String error) {
    return '下载失败：$error';
  }

  @override
  String get workbenchUrlCopied => '已复制当前页面地址';

  @override
  String get workbenchFindHint => '页内查找文本…';

  @override
  String get workbenchFindPrev => '上一处';

  @override
  String get workbenchFindNext => '下一处';

  @override
  String get workbenchCloseFind => '关闭查找';

  @override
  String workbenchExportShareText(String fileName) {
    return 'Pi Cloud 导出文件：$fileName';
  }

  @override
  String get workbenchMinimizeTooltip => '收起工作台';

  @override
  String get workbenchFloatingTooltip => '已打开的网页';

  @override
  String get floatingDockTooltipTerminals => '后台终端会话';

  @override
  String get floatingDockTooltipAll => '后台活跃会话';

  @override
  String floatingDockSectionWeb(int count) {
    return '工作台页面（$count）';
  }

  @override
  String floatingDockSectionTerminal(int count) {
    return '终端会话（$count）';
  }

  @override
  String floatingDockSummaryAll(int count) {
    return '后台活跃项（$count）';
  }

  @override
  String get floatingDockCloseAllTerminalsTitle => '关闭全部终端会话';

  @override
  String floatingDockCloseAllTerminalsContent(int count) {
    return '将关闭当前 $count 个终端会话，并断开仍在线的 SSH 连接与关联端口转发，是否继续？';
  }

  @override
  String workbenchTabEvictedSingle(int maxTabs, String title) {
    return '已达最大页面数（$maxTabs），已自动关闭「$title」';
  }

  @override
  String workbenchTabEvictedMultiple(int maxTabs, int count) {
    return '已达最大页面数（$maxTabs），已自动关闭 $count 个旧页面';
  }

  @override
  String get workbenchFullscreenTooltip => '全屏';

  @override
  String get workbenchTabsTooltip => '标签管理';

  @override
  String get workbenchMoreTooltip => '更多操作';

  @override
  String get workbenchMenuBack => '后退';

  @override
  String get workbenchMenuForward => '前进';

  @override
  String get workbenchMenuHome => '回到服务首页';

  @override
  String get workbenchMenuFullscreenShort => '全屏';

  @override
  String get workbenchMenuFindShort => '查找';

  @override
  String get workbenchMenuExternalShort => '外部打开';

  @override
  String get workbenchMenuDesktopShort => '桌面版';

  @override
  String get workbenchMenuForceDarkShort => '网页暗色';

  @override
  String get workbenchMenuUaShort => 'UA';

  @override
  String get workbenchMenuUaDefaultShort => '默认';

  @override
  String get workbenchMenuAdBlockShort => '屏蔽广告';

  @override
  String get workbenchMenuStateOn => '开';

  @override
  String get workbenchMenuStateOff => '关';

  @override
  String get workbenchMenuFindInPage => '页内查找';

  @override
  String get workbenchMenuCopyUrl => '复制当前链接';

  @override
  String get workbenchMenuOpenExternal => '在外部浏览器打开';

  @override
  String get workbenchMenuClearSiteData => '清除当前站点数据';

  @override
  String get workbenchMenuCloseTab => '关闭当前标签';

  @override
  String tabSwitcherTitle(int count) {
    return '已打开标签（$count）';
  }

  @override
  String get tabSwitcherOpenService => '打开服务';

  @override
  String get tabSwitcherCloseAll => '全部关闭';

  @override
  String get tabSwitcherCloseTooltip => '关闭标签';

  @override
  String get settingsExportShareText => 'Pi Cloud 配置备份';

  @override
  String settingsExportFailed(String error) {
    return '导出失败：$error';
  }

  @override
  String get settingsCopiedProfile => '已复制配置 JSON';

  @override
  String get settingsClearCatalogTitle => '清空服务目录';

  @override
  String get settingsClearCatalogContent => '将删除所有分类与服务，建议先导出备份。';

  @override
  String get settingsClearCatalogConfirm => '确认清空';

  @override
  String get settingsClearCatalogDone => '已清空全部分类与服务配置';

  @override
  String get settingsClearSessionsTitle => '清除全部网页登录态';

  @override
  String get settingsClearSessionsContent =>
      '将清除内置浏览器的全部登录 Cookie，退出所有已登录的网页与面板。';

  @override
  String get settingsClearSessionsConfirm => '确认清除';

  @override
  String get settingsClearSessionsDone => '已清除全部网页登录态';

  @override
  String get settingsEnableLockReason => '验证身份以启用 Pi Cloud 应用锁';

  @override
  String get settingsNotificationPermissionDenied => '未获得通知权限，系统可能在后台限制保活通知展示';

  @override
  String get settingsClearAllSessionsSub => '清除内置浏览器 Cookie 并退出所有网页登录状态';

  @override
  String get settingsSectionSecurity => '安全与隐私';

  @override
  String get settingsBiometricTitle => '生物识别 / 锁屏密码保护';

  @override
  String get settingsBiometricSub => '打开应用或切回前台时校验身份';

  @override
  String get settingsLockTimeoutTitle => '切后台重新锁定延迟';

  @override
  String get settingsLockImmediate => '立即锁定';

  @override
  String get settingsLock1Min => '1 分钟';

  @override
  String get settingsLock5Min => '5 分钟';

  @override
  String get settingsPrivacyTitle => '后台防偷窥与禁止截屏';

  @override
  String get settingsPrivacySub => '切后台隐藏预览并禁止截屏';

  @override
  String get settingsKeepAliveTitle => '后台保活常驻通知';

  @override
  String get settingsKeepAliveSub => '有活跃 SSH 会话或隧道时挂起前台通知防断连';

  @override
  String get settingsSectionBackup => '配置备份与恢复';

  @override
  String get settingsExportFileTitle => '导出配置';

  @override
  String get settingsExportFileSub => '包含服务、域名、SSH、隧道、监控源与偏好设置，可选包含凭据';

  @override
  String get settingsCopyProfileTitle => '复制配置 JSON';

  @override
  String get settingsImportFileTitle => '从文件导入';

  @override
  String get settingsImportFileSub => '支持 v1 配置 JSON，含明文或加密凭据';

  @override
  String get settingsPasteImportTitle => '粘贴 JSON 导入';

  @override
  String get settingsPasteImportSub => '粘贴导出的配置 JSON 恢复数据';

  @override
  String get settingsExportSheetTitle => '导出配置';

  @override
  String get settingsCopySheetTitle => '复制配置 JSON';

  @override
  String get settingsExportIncludeSecretsTitle => '包含密码与私钥';

  @override
  String get settingsExportIncludeSecretsSub =>
      '包含 SSH 密码与私钥、门户登录密码和唤醒 SecureON 密码';

  @override
  String get settingsExportPassphraseLabel => '加密口令（可选）';

  @override
  String get settingsExportPassphraseHint => '填写则加密凭据，留空按明文导出';

  @override
  String get settingsExportPassphraseConfirmLabel => '确认加密口令';

  @override
  String get settingsExportPassphraseMismatch => '两次输入的加密口令不一致';

  @override
  String get settingsExportPlaintextWarning =>
      '未设口令会以明文导出密码和私钥，请妥善保管，不要公开分享或提交到代码仓库。';

  @override
  String get settingsExportEncryptedInfo => '凭据将通过 AES-256-GCM 加密，导入时需输入同一口令。';

  @override
  String get settingsExportSaveLocalButton => '保存到本地';

  @override
  String get settingsExportShareButton => '分享';

  @override
  String get settingsExportCopyButton => '复制 JSON';

  @override
  String get settingsExportSecretsAuthReason => '验证身份以导出包含密码与私钥的配置';

  @override
  String get settingsClearCatalogSub => '删除所有分类与服务';

  @override
  String get settingsSectionTools => '诊断与日志';

  @override
  String get settingsDiagnosticLogsTitle => '应用诊断日志';

  @override
  String get settingsDiagnosticLogsSub => '查看并导出近期脱敏运行日志，方便排查问题';

  @override
  String get settingsSectionAppearance => '外观';

  @override
  String get settingsSectionBrowser => '内置浏览器';

  @override
  String get settingsSectionBackground => '后台运行';

  @override
  String get settingsSectionInteraction => '交互';

  @override
  String get settingsLanguageTitle => '应用语言';

  @override
  String get settingsLanguageSystem => '跟随系统';

  @override
  String get settingsLanguageZh => '简体中文';

  @override
  String get settingsLanguageEn => 'English';

  @override
  String get settingsThemeModeTitle => '主题外观';

  @override
  String get settingsThemeSystem => '跟随系统';

  @override
  String get settingsThemeLight => '浅色';

  @override
  String get settingsThemeDark => '深色';

  @override
  String get settingsThemeColorTitle => '主题色调';

  @override
  String get settingsReduceMotionTitle => '禁用动画';

  @override
  String get settingsReduceMotionSub => '关闭页面切换与弹窗过渡动画';

  @override
  String get logViewerTitle => '诊断日志';

  @override
  String get logViewerNoCopy => '当前没有可复制的日志';

  @override
  String logViewerCopied(int count) {
    return '已复制 $count 条脱敏日志';
  }

  @override
  String get logViewerNoExport => '当前没有可导出的日志';

  @override
  String get logViewerShareText => 'Pi Cloud 诊断日志（已脱敏）';

  @override
  String logViewerExportFailed(String error) {
    return '导出日志失败：$error';
  }

  @override
  String get logViewerCopyTooltip => '复制日志';

  @override
  String get logViewerExportTooltip => '导出日志文件';

  @override
  String get logViewerClearTooltip => '清空缓冲';

  @override
  String get logViewerCleared => '已清空诊断日志缓冲';

  @override
  String get logViewerFilterHint => '筛选模块、类名或报错关键词…';

  @override
  String get logViewerEmpty => '暂无匹配的诊断日志';

  @override
  String get monitorRange1m => '1 分钟';

  @override
  String get monitorRange1h => '1 小时';

  @override
  String get monitorRange12h => '12 小时';

  @override
  String get monitorRange24h => '24 小时';

  @override
  String get monitorRange7d => '7 天';

  @override
  String get monitorRange30d => '30 天';

  @override
  String get monitorInvalidHubUrl => 'Beszel Hub 地址无效';

  @override
  String get monitorNeedLoginHistory => '请先登录门户会话后查看历史趋势';

  @override
  String get monitorSessionExpiredView => '登录会话已过期，请重新登录后查看';

  @override
  String monitorHistoryHttpFailed(int statusCode) {
    return '拉取历史指标失败（HTTP $statusCode）';
  }

  @override
  String get monitorHistoryTimeout => '请求历史趋势超时';

  @override
  String monitorHistoryFailed(String error) {
    return '拉取历史趋势失败：$error';
  }

  @override
  String get monitorNeedLoginRefresh => '请先登录门户会话后刷新监控数据';

  @override
  String get monitorSessionExpiredRefresh => '登录会话已过期，请重新登录后刷新';

  @override
  String monitorApiHttpError(int statusCode) {
    return 'Beszel API 返回 HTTP $statusCode';
  }

  @override
  String get monitorRequestTimeout => '请求 Beszel 超时';

  @override
  String monitorFetchFailed(String error) {
    return '拉取监控数据失败：$error';
  }

  @override
  String get monitorUnconfiguredMsg => '尚未配置 Beszel 监控源，请点击右上角设置或粘贴导入配置 JSON';

  @override
  String get monitorSessionClearedMsg => '会话已清除，请重新登录后刷新监控数据';

  @override
  String get monitorConfigureSshFirst => '请先在「终端」页配置 SSH 主机';

  @override
  String monitorPickSshHost(String name) {
    return '选择 $name 对应的 SSH 主机';
  }

  @override
  String get monitorAutoPollTooltip => '自动刷新策略';

  @override
  String get monitorAutoPollRealtime => '实时流（每秒）';

  @override
  String get monitorAutoPollOff => '关闭自动刷新';

  @override
  String get monitorAutoPoll10s => '每 10 秒刷新';

  @override
  String get monitorAutoPoll30s => '每 30 秒刷新';

  @override
  String get monitorAutoPoll60s => '每 60 秒刷新';

  @override
  String get monitorRefreshTooltip => '刷新指标';

  @override
  String get monitorSettingsTooltip => '监控源设置';

  @override
  String get monitorUnconfiguredTitle => '尚未配置监控源';

  @override
  String get monitorUnconfiguredDesc => '填写 Beszel Hub 和登录门户地址，或粘贴配置 JSON 导入';

  @override
  String get monitorManualConfig => '手动配置监控源';

  @override
  String get monitorNoData => '暂无服务器监控数据';

  @override
  String get monitorRefetch => '重新拉取';

  @override
  String get monitorNotSynced => '尚未同步';

  @override
  String get monitorNotConfigured => '未配置';

  @override
  String monitorOnlineCount(int online, int total) {
    return '在线服务器 $online / $total';
  }

  @override
  String get monitorServerTitle => '服务器监控';

  @override
  String monitorSyncedAt(String time) {
    return '同步时间 $time';
  }

  @override
  String monitorLiveSyncedAt(String time) {
    return '实时 $time';
  }

  @override
  String monitorDataSource(String source) {
    return '数据源：$source';
  }

  @override
  String monitorLoginRequiredTitle(String label) {
    return '需要登录（$label）';
  }

  @override
  String get monitorLoginRequiredFallback => '请先登录门户，登录后下拉刷新即可查看服务器监控指标';

  @override
  String get monitorOneTapLogin => '一键登录';

  @override
  String get monitorFetchFailedTitle => '监控数据拉取失败';

  @override
  String get monitorStatusOnline => '在线';

  @override
  String monitorCardMeta(String uptime, String bandwidth) {
    return '运行时长 $uptime，网速 $bandwidth';
  }

  @override
  String monitorCardDirectionalMeta(String uptime, String traffic) {
    return '运行时长 $uptime，$traffic';
  }

  @override
  String get monitorRealtimeUnsupportedFallback =>
      '当前服务器离线或 Agent 版本低于 0.13.0，已切回 1 小时历史视图';

  @override
  String get monitorRealtimeConnectTimeout => '实时流等待超时，请点击重试或切换至历史趋势';

  @override
  String get monitorMetricMemory => '内存';

  @override
  String get monitorMetricDisk => '磁盘';

  @override
  String get monitorActionBindSsh => '关联 SSH';

  @override
  String get monitorActionOps => '容器与服务';

  @override
  String monitorDetailBindSshTitle(String name) {
    return '为 $name 关联 SSH 主机';
  }

  @override
  String get monitorDetailBindSshTooltip => '关联 SSH 主机';

  @override
  String get monitorDetailRefreshTrendsTooltip => '刷新趋势';

  @override
  String monitorDetailCores(int cores) {
    return ' ($cores 核)';
  }

  @override
  String monitorDetailUptime(String uptime) {
    return '运行时长 $uptime';
  }

  @override
  String monitorDetailLinkedHost(String host) {
    return '关联主机：$host';
  }

  @override
  String get monitorDetailUnboundHost => '未自动匹配（点击下方按钮关联）';

  @override
  String get monitorChartCpuTitle => 'CPU 使用率（滑动查看任意时刻）';

  @override
  String get monitorChartMemoryTitle => '内存使用率';

  @override
  String get monitorChartDiskTitle => '磁盘使用率';

  @override
  String get monitorChartNetTitle => '网络吞吐';

  @override
  String get monitorNetUpload => '上传';

  @override
  String get monitorNetDownload => '下载';

  @override
  String monitorNetTrafficEstimateTitle(String range) {
    return '$range流量估算';
  }

  @override
  String monitorNetTrafficTotal(String total) {
    return '合计 $total';
  }

  @override
  String monitorChartDualAvgPeak(
    String downAvg,
    String downPeak,
    String upAvg,
    String upPeak,
    String unit,
  ) {
    return '↓ 均值 $downAvg / 峰值 $downPeak  ↑ 均值 $upAvg / 峰值 $upPeak $unit';
  }

  @override
  String monitorContainersTitle(int count) {
    return '容器资源占用（Beszel 采集，$count 个）';
  }

  @override
  String monitorContainerMemoryValue(String value) {
    return '内存 $value';
  }

  @override
  String get monitorContainerNetworkIdle => '网络 0 B/s';

  @override
  String monitorContainerNetworkValue(String value) {
    return '网络 $value';
  }

  @override
  String get monitorContainerSortTooltip => '容器排序方式';

  @override
  String get monitorContainerSortName => '按名称';

  @override
  String get monitorContainerSortNet => '按网络';

  @override
  String get monitorContainerSortMemory => '按内存';

  @override
  String get monitorContainerSortCpu => '按 CPU';

  @override
  String monitorRelatedServicesTitle(String category) {
    return '关联分类服务（$category）';
  }

  @override
  String get monitorConfigTitle => '监控源设置';

  @override
  String get monitorConfigDesc => '配置 Beszel Hub 地址及对应的登录门户，保存后将自动刷新监控数据。';

  @override
  String get monitorConfigHubLabel => 'Beszel Hub 地址';

  @override
  String get monitorConfigPortalLabel => '对应登录门户地址';

  @override
  String get monitorConfigSave => '保存设置';

  @override
  String monitorChartCurrent(String value, String unit) {
    return '当前 $value $unit';
  }

  @override
  String monitorChartAvgPeak(String avg, String peak, String unit) {
    return '均值 $avg $unit / 峰值 $peak $unit';
  }

  @override
  String get monitorChartNoSamples => '暂无历史采样点';

  @override
  String get toolsTabTls => 'TLS 证书';

  @override
  String get toolsTabLan => '局域网拓扑';

  @override
  String get toolsTabRdap => 'WHOIS / RDAP';

  @override
  String get toolsTabIpCoffee => 'IP 深度检测';

  @override
  String get toolsTabTcpPingPe => '全球测通';

  @override
  String get toolsTabPingPe => '全球 Ping';

  @override
  String get toolsTabItDog => '多线测通';

  @override
  String get toolsTabDnsChecker => 'DNS 传播';

  @override
  String get toolsTabCloudflareSpeed => '网络测速';

  @override
  String get toolsTabBgpTools => 'BGP 路由';

  @override
  String get toolsTabCheckHost => '全球综合检测';

  @override
  String get toolsTabHttp3Check => 'HTTP/3 检测';

  @override
  String get toolsTabTestIpv6 => 'IPv6 自检';

  @override
  String get toolsTabIpLeak => '泄露检测';

  @override
  String get toolsSectionLocal => '本地诊断';

  @override
  String get toolsSectionOnline => '在线检测';

  @override
  String get toolsCardTcpingDesc => '端口连通与延迟测速';

  @override
  String get toolsCardDnsDesc => '多解析器同屏对比与 DoH';

  @override
  String get toolsCardTlsDesc => '证书有效期与信任链';

  @override
  String get toolsCardLanDesc => '本机网卡、网关链路与设备扫描';

  @override
  String get toolsCardRdapDesc => '域名到期、IP 归属与 ASN 查询';

  @override
  String get toolsCardIpCoffeeDesc => '分流、纯净度与泄露检测';

  @override
  String get toolsCardTcpPingPeDesc => '全球多地 TCP 端口测通';

  @override
  String get toolsCardPingPeDesc => '全球多地 ICMP 与 MTR 测通';

  @override
  String get toolsCardItDogDesc => '中国多运营商多地延迟测试';

  @override
  String get toolsCardDnsCheckerDesc => '全球多地 DNS 解析生效查询';

  @override
  String get toolsCardCloudflareSpeedDesc => '出口上下行带宽与抖动测试';

  @override
  String get toolsCardBgpToolsDesc => 'IP 前缀、ASN 与上游路由查询';

  @override
  String get toolsCardCheckHostDesc => '全球多地 HTTP / Ping / TCP';

  @override
  String get toolsCardHttp3CheckDesc => 'HTTP/3 与 QUIC 支持检测';

  @override
  String get toolsCardTestIpv6Desc => '双栈连通性与延迟对比';

  @override
  String get toolsCardIpLeakDesc => 'DNS 与 WebRTC 泄露排查';

  @override
  String get toolsOpenTcpPingPeAction => '全球测通';

  @override
  String get toolsWebHomeTooltip => '回到工具首页';

  @override
  String get toolsInvalidHostPort => '请输入有效的主机地址和端口（1-65535）';

  @override
  String get toolsDomainRequired => '请输入要查询的域名';

  @override
  String get toolsInvalidDomainPort => '请输入有效域名与端口（1-65535）';

  @override
  String get toolsPickTargetTitle => '选择目标';

  @override
  String get toolsSshHostsGroup => 'SSH 主机';

  @override
  String get toolsSavedServicesGroup => '已配置服务';

  @override
  String toolsCopiedItem(String label) {
    return '已复制$label';
  }

  @override
  String get toolsPublicIpCardTitle => '当前出口网络信息';

  @override
  String get toolsPublicIpTapExpand => '当前出口 IP（点击展开详情）';

  @override
  String get toolsPublicIpTapCollapse => '当前出口 IP（点击收起）';

  @override
  String get toolsPublicIpLoading => '正在检测出口 IP…';

  @override
  String get toolsDeepCheckShort => '深度检测';

  @override
  String get toolsCopyPublicIpTooltip => '复制公网 IP';

  @override
  String get toolsPublicIpLabel => '出口 IP';

  @override
  String get toolsLocationLabel => '归属地';

  @override
  String get toolsIspLabel => '运营商';

  @override
  String get toolsQueryLatencyLabel => '查询耗时';

  @override
  String get toolsDataSourceLabel => '数据源';

  @override
  String get toolsTargetHostLabel => '目标域名或 IP';

  @override
  String get toolsPickTargetButton => '选择目标';

  @override
  String toolsCountTimes(int count) {
    return '$count 次';
  }

  @override
  String get toolsStartButton => '开始';

  @override
  String toolsTcpingSummaryTitle(String host, int port) {
    return '统计汇总（$host:$port）';
  }

  @override
  String get toolsSuccessRateLabel => '成功率';

  @override
  String toolsPacketLossSuffix(String percent) {
    return '（丢包 $percent%）';
  }

  @override
  String get toolsLatencyDistLabel => '延迟分布';

  @override
  String get toolsAllFailed => '全部失败';

  @override
  String toolsLatencyMinAvgMax(int min, String avg, int max) {
    return '最小 $min ms / 平均 $avg ms / 最大 $max ms';
  }

  @override
  String toolsTcpHandshakeSeq(int seq) {
    return '第 $seq 次 TCP 握手';
  }

  @override
  String get toolsFailed => '失败';

  @override
  String get toolsDnsDomainLabel => '查询域名';

  @override
  String get toolsAliDns => '阿里云 DoH';

  @override
  String get toolsDnspodDns => '腾讯 DoH';

  @override
  String get toolsDnsSelectResolver => '请至少选择一个 DNS 解析器';

  @override
  String get toolsDnsChipSystem => '系统 DNS';

  @override
  String get toolsDnsCompareConsistent => '各解析器结果完全一致';

  @override
  String get toolsDnsCompareDivergent => '检测到解析差异（注意缓存或分流）';

  @override
  String get toolsDnsCompareSingleSource => '单源查询结果';

  @override
  String toolsDnsCompareMeta(int succeeded, int total, String fastest, int ms) {
    return '成功 $succeeded/$total，最快 $fastest（$ms ms）';
  }

  @override
  String get toolsDnsDivergentBadge => '差异';

  @override
  String get toolsDnsUnsupportedType => '不支持';

  @override
  String get toolsDnsSystemOnlyHint => '系统 DNS 仅支持 A 与 AAAA 记录';

  @override
  String get toolsDnsSingleOnlyAction => '切回单源';

  @override
  String get toolsDnsSelectAllAction => '全选对比';

  @override
  String get toolsDnsCompareButton => '对比查询';

  @override
  String get toolsQueryButton => '查询';

  @override
  String get toolsDnsNoRecords => '未查询到对应解析记录';

  @override
  String get toolsCopyRecordTooltip => '复制记录值';

  @override
  String get toolsDnsResultLabel => '解析结果';

  @override
  String get toolsTlsDomainLabel => 'HTTPS 域名';

  @override
  String get toolsCheckCertButton => '检查证书';

  @override
  String get toolsCertExpired => '已过期';

  @override
  String toolsCertDaysRemaining(int days) {
    return '剩余 $days 天';
  }

  @override
  String get toolsTrustChainLabel => '信任链状态';

  @override
  String get toolsTrustedBySystem => '系统受信任';

  @override
  String get toolsUntrustedOrSelfSigned => '不受系统信任 / 自签名';

  @override
  String get toolsHandshakeLatencyLabel => '握手耗时';

  @override
  String get toolsValidFromLabel => '生效时间';

  @override
  String get toolsValidUntilLabel => '过期时间';

  @override
  String get toolsSubjectLabel => '主体';

  @override
  String get toolsIssuerLabel => '颁发机构';

  @override
  String get toolsSha1Label => 'SHA-1 指纹';

  @override
  String toolsPublicIpError(String error) {
    return '无法获取出口 IP 信息：$error';
  }

  @override
  String get toolsUnknownLocation => '未知地区';

  @override
  String get toolsUnknownIsp => '未知运营商';

  @override
  String toolsConnectTimeoutSec(int seconds) {
    return '连接超时 (${seconds}s)';
  }

  @override
  String get toolsInvalidDomain => '请输入有效域名';

  @override
  String get toolsSystemDefaultDns => '系统默认 DNS';

  @override
  String toolsDohHttpError(int statusCode) {
    return 'DoH 返回 HTTP $statusCode';
  }

  @override
  String get toolsNoTlsCert => '目标主机未返回 TLS 证书';

  @override
  String get toolsLanInvalidSubnet => '请输入有效的 IPv4 /24 网段（如 192.168.1）';

  @override
  String get toolsLanInvalidPorts => '请至少输入一个有效端口号（1-65535）';

  @override
  String get toolsLanTypeWifi => 'Wi-Fi';

  @override
  String get toolsLanTypeEthernet => '有线';

  @override
  String get toolsLanTypeCellular => '蜂窝';

  @override
  String get toolsLanTypeOther => '其他';

  @override
  String get toolsLanUseSubnet => '扫此网段';

  @override
  String get toolsLanSelfBadge => '本机';

  @override
  String toolsLanInterfacesSection(int count) {
    return '本机活跃网卡（$count）';
  }

  @override
  String get toolsLanShowLinkLocal => '含 fe80 链路本地';

  @override
  String get toolsLanNoInterfaces => '未检测到活跃网络接口';

  @override
  String get toolsLanScanSection => '局域网 /24 设备快查';

  @override
  String get toolsLanSubnetLabel => '目标网段前缀';

  @override
  String get toolsLanPortsLabel => '探测端口（逗号分隔）';

  @override
  String get toolsLanPresetCommon => '常用运维';

  @override
  String get toolsLanPresetWeb => 'Web 管理';

  @override
  String get toolsLanTcpProbeNote => '通过常见端口 TCP 握手探测，未开放目标端口的设备不会检出';

  @override
  String get toolsLanStartScan => '开始扫描';

  @override
  String toolsLanScanProgress(int scanned, int total, int found) {
    return '扫描中 $scanned/$total，已发现 $found 台设备';
  }

  @override
  String toolsLanScanStopped(int scanned, int total, int found) {
    return '已停止（$scanned/$total），已发现 $found 台设备';
  }

  @override
  String toolsLanScanFinished(int found) {
    return '扫描完成，共发现 $found 台开放目标端口的设备';
  }

  @override
  String toolsLanHijackedPortsNotice(String ports) {
    return '疑似被路由或代理劫持，已自动跳过端口：$ports';
  }

  @override
  String get toolsLanNoDevicesFound => '未在该网段发现开放目标端口的设备，可尝试更换网段或补充探测端口';

  @override
  String get toolsLanViewList => '列表视图';

  @override
  String get toolsLanViewTopology => '拓扑视图';

  @override
  String get toolsLanThisDevice => '本机设备';

  @override
  String toolsLanActiveInterfacesCount(int count) {
    return '$count 个活跃网卡';
  }

  @override
  String get toolsLanDefaultInterfaceBadge => '默认';

  @override
  String get toolsLanGatewayLabel => '网关';

  @override
  String get toolsLanSystemGatewayBadge => '默认网关';

  @override
  String get toolsLanInferredGatewayBadge => '推测网关';

  @override
  String get toolsLanSubnetHubLabel => '目标网段';

  @override
  String get toolsLanDnsLabel => 'DNS';

  @override
  String get toolsLanScanConfigTooltip => '扫描与端口设置';

  @override
  String get toolsLanScanConfigTitle => '局域网扫描设置';

  @override
  String get toolsLanResetViewTooltip => '重置视角';

  @override
  String toolsLanTopologyDevicesSummary(int count) {
    return '$count 台设备';
  }

  @override
  String get toolsLanRoleGateway => '路由器 / 网关';

  @override
  String get toolsLanRoleSelf => '本机';

  @override
  String get toolsLanRoleVirtualization => '虚拟化主机';

  @override
  String get toolsLanRoleNas => 'NAS / 存储';

  @override
  String get toolsLanRoleSsh => 'SSH 服务器';

  @override
  String get toolsLanRoleWeb => 'Web 服务';

  @override
  String get toolsLanRoleHost => '网络设备';

  @override
  String get toolsLanNoOpenPortsHint => '该网关未检测到开放的目标端口';

  @override
  String toolsLanOtherInterfacesTitle(int count) {
    return '其他网卡（+$count）';
  }

  @override
  String get toolsLanRoleRemoteDesktop => '远程桌面';

  @override
  String toolsLanSelectedPortsLabel(int count) {
    return '探测端口（$count）';
  }

  @override
  String get toolsLanQuickPortsCatalog => '常用端口';

  @override
  String get toolsLanClearPorts => '清空';

  @override
  String get toolsLanPresetRemote => '远程连接';

  @override
  String get toolsLanPresetStorageMedia => '存储与媒体';

  @override
  String get toolsLanEmptyPortsHint => '暂未选择端口，可点选预设、常用端口，或在下方手动添加';

  @override
  String get toolsLanAddPortHint => '输入端口号（如 9090）';

  @override
  String get toolsLanAddPortButton => '添加';

  @override
  String get toolsLanTopologyScanSlotTitle => '扫描局域网';

  @override
  String get toolsLanTopologyScanSlotSubtitle => '点击发现同网段设备';

  @override
  String toolsLanMoreNicsBadge(int count) {
    return '+$count 网卡';
  }

  @override
  String get toolsLanUpstreamGatewayBadge => '上级网关';

  @override
  String get toolsLanCgnatGatewayBadge => '运营商 NAT';

  @override
  String toolsLanHopNumber(int hop) {
    return '第 $hop 跳';
  }

  @override
  String get toolsLanCgnatNote => '运营商级 NAT（100.64.0.0/10）出口，仅作链路参考';

  @override
  String get toolsLanUpstreamNoOpenPorts => '未检测到开放的常见 Web / SSH 管理端口';

  @override
  String get toolsRdapInvalidTarget => '请输入有效的域名、IP 地址或 AS 编号';

  @override
  String toolsRdapNotFound(String target) {
    return '未查询到「$target」的 RDAP 注册记录';
  }

  @override
  String toolsRdapHttpError(int statusCode) {
    return 'RDAP 服务返回 HTTP $statusCode';
  }

  @override
  String toolsRdapTimeout(String target) {
    return '查询「$target」超时，请检查网络连接后重试';
  }

  @override
  String get toolsRdapTypeDomain => '域名';

  @override
  String get toolsRdapInputLabel => '域名、IP 或 AS 编号';

  @override
  String get toolsRdapInputHint => '自动识别域名、IPv4/IPv6 与 ASN，子域名未命中时自动回退查根域';

  @override
  String toolsRdapFallbackApexNote(String domain) {
    return '子域名未直接命中 RDAP，已自动回退查询根域：$domain';
  }

  @override
  String get toolsRdapRegistrarLabel => '注册商';

  @override
  String get toolsRdapOrgLabel => '归属组织';

  @override
  String get toolsRdapCountryLabel => '国家/地区';

  @override
  String get toolsRdapIpRangeLabel => 'IP 范围';

  @override
  String get toolsRdapRegisteredLabel => '注册时间';

  @override
  String get toolsRdapUpdatedLabel => '最近更新';

  @override
  String get toolsRdapExpiresLabel => '过期时间';

  @override
  String get toolsRdapDnssecSigned => '已签名 (Signed)';

  @override
  String get toolsRdapDnssecUnsigned => '未签名 (Unsigned)';

  @override
  String get toolsRdapNameserversLabel => '权威名称服务器 (NS)';

  @override
  String get toolsRdapStatusLabel => '注册状态';

  @override
  String get toolsRdapRawJsonTitle => '原始 RDAP JSON';

  @override
  String get toolsWhoisRawTextTitle => '原始 WHOIS 报文';

  @override
  String get terminalConnecting => '正在连接…';

  @override
  String get terminalConnected => '已连接';

  @override
  String get terminalDisconnected => '会话已断开';

  @override
  String get terminalLeaveDialogTitle => '离开终端';

  @override
  String terminalLeaveDialogMessage(String host) {
    return '确定要断开「$host」的 SSH 连接并返回终端首页吗？也可选择保持连接在后台运行。';
  }

  @override
  String get terminalLeaveKeepBackground => '后台保持';

  @override
  String get terminalLeaveDisconnect => '断开连接';

  @override
  String get terminalConnectFailed => '连接失败';

  @override
  String get terminalReconnecting => '正在重新连接…';

  @override
  String get terminalBgDisconnectedStatus => '后台切回检测到连接已断开';

  @override
  String get terminalBgDisconnectedLine => '[Pi Cloud] 检测到连接已在后台中断，请点击重新连接';

  @override
  String get terminalReconnectingLine => '[Pi Cloud] 正在重新连接…';

  @override
  String terminalConnectingLine(String target) {
    return '[Pi Cloud] 正在连接 $target…';
  }

  @override
  String get terminalMissingPrivateKey => '未找到已保存的 SSH 私钥，请先在主机编辑页配置';

  @override
  String terminalFirstConnectFingerprint(String keyType, String fingerprint) {
    return '[Pi Cloud] 首次连接，已记录主机指纹（$keyType $fingerprint）';
  }

  @override
  String get terminalSessionClosedLine => '[Pi Cloud] SSH 会话已关闭';

  @override
  String terminalConnectFailedLine(String error) {
    return '[Pi Cloud] 连接失败：$error';
  }

  @override
  String get terminalSessionNotConnected => 'SSH 会话尚未连接或已断开';

  @override
  String get terminalSessionChanged => 'SSH 会话已变更或断开';

  @override
  String get terminalDeleteHostTitle => '删除 SSH 主机';

  @override
  String terminalDeleteHostContent(String name) {
    return '确定删除「$name」及其保存的登录凭据吗？';
  }

  @override
  String get terminalSearchOutputTitle => '搜索终端输出';

  @override
  String terminalSearchMatches(int count) {
    return '匹配 $count 行';
  }

  @override
  String get terminalSearchHint => '输入关键字过滤缓冲输出…';

  @override
  String get terminalSearchNoMatch => '未找到匹配的输出行';

  @override
  String get terminalCopyLineTooltip => '复制该行';

  @override
  String get terminalLineCopied => '已复制该行输出';

  @override
  String get terminalNoOutputYet => '当前终端尚无输出内容';

  @override
  String get terminalCopyAllOutputTitle => '复制全部输出到剪贴板';

  @override
  String terminalLineCount(int count) {
    return '共 $count 行';
  }

  @override
  String get terminalExportLogTitle => '保存为日志文件';

  @override
  String terminalExportLogSub(String host) {
    return '$host 终端缓冲记录';
  }

  @override
  String terminalCopiedLogLines(int count) {
    return '已复制 $count 行终端日志';
  }

  @override
  String terminalExportShareText(String host) {
    return 'Pi Cloud SSH 会话日志（$host）';
  }

  @override
  String terminalExportLogFailed(String error) {
    return '导出会话日志失败：$error';
  }

  @override
  String get terminalThemeSheetTitle => '终端配色方案';

  @override
  String get terminalTunnelsTooltip => '本地端口转发';

  @override
  String get terminalSessionsTooltip => '切换活跃会话';

  @override
  String get terminalAddHostButton => '添加主机';

  @override
  String terminalLoadHostsFailed(String error) {
    return '加载 SSH 主机列表失败：$error';
  }

  @override
  String get terminalEmptyTitle => '还没有配置 SSH 主机';

  @override
  String get terminalEmptySubtitle => '粘贴配置 JSON 导入 SSH 主机，或手动添加';

  @override
  String get terminalAddSshHost => '添加 SSH 主机';

  @override
  String terminalActiveBgSessions(int count) {
    return '有 $count 个后台活跃会话';
  }

  @override
  String get terminalActiveBgSessionsSub => '点击回到当前终端或切换会话';

  @override
  String get terminalFingerprintCleared => '已清除已信任主机指纹';

  @override
  String get terminalHostList => '主机列表';

  @override
  String get terminalReconnect => '重新连接';

  @override
  String terminalSessionsSheetTitle(int count) {
    return '活跃 SSH 会话（$count）';
  }

  @override
  String get terminalDisconnectAll => '全部断开';

  @override
  String get terminalDisconnectCloseTooltip => '断开并关闭';

  @override
  String get terminalTopSftpTooltip => 'SFTP 文件';

  @override
  String get terminalTopSnippetsTooltip => '常用指令';

  @override
  String get terminalTopFullscreenTooltip => '全屏';

  @override
  String get terminalTopSessionsTooltip => '会话管理';

  @override
  String get terminalTopMoreTooltip => '更多操作';

  @override
  String get terminalMenuBackToHosts => '返回主机列表';

  @override
  String get terminalMenuRemoteOps => '容器与服务';

  @override
  String get terminalMenuFontIncrease => '放大字号';

  @override
  String get terminalMenuFontDecrease => '缩小字号';

  @override
  String get terminalMenuClearScreen => '清屏';

  @override
  String get terminalMenuExportLog => '复制 / 导出会话日志';

  @override
  String get terminalMenuDisconnectCurrent => '断开当前会话';

  @override
  String get terminalMenuDisconnectAll => '断开全部会话';

  @override
  String get terminalThemeObsidian => '深邃黑';

  @override
  String get terminalThemeSlateBlue => '极光蓝灰';

  @override
  String get terminalThemeDeepOcean => '深海青';

  @override
  String get terminalThemeWarmEarth => '复古暖暗';

  @override
  String get terminalThemeCleanLight => '清爽浅色';

  @override
  String get snippetPresetDockerPs => 'Docker 容器状态';

  @override
  String get snippetPresetDockerLogs => '查看容器日志（模板）';

  @override
  String get snippetPresetDockerLogsCmd =>
      'docker logs --tail {{行数:100}} {{容器名}}';

  @override
  String get snippetPresetSystemdLogs => '查看服务日志（模板）';

  @override
  String get snippetPresetSystemdLogsCmd =>
      'journalctl -u {{服务名:nginx}} -n {{行数:50}} --no-pager';

  @override
  String get snippetPresetDisk => '磁盘占用';

  @override
  String get snippetPresetMemory => '内存与负载';

  @override
  String get snippetPresetPorts => '监听端口';

  @override
  String get snippetPresetJournal => '最近系统日志';

  @override
  String get snippetPresetNginxTest => '校验 Nginx 配置';

  @override
  String get snippetsTitle => '常用指令';

  @override
  String get snippetsAddButton => '新增指令';

  @override
  String snippetsLoadFailed(String error) {
    return '加载常用指令失败：$error';
  }

  @override
  String get snippetsEmpty => '暂无常用指令，点击右上角新增';

  @override
  String get snippetsTemplateBadge => '模板';

  @override
  String get snippetsAutoExecuteLabel => '直接执行';

  @override
  String get snippetsFillOnlyLabel => '仅填充';

  @override
  String get snippetsDeleteTooltip => '删除指令';

  @override
  String get snippetsNewTitle => '新增常用指令';

  @override
  String get snippetsNameLabel => '指令名称';

  @override
  String get snippetsNameHint => '如：查看 Nginx 日志';

  @override
  String get snippetsNameRequired => '请输入标题';

  @override
  String get snippetsCommandLabel => '指令内容';

  @override
  String get snippetsCommandHint => 'docker logs --tail {{行数:100}} {{容器名}}';

  @override
  String get snippetsCommandHelper => '支持 {{变量名}} 或 {{变量名:默认值}} 模板占位符';

  @override
  String get snippetsCommandRequired => '请输入指令内容';

  @override
  String get snippetsAutoExecuteSwitch => '点击后自动回车执行';

  @override
  String get snippetsSaveButton => '保存指令';

  @override
  String snippetsDefaultHint(String value) {
    return '默认：$value';
  }

  @override
  String snippetsInputParamHint(String name) {
    return '请输入 $name';
  }

  @override
  String snippetsInputParamRequired(String name) {
    return '请填写「$name」';
  }

  @override
  String get snippetsCommandPreview => '命令预览';

  @override
  String get snippetsAutoSendSwitch => '发送后自动回车执行';

  @override
  String get snippetsRunNow => '立即执行';

  @override
  String get snippetsInsertToTerminal => '填入终端';

  @override
  String get sshHostFingerprintChangedTitle => '主机指纹已变更';

  @override
  String sshHostFingerprintChangedDesc(String name, String host, int port) {
    return '目标主机「$name」（$host:$port）返回的 SSH 公钥指纹与之前记录不一致。若非重装系统或更换密钥，可能存在中间人攻击风险。';
  }

  @override
  String sshHostKeyType(String keyType) {
    return '密钥类型：$keyType';
  }

  @override
  String get sshHostPreviousFingerprint => '历史指纹：';

  @override
  String get sshHostReceivedFingerprint => '本次收到：';

  @override
  String get sshHostAbortConnection => '中止连接';

  @override
  String get sshHostTrustNewFingerprint => '信任新指纹并继续';

  @override
  String get sshHostAuthKeyBadge => '私钥';

  @override
  String get sshHostAuthPasswordBadge => '密码';

  @override
  String get sshHostOpsTooltip => '容器与服务';

  @override
  String get sshHostSftpTooltip => '打开 SFTP 文件';

  @override
  String get sshHostMenuEdit => '编辑主机';

  @override
  String get sshHostMenuConnect => '连接终端';

  @override
  String get sshHostMenuSftp => '打开 SFTP 文件';

  @override
  String get sshHostMenuOps => '容器与服务';

  @override
  String get sshHostMenuTunnels => '本地端口转发';

  @override
  String get sshHostMenuResetFingerprint => '重置已信任指纹';

  @override
  String get sshHostMenuDelete => '删除主机';

  @override
  String sshHostReadKeyFileFailed(String error) {
    return '读取私钥文件失败：$error';
  }

  @override
  String sshHostKeyParseFailed(String error) {
    return '私钥解析失败：$error';
  }

  @override
  String get sshHostEditTitle => '编辑 SSH 主机';

  @override
  String get sshHostAddTitle => '添加 SSH 主机';

  @override
  String get sshHostQuickFillCategory => '从已有分类带入';

  @override
  String get sshHostAliasLabel => '主机别名';

  @override
  String get sshHostAliasHint => '如：Web 服务器 01';

  @override
  String get sshHostAliasRequired => '请输入主机别名';

  @override
  String get sshHostAliasDuplicate => '主机别名已存在';

  @override
  String get sshHostBadgeLabel => '徽章';

  @override
  String get sshHostBadgeHint => 'WEB';

  @override
  String get sshHostAddressLabel => '主机地址（IP 或域名）';

  @override
  String get sshHostAddressHint => '如：1.2.3.4 或 example.com';

  @override
  String get sshHostAddressRequired => '请输入主机地址';

  @override
  String get sshHostUsernameRequired => '请输入 SSH 用户名';

  @override
  String get sshHostAuthMethodLabel => '认证方式';

  @override
  String get sshHostAuthPassword => '密码登录';

  @override
  String get sshHostAuthPrivateKey => 'SSH 私钥';

  @override
  String get sshHostPasswordEditLabel => '登录密码（留空保持不变）';

  @override
  String get sshHostPasswordLabel => '登录密码';

  @override
  String get sshHostSecretHelper => '加密存于本机安全存储，默认不随配置导出';

  @override
  String get sshHostPasswordRequired => '请输入登录密码';

  @override
  String get sshHostKeyEditLabel => 'SSH 私钥 PEM（已保存，留空保持不变）';

  @override
  String get sshHostKeyLabel => 'SSH 私钥 PEM';

  @override
  String get sshHostImportFromFile => '从文件导入';

  @override
  String get sshHostKeyHelper =>
      '支持 OpenSSH / RSA / Ed25519 / ECDSA，加密存于本机安全存储';

  @override
  String get sshHostKeyRequired => '请粘贴或从文件导入 SSH 私钥';

  @override
  String get sshHostKeyIncomplete => '私钥格式不完整，需包含 BEGIN ... PRIVATE KEY';

  @override
  String get sshHostKeyUnencryptedHint => '检测到该私钥未加密，无需填写私钥保护口令（留空即可）';

  @override
  String get sshHostKeyEncryptedSavedHint => '检测到私钥已加密（已存口令，如需修改请重新填写）';

  @override
  String get sshHostKeyEncryptedRequiredHint => '检测到该私钥已加密，必须填写私钥保护口令才能解密登录';

  @override
  String get sshHostPassphraseRequiredLabel => '私钥保护口令（必填）';

  @override
  String get sshHostPassphraseOptionalLabel => '私钥保护口令（无口令可留空）';

  @override
  String get sshHostPassphraseRequired => '该私钥已加密，请输入私钥保护口令';

  @override
  String get sshHostNoteHint => '如：主机用途、运维注意事项';

  @override
  String get sshHostColorLabel => '标识色';

  @override
  String get sshHostValidatingKey => '正在校验私钥…';

  @override
  String get sshHostSaveButton => '保存主机';

  @override
  String sshKeyPkcs8Unsupported(String pemType) {
    return '当前私钥为 PKCS#8 格式（$pemType），暂不支持直接解析；请在电脑执行 ssh-keygen -p -o -f <密钥文件> 转为 OpenSSH 格式后导入。';
  }

  @override
  String sshKeyLegacyCipherUnsupported(String cipher) {
    return '当前私钥使用了旧版加密算法（$cipher），暂不支持解密；请执行 ssh-keygen -p -o -f <密钥文件> 转为 OpenSSH 格式后导入。';
  }

  @override
  String sshKeyPemUnsupported(String pemType) {
    return '暂不支持「$pemType」格式的私钥，请使用 OpenSSH / RSA / ECDSA / Ed25519 私钥。';
  }

  @override
  String get sshKeyEmpty => 'SSH 私钥内容为空';

  @override
  String get sshKeyPassphraseNeeded => '该私钥已加密，请输入私钥保护口令';

  @override
  String get sshKeyPassphraseWrong => '私钥保护口令错误，请核对大小写与空格后重试';

  @override
  String sshKeyAlgorithmUnsupported(String detail) {
    return '不支持该私钥算法或加密方式（$detail），请执行 ssh-keygen -p -o -f <密钥文件> 转为 OpenSSH 格式。';
  }

  @override
  String get sshKeyDecryptFailed => '私钥解密失败，请核对私钥保护口令或确认密钥文件完整';

  @override
  String get sshKeyFormatInvalid => '私钥格式无效或文件已损坏，请检查 BEGIN/END 区块是否完整';

  @override
  String get sftpReadingDir => '正在读取目录…';

  @override
  String sftpBookmarkRemoved(String path) {
    return '已移除书签 $path';
  }

  @override
  String sftpBookmarkAdded(String path) {
    return '已添加目录书签 $path';
  }

  @override
  String get sftpBookmarksTitle => '目录书签';

  @override
  String get sftpJumpPathTitle => '跳转到指定路径';

  @override
  String get sftpJumpPathLabel => '远程绝对路径';

  @override
  String get sftpInputPathButton => '输入路径';

  @override
  String get sftpBookmarksEmpty => '暂无目录书签，点击路径栏星标添加';

  @override
  String get sftpRemoveBookmarkTooltip => '移除书签';

  @override
  String sftpConnectingTarget(String target) {
    return '正在连接 $target…';
  }

  @override
  String get sftpOpeningDir => '正在打开 SFTP 目录…';

  @override
  String get sftpDisconnectedHint => 'SSH 会话已断开，请返回终端重连';

  @override
  String sftpConnectInitFailed(String error) {
    return '连接或初始化 SFTP 失败：$error';
  }

  @override
  String sftpReadDirFailed(String error) {
    return '读取目录失败：$error';
  }

  @override
  String sftpPickFileFailed(String error) {
    return '选择文件失败：$error';
  }

  @override
  String sftpUploading(String name) {
    return '正在上传 $name…';
  }

  @override
  String sftpUploaded(String name) {
    return '已上传 $name';
  }

  @override
  String sftpUploadFailed(String error) {
    return '上传失败：$error';
  }

  @override
  String sftpDownloading(String name) {
    return '正在下载 $name…';
  }

  @override
  String get sftpFileTooLargeToEdit => '文件超过 512 KB，请直接下载后查看';

  @override
  String sftpReadingFile(String name) {
    return '正在读取 $name…';
  }

  @override
  String sftpReadFileFailed(String error) {
    return '读取文件失败：$error';
  }

  @override
  String get sftpNewFolderTitle => '新建文件夹';

  @override
  String get sftpFolderNameLabel => '文件夹名称';

  @override
  String sftpCreateFolderFailed(String error) {
    return '创建文件夹失败：$error';
  }

  @override
  String get sftpRenameTitle => '重命名';

  @override
  String get sftpNewNameLabel => '新名称';

  @override
  String sftpRenameFailed(String error) {
    return '重命名失败：$error';
  }

  @override
  String sftpPathCopied(String path) {
    return '已复制路径：$path';
  }

  @override
  String sftpChmodUpdated(String name, String octal) {
    return '已将 $name 权限修改为 $octal';
  }

  @override
  String sftpChmodFailed(String error) {
    return '修改权限失败：$error';
  }

  @override
  String get sftpDeleteDirTitle => '递归删除目录';

  @override
  String get sftpDeleteFileTitle => '删除文件';

  @override
  String sftpDeleteDirContent(String name) {
    return '确定删除目录「$name」及其下全部子文件与子目录吗？此操作不可撤销。';
  }

  @override
  String sftpDeleteFileContent(String name) {
    return '确定删除远程文件「$name」吗？此操作不可撤销。';
  }

  @override
  String get sftpConfirmDelete => '确认删除';

  @override
  String sftpDeleting(String name) {
    return '正在删除 $name…';
  }

  @override
  String sftpDeletedCount(String name, int count) {
    return '已删除 $name（共移除 $count 项）';
  }

  @override
  String sftpDeleteFailed(String error) {
    return '删除失败：$error';
  }

  @override
  String get sftpUploadTooltip => '上传文件到当前目录';

  @override
  String get sftpHideDotfiles => '隐藏点文件';

  @override
  String get sftpShowHiddenFiles => '显示隐藏文件';

  @override
  String get sftpJumpRoot => '跳转到根目录 /';

  @override
  String get sftpRefreshDir => '刷新目录';

  @override
  String get sftpParentDirTooltip => '返回上级目录';

  @override
  String get sftpUnbookmarkCurrent => '移除当前目录书签';

  @override
  String get sftpBookmarkCurrent => '添加当前目录书签';

  @override
  String get sftpBookmarksTooltip => '目录书签';

  @override
  String get sftpCopyCurrentPathTooltip => '复制当前路径';

  @override
  String get sftpEmptyDir => '当前目录为空';

  @override
  String get sftpMenuViewEdit => '查看 / 编辑文本';

  @override
  String get sftpMenuDownloadExport => '下载到本地';

  @override
  String get sftpMenuCopyPath => '复制绝对路径';

  @override
  String get sftpMenuChmod => '修改权限 (chmod)';

  @override
  String sftpDownloadShareText(String fileName) {
    return 'Pi Cloud SFTP 下载：$fileName';
  }

  @override
  String get sftpForbidDeleteRoot => '禁止删除根目录';

  @override
  String get sftpChmodRead => '读';

  @override
  String get sftpChmodWrite => '写';

  @override
  String get sftpChmodExec => '执行';

  @override
  String sftpChmodTitle(String name) {
    return '修改权限：$name';
  }

  @override
  String get sftpChmodOctalLabel => '八进制权限（如 644 / 755）';

  @override
  String get sftpChmodOwner => '所有者';

  @override
  String get sftpChmodGroup => '用户组';

  @override
  String get sftpChmodOthers => '其他人';

  @override
  String get sftpChmodApply => '应用权限';

  @override
  String get sftpEditorNoMatch => '未找到匹配内容';

  @override
  String get sftpEditorNoReplaceMatch => '未找到可替换内容';

  @override
  String sftpEditorReplacedCount(int count) {
    return '已替换 $count 处';
  }

  @override
  String sftpEditorSavedWithBak(String name) {
    return '已保存并备份 $name.bak';
  }

  @override
  String sftpEditorSaved(String name) {
    return '已保存 $name';
  }

  @override
  String sftpEditorSaveFailed(String error) {
    return '保存失败：$error';
  }

  @override
  String get sftpEditorDiscardTitle => '放弃未保存的修改？';

  @override
  String sftpEditorDiscardContent(String name) {
    return '「$name」还有未保存的更改，离开后将丢失。';
  }

  @override
  String get sftpEditorContinueEditing => '继续编辑';

  @override
  String get sftpEditorDiscardButton => '放弃更改';

  @override
  String get sftpEditorCollapseFind => '收起查找';

  @override
  String get sftpEditorFindReplace => '查找/替换';

  @override
  String sftpEditorModeLines(int count) {
    return '编辑模式（共 $count 行）';
  }

  @override
  String get sftpEditorBackupSwitch => '保存前生成 .bak 备份';

  @override
  String get sftpEditorFindHint => '查找内容…';

  @override
  String get sftpEditorReplaceHint => '替换为…';

  @override
  String get sftpEditorReplaceAll => '全部替换';

  @override
  String get sftpEditorEmptyHint => '文件内容为空…';

  @override
  String get tunnelNeedHostFirst => '请先添加一个 SSH 主机';

  @override
  String get tunnelHostMissing => '关联的 SSH 主机已不存在';

  @override
  String tunnelSshNotReady(String status) {
    return 'SSH 连接未就绪：$status';
  }

  @override
  String get tunnelDeleteTitle => '删除端口转发规则';

  @override
  String tunnelDeleteContent(String name, String mapping) {
    return '确定删除「$name」（$mapping）吗？';
  }

  @override
  String tunnelTabTitle(String name) {
    return '隧道 - $name';
  }

  @override
  String tunnelPageHostTitle(String host) {
    return '端口转发 - $host';
  }

  @override
  String get tunnelPageTitle => 'SSH 本地端口转发';

  @override
  String get tunnelStopAllTooltip => '停止全部隧道';

  @override
  String get tunnelNewRuleButton => '新建转发规则';

  @override
  String get tunnelEmptyTitle => '暂无端口转发规则';

  @override
  String get tunnelEmptyDesc => '将服务器上仅监听 127.0.0.1 的管理面板映射到本机端口，可在工作台直接访问';

  @override
  String get tunnelUnknownHost => '未知主机';

  @override
  String tunnelRunningStats(int active, String bytes) {
    return '运行中，活跃连接 $active，已转发 $bytes';
  }

  @override
  String get tunnelOpenInWorkbench => '工作台打开';

  @override
  String tunnelCopiedUrl(String url) {
    return '已复制 $url';
  }

  @override
  String get tunnelCopyUrl => '复制地址';

  @override
  String get tunnelNewSheetTitle => '新建本地端口转发';

  @override
  String get tunnelEditSheetTitle => '编辑端口转发规则';

  @override
  String get tunnelHostField => '关联 SSH 主机';

  @override
  String get tunnelNameLabel => '规则名称';

  @override
  String get tunnelNameHint => '如：内网管理后台 / Grafana';

  @override
  String get tunnelNameRequired => '请输入规则名称';

  @override
  String get tunnelLocalPortLabel => '本机端口';

  @override
  String get tunnelLocalPortRangeError => '需 1024-65535';

  @override
  String get tunnelSchemeLabel => '打开协议';

  @override
  String get tunnelRemoteHostLabel => '远端目标主机';

  @override
  String get tunnelRemoteHostRequired => '请输入远端主机';

  @override
  String get tunnelRemotePortLabel => '远端端口';

  @override
  String get tunnelSaveRuleButton => '保存规则';

  @override
  String get tunnelStartNeedSsh => 'SSH 会话未连接，无法开启端口转发';

  @override
  String tunnelLocalListenError(String error) {
    return '本地监听异常：$error';
  }

  @override
  String tunnelBindLocalPortFailed(int port, String error) {
    return '绑定本地端口 $port 失败：$error';
  }

  @override
  String get tunnelStoppedByDisconnect => 'SSH 会话已断开，隧道已停止';

  @override
  String opsExitCode(int code) {
    return '命令退出码 $code';
  }

  @override
  String opsConnectHostFailed(String error) {
    return '连接主机失败：$error';
  }

  @override
  String get opsStopContainerTitle => '停止容器';

  @override
  String get opsRestartContainerTitle => '重启容器';

  @override
  String opsContainerActionConfirm(String name, String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'stop': '确定停止容器「$name」吗？',
      'restart': '确定重启容器「$name」吗？',
      'other': '确定对容器「$name」执行 $action 吗？',
    });
    return '$_temp0';
  }

  @override
  String opsActionExecuted(String name, String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'start': '已启动「$name」',
      'stop': '已停止「$name」',
      'restart': '已重启「$name」',
      'reload': '已重载「$name」',
      'other': '已对「$name」执行 $action',
    });
    return '$_temp0';
  }

  @override
  String opsActionFailed(String error) {
    return '操作失败：$error';
  }

  @override
  String opsContainerLogsTitle(String name) {
    return '容器日志：$name';
  }

  @override
  String get opsStopServiceTitle => '停止服务';

  @override
  String get opsRestartServiceTitle => '重启服务';

  @override
  String opsServiceActionConfirm(String name, String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'stop': '确定停止 Systemd 服务「$name」吗？',
      'restart': '确定重启 Systemd 服务「$name」吗？',
      'other': '确定对 Systemd 服务「$name」执行 $action 吗？',
    });
    return '$_temp0';
  }

  @override
  String opsExecFailed(String error) {
    return '执行失败：$error';
  }

  @override
  String opsServiceLogsTitle(String name) {
    return '服务日志：$name';
  }

  @override
  String get opsAddTrackedUnitTitle => '添加关注的 Systemd 服务';

  @override
  String get opsUnitNameHint => '输入服务名（如 nginx / caddy）';

  @override
  String get opsScanAllUnits => '扫描主机全部服务';

  @override
  String get opsFilterScanHint => '过滤扫描结果…';

  @override
  String get opsSearchContainerHint => '搜索容器名称或镜像…';

  @override
  String get opsFetchCpuMem => '拉取 CPU/内存';

  @override
  String get opsFetchContainersFailed => '拉取容器失败';

  @override
  String get opsDockerSudoHint =>
      '提示：若当前登录用户无 Docker 权限，可切换右上角「sudo」或将用户加入 docker 组';

  @override
  String get opsNoMatchingContainers => '未找到匹配的 Docker 容器';

  @override
  String opsContainerPorts(String ports) {
    return '端口：$ports';
  }

  @override
  String opsContainerStats(String cpu, String mem) {
    return 'CPU $cpu  内存 $mem';
  }

  @override
  String opsTrackedUnitsHeader(int count) {
    return '关注服务（$count）';
  }

  @override
  String get opsAddScanUnitsButton => '添加 / 扫描服务';

  @override
  String opsFetchSystemdFailed(String error) {
    return '拉取 Systemd 状态失败：$error';
  }

  @override
  String get opsNoTrackedUnits => '暂无关注的 Systemd 服务，点击右上角添加';

  @override
  String get opsRemoveTrackedTooltip => '移出关注列表';

  @override
  String opsUnitAutoStart(String state) {
    return '自启：$state';
  }

  @override
  String opsUnitMemorySuffix(String size) {
    return '，内存 $size';
  }

  @override
  String opsPageTitle(String host) {
    return '容器与服务 - $host';
  }

  @override
  String get opsTabDocker => 'Docker';

  @override
  String get opsTabSystemd => 'Systemd';

  @override
  String get opsTabSchedules => '定时任务';

  @override
  String get opsTabSystem => '系统';

  @override
  String get opsRetryConnect => '重试连接';

  @override
  String opsStreamStartFailed(String error) {
    return '开启实时日志失败：$error';
  }

  @override
  String get opsStopStreamTooltip => '停止实时跟踪';

  @override
  String get opsStartStreamTooltip => '开启实时流式日志';

  @override
  String get opsCopyCurrentLogsTooltip => '复制当前日志';

  @override
  String opsCopiedLogLines(int count) {
    return '已复制 $count 行日志';
  }

  @override
  String get opsRefreshSnapshotTooltip => '刷新快照';

  @override
  String get opsFilterLogsHint => '关键词过滤日志…';

  @override
  String opsTailLines(int count) {
    return '$count 行';
  }

  @override
  String get opsNoLogOutput => '暂无日志输出';

  @override
  String get opsLogJumpToBottom => '回到底部';

  @override
  String get opsSystemLoading => '正在采集系统信息…';

  @override
  String opsSystemOverviewFailed(String error) {
    return '采集系统概览失败：$error';
  }

  @override
  String opsSystemUptimeDaysHours(int days, int hours) {
    return '$days天$hours小时';
  }

  @override
  String opsSystemUptimeHoursMinutes(int hours, int minutes) {
    return '$hours小时$minutes分';
  }

  @override
  String opsSystemUptimeMinutes(int minutes) {
    return '$minutes分钟';
  }

  @override
  String opsSystemUptimeLabel(String uptime) {
    return '运行 $uptime';
  }

  @override
  String opsSystemLoadLabel(String load1, String load5, String load15) {
    return '负载 $load1 / $load5 / $load15';
  }

  @override
  String get opsSystemMemoryLabel => '内存';

  @override
  String get opsSystemSwapLabel => 'Swap';

  @override
  String opsSystemSectionDisks(int count) {
    return '磁盘 ($count)';
  }

  @override
  String opsSystemSectionPorts(int count) {
    return '端口 ($count)';
  }

  @override
  String opsSystemSectionProcesses(int count) {
    return '进程 ($count)';
  }

  @override
  String opsSystemShowVirtualMounts(int count) {
    return '显示虚拟挂载 ($count)';
  }

  @override
  String opsSystemDisksFailed(String error) {
    return '读取磁盘占用失败：$error';
  }

  @override
  String get opsSystemNoDisks => '未检测到磁盘挂载信息';

  @override
  String opsSystemDiskAvail(String size) {
    return '可用 $size';
  }

  @override
  String get opsSystemOpenInSftp => 'SFTP 打开';

  @override
  String get opsSystemScanTopDirs => '扫大目录';

  @override
  String get opsSystemRescanTopDirs => '重扫目录';

  @override
  String get opsSystemNoSubdirs => '该挂载点下暂无可统计子目录';

  @override
  String get opsSystemSearchPortsHint => '搜索端口号、监听地址或进程…';

  @override
  String get opsSystemOnlyPublicPorts => '仅公开监听';

  @override
  String get opsSystemPortsSudoHint => '提示：开启右上角 sudo 可完整查看进程名';

  @override
  String opsSystemPortsFailed(String error) {
    return '读取监听端口失败：$error';
  }

  @override
  String get opsSystemNoMatchingPorts => '未找到匹配的监听端口';

  @override
  String opsSystemPortCopied(String endpoint) {
    return '已复制地址 $endpoint';
  }

  @override
  String get opsSystemPortPublicBadge => '公开';

  @override
  String get opsSystemPortLocalBadge => '本机';

  @override
  String get opsSystemSearchProcessesHint => '搜索进程名、PID、用户或命令…';

  @override
  String get opsSystemSortByCpu => '按 CPU';

  @override
  String get opsSystemSortByMemory => '按内存';

  @override
  String opsSystemShowingProcesses(int shown, int total) {
    return '显示 $shown/$total';
  }

  @override
  String opsSystemProcessesFailed(String error) {
    return '读取进程列表失败：$error';
  }

  @override
  String get opsSystemNoMatchingProcesses => '未找到匹配的运行进程';

  @override
  String get opsSystemCopyCommand => '复制命令';

  @override
  String get opsSystemCommandCopied => '已复制完整命令行';

  @override
  String get opsSystemTerminateTitle => '终止进程';

  @override
  String get opsSystemForceKillTitle => '强制结束进程';

  @override
  String get opsSystemTerminateButton => '终止 (TERM)';

  @override
  String get opsSystemForceKillButton => '强制结束 (KILL)';

  @override
  String opsSystemKillConfirm(String name, int pid, String signal) {
    return '确定向进程「$name」（PID $pid）发送 $signal 信号吗？';
  }

  @override
  String opsSystemKillSent(int pid, String signal) {
    return '已向 PID $pid 发送 $signal';
  }

  @override
  String get opsScheduleLoading => '正在采集定时任务…';

  @override
  String get opsScheduleSearchHint => '搜索定时器、服务名、命令或来源…';

  @override
  String opsScheduleSystemdCount(int count) {
    return 'Systemd ($count)';
  }

  @override
  String opsScheduleCronCount(int count) {
    return 'Cron ($count)';
  }

  @override
  String get opsScheduleSudoHint => '提示：开启右上角 sudo 可读取 root 用户的 crontab';

  @override
  String opsScheduleFetchFailed(String error) {
    return '读取定时任务失败：$error';
  }

  @override
  String opsScheduleSystemdHeader(int count) {
    return 'Systemd Timers（$count）';
  }

  @override
  String get opsScheduleSystemdUnavailable =>
      '当前主机未检测到 systemctl，跳过 Systemd Timers';

  @override
  String get opsScheduleNoTimers => '暂无匹配的 Systemd Timer';

  @override
  String opsScheduleCronHeader(int count) {
    return 'Crontab 任务（$count）';
  }

  @override
  String get opsScheduleNoCron => '暂无匹配的 Crontab 定时任务';

  @override
  String get opsScheduleActiveBadge => '已调度';

  @override
  String get opsScheduleInactiveBadge => '未调度';

  @override
  String opsScheduleActivates(String unit) {
    return '触发目标：$unit';
  }

  @override
  String get opsScheduleNextRun => '下次';

  @override
  String get opsScheduleLastRun => '上次';

  @override
  String get opsScheduleViewUnitLogs => '查看日志';

  @override
  String get opsScheduleCommandCopied => '已复制 Cron 命令';

  @override
  String get keepAliveNotificationTitle => 'Pi Cloud 运行中';

  @override
  String get keepAliveNotificationIdle => '正在保持连接活跃';

  @override
  String keepAliveSessionsPart(int count) {
    return '$count 个 SSH 会话';
  }

  @override
  String keepAliveTunnelsPart(int count) {
    return '$count 条端口隧道';
  }

  @override
  String get keepAliveDisconnectAction => '全部断开';

  @override
  String get keepAliveChannelName => '后台保活';

  @override
  String get keepAliveChannelDesc => '在活跃 SSH 会话与端口隧道运行期间保持后台连接不断开';

  @override
  String get settingsAdBlockTitle => '广告屏蔽';

  @override
  String get settingsAdBlockSub => '拦截常见广告与统计追踪请求，并隐藏空白广告位';

  @override
  String get settingsAdBlockAllowlistTitle => '广告屏蔽放行站点';

  @override
  String settingsAdBlockAllowlistCount(int count) {
    return '$count 个站点';
  }

  @override
  String get settingsAdBlockAllowlistEmpty => '当前没有放行站点，可在内置浏览器菜单中按站点切换';

  @override
  String workbenchAdBlockSitePaused(String host) {
    return '已对 $host 停用广告屏蔽';
  }

  @override
  String workbenchAdBlockSiteResumed(String host) {
    return '已对 $host 恢复广告屏蔽';
  }

  @override
  String get settingsBrowserUaTitle => '浏览器 User-Agent';

  @override
  String get settingsBrowserUaSub => '自定义内置浏览器请求标识，解决 WebView 兼容或站点拦截';

  @override
  String get settingsMaxActiveTabsTitle => '最大保活标签数';

  @override
  String get settingsMaxActiveTabsSubtitle => '超出上限后自动关闭最久未访问的标签';

  @override
  String settingsMaxActiveTabsOption(int count) {
    return '$count 个标签';
  }

  @override
  String get browserUaGlobalSheetTitle => '全局浏览器 User-Agent';

  @override
  String get browserUaTabSheetTitle => '当前标签 User-Agent';

  @override
  String get browserUaFollowGlobal => '跟随全局设置';

  @override
  String browserUaFollowGlobalDesc(String label) {
    return '当前全局：$label';
  }

  @override
  String get browserUaPresetSystem => '跟随系统默认';

  @override
  String get browserUaPresetSystemDesc => '移动版使用系统 WebView 默认 UA，桌面版使用 Chrome';

  @override
  String get browserUaPresetChromeMobile => 'Chrome 移动版';

  @override
  String get browserUaPresetChromeMobileDesc =>
      '标准 Android Chrome 标识（不含 wv，适合 OAuth 与现代站点）';

  @override
  String get browserUaPresetChromeDesktop => 'Chrome 桌面版';

  @override
  String get browserUaPresetChromeDesktopDesc => '标准桌面 Chrome 标识，自动配合桌面视图';

  @override
  String get browserUaPresetSafariIos => 'Safari（iPhone）';

  @override
  String get browserUaPresetSafariIosDesc => 'iOS 移动端 Safari 标识';

  @override
  String get browserUaPresetSafariMacos => 'Safari（macOS）';

  @override
  String get browserUaPresetSafariMacosDesc => 'macOS 桌面端 Safari 标识，自动配合桌面视图';

  @override
  String get browserUaPresetCustom => '自定义';

  @override
  String get browserUaPresetCustomDesc => '手动输入任意 User-Agent 字符串';

  @override
  String get browserUaCustomFieldLabel => '自定义 User-Agent';

  @override
  String get browserUaCustomFieldHint => '输入完整 User-Agent 字符串…';

  @override
  String get browserUaCustomRequired => '请输入自定义 User-Agent 内容';

  @override
  String get browserUaFillTemplate => '填入 Chrome 模板';

  @override
  String get browserUaApplyAction => '应用';

  @override
  String get workbenchMenuUserAgent => 'User-Agent';

  @override
  String workbenchUaUpdated(String label) {
    return '当前标签已切换为「$label」并重新加载';
  }

  @override
  String get workbenchUaRestoredGlobal => '当前标签已恢复跟随全局 User-Agent 并重新加载';

  @override
  String get domainsTabTitle => '域名';

  @override
  String get domainsSearchHint => '搜索域名、备注、注册商或 DNS…';

  @override
  String get domainsAddButton => '登记域名';

  @override
  String get domainsExtractButton => '从服务提取';

  @override
  String get domainsEmptyTitle => '尚未登记域名';

  @override
  String get domainsEmptySubtitle =>
      '手动登记域名，记录用途、注册商、DNS 和到期时间；也可从已有服务提取，供诊断工具直接选用。';

  @override
  String domainsLoadFailed(String error) {
    return '加载域名列表失败：$error';
  }

  @override
  String get domainsNoMatch => '未找到匹配的域名';

  @override
  String domainsCountHeader(int count) {
    return '共登记 $count 个域名';
  }

  @override
  String domainsCopied(String domain) {
    return '已复制域名 $domain';
  }

  @override
  String get domainsRegistrarLabel => '注册商';

  @override
  String get domainsDnsProviderLabel => 'DNS';

  @override
  String get domainsExpiresLabel => '到期';

  @override
  String get domainsExpired => '已过期';

  @override
  String get domainsExpiryToday => '今日到期';

  @override
  String domainsDaysRemaining(int days) {
    return '剩 $days 天';
  }

  @override
  String get domainsMenuEdit => '编辑域名';

  @override
  String get domainsMenuRefreshRdap => '更新信息';

  @override
  String get domainsMenuCopy => '复制域名';

  @override
  String get domainsMenuDelete => '删除域名';

  @override
  String get domainsDeleteTitle => '删除域名登记';

  @override
  String domainsDeleteContent(String domain) {
    return '确定移除域名「$domain」吗？';
  }

  @override
  String domainsRdapRefreshed(String domain) {
    return '已更新 $domain 的注册信息';
  }

  @override
  String get domainsRdapRefreshNoData => '查询成功，但未返回可更新的注册商、NS 或到期字段';

  @override
  String domainsRdapRefreshFailed(String domain, String error) {
    return '查询 $domain 失败：$error';
  }

  @override
  String get domainsRefreshAllTooltip => '更新全部';

  @override
  String domainsRefreshAllSuccess(int count) {
    return '已更新全部 $count 个域名信息';
  }

  @override
  String domainsRefreshAllPartial(int succeeded, int failed) {
    return '已更新 $succeeded 个域名，$failed 个失败';
  }

  @override
  String domainsRefreshAllFailed(int count) {
    return '全部 $count 个域名更新失败';
  }

  @override
  String get domainsDuplicateExists => '该域名已在登记列表中';

  @override
  String get domainEditorCreateTitle => '登记域名';

  @override
  String get domainEditorEditTitle => '编辑域名';

  @override
  String get domainEditorDomainLabel => '域名';

  @override
  String get domainEditorDomainHint => '例如：example.com';

  @override
  String get domainEditorDomainRequired => '请输入域名';

  @override
  String get domainEditorDomainInvalid => '请输入合法的域名（不支持纯 IP 地址）';

  @override
  String get domainEditorLookupButton => '查询';

  @override
  String get domainEditorLookupFillButton => '查询并填充';

  @override
  String get domainEditorLookupFilling => '查询中…';

  @override
  String get domainEditorLookupFilled => '已通过 RDAP 自动填充可用字段';

  @override
  String domainEditorLookupFailed(String error) {
    return '自动查询失败：$error';
  }

  @override
  String get domainEditorNoteHint => '如：主站域名、邮箱域名、反代入口等';

  @override
  String get domainEditorRegistrarLabel => '注册商（可选）';

  @override
  String get domainEditorRegistrarHint => '如：Cloudflare、Porkbun';

  @override
  String get domainEditorDnsProviderLabel => 'DNS 服务商（可选）';

  @override
  String get domainEditorDnsProviderHint => '如：Cloudflare、DNSPod';

  @override
  String get domainEditorExpiresLabel => '到期日期（可选）';

  @override
  String get domainEditorExpiresUnset => '未设置，点击选择日期';

  @override
  String get domainEditorClearDateTooltip => '清除到期日期';

  @override
  String get domainEditorSaveButton => '保存域名';

  @override
  String get domainsExtractSheetTitle => '从已有服务与主机提取域名';

  @override
  String get domainsExtractSheetSubtitle => '已自动过滤纯 IP 与已登记项，勾选需要加入登记的根域名：';

  @override
  String get domainsExtractEmpty => '当前没有可提取的新域名（已有服务与主机均为 IP 或已全部登记）';

  @override
  String domainsExtractConfirmButton(int count) {
    return '登记已选 ($count)';
  }

  @override
  String domainsExtractSuccess(int count) {
    return '已批量登记 $count 个域名';
  }

  @override
  String get toolsRegisteredDomainsGroup => '已登记域名';

  @override
  String get toolsPickTargetEmpty => '暂无可选目标，请先登记域名、添加 SSH 主机或配置服务';

  @override
  String get toolsTargetKindAll => '全部';

  @override
  String get toolsTargetKindDomain => '域名';

  @override
  String get toolsTargetKindIp => 'IP';

  @override
  String get toolsTargetKindUrl => '网址';

  @override
  String toolsPickTargetEmptyFiltered(String scope) {
    return '当前「$scope」条件下暂无可选目标';
  }

  @override
  String profileSummaryDomains(int count) {
    return '域名 $count';
  }

  @override
  String profileInvalidDomainEntry(String domain) {
    return '配置中的域名条目无效：$domain';
  }

  @override
  String profileSummaryCustomTools(int count) {
    return '自定义工具 $count';
  }

  @override
  String get profileSummaryToolsSynced => '工具箱配置已同步';

  @override
  String get toolsManageTooltip => '管理工具';

  @override
  String get toolsAddCustomTooltip => '添加自定义工具';

  @override
  String get toolsManageSheetTitle => '管理工具';

  @override
  String get toolsManageHint => '内置工具可关闭显示但不可删除；主页面长按卡片可拖拽调整顺序。';

  @override
  String get toolsResetDefaultsButton => '恢复默认';

  @override
  String get toolsResetDone => '已恢复内置工具默认排序与显示';

  @override
  String get toolsBadgeBuiltIn => '内置';

  @override
  String get toolsBadgeCustom => '自定义';

  @override
  String get toolsSectionAllDisabled => '该分组下的工具已全部隐藏';

  @override
  String get toolsCustomAddTitle => '添加自定义工具';

  @override
  String get toolsCustomEditTitle => '编辑自定义工具';

  @override
  String get toolsCustomNameLabel => '工具名称';

  @override
  String get toolsCustomNameHint => '如：SSL Labs / Speedtest';

  @override
  String get toolsCustomNameRequired => '请输入工具名称';

  @override
  String get toolsCustomUrlLabel => '首页 URL';

  @override
  String get toolsCustomDescLabel => '简短说明（可选）';

  @override
  String get toolsCustomDescHint => '如：TLS 评级检测、全球多点测速';

  @override
  String get toolsCustomTemplateLabel => '目标直达模板（可选）';

  @override
  String get toolsCustomTemplateHint => 'https://example.com/?host={{host}}';

  @override
  String get toolsCustomTemplateHelper =>
      '支持 {{host}} 与 {{port}} 占位符，填写后可在浏览器顶栏快捷填入已保存目标';

  @override
  String get toolsCustomTargetKindLabel => '目标选择器适用类型';

  @override
  String get toolsCustomTargetKindAll => '全部（域名 / IP / 网址）';

  @override
  String get toolsCustomTargetKindIpAndDomain => '仅 IP 与域名';

  @override
  String get toolsCustomTargetKindDomainOnly => '仅域名';

  @override
  String get toolsCustomTargetKindIpOnly => '仅 IP 地址';

  @override
  String get toolsCustomTargetKindUrlOnly => '仅网址';

  @override
  String get toolsCustomDeleteTitle => '删除自定义工具';

  @override
  String toolsCustomDeleteContent(String name) {
    return '确定移除自定义工具「$name」吗？';
  }

  @override
  String get domainsSearchTooltip => '搜索域名';

  @override
  String get toolsSearchTooltip => '搜索工具';

  @override
  String get toolsSearchHint => '搜索工具名称、说明或网址…';

  @override
  String get toolsNoMatch => '未找到匹配的工具';

  @override
  String profileSummaryWolDevices(int count) {
    return '唤醒设备 $count';
  }

  @override
  String get toolsTabWol => '远程唤醒';

  @override
  String get toolsCardWolDesc => '本机魔术包与 SSH 中继远程开机';

  @override
  String get toolsWolAddDeviceTitle => '添加唤醒设备';

  @override
  String get toolsWolEditDeviceTitle => '编辑唤醒设备';

  @override
  String get toolsWolDeviceDetailTitle => '设备详情';

  @override
  String get toolsWolPrefillFromSsh => '从 SSH 主机带入';

  @override
  String get toolsWolPrefillFromSshTitle => '选择 SSH 主机带入名称与探测地址';

  @override
  String get toolsWolModeLocal => '局域网';

  @override
  String get toolsWolModeSshRelay => 'SSH 中继';

  @override
  String get toolsWolDeviceNameLabel => '设备名称';

  @override
  String get toolsWolDeviceNameHint => '如：办公台式机 / 家庭服务器';

  @override
  String get toolsWolDeviceNameRequired => '请输入设备名称';

  @override
  String get toolsWolMacLabel => 'MAC 地址';

  @override
  String get toolsWolMacHelper => '支持冒号、连字符、点分或无分隔格式，自动规范化';

  @override
  String get toolsWolInvalidMac => '请输入有效的 12 位十六进制 MAC 地址';

  @override
  String get toolsWolBroadcastLabel => '目标广播地址 / 域名';

  @override
  String get toolsWolPortLabel => 'UDP 端口';

  @override
  String get toolsWolInvalidPort => '端口需在 1-65535 之间';

  @override
  String toolsWolPacketCountLabel(int count) {
    return '连续发送魔术包：$count 次';
  }

  @override
  String get toolsWolSecureOnLabel => 'SecureON 密码（可选）';

  @override
  String get toolsWolSecureOnHint => '4 字节 IPv4 或 6 字节十六进制，仅存于本机安全存储';

  @override
  String get toolsWolSecureOnSavedHint => '已存于本机安全存储，留空保持不变';

  @override
  String get toolsWolSecureOnClearCheckbox => '清除已保存的 SecureON 密码';

  @override
  String get toolsWolInvalidSecureOn =>
      'SecureON 密码须为 4 字节（IPv4 / 8 位十六进制）或 6 字节（12 位十六进制）';

  @override
  String get toolsWolNoSshHostsHint =>
      '尚未配置任何 SSH 主机，请先在「终端」页面添加可访问目标局域网的 SSH 主机';

  @override
  String get toolsWolRelayHostLabel => 'SSH 中继主机';

  @override
  String get toolsWolRelayHostRequired => '请选择一台 SSH 中继主机';

  @override
  String get toolsWolRelayHostMissing => '关联的 SSH 中继主机不存在，请编辑重新选择';

  @override
  String get toolsWolRelayAutoTool => '自动工具发包';

  @override
  String get toolsWolRelayCustomCmd => '自定义命令';

  @override
  String get toolsWolRelayInterfaceLabel => '出站网卡名（可选）';

  @override
  String get toolsWolInvalidInterface =>
      '网卡名需以字母或数字开头，仅支持字母、数字及 _ . : @ -（最多 15 位）';

  @override
  String get toolsWolRelayAutoHelper =>
      '远端自动依次尝试 etherwake、wakeonlan 与 python3 广播发包';

  @override
  String get toolsWolCustomCommandLabel => '远端唤醒命令或脚本路径';

  @override
  String get toolsWolCustomCommandHint =>
      '如：/opt/scripts/wake-pc.sh 或 etherwake -b -i br-lan {{mac}}';

  @override
  String get toolsWolCustomCommandHelper =>
      '支持 {{mac}}、{{iface}}、{{broadcast}} 与 {{port}} 占位符';

  @override
  String get toolsWolCustomCommandRequired => '请输入远端执行的唤醒命令或脚本路径';

  @override
  String get toolsWolProbeSectionTitle => '在线探测（可选）';

  @override
  String get toolsWolProbeHostLabel => '探测主机 IP / 域名';

  @override
  String get toolsWolProbeHostRequired => '填写探测端口时需同时填写探测主机';

  @override
  String get toolsWolProbePortLabel => '探测 TCP 端口';

  @override
  String get toolsWolProbeRelayHostLabel => '探测中继主机（可选）';

  @override
  String get toolsWolProbeRelayHostHelper => '留空默认跟随唤醒模式；发包与探测不在同一主机时可单独指定';

  @override
  String get toolsWolProbeRelayHostFollowWake => '跟随唤醒模式（默认）';

  @override
  String get toolsWolProbeRelayHostMissing => '关联的探测中继主机不存在，请编辑设备重新选择';

  @override
  String get toolsWolNoteLabel => '备注（可选）';

  @override
  String get toolsWolNoteHint => '如：主板 BIOS 已开启 PCI-E 唤醒';

  @override
  String get toolsWolQuickSendTitle => '快速发包';

  @override
  String get toolsWolQuickSaveAction => '保存为设备';

  @override
  String get toolsWolWakeAction => '唤醒';

  @override
  String toolsWolSavedDevicesSection(int count) {
    return '已保存设备（$count）';
  }

  @override
  String get toolsWolEmptyTitle => '尚未保存唤醒设备';

  @override
  String get toolsWolEmptySubtitle => '添加常用设备后可一键唤醒或探测状态；临时发包可使用「快速发包」。';

  @override
  String get toolsWolDeleteTitle => '删除唤醒设备';

  @override
  String toolsWolDeleteConfirm(String name) {
    return '确定删除唤醒设备「$name」吗？同时会清除本机安全存储中的 SecureON 密码。';
  }

  @override
  String get toolsWolCopyMac => '复制 MAC 地址';

  @override
  String get toolsWolSendingLocal => '正在发送魔术包…';

  @override
  String toolsWolSendingViaSsh(String host) {
    return '正在通过 $host 执行唤醒…';
  }

  @override
  String toolsWolSentLocalSummary(int count, int bytes, String target) {
    return '已向 $target 连发 $count 个魔术包（$bytes 字节）';
  }

  @override
  String toolsWolSentSshSummary(String host) {
    return '已通过 $host 触发唤醒';
  }

  @override
  String toolsWolStatusProbing(int attempt, int seconds) {
    return '探测中 #$attempt (${seconds}s)';
  }

  @override
  String get toolsWolStatusOnline => '已上线';

  @override
  String get toolsWolProbeStatusAction => '探测状态';

  @override
  String get toolsWolProbeAllAction => '全部探测';

  @override
  String get toolsWolEditConfigAction => '编辑设备';

  @override
  String get toolsWolDeleteDeviceAction => '删除设备';

  @override
  String get toolsWolShowOutput => '查看输出';

  @override
  String get toolsWolHideOutput => '收起输出';

  @override
  String get toolsWolDismissFeedback => '清除提示';

  @override
  String get toolsWolProbeChipTooltip => '点击探测当前在线状态';

  @override
  String toolsWolProbingLocal(String target) {
    return '正在探测 $target…';
  }

  @override
  String toolsWolProbingViaSsh(String host, String target) {
    return '正在经 $host 探测 $target…';
  }

  @override
  String toolsWolProbeCheckOnline(int latencyMs) {
    return '端口在线（延迟 $latencyMs ms）';
  }

  @override
  String toolsWolProbeCheckOffline(String target) {
    return '端口未响应（$target）';
  }

  @override
  String get toolsWolProbeStopped => '已停止探测';

  @override
  String toolsWolProbeOnline(int seconds) {
    return '端口已连通（耗时 $seconds 秒）';
  }

  @override
  String toolsWolProbeOnlineWithLatency(int seconds, int latencyMs) {
    return '端口已连通（耗时 $seconds 秒，延迟 $latencyMs ms）';
  }

  @override
  String toolsWolProbeTimeout(int seconds) {
    return '$seconds 秒内未收到响应，设备可能仍在开机，或该端口未开放';
  }

  @override
  String get toolsWolLastWokenJustNow => '刚刚';

  @override
  String toolsWolLastWokenMinutesAgo(int minutes) {
    return '$minutes 分钟前';
  }

  @override
  String toolsWolLastWokenLabel(String time) {
    return '上次唤醒：$time';
  }

  @override
  String get toolsWolNetworkNoLanHint => '未连入局域网，本机发包可能无法到达内网设备，建议改用 SSH 中继';

  @override
  String toolsWolNetworkVpnHint(String broadcast) {
    return 'VPN 已开启：局域网发包优先走 $broadcast，跨网请用 SSH 中继';
  }

  @override
  String toolsWolNetworkLanReady(String iface, String broadcast) {
    return '当前局域网：$iface，建议广播地址 $broadcast';
  }

  @override
  String get toolsWolTroubleshootTitle => '无法唤醒时的常见排查项';

  @override
  String get toolsWolTroubleshootBody =>
      '1. 主板 BIOS/UEFI：开启 Power On By PCI-E / LAN，并关闭 ErP / Deep Sleep 等关机断电类节能选项。\n2. 操作系统与网卡：在网卡高级属性中开启「魔术封包唤醒」与「关机网络唤醒」，Windows 建议关闭「快速启动」。\n3. 网络链路：局域网模式要求本机与目标设备在同一局域网；跨网段或远程开机请改用「SSH 中继」。';

  @override
  String get sshJumpChainCycleError => '跳板主机链路出现循环，请检查配置';

  @override
  String sshJumpChainTooDeepError(int maxHops) {
    return '跳板主机层级超过上限（最多支持 $maxHops 跳）';
  }

  @override
  String get sshJumpHostMissingError => '所选跳板主机已不存在，请编辑后重新选择';

  @override
  String terminalReusingJumpHostLine(String host) {
    return '复用已连接跳板主机：$host';
  }

  @override
  String terminalConnectingJumpHostLine(String host, String endpoint) {
    return '正在连接跳板主机 $host（$endpoint）…';
  }

  @override
  String terminalForwardingTargetLine(String host, int port) {
    return '正在经跳板转发至 $host:$port…';
  }

  @override
  String get sshHostJumpHostLabel => '跳板主机 / ProxyJump（可选）';

  @override
  String get sshHostJumpHostHelper => '经上游 SSH 主机中转访问内网设备或反向隧道端口（最多 3 跳）';

  @override
  String get sshHostJumpHostDirect => '无（直接连接）';

  @override
  String sshHostJumpHostBadge(String name) {
    return '跳板主机：$name';
  }

  @override
  String get sshHostJumpHostMissingBadge => '跳板主机已失效，请重新配置';

  @override
  String terminalDeleteJumpHostContent(String name, int count) {
    return '确定删除「$name」吗？有 $count 台主机将其设为跳板，删除后它们会切回直连，并清除「$name」的本机凭据。';
  }
}
