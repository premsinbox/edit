# Workflow logic audit — October 26–27, 2026

This pass reviewed every route and the shared project/history, rendering, spreadsheet, storage and export services. Findings below describe concrete defects and their fixes; passing automation does not guarantee the absence of every possible defect.

| Area | Defect and correction | Evidence |
| --- | --- | --- |
| Images | Appending backgrounds previously invoked Original with Apply to all and reset older crops. New assets now append in one undoable change; the first sets the canvas ratio and later imports preserve it. | Crop/first-import regressions |
| Images | A picker could finish after its screen/project changed. Late imports now stop, release descriptors/buffers and remove uncommitted copies. Removal preserves the remaining selected image and its preset. | Context guards; selection tests |
| Data | Pending cell, column, rename, clear and import actions could apply to a replaced project. They now verify document identity after asynchronous steps. | Real-route late-cell regression and worksheet tests |
| Data/history | Removing or skipping earlier recipients shifted the current page to another person. Focus now follows recipient IDs, page indexes are clamped and inactive export choices are pruned. Deleted rows also remove custom filenames. | Focus, skip, delete and undo regressions |
| History | Undo/redo restored an earlier workflow step while leaving the current route on screen. Document content now restores while the current step/progress remains intact. | Cross-step undo/redo test |
| Autosave | A handled failed write remained in the queued future and could escape a later clean flush. The queue now stores a handled result and dirty edits remain retryable. Failed saves block switching projects or leaving through Projects, retaining the current edits. | Injected write-failure/retry test |
| Design | This page is disabled when no recipient exists, preventing an apparent page edit from changing the master. | Empty-recipient widget regression |
| Design | Reordering a master text layer wrote its fitted page geometry back to the template. Reordering now moves the original stored layer. | Full layer JSON comparison |
| Design | Image, signature, QR, shape, crop, fit, column-link and watermark actions could finish in another project/page scope. Pending actions now expire on document, recipient or scope change. | Context and actual late-decode tests; reviewed guards |
| Preview | Warnings inspected only master layers and missed invalid page overrides and whitespace-only cells. Warnings now inspect the resolved page. Filtered Select all now adds visible pages without erasing previous choices. | Warning and filtered-selection regressions |
| Preview | A late filename editor could overwrite another project's filename settings. Apply verifies the original document. | Identity guard and existing filename tests |
| Export | Leaving the route during encoding, saving or sharing could interrupt work. Back/project/step navigation now waits until completion or explicit export cancellation. Save/Share remain the completion actions. | Busy navigation and existing cancellation/sharing tests |
| Dashboard/backups | Restoring an identically named backup could rename the older project. Restored names are made unique before saving. | Actual backup/restore round trip |
| Fonts | Import could overwrite a bundled/custom family or an existing font file, and could set state after its picker closed. Imports now choose an unused name, clean failed new copies, block repeated taps and check mounting. | Real font import collision test |
| Settings | Write errors from UI callbacks could become unhandled futures; folder selection could finish after the screen closed. UI persistence reports failures, late callbacks stop and failed path saves restore the previous choice. | Storage failure test and reviewed controller guards |
| Startup/model | Early splash skip could bypass warm-up; late startup could navigate after disposal. Skip now awaits shared warm-up and navigation checks lifecycle. Stored step/ratio values are normalized before rendering. IDs use 128 random bits rather than a timestamp alone. | Model/rapid-ID tests and startup review |

The full regression suite includes the prior image/text/QR/signature/shape/watermark tools, selection/zoom/crop, layered page overrides, spreadsheet merging, page ranges, every export format, PDF volume limits, cancellation, filenames, sharing, Downloads channel and theme/layout checks. Captures for this pass are under `build/deliverables/logic-audit-ui/`.

Native phone checks and final build/test totals are recorded in `VERIFICATION.md` and the delivery logs. No premium package, account, analytics service or automatic message sending was added.

Final verification: 344 tests pass, analysis is clean, and the compact ARM64 APK builds and verifies its Android v2 signature. No phone was connected on October 27 for native scenario testing.
