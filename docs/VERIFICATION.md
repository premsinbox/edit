# Verification — November 4, 2026

Toolchain: Flutter 3.41.2 stable, Dart 3.11.0.

## November 4 bento UI and AdMob test integration

- Final complete suite: **424 tests passed**. Static analysis: **No issues found**. Android release-mode ARM64 build passed. No physical-device tests were run, following the user's automated-check preference; iOS was not built.
- Dashboard has two categories and correctly includes old QR and barcode projects in the same category. Theme, pill segments, code-size highlight, source action cards, iOS-style switches and light/dark status bars share the aqua palette. Code Setup preserves Undo/Redo beside its heading and optional tools below.
- Both Custom layout entry points (Preview and production workspace) use the same live draft thumbnail. Regressions verify draft isolation/Cancel/Apply, keystroke updates, keyboard focus and landscape keyboard visibility. Captures under `build/deliverables/bento-ui/` were visually reviewed for dashboard, Setup, Data, Export and live layout sheets.
- Mobile/Printing presets select PNG/PDF respectively, preserve the Preview layout, keep physical dimensions when changing pixel-unit DPI, and protect existing certificate custom sizes. Export combines format/pages in one card, shows layout read-only, retains selected-page behavior and Save/Share/app shortcuts. Existing six-code-type validation, 1000-code SVG ZIP, vector PDF sheets, print dispatch, cancellation and certificate regressions remain passing.
- Ad policy tests cover eligible transitions, keyboard/background/busy exclusions, session/cooldown limits and exact list indexing. Mocked native callbacks verify hidden routes release their ad slots and late callbacks cannot dispose the next screen's ad. Tests also cover SDK absence/no-ready rendering, navigation failure/repeated-tap guards, native allocation/retry limits and the required Settings privacy entry. These tests do not claim Google ad serving/fill or consent UI was exercised on a phone.
- `google_mobile_ads 9.2.0` adds five free Dart packages including its webview dependencies; prior package pins are retained. SDK/native notices and the local privacy policy were updated. Sample Google app/ad IDs are the defaults; no live publisher credentials are included. See `docs/ADS.md`.
- Native SDK Kotlin metadata requires updated tooling: Kotlin 2.3.21, AGP 8.13.2 and Gradle 8.13. The existing splash plugin's compile API is aligned at 36. Final manifest preserves minSdk 24 / targetSdk 36 and contains the official sample AdMob application ID.
- APK: **23,130,872 bytes (23.1 MB)**, ARM64 only, compressed native libraries, all **21 TTF fonts** retained. It is about 3.0 MB larger than the previous 20.2 MB code-flow APK, with AdMob now included. ZIP integrity and Android v2 signature verified. Signing remains the existing development key, so this is an installable test build, not a store-signed release.

Final logs: `bento-full-tests.txt`, `bento-final-analysis.txt`, `bento-final-build.txt`, `bento-signature.txt`, `bento-apk-manifest.txt` and `bento-delivery-report.json` under `build/deliverables/`. Delivery: `BulkImage-bento-admob-test.apk` and refreshed `BulkImage-source.zip`; the prior source is preserved as `BulkImage-minimal-code-flow-source.zip`.

## October 31 minimalist code flow verification

- Static analysis passed with no issues. All **408 tests passed**, including certificate regressions. No new dependency or existing lockfile version change.
- QR/barcode main navigation is Setup → Data → Preview → Export. Optional canvas editing, undo/redo, per-row edits, search/filters, filename controls and previous exports remain available. Top-right history clocks and code Data's Add text action are removed.
- Verified visible CSV/Excel/TSV upload, actual CSV import, primary column mapping, paste/1000-row sequence, live surrounding-space slider with undo, lock/unlock, label binding rename and page-specific overrides.
- Shared print geometry covers Single, 3 × 3, 3 × 4, custom sheets and actual-size versus fit. Verified multiple combined PDF pages, one PDF per sheet, selected-sheet recipient IDs, invalid-row blank slots and scan checks at fitted dimensions. Extra artwork/text renders at fitted physical DPI, verified through actual PDF image dimensions.
- Widget checks include dark portrait/landscape, light interactive flows and barcode screens at 375 × 812 with 135% text. Captures are under `build/deliverables/minimal-code-ui/`. Exported 3 × 3 PDF and failed-row-slot pages were rendered with Poppler and visually inspected; fixtures are under `minimal-code-pdfs/`.
- Android compact ARM64 build passed: **20,176,858 bytes (20.18 MB)**. ZIP integrity, ARM64-only compressed native libraries and all 21 fonts checked; signature output is in `minimal-code-signature.txt`.
- Native device Save/Share/Print and iOS builds were not run in this pass, following the user's automated-check preference. Digital scan validation does not qualify a physical printer or scanner.
- New APK: `BulkImage-minimal-code-flow.apk`; updated source: `BulkImage-source.zip`. The previous QR/barcode source is preserved as `BulkImage-qr-barcode-addon-source.zip`, alongside the existing certificate baseline artifacts.


