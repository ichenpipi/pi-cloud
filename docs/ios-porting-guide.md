# iOS Porting Guide

English | [简体中文](ios-porting-guide.zh-CN.md)

Pi Cloud currently ships with an Android host (`android/`) only. Because most application logic is pure Dart or uses cross-platform Flutter plugins (`flutter_riverpod`, `dartssh2`, `xterm3`, `flutter_inappwebview`, `flutter_secure_storage`, `local_auth`, `quick_actions`, `share_plus`, `path_provider`, `url_launcher`), contributors or AI coding agents can port Pi Cloud to iOS by scaffolding `ios/` and implementing the native contracts documented below.

## Scope and Feasibility Summary

- **Works out of the box once `ios/` is generated**: Service catalog and HTTP/TLS probing, domain registry and RDAP/WHOIS lookup, SSH terminal and ProxyJump chaining, SFTP browsing and text editing, agentless Docker/Systemd/Cron/System panels, Beszel monitoring, TCPing/DNS/TLS/online diagnostic tools, Keychain storage (`flutter_secure_storage`), and Face ID/Touch ID (`local_auth`).
- **Requires iOS native implementation (P0)**: `document_picker` (file import/export, SSH key picking, SFTP upload/download saving) and `profile_crypto` (passphrase-encrypted profile backup/restore).
- **Recommended iOS adaptation (P1)**: `privacy` (app switcher blur/cover overlay), `network_info` (optional gateway/DNS reporting), `quick_actions` platform guards, and `WKWebView` cookie/download verification.
- **Platform-limited on iOS (P2)**: Indefinite background SSH keep-alive (`keepalive`), Android 11+ TLHC IME workaround (`ime_insets`), and low-TTL upstream gateway `ping` subprocess probes (`LanScannerService.discoverUpstreamGateways`).

## 1. Bootstrap the iOS Project

Run on macOS with Xcode, CocoaPods, and Flutter `3.50.2+` installed:

```bash
flutter create --platforms=ios --org com.ichenpipi --project-name pi_cloud_app .
flutter pub get
```

Recommended baseline settings in `ios/Podfile` and Xcode (`ios/Runner.xcodeproj`):

- **Minimum deployment target**: `iOS 15.0` (aligns with modern `flutter_inappwebview`, `CryptoKit`, and Swift concurrency).
- **Bundle Identifier**: Use your own reverse-DNS identifier for forks (for example, `com.example.picloud`).
- **App Icons**: Render `1024 x 1024` opaque PNG assets (no alpha channel, required by App Store) from [assets/branding/pi_cloud_icon.svg](../assets/branding/pi_cloud_icon.svg) into `ios/Runner/Assets.xcassets/AppIcon.appiconset/`.

## 2. Required `Info.plist` Keys

Add the following entries to `ios/Runner/Info.plist`:

| Key | Purpose |
| :--- | :--- |
| `NSFaceIDUsageDescription` | Required by `local_auth` for biometric app lock and encrypted profile export confirmation |
| `NSLocalNetworkUsageDescription` | Required on iOS 14+ for LAN topology scanning, Wake-on-LAN UDP broadcast, and local HTTP/SSH access (sending UDP broadcast packets on iOS 14+ devices typically also requires the `com.apple.developer.networking.multicast` entitlement from Apple) |
| `NSAppTransportSecurity` | Set `NSAllowsLocalNetworking` to `true` for LAN dashboards and `http://127.0.0.1:<port>/` SSH tunnels; set `NSAllowsArbitraryLoads` to `true` only if you need arbitrary cleartext HTTP targets |
| `UIFileSharingEnabled` and `LSSupportsOpeningDocumentsInPlace` | Set both to `true` so files saved under `<App Sandbox>/Documents/PiCloud/` appear in the iOS **Files** app |

## 3. Native MethodChannel Contracts

All 6 MethodChannels use the `com.ichenpipi.picloud/` prefix (update both Dart and Swift if your fork renames the prefix).

### P0: `com.ichenpipi.picloud/document_picker`

- **Dart wrapper**: [lib/core/platform/document_picker_channel.dart](../lib/core/platform/document_picker_channel.dart)
- **Android reference**: [MainActivity.kt](../android/app/src/main/kotlin/com/ichenpipi/picloud/MainActivity.kt)
- **Dart guard update**: Change the 5 `if (!Platform.isAndroid)` early returns in `document_picker_channel.dart` to `if (!Platform.isAndroid && !Platform.isIOS)`.

