//
//  CATextLayer.m
//  MulleGraphics
//
//  Copyright (c) 2021 Nat! - Mulle kybernetiK.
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
#import "CATextLayer.h"

// #define CATEXTLAYER_SHOW_BASELINE

#import "import-private.h"

#import "CGGraphicsLayer+MulleGraphics.h"
#import "CATextLayerLayouter+CGGraphicsLayerLayouter.h"
#import "CATextLayerLayouter+Layout.h"
#import "CATextLayerLayouter+RowsAndGlyphs.h"


#include <ctype.h>



@interface CGGraphicsLayer( Private)

- (id) _initWithFrame:(CGRect) frame;

@end



//
// ClearType needs an opaque color to blend the glyph fringes against. The
// selection paint is usually translucent, so the effective background of
// selected text is the selection composited over the text background.
//
static CGColor   CGColorCompositedOverColor( CGColor top, CGColor bottom)
{
   float   a;
   float   r, g, b;

   a = top.a;
   if( a >= 1.0)
      return( top);

   r = top.r * a + bottom.r * (1.0 - a);
   g = top.g * a + bottom.g * (1.0 - a);
   b = top.b * a + bottom.b * (1.0 - a);

   return( CGColorMake( fminf( fmaxf( r, 0.0), 1.0),
                        fminf( fmaxf( g, 0.0), 1.0),
                        fminf( fmaxf( b, 0.0), 1.0),
                        1.0));
}


@implementation CATextLayer

// also used by copy!
- (instancetype) _initWithFrame:(CGRect) frame
{
   CATextLayerLayouter   *layouter;

   self = [super _initWithFrame:frame];

   _clearTypeEnabled = YES;
   _aliasPixelVisible = NO;  // default: inset by 1 pixel

   _displayTextData = mulle_utf8data_make_invalid();
   _textData        = mulle_utf8data_make_invalid();

   // because Fonts are crap and don't adhere to size requests properly, it's
   // usually better to overdraw than to clip.
   _textLineHeight                = INFINITY;   // means copy _fontPixelSize
   _masksToBounds                 = NO;
   _fontPixelSize                 = INFINITY;   // means height of inset canvas
   _textAlignment                 = UITextAlignmentCenter;
   _textVerticalAlignment         = UITextAlignmentBaseline;
   _useVisualBounds               = NO;
   _truncationMode                = CATextLayerTruncationModeNone;
   _textPropertiesGenerationCount = 1; // start initially out of sync with editor
   _mulle_structarray_init( &_rowArray, sizeof( struct CATextLayerRow),
                                        alignof( struct CATextLayerRow),
                                        1,
                                        NULL);

   // do we always want a layouter ? hmmm
   layouter = [CATextLayerLayouter new];
   [layouter setTextLayer:self];

   _layouter = layouter;

   return( self);
}


- (instancetype) initWithFrame:(CGRect) frame
{
   self = [self _initWithFrame:frame];

   _selectionPaint = [[CGPaint paintWithHexColor:0x7FFF7F7F] copy];
   _cursorPaint    = [[CGPaint paintWithHexColor:0x7F2F2FCF] copy];

   return( self);
}


- (void) dealloc
{
   _mulle_structarray_done( &_rowArray);

   MulleObjCInstanceDeallocateMemory( self, _fontNameUTF8String);

#ifdef CATEXTLAYER_DATA_DEBUG
   if( _textData.characters)
      MulleUILog( "free %p for _textData", _textData.characters);
#endif
   mulle_utf8data_done( &_textData, MulleObjCInstanceGetAllocator( self));
   mulle_utf8data_done( &_displayTextData, MulleObjCInstanceGetAllocator( self));

   [super dealloc];
}