## October 30 QR / barcode addon verification

- Final static analysis: no issues. Complete suite: **388 tests passed**, including all certificate regressions. Focused production-preview checks assert Fit and 100% matrix scales after loading, including zoom-out tracking and guide hit areas.
- SVG physical headers and PNG DPI metadata passed actual-file inspection. All six formats decoded at production sample size. Unicode QR with a center logo, checksum errors, duplicate rejection, missing columns/logos, selected-page ordering, cancellation and worker reuse passed.
- A 1000-code SVG ZIP completed through the existing worker. A 7-code 2 × 3 label-sheet PDF produced two pages with vector code geometry. Logo PDF tests exercise per-code scan validation and RGB-to-RGBA image compatibility in the pinned PDF SVG reader.
- Widget tests cover code Setup/Data/Design/Preview/Export in dark portrait/landscape, initial code creation from Dashboard, pasted data, 1000-row auto sequence, primary column mapping, empty Setup recovery, adding a barcode inside a certificate, custom unit conversion/persistence, zoom controls, history reopening and completed output actions.
- Compact ARM64 APK build passed: **20,136,350 bytes (20.14 MB)**. APK ZIP integrity, ARM64-only library inventory, compressed native libraries and all 21 bundled TTF fonts checked. APK v2 signature output is in `build/deliverables/addon-signature-results.txt`.
- No existing locked dependency changed version. Added decoder dependencies: zxing_lib 1.1.4 and charset 2.0.1. Barcode 2.2.9 was already locked and is now direct. All remain free, with license notices bundled.
- An intermediate release APK installed and started on a connected Samsung SM_M066B running Android 16. The device remained locked; the user chose to finish with automated checks. Save/Share/Print interactions, a printed scan sample and sustained physical-device performance are **not verified in this addon pass**. iOS printing code has not been built/tested.
- Delivered addon APK: `build/deliverables/BulkImage-qr-barcode-addon.apk`. Refreshed source: `BulkImage-source.zip`; certificate baseline source preserved as `BulkImage-certificate-baseline-source.zip`. The baseline audit APK is retained.


## October 27 certificate baseline

| Check | Result |
| --- | --- |
| `flutter analyze --no-pub` | Passed; no issues |
| `./tool/test.sh --reporter expanded` | Passed; 344 tests |
| `flutter build apk --debug --target-platform android-arm64 --no-pub` | Passed in previous delivery |
| `./tool/build_apk.sh --no-pub` | Passed; compact ARM64 UI/share test build |
| `git diff --check` | Passed |

Tests include variables and dates; filename sanitizing/collisions; quoted Unicode CSV/TSV; header normalization; cached XLSX formulas; isolated overrides and per-page ordering; master scope; history; queued autosave; preserving a later trash action; atomic SQLite rollback/reopen; ZIP backups; real PNG/JPG/ZIP output; combined PDF 150+1 page splitting; missing-asset failures; all screens at 390×844 and 844×390; font search with keyboard; toolbar selection/close; canvas ratio after undo; one-finger drag; and pinch zoom without layer changes.

The test helper uses the actual source and assets via temporary symlinks to avoid this Flutter SDK's generated-listener bug with apostrophes in absolute checkout paths. It removes its runner on exit.

The current responsiveness APK uses release mode for Android ARM64 and the repository's existing debug signing key. Earlier feature APKs use debug mode. These builds have not been installed on a physical device during this task. iOS builds and native permission/sharing flows are not verified; see the README for these practical limits and rendering assumptions.

Universal-selection coverage adds every corner/edge across four canvas ratios and four rotation angles; proportional/freeform artwork; text scaling; minimum dimensions; rotated hit testing; lock behavior; legacy model defaults; source crop bounds; the same eight controls for ten layer types; all handles dragged at zoom; screen-space alignment; element actions; rotation reset; crop Apply/Cancel/undo and persistence; page isolation; small drags escaping snap; crop pan without frame movement; and PNG/PDF exports with an active selection.

UI correction coverage adds saved theme/export folder/quality settings, unique case-insensitive project names without deletion, all eight master-crop handles under fixed presets, mixed-source aspect ratios, persisted crop mode, image reordering/selective removal/undo, initial column selection, data clear/restart, row deletion/undo, binding-safe column rename, actual text taps, live Excel-cell edits, mixed-template page isolation, bold new text, font/format/hex color controls, dark theme, keyboard accessory placement and restoration of the pre-edit viewport. Creating a project opens Images with the progress header.

