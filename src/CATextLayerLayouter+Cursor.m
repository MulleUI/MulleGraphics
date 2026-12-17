//
//  CATextLayerLayouter+Cursor.m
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
#import "CATextLayerLayouter+Cursor.h"

#import "import-private.h"

#import "CATextLayerLayouter+Selection.h"
#import "CATextLayerLayouter+RowsAndGlyphs.h"
#import "CATextLayer.h"
#include <ctype.h>


@implementation CATextLayerLayouter( Cursor)


- (CGFloat) cursorXInRow:(NSUInteger) i
{
   NSUInteger                      nGlyphs;
   NSUInteger                      x;
   struct CATextLayerLayouterRow   *row;
   struct UIGlyphPosition          *glyphs;

   assert( ! [self rowsAndGlyphsAreStale]);

   if( MulleCursorPositionIsMax( _cursorPosition))
      _cursorPosition = [self maxCursorPosition];

   if( _cursorPosition.y != i)
      return( 0);

   // get glyphs for current row
   row     = _mulle_structarray_get( &_rowArray, i);
   glyphs  = _mulle_structarray_get( &_glyphArray, row->glyphRange.location);
   nGlyphs = row->glyphRange.length;

   // get glyphs
   x = _cursorPosition.x;
   if( x > nGlyphs)
   {
      // behind the last glyph (trailing whitespace) the caret is at the end of
      // the row, which is where the sentinel sits
      x = nGlyphs;
   }

   return( glyphs[ x].x - 0.5);
}



- (CGFloat) offsetNeededToMakeCursorVisible
{
   CGFloat                       diff;
   CGFloat                       min;
   CGPoint                       offset;
   CGPoint                       origin;
   CGRect                        canvas;
   NSUInteger                    nGlyphs;
   NSUInteger                    nRows;
   struct CATextLayerLayouterRow   *row;
   struct UIGlyphPosition        *glyph;
   struct UIGlyphPosition        *glyphs;

   assert( ! [self rowsAndGlyphsAreStale]);

   nRows = _mulle_structarray_get_count( &_rowArray);
   if( _cursorPosition.y >= nRows)
   {
      //MulleUILog( "1");
      return( 0.0);
   }

   // get glyphs for current row
   row     = _mulle_structarray_get( &_rowArray, _cursorPosition.y);
   glyphs  = _mulle_structarray_get( &_glyphArray, row->glyphRange.location);
   nGlyphs = row->glyphRange.length;

   if( ! nGlyphs)
   {
      //MulleUILog( "1a");
      return( 0.0);
   }
      
   if( _cursorPosition.x > nGlyphs)
   {
      //MulleUILog( "2");
      return( 0.0);
   }

   canvas   = [_textLayer canvas];

   // if text fits in visible don't mess with it

   origin   = [_textLayer origin];

   glyph    = &glyphs[ 0];
   offset.x = origin.x + glyph->x;
   if( offset.x < CGRectGetMinX( canvas))
      goto scrolling;
   // use sentinel node to our advantage
   glyph    = &glyphs[ nGlyphs];
   offset.x = origin.x + glyph->x - 2.0;  // overshoot of nanovg
   if( offset.x > CGRectGetMaxX( canvas))
      goto scrolling;

   return( 0.0);

// may need to scroll text to visible
scrolling:   
   glyph    = &glyphs[ _cursorPosition.x];

   offset.x = origin.x + glyph->x - 0.5; // why -0.5 ?
   min      = canvas.size.width * 10.0 / 100.0;

   diff = (CGRectGetMinX( canvas) + min) - offset.x;
   if( diff > 0)
   {
      // MulleUILog( "3 %x");
      return( diff);
   }

   diff = offset.x - (CGRectGetMaxX( canvas) - min);
   if( diff > 0)
   {
      // MulleUILog( "4");
      return( -diff);
   }
   // MulleUILog( "5");
   return( 0.0);
}


- (MulleCursorPosition) cursorPositionForTextOffset:(NSUInteger) offset
{
   MulleCursorPosition           cursorPosition;
   NSUInteger                    nGlyphs;
   NSUInteger                    nRows;
   struct CATextLayerLayouterRow   *row;

   assert( ! [self rowsAndGlyphsAreStale]);

   nRows = _mulle_structarray_get_count( &_rowArray);

   if( ! nRows)
      return( MulleCursorPositionNull); // or ?

   if( offset == NSNotFound)
      return( MulleCursorPositionNull); // or ?

   for( cursorPosition.y = 0; cursorPosition.y < nRows; cursorPosition.y++)
   {
      row     = _mulle_structarray_get( &_rowArray, cursorPosition.y);
      nGlyphs = row->glyphRange.length;

      if( offset < nGlyphs)
      {
         cursorPosition.x = offset;
         return( cursorPosition);
      }
   }

   // hmm shouldn't really happen
   cursorPosition.y = nRows - 1;

   row     = _mulle_structarray_get( &_rowArray, cursorPosition.y);
   nGlyphs = row->glyphRange.length;

   cursorPosition.x = nGlyphs;
   return( cursorPosition);
}


