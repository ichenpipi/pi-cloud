# iOS 移植指南

[English](ios-porting-guide.md) | 简体中文

Pi Cloud 当前仅包含 Android 原生宿主工程（`android/`）。应用绝大部分业务逻辑采用纯 Dart 或跨平台 Flutter 插件实现（`flutter_riverpod`、`dartssh2`、`xterm3`、`flutter_inappwebview`、`flutter_secure_storage`、`local_auth`、`quick_actions`、`share_plus`、`path_provider`、`url_launcher`），开发者或 AI 编程助手可按本文档补建 `ios/` 目录并实现原生通道，完成 iOS 端移植。

## 范围与可行性概览

- **补建 `ios/` 后即可运行的通用模块**：服务目录与 HTTP/TLS 探测、域名登记与 RDAP/WHOIS 查询、SSH 终端与跳板穿透、SFTP 目录浏览与文本编辑、免服务端组件 Docker/Systemd/定时任务/系统排查、Beszel 实时监控、TCPing/DNS/TLS/在线诊断工具、Keychain 安全存储（`flutter_secure_storage`）及面容/触控 ID（`local_auth`）。
- **必须补齐的 iOS 原生实现（P0）**：`document_picker`（配置导入导出、私钥选择、SFTP 上传与下载保存）与 `profile_crypto`（带口令加密的配置包加解密）。
- **建议补齐的 iOS 适配项（P1）**：`privacy`（多任务切换模糊遮罩）、`network_info`（可选网关与 DNS 上报）、放开 `quick_actions` 平台判断，以及 `WKWebView` 的 Cookie 与下载回归验证。
- **受 iOS 平台限制的能力（P2）**：无限后台 SSH 前台保活通知（`keepalive`）、Android 11+ TLHC WebView 输入法动画避让（`ime_insets`）以及低 TTL 上级网关 `ping` 子进程探测（`LanScannerService.discoverUpstreamGateways`）。

## 1. 初始化 iOS 工程

在安装好 Xcode、CocoaPods 与 Flutter `3.50.2+` 的 macOS 环境中执行：

```bash
flutter create --platforms=ios --org com.ichenpipi --project-name pi_cloud_app .
flutter pub get
```

建议在 `ios/Podfile` 与 Xcode（`ios/Runner.xcodeproj`）中按以下基线配置：

- **最低部署版本**：`iOS 15.0`（与当前 `flutter_inappwebview`、`CryptoKit` 及 Swift 并发特性兼容）。
- **Bundle Identifier**：若用于衍生版本，请替换为独立的反向域名标识（例如 `com.example.picloud`）。
- **应用图标**：从 [assets/branding/pi_cloud_icon.svg](../assets/branding/pi_cloud_icon.svg) 导出无透明通道的 `1024 × 1024` PNG 资产（符合 App Store 要求），写入 `ios/Runner/Assets.xcassets/AppIcon.appiconset/`。

## 2. 必需的 `Info.plist` 配置项

在 `ios/Runner/Info.plist` 中补充以下键值：

| 配置键 | 用途说明 |
| :--- | :--- |
| `NSFaceIDUsageDescription` | `local_auth` 生物识别应用锁与导出敏感凭据二次验证必需说明 |
| `NSLocalNetworkUsageDescription` | iOS 14+ 局域网拓扑扫描、Wake-on-LAN UDP 广播及局域网 HTTP/SSH 访问必需权限（iOS 14+ 真机发送 UDP 广播包通常还需向 Apple 申请 `com.apple.developer.networking.multicast` entitlement） |
| `NSAppTransportSecurity` | 将 `NSAllowsLocalNetworking` 设为 `true`，以支持局域网管理面板与 `http://127.0.0.1:<port>/` SSH 隧道；仅当需要访问非局域网或任意明文 HTTP 目标时才将 `NSAllowsArbitraryLoads` 设为 `true` |
| `UIFileSharingEnabled` 与 `LSSupportsOpeningDocumentsInPlace` | 均设为 `true`，使保存到 `<应用沙盒>/Documents/PiCloud/` 的导出与下载文件直接显示在 iOS 的“文件”应用中 |