Visual review used rendered widget captures at `build/deliverables/ui-corrections/`: Images, inline text in portrait/landscape, Format/Color in dark theme and Settings in light/dark. Keyboard captures reserve the native keyboard's inset; the operating system keyboard itself is not rendered by widget tests. Gallery/file/camera buttons use native pickers only from tap handlers; Android's installed image_picker camera permission branch and scoped gallery picker were inspected, but native prompts and custom-folder access still need device qualification. No dependency was added for this correction pass.

The preview/export/watermark update adds content-measured text bounds and long-text shrinking, corner font scaling, top Copy/Lock/Delete/More actions with locked-state restrictions, per-layer up/down arrows, keyboard sheet inset checks, recipient-only Preview cards, Column/Auto/Custom filename persistence and search, selected-only export state (including zero selected), exact print/DPI/4K dimensions, status-bar icon contrast, and a mocked Android Downloads channel. A real 3840×2560 PNG export includes the saved watermark and uses the spreadsheet filename with the recipient's stable page index. Watermark Save/Discard/undo and pinned live-preview controls are checked at portrait and compact landscape sizes.

Latest reviewed captures are under `build/deliverables/preview-watermark/`, including the project sheet with keyboard, text resize controls, watermark editor, Preview cards, Export settings and Output files ready. The Android ARM64 debug APK compiles the MediaStore Downloads implementation and the Android ≤28 Save-only write-permission fallback. Native Downloads writes and permission prompts have not been exercised on a physical device. The PDF printing dependency was removed.

The final October 22 run preserves the newer native launch assets, logo and animated Flutter splash. Splash startup and navigation tests are included in the 261 passing tests. The focused UI rerun also passed all 49 tests after the shared vector dropdown-arrow update.

The responsiveness pass adds a reusable cancellable export isolate, transferable pixel buffers, faster lossless PNG compression, streaming ZIP creation, bounded longest-edge image decoding, a shared-cache retention budget, repaint isolation for thumbnails, and atomic batched database writes. Combined PDF volume size now also accounts for estimated decoded image memory, limiting volumes to between 1 and 150 pages depending on resolution. Progress displays rendering/encoding/PDF/ZIP stages, and packaging uses an indeterminate indicator.

New tests cover worker startup cancellation and recovery from task errors, main-loop timer handling during encoding cancellation, cleanup at raster/PDF/ZIP stages, retaining completed files and restarting after cancellation, shared background reuse, portrait image bounds, resolution-aware PDF volume limits, rollback across database batch boundaries and cancellation/progress UI. The full current suite passed all 271 tests. Native frame timing, peak memory and sustained exports still require a physical-device profile run.

The existing free flutter_native_splash package is classified as a runtime dependency so its generated native registration is available in release mode. No paid package or package upgrade was introduced.

Delivery: `build/deliverables/BulkImage-smooth-release.apk`, optimized ARM64 test build (34.3 MB as reported by Flutter); it uses test signing, not production store signing. Build, analysis and complete test logs are copied to `build/deliverables/smooth-*.txt`.

APK-size pass: `./tool/build_apk.sh --no-pub` passed. Delivery `build/deliverables/BulkImage-small-arm64.apk` is 18,680,126 bytes, down 45.5% from 34,296,732 bytes. ZIP integrity, Android v2 signature verification and ARM64-only ABI inventory passed. SHA-256 comparisons confirm all 50 Flutter asset entries (including 21 TTF font files), all retained native libraries and all DEX bytecode match the previous release APK. JNI entries are now compressed and unused ABI libraries are absent. `sh -n tool/build_apk.sh` and `git diff --check` passed. The 271-test application suite is unchanged; no Dart implementation changed in this packaging pass. Install/startup on a physical device has not been tested. Exact archive measurements are recorded in `build/deliverables/small-apk-size-report.json`.

The complete editor/data/export workflow correction passed 291 tests, including rendered single-line typing bounds, center and small-handle movement, image aspect/edge resizing, unchanged document geometry during pinch zoom, icon formatting, QR column/custom configuration, visual shape insertion, header validation and selected/all worksheet merging, range validation, cancelled page-selection drafts, every output format with a selected recipient, invalid formats/stale pages/empty QR content and cancelled-retry failure preservation. Analysis is clean. Captures under `build/deliverables/workflow-fixes/` were reviewed for the text controls, dark Format panel, QR preview, shape choices, worksheet modes and page picker. The final tile/layout cleanup was also checked with the focused UI test.

