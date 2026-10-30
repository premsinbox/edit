# Universal canvas controls

All editable `LayerModel` objects use the same `CanvasWorkspace`, `ElementSelectionOverlay` and `ElementGeometry`. This includes text, images, QR codes, signatures, shapes, and image-backed frames, stickers, icons, overlays and templates. Different layout ratios and page overrides use the same normalized coordinates and stable element/recipient IDs. This change extends the existing canvas and page workflow; it does not add a separate carousel-generation product.

## Interaction

- Tap an element to select it; tap empty workspace to deselect. Drag the selected body with one finger to move it. Hit detection follows the rotated rectangle.
- Eight purple knobs with white borders and circular shadows resize the frame. Artwork and fitted text preserve proportions at every handle by default, so an edge drag scales the visible content with its frame. Freeform artwork uses Stretch so directional resizing changes the pixels with the frame. QR frames preserve their proportions at every handle. The opposite edge/corner stays anchored, including on rotated elements.
- Use **Proportions** in the image toolbar or **More → Allow freeform corners** to change the corner constraint.
- Drag the rotation control below the bottom-center edge to rotate around the element's center. Angles gently snap within 3° of 45° increments. **More → Reset rotation** restores zero rotation.
- Floating Copy, Lock/Unlock, Delete and More actions stay within the viewport. Locked layers hide Delete and resize handles; the bottom rotation control remains visible but disabled. The fixed bottom toolbar includes Edit, Font, text styling and shared Transparency, Layers, Position, Nudge actions. A single tap selects text; Edit or a double tap starts live on-canvas editing; it does not open a dialog. While typing, only the selection outline stays visible and the canvas focuses the text at a readable size, restoring the previous viewport when editing ends.
- Two-finger workspace zoom/pan changes the viewport, never the saved dimensions. Controls are positioned after the viewport transform, so visible knobs stay 13px rather than growing with zoom. Touch targets are 44px. Text outlines follow the actual measured frame. Resize targets leave the text center available to drag/pinch, and small elements show a separate Move handle below the frame.
- Locked elements retain a visible selection but reject transforms. The top Unlock action restores editing.

## Text

Text boxes are measured from resolved text, including each recipient's value. Longer text expands the box; very long text reduces its font size to stay within the canvas. Corner dragging scales the font and box together. Font size, bold/italic/underline/strike, alignment, letter/word spacing, line height and case share the same layout and renderer in editor, preview and export. New text starts as “Your Text”, bold at size 64, and uses a clear position when one is available. Typing grows the measured width with caret space; deleting text restores the intended typing size. Geometry is measured independently of device text scaling and viewport zoom. Text auto-fit and scale settings remain available in Advanced. A small horizontal keyboard toolbar provides font, size, bold/italic/underline, alignment, color and spacing. Quick strips offer 15 fonts and preset colors; arrows open full bottom sheets. Format changes remain visible on the canvas until its tick hides the panel. Advanced includes letter/word spacing, line height, auto-fit and box scaling.

## Non-destructive image crop

Choose **Crop** from an artwork's bottom toolbar. Crop mode keeps the frame's position, dimensions and rotation fixed. Drag the image to reposition its source area; pinch or use Image zoom to change its visible area. Crop handles adjust source bounds. **Apply** saves the source rectangle as one undoable edit; **Cancel** or Android Back discards the draft. Other elements and page/scope controls do not move during crop mode. Double-tap resets the crop draft.

Cropping stores normalized source coordinates and uses the original file in preview, PNG, JPG and PDF rendering. It does not generate replacement compressed files. Previously cropped legacy image files remain valid source files.

## Persistence, boundaries and exports

One continuous body drag, handle resize or rotation records one history action. The existing debounced autosave and atomic Drift writes persist the resulting properties; crop parameters round-trip with project backups and recipient-specific diffs. Page-only edits do not change other pages. Default values preserve older JSON layouts, and list-valued crop diffs are compared by value.

The existing bleed policy remains: artwork can extend past the canvas and is clipped at export. Resize dimensions are positive and limited to four times the canvas's longest side; body movement retains a visible part of the element. Selection controls and transient crop drafts are never serialized as artwork. The export service calls the shared painter without editor overlays.

Static layers above/below the selected object have separate repaint boundaries. Transform gestures repaint the selected artwork and lightweight overlay without decoding images or repainting static content on every movement.

The watermark editor follows the supplied screenshot with live preview, opacity/size/rotation sliders and pattern presets. Physical-device performance, camera/permission flows and iOS compilation retain the qualification limits described in the main README.

Imported images and signatures initialize their frames from the decoded aspect ratio and retain a meaningful filename/label. QR creation/editing asks for a real spreadsheet column or custom content and previews the resolved code; blank/invalid codes cannot be added or silently exported. The Shapes sheet uses compact vector previews for rectangle, rounded rectangle, circle, line, arrow, triangle, diamond, star and heart; the same paths render on the canvas and in exports.
