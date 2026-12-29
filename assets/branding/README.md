# 应用图标与 Logo 规范

本文档定义 Pi Cloud 应用图标的画布比例、安全区约束、视觉预览流程与多端资产同步清单。后续调整 Logo 造型、缩放比例或配色时须遵守本规范。

## 画布与安全区约束

- **自适应画布基准**：Android 自适应图标（Adaptive Icon）采用 `108 × 108 dp` 画布，桌面实际可见区域为中心 `72 × 72 dp`（`x, y ∈ [18, 90]`），安全圆为圆心 `(54, 54)`、直径 `66 dp`（半径 `33 dp`）的内切圆。
- **主体占比建议**：实心或粗笔画图形主体在 `72 dp` 可见区内的高度控制在 **52%–58%**（约 `37–42 dp`），水平与垂直均以 `(54, 54)` 为中心对齐。
- **四角安全留白**：主体外轮廓最远端距中心 `(54, 54)` 不超过 `27 dp`（距 `66 dp` 安全圆边界留白 **≥ 6 dp**），避免在超椭圆或圆形蒙版下出现贴边与视觉膨胀。
- **当前基准参数**：`Pi` 主体尺寸为 `39.95 × 41.65 dp`（`x ∈ [34.025, 73.975]`，`y ∈ [33.175, 74.825]`，占可见区高度 `57.8%`，最远端距中心 `26.89 dp`，距安全圆留白 `6.11 dp`）。

## 修改前视觉预览

调整 Logo 造型、比例或背景渐变前，须先基于真实矢量路径生成预览并获确认，不凭坐标数值直接写入文件：

- 预览须裁切至中心 `72 × 72 dp` 可见区，至少覆盖**超椭圆**、**圆形**和**圆角矩形**三种常见桌面蒙版。
- 预览须支持叠加直径 `66 dp` 的安全圆参考线，用于核对四角留白与视觉重心。

## 资产同步清单

修改桌面应用图标时，须同步更新以下全部资产，确保自适应图标、主题单色图标、品牌源文件与旧版回退位图一致：

| 资产类别 | 文件路径 | 说明 |
| :--- | :--- | :--- |
| 自适应前景 | `android/app/src/main/res/drawable/ic_launcher_foreground.xml` | `108 × 108 dp` 矢量前景，路径与渐变坐标精确匹配源 SVG |
| 主题单色层 | `android/app/src/main/res/drawable/ic_launcher_monochrome.xml` | `108 × 108 dp` 纯白（`#FFFFFFFF`）前景轮廓，不含折带阴影层 |
| 自适应背景 | `android/app/src/main/res/drawable/ic_launcher_background.xml` | `108 × 108 dp` 矢量背景，仅在调整底色或光晕时同步更新 |
| 品牌完整源图 | `assets/branding/pi_cloud_icon.svg` | `viewBox="0 0 108 108"`，含背景与前景 |
| 品牌前景源图 | `assets/branding/pi_cloud_icon_foreground.svg` | `viewBox="0 0 108 108"`，透明底前景 |
| 品牌单色源图 | `assets/branding/pi_cloud_icon_monochrome.svg` | `viewBox="0 0 108 108"`，纯白轮廓 |
| 旧版回退 PNG | `android/app/src/main/res/mipmap-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher.png` | 尺寸分别为 `48`、`72`、`96`、`144`、`192 px`（RGBA 透明底） |

### 旧版回退 PNG 导出规格

- 取 `assets/branding/pi_cloud_icon.svg` 的中心 `72 × 72`（`viewBox="18 18 72 72"`）。
- 在各目标尺寸画布内四周保留 `1/24` 透明边距（如 `192 px` 画布留 `8 px`，内容区 `176 × 176 px`）。
- 内容区在 `72 × 72` 坐标系下按 `rx="16" ry="16"` 圆角裁切，导出后目视核对 `xxxhdpi` 与 `mdpi` 无白边、锯齿或裁切偏移。

## 通知栏小图标边界

- `android/app/src/main/res/drawable/ic_stat_pi_cloud.xml` 为 `24 × 24 dp` 状态栏单色通知图标，通过独立 `<group>` 缩放填满通知图标安全框。
- 仅在 Logo 字形或结构本身变更时同步更新该文件；微调桌面图标主体占比时**不要**联动缩小通知图标。

## 验证要求

- 更新全部图标资产后执行 `flutter analyze` 与 `flutter build apk --release`。
- 存在已连接的 Android 设备时，安装 APK 并在桌面核对实际蒙版下的比例与清晰度（若启动器短暂缓存旧图标，切屏或重进桌面后复核）。
