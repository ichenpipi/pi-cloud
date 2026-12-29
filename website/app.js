(function () {
  "use strict";

  /** 全部可预览截图及其双语说明 */
  const SHOTS = [
    {
      file: "01-services.png",
      zh: "服务目录与健康探测",
      en: "Service catalog and HTTP probes"
    },
    {
      file: "02-domains.png",
      zh: "域名资产与 RDAP",
      en: "Domain asset registry and RDAP"
    },
    {
      file: "03-workbench.png",
      zh: "多标签内置工作台",
      en: "Built-in multi-tab workbench"
    },
    {
      file: "04-floating-dock-dark.png",
      zh: "悬浮活跃项切换",
      en: "Floating dock active sessions"
    },
    {
      file: "05-ssh-terminal-dark.png",
      zh: "原生 SSH 终端",
      en: "Native SSH terminal"
    },
    {
      file: "06-sftp-editor-dark.png",
      zh: "SFTP 在线编辑器",
      en: "SFTP inline text editor"
    },
    {
      file: "07-remote-docker.png",
      zh: "Docker 容器管理",
      en: "Docker container operations"
    },
    {
      file: "08-remote-systemd.png",
      zh: "Systemd 服务管理",
      en: "Systemd unit operations"
    },
    {
      file: "09-monitor-overview.png",
      zh: "Beszel 实时监控",
      en: "Beszel live monitoring overview"
    },
    {
      file: "10-monitor-charts-dark.png",
      zh: "双曲线流量与容器指标",
      en: "Network throughput and container metrics"
    },
    {
      file: "11-tools-dns-dark.png",
      zh: "多解析器 DNS 与 DoH 对比",
      en: "Multi-resolver DNS and DoH comparison"
    },
    {
      file: "12-settings-backup-dark.png",
      zh: "深色主题与加密备份",
      en: "Dark theme and encrypted profile export"
    }
  ];

  /** 首屏交互展台各功能场景对应的三屏截图映射 */
  const SCENES = {
    services: {
      left: "02-domains.png",
      center: "01-services.png",
      right: "03-workbench.png",
      captionKey: "captionServices"
    },
    dock: {
      left: "03-workbench.png",
      center: "04-floating-dock-dark.png",
      right: "05-ssh-terminal-dark.png",
      captionKey: "captionDock"
    },
    ssh: {
      left: "04-floating-dock-dark.png",
      center: "05-ssh-terminal-dark.png",
      right: "06-sftp-editor-dark.png",
      captionKey: "captionSsh"
    },
    ops: {
      left: "08-remote-systemd.png",
      center: "07-remote-docker.png",
      right: "09-monitor-overview.png",
      captionKey: "captionOps"
    },
    monitor: {
      left: "09-monitor-overview.png",
      center: "10-monitor-charts-dark.png",
      right: "07-remote-docker.png",
      captionKey: "captionMonitor"
    },
    tools: {
      left: "02-domains.png",
      center: "11-tools-dns-dark.png",
      right: "12-settings-backup-dark.png",
      captionKey: "captionTools"
    }
  };

  /** 官网中英双语文案词典 */
  const I18N = {
    "zh-CN": {
      pageTitle: "Pi Cloud | 面向自托管场景的开源 Android 服务器运维应用",
      skipToMain: "跳至主要内容",
      navLabel: "主导航",
      navFeatures: "核心能力",
      navGallery: "界面预览",
      navSecurity: "安全模型",
      navBuild: "构建与移植",
      langLabel: "语言切换",
      switchToDark: "切换至深色主题",
      switchToLight: "切换至浅色主题",
      githubAria: "GitHub 仓库",
      heroTitle: "把整套自托管运维装进口袋",
      heroSubtitle: "开源 Android 服务器运维应用，将 Web 服务、多标签工作台、SSH 终端、SFTP、容器管理与 Beszel 实时监控融于一体。",
      heroCta: "在 GitHub 查看源码",
      stageTabsAria: "核心场景预览",
      sceneServices: "服务与探测",
      sceneDock: "悬浮多标签",
      sceneSsh: "SSH 与 SFTP",
      sceneOps: "容器与服务",
      sceneMonitor: "Beszel 监控",
      sceneTools: "诊断与备份",
      captionServices: "按分类管理自建服务与 Authelia 会话，并发探测 HTTP 响应耗时与 TLS 证书有效期。",
      captionDock: "内置多标签浏览器收起后化为吸边悬浮胶囊，随时在活跃网页标签与 SSH 会话之间直接切换。",
      captionSsh: "原生 SSH 终端支持最多 3 跳 ProxyJump 跳板与增强按键条，同通道打开 SFTP 在线编辑配置。",
      captionOps: "免服务端组件直接基于 SSH 控制 Docker 容器、Systemd 单元、定时任务与主机资源。",
      captionMonitor: "复用内置浏览器登录态订阅 Beszel 实时 SSE 流，呈现秒级滑窗、双曲线流量与容器明细。",
      captionTools: "随身携带多解析器 DNS 与 DoH 对比、TCPing、TLS 检查、远程唤醒以及可选口令加密备份。",
      accentPickerAria: "Material 3 主题色实时预览",
      accentLegend: "应用同款主题色",
      featuresHeading: "一个工作区覆盖日常运维全链路",
      featuresLead: "围绕真实移动端排查路径打通服务入口、终端连接、远程控制与指标观测，无需在多个应用间反复切换。",
      feat1Title: "服务目录、域名资产与悬浮工作台",
      feat1Body: "按分类整理自建 Web 服务，就地维护 Authelia 门户登录态并并发检查 HTTP 延迟与 TLS 证书到期时间。独立域名视图接入 IANA RDAP 引导查询与 WHOIS 回退，到期不足 14 天高亮提醒。",
      feat1Point1: "多标签内置工作台共享登录 Cookie，收起后化为吸边悬浮胶囊，一键切换活跃网页与 SSH 会话。",
      feat1Point2: "内置广告与追踪屏蔽、自定义 User-Agent、桌面模式、按标签强制深色与 Android 11+ 非对称键盘避让。",
      feat1Point3: "支持可调保活标签上限，自动按最近使用顺序释放闲置网页内存。",
      feat2Title: "原生 SSH 终端、多跳跳板与 SFTP 在线编辑",
      feat2Body: "内置纯 Dart SSH 协议栈与原生终端渲染器，支持多会话并发、最多 3 跳 ProxyJump 跳板穿透、TOFU 主机指纹校验与本地端口转发隧道，可选开启 Android 前台保活通知防止系统休眠断连。",
      feat2Point1: "提供 5 套终端配色、输出全文搜索、日志导出、常用指令变量模板与增强快捷键条。",
      feat2Point2: "同通道直连 SFTP 浏览目录、收藏常用路径、执行权限修改与递归清理。",
      feat2Point3: "支持 512 KB 内 UTF-8 配置文件在线预览、行号编辑、查找替换以及保存前可选生成 .bak 备份。",
      feat3Title: "免服务端组件远程运维与 Beszel 实时监控",
      feat3Body: "复用现有 SSH 通道直接管理远端主机，无需在服务器额外部署代理程序。同时可复用内置浏览器会话订阅 Beszel Hub 实时事件流，在前台秒级刷新资源与上下行网速。",
      feat3Point1: "Docker 容器启停、重启、流式日志与一键进入容器终端；支持 Systemd 服务控制与定时任务查看。",
      feat3Point2: "主机系统概览、磁盘挂载占用、监听端口与进程列表快速排查，并支持直接跳转 SFTP。",
      feat3Point3: "Beszel 提供 1 分钟实时滑窗与 1 小时至 30 天趋势图、双曲线网络吞吐及单容器资源明细。",
      feat4Title: "随身网络诊断工具箱与自定义目标联动",
      feat4Body: "将常用网络排错工具装进手机，支持直接点选已登记的域名、服务或 SSH 主机作为测试目标，减少在移动端反复输入地址的麻烦。",
      feat4Point1: "多解析器 DNS 与 DoH 一致性对比，直观呈现系统 DNS、Cloudflare、Google 等响应延迟与记录差异。",
      feat4Point2: "覆盖 TCPing 端口连通性、TLS 证书链检查、RDAP 与 WHOIS 查询、局域网拓扑及网段设备扫描。",
      feat4Point3: "内置 Wake-on-LAN 远程唤醒，支持局域网 UDP 广播、SSH 远程中继转发与唤醒后在线探测。",
      galleryHeading: "浅色与深色实机界面一览",
      galleryLead: "全部画面均采集自脱敏本地模拟环境，点击任意截图即可放大细看排版与交互细节。",
      filterAria: "按主题筛选截图",
      filterAll: "全部界面",
      filterLight: "浅色模式",
      filterDark: "深色模式",
      shot01: "服务目录与健康探测",
      shot02: "域名资产与 RDAP",
      shot03: "多标签内置工作台",
      shot04: "悬浮活跃项切换",
      shot05: "原生 SSH 终端",
      shot06: "SFTP 在线编辑器",
      shot07: "Docker 容器管理",
      shot08: "Systemd 服务管理",
      shot09: "Beszel 实时监控",
      shot10: "双曲线流量与容器指标",
      shot11: "多解析器 DNS 与 DoH 对比",
      shot12: "深色主题与加密备份",
      securityHeading: "零预置数据，密钥与备份边界清晰可控",
      securityLead: "面向自建基础设施设计，所有敏感凭据只留存在你的设备本地，不经任何第三方云端同步中转。",
      sec1Title: "本地硬件级凭据存储",
      sec1Desc: "SSH 密码、OpenSSH 私钥、私钥口令、认证门户凭据与 SecureON 密码统一交由 Android Keystore 加密保管。",
      sec2Title: "默认不含凭据的跨平台配置包",
      sec2Desc: "统一配置包采用开放的 schemaVersion 1 JSON 格式，默认剥离全部密钥；仅在显式勾选后附加凭据，并支持 PBKDF2-HMAC-SHA256 与 AES-256-GCM 口令加密。",
      sec3Title: "应用锁、隐私窗口与日志脱敏",
      sec3Desc: "支持生物识别或系统锁屏验证与 Android FLAG_SECURE 后台防截屏；应用内诊断日志自动抹除 Cookie、Token、密码与 PEM 私钥片段。",
      buildHeading: "从源码构建、Fork 定制或移植至 iOS",
      buildLead: "基于 Flutter 3.50+、Riverpod 3、dartssh2 与 xterm3 构建，支持 Android 7.0 及以上设备。仓库已配备完整二次开发清单与 iOS 移植协议说明。",
      resProfileTitle: "脱敏统一配置示例",
      resProfileDesc: "查看 schemaVersion 1 完整结构，快速导入或生成自己的环境配置。",
      resIosTitle: "iOS 移植指南与原生通道协议",
      resIosDesc: "逐项列出 Info.plist 权限键、6 条 MethodChannel 协议与分阶段验收步骤，方便开发者或 AI 助手适配 iOS。",
      resContribTitle: "贡献指南与安全策略",
      resContribDesc: "了解仓库架构约束、本地化生成流程、Fork 改包名步骤与漏洞反馈通道。",
      codeTitle: "本地构建与验证命令",
      copyCmd: "复制命令",
      copiedCmd: "已复制",
      codeNote: "未配置正式签名密钥库时，Release 构建会自动回退为本地 debug 签名，可直接编译安装。",
      footerLicense: "基于 GNU AGPL-3.0-or-later 开源，感谢 Flutter、Riverpod、dartssh2、xterm3 与 flutter_inappwebview 社区。",
      footerReadme: "项目文档",
      footerSecurity: "安全说明",
      footerChangelog: "更新日志",
      prevShot: "上一张截图",
      nextShot: "下一张截图",
      closePreview: "关闭预览",
      zoomLeftShot: "放大查看左侧截图",
      zoomCenterShot: "放大查看当前场景截图",
      zoomRightShot: "放大查看右侧截图"
    },
    en: {
      pageTitle: "Pi Cloud | Open-source Android server operations app",
      skipToMain: "Skip to main content",
      navLabel: "Primary navigation",
      navFeatures: "Features",
      navGallery: "Gallery",
      navSecurity: "Security",
      navBuild: "Build",
      langLabel: "Language switcher",
      switchToDark: "Switch to dark theme",
      switchToLight: "Switch to light theme",
      githubAria: "GitHub repository",
      heroTitle: "Self-hosted server ops in one workspace",
      heroSubtitle: "An open-source Android operations app uniting web services, a floating multi-tab browser, native SSH, SFTP, Docker, Systemd, and Beszel live monitoring.",
      heroCta: "Explore on GitHub",
      stageTabsAria: "Feature showcase",
      sceneServices: "Services & Probes",
      sceneDock: "Floating Dock",
      sceneSsh: "SSH & SFTP",
      sceneOps: "Docker & Systemd",
      sceneMonitor: "Beszel Monitor",
      sceneTools: "Diagnostics & Backup",
      captionServices: "Organize self-hosted web apps by category with Authelia session state, concurrent HTTP latency probes, and TLS certificate checks.",
      captionDock: "Collapse the multi-tab browser into an edge-snapping dock to switch directly between active web tabs and live SSH sessions.",
      captionSsh: "Connect over native SSH with up to 3-hop ProxyJump chaining and accessory keys, then browse and edit files inline via SFTP.",
      captionOps: "Manage Docker containers, Systemd units, schedules, and host metrics directly over SSH without deploying extra server daemons.",
      captionMonitor: "Reuse embedded browser cookies to subscribe to Beszel realtime SSE streams with live curves, network throughput, and container metrics.",
      captionTools: "Run multi-resolver DNS and DoH comparisons, TCPing, TLS checks, Wake-on-LAN, and optional passphrase-encrypted profile backups.",
      accentPickerAria: "Material 3 accent color preview",
      accentLegend: "Live app accent",
      featuresHeading: "Every routine operations workflow in one app",
      featuresLead: "Built around mobile incident triage so web portals, terminals, remote host actions, and live metrics stay connected without app-hopping.",
      feat1Title: "Service catalog, domain registry, and floating workbench",
      feat1Body: "Group self-hosted web apps by category, manage Authelia portal sessions in place, and probe HTTP latency and TLS expiry concurrently. Track owned domains with official IANA RDAP bootstrap, WHOIS fallback, and 14-day expiry alerts.",
      feat1Point1: "Shared login cookies across the multi-tab browser, collapsible into a draggable dock listing active web tabs and live SSH sessions.",
      feat1Point2: "Built-in ad and tracker blocking, custom User-Agent presets, desktop mode, per-tab forced dark mode, and Android 11+ asymmetric keyboard insets.",
      feat1Point3: "Configurable tab keep-alive limits that retire idle web views in least-recently-used order.",
      feat2Title: "Native SSH terminal, ProxyJump, and SFTP editor",
      feat2Body: "Pure-Dart SSH and terminal stack supporting concurrent sessions, up to 3-hop ProxyJump chains, TOFU host-key verification, local port forwarding tunnels, and an optional Android foreground keep-alive notification.",
      feat2Point1: "Five terminal color themes, full-text scrollback search, session log export, parameterized snippet templates, and an enhanced accessory key bar.",
      feat2Point2: "Direct SFTP directory browsing, per-host bookmarks, permission changes, recursive deletion, and streaming transfers over the same channel.",
      feat2Point3: "Inline UTF-8 preview and editing up to 512 KB with line numbers, find and replace, and optional .bak backups before saving.",
      feat3Title: "Agentless remote operations and Beszel monitoring",
      feat3Body: "Operate remote Linux hosts over existing SSH connections with zero extra server agents. Subscribe to Beszel Hub realtime SSE feeds by reusing your signed-in Workbench cookies.",
      feat3Point1: "Start, stop, restart, inspect streaming logs, or launch docker exec on containers; control Systemd units and inspect timers and Crontab schedules.",
      feat3Point2: "Inspect OS specs, disk mounts, listening ports, and running processes, with direct deep links into SFTP.",
      feat3Point3: "View 1-minute live sliding curves alongside 1h to 30d history charts, dual-curve network throughput, and per-container usage.",
      feat4Title: "Portable network diagnostics linked to your assets",
      feat4Body: "Run local and online diagnostics directly against saved domains, services, or SSH hosts without retyping addresses on a phone keyboard.",
      feat4Point1: "Compare system DNS, Cloudflare DoH, Google DoH, and other resolvers side by side to spot propagation mismatches and latency spikes.",
      feat4Point2: "Includes TCPing port checks, TLS certificate chain inspection, RDAP and WHOIS lookups, LAN topology, and subnet host scanning.",
      feat4Point3: "Built-in Wake-on-LAN supporting local UDP broadcast, Wi-Fi subnet derivation, SSH relay forwarding, and post-wake TCP verification.",
      galleryHeading: "Light and dark screens up close",
      galleryLead: "All screenshots are captured against sanitized local mock backends. Select any screen to inspect full resolution.",
      filterAria: "Filter screenshots by theme",
      filterAll: "All screens",
      filterLight: "Light mode",
      filterDark: "Dark mode",
      shot01: "Service catalog and HTTP probes",
      shot02: "Domain registry and RDAP",
      shot03: "Built-in multi-tab workbench",
      shot04: "Floating dock switcher",
      shot05: "Native SSH terminal",
      shot06: "SFTP inline editor",
      shot07: "Docker remote operations",
      shot08: "Systemd unit operations",
      shot09: "Beszel live monitor",
      shot10: "Network and container charts",
      shot11: "Multi-resolver DNS and DoH",
      shot12: "Dark mode and encrypted backup",
      securityHeading: "Zero hardcoded presets, strict local credential boundaries",
      securityLead: "Designed for self-hosted infrastructure so private keys, passwords, and session tokens stay on your device with no third-party sync relay.",
      sec1Title: "Hardware-backed local secret storage",
      sec1Desc: "SSH passwords, OpenSSH private keys, passphrases, portal credentials, and SecureON passwords are stored in Android Keystore.",
      sec2Title: "Portable backups without leaked secrets by default",
      sec2Desc: "Exports use a clean schemaVersion 1 JSON format with credentials omitted by default. When explicitly enabled, credentials can be encrypted with PBKDF2-HMAC-SHA256 and AES-256-GCM.",
      sec3Title: "App lock, privacy screen, and redacted logs",
      sec3Desc: "Supports biometric or device screen lock and Android FLAG_SECURE screenshot blocking. In-app diagnostic logs automatically redact cookies, tokens, passwords, and PEM keys.",
      buildHeading: "Build from source, fork, or port to iOS",
      buildLead: "Built with Flutter 3.50+, Riverpod 3, dartssh2, and xterm3 for Android 7.0+. Includes complete rebranding instructions and native iOS porting specifications.",
      resProfileTitle: "Sanitized profile example",
      resProfileDesc: "Inspect the schemaVersion 1 JSON structure to import or generate your own environment profile.",
      resIosTitle: "iOS porting guide and channel contracts",
      resIosDesc: "Exact Info.plist keys, six MethodChannel wire contracts, and verification checklists for contributors or AI coding agents.",
      resContribTitle: "Contributing and security policy",
      resContribDesc: "Architecture invariants, localization workflow, fork rebranding checklist, and vulnerability reporting.",
      codeTitle: "Build and verify locally",
      copyCmd: "Copy commands",
      copiedCmd: "Copied",
      codeNote: "When no release keystore is configured, release builds fall back to the local debug signing key automatically.",
      footerLicense: "Licensed under GNU AGPL-3.0-or-later. Built with Flutter, Riverpod, dartssh2, xterm3, and flutter_inappwebview.",
      footerReadme: "Documentation",
      footerSecurity: "Security",
      footerChangelog: "Changelog",
      prevShot: "Previous screenshot",
      nextShot: "Next screenshot",
      closePreview: "Close preview",
      zoomLeftShot: "Zoom left preview screenshot",
      zoomCenterShot: "Zoom featured screenshot",
      zoomRightShot: "Zoom right preview screenshot"
    }
  };

  /** 当前界面语言标识 */
  let currentLang = document.documentElement.lang === "en" ? "en" : "zh-CN";

  /** 当前激活的首屏展台场景键 */
  let activeScene = "services";

  /** 当前灯箱展示的截图索引 */
  let activeShotIndex = 0;

  const metaColorScheme = document.querySelector('meta[name="color-scheme"]');
  const header = document.getElementById("siteHeader");
  const themeToggle = document.getElementById("themeToggle");
  const stageTablist = document.getElementById("stageTablist");
  const stageTabs = Array.from(stageTablist.querySelectorAll('[role="tab"]'));
  const stagePanel = document.getElementById("stagePanel");
  const stageLeftImg = document.getElementById("stageLeftImg");
  const stageCenterImg = document.getElementById("stageCenterImg");
  const stageRightImg = document.getElementById("stageRightImg");
  const stageLeftBtn = document.getElementById("stageLeftBtn");
  const stageCenterBtn = document.getElementById("stageCenterBtn");
  const stageRightBtn = document.getElementById("stageRightBtn");
  const stageCaption = document.getElementById("stageCaption");
  const lightbox = document.getElementById("shotLightbox");
  const lightboxImg = document.getElementById("lightboxImg");
  const lightboxTitle = document.getElementById("lightboxTitle");
  const lightboxPrev = document.getElementById("lightboxPrev");
  const lightboxNext = document.getElementById("lightboxNext");
  const copyBuildBtn = document.getElementById("copyBuildCmd");
  const buildCommands = document.getElementById("buildCommands");
  const iosGuideLink = document.getElementById("iosGuideLink");
  const readmeFooterLink = document.getElementById("readmeFooterLink");

  /**
   * 按文件名查找截图元信息
   *
   * @param {string} file 截图文件名
   * @returns {{file: string, zh: string, en: string}} 匹配的截图配置
   */
  function getShotMeta(file) {
    return SHOTS.find((item) => item.file === file) || SHOTS[0];
  }

  /**
   * 返回当前语言下的截图说明文本
   *
   * @param {string} file 截图文件名
   * @returns {string} 本地化说明
   */
  function shotLabel(file) {
    const meta = getShotMeta(file);
    return currentLang === "en" ? meta.en : meta.zh;
  }

  /**
   * 按页面滚动位置切换顶栏底色分隔状态
   */
  function updateScrolledHeader() {
    header.classList.toggle("is-scrolled", window.scrollY > 12);
  }

  window.addEventListener("scroll", updateScrolledHeader, { passive: true });
  updateScrolledHeader();

  /**
   * 读取操作系统当前的配色偏好
   *
   * @returns {"dark" | "light"} 系统配色
   */
  function getSystemScheme() {
    return window.matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light";
  }

  /**
   * 读取页面当前实际呈现的配色方案
   *
   * @returns {"dark" | "light"} 生效配色
   */
  function getRenderedScheme() {
    const content = metaColorScheme.content;
    if (content === "dark" || content === "light") {
      return content;
    }

    return getSystemScheme();
  }

  // 两态主题切换：切回与系统一致时移除持久化覆写，继续跟随系统偏好
  themeToggle.addEventListener("click", () => {
    const target = getRenderedScheme() === "dark" ? "light" : "dark";
    const system = getSystemScheme();

    try {
      if (target === system) {
        localStorage.removeItem("picloud-color-scheme");
        metaColorScheme.content = "light dark";
      } else {
        localStorage.setItem("picloud-color-scheme", target);
        metaColorScheme.content = target;
      }
    } catch (_) {
      metaColorScheme.content = target === system ? "light dark" : target;
    }
  });

  // 同步其他标签页中的配色切换状态
  window.addEventListener("storage", (event) => {
    if (event.key !== "picloud-color-scheme") {
      return;
    }

    if (event.newValue === "light" || event.newValue === "dark") {
      metaColorScheme.content = event.newValue;
    } else {
      metaColorScheme.content = "light dark";
    }
  });

  // 恢复并绑定 8 种 Material 3 主题色实时切换
  const swatchInputs = Array.from(document.querySelectorAll('input[name="accent-seed"]'));
  try {
    const savedAccent = localStorage.getItem("picloud-accent");
    if (savedAccent) {
      const match = swatchInputs.find((input) => {
        return input.value.toLowerCase() === savedAccent.toLowerCase();
      });
      if (match) {
        match.checked = true;
      }
    }
  } catch (_) {
    // 浏览器禁用本地存储时跳过主题色恢复
  }

  swatchInputs.forEach((input) => {
    input.addEventListener("change", () => {
      if (!input.checked) {
        return;
      }

      document.documentElement.style.setProperty("--seed-light", input.value);
      try {
        localStorage.setItem("picloud-accent", input.value);
      } catch (_) {
        // 忽略存储受限异常，保留当次页面视觉效果
      }
    });
  });

  /**
   * 切换整站双语文案与外部文档语言链接
   *
   * @param {string} lang 目标语言代码
   */
  function applyLanguage(lang) {
    // 1. 同步文档语言属性与文案词典
    currentLang = lang === "en" ? "en" : "zh-CN";
    document.documentElement.lang = currentLang;
    const dict = I18N[currentLang];
    document.title = dict.pageTitle;

    // 2. 更新所有文本节点与无障碍标签
    document.querySelectorAll("[data-i18n]").forEach((el) => {
      const key = el.getAttribute("data-i18n");
      if (dict[key]) {
        el.textContent = dict[key];
      }
    });

    document.querySelectorAll("[data-i18n-aria]").forEach((el) => {
      const key = el.getAttribute("data-i18n-aria");
      if (dict[key]) {
        el.setAttribute("aria-label", dict[key]);
      }
    });

    // 同步全部主题色色块提示以及非展台截图的替代文本
    document.querySelectorAll("#swatchRow .swatch").forEach((swatch) => {
      const label = currentLang === "en" ? swatch.dataset.swatchEn : swatch.dataset.swatchZh;
      if (label) {
        swatch.title = label;
        const srLabel = swatch.querySelector(".sr-only");
        if (srLabel) {
          srLabel.textContent = label;
        }
      }
    });

    document.querySelectorAll("[data-shot] img").forEach((img) => {
      const trigger = img.closest("[data-shot]");
      if (trigger && trigger.dataset.shot) {
        img.alt = shotLabel(trigger.dataset.shot);
      }
    });

    // 3. 切换中英对应文档链接并刷新动态展台与灯箱标题
    iosGuideLink.href = currentLang === "en"
      ? "https://github.com/ichenpipi/pi-cloud/blob/main/docs/ios-porting-guide.md"
      : "https://github.com/ichenpipi/pi-cloud/blob/main/docs/ios-porting-guide.zh-CN.md";

    readmeFooterLink.href = currentLang === "en"
      ? "https://github.com/ichenpipi/pi-cloud/blob/main/README.md"
      : "https://github.com/ichenpipi/pi-cloud/blob/main/README.zh-CN.md";

    renderScene(activeScene, false);
    if (lightbox.open) {
      renderLightbox(activeShotIndex);
    }
  }

  // 绑定顶部语言切换单选组
  const langInputs = Array.from(document.querySelectorAll('input[name="site-lang"]'));
  langInputs.forEach((input) => {
    input.checked = input.value === currentLang;
    input.addEventListener("change", () => {
      if (!input.checked) {
        return;
      }

      applyLanguage(input.value);
      try {
        localStorage.setItem("picloud-lang", input.value);
      } catch (_) {
        // 忽略存储受限异常
      }
    });
  });

  /**
   * 切换首屏多设备展台的当前场景与标签选中态
   *
   * @param {string} sceneKey 场景标识键
   * @param {boolean} scrollTab 是否将选中标签滚动至可视区域
   */
  function renderScene(sceneKey, scrollTab) {
    // 1. 更新 tablist 的 ARIA 选中状态与 roving tabindex
    const scene = SCENES[sceneKey] || SCENES.services;
    activeScene = sceneKey;

    stageTabs.forEach((tab) => {
      const selected = tab.dataset.scene === sceneKey;
      tab.setAttribute("aria-selected", selected ? "true" : "false");
      tab.tabIndex = selected ? 0 : -1;
      if (selected) {
        stagePanel.setAttribute("aria-labelledby", tab.id);
        if (scrollTab) {
          tab.scrollIntoView({ block: "nearest", inline: "nearest" });
        }
      }
    });

    // 2. 更新三部设备预览图与场景说明文案
    stageLeftImg.src = "screenshots/" + scene.left;
    stageLeftImg.alt = shotLabel(scene.left);
    stageLeftBtn.dataset.shot = scene.left;

    stageCenterImg.src = "screenshots/" + scene.center;
    stageCenterImg.alt = shotLabel(scene.center);
    stageCenterBtn.dataset.shot = scene.center;

    stageRightImg.src = "screenshots/" + scene.right;
    stageRightImg.alt = shotLabel(scene.right);
    stageRightBtn.dataset.shot = scene.right;

    stageCaption.textContent = I18N[currentLang][scene.captionKey];
  }

  // 绑定场景标签点击与键盘方向键导航
  stageTabs.forEach((tab, index) => {
    tab.addEventListener("click", () => {
      renderScene(tab.dataset.scene, true);
    });

    tab.addEventListener("keydown", (event) => {
      let nextIndex = null;
      if (event.key === "ArrowRight") {
        nextIndex = (index + 1) % stageTabs.length;
      } else if (event.key === "ArrowLeft") {
        nextIndex = (index - 1 + stageTabs.length) % stageTabs.length;
      } else if (event.key === "Home") {
        nextIndex = 0;
      } else if (event.key === "End") {
        nextIndex = stageTabs.length - 1;
      }

      if (nextIndex === null) {
        return;
      }

      event.preventDefault();
      stageTabs[nextIndex].focus();
      renderScene(stageTabs[nextIndex].dataset.scene, true);
    });
  });

  // 绑定界面预览区的浅深色主题筛选
  const galleryItems = Array.from(document.querySelectorAll(".gallery-item"));
  document.querySelectorAll('input[name="gallery-filter"]').forEach((input) => {
    input.addEventListener("change", () => {
      if (!input.checked) {
        return;
      }

      const mode = input.value;
      galleryItems.forEach((item) => {
        item.hidden = mode !== "all" && item.dataset.theme !== mode;
      });
    });
  });

  /**
   * 更新全屏截图灯箱中的图片与标题
   *
   * @param {number} index 截图数组索引
   */
  function renderLightbox(index) {
    activeShotIndex = (index + SHOTS.length) % SHOTS.length;
    const item = SHOTS[activeShotIndex];
    const title = currentLang === "en" ? item.en : item.zh;
    lightboxTitle.textContent = title;
    lightboxImg.src = "screenshots/" + item.file;
    lightboxImg.alt = title;
  }

  /**
   * 按文件名打开指定截图的原生模态灯箱
   *
   * @param {string} file 截图文件名
   */
  function openLightboxByFile(file) {
    const idx = SHOTS.findIndex((item) => item.file === file);
    renderLightbox(idx >= 0 ? idx : 0);
    lightbox.showModal();
  }

  // 委托处理全站截图放大点击
  document.addEventListener("click", (event) => {
    const trigger = event.target.closest("[data-shot]");
    if (!trigger) {
      return;
    }

    openLightboxByFile(trigger.dataset.shot);
  });

  lightboxPrev.addEventListener("click", () => {
    renderLightbox(activeShotIndex - 1);
  });

  lightboxNext.addEventListener("click", () => {
    renderLightbox(activeShotIndex + 1);
  });

  lightbox.addEventListener("keydown", (event) => {
    if (event.key === "ArrowLeft") {
      event.preventDefault();
      renderLightbox(activeShotIndex - 1);
    } else if (event.key === "ArrowRight") {
      event.preventDefault();
      renderLightbox(activeShotIndex + 1);
    }
  });

  // 为不支持 dialog closedby 属性的浏览器提供点击背景关闭回退
  if (!("closedBy" in HTMLDialogElement.prototype)) {
    lightbox.addEventListener("click", (event) => {
      if (event.target !== lightbox) {
        return;
      }

      const rect = lightbox.getBoundingClientRect();
      const inside =
        rect.top <= event.clientY &&
        event.clientY <= rect.top + rect.height &&
        rect.left <= event.clientX &&
        event.clientX <= rect.left + rect.width;

      if (!inside) {
        lightbox.close();
      }
    });
  }

  // 绑定构建命令一键复制
  let copyTimer = null;
  copyBuildBtn.addEventListener("click", async () => {
    try {
      await navigator.clipboard.writeText(buildCommands.textContent.trim());
      copyBuildBtn.textContent = I18N[currentLang].copiedCmd;
      clearTimeout(copyTimer);
      copyTimer = setTimeout(() => {
        copyBuildBtn.textContent = I18N[currentLang].copyCmd;
      }, 1800);
    } catch (_) {
      // 剪贴板权限受限时保持按钮默认状态
    }
  });

  applyLanguage(currentLang);
})();
