## 0.9.1


* `-insertUTF32Character:` leaked the string it built for the text layer. It now
  hands it to the autorelease pool like the other text editors
  (`-backspaceCharacter`, `-deleteCharacter`), so typing no longer grows the heap







* README now shows how to add MulleGraphics as a CMake subproject with FetchContent (including its full dependency list), alongside the existing mulle-sde and clib paths
* API reference documents the new `truncationMode` property and `CATextLayerTruncationMode` (None/Tail/Middle), the `-displayTextUTF8Data` / `-setDisplayTextUTF8Data:` accessors, and the caret-resolution additions (`resolvePendingCursorPosition`, `rowsAndGlyphsAreStale`, `textX`/`selectionByteRangeInRow:`)
* RELEASENOTES records the 0.9.0 text-truncation feature and the CATextLayer caret/selection fixes


feature: add ellipsis truncation to CATextLayer

* new CATextLayerTruncationMode with None, Tail and Middle modes, exposed
  through the truncationMode property, shortens text wider than the layer
* Tail keeps the head ("a very long fami..."), Middle keeps both the head
  and the tail ("a very...mily name"), since names differ at the end
* the shortened string is kept separately and returned by the new
  -displayTextUTF8Data / -setDisplayTextUTF8Data: accessors, so the
  layer's own -textUTF8String still reports the untruncated text
* shortening applies to single-line, non-editable layers only; editable or
  actively selected layers keep the full text so caret and selection stay
  aligned with the real ranges



* cursor position is now resolved from the byte offset after edits, so the caret lands where the text actually is instead of on stale rows
* deleting a selection and replacing a word now keep the caret at the correct character offset
* new `-updateRowsAndGlyphsWithContextIfNeeded:` layouter method to refresh rows on demand
* layouter now invalidates and recomputes the text properties generation count when row/glyph arrays are stale






* caret now resolves correctly after typing or backspacing at wrapped row boundaries and trailing whitespace, instead of dropping characters
* selections now work correctly in text with multibyte UTF-8 characters, both when drawing and deleting
* copied text layers now retain insets, vertical alignment, line break mode, cursor paint and text background
* selected text now blends ClearType fringes against the effective (composited) selection color, so unselected parts of a row are no longer tinted
* selection rectangles no longer leak a sliver of color into unselected rows


## 0.8.1





* `UITextAlignmentMiddle` now centers the row block using `(height - rowsHeight) / 2 + ascender` for single-row text instead of placing the baseline at `height / 2`
* single-row Middle no longer mispositions the baseline below the canvas center line; the baseline is consistently derived from the row block for both single- and multi-row text






* add ``find_package()`` support so unrelated cmake projects can consume MulleGraphics
* add ``add_subdirectory()`` support, staging public headers for embedded builds
* propagate force-link (whole-archive) requirements of static initializer libraries to consumers
* embed a UTF-8 active code page manifest in Windows executables

## 0.8.0




feature: add factory animation APIs and rename animation constructor

* new `CABasicAnimation+CGColor animationWithProperty:` factory as the recommended way to build color animations **BREAKING**: `CGPaint(CAAnimation) createAnimationFrom:` renamed to `animationFrom:`
* updated demo and test programs to use the new factory and layouter APIs


### 0.7.56

Various small improvements