- (MulleCursorPosition) cursorPositionForCharacterOffset:(NSUInteger) offset
{
   NSUInteger   n;

   n = [_textLayer textOffsetForCharacterOffset:offset];
   return( [self cursorPositionForTextOffset:n]);
}


- (NSUInteger) characterOffsetForCursorPosition:(MulleCursorPosition) cursorPosition
{
   NSUInteger                      nGlyphs;
   NSUInteger                      nRows;
   NSUInteger                      i;
   char                            *s;
   char                            *sentinel;
   struct CATextLayerLayouterRow   *row;
   struct UIGlyphPosition          *glyph;
   struct UIGlyphPosition          *glyphs;
   struct mulle_utf8data           data;


   //
   // The rows and glyphs may still be those of the text before the last edit
   // (an edit sets the new text and defers the caret through
   // _pendingCursorCharacterOffset, the rows are rebuilt on the next layout
   // pass). Their glyph .str pointers then point into a text buffer the layer
   // already freed, so walking them here would read freed memory. We have no
   // layout context to rebuild from, so answer from the pending offset the
   // edit left behind, or say "not resolved".
   //
   if( [self rowsAndGlyphsAreStale])
   {
      assert( _pendingCursorCharacterOffset != NSNotFound);
      return( _pendingCursorCharacterOffset);   // NSNotFound when nothing pending
   }

   nRows = _mulle_structarray_get_count( &_rowArray);
   if( MulleCursorPositionIsMax( cursorPosition))
      cursorPosition = [self maxCursorPosition];

   if( cursorPosition.y < 0 || cursorPosition.y >= nRows)
      return( NSNotFound);

   row     = _mulle_structarray_get( &_rowArray, cursorPosition.y);
   glyphs  = _mulle_structarray_get( &_glyphArray, row->glyphRange.location);
   nGlyphs = row->glyphRange.length;

   data     = [self textUTF8DataInTextRange];
   sentinel = &data.characters[ data.length];

   if( cursorPosition.x > nGlyphs)
   {
      //
      // Whitespace at the end of a row is not laid out as a glyph, so a caret
      // behind it is past the last glyph - typing a space and continuing would
      // otherwise find no position and drop every following character.
      //
      // The sentinel glyph marks the end of the row's text. On a row that is
      // followed by another one that is the caret position, as the next row
      // starts at or after it. Only behind the last row does the text go on
      // with characters that have no glyph (trailing spaces), each of them a
      // caret position of its own.
      //
      s = glyphs[ nGlyphs].str;
      if( cursorPosition.y == nRows - 1)
      {
         for( i = nGlyphs; i < cursorPosition.x && s < sentinel; i++)
            mulle_utf8_next_utf32character( &s);
      }
      return( s - data.characters);
   }

   glyph = &glyphs[ cursorPosition.x];
   return( glyph->str - (char *) data.characters);
}


