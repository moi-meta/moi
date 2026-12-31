(library (moi canvas)
  (export responsive! window-size! viewport safe-area insets display-scale backend accelerated? texture-limit
          with translate rotate scale opacity clip clip-rounded clip-circle composite region
          backdrop backdrop-layer backdrop-blur glass shadow
          rectangle rounded-rect linear-gradient radial-gradient sweep-gradient fill-path
          line polyline stroke-path arc bezier
          dash-pattern for-each-dash dashed-path
          asset-bytes make-bitmap bitmap? bitmap-rgba image image-size image-region fitted-image masked-image shader-image image-effect svg animation-info animated-image camera-preview
          retain-image! release-image! texture-budgets! texture-usage gpu-layer
          sample-frames! frame-statistics render-to-bitmap target-supports? screenshot
          label measure-text fit-text measure-ink fit-text-size with-font
          shape-text shaped-text? text-advance text-bounds text-clusters draw-text-path
          layout-text text-lines text-height text-truncated? draw-text)
  (import (chezscheme) (prefix (moi private fonts) f:) (prefix (moi private insets) edge:) (moi private paint-state) (only (moi private instrument) project-clip mark-region note-paint) (prefix (moi layout) l:)
          (prefix (moi private dashes) d:)
          (prefix (moi private capture) capture:)
          (only (moi text) grapheme-breaks text-direction) (only (moi storage) preferences-directory)
          (only (moi private control-metrics) measure-width) (prefix (moi private paragraph) p:))

  (define enable (foreign-procedure "moi_responsive" () int))
  (define resize-window (foreign-procedure "moi_window_size" (int int) int))
  (define (window-size! width height)
    (unless (for-all (lambda (n) (and (fixnum? n) (<= 1 n 16384))) (list width height))
      (error 'window-size! "expected positive logical dimensions up to 16384"))
    (not (zero? (resize-window width height))))
  (define metrics (foreign-procedure "moi_viewport" (u8*) void))
  (define backend (foreign-procedure "moi_backend" () string))
  (define texture-limit (foreign-procedure "moi_texture_limit" () int))
  (define (accelerated?) (not (string=? (backend) "software")))
  (define (responsive!)
    (when (zero? (enable)) (error 'responsive! "cannot enable responsive canvas")))
  (define (snapshot)
    (let ([data (make-bytevector 28)])
      (metrics data)
      (lambda (n) (bytevector-ieee-single-native-ref data (* n 4)))))
  (define (viewport)
    (let ([m (snapshot)]) (l:bounds 0 0 (m 0) (m 1))))
  (define (safe-area)
    (let ([m (snapshot)]) (l:bounds (m 3) (m 4) (m 5) (m 6))))
  (define-record-type edges (fields left top right bottom supported?))
  (define read-insets (foreign-procedure "moi_insets" (int u8*) int))
  (define (insets category)
    (define kind
      (case category
        [(system-bars) 0] [(cutout) 1] [(gestures) 2] [(keyboard) 3]
        [else (error 'insets "expected system-bars, cutout, gestures or keyboard" category)]))
    (define data (make-bytevector 16))
    (define (value i) (bytevector-ieee-single-native-ref data (* i 4)))
    (edge:observe!)
    (let ([supported? (positive? (read-insets kind data))])
      (make-edges (value 0) (value 1) (value 2) (value 3) supported?)))
  (define (display-scale) ((snapshot) 2))

  (define render-error (foreign-procedure "moi_render_error" () string))
  (define draw-round (foreign-procedure "moi_round" (u8* u8* int int int u8*) int))
  (define draw-path (foreign-procedure "moi_path" (u8* u8* int int int int u8*) int))
  (define draw-stroke (foreign-procedure "moi_stroke" (u8* u8* int int int int u8*) int))

  (define (check who ok)
    (when (zero? ok) (error who (render-error))))
  (define (coordinate x)
    (unless (and (real? x) (<= -1000000 x 1000000))
      (error 'canvas "expected finite canvas coordinate" x))
    (inexact x))
  (define (pack xs)
    (let ([data (make-bytevector (* 8 (length xs)))])
      (do ([xs xs (cdr xs)] [i 0 (+ i 8)]) ((null? xs) data)
        (bytevector-ieee-double-native-set! data i (coordinate (car xs))))))
  ;; The standalone compiler erases the entire marker, including its inputs.
  (define-syntax region
    (lambda (form)
      (syntax-case form ()
        [(_ key bounds body more ...)
         (mark-region form #'(key bounds (matrix) (scissor) (alpha)) #'(let () body more ...))])))
  (define export-policy (make-parameter #f))
  (define (composite mode thunk)
    (when (and (export-policy) (not (eq? mode 'over)))
      (error 'composite "only source-over preserves export alpha"))
    (let ([v (case mode [(over) 0] [(add) 1] [(multiply) 2] [(copy) 3]
               [else (error 'composite "expected over, add, multiply or copy" mode)])])
      (parameterize ([blend v]) (thunk))))
  (define (pack-state)
    (note-paint (alpha))
    ;; Keep the 96-byte header on the ordinary path. Captures compare
    ;; these snapshots by value, including any frozen clip transforms.
    (let* ([clips (shape-clips)] [size (if clips (bytevector-length clips) 0)]
           [data (make-bytevector (+ 96 size))])
      (define (put i x)
        (bytevector-ieee-double-native-set! data i (coordinate x)))
      (do ([xs (matrix) (cdr xs)] [i 0 (+ i 8)]) ((null? xs))
        (put i (car xs)))
      (put 48 (alpha))
      (do ([xs (scissor) (cdr xs)] [i 56 (+ i 8)]) ((null? xs))
        (put i (car xs)))
      (bytevector-u32-native-set! data 88 (blend))
      (bytevector-u32-native-set! data 92 (div size 88))
      (when clips (bytevector-copy! clips 0 data 96 size))
      data))
  (define (transform a b c d x y thunk)
    (apply (lambda (aa bb cc dd xx yy)
             (parameterize ([matrix (list (+ (* aa a) (* cc b)) (+ (* bb a) (* dd b))
                                          (+ (* aa c) (* cc d)) (+ (* bb c) (* dd d))
                                          (+ xx (* aa x) (* cc y)) (+ yy (* bb x) (* dd y)))])
               (thunk)))
           (matrix)))
  (define (translate x y thunk) (transform 1 0 0 1 x y thunk))
  (define (scale x y thunk) (transform x 0 0 y 0 0 thunk))
  (define (rotate angle thunk)
    (let ([s (sin angle)] [c (cos angle)]) (transform c s (- s) c 0 0 thunk)))
  (define (opacity value thunk)
    (unless (<= 0 value 1) (error 'opacity "expected a value from 0 to 1" value))
    (parameterize ([alpha (* value (alpha))]) (thunk)))
  (define (clip bounds thunk)
    (define project (panel-projection))
    (define box (project-clip (if project (project bounds) bounds)))
    (apply (lambda (left top right bottom)
             (define (limit x bound) (max 0 (if (< bound 0) x (min x bound))))
             (parameterize ([scissor
                             (list (max left (l:x box)) (max top (l:y box))
                                   (limit (+ (l:x box) (l:width box)) right)
                                   (limit (+ (l:y box) (l:height box)) bottom))])
               (thunk)))
           (scissor)))

  ;; Unlike the canvas-space rectangular scissor, these shapes are
  ;; specified in local units. Freeze the matrix when entering the scope.
  (define (shape-clip who x y w h radius thunk)
    (let* ([outer (shape-clips)] [size (if outer (bytevector-length outer) 0)])
      (when (>= size (* 8 88)) (error who "at most eight shape clips"))
      (when (or (< w 0) (< h 0) (< radius 0)) (error who "negative size or radius"))
      (let ([data (make-bytevector (+ size 88))])
        (when outer (bytevector-copy! outer 0 data 0 size))
        (bytevector-copy! (pack (append (matrix) (list x y w h radius))) 0 data size 88)
        (parameterize ([shape-clips data]) (thunk)))))
  (define (clip-rounded bounds radius thunk)
    (shape-clip 'clip-rounded (l:x bounds) (l:y bounds) (l:width bounds) (l:height bounds) radius thunk))
  (define (clip-circle cx cy radius thunk)
    (shape-clip 'clip-circle (- cx radius) (- cy radius) (* 2 radius) (* 2 radius) radius thunk))

  ;; The names inside a scope are keywords, even under a prefixed import.
  ;; Resolve them here so a local variable called scale cannot capture one.
  (define-syntax with
    (lambda (form)
      (syntax-case form ()
        [(_ () body more ...) #'(let () body more ...)]
        [(_ ([op arg ...] rest ...) body more ...)
         (identifier? #'op)
         (let ([name (syntax->datum #'op)] [n (length (syntax->list #'(arg ...)))])
           (define (scope proc arity)
             (unless (= n arity)
               (syntax-violation 'with "wrong number of canvas arguments" form #'op))
             (with-syntax ([proc proc])
               #'(proc arg ... (lambda () (with (rest ...) body more ...)))))
           (case name
             [(translate) (scope #'translate 2)]
             [(rotate) (scope #'rotate 1)]
             [(scale) (scope #'scale 2)]
             [(opacity) (scope #'opacity 1)]
             [(clip) (scope #'clip 1)]
             [(clip-rounded) (scope #'clip-rounded 2)]
             [(clip-circle) (scope #'clip-circle 3)]
             [(composite) (scope #'composite 1)]
             [else (syntax-violation 'with "unknown canvas scope" form #'op)]))])))

  (define-record-type gradient (fields axis start end data))
  (define (rgb color)
    (unless (and (fixnum? color) (<= 0 color #xffffff))
      (error 'canvas "expected an RGB color" color))
    color)
  ;; The original two-color gradient stays on the vertex-only path.
  ;; For a ramp, pack its definition once and reuse it across frames.
  (define (ramp shape x y amount stops)
    (define (unit? x) (and (real? x) (<= 0 x 1)))
    (define (entry stop)
      (unless (and (list? stop) (<= 2 (length stop) 3)
                   (unit? (car stop)) (or (= (length stop) 2) (unit? (caddr stop))))
        (error 'gradient "expected (offset rgb [alpha]) in the unit interval" stop))
      (let ([c (rgb (cadr stop))])
        (list (car stop) (bitwise-bit-field c 16 24) (bitwise-bit-field c 8 16)
              (bitwise-bit-field c 0 8) (* 255 (if (= (length stop) 2) 1 (caddr stop))))))
    (unless (and (list? stops) (<= 2 (length stops) 16))
      (error 'gradient "expected two to sixteen stops"))
    (let ([values (map entry stops)])
      (unless (apply < (map (lambda (item) (inexact (car item))) values))
        (error 'gradient "stop offsets must increase"))
      (make-gradient (length stops) 0 0
        (pack (append (list shape x y amount) (apply append values))))))
  (define linear-gradient
    (case-lambda
      [(direction start end)
       (make-gradient (case direction
                        [(vertical) 0] [(horizontal) 1]
                        [else (error 'linear-gradient "expected vertical or horizontal" direction)])
                      (rgb start) (rgb end) #vu8())]
      [(angle stops)
       (ramp 0 0 0 (case angle [(horizontal) 0] [(vertical) (acos 0)] [else angle]) stops)]))
  (define (radial-gradient x y radius stops)
    (unless (and (real? radius) (> (inexact radius) 0))
      (error 'radial-gradient "expected a positive radius"))
    (ramp 1 x y radius stops))
  (define (sweep-gradient x y start stops) (ramp 2 x y start stops))
  (define (paint-with paint draw)
    (if (gradient? paint)
        (draw (gradient-start paint) (gradient-end paint) (gradient-axis paint) (gradient-data paint))
        (draw (rgb paint) paint 0 #vu8())))
  (define (rectangle box paint) (rounded-rect box 0 paint))
  (define (rounded-rect box radius paint)
    (when (< radius 0) (error 'rounded-rect "negative radius" radius))
    (let ([data (pack (list (l:x box) (l:y box) (l:width box) (l:height box) radius))])
      (paint-with paint
        (lambda (a b axis stops) (check 'rounded-rect (draw-round (pack-state) data a b axis stops))))))
  (define (fill-path points paint)
    (unless (and (list? points) (<= 3 (length points) 512)
                 (for-all (lambda (p) (and (list? p) (= 2 (length p)))) points))
      (error 'fill-path "expected 3 to 512 coordinate pairs"))
    (let ([data (pack (apply append points))])
      (paint-with paint
        (lambda (a b axis stops)
          (check 'fill-path (draw-path (pack-state) data (length points) a b axis stops))))))
  (define (stroke who kind data count width paint cap join closed?)
    (unless (and (real? width) (> width 0) (boolean? closed?))
      (error who "expected positive width and boolean closure" width closed?))
    (let* ([c (case cap [(round) 0] [(butt) 1] [(square) 2]
                [else (error who "expected round, butt or square cap" cap)])]
           [j (case join [(round) 0] [(bevel) 1] [(miter) 2]
                [else (error who "expected round, bevel or miter join" join)])]
           [buffer (pack (append (list kind width c j (if closed? 1 0)) data))])
      (paint-with paint
        (lambda (a b axis stops)
          (check who (draw-stroke (pack-state) buffer count a b axis stops))))))
  (define (stroke-points who points low high)
    (unless (and (list? points) (<= low (length points) high)
                 (for-all (lambda (p) (and (list? p) (= 2 (length p)))) points))
      (error who "expected coordinate pairs" points))
    (apply append points))
  (define (line x1 y1 x2 y2 width paint)
    (stroke 'line 0 (list x1 y1 x2 y2) 2 width paint 'round 'round #f))
  (define stroke-path
    (case-lambda
      [(points width paint) (stroke-path points width paint 'round 'round #f)]
      [(points width paint cap join closed?)
       (stroke 'stroke-path 0 (stroke-points 'stroke-path points (if closed? 3 2) 512)
               (length points) width paint cap join closed?)]))
  (define (polyline points width paint) (stroke-path points width paint))
  (define dash-pattern
    (case-lambda
      [(dash gap) (d:dash-pattern dash gap)]
      [(dash gap phase) (d:dash-pattern dash gap phase)]))
  (define (for-each-dash points pattern closed? draw)
    (d:for-each-dash points pattern closed? draw))
  (define dashed-path
    (case-lambda
      [(points width paint pattern) (dashed-path points width paint pattern 'round 'round #f)]
      [(points width paint pattern cap join closed?)
       (unless (and (list? points) (<= (length points) 512)
                    (real? width) (< 0 width) (<= width 1000000)
                    (memq cap '(round butt square)) (memq join '(round bevel miter)))
         (error 'dashed-path "expected up to 512 points and a valid stroke width, cap and join"))
       (unless (gradient? paint) (rgb paint))
       (for-each-dash points pattern closed?
         (lambda (run loop?)
           ;; A dash spanning the seam can contain every original corner
           ;; plus its two interpolated ends. Keep both caps and all joins.
           (stroke 'dashed-path 0 (apply append run) (length run) width paint cap join loop?)))]))
  (define arc
    (case-lambda
      [(cx cy radius start end width paint) (arc cx cy radius start end width paint 'round)]
      [(cx cy radius start end width paint cap)
       (unless (and (real? radius) (> radius 0)) (error 'arc "expected positive radius" radius))
       (stroke 'arc 1 (list cx cy radius start end) 5 width paint cap 'miter #f)]))
  (define (bezier points width paint)
    (stroke 'bezier 2 (stroke-points 'bezier points 4 4) 4 width paint 'round 'round #f))

  (define load-file (foreign-procedure "moi_asset" (string u8* int) int))
  (define png-size (foreign-procedure "moi_image_size" (string u8*) int))
  (define draw-image (foreign-procedure "moi_image" (u8* string u8*) int))
  (define (asset-name path)
    (unless (and (string? path) (positive? (string-length path))
                 (let loop ([i 0] [first? #t])
                   (if (= i (string-length path)) (not first?)
                       (let ([ch (string-ref path i)])
                         (and (not (memv ch '(#\\ #\: #\nul)))
                              (not (and first? (memv ch '(#\. #\/))))
                              (loop (+ i 1) (char=? ch #\/)))))))
      (error 'canvas "expected relative asset name with / separators" path))
    path)
  (define (asset-bytes path)
    (let ([n (load-file (asset-name path) #vu8() -1)])
      (when (< n 0) (error 'asset-bytes (render-error) path))
      (let ([data (make-bytevector n)])
        (unless (or (zero? n) (= n (load-file path data n)))
          (error 'asset-bytes (render-error) path))
        data)))
  (define (measure who get-size)
    (let ([data (make-bytevector 16)])
      (check who (get-size data))
      (l:bounds 0 0 (bytevector-ieee-double-native-ref data 0)
                    (bytevector-ieee-double-native-ref data 8))))
  (define-record-type (bitmap new-bitmap bitmap?)
    (fields key width height pixels))
  (define (make-bitmap width height rgba)
    (unless (and (fixnum? width) (positive? width) (fixnum? height) (positive? height)
                 (<= (* width height) 2097152) (bytevector? rgba)
                 (= (* 4 width height) (bytevector-length rgba)))
      (error 'make-bitmap "expected up to two megapixels of packed RGBA8"))
    (new-bitmap (string-append ":bitmap:" (gensym->unique-string (gensym)))
                width height (bytevector-copy rgba)))
  (define (bitmap-rgba bitmap)
    (bytevector-copy (bitmap-pixels bitmap)))
  (define upload (foreign-procedure "moi_bitmap" (string u8* int int string int) int))
  (define (image-key path mask luma)
    (if (bitmap? path)
        (let ([key (if mask (format "~a:~a:~a" (bitmap-key path) luma mask) (bitmap-key path))])
          (check 'image (upload key (bitmap-pixels path) (bitmap-width path) (bitmap-height path)
                                (or mask "") luma))
          key)
        (asset-name path)))
  (define retention (foreign-procedure "moi_retain_image" (string int) int))
  (define (retain-image! path) (positive? (retention (asset-name path) 1)))
  (define (release-image! path) (positive? (retention (asset-name path) 0)))
  (define (texture-budgets! ordinary retained slots pins)
    (unless (and (for-all fixnum? (list ordinary retained slots pins))
                 (<= 4 ordinary 268435456) (<= 0 retained 268435456)
                 (zero? (modulo ordinary 4)) (zero? (modulo retained 4))
                 (<= 1 slots 512) (<= 0 pins 32))
      (error 'texture-budgets! "expected RGBA8 byte limits up to 256 MiB, 1..512 slots and 0..32 pins"))
    (positive? ((foreign-procedure "moi_texture_budgets" (int int int int) int)
                ordinary retained slots pins)))
  (define (texture-usage)
    (let ([data (make-bytevector 36)])
      ((foreign-procedure "moi_texture_usage" (u8*) void) data)
      (map (lambda (k i) (cons k (bytevector-u32-native-ref data (* i 4))))
           '(ordinary-limit ordinary-slots ordinary-bytes ordinary-count
             retained-limit retained-slots retained-bytes retained-count reserved-bytes)
           (iota 9))))
  (define (gpu-layer handle box)
    (unless (and (integer? handle) (exact? handle) (<= 0 handle #xffffffffffffffff))
      (error 'gpu-layer "expected an unsigned 64-bit layer handle" handle))
    (positive? ((foreign-procedure "moi_gpu_layer" (unsigned-64 u8* u8*) int)
                handle (pack-state) (pack-box box))))
  (define (screenshot key) (capture:screenshot key))
  (define (sample-frames! capacity)
    (unless (and (fixnum? capacity) (<= 0 capacity 240))
      (error 'sample-frames! "expected 0 to 240 intervals" capacity))
    ((foreign-procedure "moi_frame_sampling" (unsigned) void) capacity))
  (define (frame-statistics)
    (define data (make-bytevector (* 8 254)))
    (define count ((foreign-procedure "moi_frame_stats" (u8*) int) data))
    (define (read-at i) (bytevector-u64-native-ref data (* 8 i)))
    (and (>= count 0)
         (let* ([intervals (map (lambda (i) (/ (read-at (+ 14 i)) 1e6)) (iota count))]
                [total (apply + intervals)] [ordered (sort < intervals)])
           (define (percentile p)
             (and (positive? count) (list-ref ordered (- (ceiling (* p count)) 1))))
           `((renderer . ,(backend)) (intervals-ms . ,intervals)
             (app-fps . ,(and (positive? total) (/ (* 1000 count) total)))
             (p50-ms . ,(percentile 1/2)) (p95-ms . ,(percentile 95/100))
             (p99-ms . ,(percentile 99/100)) (presentation-fps . #f) (missed-deadlines . #f)
             (uploads . ,(read-at 0)) (evictions . ,(read-at 1))
             (texture-bytes . ,(read-at 2)) (retained-bytes . ,(read-at 3))
             (canvas (draw-calls . ,(read-at 4)) (instances . ,(read-at 4))
                     (upload-bytes . ,(read-at 5)) (resources . ,(read-at 6))
                     (resident-bytes . ,(read-at 2)) (gpu-ms . #f))
             (package (draw-calls . ,(read-at 7)) (instances . ,(read-at 8))
                      (upload-bytes . ,(read-at 9)) (resources . ,(read-at 10))
                      (resident-bytes . ,(read-at 11)) (gpu-samples . ,(read-at 12))
                      (gpu-ms . ,(and (positive? (read-at 12)) (/ (read-at 13) 1e6))))))))
  (define (image-size path)
    (if (bitmap? path) (l:bounds 0 0 (bitmap-width path) (bitmap-height path))
        (measure 'image-size (lambda (out) (png-size (asset-name path) out)))))
  (define (image path box)
    (check 'image (draw-image (pack-state) (image-key path #f 0)
                              (pack (list (l:x box) (l:y box) (l:width box) (l:height box))))))
  (define start-layer (foreign-procedure "moi_backdrop_begin" (int unsigned-64) int))
  (define end-layer (foreign-procedure "moi_backdrop_end" () int))
  (define reuse-layer (foreign-procedure "moi_backdrop_reuse" (unsigned-64) int))
  (define panel (foreign-procedure "moi_panel" (u8* u8* int) int))
  (define capturing? (make-parameter #f))
  (define raster-begin (foreign-procedure "moi_raster_begin" (int int) int))
  (define raster-read (foreign-procedure "moi_raster_read" (u8* int) int))
  (define raster-end (foreign-procedure "moi_raster_end" () int))
  ;; Report legal operations, including their documented fallbacks. Backend
  ;; selection alone cannot tell a live window from its readback texture.
  (define (target-supports? feature)
    (case feature
      [(shadow) (not (eq? (export-policy) 'strict))]
      [(backdrop backdrop-layer) (not (capturing?))]
      [(glass backdrop-blur render-to-bitmap add multiply copy) (not (export-policy))]
      [(over) #t]
      [else #f]))
  (define render-to-bitmap
    (case-lambda
      [(width height draw) (render-to-bitmap width height 'strict draw)]
      [(width height policy draw)
       (unless (memq policy '(strict shadow-fallback))
         (error 'render-to-bitmap "expected strict or shadow-fallback" policy))
       (render-bitmap width height policy draw)]))
  (define (render-bitmap width height policy draw)
    (unless (and (fixnum? width) (positive? width) (fixnum? height) (positive? height)
                 (<= (* width height) 2097152) (procedure? draw))
      (error 'render-to-bitmap "expected positive dimensions up to two megapixels and a drawing procedure"))
    (when (export-policy) (error 'render-to-bitmap "cannot nest bitmap exports"))
    (parameterize ([capturing? #t] [export-policy policy])
      (dynamic-wind
        (lambda () (check 'render-to-bitmap (raster-begin width height)))
        (lambda ()
          (with-fresh-paint draw)
          (let ([pixels (make-bytevector (* width height 4))])
            (check 'render-to-bitmap (raster-read pixels (bytevector-length pixels)))
            (new-bitmap (string-append ":bitmap:" (gensym->unique-string (gensym))) width height pixels)))
        (lambda () (check 'render-to-bitmap (raster-end))))))
  (define capture-id 0)
  (define last-layer #f)
  (define last-overlay #f)
  (define start-overlay (foreign-procedure "moi_overlay_begin" (int int) int))
  (define end-overlay (foreign-procedure "moi_overlay_end" (int) int))
  (define backdrop-layer
    (case-lambda
      [(key draw) (backdrop-layer key 'draw draw)]
      [(key mode draw)
       (unless (memq mode '(draw prepare)) (error 'backdrop-layer "expected draw or prepare" mode))
       (paint-overlay key (if (eq? mode 'draw) 1 0) draw)]))
  (define (paint-overlay key show draw)
    (when (capturing?) (error 'backdrop-layer "cannot nest captures"))
    (unless (procedure? draw) (error 'backdrop-layer "expected a drawing procedure"))
    (let ([stamp (and key last-layer (zero? (blend)) (list key (pack-state)))] [mode 1])
      (parameterize ([capturing? #t])
        (dynamic-wind
          (lambda ()
            (when stamp
              (set! mode (start-overlay (if (equal? stamp last-overlay) 1 0) show))
              (check 'backdrop-layer mode)
              (set! last-overlay #f)))
          (lambda () (when (or (= mode 2) (and (= mode 1) (= show 1))) (draw)))
          (lambda () (when (= mode 2) (check 'backdrop-layer (end-overlay show))))))
      (if (= mode 1) 'fallback (begin (set! last-overlay stamp) 'gpu))))
  (define backdrop
    (case-lambda
      [(color thunk) (backdrop color #f thunk)]
      [(color key thunk)
       (when (capturing?) (error 'backdrop "cannot nest backdrop captures"))
       (unless (procedure? thunk) (error 'backdrop "expected a drawing procedure"))
       (let ([stamp (and key (list key (rgb color) (pack-state)))])
         (let ([mode (if (and stamp (equal? stamp last-layer)) (reuse-layer capture-id) 0)])
           (case mode
             [(2) 'gpu]
             [(3) 'fallback] ; ordinary target, no blur shader
             [else (capture-layer color stamp thunk)])))]))
  (define (capture-layer color stamp thunk)
    (let ([result 0])
      (parameterize ([capturing? #t])
        (dynamic-wind
          (lambda ()
            (set! last-layer #f)
            (set! last-overlay #f)
            (set! capture-id (+ 1 capture-id))
            (set! result (start-layer (rgb color) (if stamp capture-id 0)))
            (check 'backdrop result))
          thunk
          (lambda () (check 'backdrop (end-layer)))))
      (when (> result 1) (set! last-layer stamp))
      (if (= result 2) 'gpu 'fallback)))
  (define (draw-panel who b corner blur color)
    (unless (target-supports? who) (error who "window backdrop unavailable during export"))
    (unless (and (>= corner 0) (< 0 (abs blur) 1000001))
      (error who "expected a nonnegative corner radius and a positive blur"))
    (let ([v (if (export-policy)
                 (begin (rgb color) 1) ; shadow only, reuse the software path below
                 (panel (pack-state)
                        (pack (list (l:x b) (l:y b) (l:width b) (l:height b) corner blur))
                        (rgb color)))])
      (check who v)
      (if (= v 2) 'gpu 'fallback)))
  (define (backdrop-blur b corner blur)
    (unless (> blur 0) (error 'backdrop-blur "expected a positive blur"))
    (draw-panel 'backdrop-blur b corner blur #xffffff))
  (define (glass b corner blur color amount)
    (unless (<= 0 amount 1) (error 'glass "expected opacity from 0 to 1"))
    (rgb color)
    (let ([result (backdrop-blur b corner blur)])
      (opacity (if (eq? result 'gpu) amount 1)
        (lambda () (rounded-rect b corner color)))
      result))
  (define (shadow b corner blur color)
    (unless (> blur 0) (error 'shadow "expected a positive blur"))
    (let ([result (draw-panel 'shadow b corner (- blur) color)])
      (when (eq? result 'fallback)
        (for-each
          (lambda (k weight)
            (let* ([pad (* blur k)]
                   [box (l:bounds (- (l:x b) pad) (- (l:y b) pad)
                                  (+ (l:width b) (* pad 2)) (+ (l:height b) (* pad 2)))])
              (opacity weight (lambda () (rounded-rect box (+ corner pad) color)))))
          '(.8 .55 .3 0) '(.06 .12 .18 .27)))
      result))
  (define draw-shader
    (foreign-procedure "moi_shader_image" (u8* string u8* string u8*) int))
  (define (shader-image path box shader uniforms)
    (unless (and (list? uniforms) (= 4 (length uniforms)))
      (error 'shader-image "expected four uniform values"))
    (let ([result (draw-shader (pack-state) (asset-name path) (pack-box box)
                               (asset-name shader) (pack uniforms))])
      (check 'shader-image result)
      (if (= result 2) 'gpu 'fallback)))
  (define render-svg (foreign-procedure "moi_svg" (u8* string u8* int) int))
  (define render-gif (foreign-procedure "moi_gif" (u8* string u8* double int u8*) int))
  (define (pack-box box) (pack (list (l:x box) (l:y box) (l:width box) (l:height box))))
  (define draw-region (foreign-procedure "moi_region" (u8* string u8* u8* int) int))
  (define draw-masked (foreign-procedure "moi_masked" (u8* string string u8* int) int))
  (define image-region
    (case-lambda
      [(path source box) (image-region path source box #xffffff)]
      [(path source box tint)
       (check 'image-region
         (draw-region (pack-state) (image-key path #f 0) (pack-box source) (pack-box box) (rgb tint)))]))
  (define (fitted-image path box fit)
    (unless (memq fit '(cover contain)) (error 'fitted-image "expected cover or contain" fit))
    (let* ([orig (image-size path)] [w (l:width orig)] [h (l:height orig)]
           [dw (l:width box)] [dh (l:height box)]
           [ratio ((if (eq? fit 'cover) max min) (/ dw w) (/ dh h))])
      (when (and (positive? dw) (positive? dh))
        (let ([sw (min w (/ dw ratio))] [sh (min h (/ dh ratio))])
          (image-region path (l:bounds (/ (- w sw) 2) (/ (- h sh) 2) sw sh)
            (l:bounds (+ (l:x box) (/ (- dw (* sw ratio)) 2))
                      (+ (l:y box) (/ (- dh (* sh ratio)) 2)) (* sw ratio) (* sh ratio)))))))
  (define masked-image
    (case-lambda
      [(path mask box) (masked-image path mask box 'alpha)]
      [(path mask box channel)
       (let ([mode (case channel [(alpha) 0] [(luminance) 1]
                     [else (error 'masked-image "expected alpha or luminance" channel)])])
         (check 'masked-image
           (if (bitmap? path)
               (draw-image (pack-state) (image-key path (asset-name mask) mode) (pack-box box))
               (draw-masked (pack-state) (asset-name path) (asset-name mask) (pack-box box) mode))))]))
  (define svg
    (case-lambda
      [(path box) (svg path box #xffffff)]
      [(path box tint)
       (check 'svg (render-svg (pack-state) (asset-name path) (pack-box box) (rgb tint)))]))
  (define (animation-info path)
    (let ([info (make-bytevector 32)])
      (define (get i) (bytevector-ieee-double-native-ref info i))
      (check 'animation-info (render-gif #vu8() (asset-name path) #vu8() 0.0 -1 info))
      (values (l:bounds 0 0 (get 0) (get 8)) (exact (get 16)) (get 24))))
  (define animated-image
    (case-lambda
      [(path box seconds) (animated-image path box seconds #t)]
      [(path box seconds loop?)
       (unless (and (boolean? loop?) (real? seconds) (>= seconds 0)
                    (finite? (* 1000.0 seconds)))
         (error 'animated-image "expected nonnegative elapsed seconds and a loop flag"))
       (let ([n (render-gif (pack-state) (asset-name path) (pack-box box)
                            (inexact seconds) (if loop? 1 0) #vu8())])
         (check 'animated-image n)
         (- n 1))]))
  (define draw-camera
    (and (foreign-entry? "moi_camera_preview")
         (foreign-procedure "moi_camera_preview" (u8* u8*) int)))
  (define (camera-preview box)
    (and draw-camera
         (positive? (draw-camera (pack-state)
                       (pack (list (l:x box) (l:y box) (l:width box) (l:height box)))))))
  (define filter-image (foreign-procedure "moi_image_effect" (u8* string u8* int) int))
  (define (image-effect path box effect)
    (let ([result (filter-image (pack-state) (asset-name path)
                    (pack (list (l:x box) (l:y box) (l:width box) (l:height box)))
                    (case effect
                      [(grayscale) 0] [(invert) 1]
                      [else (error 'image-effect "expected grayscale or invert" effect)]))])
      (check 'image-effect result)
      (if (= result 2) 'gpu 'cpu)))

  (define text-size (foreign-procedure "moi_measure" (string string double int u8*) int))
  (define draw-label
    (foreign-procedure "moi_label" (u8* string string double double double int int) int))
  (define (font-weight weight)
    (case weight
      [(normal) 400] [(medium) 500] [(semibold) 600] [(bold) 700]
      [else (error 'canvas "expected normal, medium, semibold or bold" weight)]))
  (define-record-type scoped-font (fields name))
  (define current-faces (make-parameter '()))
  (define (face font weight)
    (let ([source (or font (frame-font))])
      (cond
        [(f:family? source)
         (let ([entry (f:resolve source weight)]) (values (car entry) (cdr entry)))]
        [(scoped-font? source)
         (unless (memq source (current-faces)) (error 'canvas "expired font"))
         (values (scoped-font-name source) (font-weight weight))]
        [else (values (if source (asset-name source) "") (font-weight weight))])))
  (define (label-size size text)
    (unless (and (real? size) (< 0 size 1025)
                 (string? text) (<= (string-length text) 8192)
                 (let scan ([i (- (string-length text) 1)])
                   (or (< i 0) (and (not (char=? #\nul (string-ref text i))) (scan (- i 1))))))
      (error 'canvas "invalid label size or text" size))
    (inexact size))
  (define measure-text
    (case-lambda
      [(size text) (measure-text size text #f)]
      [(size text font) (measure-text size text font 'normal)]
      [(size text font weight)
       (let-values ([(name numeric) (face font weight)])
         (measure 'measure-text
           (lambda (out) (text-size text name (label-size size text) numeric out))))]))
  ;; Check the sfnt directory before handing a trusted face to the system
  ;; shaper. Font collections, WOFF and truncated tables are unsupported.
  (define (font-directory? data)
    (define (word i) (bytevector-u32-ref data i (endianness big)))
    (and (bytevector? data) (<= 12 (bytevector-length data) 8388608)
         (memv (word 0) '(#x10000 #x4f54544f))
         (let* ([n (bytevector-u16-ref data 4 (endianness big))] [end (+ 12 (* 16 n))])
           (and (<= 1 n 256) (<= end (bytevector-length data))
                (let loop ([i 12] [tags '()])
                  (if (= i end)
                      (for-all (lambda (k) (memv k tags)) '(#x68656164 #x636d6170 #x6e616d65 #x6d617870))
                      (let ([tag (word i)] [offset (word (+ i 8))] [length (word (+ i 12))])
                        (and (not (memv tag tags)) (>= offset end)
                             (<= (+ offset length) (bytevector-length data))
                             (loop (+ i 16) (cons tag tags))))))))))
  (define clear-faces (foreign-procedure "moi_clear_faces" () void))
  (define (with-font bytes proc)
    (unless (and (font-directory? bytes) (procedure? proc))
      (error 'with-font "expected a trusted TTF or OTF up to 8 MiB and a callback"))
    (let* ([path (format "~aface-~a-~a.ttf" (preferences-directory "scoped-fonts")
                         (get-process-id) (gensym->unique-string (gensym)))]
           [font (make-scoped-font (string-append ":" path))])
      (dynamic-wind
        (lambda ()
          (let ([port (open-file-output-port path)])
            (guard (e [else (delete-file path) (raise e)])
              (call-with-port port (lambda (p) (put-bytevector p bytes))))))
        (lambda ()
          (parameterize ([current-faces (cons font (current-faces))] [frame-font font])
            (measure-text 12 "M" font)
            (proc font)))
        (lambda () (clear-faces) (delete-file path)))))
  (define ink-size (foreign-procedure "moi_ink" (string string double int u8*) int))
  (define measure-ink
    (case-lambda
      [(size text) (measure-ink size text #f)]
      [(size text font) (measure-ink size text font 'normal)]
      [(size text font weight)
       (define data (make-bytevector 32))
       (define (get offset) (bytevector-ieee-double-native-ref data offset))
       (let-values ([(name numeric) (face font weight)])
         (check 'measure-ink (ink-size text name (label-size size text) numeric data))
         (l:bounds (get 0) (get 8) (get 16) (get 24)))]))
  (define fit-text-size
    (case-lambda
      [(text box minimum maximum) (fit-text-size text box minimum maximum #f)]
      [(text box minimum maximum font) (fit-text-size text box minimum maximum font 'normal)]
      [(text box minimum maximum font weight)
       (unless (and (fixnum? minimum) (fixnum? maximum) (<= 1 minimum maximum 1024))
         (error 'fit-text-size "expected integer sizes 1 <= minimum <= maximum <= 1024"))
       (let loop ([low minimum] [high (min maximum (exact (floor (/ 1024 (display-scale)))))] [best #f])
         (if (> low high) best
             (let* ([mid (quotient (+ low high) 2)] [line (measure-text mid text font weight)])
               (if (and (<= (l:width line) (l:width box)) (<= (l:height line) (l:height box)))
                   (loop (+ mid 1) high mid)
                   (loop low (- mid 1) best)))))]))
  (define fit-text
    (case-lambda
      [(text size font width) (fit-text text size font width 'normal)]
      [(text size font width weight)
       (define (fits? s) (<= (l:width (measure-text size s font weight)) width))
       (cond
         [(or (<= width 0) (string=? text "")) ""]
         [(and (<= (string-length text) 8192) (fits? text)) text]
         [(not (fits? "…")) ""]
         [else
          ;; Treat the last boundary as exclusive. Even at the label limit
          ;; reserve one scalar for the ellipsis and never split a cluster.
          (let ([ends (list->vector
                        (grapheme-breaks (if (> (string-length text) 8192)
                                             (substring text 0 8192) text)))])
            (let search ([lo 0] [hi (- (vector-length ends) 1)] [best "…"])
              (if (<= (- hi lo) 1) best
                  (let* ([mid (div (+ lo hi) 2)]
                         [s (string-append (substring text 0 (vector-ref ends mid)) "…")])
                    (if (fits? s) (search mid hi s) (search lo mid best))))))])]))
  (define (paragraph-width text size font weight)
    (l:width (measure-text size text font weight)))
  ;; Keep immutable line metrics in logical units. The renderer owns the
  ;; actual texture and may evict it, so a run never retains a native handle.
  (define-record-type shaped
    (fields text size font weight scope data units))
  (define (shaped-text? value) (shaped? value))
  (define read-run (foreign-procedure "moi_shape_text" (string string double int int u8*) int))
  (define paint-run (foreign-procedure "moi_text_path" (u8* string string double int int u8* int) int))
  (define (run-at run i)
    (bytevector-ieee-double-native-ref (shaped-data run) (* 8 i)))
  (define (metric run i)
    (run-at run (+ 2 (* 2 (shaped-units run)) i)))
  (define (text-advance run) (metric run 0))
  (define (text-bounds run)
    (l:bounds (- (metric run 1)) (- (metric run 2)) (run-at run 0) (run-at run 1)))
  (define (unit-step text i)
    (if (> (char->integer (string-ref text i)) #xffff) 2 1))
  (define shape-text
    (case-lambda
      [(text size) (shape-text text size #f)]
      [(text size font) (shape-text text size font 'normal)]
      [(text size font weight)
       (let* ([pixels (label-size size text)] [n (string-length text)]
              [source (or font (frame-font))])
         (unless (<= 1 n 2048) (error 'shape-text "expected 1 to 2048 characters"))
         (let loop ([i 0] [units 0])
           (if (= i n)
               (let-values ([(name numeric) (face source weight)])
                 (let ([data (make-bytevector (* 8 (+ 6 (* 3 units))) 0)])
                   (check 'shape-text (read-run text name pixels numeric units data))
                   (make-shaped (string->immutable-string text) pixels (string->immutable-string name)
                     numeric (and (scoped-font? source) source) data units)))
               (begin
                 (when (memv (char->integer (string-ref text i)) '(10 11 12 13 133 8232 8233))
                   (error 'shape-text "expected a single line"))
                 (loop (+ i 1) (+ units (unit-step text i)))))))]))
  (define (text-clusters run)
    ;; Intersect native shaping boundaries with Unicode grapheme breaks.
    ;; Keep edges in logical order even when the visual x values decrease.
    (define text (shaped-text run))
    (define origin (metric run 1))
    (let loop ([i 0] [u 0] [start 0] [first 0]
               [breaks (cdr (grapheme-breaks text))] [result '()])
      (if (null? breaks) (reverse result)
          (let ([end (+ i 1)] [next (+ u (unit-step text i))])
            (cond
              [(not (= end (car breaks))) (loop end next start first breaks result)]
              [(and (pair? (cdr breaks)) (zero? (metric run (+ 3 next))))
               (loop end next start first (cdr breaks) result)]
              [else
               (loop end next end next (cdr breaks)
                 (cons (list start end (- (run-at run (+ 2 (* 2 first))) origin)
                              (- (run-at run (+ 1 (* 2 next))) origin)) result))])))))
  (define (draw-text-path run points style)
    (define color #xffffff)
    (define align 0)
    (define offset 0)
    (unless (shaped? run) (error 'draw-text-path "expected shaped text"))
    (when (and (shaped-scope run) (not (memq (shaped-scope run) (current-faces))))
      (error 'draw-text-path "expired font"))
    (cond
      [(fixnum? style) (set! color (rgb style))]
      [(list? style)
       (let loop ([options style] [seen '()])
         (unless (null? options)
           (let ([item (car options)])
             (unless (and (list? item) (= 2 (length item)) (not (memq (car item) seen)))
               (error 'draw-text-path "invalid or repeated option" item))
             (case (car item)
               [(color) (set! color (rgb (cadr item)))]
               [(offset) (set! offset (coordinate (cadr item)))]
               [(align) (set! align (case (cadr item)
                         [(start) 0] [(center) 0.5] [(end) 1]
                         [else (error 'draw-text-path "expected start, center or end")]))]
               [else (error 'draw-text-path "unknown option" item)])
             (loop (cdr options) (cons (car item) seen)))))]
      [else (error 'draw-text-path "expected an RGB color or options list")])
    (let* ([coords (stroke-points 'draw-text-path points 2 512)]
           [scale (metric run (+ 3 (shaped-units run)))]
           [data (pack (append (list scale (text-advance run) (metric run 1) (metric run 2) align offset) coords))])
      (check 'draw-text-path
        (paint-run (pack-state) (shaped-text run) (shaped-font run) (shaped-size run)
                   (shaped-weight run) color data (length points)))))
  (define layout-text
    (case-lambda
      [(text width size) (layout-text text width size #f)]
      [(text width size font) (layout-text text width size font 'normal)]
      [(text width size font weight) (layout-text text width size font weight '())]
      [(text width size font weight options)
       (define (setting name fallback)
         (cond [(assq name options) => cadr] [else fallback]))
       (unless (list? options) (error 'layout-text "expected a list of (name value) options"))
       (let loop ([xs options] [keys '()])
         (unless (null? xs)
           (let ([x (car xs)])
             (unless (and (list? x) (= (length x) 2)
                          (memq (car x) '(wrap max-lines line-height align overflow))
                          (not (memq (car x) keys)))
               (error 'layout-text "invalid or repeated text option" x))
             (loop (cdr xs) (cons (car x) keys)))))
       (let-values ([(name numeric) (face font weight)])
         (parameterize ([measure-width paragraph-width] [p:metric-scale display-scale]
                        [p:metric-line measure-text])
           (p:prepare text width size (or font (frame-font)) weight
             (p:style (setting 'wrap 'word) (setting 'max-lines #f)
                      (setting 'line-height 1.5) (setting 'align 'start)
                      (setting 'overflow 'ellipsis)))))]))
  (define (text-lines layout) (p:lines layout))
  (define (text-height layout) (p:layout-height layout))
  (define (text-truncated? layout) (p:layout-truncated? layout))
  (define draw-text
    (case-lambda
      [(layout x y color) (draw-text layout x y color 'auto)]
      [(layout x y color direction)
       (unless (memq direction '(auto ltr rtl)) (error 'draw-text "expected auto, ltr or rtl"))
       (let ([size (p:layout-size layout)] [width (p:layout-width layout)]
             [font (p:layout-font layout)] [weight (p:layout-weight layout)]
             [step (p:layout-step layout)] [align (p:layout-align layout)])
         (clip (l:bounds x y width (text-height layout))
           (lambda ()
             ;; Fast path for long, scrolled text. Transformed painters
             ;; keep the renderer's projected clip instead.
             (define flat? (and (not (panel-projection)) (equal? (matrix) '(1 0 0 1 0 0))))
             (define lower (if flat? (cadr (scissor)) -inf.0))
             (define upper (if flat? (cadddr (scissor)) +inf.0))
             (let loop ([rows (p:layout-rows layout)] [top y])
               (unless (or (null? rows) (>= (- top step) upper))
                 (when (> (+ top step step) lower)
                   (let* ([row (car rows)] [s (cadr row)] [extra (- width (caddr row))]
                          [rtl? (eq? 'rtl (if (eq? direction 'auto) (text-direction s) direction))]
                          [dx (case align [(center) (/ extra 2)] [(left) 0] [(right) extra]
                                [(start) (if rtl? extra 0)] [else (if rtl? 0 extra)])])
                     (unless (string=? s "")
                       (let ([h (or (cadddr row) (l:height (measure-text size s font weight)))])
                         (label (+ x dx) (+ top (/ (- step h) 2)) size color s font weight)))))
                 (loop (cdr rows) (+ top step)))))))]))
  (define label
    (case-lambda
      [(x y size color text) (label x y size color text #f)]
      [(x y size color text font) (label x y size color text font 'normal)]
      [(x y size color text font weight)
       (let-values ([(name numeric) (face font weight)])
         (check 'label (draw-label (pack-state) text name (label-size size text)
                                   (coordinate x) (coordinate y) (rgb color) numeric)))])))