## 3. 原生 MethodChannel 协议清单

全部 6 条通道均以 `com.ichenpipi.picloud/` 为前缀（若衍生版本修改了通道前缀，须同步更新 Dart 与 Swift 两侧）。

### P0：`com.ichenpipi.picloud/document_picker`

- **Dart 封装**：[lib/core/platform/document_picker_channel.dart](../lib/core/platform/document_picker_channel.dart)
- **Android 参考实现**：[MainActivity.kt](../android/app/src/main/kotlin/com/ichenpipi/picloud/MainActivity.kt)
- **Dart 守卫调整**：将 `document_picker_channel.dart` 中的 5 处 `if (!Platform.isAndroid)` 提前返回放宽为 `if (!Platform.isAndroid && !Platform.isIOS)`。

| 方法名 | 参数 | 返回值 | iOS 实现要点 |
| :--- | :--- | :--- | :--- |
| `pickJsonFile` | 无 | `String?`（UTF-8 文本；取消返回 `null`） | 弹出 `UIDocumentPickerViewController`（`[.json, .plainText]`），读取前调用 `startAccessingSecurityScopedResource()` |
| `pickTextFile` | 无 | `String?`（UTF-8 文本；取消返回 `null`） | 弹出 `UIDocumentPickerViewController`（`[.item]`，兼容无扩展名的 SSH 私钥文件），按 UTF-8 读取 |
| `pickFileToCache` | 无 | `Map<String, Any>?`：`{ "path": String, "name": String, "size": Int }`（取消返回 `null`） | 流式拷贝选中文件至 `<Caches>/sftp_uploads/<timestamp>_<sanitizedName>` 供 SFTP 流式上传；启动时清理超过 24 小时的过期缓存 |
| `saveTextToDownloads` | `fileName: String`、`content: String`、`mimeType: String` | `Map<String, String>?`：`{ "displayName", "relativePath", "uri", "mimeType" }` | 原子写入 `<Documents>/PiCloud/<dedupedName>`，返回 `relativePath: "PiCloud/<dedupedName>"` 与 `uri: fileURL.absoluteString` |
| `saveFileToDownloads` | `sourcePath: String`、`fileName: String`、`mimeType: String` | `Map<String, String>?`：`{ "displayName", "relativePath", "uri", "mimeType" }` | 从 `sourcePath` 流式拷贝至 `<Documents>/PiCloud/<dedupedName>`，避免整文件读入内存 |
| `shareContentUri` | `uri: String`、`mimeType: String`、`text: String?` | `null` | 解析 `URL(string: uri)` 本地文件地址并唤起 `UIActivityViewController`（iPad 需配置 `popoverPresentationController` 锚点） |

### P0：`com.ichenpipi.picloud/profile_crypto`

- **Dart 封装**：[lib/core/platform/profile_crypto_channel.dart](../lib/core/platform/profile_crypto_channel.dart)（无 `Platform.isAndroid` 限制，在 `AppDelegate.swift` 注册该通道即可立即生效）
- **Android 参考实现**：[MainActivity.kt](../android/app/src/main/kotlin/com/ichenpipi/picloud/MainActivity.kt) 中的 `handleEncryptProfileJson`、`handleDecryptProfileJson` 与 `derivePbkdf2Sha256Key`
- **跨平台密文格式约定（必须与 Android 逐字节一致）**：
  - **密钥派生（KDF）**：通过 `CommonCrypto`（`CCKeyDerivationPBKDF` + `kCCPRFHmacAlgSHA256`）执行 `PBKDF2-HMAC-SHA256`，以 UTF-8 `passphrase` 与 16 字节随机 `salt` 派生 32 字节密钥（`iterations >= 10000`，默认 `120000`）。
  - **对称加密**：通过 `CryptoKit`（`AES.GCM.seal` / `AES.GCM.open`）执行 `AES-256-GCM`，使用 12 字节随机 `iv`（`AES.GCM.Nonce`）与 16 字节（128 位）认证标签。
  - **密文字节布局**：Java `AES/GCM/NoPadding` 会将 16 字节认证标签追加在密文末尾。iOS 加密时**必须**将 `sealedBox.ciphertext + sealedBox.tag` 合并做 Base64 编码输出到 `ciphertext`；解密时**必须**先校验 Base64 解码后的字节长度不少于 16 字节（不足时返回 `INVALID_PASSPHRASE`），再将末尾 16 字节拆回 `tag`（构造 `AES.GCM.SealedBox(nonce:ciphertext:tag:)`）。

