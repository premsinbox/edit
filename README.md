# Bulk Certificate Editor

Bulk Certificate Editor is a lightweight Flutter app for designing one certificate template and generating many personalized certificates from spreadsheet rows. The UI uses a clean black-and-white Canva-style editor with a neutral canvas backdrop, 12px cards, contextual bottom tools on phones, and a three-pane layout on wider screens.

## What is included

- Dashboard with projects, templates, trash, search, duplicate, backup/share, restore and dark mode.
- Four project steps: Images, Data, Design and Export.
- Multi-background handling with crop presets, rule-of-thirds preview, selected-image batching, flip and effects.
- CSV, TSV and XLSX import in a background isolate using `archive` + `xml`.
- Data health checks for blank template fields, duplicate names, unused columns and missing columns.
- Canva-style design tab with page thumbnails, master/page-only scope, dynamic column chips, text/image/QR/signature tools and layer controls.
- Handwritten signature screen.
- Shared `CertificatePainter` for canvas, thumbnails and export.
- PDF, JPG and PNG export with DPI/quality controls, filename patterns, duplicate-name resolution, optional ZIP and `share_plus`.
- Atomic local storage: each project uses `project.json`, `data.json`, `assets/`, `fonts/` and `versions/`.

## Setup

```bash
flutter pub get
flutter analyze
flutter build apk --debug
flutter run
```

The app is Android-ready. iOS, desktop and web are supported by Flutter where the selected plugins are available.

## Folder map

```text
lib/
  main.dart
  core/
    constants/        App constants, page size and export limits
    fonts/            Built-in font lists and custom font loader
    theme/            Light/dark black-and-white theme
    utils/            Atomic JSON, debouncer and filename sanitizer
  data/
    models/           Project, row, element, background, crop and export models
    parsers/          CSV/TSV/XLSX parser running in isolates
    repositories/     Local project storage, backup and versions
  render/
    certificate_painter.dart
    text_template_engine.dart
    export_engine.dart
  bloc/
    dashboard/        GetX dashboard controller
    project/          GetX project/editor controller
    crop/             Crop controller
    data_import/      Import controller
    export/           Export controller
  ui/
    dashboard/
    editor/
      steps/          Images, Data, Design and Export views
    widgets/canvas/   Canvas, inspector and layers widgets
```

## Template syntax

Text and QR elements support:

```text
{Name}
{Name|upper}
{Name|lower}
{Name|title}
{Date|dd MMM yyyy}
{#}
{#:101:3}
{ABC}
{abc}
{date+}
{day}
{month}
{year}
{weekday}
{today}
```

Filename patterns support the same row fields plus `{project}` and `{#}`.

## Offline fonts

The editor exposes Latin display font names plus Noto families for Tamil, Devanagari, Telugu, Kannada, Malayalam, Bengali, Gujarati and Gurmukhi. Custom `.ttf` and `.otf` files can be uploaded per project and are stored under the project `fonts/` folder.

For PDF export, certificates are rendered as images before being embedded in the PDF. That keeps Indian scripts visually faithful in PDF readers and printers.

## Verification

Verified on this workspace:

```bash
flutter analyze
flutter build apk --debug
```

`flutter test` is not run because this project currently has no `test/` directory.
