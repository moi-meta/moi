# Canvas and display

For monitors, fullscreen and secondary canvases, see [windows and displays](windows.md).

## Shape clips and dashes

Use `clip-rounded` for artwork whose corners should follow its current
size. Use `clip-circle` for an avatar, dial or spinning record. Both work
with a bitmap, an image asset, text or a group of canvas shapes.

```scheme
(import
  moi/canvas
  moi/layout)

(defn draw-cover [cover angle]
  (let [box (layout/bounds 0 0 120 120)]
    (canvas/with ([clip-rounded box 16])
      (canvas/image cover box))
    (canvas/with ([translate 160 60] [clip-circle 0 0 32] [rotate angle])
      (canvas/image cover (layout/bounds -48 -48 96 96)))))

(defn draw-route [phase]
  (canvas/dashed-path '((8 8) (96 8) (96 48)) 3 #x378ee6
    (canvas/dash-pattern 10 5 phase) :butt :round #f))
```

Scopes apply from left to right. A shape uses the local coordinates and
transform at entry. The rotation above moves only the image. Put a
rotation before a rounded clip to rotate both. The existing `clip`
rectangle stays in canvas coordinates. Clips intersect. Up to eight
shape clips can nest. A new bitmap target begins without outer clips.
Negative sizes and radii raise an error. A corner radius stops at half the
shorter side. Zero area hides the drawing and still evaluates the body.
The procedure forms take a final zero-argument function and return its
values. All scopes restore state on exceptions.

For a one-to-one crop, use `clip-rounded` with radius zero and align its
edges with physical pixels. An axis-aligned edge on a pixel boundary keeps
whole pixels intact, including under translation and reflection. Curves and
fractional edges use a one-pixel alpha transition on the SDL triangle path.
`:copy` uses a hard edge so it can replace transparent
pixels. Clipping affects canvas paint only. It leaves hit testing, native
child views and backdrop capture unchanged. See [Sona](../examples/sona/sona/art.moi)
for a cover that needs no precomputed mask.

A dash pattern repeats a visible length and a gap in local units before
scaling. Positive phase advances into the pattern. Negative phase wraps.
Both lengths must be between 0.001 and 1,000,000 and the absolute phase
at most 1,000,000. Reuse the pattern for static drawings.
`dashed-path` takes 2–512 coordinate pairs. Omit the final three arguments
for round ends, round joins and an open path. Otherwise pass a cap
(`:butt`, `:round` or `:square`), a join (`:bevel`, `:round` or `:miter`)
and a closure flag together. Closed paths need at least three points.
Round and square caps extend past the cut. Gradients restart on each run.

Use `(canvas/for-each-dash points pattern closed? draw)` to export the
same geometry. The callback receives a continuous list of visible points
and a boolean indicating an unbroken loop. Repeated vertices consume no
distance. A run crossing the closing seam comes last, with the original
corner intact. The iterator accepts up to 65,536 points with coordinates
within ±1,000,000. Both APIs stop with an error after 65,536 transitions.
Earlier callbacks may have run by then.

## Exporting artwork

Use the same drawing procedure for preview and export. On the render thread, call `canvas/render-to-bitmap` with integer pixel dimensions and a zero-argument procedure. The target starts transparent at scale 1 with fresh transforms, opacity and clipping. The viewport and safe area cover the full bitmap. Exceptions restore the previous canvas. Readback is synchronous, so export once in response to a request and reuse the result.

```scheme
(import
  moi/canvas
  moi/layout)

(defn badge []
  (canvas/rounded-rect (layout/bounds 0 0 240 64) 16 #x253550)
  (canvas/label 16 8 24 #xffffff "Ready" #f))

(defn export-badge []
  (canvas/render-to-bitmap 240 64 badge))
```

The result is an immutable bitmap with a maximum of 2,097,152 pixels, subject to the backend texture limit. `canvas/bitmap-rgba` returns a copy in top-to-bottom, straight-alpha RGBA8 order. Source-over supports translucent edges. Other blend modes, nested exports and window backdrop effects are unavailable. Native views and the OS window are outside the bitmap.

