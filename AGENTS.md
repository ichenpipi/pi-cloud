# Pi Cloud 项目开发指南

Pi Cloud（`com.ichenpipi.picloud`）是基于 Flutter（Android）与 Riverpod 3（`Notifier` / `AsyncNotifier`）的通用自托管服务器运维应用。本文档说明仓库结构、公共组件约定、多语言流程与平台注意事项，供维护者与 AI 编程助手遵循。

## 项目原则

- **面向通用自托管场景**：功能设计、默认行为、界面文案、示例配置与文档均面向通用服务器运维场景，不引入特定个人拓扑或地域预设假设。
- **数据边界与安全**：源码与首次启动状态不包含任何域名、IP、服务器预设与凭据；默认目录、域名、SSH 主机与远程唤醒设备均为空，按需手动创建或通过统一配置 JSON（`schemaVersion: 1`）导入。
- **凭据隔离**：密码、SSH 私钥、私钥口令、认证门户密码、SecureON 密码与生物识别锁标记统一存于 Android Keystore（`flutter_secure_storage`）。`UnifiedProfileService` 默认导出不含任何凭据，仅在用户显式勾选时附带可选 `credentials` 块（支持明文或 PBKDF2-HMAC-SHA256 + AES-256-GCM 口令加密）。
- **日志脱敏**：运行日志统一经 `AppLogger` 输出，自动脱敏 Cookie、Token、密码与 PEM 私钥块；日志正文使用英文。

## 技术栈与代码入口

- **UI 组件库**：全项目统一导入 `package:material_ui/material_ui.dart`，不使用 `package:flutter/material.dart`；终端渲染使用 `xterm3`（AGPL-3.0-or-later），SSH/SFTP 使用 `dartssh2`，内嵌浏览器使用 `flutter_inappwebview`。
- **目录职责**：
  - `lib/app/`：应用入口、主题（`theme.dart`）、依赖注入与全局 Provider（`di_providers.dart`、`providers.dart`）、四标签主壳与悬浮工作台（`home_shell.dart`）。
  - `lib/core/`：本地化助手（`l10n/app_l10n.dart`）、脱敏日志（`logging/app_logger.dart`）、平台方法通道（`platform/`）、语义状态色（`theme/`）、持久化存储（`storage/app_storage.dart`）与共享基础组件（`widgets/`）。
  - `lib/data/`：数据模型、网络探测客户端（`network/service_probe_client.dart`）、目录/认证/监控/终端/工具/唤醒/设置仓库，以及平台无关统一配置包服务（`repositories/unified_profile_service.dart`）。
  - `lib/features/`：核心功能模块（`services`、`domains`、`workbench`、`terminal`、`monitor`、`settings`）、网络诊断工具箱（`tools/{pages,services,widgets}`）与认证/锁屏页（`auth`、`lock`）。
  - `android/app/src/main/kotlin/com/ichenpipi/picloud/`：`MainActivity.kt`（隐私窗口、SAF/MediaStore 文件读写、PBKDF2/AES-GCM 加解密、网络接口详情、输入法窗口边距回调）与 `KeepAliveService.kt`（前台保活通知）。
  - `docs/example-profile.json`：全字段脱敏的 `schemaVersion: 1` 统一配置示例（已有单元测试覆盖导入校验）。
  - `docs/ios-porting-guide.md` 与 `docs/ios-porting-guide.zh-CN.md`：面向外部开发者与 AI 助手的 iOS 移植指南及 6 条原生 MethodChannel 协议规格。

### 共享 UI 组件清单（`lib/core/widgets/`）

新增同类交互或状态块前先核查并复用以下组件；新增通用组件后同步更新本清单：

- 内联提示与执行反馈条：`AppNoticeBanner`（`app_notice_banner.dart`，统一 `10dp` 圆角、`12dp` 对称留白与 `shrinkWrap` 关闭按钮，避免单行提示块被 Material 3 默认 `48dp` 触控区撑高）。
- 弹出菜单项：`buildAppPopupMenuItem`（`app_popup_menu.dart`，避免嵌套 `ListTile(dense: true)` 导致左右留白清零、图标与文本间距过大）。
- 分类/主机徽章与计数：`CategoryBadge`（`category_badge.dart`）、`TabCountBadge`（`tab_count_badge.dart`）。
- 通用弹窗与选择器：`showDestructiveConfirmDialog`（`confirm_dialog.dart`）、`ColorSwatchPicker`（`color_swatch_picker.dart`）、`PasteJsonSheet`（`paste_json_sheet.dart`）、`showSavedNetworkTargetPicker`（`saved_target_picker_sheet.dart`）、`showSavedDownloadSnackBar`（`saved_file_snackbar.dart`，统一展示 `Download/PiCloud` 保存路径与分享动作）。
- 全屏悬浮辅助与拖拽排序：`FullscreenMiniCapsule`（`fullscreen_mini_capsule.dart`）、`reorderable_helpers.dart`。