- (id) copy
{
   CATextLayer   *copy;

   copy = [super copy];

   // copy will have called _initWithFrame: !
   // So this is somewhat tricky code, to make copy fully functional
   // and not leak
   //
   copy->_textPaint           = [self->_textPaint copy];
   copy->_selectionPaint      = [self->_selectionPaint copy];
   copy->_cursorPaint         = [self->_cursorPaint copy];

   //
   // The text background is what ClearType blends the glyph fringes against,
   // so a copy without it draws its text against the wrong color.
   //
   copy->_textBackgroundPaint = [self->_textBackgroundPaint copy];

   // because Fonts are crap and don't adhere to size requests properly, it's
   // usually better to overdraw than to clip.
   copy->_clearTypeEnabled    = self->_clearTypeEnabled;
   copy->_aliasPixelVisible   = self->_aliasPixelVisible;
   copy->_masksToBounds       = self->_masksToBounds;

   //
   copy->_fontPixelSize       = self->_fontPixelSize;
   copy->_textAlignment       = self->_textAlignment;
   copy->_textLetterSpacing   = self->_textLetterSpacing;
   copy->_textLineHeight      = self->_textLineHeight;

   //
   // Where the text goes inside the layer is not only a matter of the frame:
   // the insets move the drawing origin (a button's title sits inset from the
   // layer edge) and the vertical alignment places the baseline. Without
   // these a copy drew its text four pixels to the left and, with the default
   // baseline alignment, about ten pixels too high - the twin entries of a
   // rotating menu visibly shifted when they scrolled into view.
   //
   copy->_insets                  = self->_insets;
   copy->_textVerticalAlignment   = self->_textVerticalAlignment;
   copy->_useVisualBounds         = self->_useVisualBounds;

   copy->_lineBreakMode           = self->_lineBreakMode;
   copy->_truncationMode          = self->_truncationMode;
   copy->_drawsTextBackground     = self->_drawsTextBackground;

   MulleObjCObjectSetDuplicatedUTF8String( copy,
                                           (char **) &copy->_fontNameUTF8String,
                                           (char *) self->_fontNameUTF8String);
   return( copy);
}


- (void) setTextColor:(CGColor) color
{
   [self setTextPaint:[CGPaint paintWithColor:color]];
}


- (void) setTextBackgroundColor:(CGColor) color
{
   [self setTextBackgroundPaint:[CGPaint paintWithColor:color]];
}

- (void) setCursorColor:(CGColor) color
{
   [self setCursorPaint:[CGPaint paintWithColor:color]];
}

- (void) setSelectionColor:(CGColor) color
{
   [self setSelectionPaint:[CGPaint paintWithColor:color]];
}


- (void) setFrame:(CGRect) frame
{
   [super setFrame:frame];
   _textPropertiesGenerationCount++;
}


//
// The truncation is decided from the glyphs, so a change has to invalidate
// them, exactly like a frame change (which is also what changes the width the
// text has to fit into).
//
- (void) setTruncationMode:(CATextLayerTruncationMode) mode
{
   if( mode == _truncationMode)
      return;
   _truncationMode = mode;
   _textPropertiesGenerationCount++;
}


- (void) setInsets:(UIEdgeInsets) insets
{
   [self willChange];
   _insets = insets;
   _textPropertiesGenerationCount++;
}


- (void) setFontPixelSize:(CGFloat) value
{
   [self willChange];

   if( ! isinf( value))
   {
      value = mvgRoundedFontSize( value);
      if( value == _fontPixelSize)
         return;
   }
   _fontPixelSize = value;
   _textPropertiesGenerationCount++;
}


- (void) setTextLineHeight:(CGFloat) textLineHeight
{
   [self willChange];

   if( ! isinf( textLineHeight))
   {
      if( textLineHeight == _textLineHeight)
         return;
   }
   _textLineHeight = textLineHeight;
   _textPropertiesGenerationCount++;
}



- (void) setTextLetterSpacing:(CGFloat) textLetterSpacing
{
   [self willChange];
   if( textLetterSpacing != _textLetterSpacing)
   {
      _textLetterSpacing = textLetterSpacing;
      _textPropertiesGenerationCount++;
   }
}


- (void) setTextAlignment:(UITextAlignment) textAlignment
{
   // not observable
   if( textAlignment != _textAlignment)
   {
      _textAlignment = textAlignment;
      _textPropertiesGenerationCount++;
   }
}



- (CGRect) insetCanvas
{
   return( CGRectInsetWithInsets( [self canvas], _insets));
}



static void   assert_sane_font_name( char *s)
{
   int   c;

   if( s)
   {
      //fprintf( stderr, "name: %s (%p)\n", s, s);
      while( (c = *s++))
         assert( isalnum( c));
   }
}


