# Bulk Image product delivery

## Product contract

The unit of generation is a non-empty, enabled spreadsheet data row. A master contains the background and shared text/image/QR/signature layers. A variable layer binds to an imported header. Its geometry belongs to the master; its value comes from the row being rendered. A batch with 20 enabled rows produces 20 image files in PNG/JPG mode, or 20 pages in combined PDF mode.

The editor and exporter use the same painter and template resolver. Previewing a row must never silently change scope. Explicit page edits override that row. Applying a layer to every image clears that layer's exceptions. Skipping/deleting rows must not shift another row's exception onto the wrong image.

## Delivery choices

- Four steps remain visible: Master, Data, Design, Export. Design/export require a master and active data.
- Master-for-all and PNG export are the defaults because bulk personalized images are the core use case.
- Native source selection separates Camera, Gallery and Files. Permissions occur at the relevant action.
- Editing toolbar glyphs are 28 logical pixels with minimum 64-pixel tools. Standard actions use 48-pixel minimum targets. Variable chips stay available above the canvas.
- Text and image insertion follow the same explicit All pages / This page scope. Both background crops and added image crops are saved per page, with crop-to-all and reset controls. Applying a crop across an existing shared image layer preserves each page’s asset choice and position.
- The canvas fits the available viewport on first display. Portrait designs retain their uploaded aspect ratio.
- Import preview prevents silent data replacement. Replacement resets page exceptions but preserves the master. Empty imports keep the existing dataset and explain what to correct.
- Duplicate headers cannot overwrite cells. Header names containing template delimiters are normalized. Combined sheets align columns by header name and fill missing values with blanks.
- Autosave writes are serialized. Undo/redo records states after each edit. Export runs use separate folders and release raster resources after each page.
- Missing media produces export errors instead of silently delivering a placeholder. Errors, partial results and cancellation remain visible.

## Automated acceptance

The regression suite exercises import edge cases, 20-row expansion, master/page changes, applying to all, scoped deletion, undo/redo and exception placement after skipping a row. It also creates 20 actual PNGs, checks their dimensions and shared artwork pixels, and verifies the ZIP contains every PNG.

Responsive tests exercise the three setup/design screens at 375×812 and 812×375 logical pixels, with normal and 1.3× text scaling. These are layout checks, not a substitute for physical-device interaction and visual review.

## Before production release

1. Test camera grant, deny, permanently denied, cancel and Android activity recreation. Confirm any recovered image returns to the correct project and action.
2. Test gallery/files and sharing on supported Android versions, including scoped access and a device without a camera.
3. Qualify iOS and other target platforms separately.
4. Verify fonts and scripts required by actual customers, long names, rotated text and manually uploaded fonts.
5. Test large datasets and high-resolution masters on a low-memory phone; verify cancellation, partial files and app resume.
6. Decide whether to add legacy XLS, styled XLSX dates/numbers and formula recalculation. The current supported import format is CSV/TSV/XLSX cached values.
7. Make copied projects and backups portable across devices; existing absolute asset paths require migration for that feature.
8. Configure release signing, launcher artwork, supported OS policy and store assets. Do not distribute the debug-signed build as a production release.

## Verification on 19 October 2026

- `flutter analyze --no-pub`: no issues.
- `flutter test --no-pub`: 20 tests passed, including independent/shared text and images, per-page crop persistence, crop-to-all propagation, real crop-handle gestures, rendered crop pixels, 20-image PNG/ZIP export and portrait/landscape layouts.
- `flutter build apk --debug --no-pub --target-platform android-arm64`: succeeded.
- Merged Android manifest: application ID `com.widgettree.bulkimage`, camera permission, optional camera hardware, and no broad gallery/storage permission.
- `git diff --check`: clean.

The debug APK is at `build/app/outputs/flutter-apk/app-debug.apk`. Physical-device permission behavior and production signing remain unverified release checks.