## 常用验证命令

```bash
flutter gen-l10n
flutter analyze
flutter test
flutter build apk --debug
flutter build apk --release
```

- Release 签名配置参考 `android/key.properties.example`（`.jks` 密钥库与 `android/key.properties` 均由 `.gitignore` 与 `android/.gitignore` 忽略，禁止提交到仓库）。未配置正式签名时，Release 构建自动回退为本机 Debug 签名。

## 多语言与文案约定

- 所有用户可见文案统一维护在 `lib/l10n/app_zh.arb` 与 `lib/l10n/app_en.arb`，两份文件保持键名完全一致；修改后必须执行 `flutter gen-l10n` 并提交生成的 `lib/l10n/generated/`。
- 界面层通过 `context.l10n` 读取词条；无 `BuildContext` 层（仓库、控制器、后台 Isolate、原生通道）通过 `AppL10n.current` 读取，设置加载或切换语言时同步调用 `AppL10n.syncFromLocaleCode(...)`。
- `l10n.yaml` 已开启 `use-escaping: true`：ARB 词条内的字面花括号（如命令模板 `{{变量}}`）必须用单引号转义为 `'{{变量}}'`，字面单引号写作 `''`。
- 修改后台保活通知文案时，通过 `KeepAliveChannel.startOrUpdate` 将本地化文本传给 `KeepAliveService.kt`。

## 工程注意事项

- **后台 Isolate 隔离**：`Isolate.run` 必须定义在顶层或静态方法内（如 `SshPrivateKeyHelper.validateKeyPairsInIsolate`），仅捕获基本类型参数。禁止在 `State` 实例方法内编写匿名 `Isolate.run` 闭包，防止连带捕获 `this` 或 `BuildContext` 抛出 `object is unsendable`。
- **WebView 纹理合成、单挂载保活与非对称键盘避让**：全项目 `InAppWebViewSettings` 显式启用 `useHybridComposition: false`（Android TLHC 纹理合成，避免默认 `initExpensiveAndroidView` 拖慢路由转场与底部抽屉滑动）与 `rendererPriorityPolicy(waivedWhenNotVisible: true)`。`WorkbenchPage` 仅在可见时挂载当前激活的单个 `InAppWebView`，并通过原生 `InAppWebViewKeepAlive` 保留后台标签的 DOM 与会话状态。离屏或切标签前同步调用 `controller.pause()`，切回挂载时调用 `controller.resume()`，关闭、淘汰标签及页面销毁时显式调用 `InAppWebViewController.disposeKeepAlive(...)`，禁止使用 `IndexedStack` 同时挂载多枚 `InAppWebView`。`WorkbenchPage` 保持 `resizeToAvoidBottomInset: false`，`HomeShell` 仅在顶层路由活跃且工作台未展开时启用键盘避让（`isCurrentRoute && !isWorkbenchVisible`）；`WorkbenchBottomBar` 通过 `Stack` 固定停靠在工作台底部并按 `viewPadding.bottom` 保持恒定高度。Android 11+ 由 `MainActivity.kt` 的 `WindowInsetsAnimation.Callback` 经 `ImeInsetsChannel` 执行非对称单次提交，低于 Android 11 时在 WebView 局部容器内回退至 `viewInsets.bottom`，顶栏地址编辑条保持 `44dp` 高度。
- **全局输入框主题覆盖**：`AppTheme.inputDecorationTheme` 已显式配置 `enabledBorder`、`focusedBorder` 与 `contentPadding`。编写无边框或固定高度行内 `TextField` 时，必须同时指定 `border`、`enabledBorder`、`focusedBorder: InputBorder.none` 与 `contentPadding: EdgeInsets.zero`。
- **弹窗输入控制器释放**：弹窗内的 `TextEditingController` 放在独立 `StatefulWidget.dispose()` 中释放，不要在 `await showDialog()` 返回后立即 `dispose()`，避免退场动画期间访问已释放控制器。
- **卡片裁剪**：`AppTheme` 的浅色与深色 `CardThemeData` 统一启用 `clipBehavior: Clip.antiAlias`，防止卡片首尾 `InkWell` / `ListTile` 按压遮罩溢出 `16dp` 圆角。
- **应用图标与 Logo 规范**：调整应用图标、比例或配色前，先查阅 `assets/branding/README.md`，遵循自适应图标安全区占比、多蒙版视觉预览确认与全套矢量/PNG 资产同步清单（通知栏 `24dp` 图标 `ic_stat_pi_cloud.xml` 独立缩放，不随桌面主体联动缩小）。
