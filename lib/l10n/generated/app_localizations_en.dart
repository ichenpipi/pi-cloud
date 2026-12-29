// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Pi Cloud';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonSave => 'Save';

  @override
  String get commonSaveChanges => 'Save Changes';

  @override
  String get commonEdit => 'Edit';

  @override
  String get commonAdd => 'Add';

  @override
  String get commonCreate => 'Create';

  @override
  String get commonRetry => 'Retry';

  @override
  String get commonRefresh => 'Refresh';

  @override
  String get commonRefreshAll => 'Refresh All';

  @override
  String get commonBack => 'Back';

  @override
  String get commonNext => 'Next';

  @override
  String get commonClear => 'Clear';

  @override
  String get commonStart => 'Start';

  @override
  String get commonStop => 'Stop';

  @override
  String get commonRestart => 'Restart';

  @override
  String get commonReload => 'Reload';

  @override
  String get commonLogs => 'Logs';

  @override
  String get commonTerminal => 'Terminal';

  @override
  String get commonClipboardEmpty => 'Clipboard is empty';

  @override
  String get commonCopy => 'Copy';

  @override
  String get commonPaste => 'Paste';

  @override
  String get commonShare => 'Share';

  @override
  String downloadSavedToPath(String path) {
    return 'Saved to $path';
  }

  @override
  String get commonPasteProfileImport => 'Paste Profile JSON';

  @override
  String get commonInvalidHttpUrl => 'Enter a valid http/https URL';

  @override
  String get commonInvalidHttpUrlFull =>
      'Enter a valid http:// or https:// URL';

  @override
  String get commonInvalidHostOrIp => 'Enter a valid IP address or domain';

  @override
  String commonAllCount(int count) {
    return 'All ($count)';
  }

  @override
  String commonRunningCount(int count) {
    return 'Running ($count)';
  }

  @override
  String commonStoppedCount(int count) {
    return 'Stopped ($count)';
  }

  @override
  String get commonPort => 'Port';

  @override
  String get commonNoteOptional => 'Note (optional)';

  @override
  String get navServices => 'Services';

  @override
  String get navTerminal => 'Terminal';

  @override
  String get navMonitor => 'Monitor';

  @override
  String get navSettings => 'Settings';

  @override
  String get homePressBackAgainToExit => 'Press back again to exit';

  @override
  String get themeColorPineGreen => 'Pine Green';

  @override
  String get themeColorBayBlue => 'Bay Blue';

  @override
  String get themeColorIndigoBlue => 'Indigo';

  @override
  String get themeColorDeepPurple => 'Deep Purple';

  @override
  String get themeColorCoralOrange => 'Coral Orange';

  @override
  String get themeColorAmberGold => 'Amber Gold';

  @override
  String get themeColorCrimsonBerry => 'Crimson Berry';

  @override
  String get themeColorSlateGray => 'Slate Gray';

  @override
  String get themeColorCustom => 'Custom';

  @override
  String get biometricUnavailable =>
      'Biometrics or device lock is not enabled on this device';

  @override
  String biometricAuthException(String error) {
    return 'Authentication error: $error';
  }

  @override
  String get biometricLockedOut =>
      'Too many biometric attempts. Try again later or use device screen lock';

  @override
  String get biometricNotEnrolled =>
      'No biometrics or device screen lock is configured';

  @override
  String biometricAuthFailed(String detail) {
    return 'Authentication failed: $detail';
  }

  @override
  String urlInvalidFormat(String url) {
    return 'Invalid URL format: $url';
  }

  @override
  String urlOpenExternalFailed(String url) {
    return 'Unable to open in external browser: $url';
  }

  @override
  String get iconLabelPublic => 'Website';

  @override
  String get iconLabelShield => 'Auth';

  @override
  String get iconLabelMonitor => 'Monitor';

  @override
  String get iconLabelCloud => 'Cloud';

  @override
  String get iconLabelHub => 'Hub';

  @override
  String get iconLabelTune => 'Panel';

  @override
  String get iconLabelRouter => 'Network';

  @override
  String get iconLabelDashboard => 'Dashboard';

  @override
  String get iconLabelSpeed => 'Speed';

  @override
  String get iconLabelSwap => 'Bridge';

  @override
  String get iconLabelTerminal => 'Terminal';

  @override
  String get iconLabelStorage => 'Server';

  @override
  String get authInvalidCredentials => 'Invalid username or password';

  @override
  String get authRateLimited => 'Too many attempts. Temporarily rate-limited';

  @override
  String authHttpFailed(int statusCode) {
    return 'Sign-in request failed (HTTP $statusCode)';
  }

  @override
  String get authPortalUrlInvalid => 'Invalid auth portal URL';

  @override
  String get authMissingCookie =>
      'Authenticated, but no session cookie was received. Try web sign-in instead';

  @override
  String get authLoginSuccess =>
      'Signed in and synced to Workbench and Monitor';

  @override
  String get authPortalTimeout =>
      'Connection to auth portal timed out. Check your network and retry';

  @override
  String authLoginFailed(String error) {
    return 'Sign-in failed: $error';
  }

  @override
  String get authResponseFormatError => 'Unexpected response format';

  @override
  String get authMissingSessionField => 'Missing session state field';

  @override
  String get authConnectionTimeout => 'Connection timed out';

  @override
  String authBiometricLoginReason(String category) {
    return 'Authenticate to sign in to $category';
  }

  @override
  String get authKeystoreSaveWarn =>
      ' (failed to save credentials locally; sign-in still succeeded)';

  @override
  String authLoginException(String error) {
    return 'Sign-in error: $error';
  }

  @override
  String get authCredentialsCleared => 'Saved credentials cleared';

  @override
  String authPortalTabTitle(String badge) {
    return '$badge Auth Portal';
  }

  @override
  String authSheetTitle(String category) {
    return '$category Portal Sign In';
  }

  @override
  String authSavedAccount(String username) {
    return 'Saved encrypted account: $username';
  }

  @override
  String get authDeleteSavedCredentials => 'Delete saved credentials';

  @override
  String get authOneTapBiometric => 'One-Tap Biometric / Lock Sign In';

  @override
  String get authOrManualInput => 'Or enter manually / autofill';

  @override
  String get authUsernameLabel => 'Username';

  @override
  String get authUsernameRequired => 'Enter username';

  @override
  String get authPasswordLabel => 'Password';

  @override
  String get authPasswordRequired => 'Enter password';

  @override
  String get authKeepLoggedIn => 'Keep signed in';

  @override
  String get authSaveCredentials => 'Save credentials encrypted';

  @override
  String get authSaveCredentialsSubtitle =>
      'Stored only in local secure storage for one-tap sign-in';

  @override
  String get authLoggingIn => 'Signing in…';

  @override
  String get authLogin => 'Sign In';

  @override
  String get authUseWebLogin => 'Use Web Sign-In';

  @override
  String authStatusLoggedInUser(String user) {
    return 'Signed in ($user)';
  }

  @override
  String get authStatusLoggedIn => 'Signed in';

  @override
  String get authStatusChecking => 'Checking…';

  @override
  String get authStatusCheckingShort => 'Checking';

  @override
  String get authStatusExpired => 'Signed out / Expired';

  @override
  String get authStatusRequired => 'Sign in';

  @override
  String get authStatusCheckFailed => 'Check failed';

  @override
  String get authStatusError => 'Auth error';

  @override
  String get authStatusUnchecked => 'Unchecked';

  @override
  String get authLogoutTooltip => 'Sign out';

  @override
  String get authSessionRefreshStatus => 'Refresh Status';

  @override
  String get authSessionRelogin => 'Sign In Again';

  @override
  String authLoggedOutCategory(String name) {
    return 'Signed out of $name';
  }

  @override
  String get lockBiometricReason => 'Authenticate to unlock Pi Cloud';

  @override
  String get lockCancelledHint =>
      'Authentication cancelled. Tap the button below to retry';

  @override
  String get lockTitle => 'Pi Cloud Locked';

  @override
  String get lockSubtitle => 'Unlock to access panels, terminals, and sessions';

  @override
  String get lockAuthenticating => 'Verifying…';

  @override
  String get lockUnlockNow => 'Unlock Now';

  @override
  String get catalogJsonInvalid => 'Invalid JSON: unable to parse backup file';

  @override
  String get catalogRootMustBeObject => 'Backup root must be a JSON object';

  @override
  String catalogUnsupportedVersion(String version) {
    return 'Unsupported backup version: $version';
  }

  @override
  String catalogInvalidPortalUrl(String name) {
    return 'Category \"$name\" has an invalid auth portal URL';
  }

  @override
  String catalogInvalidServiceUrl(String name, String url) {
    return 'Service \"$name\" has an invalid URL: $url';
  }

  @override
  String get catalogMissingLists =>
      'Backup file is missing categories or services list';

  @override
  String get catalogInvalidCategoryItem => 'Invalid category entry structure';

  @override
  String catalogDuplicateCategoryName(String name) {
    return 'Duplicate category name \"$name\" in import data';
  }

  @override
  String get catalogInvalidServiceItem => 'Invalid service entry structure';

  @override
  String profileSummaryCatalog(int categories, int services) {
    String _temp0 = intl.Intl.pluralLogic(
      categories,
      locale: localeName,
      other: '$categories categories',
      one: '1 category',
    );
    String _temp1 = intl.Intl.pluralLogic(
      services,
      locale: localeName,
      other: '$services services',
      one: '1 service',
    );
    return '$_temp0 / $_temp1';
  }

  @override
  String profileSummarySshHosts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count SSH hosts',
      one: '1 SSH host',
    );
    return '$_temp0';
  }

  @override
  String profileSummarySnippets(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count snippets',
      one: '1 snippet',
    );
    return '$_temp0';
  }

  @override
  String profileSummaryTunnels(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tunnels',
      one: '1 tunnel',
    );
    return '$_temp0';
  }

  @override
  String profileSummaryCredentials(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count credentials',
      one: '1 credential',
    );
    return '$_temp0';
  }

  @override
  String get profileSummaryMonitorUpdated => 'Monitor updated';

  @override
  String get profileSummarySettingsSynced => 'Preferences synced';

  @override
  String profileSummaryAllSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count duplicates skipped',
      one: '1 duplicate skipped',
    );
    return 'Already exists ($_temp0)';
  }

  @override
  String get profileSummaryNoChanges => 'Import complete, no updates detected';

  @override
  String profileSummarySkippedSuffix(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count duplicates skipped',
      one: '1 duplicate skipped',
    );
    return ' ($_temp0)';
  }

  @override
  String profileSummaryImported(String details, String suffix) {
    return 'Imported: $details$suffix';
  }

  @override
  String get profileJsonInvalid => 'Invalid JSON: unable to parse profile text';

  @override
  String get profileRootMustBeObject => 'Profile root must be a JSON object';

  @override
  String profileUnsupportedVersion(String version) {
    return 'Unsupported profile version: $version (expected version 1)';
  }

  @override
  String get profilePassphraseRequired => 'Enter the decryption passphrase';

  @override
  String get profilePassphraseInvalid =>
      'Wrong passphrase, or the encrypted credentials are corrupted';

  @override
  String profileInvalidTunnelPort(String name) {
    return 'Tunnel rule \"$name\" has an invalid port';
  }

  @override
  String profileInvalidMonitorHubUrl(String url) {
    return 'Invalid monitor hub URL: $url';
  }

  @override
  String profileInvalidMonitorAuthUrl(String url) {
    return 'Invalid monitor auth portal URL: $url';
  }

  @override
  String profileSshHostMissingField(String name) {
    return 'SSH host \"$name\" is missing host address or username';
  }

  @override
  String profileSshHostInvalidPort(String name, int port) {
    return 'SSH host \"$name\" has an invalid port: $port';
  }

  @override
  String profileDuplicateSshHostName(String name) {
    return 'Duplicate SSH host name \"$name\" in import data';
  }

  @override
  String get profileImportModeTitle => 'Choose Import Mode';

  @override
  String get profileImportModeContent =>
      'Merge keeps existing items and adds new ones. Replace overwrites matching sections (profiles without credentials keep your saved passwords and keys).';

  @override
  String get profileImportModeReplace => 'Replace';

  @override
  String get profileImportModeMerge => 'Merge';

  @override
  String get profileImportHasPlainSecretsNotice =>
      'This profile includes plaintext passwords or keys. Merge fills missing credentials only; Replace overwrites existing ones.';

  @override
  String get profileImportHasEncryptedSecretsNotice =>
      'This profile includes encrypted credentials. Enter the passphrase used during export.';

  @override
  String get profileImportPassphraseLabel => 'Decryption passphrase';

  @override
  String get profileImportPassphraseHint => 'Passphrase used during export';

  @override
  String profileImportFailed(String error) {
    return 'Import failed: $error';
  }

  @override
  String get pasteJsonTitle => 'Paste Profile JSON';

  @override
  String get pasteJsonFromClipboard => 'Paste Clipboard';

  @override
  String get pasteJsonHint => 'Paste exported profile JSON here…';

  @override
  String get servicesDeleteCategoryTitle => 'Delete Category';

  @override
  String servicesDeleteCategoryContent(String name) {
    return 'Delete \"$name\" and all services inside it? This cannot be undone.';
  }

  @override
  String get servicesDeleteServiceTitle => 'Delete Service';

  @override
  String servicesDeleteServiceContent(String name) {
    return 'Delete service \"$name\"?';
  }

  @override
  String get servicesCreateCategoryFirst => 'Create a category first';

  @override
  String get servicesSearchHint => 'Search service name, domain, or note…';

  @override
  String get servicesCloseSearch => 'Close search';

  @override
  String get servicesSearchTooltip => 'Search services';

  @override
  String get servicesProbeAllTooltip => 'Probe all services';

  @override
  String get servicesTabTools => 'Tools';

  @override
  String get servicesAddService => 'Add Service';

  @override
  String servicesLoadFailed(String error) {
    return 'Failed to load service catalog: $error';
  }

  @override
  String get servicesNoMatch => 'No matching services found';

  @override
  String get servicesEmptyTitle => 'No services configured yet';

  @override
  String get servicesEmptySubtitle =>
      'Paste a profile JSON to import everything, or create a category manually';

  @override
  String get servicesNewCategory => 'New Category';

  @override
  String get servicesPinnedTitle => 'Pinned';

  @override
  String get categoryEditTitle => 'Edit Category';

  @override
  String get categoryCreateTitle => 'New Category';

  @override
  String get categoryNameLabel => 'Category Name';

  @override
  String get categoryNameHint => 'e.g. Production / Homelab';

  @override
  String get categoryNameRequired => 'Enter category name';

  @override
  String get categoryNameDuplicate => 'Category name already exists';

  @override
  String get categoryBadgeLabel => 'Short Badge';

  @override
  String get categoryBadgeHint => 'PROD';

  @override
  String get categoryPortalUrlLabel => 'Auth Portal URL (optional)';

  @override
  String get categoryPortalUrlHelper =>
      'Bind to check session status and enable one-tap sign-in';

  @override
  String get categoryNoteHint => 'e.g. Environment purpose, domain notes';

  @override
  String get categoryColorLabel => 'Accent Color';

  @override
  String get categoryCreateButton => 'Create Category';

  @override
  String get categoryAddServiceMenu => 'Add service';

  @override
  String get categoryProbeMenu => 'Probe status';

  @override
  String get categoryAuthPortalMenu => 'Portal sign-in';

  @override
  String get categoryEditMenu => 'Edit category';

  @override
  String get categoryDeleteMenu => 'Delete category';

  @override
  String get categoryEmptyServices => 'No services yet';

  @override
  String get serviceEditTitle => 'Edit Service';

  @override
  String get serviceAddTitle => 'Add Service';

  @override
  String get serviceCategoryLabel => 'Category';

  @override
  String get serviceNameLabel => 'Service Name';

  @override
  String get serviceNameHint => 'e.g. Monitoring / Admin Panel';

  @override
  String get serviceNameRequired => 'Enter service name';

  @override
  String get serviceUrlLabel => 'Service URL';

  @override
  String get serviceNoteHint => 'e.g. Purpose, access notes';

  @override
  String get serviceIconLabel => 'Icon';

  @override
  String get serviceOpenModeLabel => 'Open With';

  @override
  String get serviceOpenModeInApp => 'Workbench';

  @override
  String get serviceOpenModeExternal => 'External Browser';

  @override
  String get servicePreferDesktopTitle => 'Use desktop site by default';

  @override
  String get servicePreferDesktopSubtitle =>
      'Recommended for wide web admin dashboards';

  @override
  String get servicePinnedTitle => 'Pin & add to app shortcuts';

  @override
  String get servicePinnedSubtitle =>
      'Long-press app icon to launch top 4 pinned services';

  @override
  String get serviceUrlCopied => 'Service URL copied';

  @override
  String serviceMovedToCategory(String categoryName) {
    return 'Moved to $categoryName';
  }

  @override
  String get serviceMenuProbe => 'Probe status';

  @override
  String get serviceMenuCopyUrl => 'Copy URL';

  @override
  String get serviceMenuUnpin => 'Unpin';

  @override
  String get serviceMenuPin => 'Pin';

  @override
  String get serviceMenuEdit => 'Edit service';

  @override
  String get serviceMenuDelete => 'Delete service';

  @override
  String get probeStatusChecking => 'Probing…';

  @override
  String probeStatusOkLatency(int ms) {
    return 'OK ${ms}ms';
  }

  @override
  String get probeStatusOk => 'OK';

  @override
  String probeStatusAuthLatency(int ms) {
    return 'Auth ${ms}ms';
  }

  @override
  String get probeStatusAuth => 'Auth';

  @override
  String get probeStatusUnchecked => 'Unchecked';

  @override
  String probeCertDays(int days) {
    return 'TLS ${days}d';
  }

  @override
  String probeCertExpiringDays(int days) {
    return 'TLS ${days}d left';
  }

  @override
  String get probeCertError => 'TLS Error';

  @override
  String get workbenchNavigateAction => 'Go';

  @override
  String get workbenchInvalidUrl => 'Enter a valid HTTP or HTTPS URL';

  @override
  String workbenchSiteDataCleared(String host) {
    return 'Cleared cookies and site data for $host';
  }

  @override
  String get workbenchDownloading => 'Downloading file…';

  @override
  String workbenchDownloadFailed(String error) {
    return 'Download failed: $error';
  }

  @override
  String get workbenchUrlCopied => 'Current page URL copied';

  @override
  String get workbenchFindHint => 'Find in page…';

  @override
  String get workbenchFindPrev => 'Previous match';

  @override
  String get workbenchFindNext => 'Next match';

  @override
  String get workbenchCloseFind => 'Close find';

  @override
  String workbenchExportShareText(String fileName) {
    return 'Pi Cloud exported file: $fileName';
  }

  @override
  String get workbenchMinimizeTooltip => 'Minimize Workbench';

  @override
  String get workbenchFloatingTooltip => 'Open Pages';

  @override
  String get floatingDockTooltipTerminals => 'Background Terminals';

  @override
  String get floatingDockTooltipAll => 'Active Sessions';

  @override
  String floatingDockSectionWeb(int count) {
    return 'Workbench Pages ($count)';
  }

  @override
  String floatingDockSectionTerminal(int count) {
    return 'Terminal Sessions ($count)';
  }

  @override
  String floatingDockSummaryAll(int count) {
    return 'Active Items ($count)';
  }

  @override
  String get floatingDockCloseAllTerminalsTitle => 'Close All Terminals';

  @override
  String floatingDockCloseAllTerminalsContent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Close all $count terminal sessions and disconnect any active SSH connections and port forwarding tunnels?',
      one: 'Close 1 terminal session and disconnect any active SSH connections and port forwarding tunnels?',
    );
    return '$_temp0';
  }

  @override
  String workbenchTabEvictedSingle(int maxTabs, String title) {
    return 'Tab limit ($maxTabs) reached; closed \"$title\"';
  }

  @override
  String workbenchTabEvictedMultiple(int maxTabs, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count old tabs',
      one: '1 old tab',
    );
    return 'Tab limit ($maxTabs) reached; closed $_temp0';
  }

  @override
  String get workbenchFullscreenTooltip => 'Fullscreen';

  @override
  String get workbenchTabsTooltip => 'Tabs';

  @override
  String get workbenchMoreTooltip => 'More actions';

  @override
  String get workbenchMenuBack => 'Back';

  @override
  String get workbenchMenuForward => 'Forward';

  @override
  String get workbenchMenuHome => 'Service home';

  @override
  String get workbenchMenuFullscreenShort => 'Full';

  @override
  String get workbenchMenuFindShort => 'Find';

  @override
  String get workbenchMenuExternalShort => 'External';

  @override
  String get workbenchMenuDesktopShort => 'Desktop';

  @override
  String get workbenchMenuForceDarkShort => 'Web Dark';

  @override
  String get workbenchMenuUaShort => 'UA';

  @override
  String get workbenchMenuUaDefaultShort => 'Default';

  @override
  String get workbenchMenuAdBlockShort => 'Ad Block';

  @override
  String get workbenchMenuStateOn => 'On';

  @override
  String get workbenchMenuStateOff => 'Off';

  @override
  String get workbenchMenuFindInPage => 'Find in page';

  @override
  String get workbenchMenuCopyUrl => 'Copy current URL';

  @override
  String get workbenchMenuOpenExternal => 'Open in external browser';

  @override
  String get workbenchMenuClearSiteData => 'Clear site data';

  @override
  String get workbenchMenuCloseTab => 'Close current tab';

  @override
  String tabSwitcherTitle(int count) {
    return 'Open Tabs ($count)';
  }

  @override
  String get tabSwitcherOpenService => 'Open Service';

  @override
  String get tabSwitcherCloseAll => 'Close All';

  @override
  String get tabSwitcherCloseTooltip => 'Close tab';

  @override
  String get settingsExportShareText => 'Pi Cloud profile backup';

  @override
  String settingsExportFailed(String error) {
    return 'Export failed: $error';
  }

  @override
  String get settingsCopiedProfile => 'Profile JSON copied';

  @override
  String get settingsClearCatalogTitle => 'Clear Service Catalog';

  @override
  String get settingsClearCatalogContent =>
      'This deletes all categories and services. Export a backup first.';

  @override
  String get settingsClearCatalogConfirm => 'Clear All';

  @override
  String get settingsClearCatalogDone => 'All categories and services cleared';

  @override
  String get settingsClearSessionsTitle => 'Clear All Web Sessions';

  @override
  String get settingsClearSessionsContent =>
      'This clears all built-in browser cookies and signs out of all web pages and panels.';

  @override
  String get settingsClearSessionsConfirm => 'Clear All';

  @override
  String get settingsClearSessionsDone => 'All web sessions cleared';

  @override
  String get settingsEnableLockReason =>
      'Authenticate to enable Pi Cloud app lock';

  @override
  String get settingsNotificationPermissionDenied =>
      'Notification permission denied; background keep-alive notification may be restricted';

  @override
  String get settingsClearAllSessionsSub =>
      'Clear browser cookies and sign out of all web sessions';

  @override
  String get settingsSectionSecurity => 'Security & Privacy';

  @override
  String get settingsBiometricTitle => 'Biometric / Device Lock';

  @override
  String get settingsBiometricSub => 'Verify identity on launch or resume';

  @override
  String get settingsLockTimeoutTitle => 'Re-lock Delay in Background';

  @override
  String get settingsLockImmediate => 'Immediately';

  @override
  String get settingsLock1Min => '1 minute';

  @override
  String get settingsLock5Min => '5 minutes';

  @override
  String get settingsPrivacyTitle => 'Privacy Screen & Block Screenshots';

  @override
  String get settingsPrivacySub => 'Hide app preview and block screenshots';

  @override
  String get settingsKeepAliveTitle => 'Background Keep-Alive Notification';

  @override
  String get settingsKeepAliveSub =>
      'Show ongoing notification while SSH sessions or tunnels are active';

  @override
  String get settingsSectionBackup => 'Backup & Restore';

  @override
  String get settingsExportFileTitle => 'Export Profile';

  @override
  String get settingsExportFileSub =>
      'Services, domains, SSH hosts, snippets, tunnels, monitor, and preferences (credentials optional)';

  @override
  String get settingsCopyProfileTitle => 'Copy Profile JSON';

  @override
  String get settingsImportFileTitle => 'Import from File';

  @override
  String get settingsImportFileSub =>
      'Supports v1 profile JSON, with optional plain or encrypted credentials';

  @override
  String get settingsPasteImportTitle => 'Paste Profile JSON';

  @override
  String get settingsPasteImportSub =>
      'Paste exported profile JSON to restore your setup';

  @override
  String get settingsExportSheetTitle => 'Export Profile';

  @override
  String get settingsCopySheetTitle => 'Copy Profile JSON';

  @override
  String get settingsExportIncludeSecretsTitle =>
      'Include passwords & private keys';

  @override
  String get settingsExportIncludeSecretsSub =>
      'SSH passwords and keys, auth portal logins, and WoL SecureON passwords';

  @override
  String get settingsExportPassphraseLabel =>
      'Encryption passphrase (optional)';

  @override
  String get settingsExportPassphraseHint =>
      'Encrypts credentials; leave blank for plaintext';

  @override
  String get settingsExportPassphraseConfirmLabel => 'Confirm passphrase';

  @override
  String get settingsExportPassphraseMismatch => 'Passphrases do not match';

  @override
  String get settingsExportPlaintextWarning =>
      'Without a passphrase, passwords and private keys export as plaintext. Keep the file private and do not commit it to public repos.';

  @override
  String get settingsExportEncryptedInfo =>
      'Credentials are encrypted with AES-256-GCM. You will need the same passphrase to import them.';

  @override
  String get settingsExportSaveLocalButton => 'Save to File';

  @override
  String get settingsExportShareButton => 'Share';

  @override
  String get settingsExportCopyButton => 'Copy JSON';

  @override
  String get settingsExportSecretsAuthReason =>
      'Verify your identity to export passwords and private keys';

  @override
  String get settingsClearCatalogSub => 'Delete all categories and services';

  @override
  String get settingsSectionTools => 'Diagnostics & Logs';

  @override
  String get settingsDiagnosticLogsTitle => 'Diagnostic Logs';

  @override
  String get settingsDiagnosticLogsSub =>
      'Inspect and export redacted runtime logs for troubleshooting';

  @override
  String get settingsSectionAppearance => 'Appearance';

  @override
  String get settingsSectionBrowser => 'Built-in Browser';

  @override
  String get settingsSectionBackground => 'Background';

  @override
  String get settingsSectionInteraction => 'Interaction';

  @override
  String get settingsLanguageTitle => 'Language';

  @override
  String get settingsLanguageSystem => 'Follow System';

  @override
  String get settingsLanguageZh => '简体中文';

  @override
  String get settingsLanguageEn => 'English';

  @override
  String get settingsThemeModeTitle => 'Theme';

  @override
  String get settingsThemeSystem => 'System';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsThemeColorTitle => 'Accent Color';

  @override
  String get settingsReduceMotionTitle => 'Disable Animations';

  @override
  String get settingsReduceMotionSub =>
      'Disable page and dialog transition animations';

  @override
  String get logViewerTitle => 'Diagnostic Logs';

  @override
  String get logViewerNoCopy => 'No logs available to copy';

  @override
  String logViewerCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count redacted log entries',
      one: '1 redacted log entry',
    );
    return 'Copied $_temp0';
  }

  @override
  String get logViewerNoExport => 'No logs available to export';

  @override
  String get logViewerShareText => 'Pi Cloud diagnostic logs (redacted)';

  @override
  String logViewerExportFailed(String error) {
    return 'Failed to export logs: $error';
  }

  @override
  String get logViewerCopyTooltip => 'Copy logs';

  @override
  String get logViewerExportTooltip => 'Export log file';

  @override
  String get logViewerClearTooltip => 'Clear buffer';

  @override
  String get logViewerCleared => 'Diagnostic log buffer cleared';

  @override
  String get logViewerFilterHint => 'Filter module, class, or error keyword…';

  @override
  String get logViewerEmpty => 'No matching diagnostic logs';

  @override
  String get monitorRange1m => '1m';

  @override
  String get monitorRange1h => '1h';

  @override
  String get monitorRange12h => '12h';

  @override
  String get monitorRange24h => '24h';

  @override
  String get monitorRange7d => '7d';

  @override
  String get monitorRange30d => '30d';

  @override
  String get monitorInvalidHubUrl => 'Invalid Beszel Hub URL';

  @override
  String get monitorNeedLoginHistory =>
      'Sign in to the auth portal first to view history';

  @override
  String get monitorSessionExpiredView =>
      'Session expired. Sign in again to view';

  @override
  String monitorHistoryHttpFailed(int statusCode) {
    return 'Failed to load history (HTTP $statusCode)';
  }

  @override
  String get monitorHistoryTimeout => 'History request timed out';

  @override
  String monitorHistoryFailed(String error) {
    return 'Failed to load history: $error';
  }

  @override
  String get monitorNeedLoginRefresh =>
      'Sign in to the auth portal first to refresh metrics';

  @override
  String get monitorSessionExpiredRefresh =>
      'Session expired. Sign in again to refresh';

  @override
  String monitorApiHttpError(int statusCode) {
    return 'Beszel API returned HTTP $statusCode';
  }

  @override
  String get monitorRequestTimeout => 'Beszel request timed out';

  @override
  String monitorFetchFailed(String error) {
    return 'Failed to fetch metrics: $error';
  }

  @override
  String get monitorUnconfiguredMsg =>
      'Beszel monitor is not configured. Open settings above or paste a profile JSON.';

  @override
  String get monitorSessionClearedMsg =>
      'Session cleared. Sign in again to refresh metrics.';

  @override
  String get monitorConfigureSshFirst => 'Add an SSH host in Terminal first';

  @override
  String monitorPickSshHost(String name) {
    return 'Select SSH host for $name';
  }

  @override
  String get monitorAutoPollTooltip => 'Auto-refresh mode';

  @override
  String get monitorAutoPollRealtime => 'Live stream (1s)';

  @override
  String get monitorAutoPollOff => 'Auto-refresh off';

  @override
  String get monitorAutoPoll10s => 'Every 10s';

  @override
  String get monitorAutoPoll30s => 'Every 30s';

  @override
  String get monitorAutoPoll60s => 'Every 60s';

  @override
  String get monitorRefreshTooltip => 'Refresh metrics';

  @override
  String get monitorSettingsTooltip => 'Monitor settings';

  @override
  String get monitorUnconfiguredTitle => 'Monitor Not Configured';

  @override
  String get monitorUnconfiguredDesc =>
      'Add your Beszel Hub and auth portal URLs, or paste a profile JSON to import';

  @override
  String get monitorManualConfig => 'Configure Manually';

  @override
  String get monitorNoData => 'No server metrics available';

  @override
  String get monitorRefetch => 'Reload';

  @override
  String get monitorNotSynced => 'Not synced';

  @override
  String get monitorNotConfigured => 'Unconfigured';

  @override
  String monitorOnlineCount(int online, int total) {
    return 'Online $online / $total';
  }

  @override
  String get monitorServerTitle => 'Server Monitor';

  @override
  String monitorSyncedAt(String time) {
    return 'Synced $time';
  }

  @override
  String monitorLiveSyncedAt(String time) {
    return 'Live $time';
  }

  @override
  String monitorDataSource(String source) {
    return 'Source: $source';
  }

  @override
  String monitorLoginRequiredTitle(String label) {
    return 'Sign-In Required ($label)';
  }

  @override
  String get monitorLoginRequiredFallback =>
      'Sign in to the portal, then pull to refresh server metrics';

  @override
  String get monitorOneTapLogin => 'Sign In';

  @override
  String get monitorFetchFailedTitle => 'Failed to Load Metrics';

  @override
  String get monitorStatusOnline => 'Online';

  @override
  String monitorCardMeta(String uptime, String bandwidth) {
    return 'Uptime $uptime, Net $bandwidth';
  }

  @override
  String monitorCardDirectionalMeta(String uptime, String traffic) {
    return 'Uptime $uptime, $traffic';
  }

  @override
  String get monitorRealtimeUnsupportedFallback =>
      'Server is offline or Agent < 0.13.0; switched to 1h history';

  @override
  String get monitorRealtimeConnectTimeout =>
      'Live stream timed out. Retry or switch to history';

  @override
  String get monitorMetricMemory => 'RAM';

  @override
  String get monitorMetricDisk => 'Disk';

  @override
  String get monitorActionBindSsh => 'Link SSH';

  @override
  String get monitorActionOps => 'Ops';

  @override
  String monitorDetailBindSshTitle(String name) {
    return 'Link SSH host to $name';
  }

  @override
  String get monitorDetailBindSshTooltip => 'Link SSH host';

  @override
  String get monitorDetailRefreshTrendsTooltip => 'Refresh trends';

  @override
  String monitorDetailCores(int cores) {
    String _temp0 = intl.Intl.pluralLogic(
      cores,
      locale: localeName,
      other: '$cores cores',
      one: '1 core',
    );
    return ' ($_temp0)';
  }

  @override
  String monitorDetailUptime(String uptime) {
    return 'Uptime $uptime';
  }

  @override
  String monitorDetailLinkedHost(String host) {
    return 'Linked host: $host';
  }

  @override
  String get monitorDetailUnboundHost => 'Unmatched (tap below to link)';

  @override
  String get monitorChartCpuTitle => 'CPU Usage (drag to scrub)';

  @override
  String get monitorChartMemoryTitle => 'Memory Usage';

  @override
  String get monitorChartDiskTitle => 'Disk Usage';

  @override
  String get monitorChartNetTitle => 'Network Throughput';

  @override
  String get monitorNetUpload => 'Upload';

  @override
  String get monitorNetDownload => 'Download';

  @override
  String monitorNetTrafficEstimateTitle(String range) {
    return '$range Est. Traffic';
  }

  @override
  String monitorNetTrafficTotal(String total) {
    return 'Total $total';
  }

  @override
  String monitorChartDualAvgPeak(
    String downAvg,
    String downPeak,
    String upAvg,
    String upPeak,
    String unit,
  ) {
    return '↓ Avg $downAvg / Peak $downPeak  ↑ Avg $upAvg / Peak $upPeak $unit';
  }

  @override
  String monitorContainersTitle(int count) {
    return 'Container Metrics (Beszel, $count)';
  }

  @override
  String monitorContainerMemoryValue(String value) {
    return 'RAM $value';
  }

  @override
  String get monitorContainerNetworkIdle => 'Net 0 B/s';

  @override
  String monitorContainerNetworkValue(String value) {
    return 'Net $value';
  }

  @override
  String get monitorContainerSortTooltip => 'Sort containers';

  @override
  String get monitorContainerSortName => 'Name';

  @override
  String get monitorContainerSortNet => 'Network';

  @override
  String get monitorContainerSortMemory => 'Memory';

  @override
  String get monitorContainerSortCpu => 'CPU';

  @override
  String monitorRelatedServicesTitle(String category) {
    return 'Related Services ($category)';
  }

  @override
  String get monitorConfigTitle => 'Monitor Settings';

  @override
  String get monitorConfigDesc =>
      'Configure Beszel Hub and its auth portal URL. Metrics refresh automatically after saving.';

  @override
  String get monitorConfigHubLabel => 'Beszel Hub URL';

  @override
  String get monitorConfigPortalLabel => 'Auth Portal URL';

  @override
  String get monitorConfigSave => 'Save Settings';

  @override
  String monitorChartCurrent(String value, String unit) {
    return 'Now $value $unit';
  }

  @override
  String monitorChartAvgPeak(String avg, String peak, String unit) {
    return 'Avg $avg $unit / Peak $peak $unit';
  }

  @override
  String get monitorChartNoSamples => 'No historical data points';

  @override
  String get toolsTabTls => 'TLS Cert';

  @override
  String get toolsTabLan => 'LAN Topology';

  @override
  String get toolsTabRdap => 'WHOIS / RDAP';

  @override
  String get toolsTabIpCoffee => 'IP Check';

  @override
  String get toolsTabTcpPingPe => 'Global TCP';

  @override
  String get toolsTabPingPe => 'Global Ping';

  @override
  String get toolsTabItDog => 'China Ping';

  @override
  String get toolsTabDnsChecker => 'DNS Check';

  @override
  String get toolsTabCloudflareSpeed => 'Speed Test';

  @override
  String get toolsTabBgpTools => 'BGP / ASN';

  @override
  String get toolsTabCheckHost => 'Check-Host';

  @override
  String get toolsTabHttp3Check => 'HTTP/3 Check';

  @override
  String get toolsTabTestIpv6 => 'IPv6 Check';

  @override
  String get toolsTabIpLeak => 'Leak Check';

  @override
  String get toolsSectionLocal => 'Local Diagnostics';

  @override
  String get toolsSectionOnline => 'Online Diagnostics';

  @override
  String get toolsCardTcpingDesc => 'Port latency & reachability';

  @override
  String get toolsCardDnsDesc => 'Multi-resolver compare & DoH';

  @override
  String get toolsCardTlsDesc => 'Cert expiry & trust chain';

  @override
  String get toolsCardLanDesc => 'NICs, gateway path & LAN scan';

  @override
  String get toolsCardRdapDesc => 'Domain expiry, IP & ASN lookup';

  @override
  String get toolsCardIpCoffeeDesc => 'Routing, purity & leak check';

  @override
  String get toolsCardTcpPingPeDesc => 'Global TCP port reachability';

  @override
  String get toolsCardPingPeDesc => 'Global ICMP ping & MTR check';

  @override
  String get toolsCardItDogDesc => 'Multi-ISP ping & latency test';

  @override
  String get toolsCardDnsCheckerDesc => 'Global DNS propagation lookup';

  @override
  String get toolsCardCloudflareSpeedDesc => 'Bandwidth, latency & jitter test';

  @override
  String get toolsCardBgpToolsDesc => 'IP prefix, ASN & routing lookup';

  @override
  String get toolsCardCheckHostDesc => 'Global HTTP, Ping & TCP checks';

  @override
  String get toolsCardHttp3CheckDesc => 'HTTP/3 & QUIC support test';

  @override
  String get toolsCardTestIpv6Desc => 'Dual-stack reachability & latency';

  @override
  String get toolsCardIpLeakDesc => 'DNS & WebRTC leak check';

  @override
  String get toolsOpenTcpPingPeAction => 'Global TCP';

  @override
  String get toolsWebHomeTooltip => 'Tool Home';

  @override
  String get toolsInvalidHostPort => 'Enter a valid host and port (1-65535)';

  @override
  String get toolsDomainRequired => 'Enter a domain to query';

  @override
  String get toolsInvalidDomainPort =>
      'Enter a valid domain and port (1-65535)';

  @override
  String get toolsPickTargetTitle => 'Select Target';

  @override
  String get toolsSshHostsGroup => 'SSH Hosts';

  @override
  String get toolsSavedServicesGroup => 'Saved Services';

  @override
  String toolsCopiedItem(String label) {
    return 'Copied $label';
  }

  @override
  String get toolsPublicIpCardTitle => 'Current Egress Network';

  @override
  String get toolsPublicIpTapExpand => 'Public IP (tap for details)';

  @override
  String get toolsPublicIpTapCollapse => 'Public IP (tap to collapse)';

  @override
  String get toolsPublicIpLoading => 'Detecting public IP…';

  @override
  String get toolsDeepCheckShort => 'Deep Check';

  @override
  String get toolsCopyPublicIpTooltip => 'Copy public IP';

  @override
  String get toolsPublicIpLabel => 'Public IP';

  @override
  String get toolsLocationLabel => 'Location';

  @override
  String get toolsIspLabel => 'ISP';

  @override
  String get toolsQueryLatencyLabel => 'Latency';

  @override
  String get toolsDataSourceLabel => 'Source';

  @override
  String get toolsTargetHostLabel => 'Target Domain or IP';

  @override
  String get toolsPickTargetButton => 'Select Target';

  @override
  String toolsCountTimes(int count) {
    return '${count}x';
  }

  @override
  String get toolsStartButton => 'Start';

  @override
  String toolsTcpingSummaryTitle(String host, int port) {
    return 'Summary ($host:$port)';
  }

  @override
  String get toolsSuccessRateLabel => 'Success Rate';

  @override
  String toolsPacketLossSuffix(String percent) {
    return ' (loss $percent%)';
  }

  @override
  String get toolsLatencyDistLabel => 'Latency';

  @override
  String get toolsAllFailed => 'All failed';

  @override
  String toolsLatencyMinAvgMax(int min, String avg, int max) {
    return 'Min $min ms / Avg $avg ms / Max $max ms';
  }

  @override
  String toolsTcpHandshakeSeq(int seq) {
    return 'TCP Handshake #$seq';
  }

  @override
  String get toolsFailed => 'Failed';

  @override
  String get toolsDnsDomainLabel => 'Domain';

  @override
  String get toolsAliDns => 'Alibaba DoH';

  @override
  String get toolsDnspodDns => 'DNSPod DoH';

  @override
  String get toolsDnsSelectResolver => 'Select at least one DNS resolver';

  @override
  String get toolsDnsChipSystem => 'System';

  @override
  String get toolsDnsCompareConsistent => 'All resolvers match';

  @override
  String get toolsDnsCompareDivergent => 'Divergent DNS results detected';

  @override
  String get toolsDnsCompareSingleSource => 'Single resolver result';

  @override
  String toolsDnsCompareMeta(int succeeded, int total, String fastest, int ms) {
    return 'Succeeded $succeeded/$total, Fastest $fastest ($ms ms)';
  }

  @override
  String get toolsDnsDivergentBadge => 'Diff';

  @override
  String get toolsDnsUnsupportedType => 'N/A';

  @override
  String get toolsDnsSystemOnlyHint =>
      'System DNS only supports A and AAAA records';

  @override
  String get toolsDnsSingleOnlyAction => 'Single only';

  @override
  String get toolsDnsSelectAllAction => 'Select all';

  @override
  String get toolsDnsCompareButton => 'Compare';

  @override
  String get toolsQueryButton => 'Query';

  @override
  String get toolsDnsNoRecords => 'No DNS records found';

  @override
  String get toolsCopyRecordTooltip => 'Copy record value';

  @override
  String get toolsDnsResultLabel => 'DNS record';

  @override
  String get toolsTlsDomainLabel => 'HTTPS Domain';

  @override
  String get toolsCheckCertButton => 'Inspect Cert';

  @override
  String get toolsCertExpired => 'Expired';

  @override
  String toolsCertDaysRemaining(int days) {
    return '${days}d left';
  }

  @override
  String get toolsTrustChainLabel => 'Trust Chain';

  @override
  String get toolsTrustedBySystem => 'Trusted by system';

  @override
  String get toolsUntrustedOrSelfSigned => 'Untrusted / Self-signed';

  @override
  String get toolsHandshakeLatencyLabel => 'Handshake';

  @override
  String get toolsValidFromLabel => 'Valid From';

  @override
  String get toolsValidUntilLabel => 'Valid Until';

  @override
  String get toolsSubjectLabel => 'Subject';

  @override
  String get toolsIssuerLabel => 'Issuer';

  @override
  String get toolsSha1Label => 'SHA-1';

  @override
  String toolsPublicIpError(String error) {
    return 'Unable to fetch public IP info: $error';
  }

  @override
  String get toolsUnknownLocation => 'Unknown location';

  @override
  String get toolsUnknownIsp => 'Unknown ISP';

  @override
  String toolsConnectTimeoutSec(int seconds) {
    return 'Timed out (${seconds}s)';
  }

  @override
  String get toolsInvalidDomain => 'Enter a valid domain';

  @override
  String get toolsSystemDefaultDns => 'System Default DNS';

  @override
  String toolsDohHttpError(int statusCode) {
    return 'DoH returned HTTP $statusCode';
  }

  @override
  String get toolsNoTlsCert => 'Target host returned no TLS certificate';

  @override
  String get toolsLanInvalidSubnet =>
      'Enter a valid IPv4 /24 subnet (e.g. 192.168.1)';

  @override
  String get toolsLanInvalidPorts => 'Enter at least one valid port (1-65535)';

  @override
  String get toolsLanTypeWifi => 'Wi-Fi';

  @override
  String get toolsLanTypeEthernet => 'Ethernet';

  @override
  String get toolsLanTypeCellular => 'Cellular';

  @override
  String get toolsLanTypeOther => 'Other';

  @override
  String get toolsLanUseSubnet => 'Scan';

  @override
  String get toolsLanSelfBadge => 'This Device';

  @override
  String toolsLanInterfacesSection(int count) {
    return 'Local Interfaces ($count)';
  }

  @override
  String get toolsLanShowLinkLocal => 'Link-local';

  @override
  String get toolsLanNoInterfaces => 'No active network interfaces found';

  @override
  String get toolsLanScanSection => 'LAN /24 Device Scanner';

  @override
  String get toolsLanSubnetLabel => 'Subnet Prefix';

  @override
  String get toolsLanPortsLabel => 'Probe Ports (comma-separated)';

  @override
  String get toolsLanPresetCommon => 'Common Ops';

  @override
  String get toolsLanPresetWeb => 'Web Panels';

  @override
  String get toolsLanTcpProbeNote =>
      'Probes common TCP ports; hosts without these ports open won\'t appear';

  @override
  String get toolsLanStartScan => 'Start Scan';

  @override
  String toolsLanScanProgress(int scanned, int total, int found) {
    return 'Scanning $scanned/$total, $found found';
  }

  @override
  String toolsLanScanStopped(int scanned, int total, int found) {
    return 'Stopped ($scanned/$total), $found found';
  }

  @override
  String toolsLanScanFinished(int found) {
    String _temp0 = intl.Intl.pluralLogic(
      found,
      locale: localeName,
      other: '$found hosts',
      one: '1 host',
    );
    return 'Scan finished, $_temp0 with open target ports';
  }

  @override
  String toolsLanHijackedPortsNotice(String ports) {
    return 'Skipped ports likely hijacked by a router or proxy: $ports';
  }

  @override
  String get toolsLanNoDevicesFound =>
      'No devices with open target ports found in this subnet. Try another subnet or port list.';

  @override
  String get toolsLanViewList => 'List View';

  @override
  String get toolsLanViewTopology => 'Topology View';

  @override
  String get toolsLanThisDevice => 'This Device';

  @override
  String toolsLanActiveInterfacesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active interfaces',
      one: '1 active interface',
    );
    return '$_temp0';
  }

  @override
  String get toolsLanDefaultInterfaceBadge => 'Default';

  @override
  String get toolsLanGatewayLabel => 'Gateway';

  @override
  String get toolsLanSystemGatewayBadge => 'Gateway';

  @override
  String get toolsLanInferredGatewayBadge => 'Inferred GW';

  @override
  String get toolsLanSubnetHubLabel => 'Target Subnet';

  @override
  String get toolsLanDnsLabel => 'DNS';

  @override
  String get toolsLanScanConfigTooltip => 'Scan & port settings';

  @override
  String get toolsLanScanConfigTitle => 'LAN Scan Settings';

  @override
  String get toolsLanResetViewTooltip => 'Reset view';

  @override
  String toolsLanTopologyDevicesSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hosts',
      one: '1 host',
    );
    return '$_temp0';
  }

  @override
  String get toolsLanRoleGateway => 'Router / Gateway';

  @override
  String get toolsLanRoleSelf => 'This Device';

  @override
  String get toolsLanRoleVirtualization => 'Virtualization';

  @override
  String get toolsLanRoleNas => 'NAS / Storage';

  @override
  String get toolsLanRoleSsh => 'SSH Server';

  @override
  String get toolsLanRoleWeb => 'Web Service';

  @override
  String get toolsLanRoleHost => 'Network Host';

  @override
  String get toolsLanNoOpenPortsHint =>
      'No open target ports found on this gateway';

  @override
  String toolsLanOtherInterfacesTitle(int count) {
    return 'Other NICs (+$count)';
  }

  @override
  String get toolsLanRoleRemoteDesktop => 'Remote Desktop';

  @override
  String toolsLanSelectedPortsLabel(int count) {
    return 'Probe Ports ($count)';
  }

  @override
  String get toolsLanQuickPortsCatalog => 'Common Ports';

  @override
  String get toolsLanClearPorts => 'Clear';

  @override
  String get toolsLanPresetRemote => 'Remote Access';

  @override
  String get toolsLanPresetStorageMedia => 'Storage & Media';

  @override
  String get toolsLanEmptyPortsHint =>
      'No ports selected. Pick a preset, toggle common ports, or add one below.';

  @override
  String get toolsLanAddPortHint => 'Add port (e.g. 9090)';

  @override
  String get toolsLanAddPortButton => 'Add';

  @override
  String get toolsLanTopologyScanSlotTitle => 'Scan LAN';

  @override
  String get toolsLanTopologyScanSlotSubtitle => 'Tap to discover hosts';

  @override
  String toolsLanMoreNicsBadge(int count) {
    return '+$count NICs';
  }

  @override
  String get toolsLanUpstreamGatewayBadge => 'Upstream GW';

  @override
  String get toolsLanCgnatGatewayBadge => 'Carrier NAT';

  @override
  String toolsLanHopNumber(int hop) {
    return 'Hop $hop';
  }

  @override
  String get toolsLanCgnatNote =>
      'Carrier-grade NAT (100.64.0.0/10) uplink hop, shown for reference';

  @override
  String get toolsLanUpstreamNoOpenPorts =>
      'No common Web / SSH admin ports open';

  @override
  String get toolsRdapInvalidTarget =>
      'Enter a valid domain, IP address, or ASN';

  @override
  String toolsRdapNotFound(String target) {
    return 'No RDAP record found for \"$target\"';
  }

  @override
  String toolsRdapHttpError(int statusCode) {
    return 'RDAP server returned HTTP $statusCode';
  }

  @override
  String toolsRdapTimeout(String target) {
    return 'Lookup for \"$target\" timed out. Check your network connection and try again';
  }

  @override
  String get toolsRdapTypeDomain => 'Domain';

  @override
  String get toolsRdapInputLabel => 'Domain, IP, or ASN';

  @override
  String get toolsRdapInputHint =>
      'Auto-detects domain, IPv4/IPv6, or ASN; falls back to apex domain when needed';

  @override
  String toolsRdapFallbackApexNote(String domain) {
    return 'Subdomain not listed directly; fell back to apex domain: $domain';
  }

  @override
  String get toolsRdapRegistrarLabel => 'Registrar';

  @override
  String get toolsRdapOrgLabel => 'Organization';

  @override
  String get toolsRdapCountryLabel => 'Country';

  @override
  String get toolsRdapIpRangeLabel => 'IP Range';

  @override
  String get toolsRdapRegisteredLabel => 'Registered';

  @override
  String get toolsRdapUpdatedLabel => 'Updated';

  @override
  String get toolsRdapExpiresLabel => 'Expires';

  @override
  String get toolsRdapDnssecSigned => 'Signed';

  @override
  String get toolsRdapDnssecUnsigned => 'Unsigned';

  @override
  String get toolsRdapNameserversLabel => 'Nameservers (NS)';

  @override
  String get toolsRdapStatusLabel => 'Status';

  @override
  String get toolsRdapRawJsonTitle => 'Raw RDAP JSON';

  @override
  String get toolsWhoisRawTextTitle => 'Raw WHOIS Response';

  @override
  String get terminalConnecting => 'Connecting…';

  @override
  String get terminalConnected => 'Connected';

  @override
  String get terminalDisconnected => 'Disconnected';

  @override
  String get terminalLeaveDialogTitle => 'Leave Terminal';

  @override
  String terminalLeaveDialogMessage(String host) {
    return 'Disconnect the SSH session to \"$host\" and return to the terminal home? You can also keep it running in the background.';
  }

  @override
  String get terminalLeaveKeepBackground => 'Keep Alive';

  @override
  String get terminalLeaveDisconnect => 'Disconnect';

  @override
  String get terminalConnectFailed => 'Connection failed';

  @override
  String get terminalReconnecting => 'Reconnecting…';

  @override
  String get terminalBgDisconnectedStatus => 'Connection dropped in background';

  @override
  String get terminalBgDisconnectedLine =>
      '[Pi Cloud] Connection dropped in background. Tap reconnect.';

  @override
  String get terminalReconnectingLine => '[Pi Cloud] Reconnecting…';

  @override
  String terminalConnectingLine(String target) {
    return '[Pi Cloud] Connecting to $target…';
  }

  @override
  String get terminalMissingPrivateKey =>
      'Saved SSH private key not found. Configure it in Host Editor.';

  @override
  String terminalFirstConnectFingerprint(String keyType, String fingerprint) {
    return '[Pi Cloud] First connection; host fingerprint saved ($keyType $fingerprint)';
  }

  @override
  String get terminalSessionClosedLine => '[Pi Cloud] SSH session closed';

  @override
  String terminalConnectFailedLine(String error) {
    return '[Pi Cloud] Connection failed: $error';
  }

  @override
  String get terminalSessionNotConnected => 'SSH session is not connected';

  @override
  String get terminalSessionChanged => 'SSH session changed or disconnected';

  @override
  String get terminalDeleteHostTitle => 'Delete SSH Host';

  @override
  String terminalDeleteHostContent(String name) {
    return 'Delete \"$name\" and its saved credentials?';
  }

  @override
  String get terminalSearchOutputTitle => 'Search Terminal Output';

  @override
  String terminalSearchMatches(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count matches',
      one: '1 match',
    );
    return '$_temp0';
  }

  @override
  String get terminalSearchHint => 'Filter terminal buffer by keyword…';

  @override
  String get terminalSearchNoMatch => 'No matching output lines';

  @override
  String get terminalCopyLineTooltip => 'Copy line';

  @override
  String get terminalLineCopied => 'Line copied';

  @override
  String get terminalNoOutputYet => 'No terminal output yet';

  @override
  String get terminalCopyAllOutputTitle => 'Copy all output to clipboard';

  @override
  String terminalLineCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lines',
      one: '1 line',
    );
    return '$_temp0';
  }

  @override
  String get terminalExportLogTitle => 'Save as log file';

  @override
  String terminalExportLogSub(String host) {
    return '$host terminal buffer';
  }

  @override
  String terminalCopiedLogLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count terminal lines',
      one: '1 terminal line',
    );
    return 'Copied $_temp0';
  }

  @override
  String terminalExportShareText(String host) {
    return 'Pi Cloud SSH session log ($host)';
  }

  @override
  String terminalExportLogFailed(String error) {
    return 'Failed to export session log: $error';
  }

  @override
  String get terminalThemeSheetTitle => 'Terminal Color Scheme';

  @override
  String get terminalTunnelsTooltip => 'Local port forwarding';

  @override
  String get terminalSessionsTooltip => 'Switch active sessions';

  @override
  String get terminalAddHostButton => 'Add Host';

  @override
  String terminalLoadHostsFailed(String error) {
    return 'Failed to load SSH hosts: $error';
  }

  @override
  String get terminalEmptyTitle => 'No SSH hosts configured';

  @override
  String get terminalEmptySubtitle =>
      'Paste a profile JSON to import SSH hosts, or add one manually';

  @override
  String get terminalAddSshHost => 'Add SSH Host';

  @override
  String terminalActiveBgSessions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active background sessions',
      one: '1 active background session',
    );
    return '$_temp0';
  }

  @override
  String get terminalActiveBgSessionsSub =>
      'Tap to return to terminal or switch sessions';

  @override
  String get terminalFingerprintCleared => 'Trusted host fingerprint cleared';

  @override
  String get terminalHostList => 'Hosts';

  @override
  String get terminalReconnect => 'Reconnect';

  @override
  String terminalSessionsSheetTitle(int count) {
    return 'Active SSH Sessions ($count)';
  }

  @override
  String get terminalDisconnectAll => 'Disconnect All';

  @override
  String get terminalDisconnectCloseTooltip => 'Disconnect & close';

  @override
  String get terminalTopSftpTooltip => 'SFTP Files';

  @override
  String get terminalTopSnippetsTooltip => 'Snippets';

  @override
  String get terminalTopFullscreenTooltip => 'Fullscreen';

  @override
  String get terminalTopSessionsTooltip => 'Sessions';

  @override
  String get terminalTopMoreTooltip => 'More actions';

  @override
  String get terminalMenuBackToHosts => 'Back to hosts';

  @override
  String get terminalMenuRemoteOps => 'Containers & services';

  @override
  String get terminalMenuFontIncrease => 'Increase font size';

  @override
  String get terminalMenuFontDecrease => 'Decrease font size';

  @override
  String get terminalMenuClearScreen => 'Clear screen';

  @override
  String get terminalMenuExportLog => 'Copy / export session log';

  @override
  String get terminalMenuDisconnectCurrent => 'Disconnect current session';

  @override
  String get terminalMenuDisconnectAll => 'Disconnect all sessions';

  @override
  String get terminalThemeObsidian => 'Obsidian Dark';

  @override
  String get terminalThemeSlateBlue => 'Aurora Slate';

  @override
  String get terminalThemeDeepOcean => 'Deep Ocean';

  @override
  String get terminalThemeWarmEarth => 'Warm Retro';

  @override
  String get terminalThemeCleanLight => 'Clean Light';

  @override
  String get snippetPresetDockerPs => 'Docker Containers';

  @override
  String get snippetPresetDockerLogs => 'Container Logs (Template)';

  @override
  String get snippetPresetDockerLogsCmd =>
      'docker logs --tail {{lines:100}} {{container}}';

  @override
  String get snippetPresetSystemdLogs => 'Service Logs (Template)';

  @override
  String get snippetPresetSystemdLogsCmd =>
      'journalctl -u {{service:nginx}} -n {{lines:50}} --no-pager';

  @override
  String get snippetPresetDisk => 'Disk Usage';

  @override
  String get snippetPresetMemory => 'Memory & Load';

  @override
  String get snippetPresetPorts => 'Listening Ports';

  @override
  String get snippetPresetJournal => 'Recent System Logs';

  @override
  String get snippetPresetNginxTest => 'Test Nginx Config';

  @override
  String get snippetsTitle => 'Command Snippets';

  @override
  String get snippetsAddButton => 'New Snippet';

  @override
  String snippetsLoadFailed(String error) {
    return 'Failed to load snippets: $error';
  }

  @override
  String get snippetsEmpty => 'No snippets yet. Tap above to add one.';

  @override
  String get snippetsTemplateBadge => 'Template';

  @override
  String get snippetsAutoExecuteLabel => 'Auto-run';

  @override
  String get snippetsFillOnlyLabel => 'Insert only';

  @override
  String get snippetsDeleteTooltip => 'Delete snippet';

  @override
  String get snippetsNewTitle => 'New Snippet';

  @override
  String get snippetsNameLabel => 'Title';

  @override
  String get snippetsNameHint => 'e.g. Tail Nginx Logs';

  @override
  String get snippetsNameRequired => 'Enter a title';

  @override
  String get snippetsCommandLabel => 'Command';

  @override
  String get snippetsCommandHint =>
      'docker logs --tail {{lines:100}} {{container}}';

  @override
  String get snippetsCommandHelper =>
      'Supports {{var}} or {{var:default}} template placeholders';

  @override
  String get snippetsCommandRequired => 'Enter command content';

  @override
  String get snippetsAutoExecuteSwitch => 'Press Enter automatically on tap';

  @override
  String get snippetsSaveButton => 'Save Snippet';

  @override
  String snippetsDefaultHint(String value) {
    return 'Default: $value';
  }

  @override
  String snippetsInputParamHint(String name) {
    return 'Enter $name';
  }

  @override
  String snippetsInputParamRequired(String name) {
    return 'Fill in \"$name\"';
  }

  @override
  String get snippetsCommandPreview => 'Command Preview';

  @override
  String get snippetsAutoSendSwitch => 'Press Enter after inserting';

  @override
  String get snippetsRunNow => 'Run Now';

  @override
  String get snippetsInsertToTerminal => 'Insert';

  @override
  String get sshHostFingerprintChangedTitle => 'Host Fingerprint Changed';

  @override
  String sshHostFingerprintChangedDesc(String name, String host, int port) {
    return 'The SSH host key returned by \"$name\" ($host:$port) differs from the previously trusted fingerprint. Unless the server was reinstalled or re-keyed, this may indicate a MITM attack.';
  }

  @override
  String sshHostKeyType(String keyType) {
    return 'Key type: $keyType';
  }

  @override
  String get sshHostPreviousFingerprint => 'Previous fingerprint:';

  @override
  String get sshHostReceivedFingerprint => 'Received fingerprint:';

  @override
  String get sshHostAbortConnection => 'Abort';

  @override
  String get sshHostTrustNewFingerprint => 'Trust New Key & Continue';

  @override
  String get sshHostAuthKeyBadge => 'Key';

  @override
  String get sshHostAuthPasswordBadge => 'Password';

  @override
  String get sshHostOpsTooltip => 'Containers & Services';

  @override
  String get sshHostSftpTooltip => 'Open SFTP';

  @override
  String get sshHostMenuEdit => 'Edit host';

  @override
  String get sshHostMenuConnect => 'Open terminal';

  @override
  String get sshHostMenuSftp => 'Open SFTP files';

  @override
  String get sshHostMenuOps => 'Containers & services';

  @override
  String get sshHostMenuTunnels => 'Local port forwarding';

  @override
  String get sshHostMenuResetFingerprint => 'Reset trusted fingerprint';

  @override
  String get sshHostMenuDelete => 'Delete host';

  @override
  String sshHostReadKeyFileFailed(String error) {
    return 'Failed to read private key file: $error';
  }

  @override
  String sshHostKeyParseFailed(String error) {
    return 'Failed to parse private key: $error';
  }

  @override
  String get sshHostEditTitle => 'Edit SSH Host';

  @override
  String get sshHostAddTitle => 'Add SSH Host';

  @override
  String get sshHostQuickFillCategory => 'Prefill from existing category';

  @override
  String get sshHostAliasLabel => 'Host Name';

  @override
  String get sshHostAliasHint => 'e.g. Web Server 01';

  @override
  String get sshHostAliasRequired => 'Enter host name';

  @override
  String get sshHostAliasDuplicate => 'Host name already exists';

  @override
  String get sshHostBadgeLabel => 'Badge';

  @override
  String get sshHostBadgeHint => 'WEB';

  @override
  String get sshHostAddressLabel => 'Host Address (IP or Domain)';

  @override
  String get sshHostAddressHint => 'e.g. 1.2.3.4 or example.com';

  @override
  String get sshHostAddressRequired => 'Enter host address';

  @override
  String get sshHostUsernameRequired => 'Enter SSH username';

  @override
  String get sshHostAuthMethodLabel => 'Authentication';

  @override
  String get sshHostAuthPassword => 'Password';

  @override
  String get sshHostAuthPrivateKey => 'SSH Key';

  @override
  String get sshHostPasswordEditLabel => 'Password (leave blank to keep)';

  @override
  String get sshHostPasswordLabel => 'Password';

  @override
  String get sshHostSecretHelper =>
      'Encrypted locally; excluded from exports by default';

  @override
  String get sshHostPasswordRequired => 'Enter password';

  @override
  String get sshHostKeyEditLabel =>
      'SSH Private Key PEM (saved; leave blank to keep)';

  @override
  String get sshHostKeyLabel => 'SSH Private Key PEM';

  @override
  String get sshHostImportFromFile => 'Import File';

  @override
  String get sshHostKeyHelper =>
      'Supports OpenSSH / RSA / Ed25519 / ECDSA; stored encrypted locally';

  @override
  String get sshHostKeyRequired => 'Paste or import an SSH private key';

  @override
  String get sshHostKeyIncomplete =>
      'Private key is incomplete; must include BEGIN ... PRIVATE KEY';

  @override
  String get sshHostKeyUnencryptedHint =>
      'Unencrypted key detected; leave passphrase empty';

  @override
  String get sshHostKeyEncryptedSavedHint =>
      'Encrypted key detected (passphrase saved; re-enter to change)';

  @override
  String get sshHostKeyEncryptedRequiredHint =>
      'Encrypted key detected; passphrase is required to unlock';

  @override
  String get sshHostPassphraseRequiredLabel => 'Key Passphrase (required)';

  @override
  String get sshHostPassphraseOptionalLabel => 'Key Passphrase (optional)';

  @override
  String get sshHostPassphraseRequired =>
      'This key is encrypted; enter its passphrase';

  @override
  String get sshHostNoteHint => 'e.g. Host role, ops notes';

  @override
  String get sshHostColorLabel => 'Accent Color';

  @override
  String get sshHostValidatingKey => 'Validating key…';

  @override
  String get sshHostSaveButton => 'Save Host';

  @override
  String sshKeyPkcs8Unsupported(String pemType) {
    return 'PKCS#8 private keys ($pemType) are not directly supported yet. Run ssh-keygen -p -o -f <keyfile> to convert to OpenSSH format.';
  }

  @override
  String sshKeyLegacyCipherUnsupported(String cipher) {
    return 'Legacy key cipher ($cipher) is not supported. Run ssh-keygen -p -o -f <keyfile> to convert to OpenSSH format.';
  }

  @override
  String sshKeyPemUnsupported(String pemType) {
    return 'Unsupported private key format \"$pemType\". Use OpenSSH, RSA, ECDSA, or Ed25519 keys.';
  }

  @override
  String get sshKeyEmpty => 'SSH private key is empty';

  @override
  String get sshKeyPassphraseNeeded =>
      'Private key is encrypted; enter its passphrase';

  @override
  String get sshKeyPassphraseWrong =>
      'Incorrect passphrase; check letter case and spaces';

  @override
  String sshKeyAlgorithmUnsupported(String detail) {
    return 'Unsupported key algorithm or cipher ($detail). Convert to OpenSSH format using ssh-keygen -p -o -f <keyfile>.';
  }

  @override
  String get sshKeyDecryptFailed =>
      'Failed to decrypt private key. Verify passphrase or file integrity.';

  @override
  String get sshKeyFormatInvalid =>
      'Invalid or corrupted private key format. Check BEGIN/END markers.';

  @override
  String get sftpReadingDir => 'Reading directory…';

  @override
  String sftpBookmarkRemoved(String path) {
    return 'Removed bookmark $path';
  }

  @override
  String sftpBookmarkAdded(String path) {
    return 'Bookmarked $path';
  }

  @override
  String get sftpBookmarksTitle => 'Directory Bookmarks';

  @override
  String get sftpJumpPathTitle => 'Go to Path';

  @override
  String get sftpJumpPathLabel => 'Remote Absolute Path';

  @override
  String get sftpInputPathButton => 'Enter Path';

  @override
  String get sftpBookmarksEmpty =>
      'No bookmarks yet. Tap the star icon in the path bar to add one.';

  @override
  String get sftpRemoveBookmarkTooltip => 'Remove bookmark';

  @override
  String sftpConnectingTarget(String target) {
    return 'Connecting to $target…';
  }

  @override
  String get sftpOpeningDir => 'Opening SFTP directory…';

  @override
  String get sftpDisconnectedHint =>
      'SSH session disconnected. Reconnect in Terminal.';

  @override
  String sftpConnectInitFailed(String error) {
    return 'Failed to initialize SFTP: $error';
  }

  @override
  String sftpReadDirFailed(String error) {
    return 'Failed to read directory: $error';
  }

  @override
  String sftpPickFileFailed(String error) {
    return 'Failed to pick file: $error';
  }

  @override
  String sftpUploading(String name) {
    return 'Uploading $name…';
  }

  @override
  String sftpUploaded(String name) {
    return 'Uploaded $name';
  }

  @override
  String sftpUploadFailed(String error) {
    return 'Upload failed: $error';
  }

  @override
  String sftpDownloading(String name) {
    return 'Downloading $name…';
  }

  @override
  String get sftpFileTooLargeToEdit =>
      'File exceeds 512 KB. Download it to view locally.';

  @override
  String sftpReadingFile(String name) {
    return 'Reading $name…';
  }

  @override
  String sftpReadFileFailed(String error) {
    return 'Failed to read file: $error';
  }

  @override
  String get sftpNewFolderTitle => 'New Folder';

  @override
  String get sftpFolderNameLabel => 'Folder Name';

  @override
  String sftpCreateFolderFailed(String error) {
    return 'Failed to create folder: $error';
  }

  @override
  String get sftpRenameTitle => 'Rename';

  @override
  String get sftpNewNameLabel => 'New Name';

  @override
  String sftpRenameFailed(String error) {
    return 'Rename failed: $error';
  }

  @override
  String sftpPathCopied(String path) {
    return 'Path copied: $path';
  }

  @override
  String sftpChmodUpdated(String name, String octal) {
    return 'Updated permissions of $name to $octal';
  }

  @override
  String sftpChmodFailed(String error) {
    return 'Failed to change permissions: $error';
  }

  @override
  String get sftpDeleteDirTitle => 'Delete Directory Recursively';

  @override
  String get sftpDeleteFileTitle => 'Delete File';

  @override
  String sftpDeleteDirContent(String name) {
    return 'Delete directory \"$name\" and all nested files and subdirectories? This cannot be undone.';
  }

  @override
  String sftpDeleteFileContent(String name) {
    return 'Delete remote file \"$name\"? This cannot be undone.';
  }

  @override
  String get sftpConfirmDelete => 'Delete';

  @override
  String sftpDeleting(String name) {
    return 'Deleting $name…';
  }

  @override
  String sftpDeletedCount(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items removed',
      one: '1 item removed',
    );
    return 'Deleted $name ($_temp0)';
  }

  @override
  String sftpDeleteFailed(String error) {
    return 'Delete failed: $error';
  }

  @override
  String get sftpUploadTooltip => 'Upload file here';

  @override
  String get sftpHideDotfiles => 'Hide dotfiles';

  @override
  String get sftpShowHiddenFiles => 'Show hidden files';

  @override
  String get sftpJumpRoot => 'Go to root /';

  @override
  String get sftpRefreshDir => 'Refresh directory';

  @override
  String get sftpParentDirTooltip => 'Parent directory';

  @override
  String get sftpUnbookmarkCurrent => 'Remove bookmark';

  @override
  String get sftpBookmarkCurrent => 'Bookmark current path';

  @override
  String get sftpBookmarksTooltip => 'Directory bookmarks';

  @override
  String get sftpCopyCurrentPathTooltip => 'Copy current path';

  @override
  String get sftpEmptyDir => 'Directory is empty';

  @override
  String get sftpMenuViewEdit => 'View / edit text';

  @override
  String get sftpMenuDownloadExport => 'Download';

  @override
  String get sftpMenuCopyPath => 'Copy absolute path';

  @override
  String get sftpMenuChmod => 'Permissions (chmod)';

  @override
  String sftpDownloadShareText(String fileName) {
    return 'Pi Cloud SFTP download: $fileName';
  }

  @override
  String get sftpForbidDeleteRoot => 'Deleting root directory is forbidden';

  @override
  String get sftpChmodRead => 'Read';

  @override
  String get sftpChmodWrite => 'Write';

  @override
  String get sftpChmodExec => 'Exec';

  @override
  String sftpChmodTitle(String name) {
    return 'Permissions: $name';
  }

  @override
  String get sftpChmodOctalLabel => 'Octal mode (e.g. 644 / 755)';

  @override
  String get sftpChmodOwner => 'Owner';

  @override
  String get sftpChmodGroup => 'Group';

  @override
  String get sftpChmodOthers => 'Others';

  @override
  String get sftpChmodApply => 'Apply';

  @override
  String get sftpEditorNoMatch => 'No matches found';

  @override
  String get sftpEditorNoReplaceMatch => 'Nothing to replace';

  @override
  String sftpEditorReplacedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count occurrences',
      one: '1 occurrence',
    );
    return 'Replaced $_temp0';
  }

  @override
  String sftpEditorSavedWithBak(String name) {
    return 'Saved and backed up $name.bak';
  }

  @override
  String sftpEditorSaved(String name) {
    return 'Saved $name';
  }

  @override
  String sftpEditorSaveFailed(String error) {
    return 'Save failed: $error';
  }

  @override
  String get sftpEditorDiscardTitle => 'Discard unsaved changes?';

  @override
  String sftpEditorDiscardContent(String name) {
    return '\"$name\" has unsaved changes that will be lost.';
  }

  @override
  String get sftpEditorContinueEditing => 'Keep Editing';

  @override
  String get sftpEditorDiscardButton => 'Discard';

  @override
  String get sftpEditorCollapseFind => 'Hide find';

  @override
  String get sftpEditorFindReplace => 'Find / Replace';

  @override
  String sftpEditorModeLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lines',
      one: '1 line',
    );
    return 'Edit mode ($_temp0)';
  }

  @override
  String get sftpEditorBackupSwitch => 'Create .bak backup before saving';

  @override
  String get sftpEditorFindHint => 'Find…';

  @override
  String get sftpEditorReplaceHint => 'Replace with…';

  @override
  String get sftpEditorReplaceAll => 'Replace All';

  @override
  String get sftpEditorEmptyHint => 'File is empty…';

  @override
  String get tunnelNeedHostFirst => 'Add an SSH host first';

  @override
  String get tunnelHostMissing => 'Linked SSH host no longer exists';

  @override
  String tunnelSshNotReady(String status) {
    return 'SSH connection not ready: $status';
  }

  @override
  String get tunnelDeleteTitle => 'Delete Port Forward Rule';

  @override
  String tunnelDeleteContent(String name, String mapping) {
    return 'Delete \"$name\" ($mapping)?';
  }

  @override
  String tunnelTabTitle(String name) {
    return 'Tunnel - $name';
  }

  @override
  String tunnelPageHostTitle(String host) {
    return 'Port Forwarding - $host';
  }

  @override
  String get tunnelPageTitle => 'SSH Local Port Forwarding';

  @override
  String get tunnelStopAllTooltip => 'Stop all tunnels';

  @override
  String get tunnelNewRuleButton => 'New Rule';

  @override
  String get tunnelEmptyTitle => 'No port forwarding rules';

  @override
  String get tunnelEmptyDesc =>
      'Map localhost-only (127.0.0.1) admin panels to a local port on this device and open them in Workbench';

  @override
  String get tunnelUnknownHost => 'Unknown Host';

  @override
  String tunnelRunningStats(int active, String bytes) {
    return 'Running, $active active, $bytes transferred';
  }

  @override
  String get tunnelOpenInWorkbench => 'Open in Workbench';

  @override
  String tunnelCopiedUrl(String url) {
    return 'Copied $url';
  }

  @override
  String get tunnelCopyUrl => 'Copy URL';

  @override
  String get tunnelNewSheetTitle => 'New Local Port Forward';

  @override
  String get tunnelEditSheetTitle => 'Edit Port Forward Rule';

  @override
  String get tunnelHostField => 'SSH Host';

  @override
  String get tunnelNameLabel => 'Rule Name';

  @override
  String get tunnelNameHint => 'e.g. Internal Dashboard / Grafana';

  @override
  String get tunnelNameRequired => 'Enter rule name';

  @override
  String get tunnelLocalPortLabel => 'Local Port';

  @override
  String get tunnelLocalPortRangeError => '1024-65535 required';

  @override
  String get tunnelSchemeLabel => 'Protocol';

  @override
  String get tunnelRemoteHostLabel => 'Remote Target Host';

  @override
  String get tunnelRemoteHostRequired => 'Enter remote host';

  @override
  String get tunnelRemotePortLabel => 'Remote Port';

  @override
  String get tunnelSaveRuleButton => 'Save Rule';

  @override
  String get tunnelStartNeedSsh =>
      'SSH session is not connected; cannot start tunnel';

  @override
  String tunnelLocalListenError(String error) {
    return 'Local listener error: $error';
  }

  @override
  String tunnelBindLocalPortFailed(int port, String error) {
    return 'Failed to bind local port $port: $error';
  }

  @override
  String get tunnelStoppedByDisconnect =>
      'SSH session disconnected; tunnel stopped';

  @override
  String opsExitCode(int code) {
    return 'Exit code $code';
  }

  @override
  String opsConnectHostFailed(String error) {
    return 'Failed to connect to host: $error';
  }

  @override
  String get opsStopContainerTitle => 'Stop Container';

  @override
  String get opsRestartContainerTitle => 'Restart Container';

  @override
  String opsContainerActionConfirm(String name, String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'stop': 'Stop container \"$name\"?',
      'restart': 'Restart container \"$name\"?',
      'other': 'Run $action on container \"$name\"?',
    });
    return '$_temp0';
  }

  @override
  String opsActionExecuted(String name, String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'start': 'Started \"$name\"',
      'stop': 'Stopped \"$name\"',
      'restart': 'Restarted \"$name\"',
      'reload': 'Reloaded \"$name\"',
      'other': 'Ran $action on \"$name\"',
    });
    return '$_temp0';
  }

  @override
  String opsActionFailed(String error) {
    return 'Action failed: $error';
  }

  @override
  String opsContainerLogsTitle(String name) {
    return 'Container Logs: $name';
  }

  @override
  String get opsStopServiceTitle => 'Stop Service';

  @override
  String get opsRestartServiceTitle => 'Restart Service';

  @override
  String opsServiceActionConfirm(String name, String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'stop': 'Stop Systemd service \"$name\"?',
      'restart': 'Restart Systemd service \"$name\"?',
      'other': 'Run $action on Systemd service \"$name\"?',
    });
    return '$_temp0';
  }

  @override
  String opsExecFailed(String error) {
    return 'Execution failed: $error';
  }

  @override
  String opsServiceLogsTitle(String name) {
    return 'Service Logs: $name';
  }

  @override
  String get opsAddTrackedUnitTitle => 'Track Systemd Service';

  @override
  String get opsUnitNameHint => 'Service name (e.g. nginx / caddy)';

  @override
  String get opsScanAllUnits => 'Scan All Services';

  @override
  String get opsFilterScanHint => 'Filter scan results…';

  @override
  String get opsSearchContainerHint => 'Search container name or image…';

  @override
  String get opsFetchCpuMem => 'Load CPU/RAM';

  @override
  String get opsFetchContainersFailed => 'Failed to load containers';

  @override
  String get opsDockerSudoHint =>
      'Tip: If this user lacks Docker permissions, enable \"sudo\" above or add the user to the docker group';

  @override
  String get opsNoMatchingContainers => 'No matching Docker containers';

  @override
  String opsContainerPorts(String ports) {
    return 'Ports: $ports';
  }

  @override
  String opsContainerStats(String cpu, String mem) {
    return 'CPU $cpu  RAM $mem';
  }

  @override
  String opsTrackedUnitsHeader(int count) {
    return 'Tracked Services ($count)';
  }

  @override
  String get opsAddScanUnitsButton => 'Add / Scan';

  @override
  String opsFetchSystemdFailed(String error) {
    return 'Failed to load Systemd status: $error';
  }

  @override
  String get opsNoTrackedUnits =>
      'No tracked Systemd services. Tap above to add.';

  @override
  String get opsRemoveTrackedTooltip => 'Untrack service';

  @override
  String opsUnitAutoStart(String state) {
    return 'Boot: $state';
  }

  @override
  String opsUnitMemorySuffix(String size) {
    return ', RAM $size';
  }

  @override
  String opsPageTitle(String host) {
    return 'Containers & Services - $host';
  }

  @override
  String get opsTabDocker => 'Docker';

  @override
  String get opsTabSystemd => 'Systemd';

  @override
  String get opsTabSchedules => 'Schedules';

  @override
  String get opsTabSystem => 'System';

  @override
  String get opsRetryConnect => 'Retry Connection';

  @override
  String opsStreamStartFailed(String error) {
    return 'Failed to start live stream: $error';
  }

  @override
  String get opsStopStreamTooltip => 'Stop live tail';

  @override
  String get opsStartStreamTooltip => 'Start live tail';

  @override
  String get opsCopyCurrentLogsTooltip => 'Copy current logs';

  @override
  String opsCopiedLogLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count log lines',
      one: '1 log line',
    );
    return 'Copied $_temp0';
  }

  @override
  String get opsRefreshSnapshotTooltip => 'Refresh snapshot';

  @override
  String get opsFilterLogsHint => 'Filter logs by keyword…';

  @override
  String opsTailLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lines',
      one: '1 line',
    );
    return '$_temp0';
  }

  @override
  String get opsNoLogOutput => 'No log output';

  @override
  String get opsLogJumpToBottom => 'Jump to bottom';

  @override
  String get opsSystemLoading => 'Collecting system metrics…';

  @override
  String opsSystemOverviewFailed(String error) {
    return 'Failed to load system overview: $error';
  }

  @override
  String opsSystemUptimeDaysHours(int days, int hours) {
    return '${days}d ${hours}h';
  }

  @override
  String opsSystemUptimeHoursMinutes(int hours, int minutes) {
    return '${hours}h ${minutes}m';
  }

  @override
  String opsSystemUptimeMinutes(int minutes) {
    return '${minutes}m';
  }

  @override
  String opsSystemUptimeLabel(String uptime) {
    return 'Up $uptime';
  }

  @override
  String opsSystemLoadLabel(String load1, String load5, String load15) {
    return 'Load $load1 / $load5 / $load15';
  }

  @override
  String get opsSystemMemoryLabel => 'RAM';

  @override
  String get opsSystemSwapLabel => 'Swap';

  @override
  String opsSystemSectionDisks(int count) {
    return 'Disks ($count)';
  }

  @override
  String opsSystemSectionPorts(int count) {
    return 'Ports ($count)';
  }

  @override
  String opsSystemSectionProcesses(int count) {
    return 'Processes ($count)';
  }

  @override
  String opsSystemShowVirtualMounts(int count) {
    return 'Virtual mounts ($count)';
  }

  @override
  String opsSystemDisksFailed(String error) {
    return 'Failed to read disk usage: $error';
  }

  @override
  String get opsSystemNoDisks => 'No mounted filesystems found';

  @override
  String opsSystemDiskAvail(String size) {
    return 'Free $size';
  }

  @override
  String get opsSystemOpenInSftp => 'Open in SFTP';

  @override
  String get opsSystemScanTopDirs => 'Scan Top Dirs';

  @override
  String get opsSystemRescanTopDirs => 'Rescan Dirs';

  @override
  String get opsSystemNoSubdirs =>
      'No subdirectories to report under this mount';

  @override
  String get opsSystemSearchPortsHint => 'Search port, address, or process…';

  @override
  String get opsSystemOnlyPublicPorts => 'Public only';

  @override
  String get opsSystemPortsSudoHint =>
      'Tip: Enable sudo above to inspect all process names';

  @override
  String opsSystemPortsFailed(String error) {
    return 'Failed to list listening ports: $error';
  }

  @override
  String get opsSystemNoMatchingPorts => 'No matching listening ports';

  @override
  String opsSystemPortCopied(String endpoint) {
    return 'Copied $endpoint';
  }

  @override
  String get opsSystemPortPublicBadge => 'Public';

  @override
  String get opsSystemPortLocalBadge => 'Local';

  @override
  String get opsSystemSearchProcessesHint =>
      'Search process, PID, user, or command…';

  @override
  String get opsSystemSortByCpu => 'By CPU';

  @override
  String get opsSystemSortByMemory => 'By RAM';

  @override
  String opsSystemShowingProcesses(int shown, int total) {
    return '$shown / $total';
  }

  @override
  String opsSystemProcessesFailed(String error) {
    return 'Failed to list processes: $error';
  }

  @override
  String get opsSystemNoMatchingProcesses => 'No matching processes';

  @override
  String get opsSystemCopyCommand => 'Copy Cmd';

  @override
  String get opsSystemCommandCopied => 'Copied full command line';

  @override
  String get opsSystemTerminateTitle => 'Terminate Process';

  @override
  String get opsSystemForceKillTitle => 'Force Kill Process';

  @override
  String get opsSystemTerminateButton => 'TERM';

  @override
  String get opsSystemForceKillButton => 'KILL';

  @override
  String opsSystemKillConfirm(String name, int pid, String signal) {
    return 'Send $signal to process \"$name\" (PID $pid)?';
  }

  @override
  String opsSystemKillSent(int pid, String signal) {
    return 'Sent $signal to PID $pid';
  }

  @override
  String get opsScheduleLoading => 'Loading scheduled tasks…';

  @override
  String get opsScheduleSearchHint =>
      'Search timers, units, commands, or sources…';

  @override
  String opsScheduleSystemdCount(int count) {
    return 'Systemd ($count)';
  }

  @override
  String opsScheduleCronCount(int count) {
    return 'Cron ($count)';
  }

  @override
  String get opsScheduleSudoHint =>
      'Tip: Enable sudo above to also read root\'s crontab';

  @override
  String opsScheduleFetchFailed(String error) {
    return 'Failed to load scheduled tasks: $error';
  }

  @override
  String opsScheduleSystemdHeader(int count) {
    return 'Systemd Timers ($count)';
  }

  @override
  String get opsScheduleSystemdUnavailable =>
      'systemctl is not available on this host';

  @override
  String get opsScheduleNoTimers => 'No matching Systemd timers';

  @override
  String opsScheduleCronHeader(int count) {
    return 'Crontab Jobs ($count)';
  }

  @override
  String get opsScheduleNoCron => 'No matching Crontab jobs';

  @override
  String get opsScheduleActiveBadge => 'Active';

  @override
  String get opsScheduleInactiveBadge => 'Inactive';

  @override
  String opsScheduleActivates(String unit) {
    return 'Activates: $unit';
  }

  @override
  String get opsScheduleNextRun => 'Next';

  @override
  String get opsScheduleLastRun => 'Last';

  @override
  String get opsScheduleViewUnitLogs => 'View Logs';

  @override
  String get opsScheduleCommandCopied => 'Copied Cron command';

  @override
  String get keepAliveNotificationTitle => 'Pi Cloud Running';

  @override
  String get keepAliveNotificationIdle => 'Keeping connections active';

  @override
  String keepAliveSessionsPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count SSH sessions',
      one: '1 SSH session',
    );
    return '$_temp0';
  }

  @override
  String keepAliveTunnelsPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tunnels',
      one: '1 tunnel',
    );
    return '$_temp0';
  }

  @override
  String get keepAliveDisconnectAction => 'Disconnect All';

  @override
  String get keepAliveChannelName => 'Background Keep-Alive';

  @override
  String get keepAliveChannelDesc =>
      'Keeps background SSH sessions and port tunnels alive';

  @override
  String get settingsAdBlockTitle => 'Ad Blocker';

  @override
  String get settingsAdBlockSub =>
      'Block common ads and trackers, and hide empty ad slots';

  @override
  String get settingsAdBlockAllowlistTitle => 'Ad Blocker Allowlist';

  @override
  String settingsAdBlockAllowlistCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sites',
      one: '1 site',
    );
    return '$_temp0';
  }

  @override
  String get settingsAdBlockAllowlistEmpty =>
      'No allowlisted sites yet. Toggle per-site from the browser menu.';

  @override
  String workbenchAdBlockSitePaused(String host) {
    return 'Ad blocking paused on $host';
  }

  @override
  String workbenchAdBlockSiteResumed(String host) {
    return 'Ad blocking resumed on $host';
  }

  @override
  String get settingsBrowserUaTitle => 'Browser User-Agent';

  @override
  String get settingsBrowserUaSub =>
      'Customize the built-in browser UA for site compatibility';

  @override
  String get settingsMaxActiveTabsTitle => 'Max Keep-Alive Tabs';

  @override
  String get settingsMaxActiveTabsSubtitle =>
      'Automatically close oldest inactive tabs above this limit';

  @override
  String settingsMaxActiveTabsOption(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tabs',
      one: '1 tab',
    );
    return '$_temp0';
  }

  @override
  String get browserUaGlobalSheetTitle => 'Global Browser User-Agent';

  @override
  String get browserUaTabSheetTitle => 'Current Tab User-Agent';

  @override
  String get browserUaFollowGlobal => 'Follow Global Setting';

  @override
  String browserUaFollowGlobalDesc(String label) {
    return 'Current global: $label';
  }

  @override
  String get browserUaPresetSystem => 'System Default';

  @override
  String get browserUaPresetSystemDesc =>
      'Uses system WebView UA on mobile and Chrome on desktop';

  @override
  String get browserUaPresetChromeMobile => 'Chrome Mobile';

  @override
  String get browserUaPresetChromeMobileDesc =>
      'Standard Android Chrome UA without wv token';

  @override
  String get browserUaPresetChromeDesktop => 'Chrome Desktop';

  @override
  String get browserUaPresetChromeDesktopDesc =>
      'Standard desktop Chrome UA with desktop viewport';

  @override
  String get browserUaPresetSafariIos => 'Safari (iPhone)';

  @override
  String get browserUaPresetSafariIosDesc => 'iOS mobile Safari user agent';

  @override
  String get browserUaPresetSafariMacos => 'Safari (macOS)';

  @override
  String get browserUaPresetSafariMacosDesc =>
      'macOS desktop Safari UA with desktop viewport';

  @override
  String get browserUaPresetCustom => 'Custom';

  @override
  String get browserUaPresetCustomDesc => 'Enter any custom User-Agent string';

  @override
  String get browserUaCustomFieldLabel => 'Custom User-Agent';

  @override
  String get browserUaCustomFieldHint => 'Enter full User-Agent string…';

  @override
  String get browserUaCustomRequired => 'Enter a custom User-Agent string';

  @override
  String get browserUaFillTemplate => 'Insert Chrome Template';

  @override
  String get browserUaApplyAction => 'Apply';

  @override
  String get workbenchMenuUserAgent => 'User-Agent';

  @override
  String workbenchUaUpdated(String label) {
    return 'Tab User-Agent set to \"$label\" and reloaded';
  }

  @override
  String get workbenchUaRestoredGlobal =>
      'Tab User-Agent reset to global setting and reloaded';

  @override
  String get domainsTabTitle => 'Domains';

  @override
  String get domainsSearchHint => 'Search domain, note, registrar, or DNS…';

  @override
  String get domainsAddButton => 'Register Domain';

  @override
  String get domainsExtractButton => 'Extract';

  @override
  String get domainsEmptyTitle => 'No Domains Registered';

  @override
  String get domainsEmptySubtitle =>
      'Add domains with notes, registrar, DNS provider, and expiry date, or extract them from existing services.';

  @override
  String domainsLoadFailed(String error) {
    return 'Failed to load domains: $error';
  }

  @override
  String get domainsNoMatch => 'No matching domains';

  @override
  String domainsCountHeader(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count domains registered',
      one: '1 domain registered',
    );
    return '$_temp0';
  }

  @override
  String domainsCopied(String domain) {
    return 'Copied domain $domain';
  }

  @override
  String get domainsRegistrarLabel => 'Registrar';

  @override
  String get domainsDnsProviderLabel => 'DNS';

  @override
  String get domainsExpiresLabel => 'Expires';

  @override
  String get domainsExpired => 'Expired';

  @override
  String get domainsExpiryToday => 'Expires today';

  @override
  String domainsDaysRemaining(int days) {
    return '${days}d left';
  }

  @override
  String get domainsMenuEdit => 'Edit domain';

  @override
  String get domainsMenuRefreshRdap => 'Refresh info';

  @override
  String get domainsMenuCopy => 'Copy domain';

  @override
  String get domainsMenuDelete => 'Delete domain';

  @override
  String get domainsDeleteTitle => 'Delete Domain';

  @override
  String domainsDeleteContent(String domain) {
    return 'Remove \"$domain\" from your domain list?';
  }

  @override
  String domainsRdapRefreshed(String domain) {
    return 'Updated registration info for $domain';
  }

  @override
  String get domainsRdapRefreshNoData =>
      'Query succeeded, but no registrar, NS, or expiry fields were returned';

  @override
  String domainsRdapRefreshFailed(String domain, String error) {
    return 'Failed to query $domain: $error';
  }

  @override
  String get domainsRefreshAllTooltip => 'Refresh All';

  @override
  String domainsRefreshAllSuccess(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Updated info for all $count domains',
      one: 'Updated info for 1 domain',
    );
    return '$_temp0';
  }

  @override
  String domainsRefreshAllPartial(int succeeded, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      succeeded,
      locale: localeName,
      other: '$succeeded domains',
      one: '1 domain',
    );
    return 'Updated $_temp0, $failed failed';
  }

  @override
  String domainsRefreshAllFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Failed to update all $count domains',
      one: 'Failed to update 1 domain',
    );
    return '$_temp0';
  }

  @override
  String get domainsDuplicateExists => 'This domain is already registered';

  @override
  String get domainEditorCreateTitle => 'Register Domain';

  @override
  String get domainEditorEditTitle => 'Edit Domain';

  @override
  String get domainEditorDomainLabel => 'Domain';

  @override
  String get domainEditorDomainHint => 'e.g. example.com';

  @override
  String get domainEditorDomainRequired => 'Enter a domain name';

  @override
  String get domainEditorDomainInvalid =>
      'Enter a valid domain name (IP addresses are not allowed)';

  @override
  String get domainEditorLookupButton => 'Lookup';

  @override
  String get domainEditorLookupFillButton => 'Lookup & Fill';

  @override
  String get domainEditorLookupFilling => 'Looking up…';

  @override
  String get domainEditorLookupFilled =>
      'Auto-filled available fields from RDAP';

  @override
  String domainEditorLookupFailed(String error) {
    return 'Lookup failed: $error';
  }

  @override
  String get domainEditorNoteHint =>
      'e.g. Main site, mail domain, reverse proxy';

  @override
  String get domainEditorRegistrarLabel => 'Registrar (optional)';

  @override
  String get domainEditorRegistrarHint => 'e.g. Cloudflare, Porkbun';

  @override
  String get domainEditorDnsProviderLabel => 'DNS Provider (optional)';

  @override
  String get domainEditorDnsProviderHint => 'e.g. Cloudflare, DNSPod';

  @override
  String get domainEditorExpiresLabel => 'Expiry Date (optional)';

  @override
  String get domainEditorExpiresUnset => 'Not set, tap to choose date';

  @override
  String get domainEditorClearDateTooltip => 'Clear expiry date';

  @override
  String get domainEditorSaveButton => 'Save Domain';

  @override
  String get domainsExtractSheetTitle =>
      'Extract Domains from Services & Hosts';

  @override
  String get domainsExtractSheetSubtitle =>
      'IP addresses and already registered domains are hidden. Select apex domains to register:';

  @override
  String get domainsExtractEmpty =>
      'No new domains to extract (all hosts are IPs or already registered)';

  @override
  String domainsExtractConfirmButton(int count) {
    return 'Register Selected ($count)';
  }

  @override
  String domainsExtractSuccess(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count domains',
      one: '1 domain',
    );
    return 'Registered $_temp0';
  }

  @override
  String get toolsRegisteredDomainsGroup => 'Registered Domains';

  @override
  String get toolsPickTargetEmpty =>
      'No saved targets yet. Register domains, add SSH hosts, or configure services first.';

  @override
  String get toolsTargetKindAll => 'All';

  @override
  String get toolsTargetKindDomain => 'Domain';

  @override
  String get toolsTargetKindIp => 'IP';

  @override
  String get toolsTargetKindUrl => 'URL';

  @override
  String toolsPickTargetEmptyFiltered(String scope) {
    return 'No saved targets match \"$scope\"';
  }

  @override
  String profileSummaryDomains(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count domains',
      one: '1 domain',
    );
    return '$_temp0';
  }

  @override
  String profileInvalidDomainEntry(String domain) {
    return 'Invalid domain entry in profile: $domain';
  }

  @override
  String profileSummaryCustomTools(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count custom tools',
      one: '1 custom tool',
    );
    return '$_temp0';
  }

  @override
  String get profileSummaryToolsSynced => 'Tools config synced';

  @override
  String get toolsManageTooltip => 'Manage Tools';

  @override
  String get toolsAddCustomTooltip => 'Add Custom Tool';

  @override
  String get toolsManageSheetTitle => 'Manage Tools';

  @override
  String get toolsManageHint =>
      'Built-in tools can be hidden but not deleted; long-press cards to drag and reorder.';

  @override
  String get toolsResetDefaultsButton => 'Reset Defaults';

  @override
  String get toolsResetDone => 'Built-in tool order and visibility restored';

  @override
  String get toolsBadgeBuiltIn => 'Built-in';

  @override
  String get toolsBadgeCustom => 'Custom';

  @override
  String get toolsSectionAllDisabled => 'All tools in this section are hidden';

  @override
  String get toolsCustomAddTitle => 'Add Custom Tool';

  @override
  String get toolsCustomEditTitle => 'Edit Custom Tool';

  @override
  String get toolsCustomNameLabel => 'Tool Name';

  @override
  String get toolsCustomNameHint => 'e.g. SSL Labs / Speedtest';

  @override
  String get toolsCustomNameRequired => 'Enter tool name';

  @override
  String get toolsCustomUrlLabel => 'Homepage URL';

  @override
  String get toolsCustomDescLabel => 'Short Description (optional)';

  @override
  String get toolsCustomDescHint => 'e.g. TLS grading, global speed check';

  @override
  String get toolsCustomTemplateLabel => 'Target URL Template (optional)';

  @override
  String get toolsCustomTemplateHint => 'https://example.com/?host={{host}}';

  @override
  String get toolsCustomTemplateHelper =>
      'Supports {{host}} and {{port}} placeholders to enable quick target picking in the browser bar';

  @override
  String get toolsCustomTargetKindLabel => 'Target Picker Filter';

  @override
  String get toolsCustomTargetKindAll => 'All (Domain / IP / URL)';

  @override
  String get toolsCustomTargetKindIpAndDomain => 'IP & Domain only';

  @override
  String get toolsCustomTargetKindDomainOnly => 'Domain only';

  @override
  String get toolsCustomTargetKindIpOnly => 'IP only';

  @override
  String get toolsCustomTargetKindUrlOnly => 'URL only';

  @override
  String get toolsCustomDeleteTitle => 'Delete Custom Tool';

  @override
  String toolsCustomDeleteContent(String name) {
    return 'Remove custom tool \"$name\"?';
  }

  @override
  String get domainsSearchTooltip => 'Search Domains';

  @override
  String get toolsSearchTooltip => 'Search Tools';

  @override
  String get toolsSearchHint => 'Search tool name, description, or URL…';

  @override
  String get toolsNoMatch => 'No matching tools';

  @override
  String profileSummaryWolDevices(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count WoL devices',
      one: '1 WoL device',
    );
    return '$_temp0';
  }

  @override
  String get toolsTabWol => 'Wake-on-LAN';

  @override
  String get toolsCardWolDesc => 'Local magic packets & SSH relay wake';

  @override
  String get toolsWolAddDeviceTitle => 'Add Wake Device';

  @override
  String get toolsWolEditDeviceTitle => 'Edit Wake Device';

  @override
  String get toolsWolDeviceDetailTitle => 'Device Details';

  @override
  String get toolsWolPrefillFromSsh => 'Fill from SSH Host';

  @override
  String get toolsWolPrefillFromSshTitle =>
      'Pick an SSH host to prefill name & probe address';

  @override
  String get toolsWolModeLocal => 'Local LAN';

  @override
  String get toolsWolModeSshRelay => 'SSH Relay';

  @override
  String get toolsWolDeviceNameLabel => 'Device Name';

  @override
  String get toolsWolDeviceNameHint => 'e.g. Workstation / Home Server';

  @override
  String get toolsWolDeviceNameRequired => 'Enter device name';

  @override
  String get toolsWolMacLabel => 'MAC Address';

  @override
  String get toolsWolMacHelper =>
      'Supports colon, hyphen, dot, or raw hex formats';

  @override
  String get toolsWolInvalidMac => 'Enter a valid 12-hex-digit MAC address';

  @override
  String get toolsWolBroadcastLabel => 'Broadcast Address / Host';

  @override
  String get toolsWolPortLabel => 'UDP Port';

  @override
  String get toolsWolInvalidPort => 'Port must be between 1 and 65535';

  @override
  String toolsWolPacketCountLabel(int count) {
    return 'Magic packet burst: ${count}x';
  }

  @override
  String get toolsWolSecureOnLabel => 'SecureON Password (optional)';

  @override
  String get toolsWolSecureOnHint =>
      '4-byte IPv4 or 6-byte hex, stored only in local secure storage';

  @override
  String get toolsWolSecureOnSavedHint =>
      'Saved in local secure storage; leave blank to keep';

  @override
  String get toolsWolSecureOnClearCheckbox => 'Clear saved SecureON password';

  @override
  String get toolsWolInvalidSecureOn =>
      'SecureON must be 4 bytes (IPv4 / 8 hex) or 6 bytes (12 hex)';

  @override
  String get toolsWolNoSshHostsHint =>
      'No SSH hosts configured yet. Add an SSH host in the Terminal tab that can reach the target LAN.';

  @override
  String get toolsWolRelayHostLabel => 'Relay SSH Host';

  @override
  String get toolsWolRelayHostRequired => 'Select an SSH relay host';

  @override
  String get toolsWolRelayHostMissing =>
      'SSH relay host not found. Edit this device to select another.';

  @override
  String get toolsWolRelayAutoTool => 'Auto Tool';

  @override
  String get toolsWolRelayCustomCmd => 'Custom Command';

  @override
  String get toolsWolRelayInterfaceLabel => 'Outbound Interface (optional)';

  @override
  String get toolsWolInvalidInterface =>
      'Interface must start with a letter or digit (max 15 chars: A-Z, 0-9, _ . : @ -)';

  @override
  String get toolsWolRelayAutoHelper =>
      'Tries etherwake, wakeonlan, then python3 broadcast on the remote host';

  @override
  String get toolsWolCustomCommandLabel => 'Remote Wake Command or Script';

  @override
  String get toolsWolCustomCommandHint =>
      'e.g. /opt/scripts/wake-pc.sh or etherwake -b -i br-lan {{mac}}';

  @override
  String get toolsWolCustomCommandHelper =>
      'Supports {{mac}}, {{iface}}, {{broadcast}}, and {{port}} placeholders';

  @override
  String get toolsWolCustomCommandRequired =>
      'Enter a remote wake command or script path';

  @override
  String get toolsWolProbeSectionTitle => 'Online Probe (optional)';

  @override
  String get toolsWolProbeHostLabel => 'Probe Host IP / Domain';

  @override
  String get toolsWolProbeHostRequired =>
      'Enter a probe host when probe port is set';

  @override
  String get toolsWolProbePortLabel => 'Probe TCP Port';

  @override
  String get toolsWolProbeRelayHostLabel => 'Probe Relay Host (optional)';

  @override
  String get toolsWolProbeRelayHostHelper =>
      'Defaults to the wake mode; pick another SSH host if probing requires a different route';

  @override
  String get toolsWolProbeRelayHostFollowWake => 'Follow wake mode (default)';

  @override
  String get toolsWolProbeRelayHostMissing =>
      'Probe relay host not found. Edit this device to select another.';

  @override
  String get toolsWolNoteLabel => 'Note (optional)';

  @override
  String get toolsWolNoteHint => 'e.g. BIOS Wake on PCI-E enabled';

  @override
  String get toolsWolQuickSendTitle => 'Quick Wake';

  @override
  String get toolsWolQuickSaveAction => 'Save Device';

  @override
  String get toolsWolWakeAction => 'Wake';

  @override
  String toolsWolSavedDevicesSection(int count) {
    return 'Saved Devices ($count)';
  }

  @override
  String get toolsWolEmptyTitle => 'No wake devices saved';

  @override
  String get toolsWolEmptySubtitle =>
      'Add devices for one-tap wake and status checks, or use Quick Wake to send a one-off packet.';

  @override
  String get toolsWolDeleteTitle => 'Delete Wake Device';

  @override
  String toolsWolDeleteConfirm(String name) {
    return 'Delete wake device \"$name\"? Any saved SecureON password in local secure storage will also be removed.';
  }

  @override
  String get toolsWolCopyMac => 'Copy MAC address';

  @override
  String get toolsWolSendingLocal => 'Sending magic packet…';

  @override
  String toolsWolSendingViaSsh(String host) {
    return 'Running wake via $host…';
  }

  @override
  String toolsWolSentLocalSummary(int count, int bytes, String target) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count magic packets',
      one: '1 magic packet',
    );
    return 'Sent $_temp0 ($bytes bytes) to $target';
  }

  @override
  String toolsWolSentSshSummary(String host) {
    return 'Wake command completed via $host';
  }

  @override
  String toolsWolStatusProbing(int attempt, int seconds) {
    return 'Probing #$attempt (${seconds}s)';
  }

  @override
  String get toolsWolStatusOnline => 'Online';

  @override
  String get toolsWolProbeStatusAction => 'Check status';

  @override
  String get toolsWolProbeAllAction => 'Check All';

  @override
  String get toolsWolEditConfigAction => 'Edit device';

  @override
  String get toolsWolDeleteDeviceAction => 'Delete device';

  @override
  String get toolsWolShowOutput => 'View Output';

  @override
  String get toolsWolHideOutput => 'Hide Output';

  @override
  String get toolsWolDismissFeedback => 'Dismiss';

  @override
  String get toolsWolProbeChipTooltip => 'Tap to check online status';

  @override
  String toolsWolProbingLocal(String target) {
    return 'Checking $target…';
  }

  @override
  String toolsWolProbingViaSsh(String host, String target) {
    return 'Checking $target via $host…';
  }

  @override
  String toolsWolProbeCheckOnline(int latencyMs) {
    return 'Port online ($latencyMs ms)';
  }

  @override
  String toolsWolProbeCheckOffline(String target) {
    return 'Port unreachable ($target)';
  }

  @override
  String get toolsWolProbeStopped => 'Probe stopped';

  @override
  String toolsWolProbeOnline(int seconds) {
    return 'Port online (${seconds}s)';
  }

  @override
  String toolsWolProbeOnlineWithLatency(int seconds, int latencyMs) {
    return 'Port online (${seconds}s, $latencyMs ms)';
  }

  @override
  String toolsWolProbeTimeout(int seconds) {
    return 'No response after ${seconds}s. The device may still be booting, or the port is closed.';
  }

  @override
  String get toolsWolLastWokenJustNow => 'just now';

  @override
  String toolsWolLastWokenMinutesAgo(int minutes) {
    return '${minutes}m ago';
  }

  @override
  String toolsWolLastWokenLabel(String time) {
    return 'Last woken: $time';
  }

  @override
  String get toolsWolNetworkNoLanHint =>
      'Not connected to a local network. Local wake may not reach LAN hosts; use SSH Relay instead.';

  @override
  String toolsWolNetworkVpnHint(String broadcast) {
    return 'VPN active: local wake uses $broadcast; use SSH Relay remotely';
  }

  @override
  String toolsWolNetworkLanReady(String iface, String broadcast) {
    return 'LAN ready: $iface, suggested broadcast $broadcast';
  }

  @override
  String get toolsWolTroubleshootTitle => 'Wake-on-LAN Troubleshooting Tips';

  @override
  String get toolsWolTroubleshootBody =>
      '1. BIOS/UEFI: Enable Power On By PCI-E / LAN and disable ErP / Deep Sleep.\n2. OS & NIC: Enable Wake on Magic Packet and Shutdown Wake-On-LAN; disable Fast Startup on Windows.\n3. Network: Local mode requires this device and the target to be on the same LAN; use SSH Relay for remote or cross-subnet wake.';

  @override
  String get sshJumpChainCycleError =>
      'ProxyJump chain contains a cycle; check ProxyJump configuration';

  @override
  String sshJumpChainTooDeepError(int maxHops) {
    String _temp0 = intl.Intl.pluralLogic(
      maxHops,
      locale: localeName,
      other: '$maxHops hops',
      one: '1 hop',
    );
    return 'ProxyJump chain exceeds maximum depth ($_temp0)';
  }

  @override
  String get sshJumpHostMissingError =>
      'ProxyJump host is missing. Edit this host to choose another.';

  @override
  String terminalReusingJumpHostLine(String host) {
    return 'Reusing active ProxyJump host: $host';
  }

  @override
  String terminalConnectingJumpHostLine(String host, String endpoint) {
    return 'Connecting to ProxyJump host $host ($endpoint)…';
  }

  @override
  String terminalForwardingTargetLine(String host, int port) {
    return 'Forwarding via ProxyJump to $host:$port…';
  }

  @override
  String get sshHostJumpHostLabel => 'ProxyJump (optional)';

  @override
  String get sshHostJumpHostHelper =>
      'Tunnel through an upstream SSH host to reach private LANs or reverse tunnels (up to 3 hops)';

  @override
  String get sshHostJumpHostDirect => 'None (Direct Connection)';

  @override
  String sshHostJumpHostBadge(String name) {
    return 'ProxyJump: $name';
  }

  @override
  String get sshHostJumpHostMissingBadge =>
      'ProxyJump host missing; reconfigure';

  @override
  String terminalDeleteJumpHostContent(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count hosts use it as a ProxyJump and will switch to direct connection.',
      one:
          '1 host uses it as a ProxyJump and will switch to direct connection.',
    );
    return 'Delete \"$name\"? $_temp0 Saved credentials for \"$name\" will also be removed.';
  }
}
