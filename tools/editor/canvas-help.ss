;; Canvas operations have side effects or return renderer-specific results.
;; Use the public drawing contract rather than the native FFI parameters.
(document! "canvas"
 '((responsive! "Call once before starting the drawing loop to use the whole window in density-independent units."
    "No useful value. Enables responsive drawing." "(@)")
   (window-size! "Request an initial desktop window size in logical units in the start handler."
    "A success flag, `#f` on Android or when resizing is unavailable." "(@ 1024 740)")
   (viewport "Read the entire drawing area including space behind system bars." "A layout rectangle." "(@)")
   (safe-area "Find the space available for controls after system insets." "A layout rectangle." "(@)")
   (insets "Read system-bars, cutout, gestures or keyboard edges in logical units. Use the maximum of overlapping edges. The view tracks changes. On hosts without separate insets, use safe-area."
    "A record with left, top, right, bottom and supported? fields." "(let [ime (@ :keyboard)] ime.bottom)")
   (display-scale "Read the ratio of physical pixels to logical units." "The current scale, or 1 on the fixed canvas." "(@)")
   (backend (()) "Identify the active SDL renderer." "A backend name string." "(@)")
   (accelerated? "Check whether SDL selected a renderer other than its software backend." "A boolean." "(@)")
   (target-supports? "Check whether the current target accepts shadow, backdrop, backdrop-layer, backdrop-blur, glass, render-to-bitmap or a blend mode. Includes documented fallbacks. Query inside the painter because bitmap exports have their own policy."
    "A boolean. Unknown features return #f." "(@ :shadow)")
   (texture-limit (()) "Read the renderer's maximum texture dimension." "A pixel count, or zero when unknown." "(@)")
   (region (("key" "bounds" "body ..."))
    "Mark part of a painter so the live inspector can jump to its source. Give `key` a unique name within the node using a symbol, string or exact integer. Pass a `layout/bounds` rectangle in the current canvas coordinates. Standalone builds skip the key and bounds, so keep both free of side effects."
    "The values of the last drawing expression. The region adds no input handlers."
    "(let [box (layout/bounds 8 8 64 24)]\n  (@ 'badge box\n    (%rounded-rect box 12 #x92f4cd)))")
   (with (("([scope args ...] ...)" "body ..."))
    "Apply drawing scopes in order and restore them afterward. Use unprefixed `translate`, `scale`, `rotate`, `opacity`, `clip`, `clip-rounded`, `clip-circle` or `composite` inside the scope list."
    "The result of the body." "(@ ([translate 12 20] [opacity 0.8])\n  (%rectangle box #x92f4cd))")
   (translate "Shift the drawing origin by x and y while running a zero-argument function."
    "The function's result." "(@ 20 8 (fn [] (draw-icon)))")
   (scale "Multiply horizontal and vertical coordinates while running a zero-argument function."
    "The function's result." "(@ 2 2 (fn [] (draw-icon)))")
   (rotate "Rotate about the current origin by an angle in radians while running a zero-argument function."
    "The function's result." "(@ 0.25 (fn [] (draw-icon)))")
   (opacity "Multiply the current alpha by a number from 0 to 1 for the duration of a zero-argument function."
    "The function's result." "(@ 0.6 (fn [] (draw-icon)))")
   (clip "Intersect the current clipping region with a layout rectangle for the duration of a zero-argument function."
    "The function's result." "(@ area (fn [] (draw-list)))")
   (clip-rounded "Clip canvas draws to a local rectangle with rounded corners. Radius is clamped to half the short side. Use zero radius and align edges with physical pixels for exact rectangular crops. The current transform fixes the mask. Nested shapes intersect, up to eight deep."
    "The thunk's results. Zero area clips all drawing." "(@ box 12 (fn [] (%image cover box)))")
   (clip-circle "Clip canvas draws to a local circle with center cx, cy and nonnegative radius. Later transforms move only the content. Use up to eight nested shape clips."
    "The thunk's results. A zero radius clips all drawing." "(@ 32 32 30 (fn [] (draw-avatar)))")
   (composite "Set the blend mode for a zero-argument drawing function. Use `:over`, `:add`, `:multiply` or `:copy`."
    "The function's result." "(@ :add (fn [] (draw-glow)))")
   (backdrop "Clear with RGB and draw. Pass an immutable key before the callback to reuse a static layer on SDL targets. The return value describes shader support. Draw glass or blur after the capture. Captures cannot nest."
    "`:gpu` or `:fallback`." "(@ #x141326 (fn [] (draw-background)))")
   (backdrop-layer "Cache one transparent layer over a keyed backdrop. Include every changing input in the key. Use 'prepare before the callback to warm the layer without showing it."
    "`:gpu` for a capture or replay, `:fallback` for direct drawing or skipped preparation." "(@ (list 'panel width height) (fn [] (draw-glass)))")
   (backdrop-blur (("bounds" "corner" "blur")) "Sample the last backdrop into a rounded rectangle. Use a nonnegative corner radius and a positive blur radius."
    "`:gpu` if drawn or `:fallback` if the area was left unchanged." "(@ panel 20 12)")
   (glass (("bounds" "corner" "blur" "color" "opacity")) "Blur a captured backdrop in a rounded rectangle, then add an RGB tint with opacity from 0 to 1. Draw controls afterward."
    "`:gpu` for blur or `:fallback` for opaque tint." "(@ panel 20 12 #x192336 0.7)")
   (shadow (("bounds" "corner" "blur" "color")) "Draw a soft shadow behind a rounded rectangle. Give a positive blur radius and an RGB color. Bitmap exports require :shadow-fallback."
    "`:gpu` or `:fallback`." "(@ panel 20 16 #x151019)")
   (rectangle "Fill a layout rectangle with an RGB integer or gradient." "No useful value. Draws a rectangle." "(@ box #x152638)")
   (rounded-rect "Fill a layout rectangle using a corner radius and an RGB color or gradient."
    "No useful value. Draws a rounded rectangle." "(@ box 16 #x81eac1)")
   (linear-gradient "Use `:horizontal` or `:vertical` and two RGB colors. Alternatively give an angle in radians and 2–16 increasing stops of the form `(offset rgb [alpha])`."
    "A gradient paint." "(@ :vertical #x151624 #x593156)")
   (radial-gradient "Give a center and positive radius relative to the bounding box. Stops are increasing lists of offset, RGB and optional alpha."
    "A gradient paint." "(@ 0.5 0.5 0.6 '((0 #xffffff) (1 #xffffff 0)))")
   (sweep-gradient "Sweep clockwise from an angle in radians. Use a fractional center and increasing color stops from 0 to 1."
    "A gradient paint." "(@ 0.5 0.5 0 '((0 #x00ffaa) (1 #x6644ff)))")
   (line "Connect two endpoints with a positive width, round ends and a color or gradient."
    "No useful value. Draws one segment." "(@ 4 8 40 22 2 #xffffff)")
   (polyline "Connect 2–512 coordinate pairs in one continuous stroke with round joins and ends."
    "No useful value. Draws an open stroke." "(@ '((0 8) (12 3) (24 12)) 2 #xffffff)")
   (stroke-path "Stroke 2–512 pairs. Defaults to round caps, round joins and an open path. Supply all three options together. Caps can also be butt or square. Joins can be bevel or limited miter. Closing needs three points."
    "No useful value. Draws the outline." "(@ '((4 4) (34 8) (12 22)) 3 #xffffff :butt :bevel #t)")
   (dash-pattern "Set visible and blank lengths in logical units (0.001 to 1000000). Optional phase advances into the repeating cycle and may be negative, up to 1000000 in magnitude."
    "A reusable dash pattern." "(@ 8 4 2)")
   (for-each-dash "Visit each continuous visible run of 2–65536 points with (draw run loop?). A closed path needs three points. A dash crossing the seam is emitted last. Limit of 65536 pattern transitions."
    "No useful value. The callback receives coordinate pairs and a boolean for full closure." "(@ points (%dash-pattern 8 4) #f (fn [run loop?] (save-path run loop?)))")
   (dashed-path "Stroke 2–512 pairs with a dash pattern. Phase continues around corners and across closure. Set cap, join and closed? together or use round caps and joins on an open path. Gradients restart per run."
    "No useful value. Draws the visible runs." "(@ points 2 #x2277cc (%dash-pattern 8 4) :butt :round #f)")
   (arc "Draw a circular stroke between absolute angles in radians. Positive sweeps go clockwise from the right. One turn closes the circle. Optional cap is round, butt or square."
    "No useful value. Equal angles draw nothing." "(@ 48 48 30 0 3.14 4 #xffffff)")
   (bezier "Draw a cubic stroke through four coordinate pairs in start, first control, second control and end order. Tessellation follows projected size."
    "No useful value. Draws a curve with round ends." "(@ '((0 20) (8 2) (30 40) (40 10)) 2 #xffffff)")
   (fill-path "Fill a simple polygon given 3–512 lists of x and y coordinates and an RGB color or gradient. Its outer boundary is antialiased except in copy mode."
    "No useful value. Draws a filled path." "(@ '((0 0) (32 16) (0 32)) #xffffff)")
   (asset-bytes "Read a packaged asset by its relative path." "A bytevector." "(@ \"art/cover.png\")")
   (make-bitmap "Copy a packed RGBA8 bytevector with four bytes per pixel. Use positive integer dimensions and at most 2,097,152 pixels."
    "A bitmap for drawing." "(@ 1 1 #vu8(255 128 0 255))")
   (render-to-bitmap (("width" "height" "draw") ("width" "height" "policy" "draw")) "On the render thread, call draw with no arguments on a transparent pixel canvas. Supply positive integer dimensions up to 2,097,152 pixels. Readback is synchronous. Use :strict (default) or :shadow-fallback for approximate shadows. Nested exports, glass, live backdrops and native child views are unavailable."
    "An immutable straight RGBA8 bitmap." "(@ 96 48 (fn [] (canvas/rectangle (canvas/viewport) #xfa8072)))")
   (bitmap-rgba "Copy an in-memory bitmap for export or a system media session. Editing the copy leaves the image unchanged."
    "A bytevector of packed RGBA8 pixels in row order." "(@ cover)")
   (bitmap? (("value")) "Test for an in-memory bitmap." "A boolean." "(@ cover)")
   (image "Stretch a packaged image or bitmap to fill a layout rectangle. Small whole-image PNG draws can reuse a filtered thumbnail. The first draw still decodes the source."
    "No useful value. Draws an image." "(@ \"art/cover.png\" box)")
   (retain-image! "Keep a packaged PNG at full resolution across frames. Defaults to 32 assets and 2,097,152 pixels per renderer. Repeated calls are idempotent." "True on success, false on failure." "(@ \"art/cover.png\")")
   (texture-budgets! "Set ordinary and retained RGBA8 byte limits (multiples of four up to 256 MiB), ordinary slots (1–512) and pins (0–32). Allow at least four ordinary bytes. Shrinking can evict ordinary textures."
    "True on success. A conflict with retained reservations returns false without changing either pool." "(@ 16777216 8388608 512 32)")
   (texture-usage "Read this renderer's ordinary and retained limits, slot counts, resident bytes and reserved bytes. Reservations survive renderer reset."
    "An association list, even when sampling is disabled." "(@)")
   (gpu-layer "Composite a package-owned GPU texture into a layout box on the primary canvas. Inherits the current transform, clip and opacity. Refresh handles after replacement or reset."
    "True on success, false for a stale handle, unavailable GPU or failed draw." "(@ handle box)")
   (screenshot "Request the next completed primary canvas including controls. PNG encoding runs on a worker. Cancel with async/cancel using the same key. At most 16 megapixels."
    "An effect delivering (worker key done png-bytes) or (worker key failed condition)." "(@ :preview)")
   (release-image! "Drop the PNG reservation for this renderer. Future draws use the normal cache." "True if reserved." "(@ \"art/cover.png\")")
   (sample-frames! "Reset the application frame sampler with room for 1 to 240 intervals. Zero disables it. Does not schedule frames." "Unspecified." "(@ 120)")
   (frame-statistics "Read application intervals, percentiles, canvas and package counters. Display FPS, missed deadlines and unavailable GPU timings are #f." "An association list, or #f when disabled." "(@)")
   (image-size "Read the original pixel dimensions of a packaged image or bitmap, even when drawn as a thumbnail." "Pixel bounds at the origin." "(@ \"art/cover.png\")")
   (image-region "Draw a source rectangle in image pixels into a destination rectangle. Supply an optional RGB tint."
    "No useful value. Draws the selected region." "(@ \"atlas.png\" source box #xffffff)")
   (fitted-image "Preserve aspect ratio. Use `:cover` to crop the center or `:contain` to show the entire image."
    "No useful value. Draws the fitted image." "(@ \"art/cover.png\" box :cover)")
   (masked-image "Apply a mask asset to the source image or bitmap. Use the mask's `:alpha` channel by default or choose `:luminance`."
    "No useful value. Draws the masked image." "(@ cover \"mask.png\" box :alpha)")
   (shader-image "Draw an image with a project shader such as shaders/swap.moi. Pack four floats in uniform declaration order. An unavailable shader draws the original image."
    "`:gpu` or `:fallback`." "(@ \"tiles.png\" box \"swap\" '(1 1 0.5 1))")
   (image-effect "Apply `:grayscale` or `:invert` to an image asset while drawing."
    "`:gpu` or `:cpu`." "(@ \"art/cover.png\" box :grayscale)")
   (svg "Render a packaged SVG into a rectangle with an optional RGB tint."
    "No useful value. Draws the SVG." "(@ \"icons/play.svg\" box #xffffff)")
   (animation-info "Inspect a GIF asset before playback."
    "Three values, pixel bounds, frame count and duration in seconds."
    "(let-values [[box frames duration] (@ \"art/pulse.gif\")]\n  (list frames duration))")
   (animated-image "Draw a GIF at a nonnegative elapsed time in seconds. By default playback loops. Pass `#f` to hold the last frame."
    "The zero-based index of the drawn frame." "(@ \"art/pulse.gif\" box elapsed #f)")
   (camera-preview "Draw the active camera preview in the given rectangle." "Whether a frame was drawn." "(@ area)")
   (label "Draw a string at x and y using a size, RGB color and optional asset path or theme/font-family. For the default font use `#f`. Weights include `:normal`, `:medium`, `:semibold` and `:bold`."
    "No useful value. Draws the text." "(@ 16 24 20 #xffffff \"Today\" #f :medium)")
   (fit-text "Fit one line to a width using the chosen path or theme/font-family and optional weight. Shorten it at a grapheme boundary and append an ellipsis if needed."
    "The fitted string, or an empty string if even the ellipsis would overflow." "(@ title 16 #f 180)")
   (shape-text "Shape a single line of 1–2048 characters on the render thread. Size is in logical units. Use a font asset, family or #f and an optional :normal, :medium, :semibold or :bold weight. Reshape when the target scale changes."
    "A reusable shaped line for draw-text-path. The source text is copied. A scoped font must still be active when drawing." "(@ \"سلام 42\" 24 #f :medium)")
   (shaped-text? "Check whether a value was prepared with canvas/shape-text."
    "A boolean. This does not check the current render scale or font lifetime." "(@ run)")
   (text-advance "Read the distance a shaped line occupies along its baseline, including trailing spaces and excluding texture padding."
    "A nonnegative number in logical units." "(@ run)")
   (text-bounds "Read the padded layout rectangle relative to the start of the baseline. Use measure-ink for the visible pixels."
    "A layout rectangle. Add its x and y to the baseline origin to place a matching label." "(@ run)")
   (text-clusters "Inspect a shaped line in logical order. Each (start end leading trailing) uses zero-based Scheme indices with an exclusive end. The last two values are visual x positions relative to the baseline origin. Right-to-left edges can decrease."
    "A fresh list. Native clusters can join multiple graphemes. Android 26–28 reports grapheme edges. These are not glyph IDs." "(@ (canvas/shape-text \"سلام\" 22))")
   (draw-text-path "Draw a shaped line along 2–512 ordered (x y) baseline points. Pass an RGB integer or a list of (align start|center|end), (offset distance) and (color rgb) pairs. Defaults are start, zero and white. Offset advances along the path. Fit the full advance, avoid repeated points, reversals and tight bends."
    "An unspecified value. Raises for invalid paths, a changed render scale or an expired font. Uses the entire line to preserve joining." "(@ run '((10 56) (140 32) (270 56)) '((align center) (color #x224466)))")
   (layout-text "Measure up to 65536 characters at a logical width and size. Optional font and weight match measure-text. Supply a list of (name value) pairs for wrap, max-lines, line-height, align or overflow. Recreate when width, face or display scale changes."
    "A reusable text layout. A scoped font must still be active when drawing." "(@ body 280 16 #f :normal '((wrap word) (max-lines 3)))")
   (text-lines "Inspect visible lines after wrapping and overflow. Blank lines are empty strings." "A list of strings." "(@ layout)")
   (text-height "Read the total height of the measured lines in logical units." "A number." "(@ layout)")
   (text-truncated? "Check whether the paragraph lost content to overflow or its line limit." "A boolean." "(@ layout)")
   (draw-text "Draw a measured paragraph from its top left, clipped to its layout box. Supply an RGB color and optional :ltr, :rtl or :auto for logical alignment." "An unspecified value." "(@ layout 12 20 #x182230)")
   (with-font "Open trusted TTF or OTF bytes up to 8 MiB for a synchronous callback. The scoped face becomes the canvas default and expires when the callback exits."
    "The callback result." "(@ bytes (fn [face] (canvas/measure-text 20 title face)))")
   (measure-ink "Rasterize a shaped label with the optional font and weight. Offsets are relative to the label origin. Use measure-text for line layout."
    "A tight layout rectangle covering nontransparent pixels. Blank text has no ink." "(@ 20 title #f :medium)")
   (fit-text-size "Search integer sizes from minimum through maximum (1–1024) for a whole label that fits a layout rectangle. Optional font and weight follow measure-text."
    "An integer size or #f when no size fits." "(@ title box 12 28)")
   (measure-text "Measure a string with the size, optional font path or theme/font-family and weight you will use to draw it."
    "A layout rectangle at the origin." "(@ 20 \"Today\" #f :medium)")))
