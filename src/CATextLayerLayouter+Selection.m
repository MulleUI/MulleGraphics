//
//  CATextLayerLayouter+Selection.m
//  MulleGraphics
//
//  Copyright (c) 2025 Nat! - Mulle kybernetiK.
//  All rights reserved.
//
//
//  Redistribution and use in source and binary forms, with or without
//  modification, are permitted provided that the following conditions are met:
//
//  Redistributions of source code must retain the above copyright notice, this
//  list of conditions and the following disclaimer.
//
//  Redistributions in binary form must reproduce the above copyright notice,
//  this list of conditions and the following disclaimer in the documentation
//  and/or other materials provided with the distribution.
//
//  Neither the name of Mulle kybernetiK nor the names of its contributors
//  may be used to endorse or promote products derived from this software
//  without specific prior written permission.
//
//  THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
//  AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
//  IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
//  ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE
//  LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
//  CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
//  SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS
//  INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN
//  CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE)
//  ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
//  POSSIBILITY OF SUCH DAMAGE.
//
#import "CATextLayerLayouter+Selection.h"

#import "import-private.h"

#import "CATextLayerLayouter+Cursor.h"
#import "CATextLayerLayouter+Layout.h"
#import "CATextLayerLayouter+RowsAndGlyphs.h"
#import "CATextLayer.h"


@implementation CATextLayerLayouter( Selection)

- (void) selectionInRow:(NSUInteger) i
              textRange:(NSRange) textRange
            selectionX:(CGFloat *) outX
         selectionWidth:(CGFloat *) outWidth
{
   NSInteger                       x;
   NSRange                         selectionRange;
   struct UIGlyphPosition          *glyphs;
   struct CATextLayerLayouterRow   *row;
   NSUInteger                      nGlyphs;
   CGFloat                         startX;
   CGFloat                         endX;

   *outX     = 0;
   *outWidth = 0;

   // get glyphs for current row
   row     = _mulle_structarray_get( &_rowArray, i);
   glyphs  = _mulle_structarray_get( &_glyphArray, row->glyphRange.location);
   nGlyphs = row->glyphRange.length;

   //
   // The selection is a range of characters, like glyphRange, while textRange
   // is in UTF8 bytes. Only for ASCII are the two the same, so intersect with
   // the glyph range (before this, a selection in text with multibyte
   // characters aborted here).
   //
   selectionRange = NSIntersectionRange( NSRangeMake( row->glyphRange.location, nGlyphs),
                                        _selection);
   if( ! selectionRange.length)
      return;

   // compute area by removing unselected characters
   // "a[iiii]a"

   x = selectionRange.location - row->glyphRange.location;
   if( x + selectionRange.length > nGlyphs)
      return;

   startX = glyphs[ x].x;
   endX   = glyphs[ x + selectionRange.length].x;
   
   *outWidth = endX - startX;
   if( *outWidth < 0.1)
   {
      *outWidth = 0;
      return;
   }

   *outX = startX;
}



//
// The layer draws a row in runs, so that ClearType can blend the selected
// characters against the selection color and the rest against the text
// background. This reports the selected part of row i as a byte range within
// the text, or { 0, 0 } if the selection does not reach into the row.
//
- (NSRange) selectionByteRangeInRowAtIndex:(NSUInteger) i
{
   struct CATextLayerLayouterRow   *row;
   struct mulle_utf8data           data;
   struct mulle_utf8data           bytes;
   NSRange                         range;

   if( ! _selection.length)
      return( NSRangeMake( 0, 0));

   row   = _mulle_structarray_get( &_rowArray, i);
   data  = [_textLayer textUTF8Data];
   bytes = mulle_utf8data_range_of_utf32_range( data, _selection);
   if( ! bytes.characters || ! bytes.length)
      return( NSRangeMake( 0, 0));

   range.location = bytes.characters - data.characters;
   range.length   = bytes.length;

   return( NSIntersectionRange( range, row->textRow.range));
}


//
// Rows are drawn in runs when they contain a selection (see -drawInContext:).
// A run can not rely on the text alignment to place it, that would place every
// run by its own width, so the layer needs to know where the row starts.
//
- (CGFloat) textXInRow:(NSUInteger) i
{
   struct CATextLayerLayouterRow   *row;
   struct UIGlyphPosition          *glyphs;
   NSUInteger                      nGlyphs;

   row     = _mulle_structarray_get( &_rowArray, i);
   nGlyphs = row->glyphRange.length;

   // an empty row (or no glyphs computed at all) starts at 0
   if( ! nGlyphs ||
       row->glyphRange.location >= _mulle_structarray_get_count( &_glyphArray))
      return( 0.0);

   glyphs = _mulle_structarray_get( &_glyphArray, row->glyphRange.location);
   return( glyphs[ 0].x);
}