// fontNameUTF8String ?
- (void) setFontNameUTF8String:(char *) s
{
   if( _fontNameUTF8String == s)
      return;

   assert_sane_font_name( s);

   if( _fontNameUTF8String && s && ! strcmp( _fontNameUTF8String, s))
      return;

   MulleObjCObjectSetDuplicatedUTF8String( self, &_fontNameUTF8String, s);
   _textPropertiesGenerationCount++;
}


- (CGPaint *) suggestedTextPaint
{
   CGColor   color;
   CGPaint   *paint;

   paint = _textBackgroundPaint ? _textBackgroundPaint : _backgroundPaint;

   // if we have nothing now, reset to black
   color = paint ? [paint suggestedTextColor] : CGColorMakeBlack();
   return( [CGPaint paintWithColor:color]);
}


- (void) _setTextUTF8Data:(struct mulle_utf8data) data
{
   struct mulle_allocator   *allocator;

   allocator = MulleObjCInstanceGetAllocator( self);

#ifdef CATEXTLAYER_DATA_DEBUG
   if( data.length)
      MulleUILog( "free %p for _textData", _textData.characters);
#endif
   mulle_utf8data_done( &_textData, allocator);

   // don't want two trailing zeroes in incoming data
   // need one trailing zero though
   assert( ! data.length || data.characters[ data.length - 1]);
   assert( ! data.characters[ data.length]);

#ifdef CATEXTLAYER_DATA_DEBUG
   MulleUILog( "set %p for _textData", data.characters);
#endif
   _textData = data;
   _textPropertiesGenerationCount++;

   // a truncated view of the old text does not describe the new one
   mulle_utf8data_done( &_displayTextData, allocator);
   _displayTextData = mulle_utf8data_make_invalid();

   _mulle_structarray_reset( &_rowArray);
}


- (void) setTextUTF8Data:(struct mulle_utf8data) data
{
   struct mulle_allocator   *allocator;
   NSUInteger               length;
   struct mulle_utf8data    copied;

   if( data.characters == _textData.characters && data.length == _textData.length)
      return;

   allocator = MulleObjCInstanceGetAllocator( self);
   length    = data.length;

   // don't want two trailing zeroes in incoming data
   if( length)
      if( ! data.characters[ length - 1])
         --length;

   mulle_utf8data_init( &copied, data.characters, length, allocator);
   [self _setTextUTF8Data:copied];
}


- (struct mulle_utf8data) textUTF8Data
{
   return( _textData.characters
           ? _textData
           : (struct mulle_utf8data) { .characters = "" });
}


- (char *) textUTF8String  // will be a copy, if internal data has no trailing zero byte
{
   return( _textData.characters ? (char *) _textData.characters : "");
}


- (void) setTextUTF8String:(char *) s
{
   if( ! s)
      s = "";

   // include trailing \0 in data
   [self setTextUTF8Data:mulle_utf8data_make( s, strlen( s) + 1)];
}


//
// The data that is actually laid out and drawn. As long as no truncation is
// in effect this is the layer's own text; a truncation stores a shortened
// copy here instead (see CATextLayerTruncationMode). -textUTF8Data and
// -textUTF8String keep reporting the full text.
//
- (struct mulle_utf8data) displayTextUTF8Data
{
   if( _displayTextData.characters)
      return( _displayTextData);
   return( [self textUTF8Data]);
}


- (void) setDisplayTextUTF8Data:(struct mulle_utf8data) data
{
   struct mulle_allocator   *allocator;

   allocator = MulleObjCInstanceGetAllocator( self);
   mulle_utf8data_done( &_displayTextData, allocator);
   _displayTextData = mulle_utf8data_make_invalid();

   if( data.characters && data.length)
      mulle_utf8data_init( &_displayTextData,
                           data.characters,
                           data.length,
                           allocator);
}

- (void) removeAllTextLayerRows
{
   mulle_structarray_reset( &_rowArray);
}


- (void) addTextLayerRows:(struct CATextLayerRow *) row
                    count:(NSUInteger) count
{
   struct CATextLayerRow   *p;

   p = _mulle_structarray_advance( &_rowArray, count);
   memcpy( p, row, count * sizeof( struct CATextLayerRow));
}


