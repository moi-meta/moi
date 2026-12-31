(test "canvas shader programs lower once per expression and match the canvas layout"
  (define (read-example name)
    (read-canvas-shader name (text (cat "examples/shaders/" name ".moi"))))
  (define program (read-example "ripple"))
  (define gray (read-example "grayscale"))
  (expect (shader-fields program) => '((time float 0) (strength float 1) (frequency float 2)))
  (expect (find-at (shader-source program 'metal) "image.sample(sampling,"))
  (expect (find-at (shader-source program 'hlsl) "image.Sample(sampling,"))
  (expect (find-at (shader-source program 'glsl) "texture(image,"))
  (expect (find-at (shader-source gray 'hlsl) "lerp("))
  (expect (find-at (shader-source gray 'glsl) "mix("))
  (expect (= 2 (length (split (shader-source gray 'metal) "image.sample("))))
  (for-each (lambda (backend)
    (expect (equal? (shader-source program backend) (shader-source (read-example "ripple") backend))))
    '(glsl hlsl metal)))
(test "shader math, conditionals, swizzles and local scope"
  (define (compile-body s)
    (read-canvas-shader "demo" (cat "(defshader demo :fragment [src uv color gain] " s ")")))
  (define program
    (compile-body "(let* [p (sample src uv) t (length uv)]
      (cond (when (and (< t 0.5) (> p.a 0)) => (* gain p.bgra))
            (else => (if (= t 0) color (vec4 (normalize p.rgb) 1)))))"))
  (expect (find-at (shader-source program 'glsl) " ? "))
  (for-each (lambda (s) (expect-raises shader-language-error? (compile-body s)))
    '("uv.z" "color.rx" "src" "(sample color uv)" "(+ uv color)" "(vec4 uv)"
      "(if 1 color gain)" "(if #t color uv)" "(cond (when #t => color))"
      "(let [x 1 y x] color)" "(let [x 1 x 2] color)" "(let [x] color)"
      "(system \"ignored\")" "(eval 1)" "(vec4 +inf.0)" "(vec4 +nan.0)")))
(test "shader input, declaration, recursion and uniform errors report their source"
  (for-each (lambda (s) (expect-raises shader-language-error? (read-canvas-shader "demo" s)))
    '("" "(defshader other :fragment [s uv c] c)" "(defshader demo :vertex [s uv c] c)"
      "(defshader demo :fragment [s uv c] (uniforms {.x float .y vec4}) c)"
      "(defshader demo :fragment [s uv c] (uniforms {.x float .x float}) c)"
      "(defshader demo :fragment [s uv c] (uniforms {.c vec4}) c)"
      "(defn f [x] (f x)) (defshader demo :fragment [s uv c] (f c))"))
  (let ([prefix ";; λ\n(defshader demo :fragment [s uv c] "])
    (guard (e [(shader-language-error? e)
               (expect (shader-error-start e) => (len prefix))
               (expect (shader-error-end e) => (+ (len prefix) 4))])
      (read-canvas-shader "demo" (cat prefix "uv.z)"))
      (error 'shader "Expected a type error"))))
(test "pipeline interfaces, layout, shared helpers and matrix multiplication"
  (define source (text "examples/shaders/pipelines/sprite.moi"))
  (define (library-source key) (and (equal? key "colors") (text "examples/shaders/lib/colors.moi")))
  (define (compile-sprite s) (read-pipeline-shader "sprite" s library-source))
  (define stages (compile-sprite source))
  (define vertex (car stages))
  (define fragment (cadr stages))
  (expect (shader-stage vertex) => ':vertex)
  (expect (shader-slots vertex) => 5)
  (expect (shader-fields vertex) => '((projection mat4 0) (gain vec4 4)))
  (expect (shader-textures fragment) => '(atlas))
  (expect (find-at (shader-source vertex 'hlsl) "mul("))
  (expect (find-at (shader-source fragment 'hlsl) "pos : SV_Position"))
  (expect (find-at (shader-source vertex 'metal) "[[attribute(2)]]"))
  (expect (find-at (shader-source fragment 'metal) "[[user(locn1)]]"))
  (for-each (lambda (pair)
    (expect-raises shader-language-error? (compile-sprite (replace source (car pair) (cadr pair)))))
    '((".uv vec2" ".uv vec3") (".ink vec4" ".other vec4") ("(use colors)" "(use missing)")
      ("projection (vec4 position 0 1)" "projection position") ("[atlas]" "[atlas atlas]"))))
(test "shader macros expand lexically, ignore inactive branches and stop on recursion"
  (define body "(defconst enabled #t)
    (defmacro choose [flag a b] (static-if flag (let [p 0] a) b))
    (defshader demo :fragment [s uv c] (let [p c] (choose enabled p unused)))")
  (expect (find-at (shader-source (read-canvas-shader "demo" body) 'glsl) "result = color;"))
  (expect-raises shader-language-error? (read-canvas-shader "demo" (replace body "enabled #t" "enabled #f")))
  (expect-raises shader-language-error? (read-canvas-shader "demo"
    "(defmacro f [x] (f x)) (defshader demo :fragment [s uv c] (f c))"))
  (expect-raises shader-language-error? (read-canvas-shader "demo"
    "(defshader demo :fragment [s uv c] (static-if (> c.a 0) c c))")))
(test "compute kernels bound dispatch and use distinct input and output buffers"
  (define src (text "examples/shaders/pipelines/scale.moi"))
  (define program (car (read-pipeline-shader "scale" src)))
  (expect (shader-group program) => 64)
  (expect (shader-slots program) => 1)
  (for-each (lambda (key) (expect (find-at (shader-source program 'hlsl) key)))
            '("numthreads(64,1,1)" "if (idx >= limits.x)" "Load4(idx * 16)" "Store4(idx * 16"))
  (expect (find-at (shader-source program 'metal) "dataOut [[buffer(3)]]"))
  (for-each (lambda (size)
    (expect-raises shader-language-error? (read-pipeline-shader "scale" (replace src "64" size))))
    '("0" "129" "2.5" "#f")))

(test "indexed kernels rendezvous before tail lanes leave and reject divergent effects"
  (define src (text "examples/shaders/pipelines/counts.moi"))
  (define (compile-counts s) (car (read-pipeline-shader "counts" s)))
  (define program (compile-counts src))
  (define h (shader-source program 'hlsl))
  (define m (shader-source program 'metal))
  (for-each (lambda (needle) (expect (find-at h needle)))
    '("groupshared uint scratch[2]" "InterlockedAdd" "InterlockedMax" "float(inputCount)" "min(uint(max("))
  (for-each (lambda (needle) (expect (find-at m needle)))
    '("threadgroup atomic_uint" "atomic_fetch_add_explicit" "atomic_fetch_max_explicit" "atomic_load_explicit"))
  (expect (= 3 (length (split h "GroupMemoryBarrierWithGroupSync()"))))
  (expect (= 3 (length (split m "threadgroup_barrier("))))
  (expect (< (find-at h "InterlockedMax") (find-at h "if (idx >= limits.x) return;")))
  (for-each (lambda (pair)
    (expect-raises shader-language-error?
      (compile-counts (replace src (car pair) (cadr pair)))))
    '(("(shared 2)" "(shared 0)") ("(shared 2)" "(shared 4097)")
      ("(shared 2)" "") ("(barrier)" "") ("(barrier)" "(if #t (barrier) (barrier))")
      ("(lane-index)" "(shared-ref 0)") ("(lane-index)" "value")
      ("(input-count)" "(input-at #t)") ("(group-index)" "(barrier)"))))