//
// The rows are the truth about where the caret is: a character that does not
// fit its row continues on the next one and whitespace at the end of a row has
// no glyph at all. After an insert those rows are still the ones of the text
// before the edit, so -insertUTF32Character: can't know yet. It leaves the
// offset behind the inserted character here and this turns it into a position,
// called once the rows have been rebuilt (see -updateRowsAndGlyphs...:).
//
- (void) resolvePendingCursorPosition
{
   MulleCursorPosition             cursorPosition;
   NSUInteger                      end;
   NSUInteger                      nGlyphs;
   NSUInteger                      nRows;
   NSUInteger                      offset;
   NSUInteger                      y;
   char                            *s;
   char                            *sentinel;
   struct CATextLayerLayouterRow   *row;
   struct UIGlyphPosition          *glyphs;
   struct mulle_utf8data           data;

   offset = _pendingCursorCharacterOffset;
   if( offset == NSNotFound)
      return;

   _pendingCursorCharacterOffset = NSNotFound;

   nRows = _mulle_structarray_get_count( &_rowArray);
   if( ! nRows)
      return;

   data     = [self textUTF8DataInTextRange];
   sentinel = &data.characters[ data.length];
   if( offset > data.length)
      offset = data.length;

   //
   // Rows cover the text in order and the whitespace a row broke at belongs to
   // none of them, so the first row that reaches the offset is the one to use.
   // Behind the end of the last row's text (trailing whitespace) that is the
   // last row.
   //
   for( y = 0; y < nRows - 1; y++)
   {
      row     = _mulle_structarray_get( &_rowArray, y);
      glyphs  = _mulle_structarray_get( &_glyphArray, row->glyphRange.location);
      nGlyphs = row->glyphRange.length;
      end     = glyphs[ nGlyphs].str - data.characters;
      if( offset <= end)
         break;
   }

   row      = _mulle_structarray_get( &_rowArray, y);
   glyphs   = _mulle_structarray_get( &_glyphArray, row->glyphRange.location);
   nGlyphs  = row->glyphRange.length;
   end      = glyphs[ nGlyphs].str - data.characters;

   cursorPosition.y = y;

   //
   // The caret sits in front of the first glyph that doesn't start before the
   // offset. A character without a glyph of its own (a space between words)
   // therefore puts it in front of the next glyph. The sentinel is the end of
   // the row, so this finds a position for every offset up to `end`.
   //
   for( cursorPosition.x = 0; cursorPosition.x <= (NSInteger) nGlyphs; cursorPosition.x++)
      if( glyphs[ cursorPosition.x].str - data.characters >= offset)
         break;

   if( offset > end)
   {
      //
      // Behind the row's text: the caret is past the last glyph, one position
      // for every character the row has no glyph for.
      //
      s = glyphs[ nGlyphs].str;
      cursorPosition.x = nGlyphs;
      while( s - data.characters < offset && s < sentinel)
      {
         mulle_utf8_next_utf32character( &s);
         cursorPosition.x++;
      }
   }

   [self setCursorPosition:cursorPosition];
}


- (CGPoint) pointAboveCursorPosition:(MulleCursorPosition) cursorPosition
{
   CGPoint                       origin;
   NSUInteger                    nGlyphs;
   NSUInteger                    nRows;
   struct CATextLayerLayouterRow   *row;
   struct UIGlyphPosition        *glyphs;

   assert( ! [self rowsAndGlyphsAreStale]);

   nRows = _mulle_structarray_get_count( &_rowArray);
   if( MulleCursorPositionIsMax( cursorPosition))
      cursorPosition = [self maxCursorPosition];

   if( cursorPosition.y < 0 || cursorPosition.y >= nRows)
      return( CGPointMake( -1, -1));

   row     = _mulle_structarray_get( &_rowArray, cursorPosition.y);
   glyphs  = _mulle_structarray_get( &_glyphArray, row->glyphRange.location);
   nGlyphs = row->glyphRange.length;

   if( cursorPosition.x < 0 || cursorPosition.x > nGlyphs)
      return( CGPointMake( -1, -1));

   origin = [_textLayer origin];
   return( CGPointMake( origin.x + glyphs[ cursorPosition.x].x,
                        origin.y - 1.0));
}


- (CGPoint) pointBelowCursorPosition:(MulleCursorPosition) cursorPosition
{
   CGPoint                       origin;
   NSUInteger                    nGlyphs;
   NSUInteger                    nRows;
   struct CATextLayerLayouterRow   *row;
   struct UIGlyphPosition        *glyphs;

   assert( ! [self rowsAndGlyphsAreStale]);

   nRows = _mulle_structarray_get_count( &_rowArray);
   if( MulleCursorPositionIsMax( cursorPosition))
      cursorPosition = [self maxCursorPosition];

   if( cursorPosition.y < 0 || cursorPosition.y >= nRows)
      return( CGPointMake( -1, -1));

   row     = _mulle_structarray_get( &_rowArray, cursorPosition.y);
   glyphs  = _mulle_structarray_get( &_glyphArray, row->glyphRange.location);
   nGlyphs = row->glyphRange.length;

   if( cursorPosition.x < 0 || cursorPosition.x > nGlyphs)
      return( CGPointMake( -1, -1));

   origin = [_textLayer origin];
   return( CGPointMake( origin.x + glyphs[ cursorPosition.x].x,
                        origin.y + 0.0));
}