- (void) addTextLayerRow:(struct CATextLayerRow *) row
{
   mulle_structarray_add( &_rowArray, row);
}


- (NSUInteger) numberOfRows
{
   return( _mulle_structarray_get_count( &_rowArray));
}



char  *mulle_utf8_characters_at_utf32_offset( char *data,
                                              size_t length,
                                              size_t offset)
{
   char   *s;
   char   *sentinel;

   s        = data;
   sentinel = &s[ length];

   for(;;)
   {
      if( ! offset)
         return( s);
      if( s >= sentinel)
         return( NULL);

      mulle_utf8_next_utf32character( &s);
   }
}


uintptr_t   mulle_utf8_utf32_offset_at_characters( char *data,
                                                   size_t length,
                                                   char *characters)
{
   char        *s;
   char        *sentinel;
   uintptr_t   n;

   s        = data;
   sentinel = &s[ length];
   if( characters > sentinel || characters < s)
      return( NSNotFound);

   for( n = 0;; n++)
   {
      if( s >= characters)
      {
         if( s == characters)
            return( n);
         return( NSNotFound);
      }

      mulle_utf8_next_utf32character( &s);
   }
}


// utf32 offset (a la textRange) for offset in bytes into UTF8 string (a la selection)
- (NSUInteger) textOffsetForCharacterOffset:(NSUInteger) offset
{
   uintptr_t               n;
   char                    *s;
   struct mulle_utf8data   data;

   data = [self textUTF8Data];
   s    = &data.characters[ offset];
   n    = mulle_utf8_utf32_offset_at_characters( data.characters, data.length, s);
   return( n);
}


// offset in bytes into UTF8 string (a la selection) for utf32 offset (a la textRange)
- (NSUInteger) characterOffsetForTextOffset:(NSUInteger) offset
{
   char                    *s;
   struct mulle_utf8data   data;

   data = [self textUTF8Data];
   s    = &data.characters[ offset];
   s    = mulle_utf8_characters_at_utf32_offset( data.characters, data.length, offset);
   if( ! s)
      return( NSNotFound);
   return( s - data.characters);
}


- (CGFloat) suggestedFontPixelSizeWithContext:(id <UILayoutContext>) context
{
   CGFloat      actualFontHeight;
   CGFloat      probe;
   CGFloat      factor;
   CGFloat      fontPixelSize;
   CGRect       canvas;
   CGRect       fontBounds;
   NSUInteger   nRows;

   canvas = [self insetCanvas];
   if( canvas.size.height <= 0.0f)
      return( 0.0);

   factor = 1.0;
   if( _textVerticalAlignment == UITextAlignmentFill)
   {
      [context useFontWithNameUTF8String:_fontNameUTF8String];
      [context setCombinedTextAlignment:CGTextAlignLeft | CGTextAlignTop];
      [context setTextLetterSpacing:_textLetterSpacing];

      probe = 32.0f;
      [context setFontSize:probe];

      fontBounds.size.height = 0.0;
      fontBounds = [context visualBoundsOfText:_textData.characters
                                        length:_textData.length];
      // can happen if text is empty or just spaces
      if(fontBounds.size.height == 0.0)
         fontBounds = [context visualBoundsOfText:"|_;y\xB4" length:4];

      actualFontHeight = fontBounds.size.height;
      if( actualFontHeight != 0.0)
         factor = probe / actualFontHeight;

      actualFontHeight = canvas.size.height;
   }

   nRows = [self numberOfRows];
   if( ! nRows)
      nRows = 1;

   fontPixelSize = (canvas.size.height / (CGFloat) nRows) * factor;

   // The height-derived size can make the text wider than the canvas (e.g.
   // "|y|" at full height is ~1.6x wider than the layer). Shrink it so the
   // visual bounds fit the layer, otherwise the text escapes it.
   [context useFontWithNameUTF8String:_fontNameUTF8String];
   [context setTextAlignment:_textAlignment];
   [context setTextLetterSpacing:_textLetterSpacing];
   [context setFontSize:fontPixelSize];

   fontBounds.size.width = 0.0;
   fontBounds = [context visualBoundsOfText:_textData.characters
                                     length:_textData.length];
   if( fontBounds.size.width > canvas.size.width)
      fontPixelSize *= canvas.size.width / fontBounds.size.width;

   return( mvgRoundedFontSize( fontPixelSize));
}


