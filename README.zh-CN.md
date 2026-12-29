# Pi Cloud

[English](README.md) | 简体中文 | [项目官网](https://ichenpipi.github.io/pi-cloud/)

[![License: AGPL-3.0-or-later](https://img.shields.io/badge/License-AGPL--3.0--or--later-blue.svg)](LICENSE)
[![Release: v1.0.0](https://img.shields.io/badge/Release-v1.0.0-0F766E.svg)](https://github.com/ichenpipi/pi-cloud/releases/latest)
[![Flutter](https://img.shields.io/badge/Flutter-3.50%2B-02569B.svg)](pubspec.yaml)
[![Android](https://img.shields.io/badge/Android-7.0%2B-3DDC84.svg)](https://github.com/ichenpipi/pi-cloud/releases/latest)
[![iOS: 移植指南](https://img.shields.io/badge/iOS-%E7%A7%BB%E6%A4%8D%E6%8C%87%E5%8D%97-475569.svg)](docs/ios-porting-guide.zh-CN.md)

Pi Cloud 是基于 Flutter 与 Riverpod 3 构建的移动服务器运维应用，面向通用自托管场景，集成了服务目录、域名资产登记、多标签内置工作台、SSH 终端与 SFTP、Docker 与 Systemd 远程运维、Beszel 实时监控及局域网拓扑诊断。当前已在 [GitHub Releases](https://github.com/ichenpipi/pi-cloud/releases/latest) 提供 Android 正式安装包，同时内置完整的 [iOS 移植指南](docs/ios-porting-guide.zh-CN.md)，欢迎社区与 AI 编程助手协作适配 iOS。

应用不包含任何预置域名、IP、服务器信息或凭据，首次启动为空状态，所有资产均由用户手动创建或通过统一 JSON 配置包（`schemaVersion: 1`）导入。

## 界面预览

以下界面均基于脱敏本地模拟数据截取，涵盖浅色与深色模式。访问 [Pi Cloud 项目官网](https://ichenpipi.github.io/pi-cloud/#gallery) 可按模块与主题筛选浏览全部 24 张高清实机界面。

| 服务目录与健康探测 | 域名资产与 RDAP | 悬浮会话切换 |
| :---: | :---: | :---: |
| ![服务目录与健康探测](docs/screenshots/01-services.png) | ![域名资产与 RDAP](docs/screenshots/02-domains.png) | ![悬浮会话切换](docs/screenshots/05-floating-dock-dark.png) |
| **原生 SSH 终端** | **常用指令模板** | **SFTP 在线编辑器** |
| ![原生 SSH 终端](docs/screenshots/07-ssh-terminal-dark.png) | ![常用指令模板](docs/screenshots/08-ssh-snippets-dark.png) | ![SFTP 在线编辑器](docs/screenshots/09-sftp-editor-dark.png) |
| **Docker 容器管理** | **主机系统概览与磁盘挂载** | **Beszel 实时监控总览** |
| ![Docker 容器管理](docs/screenshots/10-remote-docker.png) | ![主机系统概览与磁盘挂载](docs/screenshots/14-remote-system.png) | ![Beszel 实时监控总览](docs/screenshots/15-monitor-overview.png) |
| **网络流量与容器指标** | **交互式局域网拓扑** | **深色主题与加密备份** |
| ![网络流量与容器指标](docs/screenshots/16-monitor-charts-dark.png) | ![交互式局域网拓扑](docs/screenshots/17-lan-topology-dark.png) | ![深色主题与加密备份](docs/screenshots/24-settings-backup-dark.png) |

## 主要功能

- **服务目录与认证会话管理**：按分类管理常用 Web 服务，支持置顶收藏、拖拽排序、按分类直接管理认证门户（Authelia）登录态，以及单条服务独立配置打开方式（内置工作台或外部浏览器）与默认桌面模式；支持并发探测 HTTP 状态码、响应耗时与 HTTPS 证书剩余有效期（不足 14 天预警）。
- **域名资产登记**：独立视图管理名下域名，支持记录用途备注、注册商、DNS 服务商与到期日期；支持单条及批量通过 IANA 官方 RDAP 自动查询刷新（不可用时回退 WHOIS）、从已有服务与主机批量提取根域名，并供诊断工具目标选择器直接点选。
- **悬浮多标签内置工作台**：主壳采用服务、终端、监控、设置四标签底部导航；打开任意 Web 服务或在线工具时以全屏浮层承载多标签工作台，收起后变成可自由拖拽贴边的悬浮胶囊。支持共享登录 Cookie、广告与追踪屏蔽及按站点白名单、全局与单标签自定义 User-Agent、桌面模式，以及按标签强制深色模式。
- **原生 SSH 终端、跳板主机与端口转发**：支持多会话并发与最多 3 级 SSH ProxyJump 跳板（覆盖终端、SFTP、端口转发与远程唤醒中继）、TOFU 主机指纹校验、密码与 OpenSSH 私钥本机 Keystore 加密存储、会话日志导出、`{{变量名:默认值}}` 常用指令模板、增强快捷按键条、本地端口转发隧道，以及可选的、随应用语言切换的 Android 前台常驻保活通知。
- **SFTP 文件管理与在线编辑**：支持目录浏览、按主机收藏书签、在线编辑 512 KB 以内的文本配置文件（查找替换与保存前可选生成 `.bak` 备份）、修改权限（`chmod`）、非空目录递归删除及流式传输。
- **无需装代理的远程运维**：基于现有 SSH 非交互通道管理远端主机，支持 Docker 容器启停/重启、实时日志与一键 `docker exec`；支持按主机关注与扫描 Systemd 服务、启停/重启/重载与 `journalctl` 日志；支持查看 Systemd Timers 与 Crontab 定时任务，以及主机概览、磁盘、监听端口与进程排查。
- **服务器实时监控（Beszel）**：复用内置浏览器登录会话订阅 Beszel Hub `/api/realtime` SSE 实时流，前台可见时每秒更新 CPU、内存、磁盘与上下行实时网速（支持切换 `10s / 30s / 60s` 轮询或手动模式，离屏即断开），提供 `1m` 秒级曲线与 `1h / 12h / 24h / 7d / 30d` 历史趋势图及容器资源占用，支持直达关联 SSH 终端、SFTP、容器/服务面板与 Web 服务。
- **网络诊断工具箱与脱敏日志**：内置 TCPing、多解析器 DNS / DoH 对比、TLS 证书检查、局域网拓扑（本机活跃网卡、上级网关链路与 `/24` 设备扫描）、RDAP / WHOIS 查询与远程唤醒（Wake-on-LAN，含本机 UDP 广播、Wi-Fi 子网推导、SSH 远程中继与唤醒后在线探测），支持添加带 `{{host}}` / `{{port}}` 模板的自定义在线工具，并提供应用内脱敏诊断日志查看与导出。
- **多语言、安全与便携备份**：内置中英双语界面与 8 种 Material 3 主题色，提供生物识别或系统锁屏应用锁与后台防截屏；应用内导出的配置、日志与下载文件默认保存至 `Download/PiCloud/`。

## 技术栈与目录结构

| 分层 | 技术选型 / 路径 | 职责说明 |
| :--- | :--- | :--- |
| 界面与状态 | Flutter（`material_ui`）、Riverpod 3（`Notifier` / `AsyncNotifier`） | Material 3 界面、四标签主壳与悬浮工作台浮层 |
| SSH 与终端 | `dartssh2`、`xterm3` | 纯 Dart SSH/SFTP 协议栈、多级跳板隧道与终端渲染 |
| 内嵌网页 | `flutter_inappwebview` | Android TLHC 纹理合成、单挂载激活标签与原生 KeepAlive |
| 安全与原生 | `flutter_secure_storage`、`local_auth`、Kotlin（`android/`） | Keystore 凭据存储、生物识别、`FLAG_SECURE`、SAF/MediaStore、PBKDF2 + AES-GCM、前台保活 |

目录概览：

```text
lib/
  app/          应用入口、Material 3 主题、Riverpod 依赖注入、主壳与悬浮入口
  core/         多语言助手、脱敏日志、平台方法通道、原子 JSON 存储、共享基础组件
  data/         数据模型、网络客户端（HTTP 探测、RDAP/WHOIS、Beszel SSE）、各业务仓库、统一配置服务
  features/     服务目录、域名、工作台、终端、监控、工具箱、认证、锁屏与设置模块
  l10n/         app_zh.arb、app_en.arb 及生成的本地化代码
android/
  app/src/main/kotlin/com/ichenpipi/picloud/
                MainActivity.kt（隐私窗口、SAF/MediaStore、PBKDF2/AES-GCM、网络接口详情、输入法窗口边距）
                KeepAliveService.kt（前台保活通知服务）
assets/
  branding/     应用图标源 SVG 与自适应图标规格文档
docs/
  example-profile.json     脱敏后的 schemaVersion 1 统一配置示例
  ios-porting-guide.zh-CN.md  iOS 移植指南与原生通道协议说明（含英文版 ios-porting-guide.md）
  screenshots/             浅色与深色模式脱敏功能截图
website/
  index.html               静态双语 GitHub Pages 官网（由 pages.yml 自动发布）
```

## 统一配置包（`schemaVersion: 1`）

应用首次启动为空状态，可在空状态页或“设置 → 配置备份与恢复”中通过文件或剪贴板导入与导出平台无关 JSON 配置包（支持合并去重或覆盖替换）。

- 完整脱敏示例见 [docs/example-profile.json](docs/example-profile.json)。
- **凭据导出默认关闭**：仅在用户显式开启“包含密码与私钥”时附带可选 `credentials` 块（覆盖 SSH 凭据、认证门户凭据与 WoL SecureON 密码），支持填写口令通过 `PBKDF2-HMAC-SHA256`（120,000 次迭代）+ `AES-256-GCM` 加密导出，或留空明文导出。
- 所有导出与下载文件默认写入 `Download/PiCloud/`，保存后可通过提示条直接分享。

## 下载安装

可直接从 [GitHub Releases](https://github.com/ichenpipi/pi-cloud/releases/latest) 获取正式签名的 Android 安装包：

- `pi-cloud-v1.0.0-arm64-v8a.apk`：主流 64 位 ARM 手机首选，安装包体积更小。
- `pi-cloud-v1.0.0-universal.apk`：全架构通用安装包，兼容全部 Android ABI。
- `SHA256SUMS.txt`：安装前可用于核对安装包完整性。

需要 iOS 版本时，可参考 [docs/ios-porting-guide.zh-CN.md](docs/ios-porting-guide.zh-CN.md)：应用业务核心、纯 Dart SSH/SFTP、终端渲染与诊断模块均为跨平台实现，文档已完整列出 iOS 宿主工程与 6 条原生通道协议。

## 环境要求与构建

### 环境要求

- **Flutter**：`3.50.2+`（Dart `^3.14.2`，见 [pubspec.yaml](pubspec.yaml)）
- **JDK**：`JDK 17+`（Android 编译目标为 Java 17；Gradle Daemon 运行期工具链由 [android/gradle/gradle-daemon-jvm.properties](android/gradle/gradle-daemon-jvm.properties) 管理）
- **Android SDK**：Android API 24+（`minSdk = 24`）

### 常用命令

```bash
# 拉取依赖
flutter pub get

# 修改 lib/l10n/*.arb 后重新生成多语言代码
flutter gen-l10n

# 静态分析与单元测试
flutter analyze
flutter test

# 构建 Debug 或 Release APK
flutter build apk --debug
flutter build apk --release

# 安装到已连接的 Android 设备
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

### Release 固定签名（可选）

未配置正式签名密钥库或密码时，`flutter build apk --release` 会自动回退为本机 `debug` 签名。如需构建可原地覆盖升级的固定签名包：

1. 在本地生成签名密钥库（不要将 `.jks` 文件与密码提交到仓库）：

   ```bash
   keytool -genkeypair -v -keystore android/app/pi-cloud-release.jks -alias picloud -keyalg RSA -keysize 2048 -validity 10000
   ```

2. 复制 [android/key.properties.example](android/key.properties.example) 为 `android/key.properties` 并填入密码，或通过环境变量 `PICLOUD_KEYSTORE_FILE`、`PICLOUD_KEY_ALIAS`、`PICLOUD_STORE_PASSWORD`、`PICLOUD_KEY_PASSWORD` 传入。

## Fork 与二次开发指南

如果需要基于本项目定制独立包名或品牌，请同步修改以下位置：

1. **Android 包名与命名空间**：
   - 修改 [android/app/build.gradle.kts](android/app/build.gradle.kts) 中的 `namespace` 与 `applicationId`。
   - 将 `MainActivity.kt` 与 `KeepAliveService.kt` 迁移到对应的 Kotlin 包路径下并更新 `package` 声明。
2. **MethodChannel 与广播动作常量**：
   - 同步更新 [MainActivity.kt](android/app/src/main/kotlin/com/ichenpipi/picloud/MainActivity.kt) 与 `lib/core/platform/` 下 6 个 Dart 通道封装中的通道名前缀（`privacy`、`document_picker`、`keepalive`、`profile_crypto`、`network_info`、`ime_insets`）。
   - 若希望与上游版本共存且隔离广播意图，同步修改 [KeepAliveService.kt](android/app/src/main/kotlin/com/ichenpipi/picloud/KeepAliveService.kt) 中的 4 个 `ACTION_*` / `BROADCAST_*` 常量。
3. **应用名称、文案与品牌图标**：
   - 修改 [AndroidManifest.xml](android/app/src/main/AndroidManifest.xml) 中的 `android:label`，以及 [app_zh.arb](lib/l10n/app_zh.arb) 与 [app_en.arb](lib/l10n/app_en.arb) 中的 `appTitle` 及品牌相关词条，随后执行 `flutter gen-l10n`。
   - 替换图标时对照 [assets/branding/README.md](assets/branding/README.md) 同步更新自适应前景/背景/单色层、旧版回退 PNG 与 `24 dp` 状态栏通知小图标。
4. **下载目录与数据目录**：
   - 默认下载目录 `Download/PiCloud` 定义在 [MainActivity.kt](android/app/src/main/kotlin/com/ichenpipi/picloud/MainActivity.kt) 与 [document_picker_channel.dart](lib/core/platform/document_picker_channel.dart)。
   - 应用私有数据子目录 `pi_cloud_data` 定义在 [app_storage.dart](lib/core/storage/app_storage.dart)。
5. **独立签名密钥库**：
   - 请务必为衍生版本生成独立的签名密钥库，不要复用上游或与其他衍生版本共用签名密钥。
6. **移植到 iOS**：
   - 当前仓库默认内置 Android 宿主工程，核心业务基于 Flutter 跨平台编写。如需适配 iOS，开发者或 AI 编程助手可直接参照 [docs/ios-porting-guide.zh-CN.md](docs/ios-porting-guide.zh-CN.md) 中的 `Info.plist` 清单、6 条 MethodChannel 协议与验收步骤实施。

## 安全说明

敏感凭据（SSH 密码、私钥、私钥口令、认证门户密码、SecureON 密码及生物识别锁标记）统一保存在 Android Keystore（`flutter_secure_storage`），应用内诊断日志自动脱敏 Token、Cookie、密码与 PEM 私钥。完整安全说明与漏洞反馈流程见 [SECURITY.md](SECURITY.md)。

## 参与贡献

欢迎提交 Issue 与 Pull Request，提交前请先阅读 [CONTRIBUTING.md](CONTRIBUTING.md)。使用 AI 编程助手协作时，也可参考 [AGENTS.md](AGENTS.md) 中的模块导航与工程注意事项。

## 开源许可

本项目采用 **GNU Affero General Public License v3.0 or later（`AGPL-3.0-or-later`）** 协议开源，完整条款见 [LICENSE](LICENSE)。

> [!NOTE]
> 本项目直接依赖采用 `AGPL-3.0-or-later` 许可的 [`xterm3`](https://github.com/klc/xterm3)，因此整包及衍生分发版本均须遵循 AGPL-3.0-or-later 条款。

### 第三方致谢

感谢 [Flutter](https://flutter.dev/)、[Riverpod](https://riverpod.dev/)、[dartssh2](https://github.com/vicajilau/dartssh2)、[xterm3](https://github.com/klc/xterm3) 与 [flutter_inappwebview](https://inappwebview.dev/) 等开源项目。