| 方法名 | 参数 | 返回值与错误码约定 |
| :--- | :--- | :--- |
| `encryptJson` | `plaintext: String`、`passphrase: String`、`iterations: Int` | 在后台队列返回 `{ "encrypted": true, "kdf": "PBKDF2-HMAC-SHA256", "iterations": Int, "cipher": "AES-256-GCM", "salt": Base64, "iv": Base64, "ciphertext": Base64 }`；参数非法时返回 `FlutterError(code: "INVALID_ARGS", ...)` |
| `decryptJson` | `passphrase: String`、`iterations: Int`、`salt: String`、`iv: String`、`ciphertext: String` | 在后台队列返回解密后的 UTF-8 `String`；GCM 标签校验失败、Base64 格式异常或参数缺失时**必须**返回 `FlutterError(code: "INVALID_PASSPHRASE", ...)`，以便 Dart 层正确映射为 `ProfilePassphraseInvalidException` |

### P1：`com.ichenpipi.picloud/privacy`

- **Dart 封装**：[lib/core/platform/privacy_channel.dart](../lib/core/platform/privacy_channel.dart)（将 `if (!Platform.isAndroid)` 放宽为 `if (!Platform.isAndroid && !Platform.isIOS)`）。
- **方法**：`setSecureWindow`（`enabled: Bool`）→ `null`。
- **iOS 实现要点**：iOS 无等价于 Android `FLAG_SECURE` 的系统级防截屏标志。可在 `AppDelegate` 缓存开关状态，在 `applicationWillResignActive` 时覆盖全屏 `UIVisualEffectView` 模糊遮罩，在 `applicationDidBecomeActive` 时移除，以实现多任务切换隐私保护。

### P1：`com.ichenpipi.picloud/network_info`

- **Dart 封装**：[lib/core/platform/network_info_channel.dart](../lib/core/platform/network_info_channel.dart)（实现后同步放宽 `if (!Platform.isAndroid)`；未实现时返回空映射不会影响应用运行）。
- **方法**：`getLinkDetails`（无参数）→ 以网卡名为键的映射 `Map<String, Map<String, Any?>>`（如 `en0`、`utun0`），每项包含：
  - `interfaceName: String`
  - `ipv4Gateway: String?`
  - `ipv6Gateway: String?`
  - `dnsServers: [String]`
  - `isActiveDefault: Bool`
- **iOS 实现要点**：可选。在 iOS 上读取默认网关与 DNS 需借助 BSD 路由套接字与 `<resolv.h>`（`res_ninit`）；即使不实现，`LanScannerService` 仍可通过 Dart `NetworkInterface.list` 枚举活跃网卡并执行局域网 `/24` 端口扫描（无系统默认网关/DNS 信息与上游多跳路由发现）。

### P1：桌面长按快捷方式（`quick_actions`）

- **Dart 位置**：[lib/app/home_shell.dart](../lib/app/home_shell.dart) 与 [lib/features/services/catalog_controller.dart](../lib/features/services/catalog_controller.dart)。
- **调整说明**：将快捷方式注册与回调的 `if (!Platform.isAndroid)` 放宽为 `if (!Platform.isAndroid && !Platform.isIOS)`（在 `home_shell.dart` 中建议将 `KeepAliveChannel.registerDisconnectAllHandler` 保留在 `if (Platform.isAndroid)` 内以保持职责清晰），并核对快捷方式图标名称符合 `quick_actions` 在 iOS 下的资源或 SF Symbol 约定。

### P2：受平台限制的通道（无需在 iOS 复刻原生代码）

