# Contributing to Quiet Gram

Thanks for taking an interest in improving **Quiet Gram**!

## Core Principles

Before opening a pull request, please make sure your change respects Quiet Gram's core promises:

- **100% offline-first:** No cloud accounts, tracking, ads, analytics, or external data collection.
- **Cross-platform:** Keep Android, Windows, macOS, and iOS builds clean and responsive in portrait and landscape.
- **Accessibility & motion safety:** Honor both the in-app **Animation** toggle and the OS reduce-motion setting (`prefers-reduced-motion` on web, `disableAnimations` in Flutter).
- **Privacy first:** Never commit secrets, keystores, PINs, personal data, or unencrypted backups.

## Local Setup

```bash
git clone https://github.com/Zolcai/QuiteGram.git
cd QuiteGram
flutter pub get
flutter analyze --no-fatal-infos
flutter test --timeout=30s
```

## Making Changes

1. Fork the repository and create a short, descriptive branch (for example `fix/tracker-leap-year` or `feat/backup-reminder`).
2. Keep changes focused and follow the existing feature-based layout under `lib/features/<feature>/`.
3. Add or update tests under `test/` for new logic or bug fixes.
4. Run `flutter analyze --no-fatal-infos` and `flutter test --timeout=30s` before opening your PR.
5. Use clear, conventional commit messages (e.g. `feat(notes): ...`, `fix(link): ...`, `docs: ...`).

## Reporting Bugs & Suggesting Features

Use the structured forms under **Issues → New issue** so platform, version, and reproduction steps are clear right away.
