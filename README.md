# MulleGraphics

#### Part of [MulleUI](https://github.com/MulleUI) — UIKit-shaped modular GUI libraries for mulle-objc.

This library ties MulleCA and MulleCG together. It adds the drawing
functionality to **CALayer** and adds several useful subclasses for drawing
images and text.

To create your own drawings, it's easiest to use a CALayer and do a
`-setDrawCallback:` to your C drawing code function. If you need to keep state
between frames, subclass CALayer and override the `-drawInContext:` method.

MulleGraphics provides the layers only. The view and window that host them
come from [MulleUIView](//github.com/MulleUI/MulleUIView) and
[MulleUIWindow](//github.com/MulleUI/MulleUIWindow), and writing image files
to disk is the job of [MulleImage](//github.com/MulleUI/MulleImage).

The window drives the frame loop: it creates the layers and their `CGContext`s
for you and calls each layer's draw callback once per frame. See
[MulleCG's usage](//github.com/MulleUI/MulleCG#usage) for the drawing model,
and [pixel-perfect rectangles](//github.com/MulleUI/MulleCG#how-to-draw-pixel-perfect-rectangles)
for exact fills and strokes.

## CALayer Subclasses

`CGGraphicsLayer` is the base layer for custom drawing: subclass it and
override `-drawInContext:`, or set a draw callback. The ready-made `CA*`
layers all subclass it:

Class               | Description
--------------------|-----------------------------------------
`CGGraphicsLayer`   | Base layer that draws your custom content
`CACPUImageLayer`   | A bitmap drawn by the CPU.
`CAGradientLayer`   | A gradient drawing layer
`CAImageLayer`      | A layer that draws a vector image or a bitmap image
`CAShadowLayer`     | A layer that draws a shadow
`CAAccumulationLayer` | A layer that keeps the previous frames' drawing, shifted and decayed
`CAShapeLayer`      | A layer for simple drawings
`CATextLayer`       | A layer for rendering short texts

The drawing APIs take C strings and plain C structures; MulleFoundation
classes (NSString, NSArray, ...) are not used here yet.

> #### Note
>
> MulleCG and MulleCA both pull in the CGColor typedef. MulleGraphics lists
> MulleCG before MulleCA, which is the required order. See MulleCG's README
> if you include both libraries directly.



| Release Version                                       | Release Notes  | AI Documentation
|-------------------------------------------------------|----------------|---------------
| ![Mulle kybernetiK tag](https://img.shields.io/github/tag/MulleUI/MulleGraphics.svg) [![Build Status](https://github.com/MulleUI/MulleGraphics/workflows/CI/badge.svg)](//github.com/MulleUI/MulleGraphics/actions) | [RELEASENOTES](RELEASENOTES.md) | [DeepWiki for MulleGraphics](https://deepwiki.com/MulleUI/MulleGraphics)




## Documentation & Guides

* [API Summary](asset/dox/api/toc)
* [Coder Guide](asset/howto/coder/mulle-graphics)
* [Debugger Guide](asset/howto/debugger/mulle-graphics)
* [Verifier Guide](asset/howto/verifier/mulle-graphics)

## Usage

The easiest way to draw your own content is a `CGGraphicsLayer` with a draw
callback. The callback gets the layer and the `CGContext` you can draw into.
Return `NO` to preempt the layer's own `-drawInContext:` so only your drawing
shows; return `YES` to have your drawing appear underneath the layer's own
content:

``` objc
#import <MulleGraphics/MulleGraphics.h>
#import <MulleUIView/MulleUIView.h>   // UIView

static BOOL   drawStuff( CGGraphicsLayer *layer, CGContext *context)
{
   CGRect   rect;

   rect = CGRectInset( [layer canvas], 16, 16);
   CGContextStrokeRectWithColor( context, rect, 8.0, CGColorMakeGreen());
   return( NO);
}


static void   setupSceneInWindow( UIWindow *window)
{
   CGGraphicsLayer  *layer;
   UIView           *view;

   layer = [CGGraphicsLayer layerWithFrame:CGRectMake( 0.0, 0.0, 200.0, 200.0)];
   [layer setDrawCallback:drawStuff];
   [layer setBorderColor:CGColorMakeBlue()];
   [layer setBorderWidth:2.0];

   view = [UIView viewWithLayer:layer];
   [[window contentView] addSubview:view];
}
```

If you need to keep state between frames, subclass `CGGraphicsLayer` and
override `-drawInContext:` instead of using a callback.

## Build the demo

The `demo/` folder is a [mulle-sde](https://mulle-sde.github.io/) project:

``` sh
cd demo
mulle-sde craft
```


### You are here

![Overview](overview.dot.svg)





## Add





### Add MulleGraphics as a cmake subproject

In your code include its header:

``` c
#include <MulleGraphics/MulleGraphics.h>
```

Add MulleGraphics and its dependencies to your `CMakeLists.txt` with
[FetchContent](https://cmake.org/cmake/help/latest/module/FetchContent.html):

``` cmake
include( FetchContent)

include_directories( SYSTEM "${CMAKE_BINARY_DIR}/include")

set( STDTHREADS_TAG "master" CACHE STRING "branch or tag to fetch stdthreads from")

FetchContent_Declare( STDTHREADS
   GIT_REPOSITORY 
   GIT_TAG        "${STDTHREADS_TAG}")
FetchContent_MakeAvailable( STDTHREADS)

set( PTHREAD_TAG "master" CACHE STRING "branch or tag to fetch pthread from")

FetchContent_Declare( PTHREAD
   GIT_REPOSITORY 
   GIT_TAG        "${PTHREAD_TAG}")
FetchContent_MakeAvailable( PTHREAD)

set( MULLE__CORE_TAG "master" CACHE STRING "branch or tag to fetch mulle-core from")

FetchContent_Declare( MULLE__CORE
   GIT_REPOSITORY https://github.com/mulle-core/mulle-core.git
   GIT_TAG        "${MULLE__CORE_TAG}")
FetchContent_MakeAvailable( MULLE__CORE)

set( ZLIB_TAG "master" CACHE STRING "branch or tag to fetch zlib from")

FetchContent_Declare( ZLIB
   GIT_REPOSITORY https://github.com/madler/zlib.git
   GIT_TAG        "${ZLIB_TAG}")
FetchContent_MakeAvailable( ZLIB)

set( MULLE__GFX_TAG "master" CACHE STRING "branch or tag to fetch mulle-gfx from")

FetchContent_Declare( MULLE__GFX
   GIT_REPOSITORY https://github.com/mulle-gfx/mulle-gfx.git
   GIT_TAG        "${MULLE__GFX_TAG}")
FetchContent_MakeAvailable( MULLE__GFX)

set( MULLE__CORE__ALL__LOAD_TAG "master" CACHE STRING "branch or tag to fetch mulle-core-all-load from")

FetchContent_Declare( MULLE__CORE__ALL__LOAD
   GIT_REPOSITORY https://github.com/mulle-core/mulle-core-all-load.git
   GIT_TAG        "${MULLE__CORE__ALL__LOAD_TAG}")
FetchContent_MakeAvailable( MULLE__CORE__ALL__LOAD)

set( MULLE__OBJC__RUNTIME_TAG "master" CACHE STRING "branch or tag to fetch mulle-objc-runtime from")

FetchContent_Declare( MULLE__OBJC__RUNTIME
   GIT_REPOSITORY https://github.com/mulle-objc/mulle-objc-runtime.git
   GIT_TAG        "${MULLE__OBJC__RUNTIME_TAG}")
FetchContent_MakeAvailable( MULLE__OBJC__RUNTIME)

set( MULLE__OBJC__DEBUG_TAG "master" CACHE STRING "branch or tag to fetch mulle-objc-debug from")

FetchContent_Declare( MULLE__OBJC__DEBUG
   GIT_REPOSITORY https://github.com/mulle-objc/mulle-objc-debug.git
   GIT_TAG        "${MULLE__OBJC__DEBUG_TAG}")
FetchContent_MakeAvailable( MULLE__OBJC__DEBUG)

set( MULLE__OBJC__CC_TAG "master" CACHE STRING "branch or tag to fetch mulle-objc-cc from")

FetchContent_Declare( MULLE__OBJC__CC
   GIT_REPOSITORY https://github.com/mulle-cc/mulle-objc-cc.git
   GIT_TAG        "${MULLE__OBJC__CC_TAG}")
FetchContent_MakeAvailable( MULLE__OBJC__CC)

set( MULLEOBJC_TAG "master" CACHE STRING "branch or tag to fetch MulleObjC from")

FetchContent_Declare( MULLEOBJC
   GIT_REPOSITORY https://github.com/mulle-objc/MulleObjC.git
   GIT_TAG        "${MULLEOBJC_TAG}")
FetchContent_MakeAvailable( MULLEOBJC)

set( MULLEUIBASE_TAG "master" CACHE STRING "branch or tag to fetch MulleUIBase from")

FetchContent_Declare( MULLEUIBASE
   GIT_REPOSITORY https://github.com/MulleUI/MulleUIBase.git
   GIT_TAG        "${MULLEUIBASE_TAG}")
FetchContent_MakeAvailable( MULLEUIBASE)

set( M_TAG "master" CACHE STRING "branch or tag to fetch m from")

FetchContent_Declare( M
   GIT_REPOSITORY m
   GIT_TAG        "${M_TAG}")
FetchContent_MakeAvailable( M)

set( MULLECG_TAG "master" CACHE STRING "branch or tag to fetch MulleCG from")

FetchContent_Declare( MULLECG
   GIT_REPOSITORY https://github.com/MulleUI/MulleCG.git
   GIT_TAG        "${MULLECG_TAG}")
FetchContent_MakeAvailable( MULLECG)

set( MULLECA_TAG "master" CACHE STRING "branch or tag to fetch MulleCA from")

FetchContent_Declare( MULLECA
   GIT_REPOSITORY https://github.com/MulleUI/MulleCA.git
   GIT_TAG        "${MULLECA_TAG}")
FetchContent_MakeAvailable( MULLECA)

set( MULLE__OBJC__TOOLS_TAG "master" CACHE STRING "branch or tag to fetch mulle-objc-tools from")

FetchContent_Declare( MULLE__OBJC__TOOLS
   GIT_REPOSITORY https://github.com/mulle-objc/mulle-objc-tools.git
   GIT_TAG        "${MULLE__OBJC__TOOLS_TAG}")
FetchContent_MakeAvailable( MULLE__OBJC__TOOLS)

set( MULLEGRAPHICS_TAG "master" CACHE STRING "branch or tag to fetch MulleGraphics from")

FetchContent_Declare( MULLEGRAPHICS
   GIT_REPOSITORY https://github.com/MulleUI/MulleGraphics.git
   GIT_TAG        "${MULLEGRAPHICS_TAG}")
FetchContent_MakeAvailable( MULLEGRAPHICS)

target_link_libraries( ${PROJECT_NAME} PUBLIC MulleGraphics)
```

Or add to your mulle-sde project with:

``` sh
mulle-sde add github:MulleUI/MulleGraphics
```

## Install

Use [mulle-sde](https://mulle-sde.github.io/) to build and install MulleGraphics and all dependencies:

``` sh
mulle-sde install --prefix /usr/local \
   https://github.com/MulleUI/MulleGraphics/archive/latest.tar.gz
```

### Manual Installation

Install the requirements:

| Requirements                                 | Description
|----------------------------------------------|-----------------------
| [MulleCG](https://github.com/MulleUI/MulleCG)             | Part of [MulleUI](https://github.com/MulleUI) — UIKit-shaped modular GUI libraries for mulle-objc.
| [MulleCA](https://github.com/MulleUI/MulleCA)             | Part of [MulleUI](https://github.com/MulleUI) — UIKit-shaped modular GUI libraries for mulle-objc.
| [mulle-objc-tools](https://github.com/mulle-objc/mulle-objc-tools)             | 📒 Lists mulle-objc runtime information contained in executables.

Download the latest [tar](https://github.com/MulleUI/MulleGraphics/archive/refs/tags/latest.tar.gz) or [zip](https://github.com/MulleUI/MulleGraphics/archive/refs/tags/latest.zip) archive and unpack it.

Install **MulleGraphics** into `/usr/local` with [cmake](https://cmake.org):

``` sh
PREFIX_DIR="/usr/local"
cmake -B build                               \
      -DMULLE_SDK_PATH="${PREFIX_DIR}"       \
      -DCMAKE_INSTALL_PREFIX="${PREFIX_DIR}" \
      -DCMAKE_PREFIX_PATH="${PREFIX_DIR}"    \
      -DCMAKE_BUILD_TYPE=Release &&
cmake --build build --config Release &&
cmake --install build --config Release
```


## Author

[Nat!](https://mulle-kybernetik.com/weblog) for Mulle kybernetiK  



