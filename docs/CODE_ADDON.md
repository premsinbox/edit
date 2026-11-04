# Bulk QR and barcode addon — updated October 31, 2026

November 4 update: the dashboard groups QR/barcodes into one category beside Certificates/images. Custom layout changes show a live draft preview before Apply. Mobile/Printing Export recommendations are local output settings and preserve the document's Preview layout. Layout choices appear only in Preview; formats and page selection share a card in Export. Test AdMob placements reuse the existing screens; see [ADS.md](ADS.md). Existing certificate models, APIs, generation and editing remain in the same pipeline.


## Compatibility and structure

This extends the existing GetX / Drift certificate workflow. It adds no independent generator module or database migration. Projects default to `generationMode: certificate`; legacy QR layers default to `code.enabled: false` and retain QrValidator/QrPainter and existing PNG/PDF export behavior. Existing JSON, data import, overrides, selection, backup, undo/redo, filenames and Save/Share remain in use. Added fields are stored in the existing project JSON.

- Dashboard selects Certificate / QR Code / Barcode. QR/barcode projects reuse `/images` as Setup, then the existing Data, Preview and Export routes. Design remains an optional canvas route; certificates retain all five steps.
- `CodeOptions` extends QR and barcode elements with format, colors, quiet zone, QR correction/logo, label and duplicate handling. `CodeLayout` stores units, DPI and print geometry. Optional `fitToPage` defaults to false for existing projects; `cell(index)` provides the shared physical rectangle used by preview and PDF. The existing renderer and universal selection handles draw and edit these elements.
- `CodeService` centralizes encoding/normalization and per-row validation. Data can come from the existing spreadsheet importer, pasted lines or an isolate-generated numeric sequence. Leading zeros and large sequence start values are preserved. Data replacement uses the existing undo and override-reset behavior.
- `ExportWorker` is reused for code SVG creation, digital decoding, PDF assembly and ZIP. Code-only batches avoid copying the full table into each job. Raster encoding, cancellation and cleanup retain the original pipeline.

## Features

Six formats: QR, Code 128, Code 39, EAN-13, UPC-A and Data Matrix. Retail formats validate supplied check digits or calculate a missing final digit. Code 39 reports its allowed uppercase set; Code 128 and Data Matrix currently accept ASCII. QR supports Unicode. Validation identifies missing columns, invalid format/length/check digit and duplicate values. Duplicate rejection retains the first occurrence and marks later rows; it is optional. Disabled rows are excluded. Optional label text supports column variables.

Code templates and physical size presets include square codes, retail/inventory labels, A4 label sheets, shipping labels and thermal/roll sizes. A code may also be added as a mapped certificate element. QR logos use a 16% center area and force high error correction. Missing or unreadable logos are reported rather than silently omitted.

Production preview uses the existing certificate painter: vectors for codes and text on screen, bounded image decoding for artwork, pinch/scroll zoom, pan, Fit/100%, millimeter rulers and movable guides. Guides/rulers are workspace aids and are not exported. Width/height support mm, cm, inches and pixels at 150/300/600 DPI. Custom certificate dimensions persist, and changing units preserves physical dimensions.

PNG/JPG are raster. PNG records the chosen DPI (or effective resolution for a 4K override). SVG declares its physical width/height in millimeters and keeps pixel coordinates in its viewBox. SVG keeps code rectangles as vectors. Mixed certificate SVG preserves original layer order by interleaving raster artwork/text segments with vector code elements at the chosen resolution. PDF consumes those SVGs, retaining vector codes. RGB/JPEG/palette embedded images are normalized to RGBA inside the worker for compatibility with the pinned PDF SVG reader. Existing certificate PDF without enhanced code elements retains its previous raster path.

Combined code PDFs support label sheets (rows, columns, gaps and margins), multiple pages, and roll/thermal media sizes. PNG/SVG export one design per file. Code per-page PDF exports one print sheet per file; certificate per-page PDF keeps one certificate per file. ZIP packages individual files. Selected pages use the existing recipient-ID selection and retain source order. Invalid rows are reported while valid rows complete. Partial cancellation keeps completed outputs and removes unfinished files.

Completed outputs use existing Save (Downloads on Android), Share and installed direct-share targets. Code projects add system Print via a small native channel, with no printing SDK dependency. History retains the last 20 successful output records per project and reopens existing files; moving/deleting an output does not regenerate it silently. PDF volumes can be selected individually for printing.

Scan check decodes an isolated code sample at its actual output pixel dimensions, including the chosen colors and QR logo. It checks a minimum two pixels per module and compares decoded data to the normalized requested value. It can run once in Preview or for each exported code. It needs no camera permission. It does not certify a printer, material, physical scanner, or code obscured by another layer; verify a printed sample before production.

## Packages and limits

All packages are free. `barcode 2.2.9` was already a locked transitive dependency and is now direct. `zxing_lib 1.1.4` plus its `charset 2.0.1` dependency add digital decoding. Existing dependency versions are retained. Notices are in `legal/packages/`.

The current certificate image/canvas limits remain: bounded decoded asset caches, one background worker per export, a 65-megapixel output ceiling and memory-bounded PDF volumes. Code dimensions are limited to 2000 mm; sheets support up to 1000 cells. Large raster or scan-every-row batches take longer than vector-only export. A 1000-code vector ZIP is covered by an integration test; this does not establish a universal phone performance target.

## Verification

See `docs/VERIFICATION.md` and `build/deliverables/addon-*-results.txt` for final checks. Automated tests cover legacy defaults, six-format decode, Unicode QR/logo decode, check digits, duplicate and column errors, paste/sequence, selected pages, physical units, multi-page vector PDF, embedded logo PDF, cancellation, 1000-code ZIP, print method-channel parameters, history reopening, setup recovery and screen layouts. Device/OS qualification is recorded separately from automated checks. iOS printing code is included but has not been built or exercised on an iOS device.
