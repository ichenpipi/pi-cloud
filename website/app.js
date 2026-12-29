(function () {
  "use strict";

  /** 全部可预览截图及其双语说明 */
  const SHOTS = [
    { file: "01-services.png", zh: "服务目录与健康探测", en: "Service catalog and HTTP probes" },
    { file: "02-domains.png", zh: "域名资产与 RDAP", en: "Domain asset registry and RDAP" },
    { file: "03-workbench.png", zh: "多标签内置工作台", en: "Built-in multi-tab workbench" },
    { file: "04-workbench-menu-dark.png", zh: "工作台功能菜单", en: "Workbench menu and ad blocker" },
    { file: "05-floating-dock-dark.png", zh: "悬浮会话切换", en: "Floating dock active sessions" },
    { file: "06-ssh-hosts-dark.png", zh: "SSH 主机与 ProxyJump 跳板", en: "SSH hosts and ProxyJump chaining" },
    { file: "07-ssh-terminal-dark.png", zh: "原生 SSH 终端", en: "Native SSH terminal" },
    { file: "08-ssh-snippets-dark.png", zh: "常用指令模板", en: "Command snippets" },
    { file: "09-sftp-editor-dark.png", zh: "SFTP 在线编辑器", en: "SFTP inline text editor" },
    { file: "10-remote-docker.png", zh: "Docker 容器管理", en: "Docker container operations" },
    { file: "11-remote-logs-dark.png", zh: "Docker 实时日志", en: "Docker streaming log viewer" },
    { file: "12-remote-systemd.png", zh: "Systemd 服务管理", en: "Systemd unit operations" },
    { file: "13-remote-schedules-dark.png", zh: "Timers 与 Crontab 定时任务", en: "Systemd timers and Crontab schedules" },
    { file: "14-remote-system.png", zh: "主机系统概览与磁盘挂载", en: "Host system overview and disks" },
    { file: "15-monitor-overview.png", zh: "Beszel 实时监控总览", en: "Beszel live monitoring overview" },
    { file: "16-monitor-charts-dark.png", zh: "网络流量与容器指标", en: "Network throughput and container metrics" },
    { file: "17-lan-topology-dark.png", zh: "交互式局域网拓扑", en: "Interactive LAN topology canvas" },
    { file: "18-tools-dns-dark.png", zh: "多解析器 DNS 与 DoH 对比", en: "Multi-resolver DNS and DoH comparison" },
    { file: "19-tools-tcping.png", zh: "TCPing 端口延迟测速", en: "TCPing latency probe" },
    { file: "20-tools-tls-dark.png", zh: "TLS 证书链检查", en: "TLS certificate chain inspector" },
    { file: "21-tools-rdap-dark.png", zh: "WHOIS 与 RDAP 查询", en: "WHOIS and RDAP lookup" },
    { file: "22-tools-wol.png", zh: "远程唤醒（局域网与中继）", en: "Wake-on-LAN and SSH relay" },
    { file: "23-settings-theme.png", zh: "8 色主题与安全隐私设置", en: "8-color theme and privacy settings" },
    { file: "24-settings-backup-dark.png", zh: "深色主题与加密备份", en: "Dark theme and encrypted profile export" }
  ];

  /** 首屏交互展台各功能场景对应的三屏截图映射 */
  const SCENES = {
    services: {
      left: "02-domains.png",
      center: "01-services.png",
      right: "17-lan-topology-dark.png",
      captionKey: "captionServices"
    },
    dock: {
      left: "03-workbench.png",
      center: "05-floating-dock-dark.png",
      right: "04-workbench-menu-dark.png",
      captionKey: "captionDock"
    },
    ssh: {
      left: "06-ssh-hosts-dark.png",
      center: "07-ssh-terminal-dark.png",
      right: "08-ssh-snippets-dark.png",
      captionKey: "captionSsh"
    },
    sftp: {
      left: "07-ssh-terminal-dark.png",
      center: "09-sftp-editor-dark.png",
      right: "08-ssh-snippets-dark.png",
      captionKey: "captionSftp"
    },
    ops: {
      left: "12-remote-systemd.png",
      center: "10-remote-docker.png",
      right: "11-remote-logs-dark.png",
      captionKey: "captionOps"
    },
    system: {
      left: "13-remote-schedules-dark.png",
      center: "14-remote-system.png",
      right: "10-remote-docker.png",
      captionKey: "captionSystem"
    },
    monitor: {
      left: "15-monitor-overview.png",
      center: "16-monitor-charts-dark.png",
      right: "14-remote-system.png",
      captionKey: "captionMonitor"
    },
    topology: {
      left: "18-tools-dns-dark.png",
      center: "17-lan-topology-dark.png",
      right: "20-tools-tls-dark.png",
      captionKey: "captionTopology"
    }
  };

  /** 官网中英双语文案词典 */
  const I18N = {
    "zh-CN": {
      pageTitle: "Pi Cloud | 面向自托管场景的开源移动服务器运维应用",
      skipToMain: "跳到主要内容",
      navLabel: "主导航",
      navFeatures: "主要功能",
      navTopology: "局域网拓扑",
      navGallery: "界面预览",
      navSecurity: "安全与隐私",
      navBuild: "构建与移植",
      langLabel: "语言切换",
      switchToDark: "切换到深色主题",
      switchToLight: "切换到浅色主题",
      githubAria: "GitHub 仓库",
      heroTitle: "自托管服务器移动运维工作台",
      heroSubtitle: "集 Web 服务、悬浮工作台、SSH 终端、SFTP、容器服务、Beszel 监控与局域网拓扑于一体。",
      heroCta: "下载 v1.0.0 安装包",
      heroPlatformPrefix: "现已提供 Android 正式版，基于 Flutter 跨平台构建，附带",
      heroPlatformLink: "完整 iOS 移植指南",
      stageTabsAria: "核心场景预览",
      sceneServices: "服务与探测",
      sceneDock: "悬浮工作台",
      sceneSsh: "SSH 与跳板",
      sceneSftp: "SFTP 与指令",
      sceneOps: "容器与服务",
      sceneSystem: "定时与系统",
      sceneMonitor: "Beszel 监控",
      sceneTopology: "局域网拓扑",
      captionServices: "按分类管理自建服务与 Authelia 会话，并发探测 HTTP 响应耗时与 TLS 证书有效期。",
      captionDock: "多标签浏览器收起后变成贴边悬浮胶囊，支持广告拦截、网页强制深色，随时在网页和 SSH 间切换。",
      captionSsh: "原生 SSH 终端支持最多 3 级 ProxyJump 跳板、TOFU 主机指纹校验、端口转发隧道与增强快捷键条。",
      captionSftp: "复用同一 SSH 通道打开 SFTP 目录书签与在线编辑器，搭配指令模板快速排查问题。",
      captionOps: "无需额外安装服务端代理，通过 SSH 直接管理远端 Docker 容器、实时日志和 Systemd 服务。",
      captionSystem: "集中查看 Systemd Timers 与 Crontab 定时任务，并随时查看主机负载、内存、磁盘挂载、监听端口和进程。",
      captionMonitor: "复用内置浏览器登录态订阅 Beszel 实时数据流，展示秒级曲线、网络流量和容器指标。",
      captionTopology: "自动扫描局域网活跃设备并识别网关、虚拟化主机、NAS 与 Web 主机，点选端口即可直接连接。",
      accentPickerAria: "Material 3 主题色实时预览",
      accentLegend: "应用同款主题色",
      featuresHeading: "在一个工作区里完成日常运维",
      featuresLead: "按手机上的实际排查习惯，把服务入口、SSH 终端、远程主机管理、实时监控和网络诊断连在一起，不用在多个应用之间来回切换。",
      feat1Title: "服务目录、域名资产与悬浮工作台",
      feat1Body: "按分类管理自建 Web 服务，支持 Authelia 门户登录与会话检查，并发探测 HTTP 延迟和 TLS 证书剩余天数；域名页通过 IANA 官方 RDAP 自动查询到期时间（不可用时回退 WHOIS），不足 14 天自动预警。",
      feat1Point1: "多标签内置工作台共享登录 Cookie，收起后变成贴边悬浮胶囊，随时在打开的管理面板和 SSH 会话之间切换。",
      feat1Point2: "支持按服务指定默认打开方式与桌面模式，工作台内置广告与追踪拦截、自定义 User-Agent 和按标签强制深色。",
      feat1Point3: "可从已有服务和 SSH 主机一键提取根域名，域名与主机资产直接同步到诊断工具目标选择器，排查时不用反复手输地址。",
      feat2Title: "原生 SSH 终端、多级跳板、指令模板与 SFTP",
      feat2Body: "内置纯 Dart SSH 协议栈与终端渲染器，支持多会话并发、最多 3 级 ProxyJump 跳板、TOFU 主机指纹校验和本地端口转发，并可开启前台保活通知防止切后台断连。",
      feat2Point1: "最多 3 级 ProxyJump 跳板链可在 SSH 终端、SFTP、本地端口转发与远程唤醒中继间直接复用，无需逐项重复配置。",
      feat2Point2: "常用指令库支持带默认值的变量模板，排查时选中模板、填入参数就能执行，搭配快捷按键条和会话日志导出，减少手机端手敲长命令。",
      feat2Point3: "复用同一 SSH 通道浏览 SFTP 目录书签，可直接在线编辑 512 KB 以内的配置文件，保存前可选自动生成 .bak 备份。",
      feat3Title: "无需装代理：管理容器、服务、定时任务与主机状态",
      feat3Body: "直接复用现有 SSH 连接操作远端 Linux 主机，不用在服务器上额外安装代理程序，在手机上就能排查容器、重载服务和查看主机状态。",
      feat3Point1: "支持启停与重启 Docker 容器、按关键词过滤实时日志和一键进入容器终端，也可直接管理 Systemd 服务并查看内存占用。",
      feat3Point2: "集中查看 Systemd Timers 与系统、用户 Crontab 定时任务，清晰显示下次执行倒计时与上次触发记录。",
      feat3Point3: "主机系统页集中展示发行版、内核、负载、内存与 Swap、磁盘挂载、监听端口和进程列表，点击磁盘分区即可直接打开 SFTP 或扫描大目录。",
      feat4Title: "Beszel 实时监控：秒级曲线、网络流量与容器指标",
      feat4Body: "直接复用内置工作台的登录态订阅 Beszel Hub 实时事件流，在前台每秒刷新服务器 CPU、内存、磁盘与上下行实时网速，切到后台自动暂停连接，节省电量与流量。",
      feat4Point1: "支持切换 1 分钟实时曲线和 1 小时至 30 天历史趋势，也可按需切换 10s / 30s / 60s 轮询或手动刷新。",
      feat4Point2: "用上下行双曲线展示实时网速与区间流量估算，并按资源占用排序列出各容器的 CPU、内存与网速。",
      feat4Point3: "每张主机卡片都带有 SSH、SFTP 和容器服务快捷入口，发现异常就能直接跳转处理。",
      topoHeading: "交互式局域网拓扑与随身网络诊断工具箱",
      topoLead: "自动读取本机活跃网卡、默认网关和网段前缀，并发扫描选定的 /24 子网，把局域网内的设备角色与开放端口画成可缩放、可拖动的拓扑图。",
      topoSpec1Title: "自动角色识别与端口直连",
      topoSpec1Desc: "根据探测结果自动识别默认网关、本机设备、虚拟化主机（8006）、NAS 存储（445 / 5001）、SSH 服务器、远程桌面（3389）与 Web 主机；点选任意设备，就能直接从底部栏打开 SSH 或工作台。",
      topoSpec2Title: "全套本地与在线排错工具",
      topoSpec2Desc: "除局域网拓扑外，还集成多解析器 DNS 与 DoH 对比、TCPing 端口延迟测速、TLS 证书链检查、WHOIS 与 RDAP 查询、Wake-on-LAN 远程唤醒以及支持自动带入目标地址的自定义在线工具。",
      galleryHeading: "全部实机界面预览",
      galleryLead: "所有截图均使用本地脱敏模拟数据截取，支持按功能模块和浅深色筛选，点击任意画面即可放大查看。",
      moduleFilterAria: "按模块筛选截图",
      modAll: "全部模块",
      modServices: "服务与工作台",
      modTerminal: "终端与 SFTP",
      modOps: "运维与监控",
      modNetwork: "拓扑、工具与安全",
      filterAria: "按主题筛选截图",
      filterAll: "全部主题",
      filterLight: "浅色",
      filterDark: "深色",
      countTemplate: "当前展示 {n} 屏",
      shot01: "服务目录与健康探测",
      shot02: "域名资产与 RDAP",
      shot03: "多标签内置工作台",
      shot04: "工作台功能菜单",
      shot05: "悬浮会话切换",
      shot06: "SSH 主机与 ProxyJump 跳板",
      shot07: "原生 SSH 终端",
      shot08: "常用指令模板",
      shot09: "SFTP 在线编辑器",
      shot10: "Docker 容器管理",
      shot11: "Docker 实时日志",
      shot12: "Systemd 服务管理",
      shot13: "Timers 与 Crontab 定时任务",
      shot14: "主机系统概览与磁盘挂载",
      shot15: "Beszel 实时监控总览",
      shot16: "网络流量与容器指标",
      shot17: "交互式局域网拓扑",
      shot18: "多解析器 DNS 与 DoH 对比",
      shot19: "TCPing 端口延迟测速",
      shot20: "TLS 证书链检查",
      shot21: "WHOIS 与 RDAP 查询",
      shot22: "远程唤醒（局域网与中继）",
      shot23: "8 色主题与安全隐私设置",
      shot24: "深色主题与加密备份",
      securityHeading: "零预置数据，密钥只留在本机",
      securityLead: "首次启动不附带任何预设地址或账号，所有密钥与密码只保存在当前设备，不经第三方云端同步。",
      sec1Title: "本地硬件级凭据存储",
      sec1Desc: "SSH 密码、OpenSSH 私钥、私钥口令、认证门户凭据与 SecureON 密码统一由 Android Keystore 加密保存。",
      sec2Title: "默认不含凭据的跨平台配置包",
      sec2Desc: "统一配置包采用开放的 schemaVersion 1 JSON 格式，默认不包含任何密钥；只有手动勾选后才会导出凭据，并支持使用 PBKDF2-HMAC-SHA256 与 AES-256-GCM 加密。",
      sec3Title: "应用锁、隐私窗口与日志脱敏",
      sec3Desc: "支持生物识别或系统锁屏解锁，并可开启 Android FLAG_SECURE 后台防截屏；应用内诊断日志会自动脱敏 Cookie、Token、密码和 PEM 私钥内容。",
      buildHeading: "从源码构建、Fork 定制或移植到 iOS",
      buildLead: "核心业务、纯 Dart SSH/SFTP 与终端渲染均基于 Flutter 3.50+ 与 Riverpod 3 跨平台编写。现已提供 Android 7.0+ 正式安装包，仓库也备齐了二次开发清单和 iOS 移植指南，欢迎社区或 AI 编程助手协作补齐 iOS 端。",
      resProfileTitle: "脱敏统一配置示例",
      resProfileDesc: "查看 schemaVersion 1 完整结构，快速导入或生成自己的环境配置。",
      resIosTitle: "iOS 移植指南与原生通道协议",
      resIosDesc: "逐项列出 Info.plist 权限键、各条 MethodChannel 协议与分阶段验收步骤，方便开发者或 AI 助手适配 iOS。",
      resContribTitle: "贡献指南与安全策略",
      resContribDesc: "了解项目架构约定、多语言生成方式、Fork 改包名步骤以及安全漏洞反馈渠道。",
      codeTitle: "本地构建与验证命令",
      copyCmd: "复制命令",
      copiedCmd: "已复制",
      codeNote: "未配置正式签名密钥库时，Release 构建会自动回退为本地 debug 签名，可直接编译安装。",
      footerLicense: "基于 GNU AGPL-3.0-or-later 开源，感谢 Flutter、Riverpod、dartssh2、xterm3 与 flutter_inappwebview 社区。",
      footerReleases: "下载发行版",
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
      pageTitle: "Pi Cloud | Open-source mobile server operations app",
      skipToMain: "Skip to main content",
      navLabel: "Primary navigation",
      navFeatures: "Features",
      navTopology: "LAN Topology",
      navGallery: "Screens",
      navSecurity: "Security",
      navBuild: "Build",
      langLabel: "Language switcher",
      switchToDark: "Switch to dark theme",
      switchToLight: "Switch to light theme",
      githubAria: "GitHub repository",
      heroTitle: "Mobile operations workspace for self-hosted servers",
      heroSubtitle: "Manage web services, a floating workbench, native SSH, SFTP, Docker, Systemd, Beszel monitoring, and interactive LAN topology in one app.",
      heroCta: "Download v1.0.0",
      heroPlatformPrefix: "Android APK available now. Built cross-platform on Flutter with a ",
      heroPlatformLink: "complete iOS porting guide",
      stageTabsAria: "Feature showcase",
      sceneServices: "Services & Probes",
      sceneDock: "Floating Workbench",
      sceneSsh: "SSH & ProxyJump",
      sceneSftp: "SFTP & Snippets",
      sceneOps: "Docker & Systemd",
      sceneSystem: "Schedules & System",
      sceneMonitor: "Beszel Monitor",
      sceneTopology: "LAN Topology",
      captionServices: "Organize self-hosted web apps by category with Authelia session state, concurrent HTTP latency probes, and TLS certificate checks.",
      captionDock: "Collapse the multi-tab browser into an edge-snapping dock with ad blocking, forced dark mode, and one-tap switching between web tabs and SSH.",
      captionSsh: "Connect over native SSH with up to 3-hop ProxyJump chaining, TOFU host-key verification, port forwarding tunnels, and accessory keys.",
      captionSftp: "Browse SFTP bookmarks and edit remote config files inline with line numbers, paired with parameterized command templates.",
      captionOps: "Control remote Docker containers, inspect streaming logs, and manage Systemd units over SSH without installing extra server agents.",
      captionSystem: "Review Systemd timers and Crontab schedules alongside host load, memory, disk mounts, listening ports, and running processes.",
      captionMonitor: "Reuse embedded browser cookies to subscribe to Beszel realtime SSE streams with live curves, network throughput, and container metrics.",
      captionTopology: "Scan active /24 subnets and map gateways, virtualization hosts, NAS storage, and web services onto a zoomable interactive canvas.",
      accentPickerAria: "Material 3 accent color preview",
      accentLegend: "Live app accent",
      featuresHeading: "Every routine operations workflow in one workspace",
      featuresLead: "Built around mobile incident triage so web portals, SSH sessions, agentless host controls, live metrics, and network diagnostics stay connected.",
      feat1Title: "Service catalog, domain registry, and floating workbench",
      feat1Body: "Group self-hosted web apps by category, manage Authelia portal sessions directly, and probe HTTP latency and TLS expiry concurrently. Track owned domains with official IANA RDAP lookup, WHOIS fallback, and 14-day expiry alerts.",
      feat1Point1: "Shared login cookies across the multi-tab browser, collapsible into an edge-snapping dock switching directly between web panels and SSH sessions.",
      feat1Point2: "Configure per-service open modes and desktop mode, with built-in ad and tracker blocking, custom User-Agent presets, and per-tab forced dark mode.",
      feat1Point3: "Extract apex domains from saved services and SSH hosts in one tap, and reuse saved domains and hosts directly inside the diagnostic tool pickers.",
      feat2Title: "Native SSH terminal, ProxyJump, snippets, and SFTP",
      feat2Body: "Pure-Dart SSH and terminal stack supporting concurrent sessions, up to 3-hop ProxyJump chains, TOFU host-key verification, local port forwarding tunnels, and an optional Android foreground keep-alive notification.",
      feat2Point1: "Reuse up to 3-hop ProxyJump chains across SSH terminals, SFTP, local port forwarding tunnels, and Wake-on-LAN relays without reconfiguring each tool.",
      feat2Point2: "Parameterized command snippets with default values, accessory keys, and session log export cut down repetitive typing during mobile troubleshooting.",
      feat2Point3: "Open SFTP bookmarks on the same channel and edit config files up to 512 KB inline, with optional automatic .bak backups before saving.",
      feat3Title: "Agentless remote ops: containers, services, schedules, and system status",
      feat3Body: "Operate remote Linux hosts over existing SSH channels without deploying extra server daemons, handling container triage, service reloads, and host checks from your phone.",
      feat3Point1: "Start, stop, restart, stream and filter Docker logs, or launch docker exec; control Systemd units and inspect memory usage.",
      feat3Point2: "Inspect Systemd timers alongside system and user Crontab schedules with next-run countdowns and last-run history.",
      feat3Point3: "Inspect OS specs, kernel, load averages, memory and swap, disk mounts, listening ports, and processes, with one-tap SFTP access and directory size scans.",
      feat4Title: "Beszel live monitoring: 1m curves, dual-curve network, and containers",
      feat4Body: "Subscribe to Beszel Hub realtime SSE feeds by reusing signed-in Workbench cookies, refreshing CPU, memory, disk, and bandwidth every second while visible and pausing off-screen.",
      feat4Point1: "Switch between 1-minute live curves and 1h to 30d history trends, or step down to 10s / 30s / 60s polling and manual refresh when needed.",
      feat4Point2: "Plot separate download and upload throughput curves with volume estimates and per-container CPU, memory, and network usage.",
      feat4Point3: "Deep-link directly from any host card into SSH, SFTP, or container and service management panels.",
      topoHeading: "Interactive LAN topology and portable network diagnostics",
      topoLead: "Detect active interfaces, default gateways, and subnet prefixes automatically, probe /24 subnets concurrently, and explore every discovered device on a zoomable, pannable topology canvas.",
      topoSpec1Title: "Automatic device role classification and port jump links",
      topoSpec1Desc: "Classifies gateways, your device, virtualization hosts (8006), NAS storage (445 / 5001), SSH servers, remote desktops (3389), and web hosts automatically; select any device to launch SSH or Workbench straight from its port bar.",
      topoSpec2Title: "Complete local and online diagnostic toolbox",
      topoSpec2Desc: "Includes multi-resolver DNS and DoH comparison, TCPing latency probing, TLS certificate chain inspection, WHOIS and RDAP lookups, Wake-on-LAN (LAN broadcast and SSH relay), and custom online tool templates.",
      galleryHeading: "All screens up close",
      galleryLead: "Every screenshot is captured against sanitized local mock backends. Filter by module or theme and select any screen for full-resolution inspection.",
      moduleFilterAria: "Filter screens by module",
      modAll: "All modules",
      modServices: "Services & Workbench",
      modTerminal: "SSH & SFTP",
      modOps: "Remote Ops & Monitor",
      modNetwork: "Topology, Tools & Security",
      filterAria: "Filter screens by theme",
      filterAll: "All themes",
      filterLight: "Light",
      filterDark: "Dark",
      countTemplate: "Showing {n} screens",
      shot01: "Service catalog and HTTP probes",
      shot02: "Domain registry and RDAP",
      shot03: "Built-in multi-tab workbench",
      shot04: "Workbench menu and ad blocker",
      shot05: "Floating dock switcher",
      shot06: "SSH hosts and ProxyJump",
      shot07: "Native SSH terminal",
      shot08: "Command snippets",
      shot09: "SFTP inline editor",
      shot10: "Docker container operations",
      shot11: "Docker streaming logs",
      shot12: "Systemd unit operations",
      shot13: "Timers and Crontab schedules",
      shot14: "Host system overview",
      shot15: "Beszel live monitor",
      shot16: "Network and container charts",
      shot17: "Interactive LAN topology",
      shot18: "Multi-resolver DNS and DoH",
      shot19: "TCPing latency probe",
      shot20: "TLS certificate chain",
      shot21: "WHOIS and RDAP lookup",
      shot22: "Wake-on-LAN and SSH relay",
      shot23: "8-color theme and privacy",
      shot24: "Dark mode and encrypted backup",
      securityHeading: "Zero hardcoded presets, strict local credential boundaries",
      securityLead: "Designed for self-hosted infrastructure so private keys, passwords, and session tokens stay on your device with no third-party sync relay.",
      sec1Title: "Hardware-backed local secret storage",
      sec1Desc: "SSH passwords, OpenSSH private keys, passphrases, portal credentials, and SecureON passwords are stored in Android Keystore.",
      sec2Title: "Portable backups without leaked secrets by default",
      sec2Desc: "Exports use a clean schemaVersion 1 JSON format with credentials omitted by default. When explicitly enabled, credentials can be encrypted with PBKDF2-HMAC-SHA256 and AES-256-GCM.",
      sec3Title: "App lock, privacy screen, and redacted logs",
      sec3Desc: "Supports biometric or device screen lock and Android FLAG_SECURE screenshot blocking. In-app diagnostic logs automatically redact cookies, tokens, passwords, and PEM keys.",
      buildHeading: "Build from source, fork, or port to iOS",
      buildLead: "Core business logic, Riverpod 3 state, pure-Dart SSH/SFTP, and terminal rendering are built cross-platform on Flutter 3.50+. Android 7.0+ releases are ready today, alongside rebranding docs and native iOS porting specs for contributors or AI coding agents.",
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
      footerReleases: "Releases",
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

  /** 当前界面预览区选中的模块筛选条件 */
  let activeModuleFilter = "all";

  /** 当前界面预览区选中的主题筛选条件 */
  let activeThemeFilter = "all";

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
  const galleryItems = Array.from(document.querySelectorAll(".gallery-item"));
  const galleryCount = document.getElementById("galleryCount");
  const lightbox = document.getElementById("shotLightbox");
  const lightboxImg = document.getElementById("lightboxImg");
  const lightboxTitle = document.getElementById("lightboxTitle");
  const lightboxCounter = document.getElementById("lightboxCounter");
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
   * 按模块与浅深色双维度刷新界面预览区显隐和计数
   */
  function applyGalleryFilters() {
    let visibleCount = 0;
    galleryItems.forEach((item) => {
      const matchModule = activeModuleFilter === "all" || item.dataset.module === activeModuleFilter;
      const matchTheme = activeThemeFilter === "all" || item.dataset.theme === activeThemeFilter;
      const hidden = !(matchModule && matchTheme);
      item.hidden = hidden;
      if (!hidden) {
        visibleCount += 1;
      }
    });

    galleryCount.textContent = I18N[currentLang].countTemplate.replace("{n}", String(visibleCount));
  }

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

    // 3. 同步主题色色块提示及全站截图替代文本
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

    // 4. 切换对应语言的外部文档链接并刷新动态展台、筛选计数与灯箱
    iosGuideLink.href = currentLang === "en"
      ? "https://github.com/ichenpipi/pi-cloud/blob/main/docs/ios-porting-guide.md"
      : "https://github.com/ichenpipi/pi-cloud/blob/main/docs/ios-porting-guide.zh-CN.md";

    readmeFooterLink.href = currentLang === "en"
      ? "https://github.com/ichenpipi/pi-cloud/blob/main/README.md"
      : "https://github.com/ichenpipi/pi-cloud/blob/main/README.zh-CN.md";

    renderScene(activeScene, false);
    applyGalleryFilters();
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

    // 2. 更新三屏设备预览图与场景说明文案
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

  // 绑定界面预览区的模块与主题双维度筛选
  document.querySelectorAll('input[name="gallery-module"]').forEach((input) => {
    input.addEventListener("change", () => {
      if (!input.checked) {
        return;
      }

      activeModuleFilter = input.value;
      applyGalleryFilters();
    });
  });

  document.querySelectorAll('input[name="gallery-theme"]').forEach((input) => {
    input.addEventListener("change", () => {
      if (!input.checked) {
        return;
      }

      activeThemeFilter = input.value;
      applyGalleryFilters();
    });
  });

  /**
   * 更新全屏截图灯箱中的图片、标题与序号
   *
   * @param {number} index 截图数组索引
   */
  function renderLightbox(index) {
    activeShotIndex = (index + SHOTS.length) % SHOTS.length;
    const item = SHOTS[activeShotIndex];
    const title = currentLang === "en" ? item.en : item.zh;
    const currentText = String(activeShotIndex + 1).padStart(2, "0");
    const totalText = String(SHOTS.length).padStart(2, "0");
    lightboxTitle.textContent = title;
    lightboxCounter.textContent = currentText + " / " + totalText;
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
