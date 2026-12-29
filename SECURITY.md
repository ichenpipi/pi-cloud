# Security Policy

## Security Model and Boundaries

Pi Cloud manages sensitive server infrastructure credentials locally on Android. Its design enforces the following security boundaries:

- **Zero Bundled Infrastructure**: The app contains no hardcoded domains, IPs, server presets, or default credentials.
- **Keystore-Backed Secret Storage**: SSH passwords, OpenSSH private keys, key passphrases, authentication portal passwords, Wake-on-LAN SecureON passwords, and the biometric app-lock toggle are stored in Android Keystore via `flutter_secure_storage` rather than plain JSON files.
- **Encrypted Profile Exports**: Unified profile exports (`schemaVersion: 1`) exclude all secrets by default. When a user explicitly enables credential export with a passphrase, the `credentials` block is encrypted natively via Android `javax.crypto` using `PBKDF2-HMAC-SHA256` (120,000 iterations, random 16-byte salt) and `AES-256-GCM` (random 12-byte IV, 128-bit authentication tag).
- **Redacted Diagnostic Logs**: `AppLogger` automatically redacts passwords, tokens, authorization headers, cookies, and PEM private key blocks before displaying or exporting diagnostic logs.
- **Cleartext HTTP Traffic (`usesCleartextTraffic="true"`)**: Enabled intentionally so operators can access self-hosted LAN routers, internal dashboards, and localhost SSH port-forwarding tunnels (`http://127.0.0.1:<port>/`). External services should always use HTTPS.
- **SSH Host Key Verification**: SSH connections apply Trust On First Use (TOFU) SHA-256 host key fingerprint pinning and alert the user on fingerprint changes.

## Supported Versions

Security fixes are applied to the latest release on the `main` branch.

| Version | Supported |
| :--- | :--- |
| `1.0.x` | Yes |

## Reporting a Vulnerability

Please **do not** disclose security vulnerabilities in public GitHub issues.

1. Use GitHub's private vulnerability reporting feature under the **Security** tab of <https://github.com/ichenpipi/pi-cloud> (if enabled), or contact the maintainer directly via the email listed in Git commits.
2. Include a clear description of the vulnerability, affected files or versions, reproduction steps, and potential impact.
3. You can expect an acknowledgment within 7 days and a coordinated disclosure timeline once a fix is verified.