To encode an export, import `moi-imaging:imaging` and call `(imaging/encode (export-badge) :png)`. To draw a QR code, use the bitmap from `barcode/make-code` directly. See [images and barcodes](libraries.md#images-and-barcodes) for setup and a combined example.

## Snapshot capabilities

Query `canvas/target-supports?` inside a painter. A bitmap and its window can share a GPU backend and accept different drawing operations. The answer includes documented fallbacks. An unknown feature returns `#f`.

| Feature | Window | Strict bitmap | Bitmap with `:shadow-fallback` |
| --- | --- | --- | --- |
| `:over` | Yes | Yes | Yes |
| `:shadow` | GPU or fallback | No | Four translucent rounded layers |
| `:backdrop`, `:backdrop-layer` | Outside another capture | No | No |
| `:glass`, `:backdrop-blur` | Yes, with existing fallback behavior | No | No |
| `:add`, `:multiply`, `:copy`, `:render-to-bitmap` | Yes | No | No |

The three-argument export keeps the `:strict` policy. To capture a theme before changing it, supply the optional policy before the drawing procedure. Use the same dimensions for layout and export.

```scheme
(defn snapshot [tree width height]
  (canvas/render-to-bitmap width height :shadow-fallback
    (fn []
      (view/draw-frame! tree (canvas/viewport) 0))))
```

For a custom glass painter, branch on `(canvas/target-supports? :glass)` and draw a solid surface when false. Live backdrop calls still raise during export. For built-in glass surfaces, wrap `view/draw-frame!` in `(parameterize ([view/transparency? #f]) ...)`. The fallback applies only to shadows. A failed draw releases the temporary target and restores the previous paint state and policy. Capture once per change and reuse the bitmap during the transition.

## Measured paragraphs

Use `canvas/layout-text` to measure at a logical width with the same line
breaks as [multiline labels](views.md#multiline-text). Draw that layout as
often as needed. For example, a painter can size a card before drawing it.

```scheme
(defn draw-note [body width]
  (let* [layout (canvas/layout-text body (max 0 (- width 32)) 16 #f :normal
                  '((wrap word) (max-lines 4) (align start) (overflow ellipsis)))
         height (+ 32 (canvas/text-height layout))]
    (canvas/rounded-rect (layout/bounds 0 0 width height) 12 #x232838)
    (canvas/draw-text layout 16 16 #xffffff)))
```

The three required arguments are text, width and font size. Then come
the optional font, weight and list of `(name value)` pairs. Use the same
properties as `ui/text`, including `line-height`, with plain symbols inside
quoted lists. Repeated and unknown options raise errors.

`canvas/text-lines` returns the visible strings and `canvas/text-truncated?`
reports loss to a line limit or horizontal overflow. `canvas/draw-text` takes
a top-left origin, RGB color and optional direction. The default `:auto` uses
the text's direction. Pass `:rtl` or `:ltr` to match a surrounding view.
Use a UI label for screen reader support.

Recompute when text, width, scale or font changes. Keep a scoped font active
through drawing. A thread reuses up to 24 recent layouts of at most 8,192
characters each. Larger paragraphs bypass the cache, so retain the result
when drawing the same artwork repeatedly.

## Text along a path

Use `canvas/shape-text` to prepare one line on the render thread. A run stores the text, face, weight and positions. The renderer reuses its normal label texture cache. Adjacent spans of the curve share an edge on the same textured surface. Persian letters stay joined and the renderer can use fallback faces and color emoji.

```scheme
(import moi/canvas)

(defn heading [run]
  (canvas/draw-text-path run
    '((12 82) (64 62) (120 50) (180 46) (240 50) (296 62) (348 82))
    '((align center) (offset 4) (color #x224466))))

;; Inside a painter, keep the run for later frames at this scale.
(heading (canvas/shape-text "سلام 42 fi" 24 #f :medium))
```

The [Characters painter](../examples/characters/main.moi) fits and caches a line. Use a single line of 1–2,048 characters and the same size, optional font and weight as `measure-text`. The usual label limits on texture dimensions and area apply. Recreate a run after text, size, face, weight or render scale changes. An offscreen bitmap uses scale 1. Prepare the line in the export callback if the screen scale differs. Draw inside the lifetime of a [scoped font](#runtime-typography).

| Call | Result |
| --- | --- |
| `(canvas/shaped-text? value)` | Whether the value is a prepared line. |
| `(canvas/text-advance run)` | Baseline length in logical units, including trailing spaces and excluding texture padding. |
| `(canvas/text-bounds run)` | Padded layout rectangle relative to the visual left end of the baseline. Add its x and y to that origin when comparing with `canvas/label`. Use `measure-ink` for visible pixels. |
| `(canvas/text-clusters run)` | A fresh list of `(start end leading trailing)` entries in logical order. Indices are zero-based Scheme string offsets, with an exclusive end. The other two values are visual x positions relative to the baseline origin. |

A cluster can contain several characters. The API keeps graphemes together and combines them where the platform reports a shared cluster. Android API 26–28 reports grapheme edges. A right-to-left cluster can have a leading position greater than its trailing position. Use the original string and source indices for selection. Glyph identities and exact positions vary by platform.

Give `draw-text-path` 2–512 ordered coordinate pairs, as for `stroke-path`. They follow the visual baseline from left to right in the texture, regardless of the paragraph direction. The third argument accepts an RGB integer or a list of unique option pairs.

- `(align start)`, `(align center)` or `(align end)` places the advance at the first point, middle or last point. The default is `start`.
- `(offset 4)` shifts the starting position four logical units forward after alignment. Negative distances move back. The default is zero.
- `(color #x224466)` sets the foreground. The default is white.

Fit the entire advance, including the offset, inside the path. Ink can extend beyond its ends. Use `canvas/fit-text` before shaping to shorten a label. Repeated adjacent points, near reversals and insufficient length raise an error. Sample smooth curves at regular intervals and avoid bends tighter than the lettering or outlines may overlap. Use an accessible label for the same text. [Release checks and timings](testing.md#positioned-text) cover the default and accelerated paths.

## Runtime typography

`(canvas/with-font bytes (fn [face] ...))` temporarily uses a trusted single-face TTF or OTF of up to 8 MiB as the default canvas font. Pass the face to labels and measurements inside the callback, or use the default. The callback result is returned. The SDK checks the table directory, opens a private temporary file, and closes and removes it on exit, including exceptions. The face expires then. Use packaged fonts for regular UI. Only use fonts from a trusted source. The directory check is not a font sanitizer.

`(canvas/measure-ink 20 title face :medium)` returns a layout rectangle relative to the label origin, including its left and top offsets. Blank ink is an empty rectangle. It rasterizes text, so cache repeated results for the same scale and face. For layout, use the padded line size from `canvas/measure-text`.

`(canvas/fit-text-size title box 10 32 face :medium)` uses a bounded binary search of whole logical sizes to fit both dimensions of the measured line. It returns an integer or `#f` if no size fits. The maximum is 1024 physical pixels. Font and weight are optional. Use `canvas/fit-text` to shorten a string at a fixed size instead. System fallback and hinting can change metrics across hosts.

In `.moi`, import `moi/canvas` and `moi/layout`. In Scheme, import `(prefix (moi canvas) canvas/)` and `(prefix (moi layout) layout/)`. Call `(canvas/responsive!)` once before `moi/run` to draw in density-independent units across the whole window. The default keeps the 360 × 640 letterboxed canvas. Windows apps that opt in can resize their window.

A desktop app can request an initial size in logical units with `(canvas/window-size! 1024 740)` in its `start` handler. This centers a responsive Windows window and limits it to the usable display. Windows shows the window after the first successful frame, so intermediate startup sizes stay hidden. It returns `#f` on Android or when resizing is unavailable. Continue using the reported viewport as the user resizes the window.

Use `(canvas/viewport)` for backgrounds and `(canvas/safe-area)` for interactive content. Both return layout rectangles. Query them again when drawing or hit testing. Resize, scale, safe-area and renderer changes request a fresh frame. Tap events use the current logical coordinates. `(canvas/display-scale)` gives the pixel scale in responsive mode and 1 on the fixed canvas.

SDL selects its rendering backend at startup. `(canvas/backend)` returns its name. `(canvas/accelerated?)` distinguishes SDL's accelerated backends from its software renderer. A driver or emulator may implement a graphics API in software. `(canvas/texture-limit)` returns the reported maximum texture dimension, or zero when unknown.

Android views report density together with system insets. To test a live change, switch a disposable emulator from 320 to 360 dpi while a responsive view is visible. A 220-unit element should grow from 440 to 495 pixels. Verify taps on both edges and restore the original density.

## Logical units

The view runners enable responsive mode automatically. One unit follows Android density (density DPI divided by 160) or the desktop display scale. A 48-unit control occupies 96 physical pixels at 320 dpi. Keep layout and input in logical units. Use `system/text-scale` with `theme/scale-text` for text preferences independently of density. A custom canvas painter chooses its own text sizes.

## Font families

If your application ships static font files, choose the actual face for each weight once. The paths are relative to the project's assets directory. Here is a fragment using the fonts in Sona.

```scheme
(import
  moi/theme
  moi/canvas)

(def outfit
  (theme/font-family "fonts/Outfit_400Regular.ttf"
    "fonts/Outfit_500Medium.ttf" "fonts/Outfit_600SemiBold.ttf" #f))
(def dashboard (theme/derive theme/night (list :font :family outfit)))

(defn caption [text width]
  (let [line (canvas/fit-text text 15 outfit width :semibold)]
    (canvas/label 16 24 15 #xffffff line outfit :semibold)))
```

Pass the derived theme to `view/themed`. The four slots are normal, medium, semibold and bold. Only normal is required. Pass `#f` for missing files. The closest supplied weight wins, with ties going to the lighter face. Here `(theme/font-face outfit :bold)` returns the semibold path. The constructor snapshots relative paths. Font assets load on use. A single path or `#f` still requests the old single-file or system behavior.

Use the same family, size and weight in `canvas/measure-text`, `canvas/fit-text` and `canvas/label`. Editable text uses the regular face for caret metrics. An ordinary translated label aligns to a physical pixel after translation. Its measured logical size can vary slightly with display density. Prefer fewer ticks over smaller labels on crowded charts.

## Mapping irregular stops

Wrap a custom-painted slider in `(view/slider-mapping locate slider)`. For a pointer tap or drag, `(locate node local-x)` receives the horizontal coordinate relative to the node, including captured positions outside its bounds. Return a finite number in slider units. The usual range clamp, rounding, preview and change callbacks still apply. Account for the node direction in your mapping. Use the same geometry to paint the thumb. Keyboard and accessibility actions continue to step over the slider's logical range.

## Strokes and inspection

Import `moi/canvas`, `moi/layout` and `moi/view`. This button previews its curve under the pointer. A tap emits local coordinates. Keyboard and accessibility activation still send `(open)`.

```scheme
(defn preview []
  (view/paint-local [tree node w h]
    (view/on-point (fn [target x y] (list :pick x y))
      (view/track-pointer (view/button :curve "Open trace" '(open))))
    (canvas/bezier (list (list 0 h) (list (/ w 3) 0)
                         (list (* 2/3 w) h) (list w 0))
      3 (if (view/local-pointer tree node) #x61debc #x8193ff))))
```

Only the tracked target requests fresh paint for motion within its bounds. Read `view/local-pointer` in the painter. It returns an `(x y)` list relative to the node or `#f`. It accounts for scrolling and panel transforms. Apply your own inverse if you further transform the drawing. Captured positions can pass the edge of a control. Touch preview ends on release, cancellation or transfer to a scrolling parent. `view/on-point` calls its handler with the node and local x and y on successful pointer activation. Return an application event or `#f`. This replaces the ordinary pointer action. Keep the underlying control's keyboard action meaningful.

| What to draw | Call |
| --- | --- |
| Single segment | `(canvas/line 4 8 40 22 2 #xffffff)` |
| Joined line | `(canvas/polyline points 3 paint)` |
| Closed outline | `(canvas/stroke-path points 3 paint :butt :miter #t)` |
| Upper semicircle | `(canvas/arc cx cy radius pi (* 2 pi) 4 paint)` with `pi` bound to `(acos -1)` |
| Cubic curve | `(canvas/bezier '((0 8) (4 0) (12 16) (16 8)) 2 paint)` |

Use a positive width in logical coordinates and an RGB color or gradient. Supply 2–512 pairs for an open stroke or at least three for a closed one. The short form of `stroke-path` uses round caps and joins like `polyline`. For the long form choose `:butt`, `:square` or `:round` caps, `:bevel`, `:miter` or `:round` joins and a closure flag. Long or cramped miters fall back to bevels. A closed contour ignores caps. Repeated consecutive points add no length. A self-crossing stroke can accumulate opacity at the crossing.

Arc angles are **absolute radians** from the right, increasing clockwise. End below start reverses direction. Equal angles are empty. Sweeps of at least one turn draw one ring. Pass an optional cap after the paint. Cubics take start, two controls and end. The renderer adjusts subdivision to display density and transforms, bounded at 1,024 intervals per curve. Polygon fills and strokes fade the boundary over about one output pixel. Copy blending has hard edges to avoid overwriting the background with transparent pixels. No multisample target is required.

For picking, use `(layout/near-path? points tolerance x y)` on an open line with round ends, `(layout/in-polygon? points x y)` on a closed area or `(layout/in-arc? cx cy radius start end width x y)` on a round-ended arc. All include the boundary. The first takes distance from the centerline, the last takes full width. Increase the pick tolerance independently for touch.

## Inspect a drawing

Use `canvas/region` inside a view painter to give a part of the drawing its own [picker destination](development.md#pick-a-control). For example, inside `view/paint-local` you can mark a badge in local coordinates.

```scheme
(let [box (layout/bounds 8 8 64 24)]
  (canvas/region 'badge box
    (canvas/rounded-rect box 12 #x92f4cd)))
```

Choose a string, symbol or exact integer with a unique printed name within the node. The inspector uses the current canvas transform, opacity, screen clip and visible node bounds. It tests overlapping regions in reverse declaration order. The outline shows the enclosing rectangle, even for rotated drawings. Regions add no controls or input handlers. Keep the key and bounds free of side effects. Standalone builds evaluate only the body and return its values.

## Choosing a renderer

Set `"renderer": "gpu"` in `moi.json` or run `moi build Counter --renderer gpu`. The command-line selection overrides the project for that build. The choices are `default` (SDL's normal selection), `gpu` (SDL GPU with the same canvas operations) and `software`. The `MOI_RENDERER` environment variable can override the packaged choice for a desktop process.

On GPU startup failure, moi retries SDL's normal selection, then software. Check `(canvas/backend)` or the startup log to see what actually ran. A renderer reset invalidates cached textures. An unrecoverable device-loss event switches to a software renderer and redraws using the current model, viewport and UI state. On Windows, run `moi test --suite renderers --require-gpu` to exercise readback, forced loss and a missing driver.

## Image filters

Use `(canvas/image-effect "art/robot.png" box 'grayscale)` or `'invert` in place of `canvas/image`. The filter affects that draw alone. It preserves alpha, clipping and transforms and returns `'gpu` for a fragment shader or `'cpu` for a cached, filtered copy. The latter shares the texture cache's pixel budget.

The native build compiles GLSL to SPIR-V with the Android NDK and HLSL to DXIL with the Windows SDK. If a shader compiler or a matching GPU backend is unavailable, the CPU path stays usable. Run the renderer checks once with the default GPU driver and once with `SDL_GPU_DRIVER=vulkan` on a Windows machine with Vulkan support.

On macOS, the built-in panel and image filters embed Metal Shading Language source. SDL's Metal backend compiles it on demand.

### Project shaders

Write a single [moi fragment shader](shaders.md) for all backends or supply the native files below. Pick one source family per name.

Place fragment programs directly in the project's `shaders/` folder. Use a matching basename for `swap.frag` (GLSL for Vulkan) and `swap.hlsl` (HLSL for Direct3D 12). See the [GLSL](../tests/shaders/swap.frag) and [HLSL](../tests/shaders/swap.hlsl) fixtures. The build invokes the NDK's `glslc` and, for HLSL on Windows, the Windows SDK's `dxc`. Rebuild after changing shader code.

On macOS use [swap.metal](../tests/shaders/swap.metal). The CLI invokes `xcrun metal` and `xcrun metallib` from the selected Xcode toolchain and ships only the compiled variant. Use entry point `main0`, color and UV at `user(locn0)` and `user(locn1)`, and slot 0 for each of the texture, sampler and uniform buffer.

```scheme
(canvas/shader-image "tiles.png" box "swap" '(1 1 .5 1))
```

The PNG supplies the first sampler. The fragment program receives vertex color and texture coordinates followed by a single four-float uniform block. Multiply by vertex color to respect tint and opacity. Entry point `main` uses texture and sampler slot 0 in space 2, and uniform slot 0 in space 3. Supply the program name without a file extension. Bytecode is limited to 1 MiB per program per backend.

The call returns `'gpu` when the program ran and `'fallback` when it drew the original image because the backend or variant was unavailable. The renderer caches up to 16 programs. Changing uniforms on a program can flush pending work, so group draws with the same settings. Only bundle shader code you control.

#### Pipeline shaders for packages

For a package that builds an SDL graphics pipeline, add [shaders/pipelines.json](../tests/shaders/pipelines.json) and a [source file per stage and language](../tests/shaders/pipelines/). This opt-in build step leaves top-level image shaders alone. A program name uses lowercase ASCII letters, digits, hyphens and underscores. Each program needs a vertex and a fragment stage.

```json
{
  "sprite": {
    "vertex": {
      "entry": "place",
      "hlsl": "place.hlsl",
      "metal": "place.metal",
      "resources": { "uniformBuffers": 1 }
    },
    "fragment": {
      "entry": "shade",
      "hlsl": "shade.hlsl",
      "metal": "shade.metal",
      "resources": { "samplers": 1 }
    }
  }
}
```

Put those files directly under `shaders/pipelines/`. Declare the same entry name on both backends. Use a single self-contained stage per file with explicit registers or attributes. Only Metal's `#include <metal_stdlib>` directive is supported. A stage may specify `samplers` (0–16), `storageTextures` (0–8), `storageBuffers` (0–8) and `uniformBuffers` (0–4). Omitted counts are zero. Actual device limits still apply.

| Backend | Binding order starting at zero |
| --- | --- |
| HLSL vertex | In space 0, assign `t` slots to sampled textures, storage textures and storage buffers in order. Match sampled textures with `s` slots. Use `b` in space 1 for uniforms. |
| HLSL fragment | Use the same order in space 2 and uniforms in space 3. |
| Metal | Put sampled textures before storage textures, with corresponding sampler slots. Put uniforms before storage buffers. Use `stage_in` for vertex attributes. |

`moi check` checks the target source, entry and binding declarations. It cannot verify buffer layouts or the interface between stages. The build invokes DXC and glslc on Windows, glslc on Linux and Android, or Xcode's Metal tools on macOS. A missing target source or compiler fails the build. Windows ships DXIL and SPIR-V, Linux and Android ship SPIR-V, and macOS ships a Metal library per stage. The SDK checks compiled SPIR-V descriptor sets and bindings against the manifest. Remove declarations for resources the compiler optimizes away. The cache verifies output hashes and keys each stage by source, entry, compiler, flags and format. Use `MOI_CACHE=off` to force compilation.

Read the packaged `shaders/pipelines.json` with `canvas/asset-bytes` or `moi_asset_path`. It lists the entry, resources and compiled `formats` for each stage. Choose a format the borrowed device supports. For example, load `shaders/pipelines/sprite.vertex.spv` and `shaders/pipelines/sprite.fragment.spv` on Vulkan. Each binary is limited to 1 MiB. The [package](plugins.md#gpu-layers) owns pipeline creation and fallback drawing.

## Drawing

```scheme
(canvas/clip (canvas/safe-area)
  (fn []
    (canvas/translate 20 24
      (fn []
        (canvas/rounded-rect (layout/bounds 0 0 160 60) 18
          (canvas/linear-gradient 'horizontal #x65f7cc #x69c7ff))
        (canvas/fill-path '((20 14) (38 30) (20 46)) #x142134)))))
```

Use `rectangle`, `rounded-rect` and `fill-path` with an RGB integer or a two-stop `horizontal` or `vertical` gradient in local coordinates. A path is one simple polygon of 3–512 distinct points in either winding. The contour closes automatically. Concave polygons work. Holes, intersecting edges and degenerate contours are unsupported.

`translate x y`, `scale sx sy`, `rotate radians`, `opacity amount` and `clip bounds` each take a final zero-argument procedure. Nested transforms compose in local space. Positive rotation is clockwise. Clip rectangles intersect in canvas space and stay fixed when the content moves. Opacity multiplies each draw's alpha in the range 0–1. All scopes unwind on exceptions. These settings apply to canvas operations. The original drawing functions in `(moi)` keep their own behavior.

Run `moi test --suite canvas` for a Windows software-renderer pixel test.

### Color stops

Use `(canvas/linear-gradient 'vertical start end)` for a two-color fill. Rectangles, rounded rectangles and closed paths also accept stops.

```scheme
(def sky '((0 #x1b274f) (.58 #x994870) (1 #xffc27a)))
(canvas/rounded-rect card 18 (canvas/linear-gradient .6 sky))
(canvas/rectangle glow (canvas/radial-gradient .4 .3 .65 '((0 #xffeeac) (1 #xffeeac 0))))
(canvas/rectangle dial (canvas/sweep-gradient .5 .5 0 sky))
```

Use two to sixteen `(offset rgb [alpha])` entries. Offsets must increase strictly and stay between 0 and 1. Alpha defaults to one. The first and last colors extend to the edges. Linear direction accepts `'horizontal`, `'vertical` or clockwise radians from the positive x-axis. Radial and sweep centers use fractions of the shape's bounding box. Radial distance uses that same coordinate space, so a nonsquare box gives an ellipse. A sweep makes one clockwise turn from its starting angle.

The renderer caches a 256-sample color field for each definition, shared across shapes and destination sizes. Prefer a stable ramp for motion. Rotating or translating a shape reuses its ramp, while changing its stops each frame creates a new texture.

### Scoped drawing

Use `canvas/with` to nest transformations without writing a callback at each level. The first scope is outermost. The five keywords inside the list are unprefixed, even when a local variable has the same name.

```scheme
(canvas/with ([clip area] [translate x y] [rotate angle]
         [scale zoom zoom] [opacity alpha])
  (draw-shadow)
  (canvas/image "balloon.png" bounds))
```

Each scope uses its existing procedure and restores the previous state when the body returns or raises. The body can contain multiple expressions. Unknown operations and incorrect argument counts are expansion errors.

## Project assets

Put files for distribution in the project's `assets/` directory. A build copies them into `content/` beside the Windows executable or `assets/content/` inside the APK, preserving subdirectories. Keep private data outside this directory. Links are rejected. Use ordinary filenames without a leading dot. The builder checks packaged Android files against their inputs. Rebuilding replaces the target's generated content directory. Standalone scripts do not collect nearby files.

For pixels decoded at runtime, `(canvas/make-bitmap width height rgba)` copies a tightly packed bytevector of red, green, blue and alpha bytes into an immutable bitmap. `(canvas/bitmap-rgba bitmap)` returns a fresh packed RGBA8 copy for export or integration with other services. Pass the bitmap to `image`, `image-size`, `image-region`, `fitted-image` or `masked-image` in place of the PNG name. Mask assets must match the bitmap dimensions. Keep the bitmap in the model while it is needed so the renderer can restore it after texture eviction.

Use `(canvas/image "art/robot.png" box)` to draw a PNG into a layout rectangle. `(canvas/image-size "art/robot.png")` returns a rectangle rooted at zero with the original pixel dimensions. Textures load on demand. The renderer keeps up to 512 textures totaling at most 2,097,152 pixels (about 8 MiB at four bytes per pixel, excluding decoding, driver and upload overhead). A larger single image raises a Scheme error. When space runs out, the cache gives repeatedly drawn PNGs priority over large images seen once in a scan. For a small whole-image draw, moi filters a large PNG down in steps before upload. The decision accounts for the display scale and canvas transform. The cache holds one resolution per PNG and promotes it when a larger draw needs more pixels. Source rectangles and shader samples retain full detail. Measuring a PNG can hold one decoded image per renderer for the next draw without uploading a texture. Eviction or a renderer reset can require a new decode. Supply pre-sized thumbnails to minimize the first decode in a long list. Use `(canvas/asset-bytes "data/info.json")` for raw files up to 32 MiB. Names use forward slashes relative to the project assets directory. Absolute paths, empty segments and dot-prefixed segments are invalid.

### Cropping, masks and compositing

```scheme
(canvas/image-region "tiles.png" (layout/bounds 32 0 32 32) icon #x88eace)
(canvas/fitted-image "cover.png" card 'cover)
(canvas/masked-image "photo.png" "frame.png" card 'alpha)
(canvas/with ([composite 'add] [opacity .3])
  (canvas/image "glow.png" card))
```

`image-region` takes a source rectangle in PNG pixels, a destination rectangle and an optional RGB tint multiplied into the source. `fitted-image` centers a PNG. Choose `'contain` to preserve the entire image or `'cover` to center-crop it. Combine the usual translate, rotate and scale scopes for reflections or rotation around a pivot.

`masked-image` combines two equal-sized PNGs. The default `'alpha` channel multiplies the image’s existing alpha by the mask’s alpha. `'luminance` also weights it by mask brightness. The result shares the texture cache.

`composite` applies to each canvas draw inside the scope. Modes are `'over` (the default), `'add`, `'multiply` and `'copy`. Copy replaces the destination, including alpha where the target supports it. Nest a different scope to override the mode. After the scope the previous mode is restored, including on an exception.

### SVG and animated GIF

A project with `.svg` or `.gif` assets links the SVG and GIF decoders from [SDL3_image 3.4.10](https://github.com/libsdl-org/SDL_image/releases/tag/release-3.4.10). Run `moi setup` to update an older SDK. Rebuild when adding the first such file. Apps without these assets leave the decoders out. Use small, trusted project assets.

```scheme
(canvas/svg "art/mark.svg" (layout/bounds 16 24 96 96))
(let-values [[bounds frames seconds] (canvas/animation-info "art/pulse.gif")]
  (canvas/animated-image "art/pulse.gif" destination (min elapsed seconds) #f))
```

`svg` fits and centers a static vector image inside the destination, rasterizing it for the display scale and current transform. The optional third argument multiplies the raster’s RGB channels, so a white icon can take any theme color. The cache key includes the raster size and is shared across tints. Axis-aligned SVGs at their raster size align to device pixels after translation to keep small icons sharp. Convert text to outlines and use SVG paths and fills. Browser scripts, external styles and animation are outside the supported subset.

`animation-info` returns the GIF pixel bounds, frame count and duration in seconds. `animated-image` draws the frame for the supplied elapsed seconds and returns its zero-based index. It loops by default. Pass `#f` as the final argument to hold the last frame. Schedule updates in the app while motion is wanted and use elapsed time zero for a static preview. No implicit timer runs. Frames with no delay use 100 ms.

Both formats accept up to 8 MiB per file. An SVG raster fits the two-megapixel texture budget. The GIF decoder retains up to four clips with at most 256 frames per clip and a total of 2,097,152 decoded pixels across cached clips. Uploaded frames share the regular texture cache. A cache miss decodes on the drawing thread, so avoid large animations on a critical frame.

## Backdrop blur, glass and shadows

```scheme
;; Once at startup
(canvas/responsive!)
;; In the frame callback
(def panel (layout/bounds 36 96 288 120))
(canvas/backdrop #x141326
  (fn []
    (canvas/rectangle (canvas/viewport)
      (canvas/linear-gradient 'horizontal '((0 #x903868) (.55 #x33478b) (1 #x151331))))))
(canvas/opacity .2 (fn [] (canvas/shadow (layout/bounds 36 104 288 120) 22 12 #x090018)))
(canvas/glass panel 22 8 #xffffff .88)
(canvas/label 56 136 22 #x201730 "Good morning")
```

`backdrop` clears the frame and calls the drawing procedure once. Use it at the start of the frame. Nested captures raise an error. On the responsive SDL GPU canvas it retains the background in one reusable RGBA texture, up to 4,194,304 pixels (16 MiB of pixel data). Larger windows draw straight to the window. Without a panel shader, only the keyed form attempts capture. No pixels travel back to the CPU.

For static artwork, use `(canvas/backdrop color key draw)`. Supply an immutable key covering every drawing input, such as `(list 'cover album-id width height)`. Any responsive SDL renderer with a compatible target can replay the last successful capture without calling `draw` when the key compares equal and the color, canvas state, scale and output size still match. Keep side effects and moving content outside this callback. A new key, missing texture, failed draw, `#f` key or unavailable target causes a fresh draw. The result reports shader availability. A `:fallback` renderer can still reuse the artwork. The two-argument form always draws.

When the GPU reuses a keyed backdrop, it can cache one blur radius of at least 16 physical pixels on both axes. It filters at a quarter of the width and height, then samples that layer as panels move. This costs about 0.60 MiB for a 1080 × 2340 surface. Fine detail behind the glass may look slightly softer. Panel edges, controls and text remain at full resolution. Other radii use direct sampling. Recapturing the background invalidates the filtered layer.

Use `backdrop-layer` for a stationary decoration over a keyed backdrop. Put changing controls, video and scrolling content outside the callback.

```scheme
(canvas/backdrop #x141326 cover-id draw-cover)
(canvas/backdrop-layer (list 'panel width height day?)
  (fn [] (draw-panel width height day?)))
(draw-rows)
```

The GPU caches one transparent, full-resolution layer in addition to the backdrop. This costs about 9.64 MiB at 1080 × 2340. Use ordinary source-over drawing inside it. Include every changing input in the immutable key. Transform, clip, opacity and backdrop changes invalidate the result. Draw moving panels directly until they settle. Captures cannot nest.

`(canvas/backdrop-layer key 'prepare draw)` prepares the same layer without displaying it. Use the same coordinates and clip as the later draw. Both forms return `'gpu` on capture or reuse. A missing keyed backdrop, a false key or an unsupported renderer returns `'fallback`. The usual form then draws directly and preparation skips the callback.

`backdrop-blur` takes a rectangle, corner radius and positive sampling radius in logical units. It draws a rounded, 13-sample blur of the last completed backdrop in this frame, including translation and axis-aligned scaling. Both shaders use a center tap and two rings of fixed offsets, avoiding trigonometry per pixel. Rotation, a missing capture or an unsupported renderer leaves the area alone. `glass` adds an RGB tint and opacity from 0 to 1. Its fallback fills the shape with an opaque tint. Draw text and controls after the glass. Overlapping panels sample the original scene, so glass can cover intervening drawings. For adaptive surfaces including reduced transparency, see [themes](themes.md).

`shadow` takes a rectangle, corner radius, positive spread and RGB color. Offset its rectangle to place the shadow and use `opacity` to soften it. The GPU computes coverage by distance from the rounded edge in a single draw. Other renderers use four translucent shapes. Include the spread in your clip. All four operations return `'gpu` or `'fallback`.

## Unicode labels

```scheme
(def hello "سلام دنیا")
(def box (canvas/measure-text 24 hello))
(canvas/label (- 180 (/ (layout/width box) 2)) 48 24 #x9bf1c9 hello)
(canvas/label 16 104 18 #xffffff "Custom type" "fonts/regular.ttf")
(canvas/measure-text 18 "Favorite" #f 'medium)
(canvas/label 16 136 18 #xffffff "Favorite" #f 'medium)
```

`label` takes the top-left position, size in logical units, RGB tint, text and optional font asset path. `measure-text` takes the size, text and the same optional font. It returns a layout rectangle at zero including the rasterizer's padding. Measuring a string does not upload a texture. Center with these dimensions and remeasure on display changes.

Both calls accept a final weight after the font path. Use `#f` for the system font.
Weights are `normal` (the default), `medium`, `semibold` and `bold`. The native
renderer selects an available face. On Android 8, semibold falls back to bold
and medium uses the system medium family or the supplied font file. Measure
and draw with the same size, font and weight.

On Windows the renderer places unscaled, axis-aligned labels on physical pixel boundaries after translation. DirectWrite supplies grayscale coverage without additional screen contrast enhancement. This keeps small labels consistent at fractional display scales. Text metrics can shift slightly with display scaling, so measure labels with the same size and font used for drawing.

Shaping and font fallback use DirectWrite on Windows. Android uses `BoringLayout` metrics for simple labels and `StaticLayout` for complex text and cursor positions. It keeps up to 24 paint styles and eight short complex measurements per activity. Metrics and available glyphs vary by device. Supply a TTF or OTF asset for a specific typeface. Use one face per file. Color emoji keep their native colors when the system has a matching color font. In a label such as `(canvas/label 16 104 22 #x203047 "Hello 👋")` the tint applies to ordinary text. A device without a matching font can show monochrome glyphs or missing characters. These operations target short labels. They do not provide paragraph editing or configurable wrapping. Labels and measurements accept up to 8192 Unicode characters and reject embedded NULs. The maximum raster font size of 1024 pixels and the texture budget apply. Ordinary text reuses a single cached mask across tints and positions. Lines containing color glyphs cache a separate texture for each foreground color at the current pixel scale.

## Shared layout and retained images

Calculate in logical units relative to a start-aligned stack. Pass the same named bounds to your painter and to `view/at`. Use the safe area once. An RTL row puts its first item on the right.

```scheme
(def bar (layout/anchored-row (layout/inset area 12) 420 56 :center :end direction 8 :center
           (layout/item :score #f 24)
           (layout/item :action 112 48)
           (layout/item :status #f 24)))
(def button-box (layout/bounds-of bar :action))
(view/at button-box (ui/button "Play" (on-click '(play))))
```

`layout/anchor` takes the first six arguments and returns a single rectangle. Width or height can be `#f` for all available space. Use `layout/hit-test` with coordinates in the same space.

Call `(canvas/retain-image! "table.png")` at scene entry for a PNG that keeps getting evicted. It reserves full resolution once per renderer and returns a boolean. Repeated calls share the reservation. If unavailable, continue drawing normally. Device resets reload reserved assets on demand. Call `(canvas/release-image! "table.png")` on scene exit. It returns true if the reservation existed. Avoid retaining every thumbnail in a scrolling list.

The ordinary cache defaults to 512 entries and the retained pool to 32. Each has an independent 8 MiB budget. To allow ordinary textures 16 MiB while leaving the retained budget at its default, call `(canvas/texture-budgets! 16777216 8388608 512 32)` once from startup on the SDL thread. The two byte limits use multiples of four through 256 MiB, followed by ordinary slots (1–512) and retained slots (0–32). Allow at least four ordinary bytes. Each individual texture still has a 2,097,152 pixel ceiling.

Shrinking evicts ordinary entries immediately. A retained reservation that would no longer fit makes the entire change return `#f`. A successful change returns `#t`. Leave room for labels and gradients. An ordinary texture larger than its pool fails to draw. The limits account for cached RGBA8 pixels and exclude temporary uploads, decode buffers, render targets, package resources and driver overhead.

`(canvas/texture-usage)` works even with sampling off. Its association list has `ordinary-limit`, `ordinary-slots`, `ordinary-count`, `ordinary-bytes` and the corresponding `retained-` keys. Counts refer to entries or reservations, limits are in bytes and slots give entry capacities. `reserved-bytes` survives renderer reset alongside the limits. `retained-bytes` counts only resident textures.

## Capturing the completed canvas

Return `(canvas/screenshot :proof)` as an effect from update. The next primary-window draw includes [GPU layers](plugins.md#gpu-layers), controls and plugin overlays. Only a requested frame performs this synchronous pixel readback. PNG encoding runs on a worker. Expect `(worker proof done png-bytes)` or `(worker proof failed condition)`. [Proof](../examples/proof.moi) displays the encoded length without writing a file.

One request waits for the next draw. A newer request before that draw replaces it. Use a dedicated key and `(async/cancel :proof)` to cancel before readback or discard a late worker result. The application can have one PNG encode in flight. A busy encoder, failed readback or output over 16,777,216 pixels yields a failure. The worker owns a copy of the pixels, so a later device reset cannot change the image. Native dialogs and other windows are outside the canvas.
