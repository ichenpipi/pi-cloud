import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In zh, this message translates to:
  /// **'Pi Cloud'**
  String get appTitle;

  /// No description provided for @commonCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get commonCancel;

  /// No description provided for @commonDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get commonDelete;

  /// No description provided for @commonSave.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get commonSave;

  /// No description provided for @commonSaveChanges.
  ///
  /// In zh, this message translates to:
  /// **'保存修改'**
  String get commonSaveChanges;

  /// No description provided for @commonEdit.
  ///
  /// In zh, this message translates to:
  /// **'编辑'**
  String get commonEdit;

  /// No description provided for @commonAdd.
  ///
  /// In zh, this message translates to:
  /// **'添加'**
  String get commonAdd;

  /// No description provided for @commonCreate.
  ///
  /// In zh, this message translates to:
  /// **'创建'**
  String get commonCreate;

  /// No description provided for @commonRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get commonRetry;

  /// No description provided for @commonRefresh.
  ///
  /// In zh, this message translates to:
  /// **'刷新'**
  String get commonRefresh;

  /// No description provided for @commonRefreshAll.
  ///
  /// In zh, this message translates to:
  /// **'刷新全部'**
  String get commonRefreshAll;

  /// No description provided for @commonBack.
  ///
  /// In zh, this message translates to:
  /// **'返回'**
  String get commonBack;

  /// No description provided for @commonNext.
  ///
  /// In zh, this message translates to:
  /// **'下一步'**
  String get commonNext;

  /// No description provided for @commonClear.
  ///
  /// In zh, this message translates to:
  /// **'清空'**
  String get commonClear;

  /// No description provided for @commonStart.
  ///
  /// In zh, this message translates to:
  /// **'启动'**
  String get commonStart;

  /// No description provided for @commonStop.
  ///
  /// In zh, this message translates to:
  /// **'停止'**
  String get commonStop;

  /// No description provided for @commonRestart.
  ///
  /// In zh, this message translates to:
  /// **'重启'**
  String get commonRestart;

  /// No description provided for @commonReload.
  ///
  /// In zh, this message translates to:
  /// **'重载'**
  String get commonReload;

  /// No description provided for @commonLogs.
  ///
  /// In zh, this message translates to:
  /// **'日志'**
  String get commonLogs;

  /// No description provided for @commonTerminal.
  ///
  /// In zh, this message translates to:
  /// **'终端'**
  String get commonTerminal;

  /// No description provided for @commonClipboardEmpty.
  ///
  /// In zh, this message translates to:
  /// **'剪贴板为空'**
  String get commonClipboardEmpty;

  /// No description provided for @commonCopy.
  ///
  /// In zh, this message translates to:
  /// **'复制'**
  String get commonCopy;

  /// No description provided for @commonPaste.
  ///
  /// In zh, this message translates to:
  /// **'粘贴'**
  String get commonPaste;

  /// No description provided for @commonShare.
  ///
  /// In zh, this message translates to:
  /// **'分享'**
  String get commonShare;

  /// No description provided for @downloadSavedToPath.
  ///
  /// In zh, this message translates to:
  /// **'已保存至 {path}'**
  String downloadSavedToPath(String path);

  /// No description provided for @commonPasteProfileImport.
  ///
  /// In zh, this message translates to:
  /// **'粘贴配置导入'**
  String get commonPasteProfileImport;

  /// No description provided for @commonInvalidHttpUrl.
  ///
  /// In zh, this message translates to:
  /// **'请输入合法的 http/https 地址'**
  String get commonInvalidHttpUrl;

  /// No description provided for @commonInvalidHttpUrlFull.
  ///
  /// In zh, this message translates to:
  /// **'请输入合法的 http:// 或 https:// 地址'**
  String get commonInvalidHttpUrlFull;

  /// No description provided for @commonInvalidHostOrIp.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效的 IP 地址或域名'**
  String get commonInvalidHostOrIp;

  /// No description provided for @commonAllCount.
  ///
  /// In zh, this message translates to:
  /// **'全部 ({count})'**
  String commonAllCount(int count);

  /// No description provided for @commonRunningCount.
  ///
  /// In zh, this message translates to:
  /// **'运行中 ({count})'**
  String commonRunningCount(int count);

  /// No description provided for @commonStoppedCount.
  ///
  /// In zh, this message translates to:
  /// **'已停止 ({count})'**
  String commonStoppedCount(int count);

  /// No description provided for @commonPort.
  ///
  /// In zh, this message translates to:
  /// **'端口'**
  String get commonPort;

  /// No description provided for @commonNoteOptional.
  ///
  /// In zh, this message translates to:
  /// **'备注（可选）'**
  String get commonNoteOptional;

  /// No description provided for @navServices.
  ///
  /// In zh, this message translates to:
  /// **'服务'**
  String get navServices;

  /// No description provided for @navTerminal.
  ///
  /// In zh, this message translates to:
  /// **'终端'**
  String get navTerminal;

  /// No description provided for @navMonitor.
  ///
  /// In zh, this message translates to:
  /// **'监控'**
  String get navMonitor;

  /// No description provided for @navSettings.
  ///
  /// In zh, this message translates to:
  /// **'设置'**
  String get navSettings;

  /// No description provided for @homePressBackAgainToExit.
  ///
  /// In zh, this message translates to:
  /// **'再按一次退出应用'**
  String get homePressBackAgainToExit;

  /// No description provided for @themeColorPineGreen.
  ///
  /// In zh, this message translates to:
  /// **'青松绿'**
  String get themeColorPineGreen;

  /// No description provided for @themeColorBayBlue.
  ///
  /// In zh, this message translates to:
  /// **'海湾蓝'**
  String get themeColorBayBlue;

  /// No description provided for @themeColorIndigoBlue.
  ///
  /// In zh, this message translates to:
  /// **'靛青蓝'**
  String get themeColorIndigoBlue;

  /// No description provided for @themeColorDeepPurple.
  ///
  /// In zh, this message translates to:
  /// **'深空紫'**
  String get themeColorDeepPurple;

  /// No description provided for @themeColorCoralOrange.
  ///
  /// In zh, this message translates to:
  /// **'珊瑚橙'**
  String get themeColorCoralOrange;

  /// No description provided for @themeColorAmberGold.
  ///
  /// In zh, this message translates to:
  /// **'琥珀金'**
  String get themeColorAmberGold;

  /// No description provided for @themeColorCrimsonBerry.
  ///
  /// In zh, this message translates to:
  /// **'绯红莓'**
  String get themeColorCrimsonBerry;

  /// No description provided for @themeColorSlateGray.
  ///
  /// In zh, this message translates to:
  /// **'石墨灰'**
  String get themeColorSlateGray;

  /// No description provided for @themeColorCustom.
  ///
  /// In zh, this message translates to:
  /// **'自定义'**
  String get themeColorCustom;

  /// No description provided for @biometricUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'当前设备未开启生物识别或系统锁屏'**
  String get biometricUnavailable;

  /// No description provided for @biometricAuthException.
  ///
  /// In zh, this message translates to:
  /// **'身份验证异常：{error}'**
  String biometricAuthException(String error);

  /// No description provided for @biometricLockedOut.
  ///
  /// In zh, this message translates to:
  /// **'生物识别尝试次数过多，请稍后或使用系统锁屏重试'**
  String get biometricLockedOut;

  /// No description provided for @biometricNotEnrolled.
  ///
  /// In zh, this message translates to:
  /// **'当前设备未设置可用的生物识别或系统锁屏'**
  String get biometricNotEnrolled;

  /// No description provided for @biometricAuthFailed.
  ///
  /// In zh, this message translates to:
  /// **'身份验证失败：{detail}'**
  String biometricAuthFailed(String detail);

  /// No description provided for @urlInvalidFormat.
  ///
  /// In zh, this message translates to:
  /// **'地址格式无效：{url}'**
  String urlInvalidFormat(String url);

  /// No description provided for @urlOpenExternalFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法调用外部浏览器打开：{url}'**
  String urlOpenExternalFailed(String url);

  /// No description provided for @iconLabelPublic.
  ///
  /// In zh, this message translates to:
  /// **'网站'**
  String get iconLabelPublic;

  /// No description provided for @iconLabelShield.
  ///
  /// In zh, this message translates to:
  /// **'认证'**
  String get iconLabelShield;

  /// No description provided for @iconLabelMonitor.
  ///
  /// In zh, this message translates to:
  /// **'监控'**
  String get iconLabelMonitor;

  /// No description provided for @iconLabelCloud.
  ///
  /// In zh, this message translates to:
  /// **'云服务'**
  String get iconLabelCloud;

  /// No description provided for @iconLabelHub.
  ///
  /// In zh, this message translates to:
  /// **'聚合'**
  String get iconLabelHub;

  /// No description provided for @iconLabelTune.
  ///
  /// In zh, this message translates to:
  /// **'面板'**
  String get iconLabelTune;

  /// No description provided for @iconLabelRouter.
  ///
  /// In zh, this message translates to:
  /// **'网络'**
  String get iconLabelRouter;

  /// No description provided for @iconLabelDashboard.
  ///
  /// In zh, this message translates to:
  /// **'仪表盘'**
  String get iconLabelDashboard;

  /// No description provided for @iconLabelSpeed.
  ///
  /// In zh, this message translates to:
  /// **'测速'**
  String get iconLabelSpeed;

  /// No description provided for @iconLabelSwap.
  ///
  /// In zh, this message translates to:
  /// **'转换'**
  String get iconLabelSwap;

  /// No description provided for @iconLabelTerminal.
  ///
  /// In zh, this message translates to:
  /// **'终端'**
  String get iconLabelTerminal;

  /// No description provided for @iconLabelStorage.
  ///
  /// In zh, this message translates to:
  /// **'服务器'**
  String get iconLabelStorage;

  /// No description provided for @authInvalidCredentials.
  ///
  /// In zh, this message translates to:
  /// **'账号或密码错误，请核对后重试'**
  String get authInvalidCredentials;

  /// No description provided for @authRateLimited.
  ///
  /// In zh, this message translates to:
  /// **'尝试过于频繁，已被暂时限流'**
  String get authRateLimited;

  /// No description provided for @authHttpFailed.
  ///
  /// In zh, this message translates to:
  /// **'登录请求失败（HTTP {statusCode}）'**
  String authHttpFailed(int statusCode);

  /// No description provided for @authPortalUrlInvalid.
  ///
  /// In zh, this message translates to:
  /// **'登录门户地址无效'**
  String get authPortalUrlInvalid;

  /// No description provided for @authMissingCookie.
  ///
  /// In zh, this message translates to:
  /// **'认证已通过但未获取到登录状态，请改用网页登录'**
  String get authMissingCookie;

  /// No description provided for @authLoginSuccess.
  ///
  /// In zh, this message translates to:
  /// **'登录成功，已同步至工作台与服务器监控'**
  String get authLoginSuccess;

  /// No description provided for @authPortalTimeout.
  ///
  /// In zh, this message translates to:
  /// **'连接登录门户超时，请检查网络后重试'**
  String get authPortalTimeout;

  /// No description provided for @authLoginFailed.
  ///
  /// In zh, this message translates to:
  /// **'登录失败：{error}'**
  String authLoginFailed(String error);

  /// No description provided for @authResponseFormatError.
  ///
  /// In zh, this message translates to:
  /// **'响应格式异常'**
  String get authResponseFormatError;

  /// No description provided for @authMissingSessionField.
  ///
  /// In zh, this message translates to:
  /// **'缺少会话状态字段'**
  String get authMissingSessionField;

  /// No description provided for @authConnectionTimeout.
  ///
  /// In zh, this message translates to:
  /// **'连接超时'**
  String get authConnectionTimeout;

  /// No description provided for @authBiometricLoginReason.
  ///
  /// In zh, this message translates to:
  /// **'验证身份以一键登录 {category} 门户'**
  String authBiometricLoginReason(String category);

  /// No description provided for @authKeystoreSaveWarn.
  ///
  /// In zh, this message translates to:
  /// **'（本地保存凭据失败，不影响本次登录）'**
  String get authKeystoreSaveWarn;

  /// No description provided for @authLoginException.
  ///
  /// In zh, this message translates to:
  /// **'登录过程发生异常：{error}'**
  String authLoginException(String error);

  /// No description provided for @authCredentialsCleared.
  ///
  /// In zh, this message translates to:
  /// **'已清除保存的登录凭据'**
  String get authCredentialsCleared;

  /// No description provided for @authPortalTabTitle.
  ///
  /// In zh, this message translates to:
  /// **'{badge} 登录门户'**
  String authPortalTabTitle(String badge);

  /// No description provided for @authSheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'{category} 门户登录'**
  String authSheetTitle(String category);

  /// No description provided for @authSavedAccount.
  ///
  /// In zh, this message translates to:
  /// **'已保存加密账号：{username}'**
  String authSavedAccount(String username);

  /// No description provided for @authDeleteSavedCredentials.
  ///
  /// In zh, this message translates to:
  /// **'删除已存凭据'**
  String get authDeleteSavedCredentials;

  /// No description provided for @authOneTapBiometric.
  ///
  /// In zh, this message translates to:
  /// **'指纹 / 锁屏验证一键登录'**
  String get authOneTapBiometric;

  /// No description provided for @authOrManualInput.
  ///
  /// In zh, this message translates to:
  /// **'或手动输入 / 自动填充'**
  String get authOrManualInput;

  /// No description provided for @authUsernameLabel.
  ///
  /// In zh, this message translates to:
  /// **'用户名'**
  String get authUsernameLabel;

  /// No description provided for @authUsernameRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入用户名'**
  String get authUsernameRequired;

  /// No description provided for @authPasswordLabel.
  ///
  /// In zh, this message translates to:
  /// **'密码'**
  String get authPasswordLabel;

  /// No description provided for @authPasswordRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入密码'**
  String get authPasswordRequired;

  /// No description provided for @authKeepLoggedIn.
  ///
  /// In zh, this message translates to:
  /// **'记住登录状态'**
  String get authKeepLoggedIn;

  /// No description provided for @authSaveCredentials.
  ///
  /// In zh, this message translates to:
  /// **'加密保存账号密码'**
  String get authSaveCredentials;

  /// No description provided for @authSaveCredentialsSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'仅存于本机安全存储，下次可一键登录'**
  String get authSaveCredentialsSubtitle;

  /// No description provided for @authLoggingIn.
  ///
  /// In zh, this message translates to:
  /// **'正在登录…'**
  String get authLoggingIn;

  /// No description provided for @authLogin.
  ///
  /// In zh, this message translates to:
  /// **'登录'**
  String get authLogin;

  /// No description provided for @authUseWebLogin.
  ///
  /// In zh, this message translates to:
  /// **'改用网页登录'**
  String get authUseWebLogin;

  /// No description provided for @authStatusLoggedInUser.
  ///
  /// In zh, this message translates to:
  /// **'已登录 ({user})'**
  String authStatusLoggedInUser(String user);

  /// No description provided for @authStatusLoggedIn.
  ///
  /// In zh, this message translates to:
  /// **'已登录'**
  String get authStatusLoggedIn;

  /// No description provided for @authStatusChecking.
  ///
  /// In zh, this message translates to:
  /// **'检测中…'**
  String get authStatusChecking;

  /// No description provided for @authStatusCheckingShort.
  ///
  /// In zh, this message translates to:
  /// **'检测中'**
  String get authStatusCheckingShort;

  /// No description provided for @authStatusExpired.
  ///
  /// In zh, this message translates to:
  /// **'未登录 / 已过期'**
  String get authStatusExpired;

  /// No description provided for @authStatusRequired.
  ///
  /// In zh, this message translates to:
  /// **'需登录'**
  String get authStatusRequired;

  /// No description provided for @authStatusCheckFailed.
  ///
  /// In zh, this message translates to:
  /// **'检测失败'**
  String get authStatusCheckFailed;

  /// No description provided for @authStatusError.
  ///
  /// In zh, this message translates to:
  /// **'认证异常'**
  String get authStatusError;

  /// No description provided for @authStatusUnchecked.
  ///
  /// In zh, this message translates to:
  /// **'未检测'**
  String get authStatusUnchecked;

  /// No description provided for @authLogoutTooltip.
  ///
  /// In zh, this message translates to:
  /// **'退出登录'**
  String get authLogoutTooltip;

  /// No description provided for @authSessionRefreshStatus.
  ///
  /// In zh, this message translates to:
  /// **'刷新状态'**
  String get authSessionRefreshStatus;

  /// No description provided for @authSessionRelogin.
  ///
  /// In zh, this message translates to:
  /// **'重新登录'**
  String get authSessionRelogin;

  /// No description provided for @authLoggedOutCategory.
  ///
  /// In zh, this message translates to:
  /// **'已退出 {name} 登录会话'**
  String authLoggedOutCategory(String name);

  /// No description provided for @lockBiometricReason.
  ///
  /// In zh, this message translates to:
  /// **'验证身份以解锁 Pi Cloud'**
  String get lockBiometricReason;

  /// No description provided for @lockCancelledHint.
  ///
  /// In zh, this message translates to:
  /// **'身份验证已取消，请点击下方按钮重试'**
  String get lockCancelledHint;

  /// No description provided for @lockTitle.
  ///
  /// In zh, this message translates to:
  /// **'Pi Cloud 已锁定'**
  String get lockTitle;

  /// No description provided for @lockSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'解锁后访问服务面板、终端与登录会话'**
  String get lockSubtitle;

  /// No description provided for @lockAuthenticating.
  ///
  /// In zh, this message translates to:
  /// **'验证中…'**
  String get lockAuthenticating;

  /// No description provided for @lockUnlockNow.
  ///
  /// In zh, this message translates to:
  /// **'立即解锁'**
  String get lockUnlockNow;

  /// No description provided for @catalogJsonInvalid.
  ///
  /// In zh, this message translates to:
  /// **'JSON 格式错误，无法解析备份文件'**
  String get catalogJsonInvalid;

  /// No description provided for @catalogRootMustBeObject.
  ///
  /// In zh, this message translates to:
  /// **'备份文件根节点必须为 JSON 对象'**
  String get catalogRootMustBeObject;

  /// No description provided for @catalogUnsupportedVersion.
  ///
  /// In zh, this message translates to:
  /// **'不支持的备份版本：{version}'**
  String catalogUnsupportedVersion(String version);

  /// No description provided for @catalogInvalidPortalUrl.
  ///
  /// In zh, this message translates to:
  /// **'分类「{name}」的登录门户地址不合法'**
  String catalogInvalidPortalUrl(String name);

  /// No description provided for @catalogInvalidServiceUrl.
  ///
  /// In zh, this message translates to:
  /// **'服务「{name}」的 URL 不合法：{url}'**
  String catalogInvalidServiceUrl(String name, String url);

  /// No description provided for @catalogMissingLists.
  ///
  /// In zh, this message translates to:
  /// **'备份文件缺少 categories 或 services 列表'**
  String get catalogMissingLists;

  /// No description provided for @catalogInvalidCategoryItem.
  ///
  /// In zh, this message translates to:
  /// **'分类条目结构无效'**
  String get catalogInvalidCategoryItem;

  /// No description provided for @catalogDuplicateCategoryName.
  ///
  /// In zh, this message translates to:
  /// **'导入配置中存在重复分类名称「{name}」'**
  String catalogDuplicateCategoryName(String name);

  /// No description provided for @catalogInvalidServiceItem.
  ///
  /// In zh, this message translates to:
  /// **'服务条目结构无效'**
  String get catalogInvalidServiceItem;

  /// No description provided for @profileSummaryCatalog.
  ///
  /// In zh, this message translates to:
  /// **'分类 {categories} / 服务 {services}'**
  String profileSummaryCatalog(int categories, int services);

  /// No description provided for @profileSummarySshHosts.
  ///
  /// In zh, this message translates to:
  /// **'SSH 主机 {count}'**
  String profileSummarySshHosts(int count);

  /// No description provided for @profileSummarySnippets.
  ///
  /// In zh, this message translates to:
  /// **'指令 {count}'**
  String profileSummarySnippets(int count);

  /// No description provided for @profileSummaryTunnels.
  ///
  /// In zh, this message translates to:
  /// **'隧道 {count}'**
  String profileSummaryTunnels(int count);

  /// No description provided for @profileSummaryCredentials.
  ///
  /// In zh, this message translates to:
  /// **'凭据 {count}'**
  String profileSummaryCredentials(int count);

  /// No description provided for @profileSummaryMonitorUpdated.
  ///
  /// In zh, this message translates to:
  /// **'监控源已更新'**
  String get profileSummaryMonitorUpdated;

  /// No description provided for @profileSummarySettingsSynced.
  ///
  /// In zh, this message translates to:
  /// **'外观与语言偏好已同步'**
  String get profileSummarySettingsSynced;

  /// No description provided for @profileSummaryAllSkipped.
  ///
  /// In zh, this message translates to:
  /// **'配置已存在，跳过 {count} 项重复记录'**
  String profileSummaryAllSkipped(int count);

  /// No description provided for @profileSummaryNoChanges.
  ///
  /// In zh, this message translates to:
  /// **'导入完成，未检测到可更新项'**
  String get profileSummaryNoChanges;

  /// No description provided for @profileSummarySkippedSuffix.
  ///
  /// In zh, this message translates to:
  /// **'（跳过重复 {count}）'**
  String profileSummarySkippedSuffix(int count);

  /// No description provided for @profileSummaryImported.
  ///
  /// In zh, this message translates to:
  /// **'导入完成：{details}{suffix}'**
  String profileSummaryImported(String details, String suffix);

  /// No description provided for @profileJsonInvalid.
  ///
  /// In zh, this message translates to:
  /// **'JSON 格式错误，无法解析配置文本'**
  String get profileJsonInvalid;

  /// No description provided for @profileRootMustBeObject.
  ///
  /// In zh, this message translates to:
  /// **'配置根节点必须为 JSON 对象'**
  String get profileRootMustBeObject;

  /// No description provided for @profileUnsupportedVersion.
  ///
  /// In zh, this message translates to:
  /// **'不支持的配置版本：{version}（仅支持版本 1）'**
  String profileUnsupportedVersion(String version);

  /// No description provided for @profilePassphraseRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入解密口令'**
  String get profilePassphraseRequired;

  /// No description provided for @profilePassphraseInvalid.
  ///
  /// In zh, this message translates to:
  /// **'口令错误，或加密凭据已损坏'**
  String get profilePassphraseInvalid;

  /// No description provided for @profileInvalidTunnelPort.
  ///
  /// In zh, this message translates to:
  /// **'端口转发规则「{name}」的端口号不合法'**
  String profileInvalidTunnelPort(String name);

  /// No description provided for @profileInvalidMonitorHubUrl.
  ///
  /// In zh, this message translates to:
  /// **'监控中心 URL 不合法：{url}'**
  String profileInvalidMonitorHubUrl(String url);

  /// No description provided for @profileInvalidMonitorAuthUrl.
  ///
  /// In zh, this message translates to:
  /// **'监控登录门户 URL 不合法：{url}'**
  String profileInvalidMonitorAuthUrl(String url);

  /// No description provided for @profileSshHostMissingField.
  ///
  /// In zh, this message translates to:
  /// **'SSH 主机「{name}」缺少主机地址或用户名'**
  String profileSshHostMissingField(String name);

  /// No description provided for @profileSshHostInvalidPort.
  ///
  /// In zh, this message translates to:
  /// **'SSH 主机「{name}」端口号不合法：{port}'**
  String profileSshHostInvalidPort(String name, int port);

  /// No description provided for @profileDuplicateSshHostName.
  ///
  /// In zh, this message translates to:
  /// **'导入配置中存在重复 SSH 主机别名「{name}」'**
  String profileDuplicateSshHostName(String name);

  /// No description provided for @profileImportModeTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择导入方式'**
  String get profileImportModeTitle;

  /// No description provided for @profileImportModeContent.
  ///
  /// In zh, this message translates to:
  /// **'合并会保留本地已有项，只添加新内容；覆盖会用导入的配置替换本地对应项（不含凭据时保留本机已存密码和私钥）。'**
  String get profileImportModeContent;

  /// No description provided for @profileImportModeReplace.
  ///
  /// In zh, this message translates to:
  /// **'覆盖替换'**
  String get profileImportModeReplace;

  /// No description provided for @profileImportModeMerge.
  ///
  /// In zh, this message translates to:
  /// **'合并去重'**
  String get profileImportModeMerge;

  /// No description provided for @profileImportHasPlainSecretsNotice.
  ///
  /// In zh, this message translates to:
  /// **'这份配置包含明文密码或私钥。合并时只补全本地缺失的凭据，覆盖时会直接写入。'**
  String get profileImportHasPlainSecretsNotice;

  /// No description provided for @profileImportHasEncryptedSecretsNotice.
  ///
  /// In zh, this message translates to:
  /// **'这份配置包含加密凭据，请输入导出时设置的口令。'**
  String get profileImportHasEncryptedSecretsNotice;

  /// No description provided for @profileImportPassphraseLabel.
  ///
  /// In zh, this message translates to:
  /// **'解密口令'**
  String get profileImportPassphraseLabel;

  /// No description provided for @profileImportPassphraseHint.
  ///
  /// In zh, this message translates to:
  /// **'输入导出时设置的口令'**
  String get profileImportPassphraseHint;

  /// No description provided for @profileImportFailed.
  ///
  /// In zh, this message translates to:
  /// **'导入失败：{error}'**
  String profileImportFailed(String error);

  /// No description provided for @pasteJsonTitle.
  ///
  /// In zh, this message translates to:
  /// **'粘贴配置导入'**
  String get pasteJsonTitle;

  /// No description provided for @pasteJsonFromClipboard.
  ///
  /// In zh, this message translates to:
  /// **'粘贴剪贴板'**
  String get pasteJsonFromClipboard;

  /// No description provided for @pasteJsonHint.
  ///
  /// In zh, this message translates to:
  /// **'将导出的 JSON 配置文本粘贴到此处…'**
  String get pasteJsonHint;

  /// No description provided for @servicesDeleteCategoryTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除分类'**
  String get servicesDeleteCategoryTitle;

  /// No description provided for @servicesDeleteCategoryContent.
  ///
  /// In zh, this message translates to:
  /// **'确定删除「{name}」及其下属全部服务条目吗？此操作不可撤销。'**
  String servicesDeleteCategoryContent(String name);

  /// No description provided for @servicesDeleteServiceTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除服务'**
  String get servicesDeleteServiceTitle;

  /// No description provided for @servicesDeleteServiceContent.
  ///
  /// In zh, this message translates to:
  /// **'确定删除服务「{name}」吗？'**
  String servicesDeleteServiceContent(String name);

  /// No description provided for @servicesCreateCategoryFirst.
  ///
  /// In zh, this message translates to:
  /// **'请先创建一个分类'**
  String get servicesCreateCategoryFirst;

  /// No description provided for @servicesSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索服务名称、域名或备注…'**
  String get servicesSearchHint;

  /// No description provided for @servicesCloseSearch.
  ///
  /// In zh, this message translates to:
  /// **'关闭搜索'**
  String get servicesCloseSearch;

  /// No description provided for @servicesSearchTooltip.
  ///
  /// In zh, this message translates to:
  /// **'搜索服务'**
  String get servicesSearchTooltip;

  /// No description provided for @servicesProbeAllTooltip.
  ///
  /// In zh, this message translates to:
  /// **'检测全部服务'**
  String get servicesProbeAllTooltip;

  /// No description provided for @servicesTabTools.
  ///
  /// In zh, this message translates to:
  /// **'工具'**
  String get servicesTabTools;

  /// No description provided for @servicesAddService.
  ///
  /// In zh, this message translates to:
  /// **'添加服务'**
  String get servicesAddService;

  /// No description provided for @servicesLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'加载服务目录失败：{error}'**
  String servicesLoadFailed(String error);

  /// No description provided for @servicesNoMatch.
  ///
  /// In zh, this message translates to:
  /// **'未找到匹配的服务'**
  String get servicesNoMatch;

  /// No description provided for @servicesEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没有服务配置'**
  String get servicesEmptyTitle;

  /// No description provided for @servicesEmptySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'粘贴配置 JSON 导入，或手动新建分类'**
  String get servicesEmptySubtitle;

  /// No description provided for @servicesNewCategory.
  ///
  /// In zh, this message translates to:
  /// **'新建分类'**
  String get servicesNewCategory;

  /// No description provided for @servicesPinnedTitle.
  ///
  /// In zh, this message translates to:
  /// **'常用直达'**
  String get servicesPinnedTitle;

  /// No description provided for @categoryEditTitle.
  ///
  /// In zh, this message translates to:
  /// **'编辑分类'**
  String get categoryEditTitle;

  /// No description provided for @categoryCreateTitle.
  ///
  /// In zh, this message translates to:
  /// **'新建分类'**
  String get categoryCreateTitle;

  /// No description provided for @categoryNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'分类名称'**
  String get categoryNameLabel;

  /// No description provided for @categoryNameHint.
  ///
  /// In zh, this message translates to:
  /// **'如：生产环境 / 常用工具'**
  String get categoryNameHint;

  /// No description provided for @categoryNameRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入分类名称'**
  String get categoryNameRequired;

  /// No description provided for @categoryNameDuplicate.
  ///
  /// In zh, this message translates to:
  /// **'分类名称已存在'**
  String get categoryNameDuplicate;

  /// No description provided for @categoryBadgeLabel.
  ///
  /// In zh, this message translates to:
  /// **'简写徽章'**
  String get categoryBadgeLabel;

  /// No description provided for @categoryBadgeHint.
  ///
  /// In zh, this message translates to:
  /// **'PROD'**
  String get categoryBadgeHint;

  /// No description provided for @categoryPortalUrlLabel.
  ///
  /// In zh, this message translates to:
  /// **'登录门户 URL（可选）'**
  String get categoryPortalUrlLabel;

  /// No description provided for @categoryPortalUrlHelper.
  ///
  /// In zh, this message translates to:
  /// **'绑定后可查看登录状态并一键登录'**
  String get categoryPortalUrlHelper;

  /// No description provided for @categoryNoteHint.
  ///
  /// In zh, this message translates to:
  /// **'如：用途说明、环境与域名备注'**
  String get categoryNoteHint;

  /// No description provided for @categoryColorLabel.
  ///
  /// In zh, this message translates to:
  /// **'主题标识色'**
  String get categoryColorLabel;

  /// No description provided for @categoryCreateButton.
  ///
  /// In zh, this message translates to:
  /// **'创建分类'**
  String get categoryCreateButton;

  /// No description provided for @categoryAddServiceMenu.
  ///
  /// In zh, this message translates to:
  /// **'添加服务'**
  String get categoryAddServiceMenu;

  /// No description provided for @categoryProbeMenu.
  ///
  /// In zh, this message translates to:
  /// **'检测状态'**
  String get categoryProbeMenu;

  /// No description provided for @categoryAuthPortalMenu.
  ///
  /// In zh, this message translates to:
  /// **'门户登录'**
  String get categoryAuthPortalMenu;

  /// No description provided for @categoryEditMenu.
  ///
  /// In zh, this message translates to:
  /// **'编辑分类'**
  String get categoryEditMenu;

  /// No description provided for @categoryDeleteMenu.
  ///
  /// In zh, this message translates to:
  /// **'删除分类'**
  String get categoryDeleteMenu;

  /// No description provided for @categoryEmptyServices.
  ///
  /// In zh, this message translates to:
  /// **'暂无服务'**
  String get categoryEmptyServices;

  /// No description provided for @serviceEditTitle.
  ///
  /// In zh, this message translates to:
  /// **'编辑服务'**
  String get serviceEditTitle;

  /// No description provided for @serviceAddTitle.
  ///
  /// In zh, this message translates to:
  /// **'添加服务'**
  String get serviceAddTitle;

  /// No description provided for @serviceCategoryLabel.
  ///
  /// In zh, this message translates to:
  /// **'所属分类'**
  String get serviceCategoryLabel;

  /// No description provided for @serviceNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'服务名称'**
  String get serviceNameLabel;

  /// No description provided for @serviceNameHint.
  ///
  /// In zh, this message translates to:
  /// **'如：监控面板 / 管理后台'**
  String get serviceNameHint;

  /// No description provided for @serviceNameRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入服务名称'**
  String get serviceNameRequired;

  /// No description provided for @serviceUrlLabel.
  ///
  /// In zh, this message translates to:
  /// **'服务 URL'**
  String get serviceUrlLabel;

  /// No description provided for @serviceNoteHint.
  ///
  /// In zh, this message translates to:
  /// **'如：用途说明、访问注意事项'**
  String get serviceNoteHint;

  /// No description provided for @serviceIconLabel.
  ///
  /// In zh, this message translates to:
  /// **'图标'**
  String get serviceIconLabel;

  /// No description provided for @serviceOpenModeLabel.
  ///
  /// In zh, this message translates to:
  /// **'打开方式'**
  String get serviceOpenModeLabel;

  /// No description provided for @serviceOpenModeInApp.
  ///
  /// In zh, this message translates to:
  /// **'内置工作台'**
  String get serviceOpenModeInApp;

  /// No description provided for @serviceOpenModeExternal.
  ///
  /// In zh, this message translates to:
  /// **'外部浏览器'**
  String get serviceOpenModeExternal;

  /// No description provided for @servicePreferDesktopTitle.
  ///
  /// In zh, this message translates to:
  /// **'默认使用桌面版'**
  String get servicePreferDesktopTitle;

  /// No description provided for @servicePreferDesktopSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'适合表格或宽栏较多的 Web 管理后台'**
  String get servicePreferDesktopSubtitle;

  /// No description provided for @servicePinnedTitle.
  ///
  /// In zh, this message translates to:
  /// **'置顶收藏并加入桌面快捷方式'**
  String get servicePinnedTitle;

  /// No description provided for @servicePinnedSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'长按桌面图标可直接打开前 4 个置顶服务'**
  String get servicePinnedSubtitle;

  /// No description provided for @serviceUrlCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制服务 URL'**
  String get serviceUrlCopied;

  /// No description provided for @serviceMovedToCategory.
  ///
  /// In zh, this message translates to:
  /// **'已移至 {categoryName}'**
  String serviceMovedToCategory(String categoryName);

  /// No description provided for @serviceMenuProbe.
  ///
  /// In zh, this message translates to:
  /// **'检测状态'**
  String get serviceMenuProbe;

  /// No description provided for @serviceMenuCopyUrl.
  ///
  /// In zh, this message translates to:
  /// **'复制地址'**
  String get serviceMenuCopyUrl;

  /// No description provided for @serviceMenuUnpin.
  ///
  /// In zh, this message translates to:
  /// **'取消置顶'**
  String get serviceMenuUnpin;

  /// No description provided for @serviceMenuPin.
  ///
  /// In zh, this message translates to:
  /// **'置顶收藏'**
  String get serviceMenuPin;

  /// No description provided for @serviceMenuEdit.
  ///
  /// In zh, this message translates to:
  /// **'编辑服务'**
  String get serviceMenuEdit;

  /// No description provided for @serviceMenuDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除服务'**
  String get serviceMenuDelete;

  /// No description provided for @probeStatusChecking.
  ///
  /// In zh, this message translates to:
  /// **'检测中…'**
  String get probeStatusChecking;

  /// No description provided for @probeStatusOkLatency.
  ///
  /// In zh, this message translates to:
  /// **'正常 {ms}ms'**
  String probeStatusOkLatency(int ms);

  /// No description provided for @probeStatusOk.
  ///
  /// In zh, this message translates to:
  /// **'正常'**
  String get probeStatusOk;

  /// No description provided for @probeStatusAuthLatency.
  ///
  /// In zh, this message translates to:
  /// **'待登录 {ms}ms'**
  String probeStatusAuthLatency(int ms);

  /// No description provided for @probeStatusAuth.
  ///
  /// In zh, this message translates to:
  /// **'待登录'**
  String get probeStatusAuth;

  /// No description provided for @probeStatusUnchecked.
  ///
  /// In zh, this message translates to:
  /// **'未检测'**
  String get probeStatusUnchecked;

  /// No description provided for @probeCertDays.
  ///
  /// In zh, this message translates to:
  /// **'TLS {days}天'**
  String probeCertDays(int days);

  /// No description provided for @probeCertExpiringDays.
  ///
  /// In zh, this message translates to:
  /// **'TLS 剩{days}天'**
  String probeCertExpiringDays(int days);

  /// No description provided for @probeCertError.
  ///
  /// In zh, this message translates to:
  /// **'TLS 异常'**
  String get probeCertError;

  /// No description provided for @workbenchNavigateAction.
  ///
  /// In zh, this message translates to:
  /// **'跳转'**
  String get workbenchNavigateAction;

  /// No description provided for @workbenchInvalidUrl.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效的 HTTP 或 HTTPS 网址'**
  String get workbenchInvalidUrl;

  /// No description provided for @workbenchSiteDataCleared.
  ///
  /// In zh, this message translates to:
  /// **'已清除 {host} 的站点 Cookie 与缓存数据'**
  String workbenchSiteDataCleared(String host);

  /// No description provided for @workbenchDownloading.
  ///
  /// In zh, this message translates to:
  /// **'正在下载文件…'**
  String get workbenchDownloading;

  /// No description provided for @workbenchDownloadFailed.
  ///
  /// In zh, this message translates to:
  /// **'下载失败：{error}'**
  String workbenchDownloadFailed(String error);

  /// No description provided for @workbenchUrlCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制当前页面地址'**
  String get workbenchUrlCopied;

  /// No description provided for @workbenchFindHint.
  ///
  /// In zh, this message translates to:
  /// **'页内查找文本…'**
  String get workbenchFindHint;

  /// No description provided for @workbenchFindPrev.
  ///
  /// In zh, this message translates to:
  /// **'上一处'**
  String get workbenchFindPrev;

  /// No description provided for @workbenchFindNext.
  ///
  /// In zh, this message translates to:
  /// **'下一处'**
  String get workbenchFindNext;

  /// No description provided for @workbenchCloseFind.
  ///
  /// In zh, this message translates to:
  /// **'关闭查找'**
  String get workbenchCloseFind;

  /// No description provided for @workbenchExportShareText.
  ///
  /// In zh, this message translates to:
  /// **'Pi Cloud 导出文件：{fileName}'**
  String workbenchExportShareText(String fileName);

  /// No description provided for @workbenchMinimizeTooltip.
  ///
  /// In zh, this message translates to:
  /// **'收起工作台'**
  String get workbenchMinimizeTooltip;

  /// No description provided for @workbenchFloatingTooltip.
  ///
  /// In zh, this message translates to:
  /// **'已打开的网页'**
  String get workbenchFloatingTooltip;

  /// No description provided for @floatingDockTooltipTerminals.
  ///
  /// In zh, this message translates to:
  /// **'后台终端会话'**
  String get floatingDockTooltipTerminals;

  /// No description provided for @floatingDockTooltipAll.
  ///
  /// In zh, this message translates to:
  /// **'后台活跃会话'**
  String get floatingDockTooltipAll;

  /// No description provided for @floatingDockSectionWeb.
  ///
  /// In zh, this message translates to:
  /// **'工作台页面（{count}）'**
  String floatingDockSectionWeb(int count);

  /// No description provided for @floatingDockSectionTerminal.
  ///
  /// In zh, this message translates to:
  /// **'终端会话（{count}）'**
  String floatingDockSectionTerminal(int count);

  /// No description provided for @floatingDockSummaryAll.
  ///
  /// In zh, this message translates to:
  /// **'后台活跃项（{count}）'**
  String floatingDockSummaryAll(int count);

  /// No description provided for @floatingDockCloseAllTerminalsTitle.
  ///
  /// In zh, this message translates to:
  /// **'关闭全部终端会话'**
  String get floatingDockCloseAllTerminalsTitle;

  /// No description provided for @floatingDockCloseAllTerminalsContent.
  ///
  /// In zh, this message translates to:
  /// **'将关闭当前 {count} 个终端会话，并断开仍在线的 SSH 连接与关联端口转发，是否继续？'**
  String floatingDockCloseAllTerminalsContent(int count);

  /// No description provided for @workbenchTabEvictedSingle.
  ///
  /// In zh, this message translates to:
  /// **'已达最大页面数（{maxTabs}），已自动关闭「{title}」'**
  String workbenchTabEvictedSingle(int maxTabs, String title);

  /// No description provided for @workbenchTabEvictedMultiple.
  ///
  /// In zh, this message translates to:
  /// **'已达最大页面数（{maxTabs}），已自动关闭 {count} 个旧页面'**
  String workbenchTabEvictedMultiple(int maxTabs, int count);

  /// No description provided for @workbenchFullscreenTooltip.
  ///
  /// In zh, this message translates to:
  /// **'全屏'**
  String get workbenchFullscreenTooltip;

  /// No description provided for @workbenchTabsTooltip.
  ///
  /// In zh, this message translates to:
  /// **'标签管理'**
  String get workbenchTabsTooltip;

  /// No description provided for @workbenchMoreTooltip.
  ///
  /// In zh, this message translates to:
  /// **'更多操作'**
  String get workbenchMoreTooltip;

  /// No description provided for @workbenchMenuBack.
  ///
  /// In zh, this message translates to:
  /// **'后退'**
  String get workbenchMenuBack;

  /// No description provided for @workbenchMenuForward.
  ///
  /// In zh, this message translates to:
  /// **'前进'**
  String get workbenchMenuForward;

  /// No description provided for @workbenchMenuHome.
  ///
  /// In zh, this message translates to:
  /// **'回到服务首页'**
  String get workbenchMenuHome;

  /// No description provided for @workbenchMenuFullscreenShort.
  ///
  /// In zh, this message translates to:
  /// **'全屏'**
  String get workbenchMenuFullscreenShort;

  /// No description provided for @workbenchMenuFindShort.
  ///
  /// In zh, this message translates to:
  /// **'查找'**
  String get workbenchMenuFindShort;

  /// No description provided for @workbenchMenuExternalShort.
  ///
  /// In zh, this message translates to:
  /// **'外部打开'**
  String get workbenchMenuExternalShort;

  /// No description provided for @workbenchMenuDesktopShort.
  ///
  /// In zh, this message translates to:
  /// **'桌面版'**
  String get workbenchMenuDesktopShort;

  /// No description provided for @workbenchMenuForceDarkShort.
  ///
  /// In zh, this message translates to:
  /// **'网页暗色'**
  String get workbenchMenuForceDarkShort;

  /// No description provided for @workbenchMenuUaShort.
  ///
  /// In zh, this message translates to:
  /// **'UA'**
  String get workbenchMenuUaShort;

  /// No description provided for @workbenchMenuUaDefaultShort.
  ///
  /// In zh, this message translates to:
  /// **'默认'**
  String get workbenchMenuUaDefaultShort;

  /// No description provided for @workbenchMenuAdBlockShort.
  ///
  /// In zh, this message translates to:
  /// **'屏蔽广告'**
  String get workbenchMenuAdBlockShort;

  /// No description provided for @workbenchMenuStateOn.
  ///
  /// In zh, this message translates to:
  /// **'开'**
  String get workbenchMenuStateOn;

  /// No description provided for @workbenchMenuStateOff.
  ///
  /// In zh, this message translates to:
  /// **'关'**
  String get workbenchMenuStateOff;

  /// No description provided for @workbenchMenuFindInPage.
  ///
  /// In zh, this message translates to:
  /// **'页内查找'**
  String get workbenchMenuFindInPage;

  /// No description provided for @workbenchMenuCopyUrl.
  ///
  /// In zh, this message translates to:
  /// **'复制当前链接'**
  String get workbenchMenuCopyUrl;

  /// No description provided for @workbenchMenuOpenExternal.
  ///
  /// In zh, this message translates to:
  /// **'在外部浏览器打开'**
  String get workbenchMenuOpenExternal;

  /// No description provided for @workbenchMenuClearSiteData.
  ///
  /// In zh, this message translates to:
  /// **'清除当前站点数据'**
  String get workbenchMenuClearSiteData;

  /// No description provided for @workbenchMenuCloseTab.
  ///
  /// In zh, this message translates to:
  /// **'关闭当前标签'**
  String get workbenchMenuCloseTab;

  /// No description provided for @tabSwitcherTitle.
  ///
  /// In zh, this message translates to:
  /// **'已打开标签（{count}）'**
  String tabSwitcherTitle(int count);

  /// No description provided for @tabSwitcherOpenService.
  ///
  /// In zh, this message translates to:
  /// **'打开服务'**
  String get tabSwitcherOpenService;

  /// No description provided for @tabSwitcherCloseAll.
  ///
  /// In zh, this message translates to:
  /// **'全部关闭'**
  String get tabSwitcherCloseAll;

  /// No description provided for @tabSwitcherCloseTooltip.
  ///
  /// In zh, this message translates to:
  /// **'关闭标签'**
  String get tabSwitcherCloseTooltip;

  /// No description provided for @settingsExportShareText.
  ///
  /// In zh, this message translates to:
  /// **'Pi Cloud 配置备份'**
  String get settingsExportShareText;

  /// No description provided for @settingsExportFailed.
  ///
  /// In zh, this message translates to:
  /// **'导出失败：{error}'**
  String settingsExportFailed(String error);

  /// No description provided for @settingsCopiedProfile.
  ///
  /// In zh, this message translates to:
  /// **'已复制配置 JSON'**
  String get settingsCopiedProfile;

  /// No description provided for @settingsClearCatalogTitle.
  ///
  /// In zh, this message translates to:
  /// **'清空服务目录'**
  String get settingsClearCatalogTitle;

  /// No description provided for @settingsClearCatalogContent.
  ///
  /// In zh, this message translates to:
  /// **'将删除所有分类与服务，建议先导出备份。'**
  String get settingsClearCatalogContent;

  /// No description provided for @settingsClearCatalogConfirm.
  ///
  /// In zh, this message translates to:
  /// **'确认清空'**
  String get settingsClearCatalogConfirm;

  /// No description provided for @settingsClearCatalogDone.
  ///
  /// In zh, this message translates to:
  /// **'已清空全部分类与服务配置'**
  String get settingsClearCatalogDone;

  /// No description provided for @settingsClearSessionsTitle.
  ///
  /// In zh, this message translates to:
  /// **'清除全部网页登录态'**
  String get settingsClearSessionsTitle;

  /// No description provided for @settingsClearSessionsContent.
  ///
  /// In zh, this message translates to:
  /// **'将清除内置浏览器的全部登录 Cookie，退出所有已登录的网页与面板。'**
  String get settingsClearSessionsContent;

  /// No description provided for @settingsClearSessionsConfirm.
  ///
  /// In zh, this message translates to:
  /// **'确认清除'**
  String get settingsClearSessionsConfirm;

  /// No description provided for @settingsClearSessionsDone.
  ///
  /// In zh, this message translates to:
  /// **'已清除全部网页登录态'**
  String get settingsClearSessionsDone;

  /// No description provided for @settingsEnableLockReason.
  ///
  /// In zh, this message translates to:
  /// **'验证身份以启用 Pi Cloud 应用锁'**
  String get settingsEnableLockReason;

  /// No description provided for @settingsNotificationPermissionDenied.
  ///
  /// In zh, this message translates to:
  /// **'未获得通知权限，系统可能在后台限制保活通知展示'**
  String get settingsNotificationPermissionDenied;

  /// No description provided for @settingsClearAllSessionsSub.
  ///
  /// In zh, this message translates to:
  /// **'清除内置浏览器 Cookie 并退出所有网页登录状态'**
  String get settingsClearAllSessionsSub;

  /// No description provided for @settingsSectionSecurity.
  ///
  /// In zh, this message translates to:
  /// **'安全与隐私'**
  String get settingsSectionSecurity;

  /// No description provided for @settingsBiometricTitle.
  ///
  /// In zh, this message translates to:
  /// **'生物识别 / 锁屏密码保护'**
  String get settingsBiometricTitle;

  /// No description provided for @settingsBiometricSub.
  ///
  /// In zh, this message translates to:
  /// **'打开应用或切回前台时校验身份'**
  String get settingsBiometricSub;

  /// No description provided for @settingsLockTimeoutTitle.
  ///
  /// In zh, this message translates to:
  /// **'切后台重新锁定延迟'**
  String get settingsLockTimeoutTitle;

  /// No description provided for @settingsLockImmediate.
  ///
  /// In zh, this message translates to:
  /// **'立即锁定'**
  String get settingsLockImmediate;

  /// No description provided for @settingsLock1Min.
  ///
  /// In zh, this message translates to:
  /// **'1 分钟'**
  String get settingsLock1Min;

  /// No description provided for @settingsLock5Min.
  ///
  /// In zh, this message translates to:
  /// **'5 分钟'**
  String get settingsLock5Min;

  /// No description provided for @settingsPrivacyTitle.
  ///
  /// In zh, this message translates to:
  /// **'后台防偷窥与禁止截屏'**
  String get settingsPrivacyTitle;

  /// No description provided for @settingsPrivacySub.
  ///
  /// In zh, this message translates to:
  /// **'切后台隐藏预览并禁止截屏'**
  String get settingsPrivacySub;

  /// No description provided for @settingsKeepAliveTitle.
  ///
  /// In zh, this message translates to:
  /// **'后台保活常驻通知'**
  String get settingsKeepAliveTitle;

  /// No description provided for @settingsKeepAliveSub.
  ///
  /// In zh, this message translates to:
  /// **'有活跃 SSH 会话或隧道时挂起前台通知防断连'**
  String get settingsKeepAliveSub;

  /// No description provided for @settingsSectionBackup.
  ///
  /// In zh, this message translates to:
  /// **'配置备份与恢复'**
  String get settingsSectionBackup;

  /// No description provided for @settingsExportFileTitle.
  ///
  /// In zh, this message translates to:
  /// **'导出配置'**
  String get settingsExportFileTitle;

  /// No description provided for @settingsExportFileSub.
  ///
  /// In zh, this message translates to:
  /// **'包含服务、域名、SSH、隧道、监控源与偏好设置，可选包含凭据'**
  String get settingsExportFileSub;

  /// No description provided for @settingsCopyProfileTitle.
  ///
  /// In zh, this message translates to:
  /// **'复制配置 JSON'**
  String get settingsCopyProfileTitle;

  /// No description provided for @settingsImportFileTitle.
  ///
  /// In zh, this message translates to:
  /// **'从文件导入'**
  String get settingsImportFileTitle;

  /// No description provided for @settingsImportFileSub.
  ///
  /// In zh, this message translates to:
  /// **'支持 v1 配置 JSON，含明文或加密凭据'**
  String get settingsImportFileSub;

  /// No description provided for @settingsPasteImportTitle.
  ///
  /// In zh, this message translates to:
  /// **'粘贴 JSON 导入'**
  String get settingsPasteImportTitle;

  /// No description provided for @settingsPasteImportSub.
  ///
  /// In zh, this message translates to:
  /// **'粘贴导出的配置 JSON 恢复数据'**
  String get settingsPasteImportSub;

  /// No description provided for @settingsExportSheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'导出配置'**
  String get settingsExportSheetTitle;

  /// No description provided for @settingsCopySheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'复制配置 JSON'**
  String get settingsCopySheetTitle;

  /// No description provided for @settingsExportIncludeSecretsTitle.
  ///
  /// In zh, this message translates to:
  /// **'包含密码与私钥'**
  String get settingsExportIncludeSecretsTitle;

  /// No description provided for @settingsExportIncludeSecretsSub.
  ///
  /// In zh, this message translates to:
  /// **'包含 SSH 密码与私钥、门户登录密码和唤醒 SecureON 密码'**
  String get settingsExportIncludeSecretsSub;

  /// No description provided for @settingsExportPassphraseLabel.
  ///
  /// In zh, this message translates to:
  /// **'加密口令（可选）'**
  String get settingsExportPassphraseLabel;

  /// No description provided for @settingsExportPassphraseHint.
  ///
  /// In zh, this message translates to:
  /// **'填写则加密凭据，留空按明文导出'**
  String get settingsExportPassphraseHint;

  /// No description provided for @settingsExportPassphraseConfirmLabel.
  ///
  /// In zh, this message translates to:
  /// **'确认加密口令'**
  String get settingsExportPassphraseConfirmLabel;

  /// No description provided for @settingsExportPassphraseMismatch.
  ///
  /// In zh, this message translates to:
  /// **'两次输入的加密口令不一致'**
  String get settingsExportPassphraseMismatch;

  /// No description provided for @settingsExportPlaintextWarning.
  ///
  /// In zh, this message translates to:
  /// **'未设口令会以明文导出密码和私钥，请妥善保管，不要公开分享或提交到代码仓库。'**
  String get settingsExportPlaintextWarning;

  /// No description provided for @settingsExportEncryptedInfo.
  ///
  /// In zh, this message translates to:
  /// **'凭据将通过 AES-256-GCM 加密，导入时需输入同一口令。'**
  String get settingsExportEncryptedInfo;

  /// No description provided for @settingsExportSaveLocalButton.
  ///
  /// In zh, this message translates to:
  /// **'保存到本地'**
  String get settingsExportSaveLocalButton;

  /// No description provided for @settingsExportShareButton.
  ///
  /// In zh, this message translates to:
  /// **'分享'**
  String get settingsExportShareButton;

  /// No description provided for @settingsExportCopyButton.
  ///
  /// In zh, this message translates to:
  /// **'复制 JSON'**
  String get settingsExportCopyButton;

  /// No description provided for @settingsExportSecretsAuthReason.
  ///
  /// In zh, this message translates to:
  /// **'验证身份以导出包含密码与私钥的配置'**
  String get settingsExportSecretsAuthReason;

  /// No description provided for @settingsClearCatalogSub.
  ///
  /// In zh, this message translates to:
  /// **'删除所有分类与服务'**
  String get settingsClearCatalogSub;

  /// No description provided for @settingsSectionTools.
  ///
  /// In zh, this message translates to:
  /// **'诊断与日志'**
  String get settingsSectionTools;

  /// No description provided for @settingsDiagnosticLogsTitle.
  ///
  /// In zh, this message translates to:
  /// **'应用诊断日志'**
  String get settingsDiagnosticLogsTitle;

  /// No description provided for @settingsDiagnosticLogsSub.
  ///
  /// In zh, this message translates to:
  /// **'查看并导出近期脱敏运行日志，方便排查问题'**
  String get settingsDiagnosticLogsSub;

  /// No description provided for @settingsSectionAppearance.
  ///
  /// In zh, this message translates to:
  /// **'外观'**
  String get settingsSectionAppearance;

  /// No description provided for @settingsSectionBrowser.
  ///
  /// In zh, this message translates to:
  /// **'内置浏览器'**
  String get settingsSectionBrowser;

  /// No description provided for @settingsSectionBackground.
  ///
  /// In zh, this message translates to:
  /// **'后台运行'**
  String get settingsSectionBackground;

  /// No description provided for @settingsSectionInteraction.
  ///
  /// In zh, this message translates to:
  /// **'交互'**
  String get settingsSectionInteraction;

  /// No description provided for @settingsLanguageTitle.
  ///
  /// In zh, this message translates to:
  /// **'应用语言'**
  String get settingsLanguageTitle;

  /// No description provided for @settingsLanguageSystem.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get settingsLanguageSystem;

  /// No description provided for @settingsLanguageZh.
  ///
  /// In zh, this message translates to:
  /// **'简体中文'**
  String get settingsLanguageZh;

  /// No description provided for @settingsLanguageEn.
  ///
  /// In zh, this message translates to:
  /// **'English'**
  String get settingsLanguageEn;

  /// No description provided for @settingsThemeModeTitle.
  ///
  /// In zh, this message translates to:
  /// **'主题外观'**
  String get settingsThemeModeTitle;

  /// No description provided for @settingsThemeSystem.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get settingsThemeSystem;

  /// No description provided for @settingsThemeLight.
  ///
  /// In zh, this message translates to:
  /// **'浅色'**
  String get settingsThemeLight;

  /// No description provided for @settingsThemeDark.
  ///
  /// In zh, this message translates to:
  /// **'深色'**
  String get settingsThemeDark;

  /// No description provided for @settingsThemeColorTitle.
  ///
  /// In zh, this message translates to:
  /// **'主题色调'**
  String get settingsThemeColorTitle;

  /// No description provided for @settingsReduceMotionTitle.
  ///
  /// In zh, this message translates to:
  /// **'禁用动画'**
  String get settingsReduceMotionTitle;

  /// No description provided for @settingsReduceMotionSub.
  ///
  /// In zh, this message translates to:
  /// **'关闭页面切换与弹窗过渡动画'**
  String get settingsReduceMotionSub;

  /// No description provided for @logViewerTitle.
  ///
  /// In zh, this message translates to:
  /// **'诊断日志'**
  String get logViewerTitle;

  /// No description provided for @logViewerNoCopy.
  ///
  /// In zh, this message translates to:
  /// **'当前没有可复制的日志'**
  String get logViewerNoCopy;

  /// No description provided for @logViewerCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制 {count} 条脱敏日志'**
  String logViewerCopied(int count);

  /// No description provided for @logViewerNoExport.
  ///
  /// In zh, this message translates to:
  /// **'当前没有可导出的日志'**
  String get logViewerNoExport;

  /// No description provided for @logViewerShareText.
  ///
  /// In zh, this message translates to:
  /// **'Pi Cloud 诊断日志（已脱敏）'**
  String get logViewerShareText;

  /// No description provided for @logViewerExportFailed.
  ///
  /// In zh, this message translates to:
  /// **'导出日志失败：{error}'**
  String logViewerExportFailed(String error);

  /// No description provided for @logViewerCopyTooltip.
  ///
  /// In zh, this message translates to:
  /// **'复制日志'**
  String get logViewerCopyTooltip;

  /// No description provided for @logViewerExportTooltip.
  ///
  /// In zh, this message translates to:
  /// **'导出日志文件'**
  String get logViewerExportTooltip;

  /// No description provided for @logViewerClearTooltip.
  ///
  /// In zh, this message translates to:
  /// **'清空缓冲'**
  String get logViewerClearTooltip;

  /// No description provided for @logViewerCleared.
  ///
  /// In zh, this message translates to:
  /// **'已清空诊断日志缓冲'**
  String get logViewerCleared;

  /// No description provided for @logViewerFilterHint.
  ///
  /// In zh, this message translates to:
  /// **'筛选模块、类名或报错关键词…'**
  String get logViewerFilterHint;

  /// No description provided for @logViewerEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无匹配的诊断日志'**
  String get logViewerEmpty;

  /// No description provided for @monitorRange1m.
  ///
  /// In zh, this message translates to:
  /// **'1 分钟'**
  String get monitorRange1m;

  /// No description provided for @monitorRange1h.
  ///
  /// In zh, this message translates to:
  /// **'1 小时'**
  String get monitorRange1h;

  /// No description provided for @monitorRange12h.
  ///
  /// In zh, this message translates to:
  /// **'12 小时'**
  String get monitorRange12h;

  /// No description provided for @monitorRange24h.
  ///
  /// In zh, this message translates to:
  /// **'24 小时'**
  String get monitorRange24h;

  /// No description provided for @monitorRange7d.
  ///
  /// In zh, this message translates to:
  /// **'7 天'**
  String get monitorRange7d;

  /// No description provided for @monitorRange30d.
  ///
  /// In zh, this message translates to:
  /// **'30 天'**
  String get monitorRange30d;

  /// No description provided for @monitorInvalidHubUrl.
  ///
  /// In zh, this message translates to:
  /// **'Beszel Hub 地址无效'**
  String get monitorInvalidHubUrl;

  /// No description provided for @monitorNeedLoginHistory.
  ///
  /// In zh, this message translates to:
  /// **'请先登录门户会话后查看历史趋势'**
  String get monitorNeedLoginHistory;

  /// No description provided for @monitorSessionExpiredView.
  ///
  /// In zh, this message translates to:
  /// **'登录会话已过期，请重新登录后查看'**
  String get monitorSessionExpiredView;

  /// No description provided for @monitorHistoryHttpFailed.
  ///
  /// In zh, this message translates to:
  /// **'拉取历史指标失败（HTTP {statusCode}）'**
  String monitorHistoryHttpFailed(int statusCode);

  /// No description provided for @monitorHistoryTimeout.
  ///
  /// In zh, this message translates to:
  /// **'请求历史趋势超时'**
  String get monitorHistoryTimeout;

  /// No description provided for @monitorHistoryFailed.
  ///
  /// In zh, this message translates to:
  /// **'拉取历史趋势失败：{error}'**
  String monitorHistoryFailed(String error);

  /// No description provided for @monitorNeedLoginRefresh.
  ///
  /// In zh, this message translates to:
  /// **'请先登录门户会话后刷新监控数据'**
  String get monitorNeedLoginRefresh;

  /// No description provided for @monitorSessionExpiredRefresh.
  ///
  /// In zh, this message translates to:
  /// **'登录会话已过期，请重新登录后刷新'**
  String get monitorSessionExpiredRefresh;

  /// No description provided for @monitorApiHttpError.
  ///
  /// In zh, this message translates to:
  /// **'Beszel API 返回 HTTP {statusCode}'**
  String monitorApiHttpError(int statusCode);

  /// No description provided for @monitorRequestTimeout.
  ///
  /// In zh, this message translates to:
  /// **'请求 Beszel 超时'**
  String get monitorRequestTimeout;

  /// No description provided for @monitorFetchFailed.
  ///
  /// In zh, this message translates to:
  /// **'拉取监控数据失败：{error}'**
  String monitorFetchFailed(String error);

  /// No description provided for @monitorUnconfiguredMsg.
  ///
  /// In zh, this message translates to:
  /// **'尚未配置 Beszel 监控源，请点击右上角设置或粘贴导入配置 JSON'**
  String get monitorUnconfiguredMsg;

  /// No description provided for @monitorSessionClearedMsg.
  ///
  /// In zh, this message translates to:
  /// **'会话已清除，请重新登录后刷新监控数据'**
  String get monitorSessionClearedMsg;

  /// No description provided for @monitorConfigureSshFirst.
  ///
  /// In zh, this message translates to:
  /// **'请先在「终端」页配置 SSH 主机'**
  String get monitorConfigureSshFirst;

  /// No description provided for @monitorPickSshHost.
  ///
  /// In zh, this message translates to:
  /// **'选择 {name} 对应的 SSH 主机'**
  String monitorPickSshHost(String name);

  /// No description provided for @monitorAutoPollTooltip.
  ///
  /// In zh, this message translates to:
  /// **'自动刷新策略'**
  String get monitorAutoPollTooltip;

  /// No description provided for @monitorAutoPollRealtime.
  ///
  /// In zh, this message translates to:
  /// **'实时流（每秒）'**
  String get monitorAutoPollRealtime;

  /// No description provided for @monitorAutoPollOff.
  ///
  /// In zh, this message translates to:
  /// **'关闭自动刷新'**
  String get monitorAutoPollOff;

  /// No description provided for @monitorAutoPoll10s.
  ///
  /// In zh, this message translates to:
  /// **'每 10 秒刷新'**
  String get monitorAutoPoll10s;

  /// No description provided for @monitorAutoPoll30s.
  ///
  /// In zh, this message translates to:
  /// **'每 30 秒刷新'**
  String get monitorAutoPoll30s;

  /// No description provided for @monitorAutoPoll60s.
  ///
  /// In zh, this message translates to:
  /// **'每 60 秒刷新'**
  String get monitorAutoPoll60s;

  /// No description provided for @monitorRefreshTooltip.
  ///
  /// In zh, this message translates to:
  /// **'刷新指标'**
  String get monitorRefreshTooltip;

  /// No description provided for @monitorSettingsTooltip.
  ///
  /// In zh, this message translates to:
  /// **'监控源设置'**
  String get monitorSettingsTooltip;

  /// No description provided for @monitorUnconfiguredTitle.
  ///
  /// In zh, this message translates to:
  /// **'尚未配置监控源'**
  String get monitorUnconfiguredTitle;

  /// No description provided for @monitorUnconfiguredDesc.
  ///
  /// In zh, this message translates to:
  /// **'填写 Beszel Hub 和登录门户地址，或粘贴配置 JSON 导入'**
  String get monitorUnconfiguredDesc;

  /// No description provided for @monitorManualConfig.
  ///
  /// In zh, this message translates to:
  /// **'手动配置监控源'**
  String get monitorManualConfig;

  /// No description provided for @monitorNoData.
  ///
  /// In zh, this message translates to:
  /// **'暂无服务器监控数据'**
  String get monitorNoData;

  /// No description provided for @monitorRefetch.
  ///
  /// In zh, this message translates to:
  /// **'重新拉取'**
  String get monitorRefetch;

  /// No description provided for @monitorNotSynced.
  ///
  /// In zh, this message translates to:
  /// **'尚未同步'**
  String get monitorNotSynced;

  /// No description provided for @monitorNotConfigured.
  ///
  /// In zh, this message translates to:
  /// **'未配置'**
  String get monitorNotConfigured;

  /// No description provided for @monitorOnlineCount.
  ///
  /// In zh, this message translates to:
  /// **'在线服务器 {online} / {total}'**
  String monitorOnlineCount(int online, int total);

  /// No description provided for @monitorServerTitle.
  ///
  /// In zh, this message translates to:
  /// **'服务器监控'**
  String get monitorServerTitle;

  /// No description provided for @monitorSyncedAt.
  ///
  /// In zh, this message translates to:
  /// **'同步时间 {time}'**
  String monitorSyncedAt(String time);

  /// No description provided for @monitorLiveSyncedAt.
  ///
  /// In zh, this message translates to:
  /// **'实时 {time}'**
  String monitorLiveSyncedAt(String time);

  /// No description provided for @monitorDataSource.
  ///
  /// In zh, this message translates to:
  /// **'数据源：{source}'**
  String monitorDataSource(String source);

  /// No description provided for @monitorLoginRequiredTitle.
  ///
  /// In zh, this message translates to:
  /// **'需要登录（{label}）'**
  String monitorLoginRequiredTitle(String label);

  /// No description provided for @monitorLoginRequiredFallback.
  ///
  /// In zh, this message translates to:
  /// **'请先登录门户，登录后下拉刷新即可查看服务器监控指标'**
  String get monitorLoginRequiredFallback;

  /// No description provided for @monitorOneTapLogin.
  ///
  /// In zh, this message translates to:
  /// **'一键登录'**
  String get monitorOneTapLogin;

  /// No description provided for @monitorFetchFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'监控数据拉取失败'**
  String get monitorFetchFailedTitle;

  /// No description provided for @monitorStatusOnline.
  ///
  /// In zh, this message translates to:
  /// **'在线'**
  String get monitorStatusOnline;

  /// No description provided for @monitorCardMeta.
  ///
  /// In zh, this message translates to:
  /// **'运行时长 {uptime}，网速 {bandwidth}'**
  String monitorCardMeta(String uptime, String bandwidth);

  /// No description provided for @monitorCardDirectionalMeta.
  ///
  /// In zh, this message translates to:
  /// **'运行时长 {uptime}，{traffic}'**
  String monitorCardDirectionalMeta(String uptime, String traffic);

  /// No description provided for @monitorRealtimeUnsupportedFallback.
  ///
  /// In zh, this message translates to:
  /// **'当前服务器离线或 Agent 版本低于 0.13.0，已切回 1 小时历史视图'**
  String get monitorRealtimeUnsupportedFallback;

  /// No description provided for @monitorRealtimeConnectTimeout.
  ///
  /// In zh, this message translates to:
  /// **'实时流等待超时，请点击重试或切换至历史趋势'**
  String get monitorRealtimeConnectTimeout;

  /// No description provided for @monitorMetricMemory.
  ///
  /// In zh, this message translates to:
  /// **'内存'**
  String get monitorMetricMemory;

  /// No description provided for @monitorMetricDisk.
  ///
  /// In zh, this message translates to:
  /// **'磁盘'**
  String get monitorMetricDisk;

  /// No description provided for @monitorActionBindSsh.
  ///
  /// In zh, this message translates to:
  /// **'关联 SSH'**
  String get monitorActionBindSsh;

  /// No description provided for @monitorActionOps.
  ///
  /// In zh, this message translates to:
  /// **'容器与服务'**
  String get monitorActionOps;

  /// No description provided for @monitorDetailBindSshTitle.
  ///
  /// In zh, this message translates to:
  /// **'为 {name} 关联 SSH 主机'**
  String monitorDetailBindSshTitle(String name);

  /// No description provided for @monitorDetailBindSshTooltip.
  ///
  /// In zh, this message translates to:
  /// **'关联 SSH 主机'**
  String get monitorDetailBindSshTooltip;

  /// No description provided for @monitorDetailRefreshTrendsTooltip.
  ///
  /// In zh, this message translates to:
  /// **'刷新趋势'**
  String get monitorDetailRefreshTrendsTooltip;

  /// No description provided for @monitorDetailCores.
  ///
  /// In zh, this message translates to:
  /// **' ({cores} 核)'**
  String monitorDetailCores(int cores);

  /// No description provided for @monitorDetailUptime.
  ///
  /// In zh, this message translates to:
  /// **'运行时长 {uptime}'**
  String monitorDetailUptime(String uptime);

  /// No description provided for @monitorDetailLinkedHost.
  ///
  /// In zh, this message translates to:
  /// **'关联主机：{host}'**
  String monitorDetailLinkedHost(String host);

  /// No description provided for @monitorDetailUnboundHost.
  ///
  /// In zh, this message translates to:
  /// **'未自动匹配（点击下方按钮关联）'**
  String get monitorDetailUnboundHost;

  /// No description provided for @monitorChartCpuTitle.
  ///
  /// In zh, this message translates to:
  /// **'CPU 使用率（滑动查看任意时刻）'**
  String get monitorChartCpuTitle;

  /// No description provided for @monitorChartMemoryTitle.
  ///
  /// In zh, this message translates to:
  /// **'内存使用率'**
  String get monitorChartMemoryTitle;

  /// No description provided for @monitorChartDiskTitle.
  ///
  /// In zh, this message translates to:
  /// **'磁盘使用率'**
  String get monitorChartDiskTitle;

  /// No description provided for @monitorChartNetTitle.
  ///
  /// In zh, this message translates to:
  /// **'网络吞吐'**
  String get monitorChartNetTitle;

  /// No description provided for @monitorNetUpload.
  ///
  /// In zh, this message translates to:
  /// **'上传'**
  String get monitorNetUpload;

  /// No description provided for @monitorNetDownload.
  ///
  /// In zh, this message translates to:
  /// **'下载'**
  String get monitorNetDownload;

  /// No description provided for @monitorNetTrafficEstimateTitle.
  ///
  /// In zh, this message translates to:
  /// **'{range}流量估算'**
  String monitorNetTrafficEstimateTitle(String range);

  /// No description provided for @monitorNetTrafficTotal.
  ///
  /// In zh, this message translates to:
  /// **'合计 {total}'**
  String monitorNetTrafficTotal(String total);

  /// No description provided for @monitorChartDualAvgPeak.
  ///
  /// In zh, this message translates to:
  /// **'↓ 均值 {downAvg} / 峰值 {downPeak}  ↑ 均值 {upAvg} / 峰值 {upPeak} {unit}'**
  String monitorChartDualAvgPeak(
    String downAvg,
    String downPeak,
    String upAvg,
    String upPeak,
    String unit,
  );

  /// No description provided for @monitorContainersTitle.
  ///
  /// In zh, this message translates to:
  /// **'容器资源占用（Beszel 采集，{count} 个）'**
  String monitorContainersTitle(int count);

  /// No description provided for @monitorContainerMemoryValue.
  ///
  /// In zh, this message translates to:
  /// **'内存 {value}'**
  String monitorContainerMemoryValue(String value);

  /// No description provided for @monitorContainerNetworkIdle.
  ///
  /// In zh, this message translates to:
  /// **'网络 0 B/s'**
  String get monitorContainerNetworkIdle;

  /// No description provided for @monitorContainerNetworkValue.
  ///
  /// In zh, this message translates to:
  /// **'网络 {value}'**
  String monitorContainerNetworkValue(String value);

  /// No description provided for @monitorContainerSortTooltip.
  ///
  /// In zh, this message translates to:
  /// **'容器排序方式'**
  String get monitorContainerSortTooltip;

  /// No description provided for @monitorContainerSortName.
  ///
  /// In zh, this message translates to:
  /// **'按名称'**
  String get monitorContainerSortName;

  /// No description provided for @monitorContainerSortNet.
  ///
  /// In zh, this message translates to:
  /// **'按网络'**
  String get monitorContainerSortNet;

  /// No description provided for @monitorContainerSortMemory.
  ///
  /// In zh, this message translates to:
  /// **'按内存'**
  String get monitorContainerSortMemory;

  /// No description provided for @monitorContainerSortCpu.
  ///
  /// In zh, this message translates to:
  /// **'按 CPU'**
  String get monitorContainerSortCpu;

  /// No description provided for @monitorRelatedServicesTitle.
  ///
  /// In zh, this message translates to:
  /// **'关联分类服务（{category}）'**
  String monitorRelatedServicesTitle(String category);

  /// No description provided for @monitorConfigTitle.
  ///
  /// In zh, this message translates to:
  /// **'监控源设置'**
  String get monitorConfigTitle;

  /// No description provided for @monitorConfigDesc.
  ///
  /// In zh, this message translates to:
  /// **'配置 Beszel Hub 地址及对应的登录门户，保存后将自动刷新监控数据。'**
  String get monitorConfigDesc;

  /// No description provided for @monitorConfigHubLabel.
  ///
  /// In zh, this message translates to:
  /// **'Beszel Hub 地址'**
  String get monitorConfigHubLabel;

  /// No description provided for @monitorConfigPortalLabel.
  ///
  /// In zh, this message translates to:
  /// **'对应登录门户地址'**
  String get monitorConfigPortalLabel;

  /// No description provided for @monitorConfigSave.
  ///
  /// In zh, this message translates to:
  /// **'保存设置'**
  String get monitorConfigSave;

  /// No description provided for @monitorChartCurrent.
  ///
  /// In zh, this message translates to:
  /// **'当前 {value} {unit}'**
  String monitorChartCurrent(String value, String unit);

  /// No description provided for @monitorChartAvgPeak.
  ///
  /// In zh, this message translates to:
  /// **'均值 {avg} {unit} / 峰值 {peak} {unit}'**
  String monitorChartAvgPeak(String avg, String peak, String unit);

  /// No description provided for @monitorChartNoSamples.
  ///
  /// In zh, this message translates to:
  /// **'暂无历史采样点'**
  String get monitorChartNoSamples;

  /// No description provided for @toolsTabTls.
  ///
  /// In zh, this message translates to:
  /// **'TLS 证书'**
  String get toolsTabTls;

  /// No description provided for @toolsTabLan.
  ///
  /// In zh, this message translates to:
  /// **'局域网拓扑'**
  String get toolsTabLan;

  /// No description provided for @toolsTabRdap.
  ///
  /// In zh, this message translates to:
  /// **'WHOIS / RDAP'**
  String get toolsTabRdap;

  /// No description provided for @toolsTabIpCoffee.
  ///
  /// In zh, this message translates to:
  /// **'IP 深度检测'**
  String get toolsTabIpCoffee;

  /// No description provided for @toolsTabTcpPingPe.
  ///
  /// In zh, this message translates to:
  /// **'全球测通'**
  String get toolsTabTcpPingPe;

  /// No description provided for @toolsTabPingPe.
  ///
  /// In zh, this message translates to:
  /// **'全球 Ping'**
  String get toolsTabPingPe;

  /// No description provided for @toolsTabItDog.
  ///
  /// In zh, this message translates to:
  /// **'多线测通'**
  String get toolsTabItDog;

  /// No description provided for @toolsTabDnsChecker.
  ///
  /// In zh, this message translates to:
  /// **'DNS 传播'**
  String get toolsTabDnsChecker;

  /// No description provided for @toolsTabCloudflareSpeed.
  ///
  /// In zh, this message translates to:
  /// **'网络测速'**
  String get toolsTabCloudflareSpeed;

  /// No description provided for @toolsTabBgpTools.
  ///
  /// In zh, this message translates to:
  /// **'BGP 路由'**
  String get toolsTabBgpTools;

  /// No description provided for @toolsTabCheckHost.
  ///
  /// In zh, this message translates to:
  /// **'全球综合检测'**
  String get toolsTabCheckHost;

  /// No description provided for @toolsTabHttp3Check.
  ///
  /// In zh, this message translates to:
  /// **'HTTP/3 检测'**
  String get toolsTabHttp3Check;

  /// No description provided for @toolsTabTestIpv6.
  ///
  /// In zh, this message translates to:
  /// **'IPv6 自检'**
  String get toolsTabTestIpv6;

  /// No description provided for @toolsTabIpLeak.
  ///
  /// In zh, this message translates to:
  /// **'泄露检测'**
  String get toolsTabIpLeak;

  /// No description provided for @toolsSectionLocal.
  ///
  /// In zh, this message translates to:
  /// **'本地诊断'**
  String get toolsSectionLocal;

  /// No description provided for @toolsSectionOnline.
  ///
  /// In zh, this message translates to:
  /// **'在线检测'**
  String get toolsSectionOnline;

  /// No description provided for @toolsCardTcpingDesc.
  ///
  /// In zh, this message translates to:
  /// **'端口连通与延迟测速'**
  String get toolsCardTcpingDesc;

  /// No description provided for @toolsCardDnsDesc.
  ///
  /// In zh, this message translates to:
  /// **'多解析器同屏对比与 DoH'**
  String get toolsCardDnsDesc;

  /// No description provided for @toolsCardTlsDesc.
  ///
  /// In zh, this message translates to:
  /// **'证书有效期与信任链'**
  String get toolsCardTlsDesc;

  /// No description provided for @toolsCardLanDesc.
  ///
  /// In zh, this message translates to:
  /// **'本机网卡、网关链路与设备扫描'**
  String get toolsCardLanDesc;

  /// No description provided for @toolsCardRdapDesc.
  ///
  /// In zh, this message translates to:
  /// **'域名到期、IP 归属与 ASN 查询'**
  String get toolsCardRdapDesc;

  /// No description provided for @toolsCardIpCoffeeDesc.
  ///
  /// In zh, this message translates to:
  /// **'分流、纯净度与泄露检测'**
  String get toolsCardIpCoffeeDesc;

  /// No description provided for @toolsCardTcpPingPeDesc.
  ///
  /// In zh, this message translates to:
  /// **'全球多地 TCP 端口测通'**
  String get toolsCardTcpPingPeDesc;

  /// No description provided for @toolsCardPingPeDesc.
  ///
  /// In zh, this message translates to:
  /// **'全球多地 ICMP 与 MTR 测通'**
  String get toolsCardPingPeDesc;

  /// No description provided for @toolsCardItDogDesc.
  ///
  /// In zh, this message translates to:
  /// **'中国多运营商多地延迟测试'**
  String get toolsCardItDogDesc;

  /// No description provided for @toolsCardDnsCheckerDesc.
  ///
  /// In zh, this message translates to:
  /// **'全球多地 DNS 解析生效查询'**
  String get toolsCardDnsCheckerDesc;

  /// No description provided for @toolsCardCloudflareSpeedDesc.
  ///
  /// In zh, this message translates to:
  /// **'出口上下行带宽与抖动测试'**
  String get toolsCardCloudflareSpeedDesc;

  /// No description provided for @toolsCardBgpToolsDesc.
  ///
  /// In zh, this message translates to:
  /// **'IP 前缀、ASN 与上游路由查询'**
  String get toolsCardBgpToolsDesc;

  /// No description provided for @toolsCardCheckHostDesc.
  ///
  /// In zh, this message translates to:
  /// **'全球多地 HTTP / Ping / TCP'**
  String get toolsCardCheckHostDesc;

  /// No description provided for @toolsCardHttp3CheckDesc.
  ///
  /// In zh, this message translates to:
  /// **'HTTP/3 与 QUIC 支持检测'**
  String get toolsCardHttp3CheckDesc;

  /// No description provided for @toolsCardTestIpv6Desc.
  ///
  /// In zh, this message translates to:
  /// **'双栈连通性与延迟对比'**
  String get toolsCardTestIpv6Desc;

  /// No description provided for @toolsCardIpLeakDesc.
  ///
  /// In zh, this message translates to:
  /// **'DNS 与 WebRTC 泄露排查'**
  String get toolsCardIpLeakDesc;

  /// No description provided for @toolsOpenTcpPingPeAction.
  ///
  /// In zh, this message translates to:
  /// **'全球测通'**
  String get toolsOpenTcpPingPeAction;

  /// No description provided for @toolsWebHomeTooltip.
  ///
  /// In zh, this message translates to:
  /// **'回到工具首页'**
  String get toolsWebHomeTooltip;

  /// No description provided for @toolsInvalidHostPort.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效的主机地址和端口（1-65535）'**
  String get toolsInvalidHostPort;

  /// No description provided for @toolsDomainRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入要查询的域名'**
  String get toolsDomainRequired;

  /// No description provided for @toolsInvalidDomainPort.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效域名与端口（1-65535）'**
  String get toolsInvalidDomainPort;

  /// No description provided for @toolsPickTargetTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择目标'**
  String get toolsPickTargetTitle;

  /// No description provided for @toolsSshHostsGroup.
  ///
  /// In zh, this message translates to:
  /// **'SSH 主机'**
  String get toolsSshHostsGroup;

  /// No description provided for @toolsSavedServicesGroup.
  ///
  /// In zh, this message translates to:
  /// **'已配置服务'**
  String get toolsSavedServicesGroup;

  /// No description provided for @toolsCopiedItem.
  ///
  /// In zh, this message translates to:
  /// **'已复制{label}'**
  String toolsCopiedItem(String label);

  /// No description provided for @toolsPublicIpCardTitle.
  ///
  /// In zh, this message translates to:
  /// **'当前出口网络信息'**
  String get toolsPublicIpCardTitle;

  /// No description provided for @toolsPublicIpTapExpand.
  ///
  /// In zh, this message translates to:
  /// **'当前出口 IP（点击展开详情）'**
  String get toolsPublicIpTapExpand;

  /// No description provided for @toolsPublicIpTapCollapse.
  ///
  /// In zh, this message translates to:
  /// **'当前出口 IP（点击收起）'**
  String get toolsPublicIpTapCollapse;

  /// No description provided for @toolsPublicIpLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在检测出口 IP…'**
  String get toolsPublicIpLoading;

  /// No description provided for @toolsDeepCheckShort.
  ///
  /// In zh, this message translates to:
  /// **'深度检测'**
  String get toolsDeepCheckShort;

  /// No description provided for @toolsCopyPublicIpTooltip.
  ///
  /// In zh, this message translates to:
  /// **'复制公网 IP'**
  String get toolsCopyPublicIpTooltip;

  /// No description provided for @toolsPublicIpLabel.
  ///
  /// In zh, this message translates to:
  /// **'出口 IP'**
  String get toolsPublicIpLabel;

  /// No description provided for @toolsLocationLabel.
  ///
  /// In zh, this message translates to:
  /// **'归属地'**
  String get toolsLocationLabel;

  /// No description provided for @toolsIspLabel.
  ///
  /// In zh, this message translates to:
  /// **'运营商'**
  String get toolsIspLabel;

  /// No description provided for @toolsQueryLatencyLabel.
  ///
  /// In zh, this message translates to:
  /// **'查询耗时'**
  String get toolsQueryLatencyLabel;

  /// No description provided for @toolsDataSourceLabel.
  ///
  /// In zh, this message translates to:
  /// **'数据源'**
  String get toolsDataSourceLabel;

  /// No description provided for @toolsTargetHostLabel.
  ///
  /// In zh, this message translates to:
  /// **'目标域名或 IP'**
  String get toolsTargetHostLabel;

  /// No description provided for @toolsPickTargetButton.
  ///
  /// In zh, this message translates to:
  /// **'选择目标'**
  String get toolsPickTargetButton;

  /// No description provided for @toolsCountTimes.
  ///
  /// In zh, this message translates to:
  /// **'{count} 次'**
  String toolsCountTimes(int count);

  /// No description provided for @toolsStartButton.
  ///
  /// In zh, this message translates to:
  /// **'开始'**
  String get toolsStartButton;

  /// No description provided for @toolsTcpingSummaryTitle.
  ///
  /// In zh, this message translates to:
  /// **'统计汇总（{host}:{port}）'**
  String toolsTcpingSummaryTitle(String host, int port);

  /// No description provided for @toolsSuccessRateLabel.
  ///
  /// In zh, this message translates to:
  /// **'成功率'**
  String get toolsSuccessRateLabel;

  /// No description provided for @toolsPacketLossSuffix.
  ///
  /// In zh, this message translates to:
  /// **'（丢包 {percent}%）'**
  String toolsPacketLossSuffix(String percent);

  /// No description provided for @toolsLatencyDistLabel.
  ///
  /// In zh, this message translates to:
  /// **'延迟分布'**
  String get toolsLatencyDistLabel;

  /// No description provided for @toolsAllFailed.
  ///
  /// In zh, this message translates to:
  /// **'全部失败'**
  String get toolsAllFailed;

  /// No description provided for @toolsLatencyMinAvgMax.
  ///
  /// In zh, this message translates to:
  /// **'最小 {min} ms / 平均 {avg} ms / 最大 {max} ms'**
  String toolsLatencyMinAvgMax(int min, String avg, int max);

  /// No description provided for @toolsTcpHandshakeSeq.
  ///
  /// In zh, this message translates to:
  /// **'第 {seq} 次 TCP 握手'**
  String toolsTcpHandshakeSeq(int seq);

  /// No description provided for @toolsFailed.
  ///
  /// In zh, this message translates to:
  /// **'失败'**
  String get toolsFailed;

  /// No description provided for @toolsDnsDomainLabel.
  ///
  /// In zh, this message translates to:
  /// **'查询域名'**
  String get toolsDnsDomainLabel;

  /// No description provided for @toolsAliDns.
  ///
  /// In zh, this message translates to:
  /// **'阿里云 DoH'**
  String get toolsAliDns;

  /// No description provided for @toolsDnspodDns.
  ///
  /// In zh, this message translates to:
  /// **'腾讯 DoH'**
  String get toolsDnspodDns;

  /// No description provided for @toolsDnsSelectResolver.
  ///
  /// In zh, this message translates to:
  /// **'请至少选择一个 DNS 解析器'**
  String get toolsDnsSelectResolver;

  /// No description provided for @toolsDnsChipSystem.
  ///
  /// In zh, this message translates to:
  /// **'系统 DNS'**
  String get toolsDnsChipSystem;

  /// No description provided for @toolsDnsCompareConsistent.
  ///
  /// In zh, this message translates to:
  /// **'各解析器结果完全一致'**
  String get toolsDnsCompareConsistent;

  /// No description provided for @toolsDnsCompareDivergent.
  ///
  /// In zh, this message translates to:
  /// **'检测到解析差异（注意缓存或分流）'**
  String get toolsDnsCompareDivergent;

  /// No description provided for @toolsDnsCompareSingleSource.
  ///
  /// In zh, this message translates to:
  /// **'单源查询结果'**
  String get toolsDnsCompareSingleSource;

  /// No description provided for @toolsDnsCompareMeta.
  ///
  /// In zh, this message translates to:
  /// **'成功 {succeeded}/{total}，最快 {fastest}（{ms} ms）'**
  String toolsDnsCompareMeta(int succeeded, int total, String fastest, int ms);

  /// No description provided for @toolsDnsDivergentBadge.
  ///
  /// In zh, this message translates to:
  /// **'差异'**
  String get toolsDnsDivergentBadge;

  /// No description provided for @toolsDnsUnsupportedType.
  ///
  /// In zh, this message translates to:
  /// **'不支持'**
  String get toolsDnsUnsupportedType;

  /// No description provided for @toolsDnsSystemOnlyHint.
  ///
  /// In zh, this message translates to:
  /// **'系统 DNS 仅支持 A 与 AAAA 记录'**
  String get toolsDnsSystemOnlyHint;

  /// No description provided for @toolsDnsSingleOnlyAction.
  ///
  /// In zh, this message translates to:
  /// **'切回单源'**
  String get toolsDnsSingleOnlyAction;

  /// No description provided for @toolsDnsSelectAllAction.
  ///
  /// In zh, this message translates to:
  /// **'全选对比'**
  String get toolsDnsSelectAllAction;

  /// No description provided for @toolsDnsCompareButton.
  ///
  /// In zh, this message translates to:
  /// **'对比查询'**
  String get toolsDnsCompareButton;

  /// No description provided for @toolsQueryButton.
  ///
  /// In zh, this message translates to:
  /// **'查询'**
  String get toolsQueryButton;

  /// No description provided for @toolsDnsNoRecords.
  ///
  /// In zh, this message translates to:
  /// **'未查询到对应解析记录'**
  String get toolsDnsNoRecords;

  /// No description provided for @toolsCopyRecordTooltip.
  ///
  /// In zh, this message translates to:
  /// **'复制记录值'**
  String get toolsCopyRecordTooltip;

  /// No description provided for @toolsDnsResultLabel.
  ///
  /// In zh, this message translates to:
  /// **'解析结果'**
  String get toolsDnsResultLabel;

  /// No description provided for @toolsTlsDomainLabel.
  ///
  /// In zh, this message translates to:
  /// **'HTTPS 域名'**
  String get toolsTlsDomainLabel;

  /// No description provided for @toolsCheckCertButton.
  ///
  /// In zh, this message translates to:
  /// **'检查证书'**
  String get toolsCheckCertButton;

  /// No description provided for @toolsCertExpired.
  ///
  /// In zh, this message translates to:
  /// **'已过期'**
  String get toolsCertExpired;

  /// No description provided for @toolsCertDaysRemaining.
  ///
  /// In zh, this message translates to:
  /// **'剩余 {days} 天'**
  String toolsCertDaysRemaining(int days);

  /// No description provided for @toolsTrustChainLabel.
  ///
  /// In zh, this message translates to:
  /// **'信任链状态'**
  String get toolsTrustChainLabel;

  /// No description provided for @toolsTrustedBySystem.
  ///
  /// In zh, this message translates to:
  /// **'系统受信任'**
  String get toolsTrustedBySystem;

  /// No description provided for @toolsUntrustedOrSelfSigned.
  ///
  /// In zh, this message translates to:
  /// **'不受系统信任 / 自签名'**
  String get toolsUntrustedOrSelfSigned;

  /// No description provided for @toolsHandshakeLatencyLabel.
  ///
  /// In zh, this message translates to:
  /// **'握手耗时'**
  String get toolsHandshakeLatencyLabel;

  /// No description provided for @toolsValidFromLabel.
  ///
  /// In zh, this message translates to:
  /// **'生效时间'**
  String get toolsValidFromLabel;

  /// No description provided for @toolsValidUntilLabel.
  ///
  /// In zh, this message translates to:
  /// **'过期时间'**
  String get toolsValidUntilLabel;

  /// No description provided for @toolsSubjectLabel.
  ///
  /// In zh, this message translates to:
  /// **'主体'**
  String get toolsSubjectLabel;

  /// No description provided for @toolsIssuerLabel.
  ///
  /// In zh, this message translates to:
  /// **'颁发机构'**
  String get toolsIssuerLabel;

  /// No description provided for @toolsSha1Label.
  ///
  /// In zh, this message translates to:
  /// **'SHA-1 指纹'**
  String get toolsSha1Label;

  /// No description provided for @toolsPublicIpError.
  ///
  /// In zh, this message translates to:
  /// **'无法获取出口 IP 信息：{error}'**
  String toolsPublicIpError(String error);

  /// No description provided for @toolsUnknownLocation.
  ///
  /// In zh, this message translates to:
  /// **'未知地区'**
  String get toolsUnknownLocation;

  /// No description provided for @toolsUnknownIsp.
  ///
  /// In zh, this message translates to:
  /// **'未知运营商'**
  String get toolsUnknownIsp;

  /// No description provided for @toolsConnectTimeoutSec.
  ///
  /// In zh, this message translates to:
  /// **'连接超时 ({seconds}s)'**
  String toolsConnectTimeoutSec(int seconds);

  /// No description provided for @toolsInvalidDomain.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效域名'**
  String get toolsInvalidDomain;

  /// No description provided for @toolsSystemDefaultDns.
  ///
  /// In zh, this message translates to:
  /// **'系统默认 DNS'**
  String get toolsSystemDefaultDns;

  /// No description provided for @toolsDohHttpError.
  ///
  /// In zh, this message translates to:
  /// **'DoH 返回 HTTP {statusCode}'**
  String toolsDohHttpError(int statusCode);

  /// No description provided for @toolsNoTlsCert.
  ///
  /// In zh, this message translates to:
  /// **'目标主机未返回 TLS 证书'**
  String get toolsNoTlsCert;

  /// No description provided for @toolsLanInvalidSubnet.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效的 IPv4 /24 网段（如 192.168.1）'**
  String get toolsLanInvalidSubnet;

  /// No description provided for @toolsLanInvalidPorts.
  ///
  /// In zh, this message translates to:
  /// **'请至少输入一个有效端口号（1-65535）'**
  String get toolsLanInvalidPorts;

  /// No description provided for @toolsLanTypeWifi.
  ///
  /// In zh, this message translates to:
  /// **'Wi-Fi'**
  String get toolsLanTypeWifi;

  /// No description provided for @toolsLanTypeEthernet.
  ///
  /// In zh, this message translates to:
  /// **'有线'**
  String get toolsLanTypeEthernet;

  /// No description provided for @toolsLanTypeCellular.
  ///
  /// In zh, this message translates to:
  /// **'蜂窝'**
  String get toolsLanTypeCellular;

  /// No description provided for @toolsLanTypeOther.
  ///
  /// In zh, this message translates to:
  /// **'其他'**
  String get toolsLanTypeOther;

  /// No description provided for @toolsLanUseSubnet.
  ///
  /// In zh, this message translates to:
  /// **'扫此网段'**
  String get toolsLanUseSubnet;

  /// No description provided for @toolsLanSelfBadge.
  ///
  /// In zh, this message translates to:
  /// **'本机'**
  String get toolsLanSelfBadge;

  /// No description provided for @toolsLanInterfacesSection.
  ///
  /// In zh, this message translates to:
  /// **'本机活跃网卡（{count}）'**
  String toolsLanInterfacesSection(int count);

  /// No description provided for @toolsLanShowLinkLocal.
  ///
  /// In zh, this message translates to:
  /// **'含 fe80 链路本地'**
  String get toolsLanShowLinkLocal;

  /// No description provided for @toolsLanNoInterfaces.
  ///
  /// In zh, this message translates to:
  /// **'未检测到活跃网络接口'**
  String get toolsLanNoInterfaces;

  /// No description provided for @toolsLanScanSection.
  ///
  /// In zh, this message translates to:
  /// **'局域网 /24 设备快查'**
  String get toolsLanScanSection;

  /// No description provided for @toolsLanSubnetLabel.
  ///
  /// In zh, this message translates to:
  /// **'目标网段前缀'**
  String get toolsLanSubnetLabel;

  /// No description provided for @toolsLanPortsLabel.
  ///
  /// In zh, this message translates to:
  /// **'探测端口（逗号分隔）'**
  String get toolsLanPortsLabel;

  /// No description provided for @toolsLanPresetCommon.
  ///
  /// In zh, this message translates to:
  /// **'常用运维'**
  String get toolsLanPresetCommon;

  /// No description provided for @toolsLanPresetWeb.
  ///
  /// In zh, this message translates to:
  /// **'Web 管理'**
  String get toolsLanPresetWeb;

  /// No description provided for @toolsLanTcpProbeNote.
  ///
  /// In zh, this message translates to:
  /// **'通过常见端口 TCP 握手探测，未开放目标端口的设备不会检出'**
  String get toolsLanTcpProbeNote;

  /// No description provided for @toolsLanStartScan.
  ///
  /// In zh, this message translates to:
  /// **'开始扫描'**
  String get toolsLanStartScan;

  /// No description provided for @toolsLanScanProgress.
  ///
  /// In zh, this message translates to:
  /// **'扫描中 {scanned}/{total}，已发现 {found} 台设备'**
  String toolsLanScanProgress(int scanned, int total, int found);

  /// No description provided for @toolsLanScanStopped.
  ///
  /// In zh, this message translates to:
  /// **'已停止（{scanned}/{total}），已发现 {found} 台设备'**
  String toolsLanScanStopped(int scanned, int total, int found);

  /// No description provided for @toolsLanScanFinished.
  ///
  /// In zh, this message translates to:
  /// **'扫描完成，共发现 {found} 台开放目标端口的设备'**
  String toolsLanScanFinished(int found);

  /// No description provided for @toolsLanHijackedPortsNotice.
  ///
  /// In zh, this message translates to:
  /// **'疑似被路由或代理劫持，已自动跳过端口：{ports}'**
  String toolsLanHijackedPortsNotice(String ports);

  /// No description provided for @toolsLanNoDevicesFound.
  ///
  /// In zh, this message translates to:
  /// **'未在该网段发现开放目标端口的设备，可尝试更换网段或补充探测端口'**
  String get toolsLanNoDevicesFound;

  /// No description provided for @toolsLanViewList.
  ///
  /// In zh, this message translates to:
  /// **'列表视图'**
  String get toolsLanViewList;

  /// No description provided for @toolsLanViewTopology.
  ///
  /// In zh, this message translates to:
  /// **'拓扑视图'**
  String get toolsLanViewTopology;

  /// No description provided for @toolsLanThisDevice.
  ///
  /// In zh, this message translates to:
  /// **'本机设备'**
  String get toolsLanThisDevice;

  /// No description provided for @toolsLanActiveInterfacesCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个活跃网卡'**
  String toolsLanActiveInterfacesCount(int count);

  /// No description provided for @toolsLanDefaultInterfaceBadge.
  ///
  /// In zh, this message translates to:
  /// **'默认'**
  String get toolsLanDefaultInterfaceBadge;

  /// No description provided for @toolsLanGatewayLabel.
  ///
  /// In zh, this message translates to:
  /// **'网关'**
  String get toolsLanGatewayLabel;

  /// No description provided for @toolsLanSystemGatewayBadge.
  ///
  /// In zh, this message translates to:
  /// **'默认网关'**
  String get toolsLanSystemGatewayBadge;

  /// No description provided for @toolsLanInferredGatewayBadge.
  ///
  /// In zh, this message translates to:
  /// **'推测网关'**
  String get toolsLanInferredGatewayBadge;

  /// No description provided for @toolsLanSubnetHubLabel.
  ///
  /// In zh, this message translates to:
  /// **'目标网段'**
  String get toolsLanSubnetHubLabel;

  /// No description provided for @toolsLanDnsLabel.
  ///
  /// In zh, this message translates to:
  /// **'DNS'**
  String get toolsLanDnsLabel;

  /// No description provided for @toolsLanScanConfigTooltip.
  ///
  /// In zh, this message translates to:
  /// **'扫描与端口设置'**
  String get toolsLanScanConfigTooltip;

  /// No description provided for @toolsLanScanConfigTitle.
  ///
  /// In zh, this message translates to:
  /// **'局域网扫描设置'**
  String get toolsLanScanConfigTitle;

  /// No description provided for @toolsLanResetViewTooltip.
  ///
  /// In zh, this message translates to:
  /// **'重置视角'**
  String get toolsLanResetViewTooltip;

  /// No description provided for @toolsLanTopologyDevicesSummary.
  ///
  /// In zh, this message translates to:
  /// **'{count} 台设备'**
  String toolsLanTopologyDevicesSummary(int count);

  /// No description provided for @toolsLanRoleGateway.
  ///
  /// In zh, this message translates to:
  /// **'路由器 / 网关'**
  String get toolsLanRoleGateway;

  /// No description provided for @toolsLanRoleSelf.
  ///
  /// In zh, this message translates to:
  /// **'本机'**
  String get toolsLanRoleSelf;

  /// No description provided for @toolsLanRoleVirtualization.
  ///
  /// In zh, this message translates to:
  /// **'虚拟化主机'**
  String get toolsLanRoleVirtualization;

  /// No description provided for @toolsLanRoleNas.
  ///
  /// In zh, this message translates to:
  /// **'NAS / 存储'**
  String get toolsLanRoleNas;

  /// No description provided for @toolsLanRoleSsh.
  ///
  /// In zh, this message translates to:
  /// **'SSH 服务器'**
  String get toolsLanRoleSsh;

  /// No description provided for @toolsLanRoleWeb.
  ///
  /// In zh, this message translates to:
  /// **'Web 服务'**
  String get toolsLanRoleWeb;

  /// No description provided for @toolsLanRoleHost.
  ///
  /// In zh, this message translates to:
  /// **'网络设备'**
  String get toolsLanRoleHost;

  /// No description provided for @toolsLanNoOpenPortsHint.
  ///
  /// In zh, this message translates to:
  /// **'该网关未检测到开放的目标端口'**
  String get toolsLanNoOpenPortsHint;

  /// No description provided for @toolsLanOtherInterfacesTitle.
  ///
  /// In zh, this message translates to:
  /// **'其他网卡（+{count}）'**
  String toolsLanOtherInterfacesTitle(int count);

  /// No description provided for @toolsLanRoleRemoteDesktop.
  ///
  /// In zh, this message translates to:
  /// **'远程桌面'**
  String get toolsLanRoleRemoteDesktop;

  /// No description provided for @toolsLanSelectedPortsLabel.
  ///
  /// In zh, this message translates to:
  /// **'探测端口（{count}）'**
  String toolsLanSelectedPortsLabel(int count);

  /// No description provided for @toolsLanQuickPortsCatalog.
  ///
  /// In zh, this message translates to:
  /// **'常用端口'**
  String get toolsLanQuickPortsCatalog;

  /// No description provided for @toolsLanClearPorts.
  ///
  /// In zh, this message translates to:
  /// **'清空'**
  String get toolsLanClearPorts;

  /// No description provided for @toolsLanPresetRemote.
  ///
  /// In zh, this message translates to:
  /// **'远程连接'**
  String get toolsLanPresetRemote;

  /// No description provided for @toolsLanPresetStorageMedia.
  ///
  /// In zh, this message translates to:
  /// **'存储与媒体'**
  String get toolsLanPresetStorageMedia;

  /// No description provided for @toolsLanEmptyPortsHint.
  ///
  /// In zh, this message translates to:
  /// **'暂未选择端口，可点选预设、常用端口，或在下方手动添加'**
  String get toolsLanEmptyPortsHint;

  /// No description provided for @toolsLanAddPortHint.
  ///
  /// In zh, this message translates to:
  /// **'输入端口号（如 9090）'**
  String get toolsLanAddPortHint;

  /// No description provided for @toolsLanAddPortButton.
  ///
  /// In zh, this message translates to:
  /// **'添加'**
  String get toolsLanAddPortButton;

  /// No description provided for @toolsLanTopologyScanSlotTitle.
  ///
  /// In zh, this message translates to:
  /// **'扫描局域网'**
  String get toolsLanTopologyScanSlotTitle;

  /// No description provided for @toolsLanTopologyScanSlotSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'点击发现同网段设备'**
  String get toolsLanTopologyScanSlotSubtitle;

  /// No description provided for @toolsLanMoreNicsBadge.
  ///
  /// In zh, this message translates to:
  /// **'+{count} 网卡'**
  String toolsLanMoreNicsBadge(int count);

  /// No description provided for @toolsLanUpstreamGatewayBadge.
  ///
  /// In zh, this message translates to:
  /// **'上级网关'**
  String get toolsLanUpstreamGatewayBadge;

  /// No description provided for @toolsLanCgnatGatewayBadge.
  ///
  /// In zh, this message translates to:
  /// **'运营商 NAT'**
  String get toolsLanCgnatGatewayBadge;

  /// No description provided for @toolsLanHopNumber.
  ///
  /// In zh, this message translates to:
  /// **'第 {hop} 跳'**
  String toolsLanHopNumber(int hop);

  /// No description provided for @toolsLanCgnatNote.
  ///
  /// In zh, this message translates to:
  /// **'运营商级 NAT（100.64.0.0/10）出口，仅作链路参考'**
  String get toolsLanCgnatNote;

  /// No description provided for @toolsLanUpstreamNoOpenPorts.
  ///
  /// In zh, this message translates to:
  /// **'未检测到开放的常见 Web / SSH 管理端口'**
  String get toolsLanUpstreamNoOpenPorts;

  /// No description provided for @toolsRdapInvalidTarget.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效的域名、IP 地址或 AS 编号'**
  String get toolsRdapInvalidTarget;

  /// No description provided for @toolsRdapNotFound.
  ///
  /// In zh, this message translates to:
  /// **'未查询到「{target}」的 RDAP 注册记录'**
  String toolsRdapNotFound(String target);

  /// No description provided for @toolsRdapHttpError.
  ///
  /// In zh, this message translates to:
  /// **'RDAP 服务返回 HTTP {statusCode}'**
  String toolsRdapHttpError(int statusCode);

  /// No description provided for @toolsRdapTimeout.
  ///
  /// In zh, this message translates to:
  /// **'查询「{target}」超时，请检查网络连接后重试'**
  String toolsRdapTimeout(String target);

  /// No description provided for @toolsRdapTypeDomain.
  ///
  /// In zh, this message translates to:
  /// **'域名'**
  String get toolsRdapTypeDomain;

  /// No description provided for @toolsRdapInputLabel.
  ///
  /// In zh, this message translates to:
  /// **'域名、IP 或 AS 编号'**
  String get toolsRdapInputLabel;

  /// No description provided for @toolsRdapInputHint.
  ///
  /// In zh, this message translates to:
  /// **'自动识别域名、IPv4/IPv6 与 ASN，子域名未命中时自动回退查根域'**
  String get toolsRdapInputHint;

  /// No description provided for @toolsRdapFallbackApexNote.
  ///
  /// In zh, this message translates to:
  /// **'子域名未直接命中 RDAP，已自动回退查询根域：{domain}'**
  String toolsRdapFallbackApexNote(String domain);

  /// No description provided for @toolsRdapRegistrarLabel.
  ///
  /// In zh, this message translates to:
  /// **'注册商'**
  String get toolsRdapRegistrarLabel;

  /// No description provided for @toolsRdapOrgLabel.
  ///
  /// In zh, this message translates to:
  /// **'归属组织'**
  String get toolsRdapOrgLabel;

  /// No description provided for @toolsRdapCountryLabel.
  ///
  /// In zh, this message translates to:
  /// **'国家/地区'**
  String get toolsRdapCountryLabel;

  /// No description provided for @toolsRdapIpRangeLabel.
  ///
  /// In zh, this message translates to:
  /// **'IP 范围'**
  String get toolsRdapIpRangeLabel;

  /// No description provided for @toolsRdapRegisteredLabel.
  ///
  /// In zh, this message translates to:
  /// **'注册时间'**
  String get toolsRdapRegisteredLabel;

  /// No description provided for @toolsRdapUpdatedLabel.
  ///
  /// In zh, this message translates to:
  /// **'最近更新'**
  String get toolsRdapUpdatedLabel;

  /// No description provided for @toolsRdapExpiresLabel.
  ///
  /// In zh, this message translates to:
  /// **'过期时间'**
  String get toolsRdapExpiresLabel;

  /// No description provided for @toolsRdapDnssecSigned.
  ///
  /// In zh, this message translates to:
  /// **'已签名 (Signed)'**
  String get toolsRdapDnssecSigned;

  /// No description provided for @toolsRdapDnssecUnsigned.
  ///
  /// In zh, this message translates to:
  /// **'未签名 (Unsigned)'**
  String get toolsRdapDnssecUnsigned;

  /// No description provided for @toolsRdapNameserversLabel.
  ///
  /// In zh, this message translates to:
  /// **'权威名称服务器 (NS)'**
  String get toolsRdapNameserversLabel;

  /// No description provided for @toolsRdapStatusLabel.
  ///
  /// In zh, this message translates to:
  /// **'注册状态'**
  String get toolsRdapStatusLabel;

  /// No description provided for @toolsRdapRawJsonTitle.
  ///
  /// In zh, this message translates to:
  /// **'原始 RDAP JSON'**
  String get toolsRdapRawJsonTitle;

  /// No description provided for @toolsWhoisRawTextTitle.
  ///
  /// In zh, this message translates to:
  /// **'原始 WHOIS 报文'**
  String get toolsWhoisRawTextTitle;

  /// No description provided for @terminalConnecting.
  ///
  /// In zh, this message translates to:
  /// **'正在连接…'**
  String get terminalConnecting;

  /// No description provided for @terminalConnected.
  ///
  /// In zh, this message translates to:
  /// **'已连接'**
  String get terminalConnected;

  /// No description provided for @terminalDisconnected.
  ///
  /// In zh, this message translates to:
  /// **'会话已断开'**
  String get terminalDisconnected;

  /// No description provided for @terminalLeaveDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'离开终端'**
  String get terminalLeaveDialogTitle;

  /// No description provided for @terminalLeaveDialogMessage.
  ///
  /// In zh, this message translates to:
  /// **'确定要断开「{host}」的 SSH 连接并返回终端首页吗？也可选择保持连接在后台运行。'**
  String terminalLeaveDialogMessage(String host);

  /// No description provided for @terminalLeaveKeepBackground.
  ///
  /// In zh, this message translates to:
  /// **'后台保持'**
  String get terminalLeaveKeepBackground;

  /// No description provided for @terminalLeaveDisconnect.
  ///
  /// In zh, this message translates to:
  /// **'断开连接'**
  String get terminalLeaveDisconnect;

  /// No description provided for @terminalConnectFailed.
  ///
  /// In zh, this message translates to:
  /// **'连接失败'**
  String get terminalConnectFailed;

  /// No description provided for @terminalReconnecting.
  ///
  /// In zh, this message translates to:
  /// **'正在重新连接…'**
  String get terminalReconnecting;

  /// No description provided for @terminalBgDisconnectedStatus.
  ///
  /// In zh, this message translates to:
  /// **'后台切回检测到连接已断开'**
  String get terminalBgDisconnectedStatus;

  /// No description provided for @terminalBgDisconnectedLine.
  ///
  /// In zh, this message translates to:
  /// **'[Pi Cloud] 检测到连接已在后台中断，请点击重新连接'**
  String get terminalBgDisconnectedLine;

  /// No description provided for @terminalReconnectingLine.
  ///
  /// In zh, this message translates to:
  /// **'[Pi Cloud] 正在重新连接…'**
  String get terminalReconnectingLine;

  /// No description provided for @terminalConnectingLine.
  ///
  /// In zh, this message translates to:
  /// **'[Pi Cloud] 正在连接 {target}…'**
  String terminalConnectingLine(String target);

  /// No description provided for @terminalMissingPrivateKey.
  ///
  /// In zh, this message translates to:
  /// **'未找到已保存的 SSH 私钥，请先在主机编辑页配置'**
  String get terminalMissingPrivateKey;

  /// No description provided for @terminalFirstConnectFingerprint.
  ///
  /// In zh, this message translates to:
  /// **'[Pi Cloud] 首次连接，已记录主机指纹（{keyType} {fingerprint}）'**
  String terminalFirstConnectFingerprint(String keyType, String fingerprint);

  /// No description provided for @terminalSessionClosedLine.
  ///
  /// In zh, this message translates to:
  /// **'[Pi Cloud] SSH 会话已关闭'**
  String get terminalSessionClosedLine;

  /// No description provided for @terminalConnectFailedLine.
  ///
  /// In zh, this message translates to:
  /// **'[Pi Cloud] 连接失败：{error}'**
  String terminalConnectFailedLine(String error);

  /// No description provided for @terminalSessionNotConnected.
  ///
  /// In zh, this message translates to:
  /// **'SSH 会话尚未连接或已断开'**
  String get terminalSessionNotConnected;

  /// No description provided for @terminalSessionChanged.
  ///
  /// In zh, this message translates to:
  /// **'SSH 会话已变更或断开'**
  String get terminalSessionChanged;

  /// No description provided for @terminalDeleteHostTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除 SSH 主机'**
  String get terminalDeleteHostTitle;

  /// No description provided for @terminalDeleteHostContent.
  ///
  /// In zh, this message translates to:
  /// **'确定删除「{name}」及其保存的登录凭据吗？'**
  String terminalDeleteHostContent(String name);

  /// No description provided for @terminalSearchOutputTitle.
  ///
  /// In zh, this message translates to:
  /// **'搜索终端输出'**
  String get terminalSearchOutputTitle;

  /// No description provided for @terminalSearchMatches.
  ///
  /// In zh, this message translates to:
  /// **'匹配 {count} 行'**
  String terminalSearchMatches(int count);

  /// No description provided for @terminalSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'输入关键字过滤缓冲输出…'**
  String get terminalSearchHint;

  /// No description provided for @terminalSearchNoMatch.
  ///
  /// In zh, this message translates to:
  /// **'未找到匹配的输出行'**
  String get terminalSearchNoMatch;

  /// No description provided for @terminalCopyLineTooltip.
  ///
  /// In zh, this message translates to:
  /// **'复制该行'**
  String get terminalCopyLineTooltip;

  /// No description provided for @terminalLineCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制该行输出'**
  String get terminalLineCopied;

  /// No description provided for @terminalNoOutputYet.
  ///
  /// In zh, this message translates to:
  /// **'当前终端尚无输出内容'**
  String get terminalNoOutputYet;

  /// No description provided for @terminalCopyAllOutputTitle.
  ///
  /// In zh, this message translates to:
  /// **'复制全部输出到剪贴板'**
  String get terminalCopyAllOutputTitle;

  /// No description provided for @terminalLineCount.
  ///
  /// In zh, this message translates to:
  /// **'共 {count} 行'**
  String terminalLineCount(int count);

  /// No description provided for @terminalExportLogTitle.
  ///
  /// In zh, this message translates to:
  /// **'保存为日志文件'**
  String get terminalExportLogTitle;

  /// No description provided for @terminalExportLogSub.
  ///
  /// In zh, this message translates to:
  /// **'{host} 终端缓冲记录'**
  String terminalExportLogSub(String host);

  /// No description provided for @terminalCopiedLogLines.
  ///
  /// In zh, this message translates to:
  /// **'已复制 {count} 行终端日志'**
  String terminalCopiedLogLines(int count);

  /// No description provided for @terminalExportShareText.
  ///
  /// In zh, this message translates to:
  /// **'Pi Cloud SSH 会话日志（{host}）'**
  String terminalExportShareText(String host);

  /// No description provided for @terminalExportLogFailed.
  ///
  /// In zh, this message translates to:
  /// **'导出会话日志失败：{error}'**
  String terminalExportLogFailed(String error);

  /// No description provided for @terminalThemeSheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'终端配色方案'**
  String get terminalThemeSheetTitle;

  /// No description provided for @terminalTunnelsTooltip.
  ///
  /// In zh, this message translates to:
  /// **'本地端口转发'**
  String get terminalTunnelsTooltip;

  /// No description provided for @terminalSessionsTooltip.
  ///
  /// In zh, this message translates to:
  /// **'切换活跃会话'**
  String get terminalSessionsTooltip;

  /// No description provided for @terminalAddHostButton.
  ///
  /// In zh, this message translates to:
  /// **'添加主机'**
  String get terminalAddHostButton;

  /// No description provided for @terminalLoadHostsFailed.
  ///
  /// In zh, this message translates to:
  /// **'加载 SSH 主机列表失败：{error}'**
  String terminalLoadHostsFailed(String error);

  /// No description provided for @terminalEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没有配置 SSH 主机'**
  String get terminalEmptyTitle;

  /// No description provided for @terminalEmptySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'粘贴配置 JSON 导入 SSH 主机，或手动添加'**
  String get terminalEmptySubtitle;

  /// No description provided for @terminalAddSshHost.
  ///
  /// In zh, this message translates to:
  /// **'添加 SSH 主机'**
  String get terminalAddSshHost;

  /// No description provided for @terminalActiveBgSessions.
  ///
  /// In zh, this message translates to:
  /// **'有 {count} 个后台活跃会话'**
  String terminalActiveBgSessions(int count);

  /// No description provided for @terminalActiveBgSessionsSub.
  ///
  /// In zh, this message translates to:
  /// **'点击回到当前终端或切换会话'**
  String get terminalActiveBgSessionsSub;

  /// No description provided for @terminalFingerprintCleared.
  ///
  /// In zh, this message translates to:
  /// **'已清除已信任主机指纹'**
  String get terminalFingerprintCleared;

  /// No description provided for @terminalHostList.
  ///
  /// In zh, this message translates to:
  /// **'主机列表'**
  String get terminalHostList;

  /// No description provided for @terminalReconnect.
  ///
  /// In zh, this message translates to:
  /// **'重新连接'**
  String get terminalReconnect;

  /// No description provided for @terminalSessionsSheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'活跃 SSH 会话（{count}）'**
  String terminalSessionsSheetTitle(int count);

  /// No description provided for @terminalDisconnectAll.
  ///
  /// In zh, this message translates to:
  /// **'全部断开'**
  String get terminalDisconnectAll;

  /// No description provided for @terminalDisconnectCloseTooltip.
  ///
  /// In zh, this message translates to:
  /// **'断开并关闭'**
  String get terminalDisconnectCloseTooltip;

  /// No description provided for @terminalTopSftpTooltip.
  ///
  /// In zh, this message translates to:
  /// **'SFTP 文件'**
  String get terminalTopSftpTooltip;

  /// No description provided for @terminalTopSnippetsTooltip.
  ///
  /// In zh, this message translates to:
  /// **'常用指令'**
  String get terminalTopSnippetsTooltip;

  /// No description provided for @terminalTopFullscreenTooltip.
  ///
  /// In zh, this message translates to:
  /// **'全屏'**
  String get terminalTopFullscreenTooltip;

  /// No description provided for @terminalTopSessionsTooltip.
  ///
  /// In zh, this message translates to:
  /// **'会话管理'**
  String get terminalTopSessionsTooltip;

  /// No description provided for @terminalTopMoreTooltip.
  ///
  /// In zh, this message translates to:
  /// **'更多操作'**
  String get terminalTopMoreTooltip;

  /// No description provided for @terminalMenuBackToHosts.
  ///
  /// In zh, this message translates to:
  /// **'返回主机列表'**
  String get terminalMenuBackToHosts;

  /// No description provided for @terminalMenuRemoteOps.
  ///
  /// In zh, this message translates to:
  /// **'容器与服务'**
  String get terminalMenuRemoteOps;

  /// No description provided for @terminalMenuFontIncrease.
  ///
  /// In zh, this message translates to:
  /// **'放大字号'**
  String get terminalMenuFontIncrease;

  /// No description provided for @terminalMenuFontDecrease.
  ///
  /// In zh, this message translates to:
  /// **'缩小字号'**
  String get terminalMenuFontDecrease;

  /// No description provided for @terminalMenuClearScreen.
  ///
  /// In zh, this message translates to:
  /// **'清屏'**
  String get terminalMenuClearScreen;

  /// No description provided for @terminalMenuExportLog.
  ///
  /// In zh, this message translates to:
  /// **'复制 / 导出会话日志'**
  String get terminalMenuExportLog;

  /// No description provided for @terminalMenuDisconnectCurrent.
  ///
  /// In zh, this message translates to:
  /// **'断开当前会话'**
  String get terminalMenuDisconnectCurrent;

  /// No description provided for @terminalMenuDisconnectAll.
  ///
  /// In zh, this message translates to:
  /// **'断开全部会话'**
  String get terminalMenuDisconnectAll;

  /// No description provided for @terminalThemeObsidian.
  ///
  /// In zh, this message translates to:
  /// **'深邃黑'**
  String get terminalThemeObsidian;

  /// No description provided for @terminalThemeSlateBlue.
  ///
  /// In zh, this message translates to:
  /// **'极光蓝灰'**
  String get terminalThemeSlateBlue;

  /// No description provided for @terminalThemeDeepOcean.
  ///
  /// In zh, this message translates to:
  /// **'深海青'**
  String get terminalThemeDeepOcean;

  /// No description provided for @terminalThemeWarmEarth.
  ///
  /// In zh, this message translates to:
  /// **'复古暖暗'**
  String get terminalThemeWarmEarth;

  /// No description provided for @terminalThemeCleanLight.
  ///
  /// In zh, this message translates to:
  /// **'清爽浅色'**
  String get terminalThemeCleanLight;

  /// No description provided for @snippetPresetDockerPs.
  ///
  /// In zh, this message translates to:
  /// **'Docker 容器状态'**
  String get snippetPresetDockerPs;

  /// No description provided for @snippetPresetDockerLogs.
  ///
  /// In zh, this message translates to:
  /// **'查看容器日志（模板）'**
  String get snippetPresetDockerLogs;

  /// No description provided for @snippetPresetDockerLogsCmd.
  ///
  /// In zh, this message translates to:
  /// **'docker logs --tail \'{{行数:100}}\' \'{{容器名}}\''**
  String get snippetPresetDockerLogsCmd;

  /// No description provided for @snippetPresetSystemdLogs.
  ///
  /// In zh, this message translates to:
  /// **'查看服务日志（模板）'**
  String get snippetPresetSystemdLogs;

  /// No description provided for @snippetPresetSystemdLogsCmd.
  ///
  /// In zh, this message translates to:
  /// **'journalctl -u \'{{服务名:nginx}}\' -n \'{{行数:50}}\' --no-pager'**
  String get snippetPresetSystemdLogsCmd;

  /// No description provided for @snippetPresetDisk.
  ///
  /// In zh, this message translates to:
  /// **'磁盘占用'**
  String get snippetPresetDisk;

  /// No description provided for @snippetPresetMemory.
  ///
  /// In zh, this message translates to:
  /// **'内存与负载'**
  String get snippetPresetMemory;

  /// No description provided for @snippetPresetPorts.
  ///
  /// In zh, this message translates to:
  /// **'监听端口'**
  String get snippetPresetPorts;

  /// No description provided for @snippetPresetJournal.
  ///
  /// In zh, this message translates to:
  /// **'最近系统日志'**
  String get snippetPresetJournal;

  /// No description provided for @snippetPresetNginxTest.
  ///
  /// In zh, this message translates to:
  /// **'校验 Nginx 配置'**
  String get snippetPresetNginxTest;

  /// No description provided for @snippetsTitle.
  ///
  /// In zh, this message translates to:
  /// **'常用指令'**
  String get snippetsTitle;

  /// No description provided for @snippetsAddButton.
  ///
  /// In zh, this message translates to:
  /// **'新增指令'**
  String get snippetsAddButton;

  /// No description provided for @snippetsLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'加载常用指令失败：{error}'**
  String snippetsLoadFailed(String error);

  /// No description provided for @snippetsEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无常用指令，点击右上角新增'**
  String get snippetsEmpty;

  /// No description provided for @snippetsTemplateBadge.
  ///
  /// In zh, this message translates to:
  /// **'模板'**
  String get snippetsTemplateBadge;

  /// No description provided for @snippetsAutoExecuteLabel.
  ///
  /// In zh, this message translates to:
  /// **'直接执行'**
  String get snippetsAutoExecuteLabel;

  /// No description provided for @snippetsFillOnlyLabel.
  ///
  /// In zh, this message translates to:
  /// **'仅填充'**
  String get snippetsFillOnlyLabel;

  /// No description provided for @snippetsDeleteTooltip.
  ///
  /// In zh, this message translates to:
  /// **'删除指令'**
  String get snippetsDeleteTooltip;

  /// No description provided for @snippetsNewTitle.
  ///
  /// In zh, this message translates to:
  /// **'新增常用指令'**
  String get snippetsNewTitle;

  /// No description provided for @snippetsNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'指令名称'**
  String get snippetsNameLabel;

  /// No description provided for @snippetsNameHint.
  ///
  /// In zh, this message translates to:
  /// **'如：查看 Nginx 日志'**
  String get snippetsNameHint;

  /// No description provided for @snippetsNameRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入标题'**
  String get snippetsNameRequired;

  /// No description provided for @snippetsCommandLabel.
  ///
  /// In zh, this message translates to:
  /// **'指令内容'**
  String get snippetsCommandLabel;

  /// No description provided for @snippetsCommandHint.
  ///
  /// In zh, this message translates to:
  /// **'docker logs --tail \'{{行数:100}}\' \'{{容器名}}\''**
  String get snippetsCommandHint;

  /// No description provided for @snippetsCommandHelper.
  ///
  /// In zh, this message translates to:
  /// **'支持 \'{{变量名}}\' 或 \'{{变量名:默认值}}\' 模板占位符'**
  String get snippetsCommandHelper;

  /// No description provided for @snippetsCommandRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入指令内容'**
  String get snippetsCommandRequired;

  /// No description provided for @snippetsAutoExecuteSwitch.
  ///
  /// In zh, this message translates to:
  /// **'点击后自动回车执行'**
  String get snippetsAutoExecuteSwitch;

  /// No description provided for @snippetsSaveButton.
  ///
  /// In zh, this message translates to:
  /// **'保存指令'**
  String get snippetsSaveButton;

  /// No description provided for @snippetsDefaultHint.
  ///
  /// In zh, this message translates to:
  /// **'默认：{value}'**
  String snippetsDefaultHint(String value);

  /// No description provided for @snippetsInputParamHint.
  ///
  /// In zh, this message translates to:
  /// **'请输入 {name}'**
  String snippetsInputParamHint(String name);

  /// No description provided for @snippetsInputParamRequired.
  ///
  /// In zh, this message translates to:
  /// **'请填写「{name}」'**
  String snippetsInputParamRequired(String name);

  /// No description provided for @snippetsCommandPreview.
  ///
  /// In zh, this message translates to:
  /// **'命令预览'**
  String get snippetsCommandPreview;

  /// No description provided for @snippetsAutoSendSwitch.
  ///
  /// In zh, this message translates to:
  /// **'发送后自动回车执行'**
  String get snippetsAutoSendSwitch;

  /// No description provided for @snippetsRunNow.
  ///
  /// In zh, this message translates to:
  /// **'立即执行'**
  String get snippetsRunNow;

  /// No description provided for @snippetsInsertToTerminal.
  ///
  /// In zh, this message translates to:
  /// **'填入终端'**
  String get snippetsInsertToTerminal;

  /// No description provided for @sshHostFingerprintChangedTitle.
  ///
  /// In zh, this message translates to:
  /// **'主机指纹已变更'**
  String get sshHostFingerprintChangedTitle;

  /// No description provided for @sshHostFingerprintChangedDesc.
  ///
  /// In zh, this message translates to:
  /// **'目标主机「{name}」（{host}:{port}）返回的 SSH 公钥指纹与之前记录不一致。若非重装系统或更换密钥，可能存在中间人攻击风险。'**
  String sshHostFingerprintChangedDesc(String name, String host, int port);

  /// No description provided for @sshHostKeyType.
  ///
  /// In zh, this message translates to:
  /// **'密钥类型：{keyType}'**
  String sshHostKeyType(String keyType);

  /// No description provided for @sshHostPreviousFingerprint.
  ///
  /// In zh, this message translates to:
  /// **'历史指纹：'**
  String get sshHostPreviousFingerprint;

  /// No description provided for @sshHostReceivedFingerprint.
  ///
  /// In zh, this message translates to:
  /// **'本次收到：'**
  String get sshHostReceivedFingerprint;

  /// No description provided for @sshHostAbortConnection.
  ///
  /// In zh, this message translates to:
  /// **'中止连接'**
  String get sshHostAbortConnection;

  /// No description provided for @sshHostTrustNewFingerprint.
  ///
  /// In zh, this message translates to:
  /// **'信任新指纹并继续'**
  String get sshHostTrustNewFingerprint;

  /// No description provided for @sshHostAuthKeyBadge.
  ///
  /// In zh, this message translates to:
  /// **'私钥'**
  String get sshHostAuthKeyBadge;

  /// No description provided for @sshHostAuthPasswordBadge.
  ///
  /// In zh, this message translates to:
  /// **'密码'**
  String get sshHostAuthPasswordBadge;

  /// No description provided for @sshHostOpsTooltip.
  ///
  /// In zh, this message translates to:
  /// **'容器与服务'**
  String get sshHostOpsTooltip;

  /// No description provided for @sshHostSftpTooltip.
  ///
  /// In zh, this message translates to:
  /// **'打开 SFTP 文件'**
  String get sshHostSftpTooltip;

  /// No description provided for @sshHostMenuEdit.
  ///
  /// In zh, this message translates to:
  /// **'编辑主机'**
  String get sshHostMenuEdit;

  /// No description provided for @sshHostMenuConnect.
  ///
  /// In zh, this message translates to:
  /// **'连接终端'**
  String get sshHostMenuConnect;

  /// No description provided for @sshHostMenuSftp.
  ///
  /// In zh, this message translates to:
  /// **'打开 SFTP 文件'**
  String get sshHostMenuSftp;

  /// No description provided for @sshHostMenuOps.
  ///
  /// In zh, this message translates to:
  /// **'容器与服务'**
  String get sshHostMenuOps;

  /// No description provided for @sshHostMenuTunnels.
  ///
  /// In zh, this message translates to:
  /// **'本地端口转发'**
  String get sshHostMenuTunnels;

  /// No description provided for @sshHostMenuResetFingerprint.
  ///
  /// In zh, this message translates to:
  /// **'重置已信任指纹'**
  String get sshHostMenuResetFingerprint;

  /// No description provided for @sshHostMenuDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除主机'**
  String get sshHostMenuDelete;

  /// No description provided for @sshHostReadKeyFileFailed.
  ///
  /// In zh, this message translates to:
  /// **'读取私钥文件失败：{error}'**
  String sshHostReadKeyFileFailed(String error);

  /// No description provided for @sshHostKeyParseFailed.
  ///
  /// In zh, this message translates to:
  /// **'私钥解析失败：{error}'**
  String sshHostKeyParseFailed(String error);

  /// No description provided for @sshHostEditTitle.
  ///
  /// In zh, this message translates to:
  /// **'编辑 SSH 主机'**
  String get sshHostEditTitle;

  /// No description provided for @sshHostAddTitle.
  ///
  /// In zh, this message translates to:
  /// **'添加 SSH 主机'**
  String get sshHostAddTitle;

  /// No description provided for @sshHostQuickFillCategory.
  ///
  /// In zh, this message translates to:
  /// **'从已有分类带入'**
  String get sshHostQuickFillCategory;

  /// No description provided for @sshHostAliasLabel.
  ///
  /// In zh, this message translates to:
  /// **'主机别名'**
  String get sshHostAliasLabel;

  /// No description provided for @sshHostAliasHint.
  ///
  /// In zh, this message translates to:
  /// **'如：Web 服务器 01'**
  String get sshHostAliasHint;

  /// No description provided for @sshHostAliasRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入主机别名'**
  String get sshHostAliasRequired;

  /// No description provided for @sshHostAliasDuplicate.
  ///
  /// In zh, this message translates to:
  /// **'主机别名已存在'**
  String get sshHostAliasDuplicate;

  /// No description provided for @sshHostBadgeLabel.
  ///
  /// In zh, this message translates to:
  /// **'徽章'**
  String get sshHostBadgeLabel;

  /// No description provided for @sshHostBadgeHint.
  ///
  /// In zh, this message translates to:
  /// **'WEB'**
  String get sshHostBadgeHint;

  /// No description provided for @sshHostAddressLabel.
  ///
  /// In zh, this message translates to:
  /// **'主机地址（IP 或域名）'**
  String get sshHostAddressLabel;

  /// No description provided for @sshHostAddressHint.
  ///
  /// In zh, this message translates to:
  /// **'如：1.2.3.4 或 example.com'**
  String get sshHostAddressHint;

  /// No description provided for @sshHostAddressRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入主机地址'**
  String get sshHostAddressRequired;

  /// No description provided for @sshHostUsernameRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入 SSH 用户名'**
  String get sshHostUsernameRequired;

  /// No description provided for @sshHostAuthMethodLabel.
  ///
  /// In zh, this message translates to:
  /// **'认证方式'**
  String get sshHostAuthMethodLabel;

  /// No description provided for @sshHostAuthPassword.
  ///
  /// In zh, this message translates to:
  /// **'密码登录'**
  String get sshHostAuthPassword;

  /// No description provided for @sshHostAuthPrivateKey.
  ///
  /// In zh, this message translates to:
  /// **'SSH 私钥'**
  String get sshHostAuthPrivateKey;

  /// No description provided for @sshHostPasswordEditLabel.
  ///
  /// In zh, this message translates to:
  /// **'登录密码（留空保持不变）'**
  String get sshHostPasswordEditLabel;

  /// No description provided for @sshHostPasswordLabel.
  ///
  /// In zh, this message translates to:
  /// **'登录密码'**
  String get sshHostPasswordLabel;

  /// No description provided for @sshHostSecretHelper.
  ///
  /// In zh, this message translates to:
  /// **'加密存于本机安全存储，默认不随配置导出'**
  String get sshHostSecretHelper;

  /// No description provided for @sshHostPasswordRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入登录密码'**
  String get sshHostPasswordRequired;

  /// No description provided for @sshHostKeyEditLabel.
  ///
  /// In zh, this message translates to:
  /// **'SSH 私钥 PEM（已保存，留空保持不变）'**
  String get sshHostKeyEditLabel;

  /// No description provided for @sshHostKeyLabel.
  ///
  /// In zh, this message translates to:
  /// **'SSH 私钥 PEM'**
  String get sshHostKeyLabel;

  /// No description provided for @sshHostImportFromFile.
  ///
  /// In zh, this message translates to:
  /// **'从文件导入'**
  String get sshHostImportFromFile;

  /// No description provided for @sshHostKeyHelper.
  ///
  /// In zh, this message translates to:
  /// **'支持 OpenSSH / RSA / Ed25519 / ECDSA，加密存于本机安全存储'**
  String get sshHostKeyHelper;

  /// No description provided for @sshHostKeyRequired.
  ///
  /// In zh, this message translates to:
  /// **'请粘贴或从文件导入 SSH 私钥'**
  String get sshHostKeyRequired;

  /// No description provided for @sshHostKeyIncomplete.
  ///
  /// In zh, this message translates to:
  /// **'私钥格式不完整，需包含 BEGIN ... PRIVATE KEY'**
  String get sshHostKeyIncomplete;

  /// No description provided for @sshHostKeyUnencryptedHint.
  ///
  /// In zh, this message translates to:
  /// **'检测到该私钥未加密，无需填写私钥保护口令（留空即可）'**
  String get sshHostKeyUnencryptedHint;

  /// No description provided for @sshHostKeyEncryptedSavedHint.
  ///
  /// In zh, this message translates to:
  /// **'检测到私钥已加密（已存口令，如需修改请重新填写）'**
  String get sshHostKeyEncryptedSavedHint;

  /// No description provided for @sshHostKeyEncryptedRequiredHint.
  ///
  /// In zh, this message translates to:
  /// **'检测到该私钥已加密，必须填写私钥保护口令才能解密登录'**
  String get sshHostKeyEncryptedRequiredHint;

  /// No description provided for @sshHostPassphraseRequiredLabel.
  ///
  /// In zh, this message translates to:
  /// **'私钥保护口令（必填）'**
  String get sshHostPassphraseRequiredLabel;

  /// No description provided for @sshHostPassphraseOptionalLabel.
  ///
  /// In zh, this message translates to:
  /// **'私钥保护口令（无口令可留空）'**
  String get sshHostPassphraseOptionalLabel;

  /// No description provided for @sshHostPassphraseRequired.
  ///
  /// In zh, this message translates to:
  /// **'该私钥已加密，请输入私钥保护口令'**
  String get sshHostPassphraseRequired;

  /// No description provided for @sshHostNoteHint.
  ///
  /// In zh, this message translates to:
  /// **'如：主机用途、运维注意事项'**
  String get sshHostNoteHint;

  /// No description provided for @sshHostColorLabel.
  ///
  /// In zh, this message translates to:
  /// **'标识色'**
  String get sshHostColorLabel;

  /// No description provided for @sshHostValidatingKey.
  ///
  /// In zh, this message translates to:
  /// **'正在校验私钥…'**
  String get sshHostValidatingKey;

  /// No description provided for @sshHostSaveButton.
  ///
  /// In zh, this message translates to:
  /// **'保存主机'**
  String get sshHostSaveButton;

  /// No description provided for @sshKeyPkcs8Unsupported.
  ///
  /// In zh, this message translates to:
  /// **'当前私钥为 PKCS#8 格式（{pemType}），暂不支持直接解析；请在电脑执行 ssh-keygen -p -o -f <密钥文件> 转为 OpenSSH 格式后导入。'**
  String sshKeyPkcs8Unsupported(String pemType);

  /// No description provided for @sshKeyLegacyCipherUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'当前私钥使用了旧版加密算法（{cipher}），暂不支持解密；请执行 ssh-keygen -p -o -f <密钥文件> 转为 OpenSSH 格式后导入。'**
  String sshKeyLegacyCipherUnsupported(String cipher);

  /// No description provided for @sshKeyPemUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'暂不支持「{pemType}」格式的私钥，请使用 OpenSSH / RSA / ECDSA / Ed25519 私钥。'**
  String sshKeyPemUnsupported(String pemType);

  /// No description provided for @sshKeyEmpty.
  ///
  /// In zh, this message translates to:
  /// **'SSH 私钥内容为空'**
  String get sshKeyEmpty;

  /// No description provided for @sshKeyPassphraseNeeded.
  ///
  /// In zh, this message translates to:
  /// **'该私钥已加密，请输入私钥保护口令'**
  String get sshKeyPassphraseNeeded;

  /// No description provided for @sshKeyPassphraseWrong.
  ///
  /// In zh, this message translates to:
  /// **'私钥保护口令错误，请核对大小写与空格后重试'**
  String get sshKeyPassphraseWrong;

  /// No description provided for @sshKeyAlgorithmUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'不支持该私钥算法或加密方式（{detail}），请执行 ssh-keygen -p -o -f <密钥文件> 转为 OpenSSH 格式。'**
  String sshKeyAlgorithmUnsupported(String detail);

  /// No description provided for @sshKeyDecryptFailed.
  ///
  /// In zh, this message translates to:
  /// **'私钥解密失败，请核对私钥保护口令或确认密钥文件完整'**
  String get sshKeyDecryptFailed;

  /// No description provided for @sshKeyFormatInvalid.
  ///
  /// In zh, this message translates to:
  /// **'私钥格式无效或文件已损坏，请检查 BEGIN/END 区块是否完整'**
  String get sshKeyFormatInvalid;

  /// No description provided for @sftpReadingDir.
  ///
  /// In zh, this message translates to:
  /// **'正在读取目录…'**
  String get sftpReadingDir;

  /// No description provided for @sftpBookmarkRemoved.
  ///
  /// In zh, this message translates to:
  /// **'已移除书签 {path}'**
  String sftpBookmarkRemoved(String path);

  /// No description provided for @sftpBookmarkAdded.
  ///
  /// In zh, this message translates to:
  /// **'已添加目录书签 {path}'**
  String sftpBookmarkAdded(String path);

  /// No description provided for @sftpBookmarksTitle.
  ///
  /// In zh, this message translates to:
  /// **'目录书签'**
  String get sftpBookmarksTitle;

  /// No description provided for @sftpJumpPathTitle.
  ///
  /// In zh, this message translates to:
  /// **'跳转到指定路径'**
  String get sftpJumpPathTitle;

  /// No description provided for @sftpJumpPathLabel.
  ///
  /// In zh, this message translates to:
  /// **'远程绝对路径'**
  String get sftpJumpPathLabel;

  /// No description provided for @sftpInputPathButton.
  ///
  /// In zh, this message translates to:
  /// **'输入路径'**
  String get sftpInputPathButton;

  /// No description provided for @sftpBookmarksEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无目录书签，点击路径栏星标添加'**
  String get sftpBookmarksEmpty;

  /// No description provided for @sftpRemoveBookmarkTooltip.
  ///
  /// In zh, this message translates to:
  /// **'移除书签'**
  String get sftpRemoveBookmarkTooltip;

  /// No description provided for @sftpConnectingTarget.
  ///
  /// In zh, this message translates to:
  /// **'正在连接 {target}…'**
  String sftpConnectingTarget(String target);

  /// No description provided for @sftpOpeningDir.
  ///
  /// In zh, this message translates to:
  /// **'正在打开 SFTP 目录…'**
  String get sftpOpeningDir;

  /// No description provided for @sftpDisconnectedHint.
  ///
  /// In zh, this message translates to:
  /// **'SSH 会话已断开，请返回终端重连'**
  String get sftpDisconnectedHint;

  /// No description provided for @sftpConnectInitFailed.
  ///
  /// In zh, this message translates to:
  /// **'连接或初始化 SFTP 失败：{error}'**
  String sftpConnectInitFailed(String error);

  /// No description provided for @sftpReadDirFailed.
  ///
  /// In zh, this message translates to:
  /// **'读取目录失败：{error}'**
  String sftpReadDirFailed(String error);

  /// No description provided for @sftpPickFileFailed.
  ///
  /// In zh, this message translates to:
  /// **'选择文件失败：{error}'**
  String sftpPickFileFailed(String error);

  /// No description provided for @sftpUploading.
  ///
  /// In zh, this message translates to:
  /// **'正在上传 {name}…'**
  String sftpUploading(String name);

  /// No description provided for @sftpUploaded.
  ///
  /// In zh, this message translates to:
  /// **'已上传 {name}'**
  String sftpUploaded(String name);

  /// No description provided for @sftpUploadFailed.
  ///
  /// In zh, this message translates to:
  /// **'上传失败：{error}'**
  String sftpUploadFailed(String error);

  /// No description provided for @sftpDownloading.
  ///
  /// In zh, this message translates to:
  /// **'正在下载 {name}…'**
  String sftpDownloading(String name);

  /// No description provided for @sftpFileTooLargeToEdit.
  ///
  /// In zh, this message translates to:
  /// **'文件超过 512 KB，请直接下载后查看'**
  String get sftpFileTooLargeToEdit;

  /// No description provided for @sftpReadingFile.
  ///
  /// In zh, this message translates to:
  /// **'正在读取 {name}…'**
  String sftpReadingFile(String name);

  /// No description provided for @sftpReadFileFailed.
  ///
  /// In zh, this message translates to:
  /// **'读取文件失败：{error}'**
  String sftpReadFileFailed(String error);

  /// No description provided for @sftpNewFolderTitle.
  ///
  /// In zh, this message translates to:
  /// **'新建文件夹'**
  String get sftpNewFolderTitle;

  /// No description provided for @sftpFolderNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'文件夹名称'**
  String get sftpFolderNameLabel;

  /// No description provided for @sftpCreateFolderFailed.
  ///
  /// In zh, this message translates to:
  /// **'创建文件夹失败：{error}'**
  String sftpCreateFolderFailed(String error);

  /// No description provided for @sftpRenameTitle.
  ///
  /// In zh, this message translates to:
  /// **'重命名'**
  String get sftpRenameTitle;

  /// No description provided for @sftpNewNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'新名称'**
  String get sftpNewNameLabel;

  /// No description provided for @sftpRenameFailed.
  ///
  /// In zh, this message translates to:
  /// **'重命名失败：{error}'**
  String sftpRenameFailed(String error);

  /// No description provided for @sftpPathCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制路径：{path}'**
  String sftpPathCopied(String path);

  /// No description provided for @sftpChmodUpdated.
  ///
  /// In zh, this message translates to:
  /// **'已将 {name} 权限修改为 {octal}'**
  String sftpChmodUpdated(String name, String octal);

  /// No description provided for @sftpChmodFailed.
  ///
  /// In zh, this message translates to:
  /// **'修改权限失败：{error}'**
  String sftpChmodFailed(String error);

  /// No description provided for @sftpDeleteDirTitle.
  ///
  /// In zh, this message translates to:
  /// **'递归删除目录'**
  String get sftpDeleteDirTitle;

  /// No description provided for @sftpDeleteFileTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除文件'**
  String get sftpDeleteFileTitle;

  /// No description provided for @sftpDeleteDirContent.
  ///
  /// In zh, this message translates to:
  /// **'确定删除目录「{name}」及其下全部子文件与子目录吗？此操作不可撤销。'**
  String sftpDeleteDirContent(String name);

  /// No description provided for @sftpDeleteFileContent.
  ///
  /// In zh, this message translates to:
  /// **'确定删除远程文件「{name}」吗？此操作不可撤销。'**
  String sftpDeleteFileContent(String name);

  /// No description provided for @sftpConfirmDelete.
  ///
  /// In zh, this message translates to:
  /// **'确认删除'**
  String get sftpConfirmDelete;

  /// No description provided for @sftpDeleting.
  ///
  /// In zh, this message translates to:
  /// **'正在删除 {name}…'**
  String sftpDeleting(String name);

  /// No description provided for @sftpDeletedCount.
  ///
  /// In zh, this message translates to:
  /// **'已删除 {name}（共移除 {count} 项）'**
  String sftpDeletedCount(String name, int count);

  /// No description provided for @sftpDeleteFailed.
  ///
  /// In zh, this message translates to:
  /// **'删除失败：{error}'**
  String sftpDeleteFailed(String error);

  /// No description provided for @sftpUploadTooltip.
  ///
  /// In zh, this message translates to:
  /// **'上传文件到当前目录'**
  String get sftpUploadTooltip;

  /// No description provided for @sftpHideDotfiles.
  ///
  /// In zh, this message translates to:
  /// **'隐藏点文件'**
  String get sftpHideDotfiles;

  /// No description provided for @sftpShowHiddenFiles.
  ///
  /// In zh, this message translates to:
  /// **'显示隐藏文件'**
  String get sftpShowHiddenFiles;

  /// No description provided for @sftpJumpRoot.
  ///
  /// In zh, this message translates to:
  /// **'跳转到根目录 /'**
  String get sftpJumpRoot;

  /// No description provided for @sftpRefreshDir.
  ///
  /// In zh, this message translates to:
  /// **'刷新目录'**
  String get sftpRefreshDir;

  /// No description provided for @sftpParentDirTooltip.
  ///
  /// In zh, this message translates to:
  /// **'返回上级目录'**
  String get sftpParentDirTooltip;

  /// No description provided for @sftpUnbookmarkCurrent.
  ///
  /// In zh, this message translates to:
  /// **'移除当前目录书签'**
  String get sftpUnbookmarkCurrent;

  /// No description provided for @sftpBookmarkCurrent.
  ///
  /// In zh, this message translates to:
  /// **'添加当前目录书签'**
  String get sftpBookmarkCurrent;

  /// No description provided for @sftpBookmarksTooltip.
  ///
  /// In zh, this message translates to:
  /// **'目录书签'**
  String get sftpBookmarksTooltip;

  /// No description provided for @sftpCopyCurrentPathTooltip.
  ///
  /// In zh, this message translates to:
  /// **'复制当前路径'**
  String get sftpCopyCurrentPathTooltip;

  /// No description provided for @sftpEmptyDir.
  ///
  /// In zh, this message translates to:
  /// **'当前目录为空'**
  String get sftpEmptyDir;

  /// No description provided for @sftpMenuViewEdit.
  ///
  /// In zh, this message translates to:
  /// **'查看 / 编辑文本'**
  String get sftpMenuViewEdit;

  /// No description provided for @sftpMenuDownloadExport.
  ///
  /// In zh, this message translates to:
  /// **'下载到本地'**
  String get sftpMenuDownloadExport;

  /// No description provided for @sftpMenuCopyPath.
  ///
  /// In zh, this message translates to:
  /// **'复制绝对路径'**
  String get sftpMenuCopyPath;

  /// No description provided for @sftpMenuChmod.
  ///
  /// In zh, this message translates to:
  /// **'修改权限 (chmod)'**
  String get sftpMenuChmod;

  /// No description provided for @sftpDownloadShareText.
  ///
  /// In zh, this message translates to:
  /// **'Pi Cloud SFTP 下载：{fileName}'**
  String sftpDownloadShareText(String fileName);

  /// No description provided for @sftpForbidDeleteRoot.
  ///
  /// In zh, this message translates to:
  /// **'禁止删除根目录'**
  String get sftpForbidDeleteRoot;

  /// No description provided for @sftpChmodRead.
  ///
  /// In zh, this message translates to:
  /// **'读'**
  String get sftpChmodRead;

  /// No description provided for @sftpChmodWrite.
  ///
  /// In zh, this message translates to:
  /// **'写'**
  String get sftpChmodWrite;

  /// No description provided for @sftpChmodExec.
  ///
  /// In zh, this message translates to:
  /// **'执行'**
  String get sftpChmodExec;

  /// No description provided for @sftpChmodTitle.
  ///
  /// In zh, this message translates to:
  /// **'修改权限：{name}'**
  String sftpChmodTitle(String name);

  /// No description provided for @sftpChmodOctalLabel.
  ///
  /// In zh, this message translates to:
  /// **'八进制权限（如 644 / 755）'**
  String get sftpChmodOctalLabel;

  /// No description provided for @sftpChmodOwner.
  ///
  /// In zh, this message translates to:
  /// **'所有者'**
  String get sftpChmodOwner;

  /// No description provided for @sftpChmodGroup.
  ///
  /// In zh, this message translates to:
  /// **'用户组'**
  String get sftpChmodGroup;

  /// No description provided for @sftpChmodOthers.
  ///
  /// In zh, this message translates to:
  /// **'其他人'**
  String get sftpChmodOthers;

  /// No description provided for @sftpChmodApply.
  ///
  /// In zh, this message translates to:
  /// **'应用权限'**
  String get sftpChmodApply;

  /// No description provided for @sftpEditorNoMatch.
  ///
  /// In zh, this message translates to:
  /// **'未找到匹配内容'**
  String get sftpEditorNoMatch;

  /// No description provided for @sftpEditorNoReplaceMatch.
  ///
  /// In zh, this message translates to:
  /// **'未找到可替换内容'**
  String get sftpEditorNoReplaceMatch;

  /// No description provided for @sftpEditorReplacedCount.
  ///
  /// In zh, this message translates to:
  /// **'已替换 {count} 处'**
  String sftpEditorReplacedCount(int count);

  /// No description provided for @sftpEditorSavedWithBak.
  ///
  /// In zh, this message translates to:
  /// **'已保存并备份 {name}.bak'**
  String sftpEditorSavedWithBak(String name);

  /// No description provided for @sftpEditorSaved.
  ///
  /// In zh, this message translates to:
  /// **'已保存 {name}'**
  String sftpEditorSaved(String name);

  /// No description provided for @sftpEditorSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'保存失败：{error}'**
  String sftpEditorSaveFailed(String error);

  /// No description provided for @sftpEditorDiscardTitle.
  ///
  /// In zh, this message translates to:
  /// **'放弃未保存的修改？'**
  String get sftpEditorDiscardTitle;

  /// No description provided for @sftpEditorDiscardContent.
  ///
  /// In zh, this message translates to:
  /// **'「{name}」还有未保存的更改，离开后将丢失。'**
  String sftpEditorDiscardContent(String name);

  /// No description provided for @sftpEditorContinueEditing.
  ///
  /// In zh, this message translates to:
  /// **'继续编辑'**
  String get sftpEditorContinueEditing;

  /// No description provided for @sftpEditorDiscardButton.
  ///
  /// In zh, this message translates to:
  /// **'放弃更改'**
  String get sftpEditorDiscardButton;

  /// No description provided for @sftpEditorCollapseFind.
  ///
  /// In zh, this message translates to:
  /// **'收起查找'**
  String get sftpEditorCollapseFind;

  /// No description provided for @sftpEditorFindReplace.
  ///
  /// In zh, this message translates to:
  /// **'查找/替换'**
  String get sftpEditorFindReplace;

  /// No description provided for @sftpEditorModeLines.
  ///
  /// In zh, this message translates to:
  /// **'编辑模式（共 {count} 行）'**
  String sftpEditorModeLines(int count);

  /// No description provided for @sftpEditorBackupSwitch.
  ///
  /// In zh, this message translates to:
  /// **'保存前生成 .bak 备份'**
  String get sftpEditorBackupSwitch;

  /// No description provided for @sftpEditorFindHint.
  ///
  /// In zh, this message translates to:
  /// **'查找内容…'**
  String get sftpEditorFindHint;

  /// No description provided for @sftpEditorReplaceHint.
  ///
  /// In zh, this message translates to:
  /// **'替换为…'**
  String get sftpEditorReplaceHint;

  /// No description provided for @sftpEditorReplaceAll.
  ///
  /// In zh, this message translates to:
  /// **'全部替换'**
  String get sftpEditorReplaceAll;

  /// No description provided for @sftpEditorEmptyHint.
  ///
  /// In zh, this message translates to:
  /// **'文件内容为空…'**
  String get sftpEditorEmptyHint;

  /// No description provided for @tunnelNeedHostFirst.
  ///
  /// In zh, this message translates to:
  /// **'请先添加一个 SSH 主机'**
  String get tunnelNeedHostFirst;

  /// No description provided for @tunnelHostMissing.
  ///
  /// In zh, this message translates to:
  /// **'关联的 SSH 主机已不存在'**
  String get tunnelHostMissing;

  /// No description provided for @tunnelSshNotReady.
  ///
  /// In zh, this message translates to:
  /// **'SSH 连接未就绪：{status}'**
  String tunnelSshNotReady(String status);

  /// No description provided for @tunnelDeleteTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除端口转发规则'**
  String get tunnelDeleteTitle;

  /// No description provided for @tunnelDeleteContent.
  ///
  /// In zh, this message translates to:
  /// **'确定删除「{name}」（{mapping}）吗？'**
  String tunnelDeleteContent(String name, String mapping);

  /// No description provided for @tunnelTabTitle.
  ///
  /// In zh, this message translates to:
  /// **'隧道 - {name}'**
  String tunnelTabTitle(String name);

  /// No description provided for @tunnelPageHostTitle.
  ///
  /// In zh, this message translates to:
  /// **'端口转发 - {host}'**
  String tunnelPageHostTitle(String host);

  /// No description provided for @tunnelPageTitle.
  ///
  /// In zh, this message translates to:
  /// **'SSH 本地端口转发'**
  String get tunnelPageTitle;

  /// No description provided for @tunnelStopAllTooltip.
  ///
  /// In zh, this message translates to:
  /// **'停止全部隧道'**
  String get tunnelStopAllTooltip;

  /// No description provided for @tunnelNewRuleButton.
  ///
  /// In zh, this message translates to:
  /// **'新建转发规则'**
  String get tunnelNewRuleButton;

  /// No description provided for @tunnelEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'暂无端口转发规则'**
  String get tunnelEmptyTitle;

  /// No description provided for @tunnelEmptyDesc.
  ///
  /// In zh, this message translates to:
  /// **'将服务器上仅监听 127.0.0.1 的管理面板映射到本机端口，可在工作台直接访问'**
  String get tunnelEmptyDesc;

  /// No description provided for @tunnelUnknownHost.
  ///
  /// In zh, this message translates to:
  /// **'未知主机'**
  String get tunnelUnknownHost;

  /// No description provided for @tunnelRunningStats.
  ///
  /// In zh, this message translates to:
  /// **'运行中，活跃连接 {active}，已转发 {bytes}'**
  String tunnelRunningStats(int active, String bytes);

  /// No description provided for @tunnelOpenInWorkbench.
  ///
  /// In zh, this message translates to:
  /// **'工作台打开'**
  String get tunnelOpenInWorkbench;

  /// No description provided for @tunnelCopiedUrl.
  ///
  /// In zh, this message translates to:
  /// **'已复制 {url}'**
  String tunnelCopiedUrl(String url);

  /// No description provided for @tunnelCopyUrl.
  ///
  /// In zh, this message translates to:
  /// **'复制地址'**
  String get tunnelCopyUrl;

  /// No description provided for @tunnelNewSheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'新建本地端口转发'**
  String get tunnelNewSheetTitle;

  /// No description provided for @tunnelEditSheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'编辑端口转发规则'**
  String get tunnelEditSheetTitle;

  /// No description provided for @tunnelHostField.
  ///
  /// In zh, this message translates to:
  /// **'关联 SSH 主机'**
  String get tunnelHostField;

  /// No description provided for @tunnelNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'规则名称'**
  String get tunnelNameLabel;

  /// No description provided for @tunnelNameHint.
  ///
  /// In zh, this message translates to:
  /// **'如：内网管理后台 / Grafana'**
  String get tunnelNameHint;

  /// No description provided for @tunnelNameRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入规则名称'**
  String get tunnelNameRequired;

  /// No description provided for @tunnelLocalPortLabel.
  ///
  /// In zh, this message translates to:
  /// **'本机端口'**
  String get tunnelLocalPortLabel;

  /// No description provided for @tunnelLocalPortRangeError.
  ///
  /// In zh, this message translates to:
  /// **'需 1024-65535'**
  String get tunnelLocalPortRangeError;

  /// No description provided for @tunnelSchemeLabel.
  ///
  /// In zh, this message translates to:
  /// **'打开协议'**
  String get tunnelSchemeLabel;

  /// No description provided for @tunnelRemoteHostLabel.
  ///
  /// In zh, this message translates to:
  /// **'远端目标主机'**
  String get tunnelRemoteHostLabel;

  /// No description provided for @tunnelRemoteHostRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入远端主机'**
  String get tunnelRemoteHostRequired;

  /// No description provided for @tunnelRemotePortLabel.
  ///
  /// In zh, this message translates to:
  /// **'远端端口'**
  String get tunnelRemotePortLabel;

  /// No description provided for @tunnelSaveRuleButton.
  ///
  /// In zh, this message translates to:
  /// **'保存规则'**
  String get tunnelSaveRuleButton;

  /// No description provided for @tunnelStartNeedSsh.
  ///
  /// In zh, this message translates to:
  /// **'SSH 会话未连接，无法开启端口转发'**
  String get tunnelStartNeedSsh;

  /// No description provided for @tunnelLocalListenError.
  ///
  /// In zh, this message translates to:
  /// **'本地监听异常：{error}'**
  String tunnelLocalListenError(String error);

  /// No description provided for @tunnelBindLocalPortFailed.
  ///
  /// In zh, this message translates to:
  /// **'绑定本地端口 {port} 失败：{error}'**
  String tunnelBindLocalPortFailed(int port, String error);

  /// No description provided for @tunnelStoppedByDisconnect.
  ///
  /// In zh, this message translates to:
  /// **'SSH 会话已断开，隧道已停止'**
  String get tunnelStoppedByDisconnect;

  /// No description provided for @opsExitCode.
  ///
  /// In zh, this message translates to:
  /// **'命令退出码 {code}'**
  String opsExitCode(int code);

  /// No description provided for @opsConnectHostFailed.
  ///
  /// In zh, this message translates to:
  /// **'连接主机失败：{error}'**
  String opsConnectHostFailed(String error);

  /// No description provided for @opsStopContainerTitle.
  ///
  /// In zh, this message translates to:
  /// **'停止容器'**
  String get opsStopContainerTitle;

  /// No description provided for @opsRestartContainerTitle.
  ///
  /// In zh, this message translates to:
  /// **'重启容器'**
  String get opsRestartContainerTitle;

  /// No description provided for @opsContainerActionConfirm.
  ///
  /// In zh, this message translates to:
  /// **'{action, select, stop{确定停止容器「{name}」吗？} restart{确定重启容器「{name}」吗？} other{确定对容器「{name}」执行 {action} 吗？}}'**
  String opsContainerActionConfirm(String name, String action);

  /// No description provided for @opsActionExecuted.
  ///
  /// In zh, this message translates to:
  /// **'{action, select, start{已启动「{name}」} stop{已停止「{name}」} restart{已重启「{name}」} reload{已重载「{name}」} other{已对「{name}」执行 {action}}}'**
  String opsActionExecuted(String name, String action);

  /// No description provided for @opsActionFailed.
  ///
  /// In zh, this message translates to:
  /// **'操作失败：{error}'**
  String opsActionFailed(String error);

  /// No description provided for @opsContainerLogsTitle.
  ///
  /// In zh, this message translates to:
  /// **'容器日志：{name}'**
  String opsContainerLogsTitle(String name);

  /// No description provided for @opsStopServiceTitle.
  ///
  /// In zh, this message translates to:
  /// **'停止服务'**
  String get opsStopServiceTitle;

  /// No description provided for @opsRestartServiceTitle.
  ///
  /// In zh, this message translates to:
  /// **'重启服务'**
  String get opsRestartServiceTitle;

  /// No description provided for @opsServiceActionConfirm.
  ///
  /// In zh, this message translates to:
  /// **'{action, select, stop{确定停止 Systemd 服务「{name}」吗？} restart{确定重启 Systemd 服务「{name}」吗？} other{确定对 Systemd 服务「{name}」执行 {action} 吗？}}'**
  String opsServiceActionConfirm(String name, String action);

  /// No description provided for @opsExecFailed.
  ///
  /// In zh, this message translates to:
  /// **'执行失败：{error}'**
  String opsExecFailed(String error);

  /// No description provided for @opsServiceLogsTitle.
  ///
  /// In zh, this message translates to:
  /// **'服务日志：{name}'**
  String opsServiceLogsTitle(String name);

  /// No description provided for @opsAddTrackedUnitTitle.
  ///
  /// In zh, this message translates to:
  /// **'添加关注的 Systemd 服务'**
  String get opsAddTrackedUnitTitle;

  /// No description provided for @opsUnitNameHint.
  ///
  /// In zh, this message translates to:
  /// **'输入服务名（如 nginx / caddy）'**
  String get opsUnitNameHint;

  /// No description provided for @opsScanAllUnits.
  ///
  /// In zh, this message translates to:
  /// **'扫描主机全部服务'**
  String get opsScanAllUnits;

  /// No description provided for @opsFilterScanHint.
  ///
  /// In zh, this message translates to:
  /// **'过滤扫描结果…'**
  String get opsFilterScanHint;

  /// No description provided for @opsSearchContainerHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索容器名称或镜像…'**
  String get opsSearchContainerHint;

  /// No description provided for @opsFetchCpuMem.
  ///
  /// In zh, this message translates to:
  /// **'拉取 CPU/内存'**
  String get opsFetchCpuMem;

  /// No description provided for @opsFetchContainersFailed.
  ///
  /// In zh, this message translates to:
  /// **'拉取容器失败'**
  String get opsFetchContainersFailed;

  /// No description provided for @opsDockerSudoHint.
  ///
  /// In zh, this message translates to:
  /// **'提示：若当前登录用户无 Docker 权限，可切换右上角「sudo」或将用户加入 docker 组'**
  String get opsDockerSudoHint;

  /// No description provided for @opsNoMatchingContainers.
  ///
  /// In zh, this message translates to:
  /// **'未找到匹配的 Docker 容器'**
  String get opsNoMatchingContainers;

  /// No description provided for @opsContainerPorts.
  ///
  /// In zh, this message translates to:
  /// **'端口：{ports}'**
  String opsContainerPorts(String ports);

  /// No description provided for @opsContainerStats.
  ///
  /// In zh, this message translates to:
  /// **'CPU {cpu}  内存 {mem}'**
  String opsContainerStats(String cpu, String mem);

  /// No description provided for @opsTrackedUnitsHeader.
  ///
  /// In zh, this message translates to:
  /// **'关注服务（{count}）'**
  String opsTrackedUnitsHeader(int count);

  /// No description provided for @opsAddScanUnitsButton.
  ///
  /// In zh, this message translates to:
  /// **'添加 / 扫描服务'**
  String get opsAddScanUnitsButton;

  /// No description provided for @opsFetchSystemdFailed.
  ///
  /// In zh, this message translates to:
  /// **'拉取 Systemd 状态失败：{error}'**
  String opsFetchSystemdFailed(String error);

  /// No description provided for @opsNoTrackedUnits.
  ///
  /// In zh, this message translates to:
  /// **'暂无关注的 Systemd 服务，点击右上角添加'**
  String get opsNoTrackedUnits;

  /// No description provided for @opsRemoveTrackedTooltip.
  ///
  /// In zh, this message translates to:
  /// **'移出关注列表'**
  String get opsRemoveTrackedTooltip;

  /// No description provided for @opsUnitAutoStart.
  ///
  /// In zh, this message translates to:
  /// **'自启：{state}'**
  String opsUnitAutoStart(String state);

  /// No description provided for @opsUnitMemorySuffix.
  ///
  /// In zh, this message translates to:
  /// **'，内存 {size}'**
  String opsUnitMemorySuffix(String size);

  /// No description provided for @opsPageTitle.
  ///
  /// In zh, this message translates to:
  /// **'容器与服务 - {host}'**
  String opsPageTitle(String host);

  /// No description provided for @opsTabDocker.
  ///
  /// In zh, this message translates to:
  /// **'Docker'**
  String get opsTabDocker;

  /// No description provided for @opsTabSystemd.
  ///
  /// In zh, this message translates to:
  /// **'Systemd'**
  String get opsTabSystemd;

  /// No description provided for @opsTabSchedules.
  ///
  /// In zh, this message translates to:
  /// **'定时任务'**
  String get opsTabSchedules;

  /// No description provided for @opsTabSystem.
  ///
  /// In zh, this message translates to:
  /// **'系统'**
  String get opsTabSystem;

  /// No description provided for @opsRetryConnect.
  ///
  /// In zh, this message translates to:
  /// **'重试连接'**
  String get opsRetryConnect;

  /// No description provided for @opsStreamStartFailed.
  ///
  /// In zh, this message translates to:
  /// **'开启实时日志失败：{error}'**
  String opsStreamStartFailed(String error);

  /// No description provided for @opsStopStreamTooltip.
  ///
  /// In zh, this message translates to:
  /// **'停止实时跟踪'**
  String get opsStopStreamTooltip;

  /// No description provided for @opsStartStreamTooltip.
  ///
  /// In zh, this message translates to:
  /// **'开启实时流式日志'**
  String get opsStartStreamTooltip;

  /// No description provided for @opsCopyCurrentLogsTooltip.
  ///
  /// In zh, this message translates to:
  /// **'复制当前日志'**
  String get opsCopyCurrentLogsTooltip;

  /// No description provided for @opsCopiedLogLines.
  ///
  /// In zh, this message translates to:
  /// **'已复制 {count} 行日志'**
  String opsCopiedLogLines(int count);

  /// No description provided for @opsRefreshSnapshotTooltip.
  ///
  /// In zh, this message translates to:
  /// **'刷新快照'**
  String get opsRefreshSnapshotTooltip;

  /// No description provided for @opsFilterLogsHint.
  ///
  /// In zh, this message translates to:
  /// **'关键词过滤日志…'**
  String get opsFilterLogsHint;

  /// No description provided for @opsTailLines.
  ///
  /// In zh, this message translates to:
  /// **'{count} 行'**
  String opsTailLines(int count);

  /// No description provided for @opsNoLogOutput.
  ///
  /// In zh, this message translates to:
  /// **'暂无日志输出'**
  String get opsNoLogOutput;

  /// No description provided for @opsLogJumpToBottom.
  ///
  /// In zh, this message translates to:
  /// **'回到底部'**
  String get opsLogJumpToBottom;

  /// No description provided for @opsSystemLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在采集系统信息…'**
  String get opsSystemLoading;

  /// No description provided for @opsSystemOverviewFailed.
  ///
  /// In zh, this message translates to:
  /// **'采集系统概览失败：{error}'**
  String opsSystemOverviewFailed(String error);

  /// No description provided for @opsSystemUptimeDaysHours.
  ///
  /// In zh, this message translates to:
  /// **'{days}天{hours}小时'**
  String opsSystemUptimeDaysHours(int days, int hours);

  /// No description provided for @opsSystemUptimeHoursMinutes.
  ///
  /// In zh, this message translates to:
  /// **'{hours}小时{minutes}分'**
  String opsSystemUptimeHoursMinutes(int hours, int minutes);

  /// No description provided for @opsSystemUptimeMinutes.
  ///
  /// In zh, this message translates to:
  /// **'{minutes}分钟'**
  String opsSystemUptimeMinutes(int minutes);

  /// No description provided for @opsSystemUptimeLabel.
  ///
  /// In zh, this message translates to:
  /// **'运行 {uptime}'**
  String opsSystemUptimeLabel(String uptime);

  /// No description provided for @opsSystemLoadLabel.
  ///
  /// In zh, this message translates to:
  /// **'负载 {load1} / {load5} / {load15}'**
  String opsSystemLoadLabel(String load1, String load5, String load15);

  /// No description provided for @opsSystemMemoryLabel.
  ///
  /// In zh, this message translates to:
  /// **'内存'**
  String get opsSystemMemoryLabel;

  /// No description provided for @opsSystemSwapLabel.
  ///
  /// In zh, this message translates to:
  /// **'Swap'**
  String get opsSystemSwapLabel;

  /// No description provided for @opsSystemSectionDisks.
  ///
  /// In zh, this message translates to:
  /// **'磁盘 ({count})'**
  String opsSystemSectionDisks(int count);

  /// No description provided for @opsSystemSectionPorts.
  ///
  /// In zh, this message translates to:
  /// **'端口 ({count})'**
  String opsSystemSectionPorts(int count);

  /// No description provided for @opsSystemSectionProcesses.
  ///
  /// In zh, this message translates to:
  /// **'进程 ({count})'**
  String opsSystemSectionProcesses(int count);

  /// No description provided for @opsSystemShowVirtualMounts.
  ///
  /// In zh, this message translates to:
  /// **'显示虚拟挂载 ({count})'**
  String opsSystemShowVirtualMounts(int count);

  /// No description provided for @opsSystemDisksFailed.
  ///
  /// In zh, this message translates to:
  /// **'读取磁盘占用失败：{error}'**
  String opsSystemDisksFailed(String error);

  /// No description provided for @opsSystemNoDisks.
  ///
  /// In zh, this message translates to:
  /// **'未检测到磁盘挂载信息'**
  String get opsSystemNoDisks;

  /// No description provided for @opsSystemDiskAvail.
  ///
  /// In zh, this message translates to:
  /// **'可用 {size}'**
  String opsSystemDiskAvail(String size);

  /// No description provided for @opsSystemOpenInSftp.
  ///
  /// In zh, this message translates to:
  /// **'SFTP 打开'**
  String get opsSystemOpenInSftp;

  /// No description provided for @opsSystemScanTopDirs.
  ///
  /// In zh, this message translates to:
  /// **'扫大目录'**
  String get opsSystemScanTopDirs;

  /// No description provided for @opsSystemRescanTopDirs.
  ///
  /// In zh, this message translates to:
  /// **'重扫目录'**
  String get opsSystemRescanTopDirs;

  /// No description provided for @opsSystemNoSubdirs.
  ///
  /// In zh, this message translates to:
  /// **'该挂载点下暂无可统计子目录'**
  String get opsSystemNoSubdirs;

  /// No description provided for @opsSystemSearchPortsHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索端口号、监听地址或进程…'**
  String get opsSystemSearchPortsHint;

  /// No description provided for @opsSystemOnlyPublicPorts.
  ///
  /// In zh, this message translates to:
  /// **'仅公开监听'**
  String get opsSystemOnlyPublicPorts;

  /// No description provided for @opsSystemPortsSudoHint.
  ///
  /// In zh, this message translates to:
  /// **'提示：开启右上角 sudo 可完整查看进程名'**
  String get opsSystemPortsSudoHint;

  /// No description provided for @opsSystemPortsFailed.
  ///
  /// In zh, this message translates to:
  /// **'读取监听端口失败：{error}'**
  String opsSystemPortsFailed(String error);

  /// No description provided for @opsSystemNoMatchingPorts.
  ///
  /// In zh, this message translates to:
  /// **'未找到匹配的监听端口'**
  String get opsSystemNoMatchingPorts;

  /// No description provided for @opsSystemPortCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制地址 {endpoint}'**
  String opsSystemPortCopied(String endpoint);

  /// No description provided for @opsSystemPortPublicBadge.
  ///
  /// In zh, this message translates to:
  /// **'公开'**
  String get opsSystemPortPublicBadge;

  /// No description provided for @opsSystemPortLocalBadge.
  ///
  /// In zh, this message translates to:
  /// **'本机'**
  String get opsSystemPortLocalBadge;

  /// No description provided for @opsSystemSearchProcessesHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索进程名、PID、用户或命令…'**
  String get opsSystemSearchProcessesHint;

  /// No description provided for @opsSystemSortByCpu.
  ///
  /// In zh, this message translates to:
  /// **'按 CPU'**
  String get opsSystemSortByCpu;

  /// No description provided for @opsSystemSortByMemory.
  ///
  /// In zh, this message translates to:
  /// **'按内存'**
  String get opsSystemSortByMemory;

  /// No description provided for @opsSystemShowingProcesses.
  ///
  /// In zh, this message translates to:
  /// **'显示 {shown}/{total}'**
  String opsSystemShowingProcesses(int shown, int total);

  /// No description provided for @opsSystemProcessesFailed.
  ///
  /// In zh, this message translates to:
  /// **'读取进程列表失败：{error}'**
  String opsSystemProcessesFailed(String error);

  /// No description provided for @opsSystemNoMatchingProcesses.
  ///
  /// In zh, this message translates to:
  /// **'未找到匹配的运行进程'**
  String get opsSystemNoMatchingProcesses;

  /// No description provided for @opsSystemCopyCommand.
  ///
  /// In zh, this message translates to:
  /// **'复制命令'**
  String get opsSystemCopyCommand;

  /// No description provided for @opsSystemCommandCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制完整命令行'**
  String get opsSystemCommandCopied;

  /// No description provided for @opsSystemTerminateTitle.
  ///
  /// In zh, this message translates to:
  /// **'终止进程'**
  String get opsSystemTerminateTitle;

  /// No description provided for @opsSystemForceKillTitle.
  ///
  /// In zh, this message translates to:
  /// **'强制结束进程'**
  String get opsSystemForceKillTitle;

  /// No description provided for @opsSystemTerminateButton.
  ///
  /// In zh, this message translates to:
  /// **'终止 (TERM)'**
  String get opsSystemTerminateButton;

  /// No description provided for @opsSystemForceKillButton.
  ///
  /// In zh, this message translates to:
  /// **'强制结束 (KILL)'**
  String get opsSystemForceKillButton;

  /// No description provided for @opsSystemKillConfirm.
  ///
  /// In zh, this message translates to:
  /// **'确定向进程「{name}」（PID {pid}）发送 {signal} 信号吗？'**
  String opsSystemKillConfirm(String name, int pid, String signal);

  /// No description provided for @opsSystemKillSent.
  ///
  /// In zh, this message translates to:
  /// **'已向 PID {pid} 发送 {signal}'**
  String opsSystemKillSent(int pid, String signal);

  /// No description provided for @opsScheduleLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在采集定时任务…'**
  String get opsScheduleLoading;

  /// No description provided for @opsScheduleSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索定时器、服务名、命令或来源…'**
  String get opsScheduleSearchHint;

  /// No description provided for @opsScheduleSystemdCount.
  ///
  /// In zh, this message translates to:
  /// **'Systemd ({count})'**
  String opsScheduleSystemdCount(int count);

  /// No description provided for @opsScheduleCronCount.
  ///
  /// In zh, this message translates to:
  /// **'Cron ({count})'**
  String opsScheduleCronCount(int count);

  /// No description provided for @opsScheduleSudoHint.
  ///
  /// In zh, this message translates to:
  /// **'提示：开启右上角 sudo 可读取 root 用户的 crontab'**
  String get opsScheduleSudoHint;

  /// No description provided for @opsScheduleFetchFailed.
  ///
  /// In zh, this message translates to:
  /// **'读取定时任务失败：{error}'**
  String opsScheduleFetchFailed(String error);

  /// No description provided for @opsScheduleSystemdHeader.
  ///
  /// In zh, this message translates to:
  /// **'Systemd Timers（{count}）'**
  String opsScheduleSystemdHeader(int count);

  /// No description provided for @opsScheduleSystemdUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'当前主机未检测到 systemctl，跳过 Systemd Timers'**
  String get opsScheduleSystemdUnavailable;

  /// No description provided for @opsScheduleNoTimers.
  ///
  /// In zh, this message translates to:
  /// **'暂无匹配的 Systemd Timer'**
  String get opsScheduleNoTimers;

  /// No description provided for @opsScheduleCronHeader.
  ///
  /// In zh, this message translates to:
  /// **'Crontab 任务（{count}）'**
  String opsScheduleCronHeader(int count);

  /// No description provided for @opsScheduleNoCron.
  ///
  /// In zh, this message translates to:
  /// **'暂无匹配的 Crontab 定时任务'**
  String get opsScheduleNoCron;

  /// No description provided for @opsScheduleActiveBadge.
  ///
  /// In zh, this message translates to:
  /// **'已调度'**
  String get opsScheduleActiveBadge;

  /// No description provided for @opsScheduleInactiveBadge.
  ///
  /// In zh, this message translates to:
  /// **'未调度'**
  String get opsScheduleInactiveBadge;

  /// No description provided for @opsScheduleActivates.
  ///
  /// In zh, this message translates to:
  /// **'触发目标：{unit}'**
  String opsScheduleActivates(String unit);

  /// No description provided for @opsScheduleNextRun.
  ///
  /// In zh, this message translates to:
  /// **'下次'**
  String get opsScheduleNextRun;

  /// No description provided for @opsScheduleLastRun.
  ///
  /// In zh, this message translates to:
  /// **'上次'**
  String get opsScheduleLastRun;

  /// No description provided for @opsScheduleViewUnitLogs.
  ///
  /// In zh, this message translates to:
  /// **'查看日志'**
  String get opsScheduleViewUnitLogs;

  /// No description provided for @opsScheduleCommandCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制 Cron 命令'**
  String get opsScheduleCommandCopied;

  /// No description provided for @keepAliveNotificationTitle.
  ///
  /// In zh, this message translates to:
  /// **'Pi Cloud 运行中'**
  String get keepAliveNotificationTitle;

  /// No description provided for @keepAliveNotificationIdle.
  ///
  /// In zh, this message translates to:
  /// **'正在保持连接活跃'**
  String get keepAliveNotificationIdle;

  /// No description provided for @keepAliveSessionsPart.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个 SSH 会话'**
  String keepAliveSessionsPart(int count);

  /// No description provided for @keepAliveTunnelsPart.
  ///
  /// In zh, this message translates to:
  /// **'{count} 条端口隧道'**
  String keepAliveTunnelsPart(int count);

  /// No description provided for @keepAliveDisconnectAction.
  ///
  /// In zh, this message translates to:
  /// **'全部断开'**
  String get keepAliveDisconnectAction;

  /// No description provided for @keepAliveChannelName.
  ///
  /// In zh, this message translates to:
  /// **'后台保活'**
  String get keepAliveChannelName;

  /// No description provided for @keepAliveChannelDesc.
  ///
  /// In zh, this message translates to:
  /// **'在活跃 SSH 会话与端口隧道运行期间保持后台连接不断开'**
  String get keepAliveChannelDesc;

  /// No description provided for @settingsAdBlockTitle.
  ///
  /// In zh, this message translates to:
  /// **'广告屏蔽'**
  String get settingsAdBlockTitle;

  /// No description provided for @settingsAdBlockSub.
  ///
  /// In zh, this message translates to:
  /// **'拦截常见广告与统计追踪请求，并隐藏空白广告位'**
  String get settingsAdBlockSub;

  /// No description provided for @settingsAdBlockAllowlistTitle.
  ///
  /// In zh, this message translates to:
  /// **'广告屏蔽放行站点'**
  String get settingsAdBlockAllowlistTitle;

  /// No description provided for @settingsAdBlockAllowlistCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个站点'**
  String settingsAdBlockAllowlistCount(int count);

  /// No description provided for @settingsAdBlockAllowlistEmpty.
  ///
  /// In zh, this message translates to:
  /// **'当前没有放行站点，可在内置浏览器菜单中按站点切换'**
  String get settingsAdBlockAllowlistEmpty;

  /// No description provided for @workbenchAdBlockSitePaused.
  ///
  /// In zh, this message translates to:
  /// **'已对 {host} 停用广告屏蔽'**
  String workbenchAdBlockSitePaused(String host);

  /// No description provided for @workbenchAdBlockSiteResumed.
  ///
  /// In zh, this message translates to:
  /// **'已对 {host} 恢复广告屏蔽'**
  String workbenchAdBlockSiteResumed(String host);

  /// No description provided for @settingsBrowserUaTitle.
  ///
  /// In zh, this message translates to:
  /// **'浏览器 User-Agent'**
  String get settingsBrowserUaTitle;

  /// No description provided for @settingsBrowserUaSub.
  ///
  /// In zh, this message translates to:
  /// **'自定义内置浏览器请求标识，解决 WebView 兼容或站点拦截'**
  String get settingsBrowserUaSub;

  /// No description provided for @settingsMaxActiveTabsTitle.
  ///
  /// In zh, this message translates to:
  /// **'最大保活标签数'**
  String get settingsMaxActiveTabsTitle;

  /// No description provided for @settingsMaxActiveTabsSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'超出上限后自动关闭最久未访问的标签'**
  String get settingsMaxActiveTabsSubtitle;

  /// No description provided for @settingsMaxActiveTabsOption.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个标签'**
  String settingsMaxActiveTabsOption(int count);

  /// No description provided for @browserUaGlobalSheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'全局浏览器 User-Agent'**
  String get browserUaGlobalSheetTitle;

  /// No description provided for @browserUaTabSheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'当前标签 User-Agent'**
  String get browserUaTabSheetTitle;

  /// No description provided for @browserUaFollowGlobal.
  ///
  /// In zh, this message translates to:
  /// **'跟随全局设置'**
  String get browserUaFollowGlobal;

  /// No description provided for @browserUaFollowGlobalDesc.
  ///
  /// In zh, this message translates to:
  /// **'当前全局：{label}'**
  String browserUaFollowGlobalDesc(String label);

  /// No description provided for @browserUaPresetSystem.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统默认'**
  String get browserUaPresetSystem;

  /// No description provided for @browserUaPresetSystemDesc.
  ///
  /// In zh, this message translates to:
  /// **'移动版使用系统 WebView 默认 UA，桌面版使用 Chrome'**
  String get browserUaPresetSystemDesc;

  /// No description provided for @browserUaPresetChromeMobile.
  ///
  /// In zh, this message translates to:
  /// **'Chrome 移动版'**
  String get browserUaPresetChromeMobile;

  /// No description provided for @browserUaPresetChromeMobileDesc.
  ///
  /// In zh, this message translates to:
  /// **'标准 Android Chrome 标识（不含 wv，适合 OAuth 与现代站点）'**
  String get browserUaPresetChromeMobileDesc;

  /// No description provided for @browserUaPresetChromeDesktop.
  ///
  /// In zh, this message translates to:
  /// **'Chrome 桌面版'**
  String get browserUaPresetChromeDesktop;

  /// No description provided for @browserUaPresetChromeDesktopDesc.
  ///
  /// In zh, this message translates to:
  /// **'标准桌面 Chrome 标识，自动配合桌面视图'**
  String get browserUaPresetChromeDesktopDesc;

  /// No description provided for @browserUaPresetSafariIos.
  ///
  /// In zh, this message translates to:
  /// **'Safari（iPhone）'**
  String get browserUaPresetSafariIos;

  /// No description provided for @browserUaPresetSafariIosDesc.
  ///
  /// In zh, this message translates to:
  /// **'iOS 移动端 Safari 标识'**
  String get browserUaPresetSafariIosDesc;

  /// No description provided for @browserUaPresetSafariMacos.
  ///
  /// In zh, this message translates to:
  /// **'Safari（macOS）'**
  String get browserUaPresetSafariMacos;

  /// No description provided for @browserUaPresetSafariMacosDesc.
  ///
  /// In zh, this message translates to:
  /// **'macOS 桌面端 Safari 标识，自动配合桌面视图'**
  String get browserUaPresetSafariMacosDesc;

  /// No description provided for @browserUaPresetCustom.
  ///
  /// In zh, this message translates to:
  /// **'自定义'**
  String get browserUaPresetCustom;

  /// No description provided for @browserUaPresetCustomDesc.
  ///
  /// In zh, this message translates to:
  /// **'手动输入任意 User-Agent 字符串'**
  String get browserUaPresetCustomDesc;

  /// No description provided for @browserUaCustomFieldLabel.
  ///
  /// In zh, this message translates to:
  /// **'自定义 User-Agent'**
  String get browserUaCustomFieldLabel;

  /// No description provided for @browserUaCustomFieldHint.
  ///
  /// In zh, this message translates to:
  /// **'输入完整 User-Agent 字符串…'**
  String get browserUaCustomFieldHint;

  /// No description provided for @browserUaCustomRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入自定义 User-Agent 内容'**
  String get browserUaCustomRequired;

  /// No description provided for @browserUaFillTemplate.
  ///
  /// In zh, this message translates to:
  /// **'填入 Chrome 模板'**
  String get browserUaFillTemplate;

  /// No description provided for @browserUaApplyAction.
  ///
  /// In zh, this message translates to:
  /// **'应用'**
  String get browserUaApplyAction;

  /// No description provided for @workbenchMenuUserAgent.
  ///
  /// In zh, this message translates to:
  /// **'User-Agent'**
  String get workbenchMenuUserAgent;

  /// No description provided for @workbenchUaUpdated.
  ///
  /// In zh, this message translates to:
  /// **'当前标签已切换为「{label}」并重新加载'**
  String workbenchUaUpdated(String label);

  /// No description provided for @workbenchUaRestoredGlobal.
  ///
  /// In zh, this message translates to:
  /// **'当前标签已恢复跟随全局 User-Agent 并重新加载'**
  String get workbenchUaRestoredGlobal;

  /// No description provided for @domainsTabTitle.
  ///
  /// In zh, this message translates to:
  /// **'域名'**
  String get domainsTabTitle;

  /// No description provided for @domainsSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索域名、备注、注册商或 DNS…'**
  String get domainsSearchHint;

  /// No description provided for @domainsAddButton.
  ///
  /// In zh, this message translates to:
  /// **'登记域名'**
  String get domainsAddButton;

  /// No description provided for @domainsExtractButton.
  ///
  /// In zh, this message translates to:
  /// **'从服务提取'**
  String get domainsExtractButton;

  /// No description provided for @domainsEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'尚未登记域名'**
  String get domainsEmptyTitle;

  /// No description provided for @domainsEmptySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'手动登记域名，记录用途、注册商、DNS 和到期时间；也可从已有服务提取，供诊断工具直接选用。'**
  String get domainsEmptySubtitle;

  /// No description provided for @domainsLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'加载域名列表失败：{error}'**
  String domainsLoadFailed(String error);

  /// No description provided for @domainsNoMatch.
  ///
  /// In zh, this message translates to:
  /// **'未找到匹配的域名'**
  String get domainsNoMatch;

  /// No description provided for @domainsCountHeader.
  ///
  /// In zh, this message translates to:
  /// **'共登记 {count} 个域名'**
  String domainsCountHeader(int count);

  /// No description provided for @domainsCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制域名 {domain}'**
  String domainsCopied(String domain);

  /// No description provided for @domainsRegistrarLabel.
  ///
  /// In zh, this message translates to:
  /// **'注册商'**
  String get domainsRegistrarLabel;

  /// No description provided for @domainsDnsProviderLabel.
  ///
  /// In zh, this message translates to:
  /// **'DNS'**
  String get domainsDnsProviderLabel;

  /// No description provided for @domainsExpiresLabel.
  ///
  /// In zh, this message translates to:
  /// **'到期'**
  String get domainsExpiresLabel;

  /// No description provided for @domainsExpired.
  ///
  /// In zh, this message translates to:
  /// **'已过期'**
  String get domainsExpired;

  /// No description provided for @domainsExpiryToday.
  ///
  /// In zh, this message translates to:
  /// **'今日到期'**
  String get domainsExpiryToday;

  /// No description provided for @domainsDaysRemaining.
  ///
  /// In zh, this message translates to:
  /// **'剩 {days} 天'**
  String domainsDaysRemaining(int days);

  /// No description provided for @domainsMenuEdit.
  ///
  /// In zh, this message translates to:
  /// **'编辑域名'**
  String get domainsMenuEdit;

  /// No description provided for @domainsMenuRefreshRdap.
  ///
  /// In zh, this message translates to:
  /// **'更新信息'**
  String get domainsMenuRefreshRdap;

  /// No description provided for @domainsMenuCopy.
  ///
  /// In zh, this message translates to:
  /// **'复制域名'**
  String get domainsMenuCopy;

  /// No description provided for @domainsMenuDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除域名'**
  String get domainsMenuDelete;

  /// No description provided for @domainsDeleteTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除域名登记'**
  String get domainsDeleteTitle;

  /// No description provided for @domainsDeleteContent.
  ///
  /// In zh, this message translates to:
  /// **'确定移除域名「{domain}」吗？'**
  String domainsDeleteContent(String domain);

  /// No description provided for @domainsRdapRefreshed.
  ///
  /// In zh, this message translates to:
  /// **'已更新 {domain} 的注册信息'**
  String domainsRdapRefreshed(String domain);

  /// No description provided for @domainsRdapRefreshNoData.
  ///
  /// In zh, this message translates to:
  /// **'查询成功，但未返回可更新的注册商、NS 或到期字段'**
  String get domainsRdapRefreshNoData;

  /// No description provided for @domainsRdapRefreshFailed.
  ///
  /// In zh, this message translates to:
  /// **'查询 {domain} 失败：{error}'**
  String domainsRdapRefreshFailed(String domain, String error);

  /// No description provided for @domainsRefreshAllTooltip.
  ///
  /// In zh, this message translates to:
  /// **'更新全部'**
  String get domainsRefreshAllTooltip;

  /// No description provided for @domainsRefreshAllSuccess.
  ///
  /// In zh, this message translates to:
  /// **'已更新全部 {count} 个域名信息'**
  String domainsRefreshAllSuccess(int count);

  /// No description provided for @domainsRefreshAllPartial.
  ///
  /// In zh, this message translates to:
  /// **'已更新 {succeeded} 个域名，{failed} 个失败'**
  String domainsRefreshAllPartial(int succeeded, int failed);

  /// No description provided for @domainsRefreshAllFailed.
  ///
  /// In zh, this message translates to:
  /// **'全部 {count} 个域名更新失败'**
  String domainsRefreshAllFailed(int count);

  /// No description provided for @domainsDuplicateExists.
  ///
  /// In zh, this message translates to:
  /// **'该域名已在登记列表中'**
  String get domainsDuplicateExists;

  /// No description provided for @domainEditorCreateTitle.
  ///
  /// In zh, this message translates to:
  /// **'登记域名'**
  String get domainEditorCreateTitle;

  /// No description provided for @domainEditorEditTitle.
  ///
  /// In zh, this message translates to:
  /// **'编辑域名'**
  String get domainEditorEditTitle;

  /// No description provided for @domainEditorDomainLabel.
  ///
  /// In zh, this message translates to:
  /// **'域名'**
  String get domainEditorDomainLabel;

  /// No description provided for @domainEditorDomainHint.
  ///
  /// In zh, this message translates to:
  /// **'例如：example.com'**
  String get domainEditorDomainHint;

  /// No description provided for @domainEditorDomainRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入域名'**
  String get domainEditorDomainRequired;

  /// No description provided for @domainEditorDomainInvalid.
  ///
  /// In zh, this message translates to:
  /// **'请输入合法的域名（不支持纯 IP 地址）'**
  String get domainEditorDomainInvalid;

  /// No description provided for @domainEditorLookupButton.
  ///
  /// In zh, this message translates to:
  /// **'查询'**
  String get domainEditorLookupButton;

  /// No description provided for @domainEditorLookupFillButton.
  ///
  /// In zh, this message translates to:
  /// **'查询并填充'**
  String get domainEditorLookupFillButton;

  /// No description provided for @domainEditorLookupFilling.
  ///
  /// In zh, this message translates to:
  /// **'查询中…'**
  String get domainEditorLookupFilling;

  /// No description provided for @domainEditorLookupFilled.
  ///
  /// In zh, this message translates to:
  /// **'已通过 RDAP 自动填充可用字段'**
  String get domainEditorLookupFilled;

  /// No description provided for @domainEditorLookupFailed.
  ///
  /// In zh, this message translates to:
  /// **'自动查询失败：{error}'**
  String domainEditorLookupFailed(String error);

  /// No description provided for @domainEditorNoteHint.
  ///
  /// In zh, this message translates to:
  /// **'如：主站域名、邮箱域名、反代入口等'**
  String get domainEditorNoteHint;

  /// No description provided for @domainEditorRegistrarLabel.
  ///
  /// In zh, this message translates to:
  /// **'注册商（可选）'**
  String get domainEditorRegistrarLabel;

  /// No description provided for @domainEditorRegistrarHint.
  ///
  /// In zh, this message translates to:
  /// **'如：Cloudflare、Porkbun'**
  String get domainEditorRegistrarHint;

  /// No description provided for @domainEditorDnsProviderLabel.
  ///
  /// In zh, this message translates to:
  /// **'DNS 服务商（可选）'**
  String get domainEditorDnsProviderLabel;

  /// No description provided for @domainEditorDnsProviderHint.
  ///
  /// In zh, this message translates to:
  /// **'如：Cloudflare、DNSPod'**
  String get domainEditorDnsProviderHint;

  /// No description provided for @domainEditorExpiresLabel.
  ///
  /// In zh, this message translates to:
  /// **'到期日期（可选）'**
  String get domainEditorExpiresLabel;

  /// No description provided for @domainEditorExpiresUnset.
  ///
  /// In zh, this message translates to:
  /// **'未设置，点击选择日期'**
  String get domainEditorExpiresUnset;

  /// No description provided for @domainEditorClearDateTooltip.
  ///
  /// In zh, this message translates to:
  /// **'清除到期日期'**
  String get domainEditorClearDateTooltip;

  /// No description provided for @domainEditorSaveButton.
  ///
  /// In zh, this message translates to:
  /// **'保存域名'**
  String get domainEditorSaveButton;

  /// No description provided for @domainsExtractSheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'从已有服务与主机提取域名'**
  String get domainsExtractSheetTitle;

  /// No description provided for @domainsExtractSheetSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'已自动过滤纯 IP 与已登记项，勾选需要加入登记的根域名：'**
  String get domainsExtractSheetSubtitle;

  /// No description provided for @domainsExtractEmpty.
  ///
  /// In zh, this message translates to:
  /// **'当前没有可提取的新域名（已有服务与主机均为 IP 或已全部登记）'**
  String get domainsExtractEmpty;

  /// No description provided for @domainsExtractConfirmButton.
  ///
  /// In zh, this message translates to:
  /// **'登记已选 ({count})'**
  String domainsExtractConfirmButton(int count);

  /// No description provided for @domainsExtractSuccess.
  ///
  /// In zh, this message translates to:
  /// **'已批量登记 {count} 个域名'**
  String domainsExtractSuccess(int count);

  /// No description provided for @toolsRegisteredDomainsGroup.
  ///
  /// In zh, this message translates to:
  /// **'已登记域名'**
  String get toolsRegisteredDomainsGroup;

  /// No description provided for @toolsPickTargetEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无可选目标，请先登记域名、添加 SSH 主机或配置服务'**
  String get toolsPickTargetEmpty;

  /// No description provided for @toolsTargetKindAll.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get toolsTargetKindAll;

  /// No description provided for @toolsTargetKindDomain.
  ///
  /// In zh, this message translates to:
  /// **'域名'**
  String get toolsTargetKindDomain;

  /// No description provided for @toolsTargetKindIp.
  ///
  /// In zh, this message translates to:
  /// **'IP'**
  String get toolsTargetKindIp;

  /// No description provided for @toolsTargetKindUrl.
  ///
  /// In zh, this message translates to:
  /// **'网址'**
  String get toolsTargetKindUrl;

  /// No description provided for @toolsPickTargetEmptyFiltered.
  ///
  /// In zh, this message translates to:
  /// **'当前「{scope}」条件下暂无可选目标'**
  String toolsPickTargetEmptyFiltered(String scope);

  /// No description provided for @profileSummaryDomains.
  ///
  /// In zh, this message translates to:
  /// **'域名 {count}'**
  String profileSummaryDomains(int count);

  /// No description provided for @profileInvalidDomainEntry.
  ///
  /// In zh, this message translates to:
  /// **'配置中的域名条目无效：{domain}'**
  String profileInvalidDomainEntry(String domain);

  /// No description provided for @profileSummaryCustomTools.
  ///
  /// In zh, this message translates to:
  /// **'自定义工具 {count}'**
  String profileSummaryCustomTools(int count);

  /// No description provided for @profileSummaryToolsSynced.
  ///
  /// In zh, this message translates to:
  /// **'工具箱配置已同步'**
  String get profileSummaryToolsSynced;

  /// No description provided for @toolsManageTooltip.
  ///
  /// In zh, this message translates to:
  /// **'管理工具'**
  String get toolsManageTooltip;

  /// No description provided for @toolsAddCustomTooltip.
  ///
  /// In zh, this message translates to:
  /// **'添加自定义工具'**
  String get toolsAddCustomTooltip;

  /// No description provided for @toolsManageSheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'管理工具'**
  String get toolsManageSheetTitle;

  /// No description provided for @toolsManageHint.
  ///
  /// In zh, this message translates to:
  /// **'内置工具可关闭显示但不可删除；主页面长按卡片可拖拽调整顺序。'**
  String get toolsManageHint;

  /// No description provided for @toolsResetDefaultsButton.
  ///
  /// In zh, this message translates to:
  /// **'恢复默认'**
  String get toolsResetDefaultsButton;

  /// No description provided for @toolsResetDone.
  ///
  /// In zh, this message translates to:
  /// **'已恢复内置工具默认排序与显示'**
  String get toolsResetDone;

  /// No description provided for @toolsBadgeBuiltIn.
  ///
  /// In zh, this message translates to:
  /// **'内置'**
  String get toolsBadgeBuiltIn;

  /// No description provided for @toolsBadgeCustom.
  ///
  /// In zh, this message translates to:
  /// **'自定义'**
  String get toolsBadgeCustom;

  /// No description provided for @toolsSectionAllDisabled.
  ///
  /// In zh, this message translates to:
  /// **'该分组下的工具已全部隐藏'**
  String get toolsSectionAllDisabled;

  /// No description provided for @toolsCustomAddTitle.
  ///
  /// In zh, this message translates to:
  /// **'添加自定义工具'**
  String get toolsCustomAddTitle;

  /// No description provided for @toolsCustomEditTitle.
  ///
  /// In zh, this message translates to:
  /// **'编辑自定义工具'**
  String get toolsCustomEditTitle;

  /// No description provided for @toolsCustomNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'工具名称'**
  String get toolsCustomNameLabel;

  /// No description provided for @toolsCustomNameHint.
  ///
  /// In zh, this message translates to:
  /// **'如：SSL Labs / Speedtest'**
  String get toolsCustomNameHint;

  /// No description provided for @toolsCustomNameRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入工具名称'**
  String get toolsCustomNameRequired;

  /// No description provided for @toolsCustomUrlLabel.
  ///
  /// In zh, this message translates to:
  /// **'首页 URL'**
  String get toolsCustomUrlLabel;

  /// No description provided for @toolsCustomDescLabel.
  ///
  /// In zh, this message translates to:
  /// **'简短说明（可选）'**
  String get toolsCustomDescLabel;

  /// No description provided for @toolsCustomDescHint.
  ///
  /// In zh, this message translates to:
  /// **'如：TLS 评级检测、全球多点测速'**
  String get toolsCustomDescHint;

  /// No description provided for @toolsCustomTemplateLabel.
  ///
  /// In zh, this message translates to:
  /// **'目标直达模板（可选）'**
  String get toolsCustomTemplateLabel;

  /// No description provided for @toolsCustomTemplateHint.
  ///
  /// In zh, this message translates to:
  /// **'https://example.com/?host=\'{{host}}\''**
  String get toolsCustomTemplateHint;

  /// No description provided for @toolsCustomTemplateHelper.
  ///
  /// In zh, this message translates to:
  /// **'支持 \'{{host}}\' 与 \'{{port}}\' 占位符，填写后可在浏览器顶栏快捷填入已保存目标'**
  String get toolsCustomTemplateHelper;

  /// No description provided for @toolsCustomTargetKindLabel.
  ///
  /// In zh, this message translates to:
  /// **'目标选择器适用类型'**
  String get toolsCustomTargetKindLabel;

  /// No description provided for @toolsCustomTargetKindAll.
  ///
  /// In zh, this message translates to:
  /// **'全部（域名 / IP / 网址）'**
  String get toolsCustomTargetKindAll;

  /// No description provided for @toolsCustomTargetKindIpAndDomain.
  ///
  /// In zh, this message translates to:
  /// **'仅 IP 与域名'**
  String get toolsCustomTargetKindIpAndDomain;

  /// No description provided for @toolsCustomTargetKindDomainOnly.
  ///
  /// In zh, this message translates to:
  /// **'仅域名'**
  String get toolsCustomTargetKindDomainOnly;

  /// No description provided for @toolsCustomTargetKindIpOnly.
  ///
  /// In zh, this message translates to:
  /// **'仅 IP 地址'**
  String get toolsCustomTargetKindIpOnly;

  /// No description provided for @toolsCustomTargetKindUrlOnly.
  ///
  /// In zh, this message translates to:
  /// **'仅网址'**
  String get toolsCustomTargetKindUrlOnly;

  /// No description provided for @toolsCustomDeleteTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除自定义工具'**
  String get toolsCustomDeleteTitle;

  /// No description provided for @toolsCustomDeleteContent.
  ///
  /// In zh, this message translates to:
  /// **'确定移除自定义工具「{name}」吗？'**
  String toolsCustomDeleteContent(String name);

  /// No description provided for @domainsSearchTooltip.
  ///
  /// In zh, this message translates to:
  /// **'搜索域名'**
  String get domainsSearchTooltip;

  /// No description provided for @toolsSearchTooltip.
  ///
  /// In zh, this message translates to:
  /// **'搜索工具'**
  String get toolsSearchTooltip;

  /// No description provided for @toolsSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索工具名称、说明或网址…'**
  String get toolsSearchHint;

  /// No description provided for @toolsNoMatch.
  ///
  /// In zh, this message translates to:
  /// **'未找到匹配的工具'**
  String get toolsNoMatch;

  /// No description provided for @profileSummaryWolDevices.
  ///
  /// In zh, this message translates to:
  /// **'唤醒设备 {count}'**
  String profileSummaryWolDevices(int count);

  /// No description provided for @toolsTabWol.
  ///
  /// In zh, this message translates to:
  /// **'远程唤醒'**
  String get toolsTabWol;

  /// No description provided for @toolsCardWolDesc.
  ///
  /// In zh, this message translates to:
  /// **'本机魔术包与 SSH 中继远程开机'**
  String get toolsCardWolDesc;

  /// No description provided for @toolsWolAddDeviceTitle.
  ///
  /// In zh, this message translates to:
  /// **'添加唤醒设备'**
  String get toolsWolAddDeviceTitle;

  /// No description provided for @toolsWolEditDeviceTitle.
  ///
  /// In zh, this message translates to:
  /// **'编辑唤醒设备'**
  String get toolsWolEditDeviceTitle;

  /// No description provided for @toolsWolDeviceDetailTitle.
  ///
  /// In zh, this message translates to:
  /// **'设备详情'**
  String get toolsWolDeviceDetailTitle;

  /// No description provided for @toolsWolPrefillFromSsh.
  ///
  /// In zh, this message translates to:
  /// **'从 SSH 主机带入'**
  String get toolsWolPrefillFromSsh;

  /// No description provided for @toolsWolPrefillFromSshTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择 SSH 主机带入名称与探测地址'**
  String get toolsWolPrefillFromSshTitle;

  /// No description provided for @toolsWolModeLocal.
  ///
  /// In zh, this message translates to:
  /// **'局域网'**
  String get toolsWolModeLocal;

  /// No description provided for @toolsWolModeSshRelay.
  ///
  /// In zh, this message translates to:
  /// **'SSH 中继'**
  String get toolsWolModeSshRelay;

  /// No description provided for @toolsWolDeviceNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'设备名称'**
  String get toolsWolDeviceNameLabel;

  /// No description provided for @toolsWolDeviceNameHint.
  ///
  /// In zh, this message translates to:
  /// **'如：办公台式机 / 家庭服务器'**
  String get toolsWolDeviceNameHint;

  /// No description provided for @toolsWolDeviceNameRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入设备名称'**
  String get toolsWolDeviceNameRequired;

  /// No description provided for @toolsWolMacLabel.
  ///
  /// In zh, this message translates to:
  /// **'MAC 地址'**
  String get toolsWolMacLabel;

  /// No description provided for @toolsWolMacHelper.
  ///
  /// In zh, this message translates to:
  /// **'支持冒号、连字符、点分或无分隔格式，自动规范化'**
  String get toolsWolMacHelper;

  /// No description provided for @toolsWolInvalidMac.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效的 12 位十六进制 MAC 地址'**
  String get toolsWolInvalidMac;

  /// No description provided for @toolsWolBroadcastLabel.
  ///
  /// In zh, this message translates to:
  /// **'目标广播地址 / 域名'**
  String get toolsWolBroadcastLabel;

  /// No description provided for @toolsWolPortLabel.
  ///
  /// In zh, this message translates to:
  /// **'UDP 端口'**
  String get toolsWolPortLabel;

  /// No description provided for @toolsWolInvalidPort.
  ///
  /// In zh, this message translates to:
  /// **'端口需在 1-65535 之间'**
  String get toolsWolInvalidPort;

  /// No description provided for @toolsWolPacketCountLabel.
  ///
  /// In zh, this message translates to:
  /// **'连续发送魔术包：{count} 次'**
  String toolsWolPacketCountLabel(int count);

  /// No description provided for @toolsWolSecureOnLabel.
  ///
  /// In zh, this message translates to:
  /// **'SecureON 密码（可选）'**
  String get toolsWolSecureOnLabel;

  /// No description provided for @toolsWolSecureOnHint.
  ///
  /// In zh, this message translates to:
  /// **'4 字节 IPv4 或 6 字节十六进制，仅存于本机安全存储'**
  String get toolsWolSecureOnHint;

  /// No description provided for @toolsWolSecureOnSavedHint.
  ///
  /// In zh, this message translates to:
  /// **'已存于本机安全存储，留空保持不变'**
  String get toolsWolSecureOnSavedHint;

  /// No description provided for @toolsWolSecureOnClearCheckbox.
  ///
  /// In zh, this message translates to:
  /// **'清除已保存的 SecureON 密码'**
  String get toolsWolSecureOnClearCheckbox;

  /// No description provided for @toolsWolInvalidSecureOn.
  ///
  /// In zh, this message translates to:
  /// **'SecureON 密码须为 4 字节（IPv4 / 8 位十六进制）或 6 字节（12 位十六进制）'**
  String get toolsWolInvalidSecureOn;

  /// No description provided for @toolsWolNoSshHostsHint.
  ///
  /// In zh, this message translates to:
  /// **'尚未配置任何 SSH 主机，请先在「终端」页面添加可访问目标局域网的 SSH 主机'**
  String get toolsWolNoSshHostsHint;

  /// No description provided for @toolsWolRelayHostLabel.
  ///
  /// In zh, this message translates to:
  /// **'SSH 中继主机'**
  String get toolsWolRelayHostLabel;

  /// No description provided for @toolsWolRelayHostRequired.
  ///
  /// In zh, this message translates to:
  /// **'请选择一台 SSH 中继主机'**
  String get toolsWolRelayHostRequired;

  /// No description provided for @toolsWolRelayHostMissing.
  ///
  /// In zh, this message translates to:
  /// **'关联的 SSH 中继主机不存在，请编辑重新选择'**
  String get toolsWolRelayHostMissing;

  /// No description provided for @toolsWolRelayAutoTool.
  ///
  /// In zh, this message translates to:
  /// **'自动工具发包'**
  String get toolsWolRelayAutoTool;

  /// No description provided for @toolsWolRelayCustomCmd.
  ///
  /// In zh, this message translates to:
  /// **'自定义命令'**
  String get toolsWolRelayCustomCmd;

  /// No description provided for @toolsWolRelayInterfaceLabel.
  ///
  /// In zh, this message translates to:
  /// **'出站网卡名（可选）'**
  String get toolsWolRelayInterfaceLabel;

  /// No description provided for @toolsWolInvalidInterface.
  ///
  /// In zh, this message translates to:
  /// **'网卡名需以字母或数字开头，仅支持字母、数字及 _ . : @ -（最多 15 位）'**
  String get toolsWolInvalidInterface;

  /// No description provided for @toolsWolRelayAutoHelper.
  ///
  /// In zh, this message translates to:
  /// **'远端自动依次尝试 etherwake、wakeonlan 与 python3 广播发包'**
  String get toolsWolRelayAutoHelper;

  /// No description provided for @toolsWolCustomCommandLabel.
  ///
  /// In zh, this message translates to:
  /// **'远端唤醒命令或脚本路径'**
  String get toolsWolCustomCommandLabel;

  /// No description provided for @toolsWolCustomCommandHint.
  ///
  /// In zh, this message translates to:
  /// **'如：/opt/scripts/wake-pc.sh 或 etherwake -b -i br-lan \'{{mac}}\''**
  String get toolsWolCustomCommandHint;

  /// No description provided for @toolsWolCustomCommandHelper.
  ///
  /// In zh, this message translates to:
  /// **'支持 \'{{mac}}\'、\'{{iface}}\'、\'{{broadcast}}\' 与 \'{{port}}\' 占位符'**
  String get toolsWolCustomCommandHelper;

  /// No description provided for @toolsWolCustomCommandRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入远端执行的唤醒命令或脚本路径'**
  String get toolsWolCustomCommandRequired;

  /// No description provided for @toolsWolProbeSectionTitle.
  ///
  /// In zh, this message translates to:
  /// **'在线探测（可选）'**
  String get toolsWolProbeSectionTitle;

  /// No description provided for @toolsWolProbeHostLabel.
  ///
  /// In zh, this message translates to:
  /// **'探测主机 IP / 域名'**
  String get toolsWolProbeHostLabel;

  /// No description provided for @toolsWolProbeHostRequired.
  ///
  /// In zh, this message translates to:
  /// **'填写探测端口时需同时填写探测主机'**
  String get toolsWolProbeHostRequired;

  /// No description provided for @toolsWolProbePortLabel.
  ///
  /// In zh, this message translates to:
  /// **'探测 TCP 端口'**
  String get toolsWolProbePortLabel;

  /// No description provided for @toolsWolProbeRelayHostLabel.
  ///
  /// In zh, this message translates to:
  /// **'探测中继主机（可选）'**
  String get toolsWolProbeRelayHostLabel;

  /// No description provided for @toolsWolProbeRelayHostHelper.
  ///
  /// In zh, this message translates to:
  /// **'留空默认跟随唤醒模式；发包与探测不在同一主机时可单独指定'**
  String get toolsWolProbeRelayHostHelper;

  /// No description provided for @toolsWolProbeRelayHostFollowWake.
  ///
  /// In zh, this message translates to:
  /// **'跟随唤醒模式（默认）'**
  String get toolsWolProbeRelayHostFollowWake;

  /// No description provided for @toolsWolProbeRelayHostMissing.
  ///
  /// In zh, this message translates to:
  /// **'关联的探测中继主机不存在，请编辑设备重新选择'**
  String get toolsWolProbeRelayHostMissing;

  /// No description provided for @toolsWolNoteLabel.
  ///
  /// In zh, this message translates to:
  /// **'备注（可选）'**
  String get toolsWolNoteLabel;

  /// No description provided for @toolsWolNoteHint.
  ///
  /// In zh, this message translates to:
  /// **'如：主板 BIOS 已开启 PCI-E 唤醒'**
  String get toolsWolNoteHint;

  /// No description provided for @toolsWolQuickSendTitle.
  ///
  /// In zh, this message translates to:
  /// **'快速发包'**
  String get toolsWolQuickSendTitle;

  /// No description provided for @toolsWolQuickSaveAction.
  ///
  /// In zh, this message translates to:
  /// **'保存为设备'**
  String get toolsWolQuickSaveAction;

  /// No description provided for @toolsWolWakeAction.
  ///
  /// In zh, this message translates to:
  /// **'唤醒'**
  String get toolsWolWakeAction;

  /// No description provided for @toolsWolSavedDevicesSection.
  ///
  /// In zh, this message translates to:
  /// **'已保存设备（{count}）'**
  String toolsWolSavedDevicesSection(int count);

  /// No description provided for @toolsWolEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'尚未保存唤醒设备'**
  String get toolsWolEmptyTitle;

  /// No description provided for @toolsWolEmptySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'添加常用设备后可一键唤醒或探测状态；临时发包可使用「快速发包」。'**
  String get toolsWolEmptySubtitle;

  /// No description provided for @toolsWolDeleteTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除唤醒设备'**
  String get toolsWolDeleteTitle;

  /// No description provided for @toolsWolDeleteConfirm.
  ///
  /// In zh, this message translates to:
  /// **'确定删除唤醒设备「{name}」吗？同时会清除本机安全存储中的 SecureON 密码。'**
  String toolsWolDeleteConfirm(String name);

  /// No description provided for @toolsWolCopyMac.
  ///
  /// In zh, this message translates to:
  /// **'复制 MAC 地址'**
  String get toolsWolCopyMac;

  /// No description provided for @toolsWolSendingLocal.
  ///
  /// In zh, this message translates to:
  /// **'正在发送魔术包…'**
  String get toolsWolSendingLocal;

  /// No description provided for @toolsWolSendingViaSsh.
  ///
  /// In zh, this message translates to:
  /// **'正在通过 {host} 执行唤醒…'**
  String toolsWolSendingViaSsh(String host);

  /// No description provided for @toolsWolSentLocalSummary.
  ///
  /// In zh, this message translates to:
  /// **'已向 {target} 连发 {count} 个魔术包（{bytes} 字节）'**
  String toolsWolSentLocalSummary(int count, int bytes, String target);

  /// No description provided for @toolsWolSentSshSummary.
  ///
  /// In zh, this message translates to:
  /// **'已通过 {host} 触发唤醒'**
  String toolsWolSentSshSummary(String host);

  /// No description provided for @toolsWolStatusProbing.
  ///
  /// In zh, this message translates to:
  /// **'探测中 #{attempt} ({seconds}s)'**
  String toolsWolStatusProbing(int attempt, int seconds);

  /// No description provided for @toolsWolStatusOnline.
  ///
  /// In zh, this message translates to:
  /// **'已上线'**
  String get toolsWolStatusOnline;

  /// No description provided for @toolsWolProbeStatusAction.
  ///
  /// In zh, this message translates to:
  /// **'探测状态'**
  String get toolsWolProbeStatusAction;

  /// No description provided for @toolsWolProbeAllAction.
  ///
  /// In zh, this message translates to:
  /// **'全部探测'**
  String get toolsWolProbeAllAction;

  /// No description provided for @toolsWolEditConfigAction.
  ///
  /// In zh, this message translates to:
  /// **'编辑设备'**
  String get toolsWolEditConfigAction;

  /// No description provided for @toolsWolDeleteDeviceAction.
  ///
  /// In zh, this message translates to:
  /// **'删除设备'**
  String get toolsWolDeleteDeviceAction;

  /// No description provided for @toolsWolShowOutput.
  ///
  /// In zh, this message translates to:
  /// **'查看输出'**
  String get toolsWolShowOutput;

  /// No description provided for @toolsWolHideOutput.
  ///
  /// In zh, this message translates to:
  /// **'收起输出'**
  String get toolsWolHideOutput;

  /// No description provided for @toolsWolDismissFeedback.
  ///
  /// In zh, this message translates to:
  /// **'清除提示'**
  String get toolsWolDismissFeedback;

  /// No description provided for @toolsWolProbeChipTooltip.
  ///
  /// In zh, this message translates to:
  /// **'点击探测当前在线状态'**
  String get toolsWolProbeChipTooltip;

  /// No description provided for @toolsWolProbingLocal.
  ///
  /// In zh, this message translates to:
  /// **'正在探测 {target}…'**
  String toolsWolProbingLocal(String target);

  /// No description provided for @toolsWolProbingViaSsh.
  ///
  /// In zh, this message translates to:
  /// **'正在经 {host} 探测 {target}…'**
  String toolsWolProbingViaSsh(String host, String target);

  /// No description provided for @toolsWolProbeCheckOnline.
  ///
  /// In zh, this message translates to:
  /// **'端口在线（延迟 {latencyMs} ms）'**
  String toolsWolProbeCheckOnline(int latencyMs);

  /// No description provided for @toolsWolProbeCheckOffline.
  ///
  /// In zh, this message translates to:
  /// **'端口未响应（{target}）'**
  String toolsWolProbeCheckOffline(String target);

  /// No description provided for @toolsWolProbeStopped.
  ///
  /// In zh, this message translates to:
  /// **'已停止探测'**
  String get toolsWolProbeStopped;

  /// No description provided for @toolsWolProbeOnline.
  ///
  /// In zh, this message translates to:
  /// **'端口已连通（耗时 {seconds} 秒）'**
  String toolsWolProbeOnline(int seconds);

  /// No description provided for @toolsWolProbeOnlineWithLatency.
  ///
  /// In zh, this message translates to:
  /// **'端口已连通（耗时 {seconds} 秒，延迟 {latencyMs} ms）'**
  String toolsWolProbeOnlineWithLatency(int seconds, int latencyMs);

  /// No description provided for @toolsWolProbeTimeout.
  ///
  /// In zh, this message translates to:
  /// **'{seconds} 秒内未收到响应，设备可能仍在开机，或该端口未开放'**
  String toolsWolProbeTimeout(int seconds);

  /// No description provided for @toolsWolLastWokenJustNow.
  ///
  /// In zh, this message translates to:
  /// **'刚刚'**
  String get toolsWolLastWokenJustNow;

  /// No description provided for @toolsWolLastWokenMinutesAgo.
  ///
  /// In zh, this message translates to:
  /// **'{minutes} 分钟前'**
  String toolsWolLastWokenMinutesAgo(int minutes);

  /// No description provided for @toolsWolLastWokenLabel.
  ///
  /// In zh, this message translates to:
  /// **'上次唤醒：{time}'**
  String toolsWolLastWokenLabel(String time);

  /// No description provided for @toolsWolNetworkNoLanHint.
  ///
  /// In zh, this message translates to:
  /// **'未连入局域网，本机发包可能无法到达内网设备，建议改用 SSH 中继'**
  String get toolsWolNetworkNoLanHint;

  /// No description provided for @toolsWolNetworkVpnHint.
  ///
  /// In zh, this message translates to:
  /// **'VPN 已开启：局域网发包优先走 {broadcast}，跨网请用 SSH 中继'**
  String toolsWolNetworkVpnHint(String broadcast);

  /// No description provided for @toolsWolNetworkLanReady.
  ///
  /// In zh, this message translates to:
  /// **'当前局域网：{iface}，建议广播地址 {broadcast}'**
  String toolsWolNetworkLanReady(String iface, String broadcast);

  /// No description provided for @toolsWolTroubleshootTitle.
  ///
  /// In zh, this message translates to:
  /// **'无法唤醒时的常见排查项'**
  String get toolsWolTroubleshootTitle;

  /// No description provided for @toolsWolTroubleshootBody.
  ///
  /// In zh, this message translates to:
  /// **'1. 主板 BIOS/UEFI：开启 Power On By PCI-E / LAN，并关闭 ErP / Deep Sleep 等关机断电类节能选项。\n2. 操作系统与网卡：在网卡高级属性中开启「魔术封包唤醒」与「关机网络唤醒」，Windows 建议关闭「快速启动」。\n3. 网络链路：局域网模式要求本机与目标设备在同一局域网；跨网段或远程开机请改用「SSH 中继」。'**
  String get toolsWolTroubleshootBody;

  /// No description provided for @sshJumpChainCycleError.
  ///
  /// In zh, this message translates to:
  /// **'跳板主机链路出现循环，请检查配置'**
  String get sshJumpChainCycleError;

  /// No description provided for @sshJumpChainTooDeepError.
  ///
  /// In zh, this message translates to:
  /// **'跳板主机层级超过上限（最多支持 {maxHops} 跳）'**
  String sshJumpChainTooDeepError(int maxHops);

  /// No description provided for @sshJumpHostMissingError.
  ///
  /// In zh, this message translates to:
  /// **'所选跳板主机已不存在，请编辑后重新选择'**
  String get sshJumpHostMissingError;

  /// No description provided for @terminalReusingJumpHostLine.
  ///
  /// In zh, this message translates to:
  /// **'复用已连接跳板主机：{host}'**
  String terminalReusingJumpHostLine(String host);

  /// No description provided for @terminalConnectingJumpHostLine.
  ///
  /// In zh, this message translates to:
  /// **'正在连接跳板主机 {host}（{endpoint}）…'**
  String terminalConnectingJumpHostLine(String host, String endpoint);

  /// No description provided for @terminalForwardingTargetLine.
  ///
  /// In zh, this message translates to:
  /// **'正在经跳板转发至 {host}:{port}…'**
  String terminalForwardingTargetLine(String host, int port);

  /// No description provided for @sshHostJumpHostLabel.
  ///
  /// In zh, this message translates to:
  /// **'跳板主机 / ProxyJump（可选）'**
  String get sshHostJumpHostLabel;

  /// No description provided for @sshHostJumpHostHelper.
  ///
  /// In zh, this message translates to:
  /// **'经上游 SSH 主机中转访问内网设备或反向隧道端口（最多 3 跳）'**
  String get sshHostJumpHostHelper;

  /// No description provided for @sshHostJumpHostDirect.
  ///
  /// In zh, this message translates to:
  /// **'无（直接连接）'**
  String get sshHostJumpHostDirect;

  /// No description provided for @sshHostJumpHostBadge.
  ///
  /// In zh, this message translates to:
  /// **'跳板主机：{name}'**
  String sshHostJumpHostBadge(String name);

  /// No description provided for @sshHostJumpHostMissingBadge.
  ///
  /// In zh, this message translates to:
  /// **'跳板主机已失效，请重新配置'**
  String get sshHostJumpHostMissingBadge;

  /// No description provided for @terminalDeleteJumpHostContent.
  ///
  /// In zh, this message translates to:
  /// **'确定删除「{name}」吗？有 {count} 台主机将其设为跳板，删除后它们会切回直连，并清除「{name}」的本机凭据。'**
  String terminalDeleteJumpHostContent(String name, int count);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
