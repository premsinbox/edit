# Bulk Image

A local-first Flutter app for bulk certificates/images and QR/barcodes, using GetX, Drift/SQLite and free packages. Editing, imports and generation work offline. AdMob test ads use a network connection; no publisher account or paid package is required to try this build.

## Current bento UI

The dashboard has two categories: **Certificates & images** and **QR & barcodes**. Both QR and legacy barcode projects appear together. Soft cards, aqua accents, pill segments and iOS-style switches share the same light/dark theme. Setup keeps Undo/Redo next to “Make it yours”; other tools remain available below. Data offers Upload, Text and Sequence.

Custom layout editing in Preview shows a live production thumbnail, including while editing fields. Apply commits the draft; Cancel leaves the project unchanged. Export has Mobile/Printing recommendations: Mobile selects separate PNG images at a 1920px longest edge; Printing selects PDF and the layout from Preview. Users can still choose supported formats and advanced output settings. Format and page selection share one card. Layout choices remain in Preview.

The completed export keeps Save, Share and installed compatible app shortcuts. Code printing is retained. See [AdMob test-ad configuration and behavior](docs/ADS.md) for placements, frequency limits, privacy and live-ID setup.

## Run

The project was implemented with Flutter 3.41.2 / Dart 3.11.0. Android application ID: `com.widgettree.bulkimage`.

```sh
flutter pub get
flutter run
flutter analyze
./tool/test.sh
./tool/build_apk.sh --no-pub
```

Android needs an installed Android SDK, NDK 28.2.13676358 and JDK 17 or newer tooling. iOS needs macOS, Xcode, CocoaPods and normal Apple signing setup; iOS device builds have not been verified here. The existing release configuration signs with the debug key: configure production signing before distributing a store release.

Flutter's test listener generator on this installed SDK mishandles apostrophes in absolute checkout paths. The included `tool/test.sh` creates an apostrophe-free temporary runner and cleans it up afterward; it accepts the same arguments as `flutter test`. The implementation's tests were also run using temporary runners with symlinks to the same `lib/`, `test/` and `assets/` sources.

## Universal editing controls

All supported canvas elements share eight purple selection handles, anchored resizing, a bottom rotation control and compact Duplicate/More actions. Copy, Lock/Unlock, Delete and More sit above the selection; rotation sits below. Locked elements hide Delete and resize handles. Layers, Position and Nudge are in the bottom tools. Artwork corners preserve proportions by default. Text selection boxes follow the rendered content, long text shrinks to fit, and text corner drags increase the font size with the box. Image crop mode now adjusts the source inside a fixed frame with Apply/Cancel and keeps the original file. Canvas zoom stays separate from element dimensions. See [selection controls and behavior](docs/SELECTION.md).

## Workflow

1. Create, search, duplicate, back up or trash a project on the dashboard. Repeated names receive unique numbered suffixes without removing projects. Settings opens from the dashboard and saves System/Light/Dark appearance, an export folder and preview quality. Trash metadata is retained for 30 days and can be restored. Projects reopen at their saved step.
2. Pick gallery, camera or file images. Access is requested by the native picker only after its button is tapped; scoped gallery selection avoids broad storage permissions. Pinch to zoom the master workspace, drag the crop region or its eight handles, and use Original, Custom (free crop), or fixed ratio presets. Crop modes persist per image. Long-press the bottom thumbnails to reorder; Select enables removal of chosen images. Add more images from the same strip.
3. Import XLSX, CSV or TSV. Select the worksheet and header row, or merge sheets. Duplicate/blank headers are normalized. Tap cells to edit, add/rename/delete columns, delete rows and enable or skip recipients. The active column is selected from the start and Use in design inserts a linked field once. Clear data resets the dataset and page edits while preserving the master design. Data health checks open in a bottom sheet.
4. Design with text, images, QR codes, drawn signatures and shapes. Use dynamic field chips, zoom/fit, selection handles, rotation, snapping, layer locks, styling tools and 80-step undo/redo. Tap text to select it and show its resize handles; Edit or a second tap opens its current value directly on the canvas above a compact keyboard toolbar. New text starts bold at size 64 on the 1200px design reference. Font and color strips, live Format controls, spacing, transparency, layers, position, nudge, lock and delete are available from the bottom tools. Close tools returns to add tools; the Format tick hides only Format.
5. Preview generated recipient pages, search/filter, select pages, reset exceptions or apply a page's changes to all. Filenames beside Search opens Column, Auto and Custom modes. Auto adds a running number to a static name (defaulting to the spreadsheet basename); Custom lists each page with a thumbnail, index and editable filename. Names remain tied to recipient IDs and are sanitized/deduplicated consistently in preview and export.
6. Export PNG, JPG, combined PDF or one PDF per recipient. Choose all/selected pages, print size, DPI or 4K (3840px longest edge), JPG quality and ZIP. The screen shows the resulting pixel dimensions. Zero selected pages disables creation until pages are chosen or selected-only mode is switched off. Export uses Preview filenames; ZIP and combined-PDF names use the spreadsheet basename. After creation, Output files ready shows Save and Share without local paths. Below them, Android offers up to four installed, compatible app shortcuts, prioritizing WhatsApp, WhatsApp Business, Telegram and email. Share opens the system share sheet on every supported platform; shortcuts open the chosen app’s composer for the user to complete. Save writes to Downloads on Android; iOS uses the Files picker. QR/barcode exports also retain native printing through the shared output pipeline.

