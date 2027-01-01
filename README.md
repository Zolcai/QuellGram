# Quiet Gram

**Quiet Gram** (also searched as **QuietGram**, **QuiteGram**, or **Quite Gram** by **Zolcai**) is a fully offline productivity app built with Flutter for **Android, Windows, macOS, and unsigned iOS**. All data stays on your own devices with no accounts, ads, analytics, cloud servers, or AI features.

- **Official Website & Web Link Page:** https://zolcai.github.io/QuiteGram/
- **Link a Device Page (consent-first QR):** https://zolcai.github.io/QuiteGram/link.html
- **Downloads (Releases):** https://github.com/Zolcai/QuiteGram/releases

## Screenshots

| Loading | Tutorial | To-Do List |
| :---: | :---: | :---: |
| ![Loading screen](docs/screenshots/01_splash.png) | ![First-time tutorial](docs/screenshots/02_tutorial.png) | ![To-Do List](docs/screenshots/03_todo.png) |

| Notes | Pomodoro | Monthly Progress |
| :---: | :---: | :---: |
| ![Notes](docs/screenshots/05_notes.png) | ![Pomodoro](docs/screenshots/06_pomodoro.png) | ![Monthly Progress](docs/screenshots/07_progress.png) |

### Monthly Habit Tracker (Landscape)

![Monthly Habit Tracker](docs/screenshots/04_tracker.png)

## Features

- **To-Do List**: Daily habits and tasks with optional scheduled times (sorted chronologically), repeat schedules (daily, MO-FR, weekly MO-SU, monthly, once), searchable Material Design Icons picker, per-item colour wheel, date strip, search, filter, calendar jump, and one-tap Mark all done.
- **Shared Status System**: Tap any circle or cell to cycle `Empty -> Done (green tick) -> Cancel / Not done (red cross) -> Skip today (yellow dash) -> Repeat next day (blue dot) -> Empty`. Blue-dot postpone only applies when left selected and stacks at most two copies on the next day. Completion `% = Done / (Done + Not done + Unmarked past)`.
- **Monthly Tracker**: Habits auto-sync both ways with To-Do (tasks stay in To-Do). Supports portrait and landscape rotation, fixed habit names while dates scroll, exact month lengths including leap years, split cells for postponed days, flame feather at 100%, monthly report, notes, and editable motto/quote.
- **Notes**: Two-column responsive card grid with categories (deleting a category keeps its notes), sorting, rich text editor (bold, italic, underline, fonts, size, alignment, highlight, text colour, lists, checklists, note colour), trash with restore, pinning, locked notes (PIN/biometrics, no preview), and hidden notes excluded from normal lists and search.
- **Pomodoro**: Mechanical 3D split-flap flip clock (`MM | SS`, or `HH | MM | SS` for durations of 1 hour or more), defaults `25 / 5 / 15` minutes, four modes (Pomodoro, Stopwatch, Countdown, Intervals), tags, session history, optional habit/task link, monochrome default plus preset and custom photo themes with auto-contrast font colour, local notifications, and a pure-focus landscape maximize mode (tap for controls, double-tap to pause/resume).
- **Monthly Progress**: Daily and monthly completion charts, Pomodoro focus time, editable quote, four-stage Phoenix growth (ashes, egg, chick, full Phoenix), and a three-dot menu for Dark/Light theme, Animation toggle, Hidden Notes, Link a Device, Change PIN, section colour, and encrypted backup.
- **Link a Device (Local Wi-Fi Sync)**: Available inside the three-dot menu across To-Do, Notes, Pomodoro, Progress, and the Tracker toolbar on all four platforms. Asks *"Do you want to generate the barcode to connect to this device?"* before generating a temporary 2-minute 256-bit key in the URL fragment (`#pair=1...`), hosts a temporary local Wi-Fi companion server when confirmed, supports pulling snapshots directly between Quiet Gram devices over Wi-Fi, and strictly excludes hidden notes.
- **Brand & Onboarding**: Uses the exact Quiet Gram logo (safe-area adaptive icon) and Phoenix mascot artwork across a 3-second skippable sky-rise loading screen, an eight-step animated first-time tutorial (replayable from To-Do Help), and subtle per-section accents. Respects the in-app Animation switch and OS reduce-motion settings.
- **Security & Backup**: First-use PIN hashed with salted PBKDF2-HMAC-SHA256 wrapping a 256-bit DEK; locked and hidden notes are encrypted with AES-256-GCM. Supports encrypted offline `.grove` backup export and import. Note: forgetting the PIN may result in permanent loss of locked and hidden notes.

## Project Structure

