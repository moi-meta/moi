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