The first background sets the initial canvas ratio. Image pairing supports one background for every row, one per row in order, repeating backgrounds and exact original-filename matching against a column. Photo columns on image layers contain readable local file paths. Backgrounds and artwork retain their original source files; decoded previews are bounded and exports decode only the current page's assets.

All workflow screens use a compact progress header without an AppBar; the dashboard retains a 48px AppBar. Text entry, choices, colors, signatures and confirmations use bottom sheets. Selected pills use green theme colors without tick icons. Status-bar and system-navigation icons adapt to the active light/dark/system appearance. Keyboard sheets apply the OS inset once; their controls remain scrollable in compact landscape.

## Watermarks

Watermark in the design toolbar opens a draft editor based on the supplied reference. It keeps a live certificate preview pinned above scrolling controls for text, presets, opacity, size, rotation, color and Single/Sparse/Medium/Dense patterns. Save stores one undoable watermark layer in the current master/page scope; Discard leaves the project unchanged. The same painter draws it in preview and export.

## Variables

`{Name}` reads a column. Columns take precedence over built-ins. Case/date filters include `{Name|upper}`, `{Name|lower}`, `{Name|title}`, `{Date|dd MMM yyyy}`. Built-ins include `{#}`, `{#:101:4}`, `{ABC}`, `{abc}`, `{today}`, `{date+}`, `{day}`, `{month}`, `{year}` and `{project}`. The text Case tool transforms resolved text without changing placeholder names. Filenames are sanitized, reserved device names are protected and collisions receive `_2`, `_3`, etc.

Inline editing of a simple `{Column}` text field updates the current recipient's data cell and preserves the binding for all other recipients. Editing a resolved sentence containing multiple variables creates a literal text exception for the current page; the master template and other pages stay dynamic. Plain added text follows the selected All pages / This page scope.

## Storage and offline fonts

`lib/features/` contains each screen's controller, binding and view. `lib/core/` provides themes, widgets and utilities; `lib/domain/entities/` defines serializable models; `lib/data/` contains the database, repository, spreadsheet parser, renderer and export service; `lib/routes/` registers GetPage routes.

Drift runs SQLite on a background connection. Project metadata, images, recipients, master layers and recipient override diffs have separate tables and are saved atomically. Overrides use recipient IDs, so skipping or reordering rows preserves edits. Autosave is debounced and flushed on pause/navigation. Existing deleted BLoC source and its older JSON storage format were not restored or migrated.

Twenty-one bundled fonts include Inter, Poppins, Roboto, Playfair Display, Montserrat, Lora, Merriweather, Oswald, Great Vibes, Dancing Script, Pacifico, Open Sans, Raleway, Nunito, Bebas Neue and Sans/Serif Noto families for Tamil, Devanagari and Telugu. All have accompanying SIL OFL licenses under `assets/fonts/`. The picker previews each family in its own typeface. TTF/OTF imports load locally; damaged imported fonts are skipped at startup. Backup ZIPs include project images, linked photo-column images and used imported fonts.

