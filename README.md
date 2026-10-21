# Bulk Image

An offline Flutter app for creating personalized certificates, cards and badges from images and spreadsheet rows. Uses GetX, Drift/SQLite and free open-source packages. No premium icon pack, paid SDK, account, API key or subscription is required.

## Run

The project was implemented with Flutter 3.41.2 / Dart 3.11.0. Android application ID: `com.widgettree.bulkimage`.

```sh
flutter pub get
flutter run
flutter analyze
./tool/test.sh
flutter build apk --debug --target-platform android-arm64
```

Android needs an installed Android SDK, NDK 28.2.13676358 and JDK 17 or newer tooling. iOS needs macOS, Xcode, CocoaPods and normal Apple signing setup; iOS device builds have not been verified here. The existing release configuration signs with the debug key: configure production signing before distributing a store release.

Flutter's test listener generator on this installed SDK mishandles apostrophes in absolute checkout paths. The included `tool/test.sh` creates an apostrophe-free temporary runner and cleans it up afterward; it accepts the same arguments as `flutter test`. The implementation's tests were also run using temporary runners with symlinks to the same `lib/`, `test/` and `assets/` sources.

## Workflow

1. Create, search, duplicate, back up or trash a project on the dashboard. Trash metadata is retained for 30 days and can be restored. Projects reopen at their saved step.
2. Pick gallery, camera or file images. Drag the crop region or its eight handles; use ratio presets and apply the crop to all images or the current one.
3. Import XLSX, CSV or TSV. Select the worksheet and header row, or merge sheets. Duplicate/blank headers are normalized. Tap cells to edit, add rows/columns and enable or skip recipients. Data health checks show missing, empty, duplicate and unused fields.
4. Design with text, logos, QR codes, drawn signatures and shapes. Use dynamic field chips, zoom/fit, selection handles, rotation, snapping, layer locks, styling tools and 80-step undo/redo. The contextual toolbar has a pinned tick to return to add tools.
5. Preview the master and recipient pages, search/filter, select pages, reset exceptions or apply a page's changes to all. Master and page-specific edits use separate scopes.
6. Export PNG, JPG, combined PDF or one PDF per recipient; choose all/selected recipients, paper size, DPI, JPG quality, naming and ZIP. Export progress and cancellation appear in the shared top bar. Failed pages can be retried; completed files can be shared/saved through the platform sheet. PDF output can be printed when ZIP is disabled.

The first background sets the initial canvas ratio. Image pairing supports one background for every row, one per row in order, repeating backgrounds and exact original-filename matching against a column. Photo columns on image layers contain readable local file paths. Backgrounds and artwork retain their original source files; decoded previews are bounded and exports decode only the current page's assets.

## Variables

`{Name}` reads a column. Columns take precedence over built-ins. Case/date filters include `{Name|upper}`, `{Name|lower}`, `{Name|title}`, `{Date|dd MMM yyyy}`. Built-ins include `{#}`, `{#:101:4}`, `{ABC}`, `{abc}`, `{today}`, `{date+}`, `{day}`, `{month}`, `{year}` and `{project}`. The text Case tool transforms resolved text without changing placeholder names. Filenames are sanitized, reserved device names are protected and collisions receive `_2`, `_3`, etc.

## Storage and offline fonts

`lib/features/` contains each screen's controller, binding and view. `lib/core/` provides themes, widgets and utilities; `lib/domain/entities/` defines serializable models; `lib/data/` contains the database, repository, spreadsheet parser, renderer and export service; `lib/routes/` registers GetPage routes.

Drift runs SQLite on a background connection. Project metadata, images, recipients, master layers and recipient override diffs have separate tables and are saved atomically. Overrides use recipient IDs, so skipping or reordering rows preserves edits. Autosave is debounced and flushed on pause/navigation. Existing deleted BLoC source and its older JSON storage format were not restored or migrated.

Twenty-one bundled fonts include Inter, Poppins, Roboto, Playfair Display, Montserrat, Lora, Merriweather, Oswald, Great Vibes, Dancing Script, Pacifico, Open Sans, Raleway, Nunito, Bebas Neue and Sans/Serif Noto families for Tamil, Devanagari and Telugu. All have accompanying SIL OFL licenses under `assets/fonts/`. The picker previews each family in its own typeface. TTF/OTF imports load locally; damaged imported fonts are skipped at startup. Backup ZIPs include project images, linked photo-column images and used imported fonts.

## Rendering and practical limits

- The referenced Stitch PNG/HTML exports were absent. The app follows the supplied tokens and screen descriptions; see `design/DESIGN.md`.
- PDFs contain raster pages rendered by Flutter, preserving the same typography and Indian-script shaping as image exports. PDF text is not vector/selectable text and font files are not embedded as PDF text fonts.
- Flutter performs drawing/text shaping on its rendering isolate. Image encoding, XLSX/CSV parsing, PDF packaging and ZIP work run in worker isolates. Export processes recipients sequentially to bound image memory. Combined PDFs split into volumes of at most 150 pages.
- Original print size interprets source crop dimensions at a 150-DPI reference; 300/600 DPI increase output pixels. Canvases above 65 megapixels are rejected with a lower-DPI/size message. Device RAM and processing time still limit very large exports.
- XLSX formulas use cached values when present; there is no calculation engine. Formulas without cached results become blank. Legacy XLS needs conversion. Date columns work best as ISO text; numeric cached dates can be formatted through the date variable filter.
- Reimport replaces the dataset and clears recipient-specific overrides. Master layers remain. Use a backup before replacing a dataset you want to keep.
- Background crop is stored per imported image; it is not a recipient-specific background exception. Locked layers reject movement, resizing, rotation and styling until unlocked.
- Native picker permissions, camera process-death recovery, iOS output/sharing and sustained large exports need physical-device qualification. Broad storage permissions are not requested.
- Android/iOS are the intended targets. Other Flutter platform scaffolding is retained but is not release-qualified; web is unsupported because this implementation uses native files and SQLite.

## Free dependencies

See `pubspec.yaml`, `pubspec.lock` and `legal/PACKAGES.md`. Drift, path_provider_foundation and image have deliberate compatibility pins; the Excel reader requires archive 3.x. Flutter's license registry includes dependency notices. Keep all bundled font licenses with redistributed assets.

## Verification

Tests cover template resolution, safe/collision-free filenames, CSV/TSV and header handling, recipient override isolation, master editing, history, atomic SQLite rollback/reopen, portable backups, actual image/ZIP export and 150-page PDF volume splitting. Widget tests cover the six screens, contextual toolbar and font picker at portrait and compact landscape sizes. Final checks include `flutter analyze --no-pub`, the complete test suite through the temporary runner, and an Android debug APK build. See the delivery response for their final results.