- (MulleCursorPosition) cursorPositionForPoint:(CGPoint) point
{
   CGFloat                       search;
   CGPoint                       origin;
   NSInteger                     x;
   NSInteger                     y;
   NSUInteger                    nGlyphs;
   NSUInteger                    nRows;
   struct CATextLayerLayouterRow   *row;
   struct UIGlyphPosition        *glyphs;

   assert( ! [self rowsAndGlyphsAreStale]);

   origin = [_textLayer origin];
   nRows  = _mulle_structarray_get_count( &_rowArray);
   // The top of row 0 is at origin.y - ascender. Each row spans lineHeight.
   y = (NSInteger) floor( (point.y - (origin.y - _metrics.ascender)) / _metrics.lineHeight);
   if( y < 0) 
      y = 0;
   if( y >= nRows)
      return( MulleCursorPositionMax);

   row     = _mulle_structarray_get( &_rowArray, y);
   glyphs  = _mulle_structarray_get( &_glyphArray, row->glyphRange.location);
   nGlyphs = row->glyphRange.length;   // calculate characters up till till this

   // TODO: binary search anyone ?
   search = point.x - origin.x;

   for( x = 0; x < nGlyphs; x++)
   {
      if( search >= glyphs[ x].x && search < glyphs[ x + 1].x)
      {
         // check if hitting left or right side
         if( search >= glyphs[ x].x + (glyphs[ x + 1].x - glyphs[ x].x) / 2)
            x++;
         return( MulleCursorPositionMake( x, y));
      }
   }

   // before first glyph: position at start of line
   if( nGlyphs && search < glyphs[ 0].x)
      return( MulleCursorPositionMake( 0, y));

   // past last glyph: position at end of line
   return( MulleCursorPositionMake( nGlyphs, y));
}


- (MulleCursorPosition) maxCursorPosition
{
   NSUInteger                    nGlyphs;
   NSUInteger                    nRows;
   struct CATextLayerLayouterRow   *row;

   assert( ! [self rowsAndGlyphsAreStale]);

   nRows = _mulle_structarray_get_count( &_rowArray);
   if( ! nRows)
      return( MulleCursorPositionMax);

   row     = _mulle_structarray_get( &_rowArray, nRows - 1);
   nGlyphs = row->glyphRange.length;

   if( ! nGlyphs)
      return( MulleCursorPositionMax);

   return( MulleCursorPositionMake( nGlyphs, nRows - 1));
}


// point is within bounds
- (void) setCursorPositionToPoint:(CGPoint) point
{
   MulleCursorPosition   cursorPosition;

   cursorPosition = [self cursorPositionForPoint:point];
   if( ! MulleCursorPositionIsNull( cursorPosition))
      [self setCursorPosition:cursorPosition];
}


- (void) setCursorPosition:(MulleCursorPosition) cursorPosition
{
   if( MulleCursorPositionIsNull( cursorPosition))
   {
      assert( 0);
      return;
   }

   // an explicitly set caret is what is wanted, not what an edit left behind
   _pendingCursorCharacterOffset = NSNotFound;

   // we can store MulleCursorPositionMax as is, but
   // we need to resolve it during rendering

   // NSLog( @"cursor: %lu/%lu", (long) point.x, (long) point.y);
   _cursorPosition = cursorPosition;
}



- (BOOL) deleteSelectionIfNeeded
{
   if( ! _selection.length)
      return( NO);

   [self deleteSelection];
   return( YES);
}


// typed like mulle_utf32_t
- (void) insertUTF32Character:(int32_t) c
{
   MulleCursorPosition      cursorPosition;
   NSUInteger               insertedLength;
   NSUInteger               pos;
   char                     *result;
   char                     *s;
   struct mulle_allocator   *allocator;
   struct mulle_utf8data    data;

   CATextLayerLayouterLog( CATextLayerLayouterDebugCursor,
      "char='%c' (0x%x) text=\"%s\" selection={%tu,%tu}",
      (c >= 32 && c < 127) ? c : '?', c,
      [_textLayer textUTF8String], _selection.location, _selection.length);

   [self deleteSelectionIfNeeded];

   cursorPosition = [self cursorPosition];
   pos            = [self characterOffsetForCursorPosition:cursorPosition];

   CATextLayerLayouterLog( CATextLayerLayouterDebugVerbose,
      "cursorPos=(%td,%td) charOffset=%tu",
      cursorPosition.x, cursorPosition.y, pos);

   if( pos == NSNotFound)
      return;

   data = [_textLayer textUTF8Data];
   if( pos > data.length)
      pos = data.length;

   allocator = MulleObjCInstanceGetAllocator( self);
   s         = [_textLayer textUTF8String];
   // the extracted string is autoreleased, like the MulleObjC_asprintf results
   // in -backspaceCharacter and -deleteCharacter
   mulle_buffer_do_autoreleased_string( buffer, allocator, result)
   {
      mulle_buffer_add_bytes( buffer, s, pos);
      mulle_utf32_bufferconvert_to_utf8( &c,
                                         1,
                                         buffer,
                                         mulle_buffer_add_bytes_callback);      
      mulle_buffer_add_string( buffer, &s[ pos]);
   }

   insertedLength = strlen( result) - strlen( s);

   [_textLayer setTextUTF8String:result];

   //
   // Inside a row the caret simply moves along, but whether the character
   // stayed in this row, moved on to the next one or has no glyph at all
   // (whitespace) can only be told by the rows of the new text. So remember the
   // offset behind the character, -resolvePendingCursorPosition sets the caret
   // to it as soon as those rows exist.
   //
   cursorPosition.x++;
   if( MulleCursorPositionIsNull( cursorPosition))
      cursorPosition = MulleCursorPositionMake( pos + 1, 0);
   [self setCursorPosition:cursorPosition];

   _pendingCursorCharacterOffset = pos + insertedLength;

   CATextLayerLayouterLog( CATextLayerLayouterDebugCursor,
      "result text=\"%s\" cursor=(%td,%td)",
      [_textLayer textUTF8String], cursorPosition.x, cursorPosition.y);
}