## Rendering and practical limits

- The referenced Stitch PNG/HTML exports were absent. The app follows the supplied tokens and screen descriptions; see `design/DESIGN.md`.
- PDFs contain raster pages rendered by Flutter, preserving the same typography and Indian-script shaping as image exports. PDF text is not vector/selectable text and font files are not embedded as PDF text fonts.
- Flutter performs drawing/text shaping on its rendering isolate. Image encoding, XLSX/CSV parsing, PDF packaging and ZIP work run in worker isolates. Export processes recipients sequentially to bound image memory. Combined PDFs split into volumes of at most 150 pages.
- UI text and icons render as vectors at device resolution. Design previews decode images up to 4096px when high quality is enabled; output text and watermarks are rendered again at the chosen export resolution. Low-resolution source photos still limit image detail.
- Original print size interprets source crop dimensions at a 150-DPI reference; 300/600 DPI increase output pixels. Canvases above 65 megapixels are rejected with a lower-DPI/size message. Device RAM and processing time still limit very large exports.
- XLSX formulas use cached values when present; there is no calculation engine. Formulas without cached results become blank. Legacy XLS needs conversion. Date columns work best as ISO text; numeric cached dates can be formatted through the date variable filter.
- Reimport replaces the dataset and clears recipient-specific overrides. Master layers remain. Use a backup before replacing a dataset you want to keep.
- Background crop is stored per imported image; it is not a recipient-specific background exception. Locked layers reject movement, resizing, rotation and styling until unlocked.
- Native picker permissions, camera process-death recovery, Downloads/legacy write prompts, iOS output/sharing and sustained large exports need physical-device qualification. Android 10+ uses MediaStore Downloads without a broad storage grant. Android 9 and earlier request legacy write access only after Save is tapped; denial leaves generated files available to Share.
- Android/iOS are the intended targets. Other Flutter platform scaffolding is retained but is not release-qualified; web is unsupported because this implementation uses native files and SQLite.

## Free dependencies

See `pubspec.yaml`, `pubspec.lock` and `legal/PACKAGES.md`. Drift, path_provider_foundation and image have deliberate compatibility pins; the Excel reader requires archive 3.x. Flutter's license registry includes dependency notices. Keep all bundled font licenses with redistributed assets.

## Verification

Tests cover template resolution, safe/collision-free filenames, CSV/TSV and header handling, recipient override isolation, master editing, history, atomic SQLite rollback/reopen, portable backups, actual image/ZIP export and 150-page PDF volume splitting. Widget tests cover the workflow and settings screens, keyboard layout, inline Excel edits, font/color/format controls, crop ratios, selective image deletion, data reset, project naming and selection at portrait and compact landscape sizes. Final checks include `flutter analyze --no-pub`, the complete test suite through the temporary runner, and Android debug/release-mode test APK builds. See the delivery response for their final results.

## Responsiveness during heavy work

Exports reuse one cancellable background worker for PNG/JPG encoding, PDF assembly and ZIP packaging. Only the current page's decoded assets stay in the export cache, with shared backgrounds reused across recipients. Pixel buffers transfer to the worker; PNG uses faster lossless compression, which can produce larger files. ZIP writes one already-compressed file at a time to disk, avoiding a second in-memory archive and redundant compression. Combined PDF volumes also limit estimated decoded-page memory to 128 MiB, with at least one page per volume and at most 150 pages. Cancellation terminates the worker, waits for it to exit and removes unfinished files while keeping completed outputs.

Progress names the current rendering, encoding, PDF or ZIP stage; packaging shows an indeterminate indicator. Export startup allows the busy screen to draw before preparing a project snapshot, and duplicate jobs are blocked. Database saves send bounded batches inside the existing transaction. Preview thumbnails have independent repaint boundaries; decoded images preserve aspect ratio with a longest-edge limit and the shared cache has a 64 MiB retention budget (active views can retain their own image references).

For performance measurements on a physical device, use `flutter run --profile` and Flutter DevTools. For an optimized ARM64 testing APK use `./tool/build_apk.sh --no-pub`. The repository's existing release signing uses the debug key, so this is a local test build rather than a store-signed release. Frame rates, peak memory and sustained large batches still require measurements on the target phone.