// #1 When selecting left, one on the right of the actual
//    cursor is being selected
// #2 When selecting right, there is no way to deselect all
//
- (void) startSelectionAtPoint:(CGPoint) point
{
   NSUInteger   i;
   CGPoint      origin;

   origin = [_textLayer origin];
   point.x -= origin.x;
   point.y -= origin.y;

   i = [self characterOffsetOfGlyphAtPoint:point];
   if( i == NSNotFound)
      return;

   _selection      = NSRangeMake( i, 0);  // memorize start
   _startSelection = i;
}


- (void) adjustSelectionToPoint:(CGPoint) point
{
   NSUInteger   i;
   CGPoint      origin;

   origin = [_textLayer origin];
   point.x -= origin.x;
   point.y -= origin.y;

   i = [self characterOffsetOfGlyphAtPoint:point];
   if( i == NSNotFound)
      return;

   // is cursor to the left ?
   if( i <= _startSelection)
      _selection = NSRangeMake( i, _startSelection - i);
   else
      _selection = NSRangeMake( _startSelection, i - _startSelection);
#if 0
   fprintf( stderr, "Selection: %.*s (%ld, %ld)\n",
         (int) _selection.length, &_data.characters[ _selection.location],
         (long) _selection.location,
         (long) _selection.length);

#endif
}


- (void) selectAll
{
   NSRange   range;

   range = [self textRange];
   CATextLayerLayouterLog( CATextLayerLayouterDebugSelection,
      "textRange={%tu,%tu} text=\"%s\"",
      range.location, range.length, [_textLayer textUTF8String]);
   [self setSelection:range];
   [self setCursorPosition:MulleCursorPositionMax];
}


- (void) deselectAll
{
   CATextLayerLayouterLog( CATextLayerLayouterDebugSelection, "");
   [self setSelection:NSRangeMake( 0, 0)];
}


- (void) deleteSelection
{
   struct mulle_utf8data   data;
   struct mulle_utf8data   bytes;
   NSRange                 byteRange;
   NSRange                 textRange;

   CATextLayerLayouterLog( CATextLayerLayouterDebugSelection,
      "selection={%tu,%tu} text=\"%s\"",
      _selection.location, _selection.length, [_textLayer textUTF8String]);

   data = [_textLayer textUTF8Data];
   if( ! data.characters || ! data.length)
   {
      CATextLayerLayouterLog( CATextLayerLayouterDebugVerbose, "empty data, bail");
      [self setSelection:NSRangeMake( 0, 0)];
      return;
   }

   //
   // The selection counts characters, the text is UTF8 bytes. This used to
   // remove _selection.length bytes at the character offset, which deleted
   // garbage in text with multibyte characters (and could split a
   // codepoint).
   //
   textRange = [self textRange];
   if( _selection.location + _selection.length > textRange.length)
   {
      CATextLayerLayouterLog( CATextLayerLayouterDebugVerbose,
         "selection out of range: loc+len=%tu > characters=%tu",
         _selection.location + _selection.length, textRange.length);
      [self setSelection:NSRangeMake( 0, 0)];
      return;
   }

   bytes = mulle_utf8data_range_of_utf32_range( data, _selection);
   if( ! bytes.characters || ! bytes.length)
   {
      CATextLayerLayouterLog( CATextLayerLayouterDebugVerbose,
         "selection is empty, bail");
      return;
   }

   byteRange = NSRangeMake( bytes.characters - data.characters, bytes.length);

   mulle_buffer_do_inflexible_filled( buffer, data.characters, data.length)
   {
      mulle_buffer_remove_in_range( buffer, byteRange);
      data.length = mulle_buffer_get_length( buffer);
      data.characters[ data.length] = 0;
      [_textLayer setTextUTF8Data:data];

      CATextLayerLayouterLog( CATextLayerLayouterDebugSelection,
         "after delete: text=\"%s\" cursor=(%td,0)",
         [_textLayer textUTF8String], _selection.location);

      [_textLayer setCursorPosition:MulleCursorPositionMake( _selection.location, 0)];
      [self setSelection:NSRangeMake( 0, 0)];

      // -setCursorPosition: clears the pending caret. But the rows still
      // belong to the old text, so the next insert must resolve its caret
      // from the byte offset where the selection was removed.
      _pendingCursorCharacterOffset = byteRange.location;
   }
}


@end
