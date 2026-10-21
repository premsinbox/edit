# Verification — October 20, 2026

Toolchain: Flutter 3.41.2 stable, Dart 3.11.0.

| Check | Result |
| --- | --- |
| `flutter analyze --no-pub` | Passed; no issues |
| `./tool/test.sh --reporter expanded` | Passed; 57 tests |
| `flutter build apk --debug --target-platform android-arm64 --no-pub` | Passed |
| `git diff --check` | Passed |

Tests include variables and dates; filename sanitizing/collisions; quoted Unicode CSV/TSV; header normalization; cached XLSX formulas; isolated overrides and per-page ordering; master scope; history; queued autosave; preserving a later trash action; atomic SQLite rollback/reopen; ZIP backups; real PNG/JPG/ZIP output; combined PDF 150+1 page splitting; missing-asset failures; all screens at 390×844 and 844×390; font search with keyboard; toolbar selection/tick; canvas ratio after undo; one-finger drag; and pinch zoom without layer changes.

The test helper uses the actual source and assets via temporary symlinks to avoid this Flutter SDK's generated-listener bug with apostrophes in absolute checkout paths. It removes its runner on exit.

The APK is a debug build for Android ARM64. It has not been installed on a physical device during this task. iOS builds and native permission/sharing flows are not verified; see the README for these practical limits and rendering assumptions.