## Smaller Android APK

`./tool/build_apk.sh --no-pub` builds a release-mode ARM64 APK at `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`. ABI splitting removes other architectures from plugin libraries as well as Flutter. Gradle enables legacy JNI packaging to compress native libraries inside the APK; Android extracts those libraries during installation, so the download-size reduction does not equal the same reduction in installed storage.

The earlier packaging pass reduced the APK from 34,296,732 bytes (34.3 MB) to 18,680,126 bytes (18.7 MB). The earlier UI/share build remained about 18.7 MB. The QR/barcode addon and current AdMob SDK increase the download; current bytes are recorded with the deliverables. All 21 offline fonts remain included. Exact bytes and checksums are recorded with the deliverables. This APK supports ARM64 Android devices; build separate ABI variants when targeting other architectures. Release mode still uses the existing test signing configuration.

## Editor and data workflow corrections

Text uses one content-measured frame in the editor, selection overlay, Preview and export. Typing includes caret space and expands horizontally before reducing very long text; ordinary single-line input stays on one line. A single tap selects, dragging the center moves, and Edit or double tap enables typing. Small elements have an additional Move control. Font, emphasis and alignment controls use labeled vector icons. Canvas zoom remains independent of document geometry.

The Images tool imports the actual image and names its layer after the chosen file. New image/signature frames match their source aspect ratio. Proportional edge/corner resizing scales content with the frame; explicit freeform mode uses Stretch. QR setup supports a chosen spreadsheet column or custom/template content, with validation and a live preview. Shapes use compact visual choices shared with the export renderer.

Spreadsheet import offers One worksheet, Selected sheets and All sheets, with independent header rows. Merges match normalized column names regardless of order, preserve workbook row order, retain the union of columns, fill missing cells with empty strings, skip blank sheets/repeated header records and generate unique recipient IDs. Invalid headers/selections keep the import sheet open without replacing the current data. Conversion runs in a worker; duplicate import actions are blocked.

Export page choices are drafts until Done; dismissing the sheet leaves the current choice intact. Numbers/ranges such as `1-3, 5` validate bounds and deduplicate in document order. The service rejects unsupported formats and stale/empty selections. PNG, JPG, combined PDF and per-page PDF export only the requested active recipients. Retrying failed exports preserves unresolved failures if cancelled. The Preview static filename field has a visible input border and example.


## Minimal UI and export sharing — October 26, 2026

The existing teal/green theme now uses neutral surfaces, thin borders, consistent 12px button corners, calmer selection pills and readable light/dark text. Dashboard project names wrap to two lines with metadata below; only the menu triggers duplicate/restore/trash. Creating/opening/restoring projects and choosing storage folders block repeated taps. Folder checks use a temporary directory so an existing user file is never overwritten.

Output actions validate that generated files still exist and are nonempty. Save, Share, retry and Export again cannot overlap. Saved disables a duplicate Downloads write until a new result is created. Failed exports show an attention state rather than a success check; failure details are summarized with a bottom sheet for the full list. Export again returns to format/page/resolution settings.

Android shortcuts are discovered for the actual output MIME type and file count. Only compatible installed apps are shown, using their native labels/icons. File copies run on the existing background executor and are shared through a private, narrowly scoped FileProvider with temporary read access. Copies use separate subfolders to preserve filenames and avoid collisions; old share folders are cleaned during subsequent direct shares after 24 hours. Unavailable targets refresh the list and leave the system Share action accessible. There is no paid sharing service, automatic sending or contact access. iOS continues to use the system share sheet, which offers installed compatible sharing extensions.

The complete suite passed 322 tests. The screen matrix checks Dashboard, Images, Data, Design, Preview, Export and Settings in dark portrait/landscape and at 130% system text, in addition to existing light, keyboard and editing tests. Rendered captures are under `build/deliverables/minimal-ui/`. Native composer/Downloads behavior still requires qualification on a phone; widget tests mock platform calls.


## Workflow audit — October 27, 2026

The screen/state audit fixes crop resets when adding images, navigation changes during undo, recipient focus after data changes, stale asynchronous edits, template geometry changes while reordering, filtered page selection, resolved-page warnings, backup/font name collisions, settings errors and startup lifecycle handling. Export/Save/Share navigation waits for completion; failed autosaves retain edits and block switching projects. This page is disabled without recipients.

