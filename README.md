# Bulk Image

Design one master image and generate a personalized image for every spreadsheet row. The concept is similar to Photoshop variables/data sets: a header such as `Name` becomes a `{Name}` text layer, with a fixed position and a different value on every generated image.

Android application ID and namespace: `com.widgettree.bulkimage`.

## Main workflow

1. **Master:** choose a design from Gallery, Camera or Files. The first uploaded master sets the page aspect ratio. “Master for all” is the default; additional backgrounds can be paired in order or by a spreadsheet column.
2. **Data:** select one or more CSV, TSV or Excel `.xlsx` files. Preview a worksheet, select its header row, and optionally combine all imported worksheets. Matching columns are merged by name. Duplicate and blank headers receive distinct names. Empty rows are excluded.
3. **Design:** tap a column chip to insert its variable. Drag, resize and style the layer once. Preview previous/next data rows without changing edit scope. “All pages” applies changes to the master. “This page” creates an exception for the current row. Add logos, images, signatures and QR codes in the same editor. “Apply to All Pages” promotes a selected layer and removes that layer's page exceptions.
   Text and artwork can also be added independently to a single page. In Master, choose **This page** before cropping or selecting another background; choose **All pages** to update every background crop. **Apply crop to all pages** copies the current crop across the batch. Select an image layer and use **Crop** for the same scope controls on added artwork.
4. **Export:** generate all active rows or selected pages as PNG (default), JPG or PDF. ZIP bundles include the generated files. Share/save sends the ZIP, or all files when ZIP is disabled. Every export uses a new output directory.

**Example:** one master + a `Name` column containing 20 non-empty data rows = 20 personalized images. The header is not an output row. Skipped rows are excluded. An image layer added with “All pages” appears in the same position on every output.

Reimport replaces the current dataset and resets page-specific exceptions; master layers are preserved. Combining sheets uses the selected header row in every sheet. Use the preview to check that the files have compatible structure.

## Platform permissions

- Android declares `CAMERA` and an optional camera hardware feature. The existing `image_picker` plugin requests the camera permission when Camera is tapped. Denial shows an actionable message. Nothing is requested on startup.
- Gallery uses the native image picker and its scoped photo access. Broad storage/media permissions are not required for this selection workflow. Files and spreadsheets use the system file picker.
- iOS has camera/photo library usage descriptions specific to this app; unrelated location permission descriptions were removed.

See [Android permission guidance](https://developer.android.com/privacy-and-security/minimize-permission-requests) and [image_picker setup](https://pub.dev/packages/image_picker).

## Source map

| Folder | Responsibility |
| --- | --- |
| `lib/bloc/dashboard` | Project listing, creation, duplication and trash |
| `lib/bloc/project` | Dataset, master/page scope, selection, history and queued autosave |
| `lib/bloc/crop` | Crop presets and background transforms |
| `lib/bloc/data_import` | Import action adapter |
| `lib/bloc/export` | Export selection, progress, cancellation and sharing |
| `lib/data/models` | Serializable project, rows, layers, backgrounds and export options |
| `lib/data/parsers` | CSV/TSV and XLSX ZIP/XML parsing in an isolate |
| `lib/data/repositories` | Project JSON, copied assets/fonts, backups and snapshots |
| `lib/render` | Shared canvas/export painter, template resolution and file generation |
| `lib/ui` | Dashboard, workflow steps, canvas gestures and editing tools |
| `lib/core` | Theme, constants, image source selection, fonts and file helpers |
| `test` | Data, scope/history, real PNG/ZIP export and responsive layout regressions |
| `android`, `ios` | Native app configuration and plugin integration |
| `web`, `macos`, `linux`, `windows` | Flutter platform scaffolding; not independently qualified for release |

Internal `Certificate*` class names and the existing project storage directory are retained so saved projects remain readable.

## Template expressions

- Spreadsheet values: `{Name}`, `{Course}`, `{Date|dd MMM yyyy}`.
- Text case: `{Name|upper}`, `{Name|lower}`, `{Name|title}`.
- Numbering: `{#}`, `{#:101:3}`; letters: `{ABC}`, `{abc}`.
- Date helpers: `{today}`, `{date+}`, `{day}`, `{month}`, `{year}`, `{weekday}`.
- Output names also support `{project}`. The default is `{project}_{#}`.

A spreadsheet header takes precedence over a built-in expression with the same name. Known blank values render blank and are reported by the data health check. Missing column references are reported as errors before export.

## Development and verification

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --debug --target-platform android-arm64
```

Regression tests cover Unicode/quoted CSV, delimiter handling, XLSX relationship paths/sparse cells, header normalization, merged datasets, 20-row expansion, fixed placement, scope/deletion/undo/redo, row skipping and actual PNG/ZIP contents. Layout tests cover phone portrait and landscape at normal and enlarged text sizes.

## Release boundaries

- Excel means `.xlsx`; legacy `.xls` must be converted first. Formulas use workbook-cached values; there is no formula calculation engine. XLSX number/date style formatting is not interpreted, so date cells may arrive as Excel serial values; export date columns as ISO text when formatting them in templates.
- Downloaded/custom fonts depend on platform font availability. Font names listed in the UI are not all bundled font files.
- File paths are local to the device. Project backup portability and process-death recovery during camera capture need device qualification.
- Camera denial/retry, Android Photo Picker versions, iOS permissions, long-running cancellation and large datasets need physical-device checks.
- Android release currently uses the repository's debug signing configuration. Configure production signing before Play Store delivery.

See [product delivery notes](docs/PRODUCT.md) for behavior and remaining release checks.
