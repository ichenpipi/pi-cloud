# Pi Cloud

English | [简体中文](README.zh-CN.md) | [Website](https://ichenpipi.github.io/pi-cloud/)

[![License: AGPL-3.0-or-later](https://img.shields.io/badge/License-AGPL--3.0--or--later-blue.svg)](LICENSE)
[![Release: v1.0.0](https://img.shields.io/badge/Release-v1.0.0-0F766E.svg)](https://github.com/ichenpipi/pi-cloud/releases/latest)
[![Flutter](https://img.shields.io/badge/Flutter-3.50%2B-02569B.svg)](pubspec.yaml)
[![Android](https://img.shields.io/badge/Android-7.0%2B-3DDC84.svg)](https://github.com/ichenpipi/pi-cloud/releases/latest)
[![iOS: Porting Guide](https://img.shields.io/badge/iOS-Porting%20Guide-475569.svg)](docs/ios-porting-guide.md)

Pi Cloud is a mobile server operations app built with Flutter and Riverpod 3 for managing self-hosted web services, SSH hosts, SFTP files, Docker and Systemd workloads, Beszel monitoring, and network diagnostics from one workspace. Ready-to-install Android builds are published on [GitHub Releases](https://github.com/ichenpipi/pi-cloud/releases/latest), and a complete [iOS porting guide](docs/ios-porting-guide.md) is included for contributors or AI coding agents.

It ships with zero hardcoded domains, IPs, presets, or credentials. Every asset is created locally or imported via a portable JSON profile (`schemaVersion: 1`).

## Screenshots

All screenshots below use sanitized local mock data across light and dark themes. Browse all 24 full-resolution screens with module and theme filters on the [Pi Cloud website](https://ichenpipi.github.io/pi-cloud/#gallery).

| Service Catalog & Probes | Domain Registry & RDAP | Floating Dock |
| :---: | :---: | :---: |
| ![Service Catalog and Probes](docs/screenshots/01-services.png) | ![Domain Registry and RDAP](docs/screenshots/02-domains.png) | ![Floating Dock](docs/screenshots/05-floating-dock-dark.png) |
| **Native SSH Terminal** | **Command Snippets** | **SFTP Inline Editor** |
| ![Native SSH Terminal](docs/screenshots/07-ssh-terminal-dark.png) | ![Parameterized Command Snippets](docs/screenshots/08-ssh-snippets-dark.png) | ![SFTP Inline Editor](docs/screenshots/09-sftp-editor-dark.png) |
| **Docker Remote Ops** | **System Overview** | **Beszel Live Monitor** |
| ![Docker Remote Ops](docs/screenshots/10-remote-docker.png) | ![Host System Overview](docs/screenshots/14-remote-system.png) | ![Beszel Live Monitor](docs/screenshots/15-monitor-overview.png) |
| **Network & Container Metrics** | **Interactive LAN Topology** | **Encrypted Profile Backup** |
| ![Network and Container Metrics](docs/screenshots/16-monitor-charts-dark.png) | ![Interactive LAN Topology](docs/screenshots/17-lan-topology-dark.png) | ![Encrypted Profile Backup](docs/screenshots/24-settings-backup-dark.png) |

## Features

- **Service Catalog and Portal Sessions**: Organize web services by category with pinning, drag-to-reorder, concurrent HTTP health checks, HTTPS certificate expiration alerts (14-day threshold), per-service open mode (in-app Workbench or external browser) and desktop mode, and category-level Authelia login/session management.
- **Domain Asset Registry**: Track owned domains with registrar, DNS provider, notes, and expiry dates; query and batch-refresh via official IANA RDAP lookup with WHOIS fallback; extract apex domains from saved services and SSH hosts; feed saved targets into diagnostic tools.
- **Floating Multi-Tab Built-In Workbench**: Four-tab bottom navigation (Services, Terminal, Monitor, Settings) paired with a full-screen multi-tab WebView overlay that collapses into a draggable edge-snapping dock. Supports shared login cookies, built-in ad and tracker blocking with per-site allowlists, global and per-tab User-Agent presets, desktop mode, and per-tab forced dark mode.
- **Native SSH Terminal, ProxyJump, and Port Forwarding**: Multi-session SSH terminal with up to 3-hop ProxyJump chaining (shared across terminal, SFTP, tunnels, and Wake-on-LAN relays), TOFU host-key verification, Android Keystore storage for passwords and OpenSSH private keys, session log export, template snippets (`{{name:default}}`), enhanced accessory keys, local port forwarding tunnels, and an optional localized Android foreground keep-alive notification.
- **SFTP Browser and Inline Editor**: Browse directories, save per-host bookmarks, edit text config files up to 512 KB inline (find/replace and optional `.bak` backup), run `chmod`, recursively delete directories, and stream file transfers.
- **Agentless Remote Operations**: Manage remote hosts over the existing SSH channel without extra server daemons: Docker container lifecycle, streaming logs, and one-tap `docker exec`; Systemd unit control, unit discovery, and `journalctl` logs; Systemd timers and Crontab schedules; system overview, disk usage, listening ports, and processes.
- **Real-Time Server Monitoring (Beszel)**: Reuses built-in WebView cookies to subscribe to Beszel Hub `/api/realtime` SSE streams (1-second foreground updates, optional `10s / 30s / 60s` polling or manual mode, automatic pause when off-screen), renders `1m` live and `1h / 12h / 24h / 7d / 30d` trend charts with container metrics, and deep-links directly to SSH, SFTP, container/service panels, and related web services.
- **Network Diagnostics Toolbox and Redacted Logs**: Includes TCPing, multi-resolver DNS / DoH comparison, TLS certificate inspector, LAN topology view (active interfaces, upstream gateway chain, `/24` host scan), RDAP / WHOIS lookup, Wake-on-LAN (local UDP broadcast, Wi-Fi subnet derivation, SSH relay, post-wake TCP probe), custom online tools with `{{host}}` / `{{port}}` templates, and an in-app redacted diagnostic log viewer.
- **Localization, Security, and Portable Backups**: Built-in Simplified Chinese and English UI with 8 Material 3 seed colors, biometric/device app lock, Android `FLAG_SECURE` privacy screen, and default exports to `Download/PiCloud/`.

## Tech Stack and Architecture

| Layer | Technology / Directory | Responsibility |
| :--- | :--- | :--- |
| UI and State | Flutter (`material_ui`), Riverpod 3 (`Notifier` / `AsyncNotifier`) | Material 3 UI, four-tab shell, floating workbench overlay |
| SSH and Terminal | `dartssh2`, `xterm3` | Pure-Dart SSH/SFTP client, multi-hop tunnels, terminal emulator |
| Embedded Web | `flutter_inappwebview` | Android TLHC WebView, single-mounted active tab with native KeepAlive |
| Security and Native | `flutter_secure_storage`, `local_auth`, Kotlin (`android/`) | Keystore secrets, biometrics, `FLAG_SECURE`, SAF/MediaStore, PBKDF2 + AES-GCM, foreground keep-alive |

Directory layout:

```text
lib/
  app/          App entry, Material 3 theme, Riverpod DI providers, HomeShell, floating dock
  core/         Localization helpers, redacted logger, platform channels, atomic JSON storage, shared widgets
  data/         Models, network clients (HTTP probe, RDAP/WHOIS, Beszel SSE), repositories, UnifiedProfileService
  features/     services, domains, workbench, terminal, monitor, tools, auth, lock, settings
  l10n/         app_zh.arb, app_en.arb, and generated AppLocalizations
android/
  app/src/main/kotlin/com/ichenpipi/picloud/
                MainActivity.kt (privacy, SAF/MediaStore, PBKDF2/AES-GCM, network info, IME insets)
                KeepAliveService.kt (foreground SSH/tunnel keep-alive notification)
assets/
  branding/     Canonical SVG icon sources and adaptive icon specification
docs/
  example-profile.json  Sanitized schemaVersion 1 sample profile
  ios-porting-guide.md  iOS porting specification and native channel contracts (English / 中文)
  screenshots/          Sanitized light and dark showcase screenshots
website/
  index.html            Static bilingual GitHub Pages website (deployed via pages.yml)
```

## Portable Configuration (`schemaVersion: 1`)

Pi Cloud starts empty on first launch. You can import or export a platform-neutral JSON profile from the empty-state screen or **Settings -> Backup & Restore** (file picker or clipboard, merge or replace mode).

- See [docs/example-profile.json](docs/example-profile.json) for a complete, sanitized sample covering all modules.
- **Credentials export is disabled by default**. Only when **Include passwords & private keys** is explicitly enabled, SSH credentials, authentication portal credentials, and Wake-on-LAN SecureON passwords can be exported inside the optional `credentials` block, either encrypted with a user passphrase (`PBKDF2-HMAC-SHA256` with 120,000 iterations + `AES-256-GCM`) or in plaintext.
- All exported files and downloads are saved to `Download/PiCloud/` by default with an in-app share action.

## Download

Prebuilt signed Android APKs are published on [GitHub Releases](https://github.com/ichenpipi/pi-cloud/releases/latest):

- `pi-cloud-v1.0.0-arm64-v8a.apk`: recommended for modern 64-bit ARM devices (smaller download).
- `pi-cloud-v1.0.0-universal.apk`: universal package supporting all Android ABIs.
- `SHA256SUMS.txt`: verify package integrity before installing.

Looking for iOS support? Core business logic, pure-Dart SSH/SFTP, terminal rendering, and diagnostics are cross-platform Flutter; see [docs/ios-porting-guide.md](docs/ios-porting-guide.md) to bring up the native iOS runner.

## Prerequisites and Building

### Environment Requirements

- **Flutter**: `3.50.2+` (Dart `^3.14.2`, see [pubspec.yaml](pubspec.yaml))
- **JDK**: `JDK 17+` (Android bytecode target is Java 17; Gradle Daemon JVM provisioning is configured in [android/gradle/gradle-daemon-jvm.properties](android/gradle/gradle-daemon-jvm.properties))
- **Android SDK**: Android API 24+ (`minSdk = 24`)

### Common Commands

```bash
# Install dependencies
flutter pub get

# Regenerate localization files after editing lib/l10n/*.arb
flutter gen-l10n

# Run static analysis and unit tests
flutter analyze
flutter test

# Build debug or release APK
flutter build apk --debug
flutter build apk --release

# Install onto a connected Android device
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

### Release Signing (Optional)

If no signing credentials are configured, `flutter build apk --release` automatically falls back to the local debug keystore. To build consistently signed APKs that can upgrade in place:

1. Generate a local release keystore (never commit `.jks` files or passwords):

   ```bash
   keytool -genkeypair -v -keystore android/app/pi-cloud-release.jks -alias picloud -keyalg RSA -keysize 2048 -validity 10000
   ```

2. Copy [android/key.properties.example](android/key.properties.example) to `android/key.properties` and fill in your credentials, or pass `PICLOUD_KEYSTORE_FILE`, `PICLOUD_KEY_ALIAS`, `PICLOUD_STORE_PASSWORD`, and `PICLOUD_KEY_PASSWORD` as environment variables.

## Forking and Customization Guide

If you fork Pi Cloud to build a customized or rebranded Android app, update the following locations consistently:

1. **Android Application ID and Namespace**:
   - Update `namespace` and `applicationId` in [android/app/build.gradle.kts](android/app/build.gradle.kts).
   - Move `MainActivity.kt` and `KeepAliveService.kt` under the matching Kotlin package directory and update their `package` declarations.
2. **MethodChannel and Broadcast Action Identifiers**:
   - Keep channel prefixes synchronized between [MainActivity.kt](android/app/src/main/kotlin/com/ichenpipi/picloud/MainActivity.kt) and the 6 Dart channel wrappers under `lib/core/platform/` (`privacy`, `document_picker`, `keepalive`, `profile_crypto`, `network_info`, `ime_insets`).
   - Update the 4 `ACTION_*` / `BROADCAST_*` constants in [KeepAliveService.kt](android/app/src/main/kotlin/com/ichenpipi/picloud/KeepAliveService.kt) if you want isolated intent namespaces alongside the upstream app.
3. **App Name, Branding, and Icons**:
   - Update `android:label` in [AndroidManifest.xml](android/app/src/main/AndroidManifest.xml) and `appTitle` plus branded strings in [app_zh.arb](lib/l10n/app_zh.arb) and [app_en.arb](lib/l10n/app_en.arb), then run `flutter gen-l10n`.
   - Follow [assets/branding/README.md](assets/branding/README.md) to keep adaptive icons, monochrome icons, legacy mipmap PNGs, and the `24 dp` status-bar icon synchronized.
4. **Download Directory and Storage Names**:
   - Default downloads folder `Download/PiCloud` is configured in [MainActivity.kt](android/app/src/main/kotlin/com/ichenpipi/picloud/MainActivity.kt) and [document_picker_channel.dart](lib/core/platform/document_picker_channel.dart).
   - Internal app storage folder `pi_cloud_data` is configured in [app_storage.dart](lib/core/storage/app_storage.dart).
5. **Release Keystore**:
   - Always generate your own release keystore; never share signing keys across forks.
6. **Porting to iOS**:
   - Prebuilt binaries currently target Android, while the core Flutter app is cross-platform. Contributors or AI coding agents targeting iOS can follow [docs/ios-porting-guide.md](docs/ios-porting-guide.md) for the exact `Info.plist` keys, MethodChannel wire contracts, and verification checklist.

## Security

Sensitive credentials (SSH passwords, private keys, key passphrases, portal passwords, SecureON passwords, and the biometric lock flag) are stored in Android Keystore via `flutter_secure_storage`, and diagnostic logs redact tokens, cookies, passwords, and PEM private keys automatically. See [SECURITY.md](SECURITY.md) for the full security model and vulnerability reporting instructions.

## Contributing

Contributions, bug reports, and pull requests are welcome. Please read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request. AI-assisted contributors can also consult [AGENTS.md](AGENTS.md) for repository architecture and platform invariants.

## License

Pi Cloud is licensed under the **GNU Affero General Public License v3.0 or later (`AGPL-3.0-or-later`)**. See [LICENSE](LICENSE) for the full license text.

> [!NOTE]
> Pi Cloud links against [`xterm3`](https://github.com/klc/xterm3) (`AGPL-3.0-or-later`), so the combined application and derivative distributions are subject to the terms of AGPL-3.0-or-later.

### Third-Party Acknowledgments

Built with [Flutter](https://flutter.dev/), [Riverpod](https://riverpod.dev/), [dartssh2](https://github.com/vicajilau/dartssh2), [xterm3](https://github.com/klc/xterm3), and [flutter_inappwebview](https://inappwebview.dev/).