- (struct CATextLayerFontMetrics) fontMetricsWithLayoutContext:(id <UILayoutContext>) context
{
   struct CATextLayerFontMetrics   metrics;

   // these properties can be INFINITY for special values
   metrics.fontPixelSize = _fontPixelSize;
   if( isinf( metrics.fontPixelSize))
      metrics.fontPixelSize = [self suggestedFontPixelSizeWithContext:context];

   assert( ! isinf( metrics.fontPixelSize) && ! isnan( metrics.fontPixelSize));

   metrics.textLineHeight = _textLineHeight;
   if( isinf( metrics.textLineHeight))
      metrics.textLineHeight = metrics.fontPixelSize;

   assert( ! isinf( metrics.textLineHeight) && ! isnan( metrics.textLineHeight));

   return( metrics);
}


- (CGFloat) suggestedFontPixelSizeToFitTextWithContext:(id <UILayoutContext>) context
{
   float     fontPixelSize;
   float     scale;
   CGRect    canvas;
   CGRect    fontBounds;

   fontPixelSize = _fontPixelSize;
   if( isinf( fontPixelSize))
      fontPixelSize = [self suggestedFontPixelSizeWithContext:context];

   [context useFontWithNameUTF8String:_fontNameUTF8String];
   [context setTextAlignment:_textAlignment];
   [context setTextLetterSpacing:_textLetterSpacing];
   [context setFontSize:fontPixelSize];

   fontBounds.size.width = 0.0;
   fontBounds = [context visualBoundsOfText:_textData.characters
                                     length:_textData.length];
   // can happen if text is empty or just spaces
   if( fontBounds.size.width == 0.0)
       return( fontPixelSize);

   canvas = [self insetCanvas];
   scale  = canvas.size.width / fontBounds.size.width;
   return( mvgRoundedFontSize( scale * fontPixelSize));
}


- (struct CATextLayerFontMetrics) prepareLayoutContext:(id <UILayoutContext>) context
{
   struct CATextLayerFontMetrics   metrics;

   [context useFontWithNameUTF8String:_fontNameUTF8String];

   // set this last, depends on text letter spacing and font name
   metrics = [self fontMetricsWithLayoutContext:context];

   [context setFontSize:metrics.fontPixelSize];
   [context setTextLineHeight:metrics.textLineHeight];

   [context setCombinedTextAlignment:UITextAlignmentToTextAlign( _textAlignment)];
   [context setTextLetterSpacing:_textLetterSpacing];
   [context setLineBreakMode:_lineBreakMode];

   // memo we dont use vertical height, thats used by the layouter only
   return( metrics);
}


- (NSUInteger) characterOffsetAtPoint:(CGPoint) point
{
   CGPoint               adjusted;
   NSUInteger            index;
   CATextLayerLayouter   *layouter = MULLE_OBJC_CLASS_CAST( CATextLayerLayouter, _layouter);

   adjusted = CGPointMake( point.x - _origin.x, point.y - _origin.y);
   index    = [layouter characterOffsetOfGlyphAtPoint:adjusted];
   return( index);
}


- (CGRect) glyphRectAtPoint:(CGPoint) point
{
   CGRect                   rect;
   struct UIGlyphPosition   glyphPosition;
   CGPoint                  offset;
   CGPoint                  adjusted;
   CAGlyphSeating           seating;
   CATextLayerLayouter      *layouter = MULLE_OBJC_CLASS_CAST( CATextLayerLayouter, _layouter);

   adjusted = CGPointMake( point.x - _origin.x, point.y - _origin.y);
   seating  = [layouter getGlyphPosition:&glyphPosition
                                 atPoint:adjusted];

   if( CAGlyphSeatingIsNull( seating))
   {
      //mulle_fprintf( stderr, "Not found\n");
      return( CGRectNull);
   }

   offset    = _origin;
   offset.y += seating.row * _renderedFontMetrics.textLineHeight;

   rect = CGRectMakeWithOriginAndOpposite(
                               CGPointMake( offset.x + glyphPosition.minx,
                                            offset.y + glyphPosition.miny),
                               CGPointMake( offset.x + glyphPosition.maxx,
                                            offset.y + glyphPosition.maxy));
   // mulle_fprintf( stderr, "%tu -> %s\n", index, CGRectUTF8String( rect));
   return( rect);
}


