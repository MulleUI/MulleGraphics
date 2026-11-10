#define _GNU_SOURCE

#include "include.h"

#import <MulleGraphics/MulleGraphics.h>

//
// The caret is a row/column pair, the text is bytes. A row has a glyph for
// every character it draws: the whitespace it broke at has none, and neither
// has whitespace at the end of the last row. Both used to end up as NSNotFound,
// which made typing and backspacing there do nothing at all.
//
// The rows here are known from CGLayoutContext at the given width:
//
//   "abc\ndef"          -> row 0 "abc", row 1 "def"      (the \n is in neither)
//   "aaa bbb ccc" @ 40  -> rows "aaa", "bbb", "ccc"      (each space breaks)
//


static void   setup( CATextLayer **layer_p,
                     CATextLayerLayouter **layouter_p,
                     CGLayoutContext **context_p,
                     char *text,
                     CGFloat width)
{
   CATextLayer          *layer;
   CATextLayerLayouter  *layouter;
   CGLayoutContext      *context;

   layer    = [CATextLayer instance];
   layouter = [CATextLayerLayouter instance];
   context  = [CGLayoutContext instance];

   [layouter setTextLayer:layer];

   [layer setFrame:CGRectMake( 0, 0, width, 200)];
   [layer setTextUTF8String:text];
   [layer setFontPixelSize:16.0f];
   [layer setLineBreakMode:NSLineBreakByWordWrapping];
   [layer prepareLayoutContext:context];
   [layouter updateRowsAndGlyphsWithContextIfNeeded:context];

   *layer_p    = layer;
   *layouter_p = layouter;
   *context_p  = context;
}


static void   print_offset( CATextLayerLayouter *layouter, MulleCursorPosition pos)
{
   NSUInteger   offset;

   offset = [layouter characterOffsetForCursorPosition:pos];
   if( offset == NSNotFound)
      printf( "(%td,%td)->NSNotFound ", pos.x, pos.y);
   else
      printf( "(%td,%td)->%tu ", pos.x, pos.y, offset);
}


// past the last glyph of a row that is followed by another one is the end of
// that row's text, not "no such character"
static void   test_break_gap( void)
{
   CATextLayer          *layer;
   CATextLayerLayouter  *layouter;
   CGLayoutContext      *context;

   printf( "=== break gap ===\n");

   setup( &layer, &layouter, &context, "abc\ndef", 300.0f);

   print_offset( layouter, MulleCursorPositionMake( 3, 0));
   print_offset( layouter, MulleCursorPositionMake( 4, 0));
   print_offset( layouter, MulleCursorPositionMake( 5, 0));
   printf( "\n");
   print_offset( layouter, MulleCursorPositionMake( 1, 1));
   print_offset( layouter, MulleCursorPositionMake( 4, 1));
   printf( "\n");
}


// the caret sits behind every trailing space of the last row, and backspace
// takes them away one at a time
static void   test_trailing_spaces( void)
{
   CATextLayer          *layer;
   CATextLayerLayouter  *layouter;
   CGLayoutContext      *context;
   MulleCursorPosition  pos;
   int                  i;

   printf( "\n=== trailing spaces ===\n");

   setup( &layer, &layouter, &context, "abc!  ", 300.0f);

   print_offset( layouter, MulleCursorPositionMake( 4, 0));
   print_offset( layouter, MulleCursorPositionMake( 5, 0));
   print_offset( layouter, MulleCursorPositionMake( 6, 0));
   print_offset( layouter, MulleCursorPositionMake( 7, 0));
   printf( "\n");

   // the caret is drawn at the end of the row, not at its beginning
   [layouter setCursorPosition:MulleCursorPositionMake( 4, 0)];
   printf( "caret x at row end:    %g\n", (double) [layouter cursorXInRow:0]);
   [layouter setCursorPosition:MulleCursorPositionMake( 6, 0)];
   printf( "caret x behind spaces: %g\n", (double) [layouter cursorXInRow:0]);

   // the caret is behind both spaces, each backspace takes one of them
   for( i = 0; i < 3; i++)
   {
      [layouter backspaceCharacter];
      [layouter updateRowsAndGlyphsWithContextIfNeeded:context];
      pos = [layouter cursorPosition];
      printf( "backspace: \"%s\" caret (%td,%td)\n",
              [layer textUTF8String], pos.x, pos.y);
   }
}


// same behind the last row of a text that has more than one
static void   test_trailing_spaces_below( void)
{
   CATextLayer          *layer;
   CATextLayerLayouter  *layouter;
   CGLayoutContext      *context;
   MulleCursorPosition  pos;

   printf( "\n=== trailing spaces, lower row ===\n");

   setup( &layer, &layouter, &context, "aaa bbb  ", 40.0f);

   print_offset( layouter, MulleCursorPositionMake( 3, 1));
   print_offset( layouter, MulleCursorPositionMake( 4, 1));
   print_offset( layouter, MulleCursorPositionMake( 5, 1));
   print_offset( layouter, MulleCursorPositionMake( 6, 1));
   printf( "\n");

   [layouter setCursorPosition:MulleCursorPositionMake( 5, 1)];
   [layouter backspaceCharacter];
   [layouter updateRowsAndGlyphsWithContextIfNeeded:context];
   pos = [layouter cursorPosition];
   printf( "backspace: \"%s\" caret (%td,%td)\n",
           [layer textUTF8String], pos.x, pos.y);
}


// typing at the end of a wrapped row: the space is invisible there, the rows
// only come into existence with the next layout, and the caret has to follow
// the character onto the row it landed in
static void   test_wrapped_insert( void)
{
   CATextLayer          *layer;
   CATextLayerLayouter  *layouter;
   CGLayoutContext      *context;
   MulleCursorPosition  pos;

   printf( "\n=== wrapped insert ===\n");

   setup( &layer, &layouter, &context, "aaa bbb ccc", 40.0f);

   printf( "rows: %td\n", [layouter maxCursorPosition].y + 1);

   // end of row 0, which is where the first space broke the line
   [layouter setCursorPosition:MulleCursorPositionMake( 3, 0)];
   [layouter insertUTF32Character:' '];
   printf( "after space:  \"%s\"\n", [layer textUTF8String]);

   [layouter updateRowsAndGlyphsWithContextIfNeeded:context];
   pos = [layouter cursorPosition];
   printf( "caret:        (%td,%td)\n", pos.x, pos.y);

   // typing goes where the caret is, nothing may be dropped
   [layouter insertUTF32Character:'X'];
   printf( "after X:      \"%s\"\n", [layer textUTF8String]);

   [layouter updateRowsAndGlyphsWithContextIfNeeded:context];
   pos = [layouter cursorPosition];
   printf( "caret:        (%td,%td)\n", pos.x, pos.y);

   [layouter insertUTF32Character:'Y'];
   printf( "after Y:      \"%s\"\n", [layer textUTF8String]);
}


int   main( void)
{
   test_break_gap();
   test_trailing_spaces();
   test_trailing_spaces_below();
   test_wrapped_insert();
   return( 0);
}
