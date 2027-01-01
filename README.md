<div align="center">

<img src="docs/assets/quiet_gram_logo.jpg" alt="Quiet Gram logo" width="112" />

# Quiet Gram

**A calm, fully offline productivity app for Android, Windows, macOS, and iOS.**  
*Habits, Monthly Tracker, Encrypted Notes, 3D Flip-Clock Pomodoro, and Consent-First Local Wi-Fi Sync.*

[![Latest Release](https://img.shields.io/github/v/release/Zolcai/QuiteGram?color=1F3D2B&label=Release)](https://github.com/Zolcai/QuiteGram/releases/latest)
[![Platforms](https://img.shields.io/badge/Platforms-Android%20%7C%20Windows%20%7C%20macOS%20%7C%20iOS-C8B48A?labelColor=1F3D2B)](#downloads-v110)
[![Flutter](https://img.shields.io/badge/Built%20with-Flutter%20%2F%20Dart-4A90C2?labelColor=0D1712)](https://flutter.dev)
[![Tests](https://img.shields.io/badge/Tests-26%20passing-4FC07B?labelColor=0D1712)](#build-from-source)
[![Offline](https://img.shields.io/badge/Privacy-100%25%20Offline-1F3D2B)](#security--encryption)
[![Website](https://img.shields.io/badge/Website-Live-C8B48A?labelColor=0D1712)](https://zolcai.github.io/QuiteGram/)

[Downloads](#downloads-v110) &middot; [Features](#features) &middot; [Screenshots](#screenshots) &middot; [Examples](#examples) &middot; [Link a Device](#link-a-device-local-wi-fi) &middot; [Security](#security--encryption) &middot; [FAQ](#faq)

</div>

---

**Quiet Gram** *(also searched as **QuietGram**, **QuiteGram**, or **Quite Gram** by **Zolcai**)* combines the five daily tools most people install separately — a timed To-Do list, a paper-style Monthly Habit Tracker, encrypted Notes, a mechanical flip-clock Pomodoro timer, and Monthly Progress charts — inside one distraction-free app that keeps **100% of your data on your own hardware**.

- **Official Website:** https://zolcai.github.io/QuiteGram/
- **Link a Device Page:** https://zolcai.github.io/QuiteGram/link.html
- **All Releases:** https://github.com/Zolcai/QuiteGram/releases

## Why Quiet Gram?

| Feature | Quiet Gram | Typical Productivity Apps |
| :--- | :---: | :---: |
| Works completely offline | **Yes** | Often cloud-dependent |
| Account or sign-up required | **No** | Usually required |
| Ads, trackers, or telemetry | **Zero** | Common |
| Habit tracker auto-synced with To-Do | **Two-way live sync** | Usually separate apps |
| Hidden & AES-256-GCM encrypted notes | **Built in** | Rare or paid add-on |
| Cross-device sync over local Wi-Fi QR | **Yes (zero cloud)** | Cloud servers only |
| Android, Windows, macOS & iOS builds | **All four** | Often mobile-only |

---

## Screenshots

| Loading Screen | 8-Step Tutorial | To-Do List |
| :---: | :---: | :---: |
| ![Quiet Gram loading screen](docs/screenshots/01_splash.png) | ![Quiet Gram interactive beginner tutorial](docs/screenshots/02_tutorial.png) | ![Quiet Gram To-Do List with MO-SU day strip](docs/screenshots/03_todo.png) |

| Notes | Pomodoro Flip Clock | Monthly Progress |
| :---: | :---: | :---: |
| ![Quiet Gram encrypted notes grid](docs/screenshots/05_notes.png) | ![Quiet Gram 3D split-flap Pomodoro timer](docs/screenshots/06_pomodoro.png) | ![Quiet Gram monthly progress charts and Phoenix growth](docs/screenshots/07_progress.png) |

### Monthly Habit Tracker (Landscape & Portrait)

![Quiet Gram Monthly Habit Tracker in landscape](docs/screenshots/04_tracker.png)

---

## Downloads (`v1.1.0`)

All binaries are compiled automatically on GitHub Actions with verifiable SHA-256 checksums.

| Platform | File | Size | SHA-256 | Notes |
| :--- | :--- | :---: | :--- | :--- |
| **Android** | [`QuietGram-release.apk`](https://github.com/Zolcai/QuiteGram/releases/download/v1.1.0/QuietGram-release.apk) | `65.5 MiB` | `e63568b9eaa67e9e1d5231db5bcfa6626d6b5aaa85a96c2046958ff1c74fc7d5` | Direct APK (debug keystore) |
| **Windows (x64)** | [`QuietGram-windows-x64.zip`](https://github.com/Zolcai/QuiteGram/releases/download/v1.1.0/QuietGram-windows-x64.zip) | `16.5 MiB` | `51a5b085321212b51d04d417d73b9f46866c1869112f5d1c4aadf6c070e50105` | Portable ZIP (not APK); VC++ DLLs bundled |
| **macOS** | [`QuietGram-macos.zip`](https://github.com/Zolcai/QuiteGram/releases/download/v1.1.0/QuietGram-macos.zip) | `26.4 MiB` | `4df7239f9b1bd18f0e3eecc2dea6304d542194279de09832bf5a3f8d0b41e18d` | Unzip & move `Quiet Gram.app` to Applications |
| **iOS (unsigned)** | [`QuietGram-ios-unsigned.ipa`](https://github.com/Zolcai/QuiteGram/releases/download/v1.1.0/QuietGram-ios-unsigned.ipa) | `13.5 MiB` | `e7fd451ba6d57efae6925544f8bd910b65d9d77687295f26bccd69a6a271cc80` | Sideload with AltStore, Sideloadly, or Xcode |

Each download also has a matching `.sha256` file on the [v1.1.0 Release page](https://github.com/Zolcai/QuiteGram/releases/tag/v1.1.0).

---

## Features

- **To-Do List** — Daily habits and one-off tasks with optional scheduled times (sorted chronologically), repeat schedules (`Daily`, `MO–FR`, custom `MO–SU`, monthly, once), searchable Material Design Icons picker (`7,296` icons), per-item colour wheel, search, filter, calendar jump, and one-tap *Mark all done*.
- **Monthly Habit Tracker** — Every habit added in To-Do mirrors automatically (tasks stay in To-Do). Supports portrait and landscape rotation, fixed habit names while dates scroll, exact month lengths including leap years, split boxes for postponed days, flame feather at `100%`, monthly reflection report, notes box, and editable motto/quote.
- **Notes** — Two-column responsive card grid, safe categories (deleting a category keeps its notes), sorting (edited, created, title, colour), rich formatting editor (bold, italic, underline, fonts, size, alignment, highlight, text colour, lists, checklists, note colour), trash with restore, pinning, locked notes (PIN/biometrics, preview hidden), and hidden notes excluded from lists, search, and sync.
- **Pomodoro** — Monochrome mechanical 3D split-flap flip clock (`MM | SS`, or `HH | MM | SS` for `1h+` timers) with `25 / 5 / 15` defaults, four modes (`Pomodoro`, `Stopwatch`, `Countdown`, `Intervals`), tags, session history, optional habit/task link, preset and custom photo themes with automatic contrast colour, local notifications, and pure-focus landscape Maximize mode.
- **Monthly Progress** — Daily and monthly completion charts, Pomodoro focus totals, editable quote, four-stage Phoenix growth (`Ashes -> Egg -> Chick -> Phoenix`), and a three-dot menu for Dark/Light theme, Animation toggle, Hidden Notes, Link a Device, Change PIN, section colour, and encrypted `.grove` backup.
- **Link a Device (Local Wi-Fi Sync)** — Available from the three-dot menu across To-Do, Notes, Pomodoro, Progress, and the Tracker toolbar on all four platforms. Never generates a barcode until you confirm.
- **Brand & Motion** — Uses the original Quiet Gram geometric logo and Phoenix artwork across a skippable 3-second sky-rise loading screen, an 8-step animated beginner tutorial, and subtle section accents. Respects both the in-app Animation switch and the OS reduce-motion setting.

---

## Examples

### 1. Shared Status System & Completion `%` Math

Tap any circle in To-Do or square in Monthly Tracker to cycle:

```text
Empty -> Green tick (Done) -> Red cross (Not done) -> Yellow dash (Skip today) -> Blue dot (Repeat next day) -> Empty
```

Formula:

```text
Completion % = Done / (Done + Not done + Unmarked past entries)
```

*Worked example for one daily habit from Monday to Thursday (today is Thursday):*

| Day | Mark | Counted in score? |
| :--- | :--- | :--- |
| `MO` | Green tick (Done) | Yes — numerator & denominator |
| `TU` | Yellow dash (Skip today) | No — rest day, zero penalty |
| `WE` | Red cross (Not done) | Yes — denominator only |
| `TH` | Green tick (Done) | Yes — numerator & denominator |

Result: `2 / (2 + 1 + 0) = 66.7%` (rounds to **`67%`**).  
If a day is marked **Blue dot (Postpone)**, that habit appears **twice the next day** (split cell in Tracker, never more than two stacked), and triggers only when left selected.

---

### 2. Windows Quick Install & Relaunch (PowerShell)

Never run `QuietGram.exe` from inside the unextracted `.zip` file. After downloading `QuietGram-windows-x64.zip`, paste this into **PowerShell** to unblock, extract to `%LOCALAPPDATA%\QuietGram`, and launch:

```powershell
$z = Get-Item "$HOME\Downloads\QuietGram-windows-x64*.zip" | Sort-Object LastWriteTime -Descending | Select-Object -First 1; Unblock-File $z; Remove-Item "$env:LOCALAPPDATA\QuietGram" -Recurse -Force -ErrorAction SilentlyContinue; Expand-Archive $z "$env:LOCALAPPDATA\QuietGram" -Force; $exe = Get-ChildItem "$env:LOCALAPPDATA\QuietGram" -Filter "QuietGram.exe" -Recurse | Select-Object -First 1; Start-Process $exe.FullName -WorkingDirectory $exe.DirectoryName
```

To re-open Quiet Gram later:

```powershell
$exe = Get-ChildItem "$env:LOCALAPPDATA\QuietGram" -Filter "QuietGram.exe" -Recurse | Select-Object -First 1; Start-Process $exe.FullName -WorkingDirectory $exe.DirectoryName
```

See [docs/WINDOWS_INSTALL.md](docs/WINDOWS_INSTALL.md) for manual extraction, troubleshooting, and [`scripts/windows/Install-QuietGram.ps1`](scripts/windows/Install-QuietGram.ps1) (adds a Desktop shortcut).

---

### 3. macOS First-Launch Gatekeeper Fix

Unzip `QuietGram-macos.zip`, drag **Quiet Gram.app** to **Applications**, then Control-click → **Open** → **Open**. If macOS still flags it as damaged or unverified:

```bash
xattr -dr com.apple.quarantine "/Applications/Quiet Gram.app"
```

---

### 4. Verify Any Download with SHA-256

**Windows (PowerShell):**

```powershell
Get-FileHash "$HOME\Downloads\QuietGram-windows-x64.zip" -Algorithm SHA256
```

**macOS / Linux:**

```bash
shasum -a 256 QuietGram-macos.zip
# or on Linux / Termux:
sha256sum QuietGram-release.apk
```

Compare the output hash against the [Downloads table](#downloads-v110) above.

---

### 5. Link a Device (Local Wi-Fi)

1. Open Quiet Gram on any device → tap **`⋮`** (To-Do, Notes, Pomodoro, or Progress) or **Link** (Tracker) → select **Link a Device** (or open https://zolcai.github.io/QuiteGram/link.html).
2. Confirm ***"Do you want to generate the barcode to connect to this device?"*** — no barcode exists until you tap **Yes, generate barcode**.
3. The app creates a temporary **2-minute, 256-bit key** placed strictly inside the URL fragment (`#`):

```text
# Web / App handoff QR (key never sent to web servers)
https://zolcai.github.io/QuiteGram/link.html#pair=1&code=QG-7K4M-9P2X&key=<64-hex-chars>&t=1798765432

# Direct offline Wi-Fi QR (works with zero internet access)
http://192.168.1.24:48210/#pair=1&code=QG-7K4M-9P2X&key=<64-hex-chars>&t=1798765432
```

4. Scan with your phone camera (opens Quiet Gram if installed, or the web companion with **Sync ON**), or paste the Direct Wi-Fi Link inside **Connect to another device** to mirror habits, marks, tracker reflections, categories, non-hidden notes, and Pomodoro records directly over your Wi-Fi.

---

## Security & Encryption

- **First-use PIN:** Hashed with salted **PBKDF2-HMAC-SHA256** to wrap a 256-bit data encryption key (DEK). Never stored as plain text.
- **Locked & Hidden Notes:** Encrypted on-device with **AES-256-GCM**. Hidden notes never appear in lists, search, or Link snapshots, and are preserved on the receiving device during sync.
- **Encrypted Backups:** Export and restore offline `.grove` backup archives anytime.
- **Local Pairing Safety:** Constant-time token verification, 2-minute expiry, instant socket shutdown on revoke or exit, and URL-fragment-only keys.

> **Important:** Because Quiet Gram holds zero keys on any server, forgetting your PIN may permanently prevent unlocking locked or hidden notes. Keep periodic `.grove` backups.

Read the full policy in [SECURITY.md](SECURITY.md).

---

## Project Structure

```text
.github/
  ISSUE_TEMPLATE/              Structured bug & feature report forms
  PULL_REQUEST_TEMPLATE.md     PR verification checklist
  workflows/release.yml        4-platform parallel CI build & release publisher
docs/
  index.html / styles.css      Editorial Quiet Gram website & install modals
  link.html / link.js          Consent-first QR pairing & app-matched web view
  qr.js                        Zero-dependency pure-JS ISO/IEC 18004 QR encoder
  screenshots/                 Real captures rendered from Flutter widgets
  WINDOWS_INSTALL.md           Step-by-step Windows install & troubleshooting
lib/
  app.dart                     Root app shell and splash/tutorial gating
  main.dart                    Orientation, notifications, DB & state startup
  core/
    brand/                     Logo & layered Phoenix mascot widgets
    data/                      SQLite database, models & status engine
    security/                  PBKDF2 / AES-256-GCM crypto & PIN controller
    services/                  Encrypted backup & local notifications
    state/                     Unified offline AppState (Provider)
    theme/                     Dark/light themes & luminance contrast helpers
    widgets/                   Adaptive shell, gradient dock & status glyphs
  features/
    link/                      Consent-first Link a Device QR & local Wi-Fi sync
    notes/                     Notes grid, editor, categories, trash & vault
    pomodoro/                  3D flip clock, timer modes, settings & themes
    progress/                  Charts, Phoenix growth stages & 3-dot hub
    security/                  PIN setup, unlock & change screen
    settings/                  Encrypted .grove backup export/import sheet
    splash/                    3-second skippable sky-rise Phoenix splash
    todo/                      Timed daily list, editor & 7,296 MDI icon picker
    tracker/                   Portrait & landscape monthly habit tracker
    tutorial/                  8-step animated first-time beginner guide
scripts/windows/               PowerShell installer & Desktop shortcut script
test/                          26 unit & widget tests across all sections
```

---

## Build from Source

Prerequisites:
- Flutter SDK (`3.47+` / Dart `^3.14.0`)
- Android SDK (API 37 `compileSdk`, `minSdk` 23) + Java 17+ for Android builds
- Visual Studio Build Tools (Windows) or Xcode (macOS / iOS)

```bash
# Install dependencies, analyze, and run all 26 tests
flutter pub get
flutter analyze --no-fatal-infos
flutter test --timeout=30s

# Build release artifacts
flutter build apk --release                 # Android
flutter build windows --release             # Windows x64
flutter build macos --release               # macOS
flutter build ios --release --no-codesign   # Unsigned iOS IPA
```

Pushing a version tag (for example `v1.1.0`) or manually triggering `.github/workflows/release.yml` builds all four platforms in parallel and attaches the installers + `.sha256` checksums to the GitHub Release.

---

## FAQ

<details>
<summary><strong>Is Quiet Gram free and completely offline?</strong></summary>
Yes. Quiet Gram has no subscriptions, no ads, no accounts, and no cloud backend. All habits, notes, focus sessions, and settings live locally in SQLite on your device.
</details>

<details>
<summary><strong>Why are Quiet Gram, QuietGram, QuiteGram, and Quite Gram all mentioned?</strong></summary>
The app's display name is <strong>Quiet Gram</strong>, and the repository URL uses <code>Zolcai/QuiteGram</code>. People commonly search any of those spellings.
</details>

<details>
<summary><strong>Why do Windows SmartScreen or macOS Gatekeeper warn on first launch?</strong></summary>
Open independent builds aren't signed with paid EV code-signing or Apple notarization certificates. Use the SHA-256 checksums above to verify the exact file built by GitHub Actions, then extract/approve once.
</details>

<details>
<summary><strong>Does Link a Device upload my notes to GitHub or any server?</strong></summary>
No. GitHub Pages only serves static HTML/CSS/JS files. The pairing key sits inside the URL fragment (<code>#pair=1...</code>) which browsers never send over HTTP. Data transfers only between devices on your own local Wi-Fi network when you confirm.
</details>

<details>
<summary><strong>What happens if I forget my PIN?</strong></summary>
Locked and hidden notes are encrypted using a key derived from your PIN. Because no copy of your PIN leaves your device, forgotten PINs cannot be reset or recovered by anyone.
</details>

---

## Roadmap

- Optional camera QR scanning directly inside Android & iOS builds (alongside paste/deep-link sync)
- Automatic encrypted `.grove` backup reminders
- Windows local toast notifications for Pomodoro completions
- Signed Play Store & notarized desktop installers

---

## Community & Contributing

If Quiet Gram helps you build calmer daily habits, consider leaving a **star** so more people looking for offline productivity tools can find it.

- Report bugs or suggest features via [GitHub Issues](https://github.com/Zolcai/QuiteGram/issues)
- Review [CONTRIBUTING.md](CONTRIBUTING.md), [CHANGELOG.md](CHANGELOG.md), and [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)
- Read security & disclosure details in [SECURITY.md](SECURITY.md)

<div align="center">
  <br />
  <img src="docs/assets/phoenix_full.png" alt="Quiet Gram Phoenix emblem" width="56" />
  <p><sub><em>Rise from the ashes like a Phoenix.</em> &copy; 2026&ndash;2027 Quiet Gram</sub></p>
</div>