- (void) enterOrReturn
{
   // don't talk to a delegate, you are a layer!
}


// cursor position is in Unicode characters...
- (void) backspaceCharacter
{
   MulleCursorPosition   cursorPosition;
   NSUInteger            pos1;
   NSUInteger            pos2;
   char                  *s;

   CATextLayerLayouterLog( CATextLayerLayouterDebugCursor,
      "text=\"%s\" selection={%tu,%tu}",
      [_textLayer textUTF8String], _selection.location, _selection.length);

   if( [self deleteSelectionIfNeeded])
      return;

   cursorPosition = [self cursorPosition];
   if( cursorPosition.x == NSNotFound)
      return;

   pos2           = [self characterOffsetForCursorPosition:cursorPosition];
   --cursorPosition.x; // need to move line up if hitting 0
   if( cursorPosition.x < 0)
      return;
   pos1           = [self characterOffsetForCursorPosition:cursorPosition];
   if( pos1 == NSNotFound)
      return;
   s              = [_textLayer textUTF8String];
   if( pos2 > strlen( s))
      return;

   CATextLayerLayouterLog( CATextLayerLayouterDebugVerbose,
      "pos1=%tu pos2=%tu cursor=(%td,%td) s=\"%s\"",
      pos1, pos2, cursorPosition.x, cursorPosition.y, s);

   s = MulleObjC_asprintf( "%.*s%s", (int) pos1, s, &s[ pos2]);
   [_textLayer setTextUTF8String:s];
   [self setCursorPosition:cursorPosition];

   CATextLayerLayouterLog( CATextLayerLayouterDebugCursor,
      "result text=\"%s\" cursor=(%td,%td)",
      [_textLayer textUTF8String], cursorPosition.x, cursorPosition.y);
}


// cursor position is in Unicode characters...
- (void) deleteCharacter
{
   char                  *s;
   MulleCursorPosition   cursorPosition;
   NSUInteger            pos1;
   NSUInteger            pos2;

   if( [self deleteSelectionIfNeeded])
      return;

   cursorPosition = [self cursorPosition];
   if( cursorPosition.x == NSNotFound)
      return;

   pos1           = [self characterOffsetForCursorPosition:cursorPosition];
   ++cursorPosition.x;
   pos2           = [self characterOffsetForCursorPosition:cursorPosition];
   if( pos2 == NSNotFound)
      return;

   --cursorPosition.x;
   
   s              = [_textLayer textUTF8String];
   s = MulleObjC_asprintf( "%.*s%s", (int) pos1, s, &s[ pos2]);
   [_textLayer setTextUTF8String:s];
   [self setCursorPosition:cursorPosition];
}



- (void) cursorLeft
{
   MulleCursorPosition   cursorPosition;

   if( _selection.length)
   {
      cursorPosition = [self cursorPositionForCharacterOffset:_selection.location];
      [self setSelection:NSRangeMake( 0, 0)];
      [self setCursorPosition:cursorPosition];
      return;
   }

   cursorPosition = [self cursorPosition];
   if( cursorPosition.x == NSNotFound)
      return;

   if( ! cursorPosition.x)
      return;

   --cursorPosition.x; // need to move line up if hitting 0
   [self setCursorPosition:cursorPosition];
}