```text
docs/                          Quiet Gram website, link.html QR flow & screenshots
lib/
  app.dart                     Root app shell and splash/tutorial gating
  main.dart                    Orientation, notifications, DB and state startup
  core/
    brand/                     Logo and layered Phoenix mascot widgets
    data/                      SQLite database, models, and status engine
    security/                  PBKDF2/AES-256-GCM crypto and PIN/biometric state
    services/                  Encrypted backup and local notifications
    state/                     Unified offline AppState (Provider)
    theme/                     Dark/light themes and luminance contrast helpers
    widgets/                   Adaptive shell, gradient dock, colour wheel, status glyphs
  features/
    link/                      Consent-first Link a Device QR flow & local Wi-Fi sync
    notes/                     Notes grid, editor, categories, trash, hidden vault
    pomodoro/                  3D flip clock, timer controller, settings, stats, themes
    progress/                  Daily/monthly charts, Phoenix stages, settings menu
    security/                  PIN setup/unlock/change screen
    settings/                  Encrypted backup export/import sheet
    splash/                    3-second sky-rise Phoenix loading screen
    todo/                      Daily list, item editor, searchable MDI icon picker
    tracker/                   Portrait/landscape monthly habit tracker
    tutorial/                  One-time animated 8-step beginner guide
test/                          Widget and unit tests across all sections
assets/
  fonts/                       Bundled Material Design Icons webfont
  images/                      Logo and layered Phoenix artwork
```

## Setup

Prerequisites:
- Flutter SDK (`3.47+` / Dart `^3.14.0` used here)
- Android SDK (API 37 `compileSdk`, `minSdk` 23, NDK/build-tools installed)
- Java 17+

Install dependencies and check code:

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test --timeout=30s
```

## Windows Quick Install & Launch

After downloading `QuietGram-windows-x64.zip` from [Releases](https://github.com/Zolcai/QuiteGram/releases), open **PowerShell** and run:

```powershell
$z = Get-Item "$HOME\Downloads\QuietGram-windows-x64*.zip" | Sort-Object LastWriteTime -Descending | Select-Object -First 1; Unblock-File $z; Remove-Item "$env:LOCALAPPDATA\QuietGram" -Recurse -Force -ErrorAction SilentlyContinue; Expand-Archive $z "$env:LOCALAPPDATA\QuietGram" -Force; $exe = Get-ChildItem "$env:LOCALAPPDATA\QuietGram" -Filter "QuietGram.exe" -Recurse | Select-Object -First 1; Start-Process $exe.FullName -WorkingDirectory $exe.DirectoryName
```

To re-open it later:

```powershell
$exe = Get-ChildItem "$env:LOCALAPPDATA\QuietGram" -Filter "QuietGram.exe" -Recurse | Select-Object -First 1; Start-Process $exe.FullName -WorkingDirectory $exe.DirectoryName
```

See [docs/WINDOWS_INSTALL.md](docs/WINDOWS_INSTALL.md) for manual extract steps, troubleshooting, and [`scripts/windows/Install-QuietGram.ps1`](scripts/windows/Install-QuietGram.ps1) (creates a Desktop shortcut automatically).

## Build Release Artifacts

```bash
# Android APK
flutter build apk --release

# Windows x64 (run on Windows)
flutter build windows --release

# macOS app (run on macOS)
flutter build macos --release

# Unsigned iOS IPA (run on macOS)
flutter build ios --release --no-codesign
```

Pushing a version tag (e.g. `v1.1.0`) or manually triggering `.github/workflows/release.yml` in the **Actions** tab builds all four platforms in parallel and attaches them to the GitHub Release:
- `QuietGram-release.apk` — Android (signed with default debug keystore; configure `android/key.properties` before Play Store distribution)
- `QuietGram-windows-x64.zip` — Windows x64 (`QuietGram.exe`)
- `QuietGram-macos.zip` — macOS (`Quiet Gram.app`; right-click > Open if Gatekeeper prompts)
- `QuietGram-ios-unsigned.ipa` — iOS unsigned (sideload via AltStore / Sideloadly or re-sign in Xcode with an Apple Developer certificate)

The current `android/settings.gradle.kts` and `android/build.gradle.kts` include Google's Maven Central mirror to avoid HTTP 429 rate limiting in restricted build environments.

## Notes on Incomplete Items

- Android release signing uses the debug keystore by default; iOS builds are unsigned because no Apple Developer certificate is committed.
- Windows local notifications are currently skipped (Pomodoro still runs accurately in-app); macOS, iOS, and Android local notifications are enabled.
- Internal package/file identifiers retain `grove_app` / `grove_offline.db` / `.grove` for backward compatibility while all user-facing text reads `Quiet Gram`.
- Existing analyzer output contains `info`-level deprecation notices from Flutter 3.50 (`package:flutter/material.dart` -> `package:material_ui/material_ui.dart`, `onReorder` -> `onReorderItem`); zero errors and zero warnings.