All 344 tests and static analysis pass. [Review the findings and evidence](docs/LOGIC_AUDIT.md). The current compact Android ARM64 test APK is `build/deliverables/BulkImage-logic-audit.apk`. Native device flows still require a connected phone; iOS was not built.


### Bulk QR and barcode addon

The dashboard now selects Certificate, QR Code or Barcode. Certificates retain Images → Data → Design → Preview → Export. QR/barcode projects use Setup → Data → Preview → Export, with the canvas editor available as an optional tool. Code projects start with a code element and support CSV/Excel, pasted lines and prefix/start/count sequences. Existing certificate projects keep their background setup, legacy QR renderer and saved data; the addon adds optional JSON fields without changing the database schema.

Six formats are available: QR, Code 128, Code 39, EAN-13, UPC-A and Data Matrix. Codes also work as mapped elements inside certificate designs. Code options include colors, module-based quiet zones, QR L/M/Q/H correction, a small center logo (forces H correction), optional labels and duplicate rejection. Data shows per-row errors; invalid rows are reported in export results. Retail formats calculate a missing check digit or validate a supplied one. Code 39 requires its uppercase character set; Code 128 and Data Matrix currently require ASCII. Use QR for Unicode payloads.

Production preview adds pinch/scroll zoom, pan, Fit, 100%, millimeter rulers, movable guides and physical dimensions in mm/cm/inch/px at 150/300/600 DPI. Code geometry is redrawn as vectors. PDF and SVG keep code modules as vectors; existing certificate artwork/text segments remain rasterized at the requested output resolution in mixed SVG/PDF, preserving layer order. PNG/JPG are raster output. Combined code PDF supports custom label sheets, margins, rows, columns, gaps and roll/thermal page sizes. Individual files can be ZIP packaged.

Completed exports retain Save, Share and installed direct-share targets; code projects also offer system Print. The last 20 successful output records can be reopened from Preview/Export history while their files remain available. Scan check decodes an actual-size digital sample using a background isolate, and can run for every exported code. It is not a guarantee for a particular printer or scanner: check a printed sample before production. No camera scanning permission is required for this check.

`docs/CODE_ADDON.md` records implementation and verification details. All packages remain free; no premium SDK or hosted generation service was added.


## Simplified code workflow — October 31, 2026

QR/barcode Setup now opens with one live sample, a Space around code slider, and Code type / Code size / Appearance actions. All six formats, colors, labels, logos, correction levels, duplicate checks, physical units and DPI remain available in bottom sheets. Code size includes square, label, A4, shipping and thermal presets. More options retains the canvas editor, undo/redo and previous exports. Locked codes have an explicit unlock action.

Data gives equal access to Upload (CSV, Excel .xlsx, TSV), Paste and Sequence. Choose the primary encoded column, edit values, add/delete rows or columns, and review row errors. Code projects do not show Add text or require a Design step. Certificates keep their existing design flow. Renaming a data column also updates label templates and page-specific label overrides.

Print preview offers Single, 3 × 3, 3 × 4 and Custom layouts. Grid presets fit codes to the paper while preserving proportions. Single uses the physical label size chosen in Setup; Custom supports actual-size labels, any row/column count, gaps, margins, sheet dimensions and roll printing. Preview and PDF use the same cell geometry. Choose pages supports one or multiple print sheets and ranges. Search, warning filters, filenames, individual zoom and optional per-row editing remain accessible. The top-right history clock is removed; previous exports remain available as a secondary action.

Code export defaults to combined PDF without ZIP. PDF each sheet creates one PDF for every print page; Single layout therefore still supports one PDF per code. PNG/JPG/SVG remain one file per code and can be ZIP packaged. Selected code IDs are kept in document order, failed rows retain blank grid positions, and wholly failed output volumes are not generated. Optional artwork/text is rasterized at the fitted physical print resolution; code geometry stays vector. Digital scan checks use the printed code size. Save/Share/direct app shortcuts and system Print remain available after export. Native interactions are not re-tested in this pass, following the user's preference for automated verification.