| Method | Arguments | Return Value | iOS Implementation Notes |
| :--- | :--- | :--- | :--- |
| `pickJsonFile` | None | `String?` (UTF-8 text, or `null` if cancelled) | Present `UIDocumentPickerViewController` for `[.json, .plainText]`; call `startAccessingSecurityScopedResource()` before reading UTF-8 text |
| `pickTextFile` | None | `String?` (UTF-8 text, or `null` if cancelled) | Present `UIDocumentPickerViewController` for `[.item]` (SSH private keys often have no extension); read as UTF-8 |
| `pickFileToCache` | None | `Map<String, Any>?`: `{ "path": String, "name": String, "size": Int }` (or `null` if cancelled) | Stream-copy the selected file into `<Caches>/sftp_uploads/<timestamp>_<sanitizedName>` so SFTP uploads can stream from disk; prune files older than 24 hours on launch |
| `saveTextToDownloads` | `fileName: String`, `content: String`, `mimeType: String` | `Map<String, String>?`: `{ "displayName", "relativePath", "uri", "mimeType" }` | Write UTF-8 text atomically to `<Documents>/PiCloud/<dedupedName>`; return `relativePath: "PiCloud/<dedupedName>"` and `uri: fileURL.absoluteString` |
| `saveFileToDownloads` | `sourcePath: String`, `fileName: String`, `mimeType: String` | `Map<String, String>?`: `{ "displayName", "relativePath", "uri", "mimeType" }` | Stream-copy `sourcePath` into `<Documents>/PiCloud/<dedupedName>` without loading whole files into memory |
| `shareContentUri` | `uri: String`, `mimeType: String`, `text: String?` | `null` | Resolve `URL(string: uri)` (local file URL) and present `UIActivityViewController` (set `popoverPresentationController` anchor on iPad) |

### P0: `com.ichenpipi.picloud/profile_crypto`

- **Dart wrapper**: [lib/core/platform/profile_crypto_channel.dart](../lib/core/platform/profile_crypto_channel.dart) (no `Platform.isAndroid` guard; registering the channel in `AppDelegate.swift` enables it immediately)
- **Android reference**: `handleEncryptProfileJson`, `handleDecryptProfileJson`, and `derivePbkdf2Sha256Key` in [MainActivity.kt](../android/app/src/main/kotlin/com/ichenpipi/picloud/MainActivity.kt)
- **Cross-platform wire format (MUST match Android byte-for-byte)**:
  - **KDF**: `PBKDF2-HMAC-SHA256` via `CommonCrypto` (`CCKeyDerivationPBKDF` with `kCCPRFHmacAlgSHA256`), deriving a 32-byte key from UTF-8 `passphrase` and random 16-byte `salt` (`iterations >= 10000`, default `120000`).
  - **Cipher**: `AES-256-GCM` via `CryptoKit` (`AES.GCM.seal` / `AES.GCM.open`) with a random 12-byte `iv` (`AES.GCM.Nonce`) and 16-byte (128-bit) authentication tag.
  - **Ciphertext layout**: Java `AES/GCM/NoPadding` appends the 16-byte authentication tag to the end of the ciphertext. The iOS implementation **MUST** encode `sealedBox.ciphertext + sealedBox.tag` as Base64 for `ciphertext` and, when decrypting, **MUST** verify the decoded ciphertext is at least 16 bytes (returning `INVALID_PASSPHRASE` otherwise) and split the last 16 bytes back into `tag` (`AES.GCM.SealedBox(nonce:ciphertext:tag:)`).

| Method | Arguments | Return Value / Error Contract |
| :--- | :--- | :--- |
| `encryptJson` | `plaintext: String`, `passphrase: String`, `iterations: Int` | Returns `{ "encrypted": true, "kdf": "PBKDF2-HMAC-SHA256", "iterations": Int, "cipher": "AES-256-GCM", "salt": Base64, "iv": Base64, "ciphertext": Base64 }` on a background queue; return `FlutterError(code: "INVALID_ARGS", ...)` if arguments are invalid |
| `decryptJson` | `passphrase: String`, `iterations: Int`, `salt: String`, `iv: String`, `ciphertext: String` | Returns decrypted UTF-8 `String` on a background queue; **MUST** return `FlutterError(code: "INVALID_PASSPHRASE", ...)` on GCM authentication failure, malformed Base64, or invalid inputs so Dart maps it to `ProfilePassphraseInvalidException` |

### P1: `com.ichenpipi.picloud/privacy`

- **Dart wrapper**: [lib/core/platform/privacy_channel.dart](../lib/core/platform/privacy_channel.dart) (update `if (!Platform.isAndroid)` to `if (!Platform.isAndroid && !Platform.isIOS)`).
- **Method**: `setSecureWindow` (`enabled: Bool`) -> `null`.
- **iOS implementation**: iOS does not expose a system-wide screenshot-blocking flag equivalent to Android `FLAG_SECURE`. Implement app-switcher privacy by storing the boolean flag in `AppDelegate` and adding/removing a full-screen `UIVisualEffectView` blur cover on `applicationWillResignActive` / `applicationDidBecomeActive`.

### P1: `com.ichenpipi.picloud/network_info`

- **Dart wrapper**: [lib/core/platform/network_info_channel.dart](../lib/core/platform/network_info_channel.dart) (update `if (!Platform.isAndroid)` if implemented on iOS; returning an empty map is already safe).
- **Method**: `getLinkDetails` (no arguments) -> `Map<String, Map<String, Any?>>` keyed by interface name (such as `en0`, `utun0`), where each entry contains:
  - `interfaceName: String`
  - `ipv4Gateway: String?`
  - `ipv6Gateway: String?`
  - `dnsServers: [String]`
  - `isActiveDefault: Bool`