- (void) cursorRight
{
   MulleCursorPosition   cursorPosition;
   MulleCursorPosition   maxPosition;

   if( _selection.length)
   {
      cursorPosition = [self cursorPositionForCharacterOffset:_selection.location + _selection.length];
      [self setSelection:NSRangeMake( 0, 0)];
      [self setCursorPosition:cursorPosition];
      return;
   }

   cursorPosition = [self cursorPosition];
   if( cursorPosition.x == NSNotFound)
      return;

   maxPosition = [self maxCursorPosition];
   if( cursorPosition.x >= maxPosition.x)
      return;

   ++cursorPosition.x; 
   [self setCursorPosition:cursorPosition];
}


// Returns UTF8 byte offset of start of previous word (before cursor)
static NSUInteger   utf8OffsetPrevWordStart( char *s, NSUInteger pos)
{
   if( ! pos)
      return( 0);
   // skip trailing whitespace
   NSUInteger i = pos;
   while( i > 0 && isspace( (unsigned char) s[ i - 1]))
      --i;
   // skip word chars
   while( i > 0 && ! isspace( (unsigned char) s[ i - 1]))
      --i;
   return( i);
}

// Returns UTF8 byte offset of end of next word (after cursor)
static NSUInteger   utf8OffsetNextWordEnd( char *s, NSUInteger pos, NSUInteger len)
{
   NSUInteger i = pos;
   // skip leading whitespace
   while( i < len && isspace( (unsigned char) s[ i]))
      ++i;
   // skip word chars
   while( i < len && ! isspace( (unsigned char) s[ i]))
      ++i;
   return( i);
}


- (void) selectWordAtCursor
{
   MulleCursorPosition    cursorPosition;
   NSUInteger             pos;
   NSUInteger             wordStart;
   NSUInteger             wordEnd;
   struct mulle_utf8data  data;
   char                   *s;

   cursorPosition = [self cursorPosition];
   pos            = [self characterOffsetForCursorPosition:cursorPosition];
   if( pos == NSNotFound)
      return;

   data = [_textLayer textUTF8Data];
   s    = (char *) data.characters;
   if( ! data.length)
      return;

   // find word boundaries around cursor
   wordStart = pos;
   while( wordStart > 0 && ! isspace( (unsigned char) s[ wordStart - 1]))
      --wordStart;
   wordEnd = pos;
   while( wordEnd < data.length && ! isspace( (unsigned char) s[ wordEnd]))
      ++wordEnd;

   if( wordEnd > wordStart)
   {
      _startSelection = wordStart;
      [self setSelection:NSRangeMake( wordStart, wordEnd - wordStart)];
      [self setCursorPosition:[self cursorPositionForCharacterOffset:wordEnd]];
   }
}


- (void) cursorWordLeft
{
   MulleCursorPosition   cursorPosition;
   NSUInteger            pos;
   NSUInteger            newPos;
   char                  *s;

   [self setSelection:NSRangeMake( 0, 0)];
   cursorPosition = [self cursorPosition];
   pos            = [self characterOffsetForCursorPosition:cursorPosition];
   if( pos == NSNotFound)
      return;
   s              = [_textLayer textUTF8String];
   newPos         = utf8OffsetPrevWordStart( s, pos);
   [self setCursorPosition:[self cursorPositionForCharacterOffset:newPos]];
}


- (void) cursorWordRight
{
   MulleCursorPosition   cursorPosition;
   NSUInteger            pos;
   NSUInteger            newPos;
   struct mulle_utf8data data;
   char                  *s;

   [self setSelection:NSRangeMake( 0, 0)];
   cursorPosition = [self cursorPosition];
   pos            = [self characterOffsetForCursorPosition:cursorPosition];
   if( pos == NSNotFound)
      return;
   data           = [_textLayer textUTF8Data];
   s              = (char *) data.characters;
   newPos         = utf8OffsetNextWordEnd( s, pos, data.length);
   [self setCursorPosition:[self cursorPositionForCharacterOffset:newPos]];
}


- (void) cursorHome
{
   MulleCursorPosition   cursorPosition;

   [self setSelection:NSRangeMake( 0, 0)];
   cursorPosition   = [self cursorPosition];
   cursorPosition.x = 0;
   [self setCursorPosition:cursorPosition];
}


- (void) cursorEnd
{
   MulleCursorPosition            cursorPosition;
   struct CATextLayerLayouterRow  *row;
   NSUInteger                     nRows;

   assert( ! [self rowsAndGlyphsAreStale]);

   [self setSelection:NSRangeMake( 0, 0)];
   cursorPosition = [self cursorPosition];
   nRows          = _mulle_structarray_get_count( &_rowArray);
   if( ! nRows || cursorPosition.y >= nRows)
      return;
   row              = _mulle_structarray_get( &_rowArray, cursorPosition.y);
   cursorPosition.x = row->glyphRange.length;
   [self setCursorPosition:cursorPosition];
}


