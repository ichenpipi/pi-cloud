# Contributing to Pi Cloud

Thank you for your interest in contributing to Pi Cloud. This guide outlines the development setup, coding conventions, localization workflow, and pull request checklist.

## Development Setup

1. Install **Flutter 3.50.2+** (Dart `^3.14.2`), **JDK 17+**, and the **Android SDK** (API 24+).
2. Clone your fork and fetch dependencies:

   ```bash
   git clone https://github.com/<your-username>/pi-cloud.git
   cd pi-cloud
   flutter pub get
   ```

3. Verify your local baseline:

   ```bash
   flutter analyze
   flutter test
   ```

### Optional Build Tweaks

- **Maven mirror (for regions with slow access to Maven Central / Google Maven)**: Official repositories are used by default. You can opt into Aliyun Maven mirrors without modifying repository files by passing `-PuseAliyunMirror=true` or setting `PICLOUD_USE_ALIYUN_MIRROR=true`.
- **Windows cross-drive builds**: `android/build.gradle.kts` automatically disables Kotlin incremental caching for Flutter plugin subprojects that live on a different drive root than the project `build/` directory. If you still encounter Kotlin cache errors in a custom setup, add `kotlin.incremental=false` to your personal `~/.gradle/gradle.properties` rather than committing it to the repository.

## Project Conventions

### UI Imports

- Always import `package:material_ui/material_ui.dart` instead of `package:flutter/material.dart`.
- Reuse shared widgets under `lib/core/widgets/` before introducing duplicate banners, menus, badges, confirmation dialogs, or file-save snackbars.

### Localization (`l10n`)

- Never hardcode user-visible strings in widgets or repositories.
- Keep `lib/l10n/app_zh.arb` and `lib/l10n/app_en.arb` strictly in sync with identical keys.
- Escape literal curly braces inside ARB messages using single quotes (for example, `'{{host}}'`) because `l10n.yaml` enables `use-escaping: true`.
- Run `flutter gen-l10n` after editing ARB files and commit the regenerated files under `lib/l10n/generated/`.

### Engineering Invariants

- **Background Isolates**: Define `Isolate.run` helpers as top-level or `static` functions with sendable primitive arguments only; do not capture `State` or `BuildContext`.
- **WebView Performance**: Keep `useHybridComposition: false` (Android TLHC) and the single-mounted active tab with native `InAppWebViewKeepAlive`; do not mount multiple simultaneous `InAppWebView` widgets in an `IndexedStack`.
- **Logging**: Route operational logs through `AppLogger` in English so credentials, tokens, cookies, and PEM blocks are automatically redacted.
- **Zero Personal Data**: Do not commit real domains, personal IPs, hardware MAC addresses, keystores, or credentials in code, docs, or tests. Use RFC documentation ranges (`example.com`, `192.0.2.0/24`, `198.51.100.0/24`, `203.0.113.0/24`, `00:00:5E:00:53:00`–`FF`).

## Pull Request Checklist

Before opening a pull request, make sure:

- [ ] `flutter gen-l10n` produces no uncommitted drift if ARB files were touched.
- [ ] `flutter analyze` passes with zero issues.
- [ ] `flutter test` passes completely, with new tests covering non-trivial logic or bug fixes.
- [ ] `flutter build apk --debug` succeeds cleanly.
- [ ] Documentation (`README.md` / `README.zh-CN.md` / `docs/example-profile.json`) is updated if behavior or profile schema changed.
- [ ] Your contribution is compatible with the project license (`AGPL-3.0-or-later`).
