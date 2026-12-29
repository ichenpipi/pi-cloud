# Changelog

All notable changes to Pi Cloud are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-12-29

### Added

- Initial open-source release under `AGPL-3.0-or-later`.
- **Service Catalog and Domains**: Categorized web service catalog with drag-and-drop reordering, concurrent HTTP and HTTPS TLS certificate probing, category-level Authelia session management, and domain asset registry with IANA RDAP / WHOIS refresh.
- **Floating Multi-Tab Workbench**: Single-mounted Android TLHC WebView with native KeepAlive tab caching, draggable floating dock, built-in ad and tracker blocking with per-site allowlists, custom User-Agent presets, per-tab dark mode, and Android 11+ asymmetric IME insets handling.
- **SSH Terminal, SFTP, and Remote Operations**: Multi-session `dartssh2` + `xterm3` terminal, up to 3-hop ProxyJump chaining, Keystore-encrypted credentials, TOFU host fingerprints, command snippet templates, local port forwarding tunnels, SFTP file browser and text editor, agentless Docker/Systemd/Cron/System panels, and optional foreground keep-alive notification.
- **Beszel Monitoring**: Live `/api/realtime` SSE stream (1-second foreground refresh), historical trend charts (`1m` to `30d`), container resource metrics, and SSH/SFTP deep links.
- **Network Diagnostics Toolbox**: TCPing, multi-resolver DNS / DoH comparison, TLS certificate inspector, LAN topology scanner with upstream gateway discovery, RDAP / WHOIS lookup, Wake-on-LAN (local UDP and SSH relay), customizable online tools, and redacted diagnostic logs.
- **Portable Configuration (`schemaVersion: 1`)**: Platform-neutral JSON backup and restore with optional plaintext or `PBKDF2-HMAC-SHA256` + `AES-256-GCM` encrypted credentials export, plus full Simplified Chinese and English localization.
