;; Host only. Read annotated data, never expand or execute a project's code.
;; Each instruction is typed before lowering. Naming each result once also
;; bounds generated source for repeated use of the same expression.
(module (read-canvas-shader shader-source shader-fields shader-language-error?
         shader-error-start shader-error-end shader-error-message)
  (import (chezscheme))
  (define-record-type shader-language-error (fields start end message))
  (define shader-error-start shader-language-error-start)
  (define shader-error-end shader-language-error-end)
  (define shader-error-message shader-language-error-message)
  (define-record-type shader (fields fields body result))
  (define-record-type operand (fields type value))
  (define raw annotation-stripped)
  (define (at a) (source-object-bfp (annotation-source a)))
  (define (bad a fmt . args)
    (raise (make-shader-language-error (at a) (source-object-efp (annotation-source a))
             (apply format fmt args))))
  (define (items a)
    (let ([xs (annotation-expression a)])
      (unless (list? xs) (bad a "Expected a shader form"))
      xs))
  (define (tag a)
    (let ([xs (annotation-expression a)])
      (and (pair? xs) (raw (car xs)))))
  (define (parse name text)
    (define p (open-string-input-port text))
    (define sfd (make-source-file-descriptor name (open-bytevector-input-port (string->utf8 text)) #t))
    (when (> (string-length text) 65536)
      (raise (make-shader-language-error 0 1 "Shader source exceeds 65536 characters")))
    (let loop ([fp 0] [forms '()])
      (let-values ([(x next)
                    (guard (e [else
                               (let ([i (max 0 (- (port-position p) 1))])
                                 (raise (make-shader-language-error i (+ i 1)
                                   (with-output-to-string (lambda () (display-condition e))))))])
                      (get-datum/annotations p sfd fp))])
        (if (eof-object? x) (reverse forms)
            (loop next (cons x forms))))))
  (define (shader-id? s)
    (and (> (string-length s) 0)
         (not (char-numeric? (string-ref s 0)))
         (for-all (lambda (c) (or (char-alphabetic? c) (char-numeric? c) (memv c '(#\- #\_ #\?))))
                  (string->list s))))
  (define (binding a)
    (unless (and (symbol? (raw a)) (shader-id? (symbol->string (raw a))))
      (bad a "Expected a shader identifier"))
    (raw a))
  (define (variable key type value) (cons key (make-operand type value)))
  (define widths '((float . 1) (vec2 . 2) (vec3 . 3) (vec4 . 4)))
  (define (width t) (let ([p (assq t widths)]) (and p (cdr p))))
  (define (shape n) (list-ref '(unused float vec2 vec3 vec4) n))
  (define (arity a args n)
    (unless (= (length args) n)
      (bad a "~a expects ~a arguments, received ~a" (tag a) n (length args))))
  (define (require-type a op type)
    (unless (eq? type (operand-type op))
      (bad a "Expected ~a, received ~a" type (operand-type op))))
  (define (field-layout block)
    (let ([xs (cdr (items block))])
      (unless (and (>= (length xs) 4) (even? (length xs))
                   (eq? (raw (car xs)) (string->symbol "{"))
                   (eq? (raw (car (last-pair xs))) (string->symbol "}")))
        (bad block "Write (uniforms {.time float .tint vec3})"))
      (let loop ([xs (cdr xs)] [slot 0] [fields '()])
        (if (null? (cdr xs)) (reverse fields)
            (let* ([a (car xs)] [s (and (symbol? (raw a)) (symbol->string (raw a)))]
                   [t (raw (cadr xs))] [n (width t)])
              (unless (and s (> (string-length s) 1) (char=? (string-ref s 0) #\.)
                           (shader-id? (substring s 1 (string-length s))))
                (bad a "Expected .name followed by a uniform type"))
              (unless n (bad (cadr xs) "Canvas uniforms use float, vec2, vec3 or vec4"))
              (when (> (+ slot n) 4) (bad a "Canvas uniforms exceed four floats"))
              (let ([name (string->symbol (substring s 1 (string-length s)))])
                (when (assq name fields) (bad a "Duplicate uniform ~a" name))
                (loop (cddr xs) (+ slot n)
                  (cons (list name t slot) fields))))))))
  (define (read-canvas-shader name text)
    (define forms (parse name text))
    (define helpers '())
    (define main #f)
    (define fields '())
    (define counter 0)
    (define steps '())
    (define visits 0)
    (define (emit type op args)
      (set! counter (+ counter 1))
      (let ([v (make-operand type (format "v~a" counter))])
        (set! steps (cons (list v op args) steps))
        v))
    (define (declare a keys)
      (let ([key (binding a)])
        (when (memq key keys) (bad a "Duplicate shader binding ~a" key))
        key))
    (define (parameters a)
      (let loop ([xs (items a)] [keys '()])
        (if (null? xs) (reverse keys)
            (loop (cdr xs) (cons (declare (car xs) keys) keys)))))
    (define (lookup a env)
      (define s (symbol->string (raw a)))
      (define parts
        (let loop ([i 0] [from 0])
          (cond [(= i (string-length s)) (list (substring s from i))]
                [(char=? (string-ref s i) #\.)
                 (cons (substring s from i) (loop (+ i 1) (+ i 1)))]
                [else (loop (+ i 1) from)])))
      (define entry (assq (string->symbol (car parts)) env))
      (unless entry (bad a "Unknown shader value ~a" (car parts)))
      (fold-left
        (lambda (v suffix)
          (define n (string-length suffix))
          (define w (width (operand-type v)))
          (define (valid? alphabet)
            (for-all (lambda (c) (memv c (list-head alphabet w))) (string->list suffix)))
          (unless (and w (> w 1) (<= 1 n 4)
                       (or (valid? '(#\x #\y #\z #\w)) (valid? '(#\r #\g #\b #\a))))
            (bad a "Invalid swizzle .~a on ~a" suffix (operand-type v)))
          (make-operand (shape n) (string-append (operand-value v) "." suffix)))
        (cdr entry) (cdr parts)))
    (define (numeric a v)
      (or (width (operand-type v)) (bad a "Expected a float or vector, received ~a" (operand-type v))))
    (define (common a vs)
      (shape
        (fold-left
          (lambda (w v)
            (let ([n (numeric a v)])
              (unless (or (= w n) (= w 1) (= n 1))
                (bad a "Incompatible shader types ~a and ~a" (shape w) (shape n)))
              (max n w))) 1 vs)))
    (define (coerce v t)
      (if (eq? (operand-type v) t) v (emit t t (list v))))
    (define (operation a op vs)
      (define (check n) (arity a vs n))
      (define (vector-math n)
        (check n)
        (let ([t (common a vs)])
          (emit t op (map (lambda (v) (coerce v t)) vs))))
      (case op
        [(vec2 vec3 vec4)
         (let ([n (apply + (map (lambda (v) (numeric a v)) vs))])
           (unless (or (= n 1) (= n (width op)))
             (bad a "~a needs one scalar or ~a components, received ~a" op (width op) n))
           (emit op op vs))]
        [(sample)
         (check 2)
         (require-type a (car vs) 'texture)
         (require-type a (cadr vs) 'vec2)
         (emit 'vec4 op vs)]
        [(+ - * /)
         (when (< (length vs) (if (eq? op '-) 1 2)) (bad a "Missing operand for ~a" op))
         (vector-math (length vs))]
        [(min max pow step mod) (vector-math 2)]
        [(clamp mix smoothstep) (vector-math 3)]
        [(abs floor ceil fract sqrt sin cos tan asin acos exp exp2 log log2 sign saturate)
         (vector-math 1)]
        [(length normalize dot distance cross reflect)
         (check (if (memq op '(length normalize)) 1 2))
         (let ([t (operand-type (car vs))])
           (unless (> (numeric a (car vs)) 1) (bad a "~a expects vectors" op))
           (when (eq? op 'cross) (require-type a (car vs) 'vec3))
           (for-each (lambda (v) (require-type a v t)) (cdr vs))
           (emit (if (memq op '(length dot distance)) 'float t) op vs))]
        [(< <= > >= =)
         (check 2)
         (for-each (lambda (v) (require-type a v 'float)) vs)
         (emit 'bool op vs)]
        [(and or not)
         (check (if (eq? op 'not) 1 2))
         (for-each (lambda (v) (require-type a v 'bool)) vs)
         (emit 'bool op vs)]
        [else (bad a "Unsupported shader operation ~a" op)]))
    (define (expression a env stack depth)
      (define (sub x) (expression x env stack (+ depth 1)))
      (define (branch test yes no)
        (let* ([c (sub test)] [u (sub yes)] [v (no)])
          (require-type test c 'bool)
          (require-type a v (operand-type u))
          (when (eq? (operand-type u) 'texture) (bad a "Sample textures before choosing a value"))
          (emit (operand-type u) 'if (list c u v))))
      (define (branches clauses)
        (when (null? clauses) (bad a "Shader cond needs a final (else => value)"))
        (let* ([clause (car clauses)] [xs (items clause)])
          (case (tag clause)
            [(when)
             (unless (and (= (length xs) 4) (eq? (raw (caddr xs)) '=>))
               (bad clause "Expected (when condition => value)"))
             (branch (cadr xs) (cadddr xs) (lambda () (branches (cdr clauses))))]
            [(else)
             (unless (and (null? (cdr clauses)) (= (length xs) 3) (eq? (raw (cadr xs)) '=>))
               (bad clause "Expected a final (else => value)"))
             (sub (caddr xs))]
            [else (bad clause "Expected when or else in shader cond")])))
      (set! visits (+ visits 1))
      (when (or (> visits 4096) (> depth 96))
        (bad a "Shader exceeds the expression or nesting limit"))
      (let ([x (raw a)])
        (cond
          [(symbol? x) (lookup a env)]
          [(boolean? x) (make-operand 'bool (if x "true" "false"))]
          [(real? x)
           (unless (and (finite? x) (<= (abs x) 3.4028234663852886e38))
             (bad a "Expected a finite float"))
           (make-operand 'float (number->string (inexact x)))]
          [(pair? x)
           (let* ([xs (items a)] [op (tag a)] [args (cdr xs)])
             (unless (symbol? op) (bad a "Expected a shader operation"))
             (case op
               [(let let*)
                (arity a args 2)
                (let loop ([xs (items (car args))] [bound '()] [scope env])
                  (cond
                    [(null? xs) (expression (cadr args) scope stack (+ depth 1))]
                    [(null? (cdr xs)) (bad (car xs) "Missing value in ~a" op)]
                    [else
                     (let* ([key (declare (car xs) (if (eq? op 'let) bound '()))]
                            [v (expression (cadr xs) (if (eq? op 'let) env scope) stack (+ depth 1))])
                       (loop (cddr xs) (cons key bound) (cons (cons key v) scope)))]))]
               [(if) (arity a args 3) (branch (car args) (cadr args) (lambda () (sub (caddr args))))]
               [(cond) (branches args)]
               [else
                (let ([helper (assq op helpers)] [vs (map sub args)])
                  (if helper
                      (begin
                        (when (memq op stack) (bad a "Recursive shader helper ~a" op))
                        (arity a vs (length (cadr helper)))
                        (expression (caddr helper) (map cons (cadr helper) vs)
                                    (cons op stack) (+ depth 1)))
                      (operation a op vs)))]))]
          [else (bad a "Expected a shader expression")])))

    (for-each
      (lambda (a)
        (let ([xs (items a)])
          (case (tag a)
            [(defn)
             (unless (= (length xs) 4) (bad a "Expected (defn name [arguments] expression)"))
             (let ([key (declare (cadr xs) (map car helpers))])
               (set! helpers (cons (list key (parameters (caddr xs)) (cadddr xs)) helpers)))]
            [(defshader)
             (when main (bad a "Only one defshader is allowed per file"))
             (set! main a)]
            [else (bad a "Expected defn or defshader")]))) forms)
    (unless main (raise (make-shader-language-error 0 0 "Missing defshader")))
    (let ([xs (items main)])
      (unless (<= 5 (length xs) 6)
        (bad main "Expected (defshader name :fragment [source uv color] expression)"))
      (unless (eq? (raw (cadr xs)) (string->symbol name))
        (bad (cadr xs) "Shader name must match the filename ~a.moi" name))
      (unless (eq? (raw (caddr xs)) ':fragment)
        (bad (caddr xs) "Expected :fragment for a canvas shader"))
      (let* ([params (parameters (cadddr xs))]
             [body (cddddr xs)]
             [block (and (pair? (cdr body)) (car body))])
        (define (uniform f)
          (let ([key (car f)] [type (cadr f)] [i (caddr f)])
            (when (memq key (list-head params 3)) (bad block "Uniform ~a shadows an input" key))
            (variable key type (string-append "params." (substring "xyzw" i (+ i (width type)))))))
        (unless (or (= 3 (length params)) (and (= 4 (length params)) (not block)))
          (bad (cadddr xs) "Expected [source uv color] and optional fourth vec4 parameter"))
        (when (and block (not (eq? (tag block) 'uniforms)))
          (bad block "Expected (uniforms {.name type ...})"))
        (set! fields (cond [block (field-layout block)]
                           [(= 4 (length params)) (list (list (cadddr params) 'vec4 0))]
                           [else '()]))
        (let* ([env (append (map variable (list-head params 3)
                                  '(texture vec2 vec4) '("image" "uv" "color"))
                            (map uniform fields))]
               [last (car (last-pair body))]
               [result (expression last env '() 0)])
          (require-type last result 'vec4)
          (make-shader fields (reverse steps) result)))))

  (define (shader-source program backend)
    (define gl? (eq? backend 'glsl))
    (define hlsl? (eq? backend 'hlsl))
    (define out (open-output-string))
    (define (type-name t)
      (if (or gl? (memq t '(float bool))) (symbol->string t) (format "float~a" (width t))))
    (define (infix args separator)
      (apply string-append (car args) (map (lambda (item) (string-append separator item)) (cdr args))))
    (define (call fn args) (string-append fn "(" (infix args ", ") ")"))
    (define (render op args)
      (case op
        [(vec2 vec3 vec4)
         (call (type-name op) (if (and hlsl? (= (length args) 1))
                                  (make-list (width op) (car args)) args))]
        [(sample)
         (case backend
           [(glsl) (call "texture" args)]
           [(hlsl) (call "image.Sample" (cons "sampling" (cdr args)))]
           [(metal) (call "image.sample" (cons "sampling" (cdr args)))])]
        [(+ - * / < <= > >=)
         (if (= (length args) 1) (format "-(~a)" (car args))
             (infix args (format " ~a " op)))]
        [(=) (infix args " == ")]
        [(and) (infix args " && ")]
        [(or) (infix args " || ")]
        [(not) (format "!(~a)" (car args))]
        [(if) (apply format "~a ? ~a : ~a" args)]
        [(mix) (call (if hlsl? "lerp" "mix") args)]
        [(fract) (call (if hlsl? "frac" "fract") args)]
        [(saturate) (if gl? (call "clamp" (append args '("0.0" "1.0"))) (call "saturate" args))]
        [(mod) (format "~a - ~a * floor(~a / ~a)" (car args) (cadr args) (car args) (cadr args))]
        [else (call (symbol->string op) args)]))
    (display
      (case backend
        [(glsl)
         "#version 450
layout(location=0) in vec4 color;
layout(location=1) in vec2 uv;
layout(location=0) out vec4 result;
layout(set=2, binding=0) uniform sampler2D image;
layout(set=3, binding=0, std140) uniform Filter { vec4 params; };
void main() {
"]
        [(hlsl)
         "Texture2D image : register(t0, space2);
SamplerState sampling : register(s0, space2);
cbuffer Filter : register(b0, space3) { float4 params; };
float4 main(float4 color : TEXCOORD0, float2 uv : TEXCOORD1) : SV_Target {
"]
        [(metal)
         "#include <metal_stdlib>
using namespace metal;
struct Input { float4 color [[user(locn0)]]; float2 uv [[user(locn1)]]; };
fragment float4 main0(Input in [[stage_in]], texture2d<float> image [[texture(0)]],
    sampler sampling [[sampler(0)]], constant float4 &params [[buffer(0)]]) {
    float2 uv = in.uv;
    float4 color = in.color;
"]
        [else (error 'shader-source "Unknown shader backend" backend)]) out)
    (for-each
      (lambda (step)
        (let ([v (car step)])
          (fprintf out "    ~a ~a = ~a;\n" (type-name (operand-type v)) (operand-value v)
                   (render (cadr step) (map operand-value (caddr step))))))
      (shader-body program))
    (fprintf out "    ~a ~a;\n}\n" (if gl? "result =" "return") (operand-value (shader-result program)))
    (get-output-string out)))
