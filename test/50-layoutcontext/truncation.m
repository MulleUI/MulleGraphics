#define _GNU_SOURCE

#include "include.h"

#import <MulleGraphics/MulleGraphics.h>


// U+2026, the single character ellipsis
static char   ellipsis[] = "\xE2\x80\xA6";


// Where the ellipsis sits in "data", or data.length when there is none.
static size_t   ellipsisIndex( struct mulle_utf8data data)
{
   size_t   i;

   if( data.length < 3)
      return( data.length);
   for( i = 0; i + 3 <= data.length; i++)
      if( ! memcmp( &data.characters[ i], ellipsis, 3))
         return( i);
   return( data.length);
}


// The head of "data" (before the ellipsis, or all of it) is the head of "full".
static int   headKept( struct mulle_utf8data data, struct mulle_utf8data full)
{
   size_t   n;

   n = ellipsisIndex( data);
   if( n > full.length)
      return( 0);
   return( ! memcmp( data.characters, full.characters, n));
}


// The tail of "data" (after the ellipsis) is the tail of "full". With no
// ellipsis nothing was cut, so the whole thing is kept.
static int   tailKept( struct mulle_utf8data data, struct mulle_utf8data full)
{
   size_t   at;
   size_t   n;

   at = ellipsisIndex( data);
   if( at >= data.length)
      return( 1);

   // the ellipsis swallowed everything to its right
   n = data.length - at - 3;
   if( ! n)
      return( 0);
   if( n > full.length)
      return( 0);
   return( ! memcmp( &data.characters[ data.length - n],
                     &full.characters[ full.length - n], n));
}


//
// Lay the layer out with the given truncation mode and report what the
// layouter decided to display. The exact cut depends on the font, so the test
// reports relationships (is it shorter, does it keep the head/tail, does it
// carry an ellipsis) and not the cut string itself.
//
static void   report( CATextLayer *layer, CATextLayerLayouter *layouter,
                      CGLayoutContext *context,
                      CATextLayerTruncationMode mode,
                      char *title)
{
   struct mulle_utf8data   full;
   struct mulle_utf8data   display;

   [layer setTruncationMode:mode];
   [layer prepareLayoutContext:context];
   [layouter updateRowsAndGlyphsWithContextIfNeeded:context];

   full    = [layer textUTF8Data];
   display = [layer displayTextUTF8Data];

   printf( "%s\n", title);
   printf( "  shorter:    %s\n", display.length < full.length ? "YES" : "NO");
   printf( "  ellipsis:   %s\n",
           ellipsisIndex( display) < display.length ? "YES" : "NO");
   printf( "  head kept:  %s\n", headKept( display, full) ? "YES" : "NO");
   printf( "  tail kept:  %s\n", tailKept( display, full) ? "YES" : "NO");
}


int   main( void)
{
   CATextLayer          *layer;
   CATextLayerLayouter  *layouter;
   CGLayoutContext      *context;

   layer    = [CATextLayer instance];
   layouter = [CATextLayerLayouter instance];
   context  = [CGLayoutContext instance];

   [layouter setTextLayer:layer];

   // a frame too narrow for the alphabet, so every mode has to shorten
   [layer setFrame:CGRectMake( 0, 0, 60, 40)];
   [layer setTextUTF8String:"abcdefghijklmnopqrstuvwxyz"];
   [layer setFontPixelSize:16.0f];

   printf( "=== Truncation ===\n");
   report( layer, layouter, context, CATextLayerTruncationModeNone, "None:");
   report( layer, layouter, context, CATextLayerTruncationModeTail, "Tail:");
   report( layer, layouter, context, CATextLayerTruncationModeMiddle, "Middle:");

   // a frame wide enough: nothing is shortened, whatever the mode
   [layer setFrame:CGRectMake( 0, 0, 400, 40)];
   report( layer, layouter, context, CATextLayerTruncationModeTail, "Tail, fits:");

   return( 0);
}