- (void) cursorDocHome
{
   [self setCursorPosition:MulleCursorPositionMake( 0, 0)];
}


- (void) cursorDocEnd
{
   [self setCursorPosition:[self maxCursorPosition]];
}


- (void) deleteWordBefore
{
   MulleCursorPosition   cursorPosition;
   NSUInteger            pos;
   NSUInteger            wordStart;
   char                  *s;

   if( [self deleteSelectionIfNeeded])
      return;

   cursorPosition = [self cursorPosition];
   pos            = [self characterOffsetForCursorPosition:cursorPosition];
   if( pos == NSNotFound || ! pos)
      return;
   s              = [_textLayer textUTF8String];
   wordStart      = utf8OffsetPrevWordStart( s, pos);
   s = MulleObjC_asprintf( "%.*s%s", (int) wordStart, s, s + pos);
   [_textLayer setTextUTF8String:s];

   //
   // The rows are stale now, so the caret can only be placed once they have
   // been rebuilt. Record it and let -resolvePendingCursorPosition do the rest.
   //
   _pendingCursorCharacterOffset = wordStart;
}


- (void) deleteWordAfter
{
   MulleCursorPosition   cursorPosition;
   NSUInteger            pos;
   NSUInteger            wordEnd;
   struct mulle_utf8data data;
   char                  *s;

   if( [self deleteSelectionIfNeeded])
      return;

   cursorPosition = [self cursorPosition];
   pos            = [self characterOffsetForCursorPosition:cursorPosition];
   if( pos == NSNotFound)
      return;
   data           = [_textLayer textUTF8Data];
   s              = (char *) data.characters;
   wordEnd        = utf8OffsetNextWordEnd( s, pos, data.length);
   if( wordEnd == pos)
      return;
   s = MulleObjC_asprintf( "%.*s%s", (int) pos, s, s + wordEnd);
   [_textLayer setTextUTF8String:s];
   [self setCursorPosition:cursorPosition];
}


// Selection extension: move cursor and expand selection
- (void) extendSelectionLeft
{
   MulleCursorPosition   cursorPosition;
   NSUInteger            pos;
   NSUInteger            anchor;

   cursorPosition = [self cursorPosition];
   pos            = [self characterOffsetForCursorPosition:cursorPosition];
   if( pos == NSNotFound || ! pos)
      return;

   if( ! _selection.length)
      _startSelection = pos;
   anchor = _startSelection;

   --pos;
   if( pos < anchor)
      [self setSelection:NSRangeMake( pos, anchor - pos)];
   else if( pos > anchor)
      [self setSelection:NSRangeMake( anchor, pos - anchor)];
   else
      [self setSelection:NSRangeMake( 0, 0)];

   --cursorPosition.x;
   if( cursorPosition.x >= 0)
      [self setCursorPosition:cursorPosition];
}


- (void) extendSelectionRight
{
   MulleCursorPosition   cursorPosition;
   MulleCursorPosition   maxPosition;
   NSUInteger            pos;
   NSUInteger            anchor;

   cursorPosition = [self cursorPosition];
   maxPosition    = [self maxCursorPosition];
   if( cursorPosition.x >= maxPosition.x)
      return;

   pos = [self characterOffsetForCursorPosition:cursorPosition];
   if( pos == NSNotFound)
      return;

   if( ! _selection.length)
      _startSelection = pos;
   anchor = _startSelection;

   ++pos;
   if( pos > anchor)
      [self setSelection:NSRangeMake( anchor, pos - anchor)];
   else if( pos < anchor)
      [self setSelection:NSRangeMake( pos, anchor - pos)];
   else
      [self setSelection:NSRangeMake( 0, 0)];

   ++cursorPosition.x;
   [self setCursorPosition:cursorPosition];
}


- (void) extendSelectionWordLeft
{
   MulleCursorPosition   cursorPosition;
   NSUInteger            pos;
   NSUInteger            newPos;
   NSUInteger            anchor;
   char                  *s;

   cursorPosition = [self cursorPosition];
   pos            = [self characterOffsetForCursorPosition:cursorPosition];
   if( pos == NSNotFound)
      return;
   s      = [_textLayer textUTF8String];
   newPos = utf8OffsetPrevWordStart( s, pos);
   anchor = _selection.length ? _selection.location + _selection.length : pos;
   if( newPos < anchor)
      [self setSelection:NSRangeMake( newPos, anchor - newPos)];
   else
      [self setSelection:NSRangeMake( anchor, newPos - anchor)];
   [self setCursorPosition:[self cursorPositionForCharacterOffset:newPos]];
}