- **iOS implementation**: Optional. Reading default gateway and DNS on iOS requires BSD routing sockets / `<resolv.h>` (`res_ninit`). If omitted, `LanScannerService` still enumerates local interfaces via Dart `NetworkInterface.list` and runs LAN `/24` port scans (without system default gateway/DNS metadata or upstream multi-hop gateway discovery).

### P1: Home-Screen Quick Actions (`quick_actions`)

- **Dart locations**: [lib/app/home_shell.dart](../lib/app/home_shell.dart) and [lib/features/services/catalog_controller.dart](../lib/features/services/catalog_controller.dart).
- **Update**: Change `if (!Platform.isAndroid)` to `if (!Platform.isAndroid && !Platform.isIOS)` for shortcut registration/handling (in `home_shell.dart`, keep `KeepAliveChannel.registerDisconnectAllHandler` inside `if (Platform.isAndroid)` for clarity) and verify shortcut icon names match iOS asset or SF Symbol expectations supported by `quick_actions`.

### P2: Platform-Limited Channels (No iOS Native Code Required)

- **`com.ichenpipi.picloud/keepalive`** ([keepalive_channel.dart](../lib/core/platform/keepalive_channel.dart)): iOS does not permit indefinite foreground keep-alive notifications for generic SSH clients. Keep the existing `!Platform.isAndroid` no-op behavior and optionally hide the background keep-alive switch on `!Platform.isAndroid` in [lib/features/settings/settings_page.dart](../lib/features/settings/settings_page.dart).
- **`com.ichenpipi.picloud/ime_insets`** ([ime_insets_channel.dart](../lib/core/platform/ime_insets_channel.dart)): Android 11+ TLHC WebView workaround only. On iOS, `supportsNativeAnimation` stays `false` and `WorkbenchPage` automatically falls back to standard `MediaQuery.viewInsetsOf(context).bottom`.
- **Upstream gateway `ping` probes** ([lan_scanner_service.dart](../lib/features/tools/services/lan_scanner_service.dart)): `LanScannerService.discoverUpstreamGateways` relies on spawning a system `ping` subprocess and is already guarded by `if (!Platform.isAndroid && !Platform.isLinux)`, returning an empty list safely on iOS.

## 4. `WKWebView` Verification Points

`flutter_inappwebview` uses `WKWebView` on iOS instead of Android WebView. Verify the following behaviors on a real iOS device:

1. **Cookie sharing (`AuthRepository` and Beszel)**: Confirm `CookieManager.instance().setCookie(...)` and `getCookies(...)` synchronize `authelia_session` cookies reliably between `WKHTTPCookieStore`, `InAppWebView`, and Dart `HttpClient`.
2. **Tab keep-alive**: Verify `InAppWebViewKeepAlive` retains DOM and scroll state when switching tabs or collapsing the floating Workbench overlay, and verify `controller.pause()` / `resume()` behavior (some Android-only lifecycle calls may be no-ops on iOS).
3. **Downloads and uploads**: Confirm `onDownloadStartRequest` saves files through `DocumentPickerChannel.saveFileToDownloads` into `Documents/PiCloud/`, and confirm HTML `<input type="file">` opens the iOS picker cleanly.
4. **Keyboard insets and safe areas**: Check `WorkbenchPage` bottom bar alignment with the iOS home indicator and software keyboard (`viewInsets.bottom`).

## 5. Step-by-Step Checklist for Contributors and AI Agents

Execute in this order to reach a working iOS build quickly:

1. Scaffold `ios/` on macOS (`flutter create --platforms=ios`), set deployment target to `iOS 15.0`, add `Info.plist` keys, and generate `AppIcon.appiconset` from `assets/branding/pi_cloud_icon.svg`.
2. Implement `com.ichenpipi.picloud/profile_crypto` in `ios/Runner/` (`CommonCrypto` + `CryptoKit`) and test cross-platform decryption of an encrypted profile JSON exported from Android (and vice versa).
3. Implement `com.ichenpipi.picloud/document_picker` in `ios/Runner/` (`UIDocumentPickerViewController`, `<Documents>/PiCloud/`, `UIActivityViewController`) and loosen the 5 `!Platform.isAndroid` checks in `lib/core/platform/document_picker_channel.dart`.
4. Implement `com.ichenpipi.picloud/privacy` app-switcher blur overlay and optionally loosen `quick_actions` and hide the Android-only keep-alive switch in `settings_page.dart`.
5. Run `flutter analyze`, `flutter test`, and `flutter build ios --no-codesign` (or signed device build) and verify the core flows on a physical iOS device:
   - Import and export [docs/example-profile.json](example-profile.json) (both plaintext and passphrase-encrypted with credentials).
   - Connect to an SSH host using an imported OpenSSH private key, open SFTP, and upload/download a file.
   - Sign in through an Authelia portal in Workbench, open a protected web service, and verify Beszel real-time streaming.
   - Run LAN topology scan and Wake-on-LAN after granting Local Network permission.