- (CGRect) visualBoundsWithContext:(id <UILayoutContext>) context
{
   CGRect                rect;
   CATextLayerLayouter   *layouter = MULLE_OBJC_CLASS_CAST( CATextLayerLayouter, _layouter);

   rect           = [layouter visualBoundsWithContext:context];
   rect.origin.x += _origin.x;
   rect.origin.y += _origin.y;
   return( rect);
}



- (BOOL) drawInContext:(CGContext *) context
{
   BOOL                    useClearType;
   CGColor                 textBackgroundColor;
   CGColor                 textColor;
   CGPaint                 *textBackgroundPaint;
   CGPaint                 *textPaint;
   CGPoint                 origin;
   CGRect                  canvas;
   NSUInteger              i;
   NSUInteger              nRows;
   char                    *s;
   struct CATextLayerRow   *row;
   struct CGTextMetrics    metrics;
   CGColor                 rowTextBackgroundColor;
   CGRect                  rect;
   NSUInteger              offset;
   NSUInteger              length;
   NSUInteger              textLength;

   if( ! [super drawInContext:context])
      return( NO);

   nRows = _mulle_structarray_get_count( &_rowArray);
   // nothing to draw ? then bail
   if( ! nRows)
      return( YES);

   origin = _origin;
   canvas = [self insetCanvas];

   // if textPaint is not set, use color derived from :_backgroundPaint
   textPaint = _textPaint ? _textPaint : [self suggestedTextPaint];
   assert( textPaint);

   // figure out if we can use clearType
   // as we are a CALayer, we can't walk the ancestors up, so backgroundPaint
   // has to be the exact color we are painting on

   useClearType        = _clearTypeEnabled;
   textBackgroundPaint = useClearType && _textBackgroundPaint
                         ? _textBackgroundPaint
                         : _backgroundPaint;

   textColor           = [textPaint mainColor];
   textBackgroundColor = [textBackgroundPaint mainColor];

   useClearType &= [textBackgroundPaint isMonochrome] &&
                   [textPaint isMonochrome] &&
                   [_selectionPaint isMonochrome];
   useClearType &= [textBackgroundPaint isOpaque];


   CGContextSave( context);
   {
      CGContextClearType( context, useClearType);

      // set font, size, alignment...
      _renderedFontMetrics = [self prepareLayoutContext:context];
      metrics              = CGContextTextMetrics( context);

      // Set initial position to origin
      CGContextTranslate( context, origin);

#ifdef CATEXTLAYER_SHOW_BASELINE
      // draw a thin green line at the baseline position (y=0 after translate)
      {
         CGRect   baselineRect;
         CGFloat  left;

         left = -origin.x;
         baselineRect = CGRectMake( left, -0.5, canvas.size.width, 1.0);
         CGContextFillRectWithColor( context, baselineRect, CGColorMakeWithRGBA( 0, 0.8, 0, 0.7));
         // blue rect for ascender (above baseline)
         baselineRect = CGRectMake( left, -metrics.ascender, canvas.size.width, metrics.ascender);
         CGContextFillRectWithColor( context, baselineRect, CGColorMakeWithRGBA( 0, 0, 1.0, 0.4));
         // red rect for descender (below baseline)
         baselineRect = CGRectMake( left, 0, canvas.size.width, metrics.descender);
         CGContextFillRectWithColor( context, baselineRect, CGColorMakeWithRGBA( 1.0, 0, 0, 0.4));
      }
#endif

      for( i = 0; i < nRows; i++)
      {
         row = _mulle_structarray_get( &_rowArray, i);
         if( _drawsTextBackground)
         {
            // compensate for center/left
            rect = CGRectMake( -origin.x, -metrics.ascender, canvas.size.width, metrics.ascender + metrics.descender);
            assert( textBackgroundPaint);
            CGContextFillRectWithPaintable( context, rect, textBackgroundPaint);
         }

         /*
          * Draw selection
          */
         rowTextBackgroundColor = textBackgroundColor;
         if( _selectable)
         {
            switch( row->selectionStyle)
            {
            case CATextLayerSelectionStyleRect :
               // a rect without a width (the selection is only a line break)
               // would still antialias into a one pixel line
               if( row->selectionWidth < 0.5)
                  break;

               rect = CGRectMake( row->selectionX, -metrics.ascender, row->selectionWidth, metrics.ascender + metrics.descender);
               assert( _selectionPaint);
               CGContextFillRectWithPaintable( context, rect, _selectionPaint);
               //
               // ClearType needs to know what the text is painted on. For a
               // selected row that is the selection, not the text background,
               // otherwise the glyph fringes blend against the wrong color.
               // The selection is translucent, so use the color that actually
               // appears on screen and make it opaque, as ClearType can not
               // blend against a translucent background.
               //
               rowTextBackgroundColor = CGColorCompositedOverColor( [_selectionPaint mainColor],
                                                                    textBackgroundColor);
               break;

            case CATextLayerSelectionStyleNone :
               break;
            }
         }

         CGContextTextColor( context, textColor);

         s          = mulle_utf8data_characters_in_range( [self displayTextUTF8Data], row->textRange);
         textLength = row->textRange.length;

         //
         // A selection splits the row into up to three parts: before it, the
         // selected characters and after it. They are painted on different
         // backgrounds and ClearType must blend each part against its own
         // background, or the unselected part of the row is tinted with the
         // selection color. So draw the parts as separate runs.
         //
         // A run is placed by the text alignment, which the row is drawn with.
         // Drawing the row in runs would apply that alignment to every run,
         // moving a centered run by half of its own width. The runs are laid
         // out at their final position in the glyphs already, so they are drawn
         // from their left edge with left alignment instead.
         //
         if( row->selectionStyle == CATextLayerSelectionStyleRect &&
             row->selectionRange.length)
         {
            offset = row->selectionRange.location - row->textRange.location;
            length = row->selectionRange.length;

            [context setTextAlignment:UITextAlignmentLeft];

            if( offset)
            {
               CGContextTextBackgroundColor( context, textBackgroundColor);
               CGContextText( context, CGPointMake( row->textX, 0), s, offset);
            }

            CGContextTextBackgroundColor( context, rowTextBackgroundColor);
            CGContextText( context, CGPointMake( row->selectionX, 0), s + offset, length);

            if( offset + length < textLength)
            {
               CGContextTextBackgroundColor( context, textBackgroundColor);
               CGContextText( context,
                              CGPointMake( row->selectionX + row->selectionWidth, 0),
                              s + offset + length,
                              textLength - offset - length);
            }

            [context setTextAlignment:_textAlignment];
         }
         else
         {
            CGContextTextBackgroundColor( context, textBackgroundColor);
            CGContextText( context, CGPointZero, s, textLength);
         }

         /*
          * Draw Cursor
          */
         if( _editing)
         {
            switch( row->cursorStyle)
            {
            case CATextLayerCursorStyleLine :
               rect = CGRectMake( row->cursorX, -metrics.ascender, 2, metrics.ascender + metrics.descender);
               assert( _cursorPaint);
               CGContextFillRectWithPaintable( context, rect, _cursorPaint);
               break;

            case CATextLayerCursorStyleNone :
               break;
            }
         }

         // Move down to next line
         CGContextTranslate( context, CGPointMake( 0, _renderedFontMetrics.textLineHeight));
      }
      CGContextClearType( context, 0);
   }
   CGContextRestore( context);

   return( YES);
}


- (void) dumpPropertiesToFILE:(FILE *) fp
{
   mulle_fprintf( fp, "@fontNameUTF8String : %s\n", _fontNameUTF8String ? _fontNameUTF8String: "NULL");
   mulle_fprintf( fp, "@fontPixelSize      : %g\n", [self fontPixelSize]);
   mulle_fprintf( fp, "@textAlignment      : %s\n", UITextAlignmentUTF8String( _textAlignment));
   mulle_fprintf( fp, "@textLetterSpacing  : %f\n", _textLetterSpacing);
   mulle_fprintf( fp, "@textLineHeight     : %f\n", [self textLineHeight]);
}

@end
