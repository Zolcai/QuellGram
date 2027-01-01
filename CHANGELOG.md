# Changelog

All notable changes to **QuellGram** are documented here.

## [2.2.0] — 2027-01-01

### Fixed & Improved
- **Two-Way Live Local Wi-Fi Auto-Sync (`LiveSyncManager`):** Scanning your **Laptop's QR code from Mobile** now **pushes all Mobile notes, habits, marks, and Pomodoro sessions TO the Laptop** via conflict-free Last-Write-Wins merging (`POST /api/sync`) instead of overwriting Mobile with an empty Laptop.
- **Instant Live Mirroring & Auto-Save:** Once paired, live sync stays active even after leaving `Link a Device`! Ticking a habit or editing a note on **Mobile** pushes within ~300ms to **Laptop**, and ticking on **Laptop** automatically updates **Mobile** within ~2s via revision polling (`GET /api/snapshot?rev=...`).
- **Hidden & Locked Note Safety:** Hidden notes never cross the network and local hidden notes are always preserved on merge. App-to-app sync preserves encrypted locked note payloads and titles without replacing them with `"Locked note"`.
- **Ask-Once Alarm & Notification Prompt:** Stopped calling `requestExactAlarmsPermission()` on every app open. Added a clean one-time **Enable Timer Alerts?** dialog with a **`Don't ask me again`** checkbox saved permanently.

## [2.1.0] — 2027-01-01

### Added
- **Live Camera Barcode / QR Scanner (`mobile_scanner`):** Added a sleek **Scan barcode / QR** button right on the `Link a Device` screen and inside the three-dot menu of **To-Do**, **Notes**, **Pomodoro**, **Progress**, and the **Tracker** toolbar.
- **Android, iOS & macOS Camera Scanning:** Animated corner reticle, gentle scan beam (respecting Animation switch & OS reduce-motion), torch toggle, switch camera button, and automatic Wi-Fi sync when scanning a direct local QR.
- **Windows Support:** Cleanly falls back to a friendly **Paste Wi-Fi link** sheet without camera plugin build errors.
- **Permissions:** Added Android `CAMERA` (optional hardware feature), iOS/macOS `NSCameraUsageDescription`, and macOS `com.apple.security.device.camera` entitlements.

## [2.0.0] — 2027-01-01

### Changed
- **Unified Brand Name (`QuellGram`):** Standardized the app display name, GitHub repository (`Zolcai/QuellGram`), website (`https://zolcai.github.io/QuellGram/`), deep-link scheme (`quellgram://pair`), installer filenames, and documentation to one single unique name with zero spelling mismatches.
- **New Tagline:** Added ***"Productivity to the Next Level"*** to the intro loading animation (both animated & static modes), website hero/metadata, README, and GitHub About description.

## [1.1.0] — 2027-01-01

### Added
- **Link a Device (all 4 platforms):** Consent-first QR pairing accessible from the three-dot menu in To-Do, Notes, Pomodoro, Progress, and the Tracker toolbar.
- **Direct Local Wi-Fi Sync:** Temporary embedded HTTP companion server with ephemeral 256-bit key, constant-time authentication, 2-minute auto-expiry, instant revoke, and local pull sync (`http://192.168.x.x:PORT/...`). Hidden notes are strictly excluded from snapshots and preserved on the receiving device.
- **Tutorial Step 8:** Animated beginner guide covering Link a Device.
- **Platform Readiness:** Android `INTERNET`, `ACCESS_NETWORK_STATE`, and `quellgram://pair` deep link; iOS `NSLocalNetworkUsageDescription` + `quellgram://` URL scheme; macOS URL scheme + `network.server` & `network.client` entitlements in Debug and Release builds.
- **Official Website & Dedicated `link.html`:** Consent-gated QR pairing page, app-matched 5-tab web companion view, circular `ⓘ` install-guide modals for all four downloads, Privacy Policy & Terms modals, `robots.txt`, `sitemap.xml`, `_headers`, and `SoftwareApplication` JSON-LD.
- **Community & Documentation:** Flagship `README.md` with worked examples & FAQ, `SECURITY.md`, `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, and structured Issue/PR templates.

### Fixed
- Active QR status row overflow on narrow mobile screens and large font scales inside `LinkDeviceScreen`.
- Mobile `#downloads` grid overflow and single-line `COPY SHA` wrapping on the website.
- Header CTA text contrast, opaque mobile drawer/dock, and inactive companion card hiding on `link.html`.

## [1.0.0] — 2026-12-31

### Added
- Initial offline-first release for **Android**, **Windows (x64)**, **macOS**, and **iOS (unsigned IPA)**.
- Five synced sections: **To-Do List** (optional scheduled times, `MO–SU` codes, 7,296 MDI icons), **Monthly Habit Tracker** (portrait & landscape, leap years, split postponed boxes, flame feather, reflection report), **Encrypted Notes** (rich editor, safe categories, trash restore, lock & hidden vault), **Pomodoro** (3D split-flap flip clock, 4 modes, custom photo themes, Maximize mode), and **Monthly Progress** (daily/monthly charts, 4-stage Phoenix growth, 3-dot settings hub).
- Salted **PBKDF2-HMAC-SHA256** PIN hashing wrapping a 256-bit DEK with **AES-256-GCM** encryption and offline `.grove` backup export/import.
- 3-second skippable sky-rise Phoenix loading screen and animated 7-step first-time tutorial.
- Automated 4-platform GitHub Actions release pipeline bundling all required MSVC 14.52 x64 runtime DLLs for Windows.