This pass keeps all existing free dependencies and compact ARM64 packaging. The APK is a release-mode test build signed with the existing development key. Native installation, camera/gallery permissions, sharing/Downloads and sustained phone performance still need physical-device qualification.

Final async-import regression: dismissing a pending worksheet merge leaves the Data route and existing dataset intact; a late worker result cannot pop the page. The complete final suite passed all 291 tests. Final compact ARM64 release build passed; delivery is `build/deliverables/BulkImage-workflow-fixes.apk` (18.7 MB). Current build, analysis, test and signature logs are saved as `build/deliverables/workflow-*-results.txt`.


## October 26 minimal UI and sharing verification

The current full suite passes all 322 tests and static analysis has no issues. The screen matrix adds all seven main screens in dark portrait/landscape and 130% system text. Existing light portrait/landscape, keyboard, live formatting, watermark, spreadsheet and export tests remain in the run. Reviewed captures are under `build/deliverables/minimal-ui/`. A pill width regression found in the first focused run was corrected before the complete passing run.

Sharing tests verify installed target identity/icons, output MIME types for PNG/JPG/PDF/ZIP, selected package/paths passed to Android, missing/zero-byte file rejection, missing-plugin/query error fallback, unavailable-app errors, duplicate-action guards and late discovery after a result is cleared. Widgets check Save/Share plus app shortcuts, Export again and all-failed states. iPad sharing receives a popover origin from the Share button.

The Android release build compiles the new scoped FileProvider, package visibility declarations and background file-copy/Intent flow. The private provider exposes only `cache/export_shares/`, with temporary read grants and all attached URIs in ClipData. Queries list six chosen packages; no broad installed-app query, contact access or paid package was added. Package declarations and permissions are checked in the final APK; the archive retains only ARM64 native libraries and all 21 bundled fonts.

The drive was renamed from its former mount during this session. Package/SDK paths were refreshed and generated Flutter/Gradle caches rebuilt. The build uses Flutter 3.41.2 / Dart 3.11.0, the existing test signing key, and compressed native-library packaging. APK v2 signature and ZIP integrity are verified. Android install/startup, installed-app composer handoffs, Downloads writes and sustained device performance still require physical-device qualification. iOS uses the existing native system share sheet and was not built here.

Delivery files: `BulkImage-minimal-share.apk`, `BulkImage-source.zip`, `SHA256SUMS.txt` and `minimal-*-results.txt` under `build/deliverables/`.

Final contrast adjustment: the focused UI/smoke rerun passed all 81 tests after making the editor’s muted labels theme-aware. Final APK: 18,728,182 bytes, ARM64 only; 21 bundled fonts retained, all native libraries compressed, ZIP integrity and Android v2 signature verified. Analysis remains clean. Final APK build completed in 44.7 seconds after cache refresh.


## October 26–27 workflow logic audit

The final suite passed all 344 tests. Static analysis reports no issues. The release build succeeded using Flutter 3.41.2 / Dart 3.11.0 and the existing test signing key. The final APK is 18,739,238 bytes, contains ARM64 native libraries only, keeps all 21 bundled fonts, and passes archive integrity and Android v2 signature verification. Native libraries remain compressed.

See [the audit findings and fixes](LOGIC_AUDIT.md) for the screen/service review. New regressions cover rapid unique IDs; normalized model progress/ratios; undo navigation; stable recipient focus and selection when skipping/deleting rows; deleted filenames; preserved crops when appending images; first-image ratio/undo; resolved-page warnings; stale page selections; layer ordering without geometry changes; pending editor context; actual late image decoding; backup naming; autosave failure/retry and retained edits when switching projects; font import collisions; settings write failures; empty-recipient page scope; filtered selections; late data editing; and blocked navigation during export.

The final save-safety focused run also passed all 18 audit tests before the full suite. Existing portrait/landscape, dark/light, keyboard, export formats, watermark, spreadsheet merge, crop/zoom and sharing-channel tests remain in the full run. Captures under `build/deliverables/logic-audit-ui/` retain the existing green theme.

A Samsung phone was detected on October 26, but no app installation/native scenario was performed. On October 27, ADB listed no connected devices. Native installation, permissions, actual Downloads writes, installed-app handoffs, sustained phone performance and iOS builds remain unverified. All platform sharing/Downloads tests use mocks; no file or message was sent to another person.

Current delivery: `BulkImage-logic-audit.apk`, refreshed `BulkImage-source.zip`, `audit-*-results.txt`, `audit-package-report.json`, and `SHA256SUMS.txt` under `build/deliverables/`.