- (void) extendSelectionWordRight
{
   MulleCursorPosition   cursorPosition;
   NSUInteger            pos;
   NSUInteger            newPos;
   NSUInteger            anchor;
   struct mulle_utf8data data;
   char                  *s;

   cursorPosition = [self cursorPosition];
   pos            = [self characterOffsetForCursorPosition:cursorPosition];
   if( pos == NSNotFound)
      return;
   data   = [_textLayer textUTF8Data];
   s      = (char *) data.characters;
   newPos = utf8OffsetNextWordEnd( s, pos, data.length);
   anchor = _selection.length ? _selection.location : pos;
   if( newPos > anchor)
      [self setSelection:NSRangeMake( anchor, newPos - anchor)];
   else
      [self setSelection:NSRangeMake( newPos, anchor - newPos)];
   [self setCursorPosition:[self cursorPositionForCharacterOffset:newPos]];
}


- (void) extendSelectionHome
{
   MulleCursorPosition   cursorPosition;
   NSUInteger            pos;
   NSUInteger            anchor;

   cursorPosition = [self cursorPosition];
   pos            = [self characterOffsetForCursorPosition:cursorPosition];
   if( pos == NSNotFound)
      return;

   if( ! _selection.length)
      _startSelection = pos;
   anchor = _startSelection;

   cursorPosition.x = 0;
   if( anchor > 0)
      [self setSelection:NSRangeMake( 0, anchor)];
   else
      [self setSelection:NSRangeMake( 0, 0)];
   [self setCursorPosition:cursorPosition];
}


- (void) extendSelectionEnd
{
   MulleCursorPosition            cursorPosition;
   NSUInteger                     pos;
   NSUInteger                     lineEnd;
   NSUInteger                     anchor;
   struct CATextLayerLayouterRow  *row;
   NSUInteger                     nRows;
   MulleCursorPosition            endPos;

   assert( ! [self rowsAndGlyphsAreStale]);

   cursorPosition = [self cursorPosition];
   pos            = [self characterOffsetForCursorPosition:cursorPosition];
   if( pos == NSNotFound)
      return;
   nRows = _mulle_structarray_get_count( &_rowArray);
   if( ! nRows || cursorPosition.y >= nRows)
      return;
   row              = _mulle_structarray_get( &_rowArray, cursorPosition.y);
   endPos           = MulleCursorPositionMake( row->glyphRange.length, cursorPosition.y);
   lineEnd          = [self characterOffsetForCursorPosition:endPos];
   if( lineEnd == NSNotFound)
      return;

   if( ! _selection.length)
      _startSelection = pos;
   anchor = _startSelection;

   if( lineEnd > anchor)
      [self setSelection:NSRangeMake( anchor, lineEnd - anchor)];
   else
      [self setSelection:NSRangeMake( 0, 0)];
   [self setCursorPosition:endPos];
}


- (void) extendSelectionDocHome
{
   NSUInteger            pos;
   MulleCursorPosition   cursorPosition;

   cursorPosition = [self cursorPosition];
   pos            = [self characterOffsetForCursorPosition:cursorPosition];
   if( pos == NSNotFound || ! pos)
      return;
   [self setSelection:NSRangeMake( 0, pos)];
   [self setCursorPosition:MulleCursorPositionMake( 0, 0)];
}


- (void) extendSelectionDocEnd
{
   NSUInteger            pos;
   NSUInteger            endPos;
   MulleCursorPosition   cursorPosition;
   MulleCursorPosition   maxPos;
   struct mulle_utf8data data;

   cursorPosition = [self cursorPosition];
   pos            = [self characterOffsetForCursorPosition:cursorPosition];
   if( pos == NSNotFound)
      return;
   data   = [_textLayer textUTF8Data];
   endPos = data.length;
   if( endPos <= pos)
      return;
   [self setSelection:NSRangeMake( pos, endPos - pos)];
   maxPos = [self maxCursorPosition];
   [self setCursorPosition:maxPos];
}


- (struct MulleCursorUTF8Data) cursorUTF8Data
{
   MulleCursorPosition         cursorPosition;
   NSUInteger                  offset;
   struct MulleCursorUTF8Data  info;
   struct mulle_utf8data       data;

   cursorPosition       = [self cursorPosition];
   offset               = [self characterOffsetForCursorPosition:cursorPosition];

   data                 = [_textLayer textUTF8DataInTextRange];
   info.dataUpToCursor  = mulle_utf8data_make( data.characters, offset);
   info.dataAfterCursor = mulle_utf8data_make( &data.characters[ offset], data.length);
   return( info);
}

@end