- **`com.ichenpipi.picloud/keepalive`**（[keepalive_channel.dart](../lib/core/platform/keepalive_channel.dart)）：iOS 不允许通用 SSH 客户端通过常驻通知无限后台保活，保持现有的 `!Platform.isAndroid` 空操作即可，可选在 [lib/features/settings/settings_page.dart](../lib/features/settings/settings_page.dart) 中对非 Android 平台隐藏后台保活开关。
- **`com.ichenpipi.picloud/ime_insets`**（[ime_insets_channel.dart](../lib/core/platform/ime_insets_channel.dart)）：仅用于解决 Android 11+ TLHC WebView 键盘动画问题；iOS 下 `supportsNativeAnimation` 默认保持 `false`，`WorkbenchPage` 会自动回退为标准 `MediaQuery.viewInsetsOf(context).bottom`。
- **上级网关 `ping` 子进程探测**（[lan_scanner_service.dart](../lib/features/tools/services/lan_scanner_service.dart)）：`LanScannerService.discoverUpstreamGateways` 依赖调用系统 `ping` 子进程，已由 `if (!Platform.isAndroid && !Platform.isLinux)` 隔离，在 iOS 上会安全跳过并返回空列表。

## 4. `WKWebView` 重点核验清单

`flutter_inappwebview` 在 iOS 上底层使用 `WKWebView`，移植后需在 iOS 真机重点核查以下 4 项：

1. **Cookie 共享（`AuthRepository` 与 Beszel 监控）**：确认 `CookieManager.instance().setCookie(...)` 与 `getCookies(...)` 能在 `WKHTTPCookieStore`、`InAppWebView` 与 Dart `HttpClient` 之间稳定同步 `authelia_session` 会话 Cookie。
2. **多标签保活**：确认切换标签或收起悬浮工作台时 `InAppWebViewKeepAlive` 能保留页面 DOM 与滚动位置，并检查 `controller.pause()` / `resume()` 在 iOS 上的实际行为（部分仅限 Android 的生命周期调用在 iOS 上可能为空操作）。
3. **文件下载与上传**：确认 `onDownloadStartRequest` 能通过 `DocumentPickerChannel.saveFileToDownloads` 保存至 `Documents/PiCloud/`，且网页 `<input type="file">` 能正常唤起 iOS 文件选择器。
4. **软键盘避让与安全区**：核查 `WorkbenchPage` 底部工具栏与 iOS 底部指示条及软键盘（`viewInsets.bottom`）的贴合表现。

## 5. 推荐实施顺序与验收清单（面向开发者与 AI 助手）

建议按以下顺序分步推进并逐项实机核验：

1. 在 macOS 上执行 `flutter create --platforms=ios` 生成宿主工程，设定最低部署版本 `iOS 15.0`，补齐 `Info.plist` 权限键，并由 `assets/branding/pi_cloud_icon.svg` 生成 `AppIcon.appiconset`。
2. 在 `ios/Runner/` 实现 `com.ichenpipi.picloud/profile_crypto`（`CommonCrypto` + `CryptoKit`），并用 Android 端导出的加密配置包测试双向加解密互通。
3. 在 `ios/Runner/` 实现 `com.ichenpipi.picloud/document_picker`（`UIDocumentPickerViewController`、`<Documents>/PiCloud/`、`UIActivityViewController`），并放宽 `lib/core/platform/document_picker_channel.dart` 中的 5 处 `!Platform.isAndroid` 判断。
4. 实现 `com.ichenpipi.picloud/privacy` 多任务切后台模糊遮罩；按需放宽 `quick_actions` 并在 `settings_page.dart` 对非 Android 平台隐藏后台保活开关。
5. 执行 `flutter analyze`、`flutter test` 与 `flutter build ios --no-codesign`（或真机签名构建），并在 iOS 真机核验以下核心流程：
   - 导入与导出 [docs/example-profile.json](example-profile.json)（覆盖明文与口令加密凭据导出）；
   - 通过文件选择器导入 OpenSSH 私钥并建立 SSH 连接、浏览 SFTP 目录并完成上传与下载保存；
   - 在工作台完成 Authelia 门户登录、打开受保护的 Web 服务，并验证 Beszel 实时流刷新；
   - 授予本地网络权限后运行局域网拓扑扫描与远程唤醒（Wake-on-LAN）。
