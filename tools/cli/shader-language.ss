;; Host only. Read annotated data, never expand or execute a project's code.
;; Each instruction is typed before lowering. Naming each result once also
;; bounds generated source for repeated use of the same expression.
(module (read-canvas-shader read-pipeline-shader read-shader-library shader-stage shader-inputs shader-textures
         shader-group shader-slots shader-source shader-fields shader-language-error?
         shader-error-file shader-error-start shader-error-end shader-error-message)
  (import (chezscheme))
  (define-record-type shader-language-error (fields file start end message))
  (define shader-error-file shader-language-error-file)
  (define shader-error-start shader-language-error-start)
  (define shader-error-end shader-language-error-end)
  (define shader-error-message shader-language-error-message)
  (define-record-type shader (fields fields body result stage inputs outputs textures group shared))
  (define (shader-slots s)
    (fold-left (lambda (n f) (+ n (if (eq? (cadr f) 'mat4) 4 1))) 0 (shader-fields s)))
  (define-record-type operand (fields type value))
  (define raw annotation-stripped)
  (define (at a) (source-object-bfp (annotation-source a)))
  (define (bad a fmt . args)
    (raise (make-shader-language-error (source-file-descriptor-path (source-object-sfd (annotation-source a)))
             (at a) (source-object-efp (annotation-source a))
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
      (raise (make-shader-language-error name 0 1 "Shader source exceeds 65536 characters")))
    (let loop ([fp 0] [forms '()])
      (let-values ([(x next)
                    (guard (e [else
                               (let ([i (max 0 (- (port-position p) 1))])
                                 (raise (make-shader-language-error name i (+ i 1)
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
  (define (field-layout block kind)
    (let ([xs (cdr (items block))])
      (unless (and (>= (length xs) 4) (even? (length xs))
                   (eq? (raw (car xs)) (string->symbol "{"))
                   (eq? (raw (car (last-pair xs))) (string->symbol "}")))
        (bad block "Write (uniforms {.time float .tint vec3})"))
      (let loop ([xs (cdr xs)] [slot 0] [fields '()])
        (if (null? (cdr xs)) (reverse fields)
            (let* ([a (car xs)] [s (and (symbol? (raw a)) (symbol->string (raw a)))]
                   [t (raw (cadr xs))] [n (case kind [(canvas) (width t)] [(inputs) (and (width t) 1)]
                                    [else (if (eq? t 'mat4) 4 (and (width t) 1))])])
              (unless (and s (> (string-length s) 1) (char=? (string-ref s 0) #\.)
                           (shader-id? (substring s 1 (string-length s))))
                (bad a "Expected .name followed by a uniform type"))
              (unless n (bad (cadr xs) "Invalid ~a type ~a" kind t))
              (when (> (+ slot n) (if (eq? kind 'canvas) 4 255))
                (bad a (if (eq? kind 'canvas) "Canvas uniforms exceed four floats" "Stage block exceeds 255 slots")))
              (let ([name (string->symbol (substring s 1 (string-length s)))])
                (when (assq name fields) (bad a "Duplicate uniform ~a" name))
                (loop (cddr xs) (+ slot n)
                  (cons (list name t slot) fields))))))))
  (define (read-canvas-shader name text . libraries)
    (compile-forms name text #f libraries))
  (define (read-pipeline-shader name text . libraries)
    (compile-forms name text #t libraries))
  (define (read-shader-library name text . libraries)
    (compile-forms name text 'library '()))
  (define (compile-forms name text pipeline? libraries)
    (define included '())
    (define forms
      (apply append
        (map (lambda (a)
               (if (not (eq? (tag a) 'use)) (list a)
                   (let ([xs (items a)])
                     (unless (and (= (length xs) 2) (pair? libraries)) (bad a "Expected (use library-name)"))
                     (let* ([lib (symbol->string (binding (cadr xs)))])
                       (when (or (member lib included) (>= (length included) 16))
                         (bad a "Expected at most 16 unique shader libraries"))
                       (set! included (cons lib included))
                       (let ([src ((car libraries) lib)])
                       (unless src (bad a "Missing shader library ~a" lib))
                       (let ([forms (parse (string-append "lib/" lib ".moi") src)])
                         (unless (for-all (lambda (f) (memq (tag f) '(defn defconst defmacro))) forms)
                           (bad a "Shader libraries may only contain helpers, macros and constants"))
                         forms)))))) (parse name text))))
    (define shared #f)
    (define group #f)
    (define reading? #f)
    (define current-stage 'canvas)
    (define stages '())
    (define varyings #f)
    (define helpers '())
    (define constants '())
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
      (define entry (or (assq (string->symbol (car parts)) env)
                        (assq (string->symbol (car parts)) constants)))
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
        (if (procedure? (cdr entry)) ((cdr entry)) (cdr entry)) (cdr parts)))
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
        [(mat4)
         (check 4)
         (for-each (lambda (v) (require-type a v 'vec4)) vs)
         (emit 'mat4 'mat4 vs)]
        [(transpose)
         (check 1) (require-type a (car vs) 'mat4) (emit 'mat4 op vs)]
        [(sample)
         (check 2)
         (require-type a (car vs) 'texture)
         (require-type a (cadr vs) 'vec2)
         (emit 'vec4 op vs)]
        [(+ - * /)
         (when (< (length vs) (if (eq? op '-) 1 2)) (bad a "Missing operand for ~a" op))
         (if (and (eq? op '*) (eq? (operand-type (car vs)) 'mat4))
             (begin
               (check 2)
               (unless (memq (operand-type (cadr vs)) '(mat4 vec4))
                 (bad a "Multiply a mat4 by a vec4 or mat4"))
               (emit (operand-type (cadr vs)) 'matrix-product vs))
             (vector-math (length vs)))]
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
          (when (memq (operand-type u) '(texture vertex)) (bad a "Sample textures before choosing a value"))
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
               [(lane-index group-index input-count)
                (arity a args 0)
                (unless group (bad a "~a requires a compute kernel" op))
                (make-operand 'float
                  (case op
                    [(input-count) "float(inputCount)"]
                    [(lane-index) (format "float(idx % ~au)" group)]
                    [else (format "float(idx / ~au)" group)]))]
               [(input-at shared-ref)
                (arity a args 1)
                (unless group (bad a "~a requires a compute kernel" op))
                (when (and (eq? op 'shared-ref) (not (and shared reading?)))
                  (bad a "Read shared counters only in the result after a barrier"))
                (let ([v (sub (car args))])
                  (require-type (car args) v 'float)
                  (emit (if (eq? op 'input-at) 'vec4 'float) op (list v)))]
               [(vertex)
                (unless (and (eq? current-stage ':vertex) (not varyings) (pair? args))
                  (bad a "Use one (vertex clip-position {.varying value ...}) in the vertex stage"))
                (let* ([clip (sub (car args))] [rest (cdr args)])
                  (require-type (car args) clip 'vec4)
                  (set! varyings '())
                  (unless (null? rest)
                    (unless (and (even? (length rest)) (<= 4 (length rest) 34)
                                 (eq? (raw (car rest)) (string->symbol "{"))
                                 (eq? (raw (car (last-pair rest))) (string->symbol "}")))
                      (bad a "Expected up to sixteen named vertex outputs"))
                    (let loop ([xs (cdr rest)] [out '()])
                      (if (null? (cdr xs)) (set! varyings (reverse out))
                          (let* ([k (raw (car xs))] [s (and (symbol? k) (symbol->string k))]
                                 [key (and s (> (string-length s) 1) (char=? (string-ref s 0) #\.)
                                           (string->symbol (substring s 1 (string-length s))))]
                                 [value (sub (cadr xs))])
                            (unless (and key (not (assq key out))) (bad (car xs) "Expected a unique .name"))
                            (numeric (cadr xs) value)
                            (loop (cddr xs) (cons (cons key value) out))))))
                  (make-operand 'vertex (operand-value clip)))]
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
               [(static-if)
                (arity a args 3)
                (let ([v (sub (car args))])
                  (require-type (car args) v 'bool)
                  (case (string->symbol (operand-value v))
                    [(true) (sub (cadr args))]
                    [(false) (sub (caddr args))]
                    [else (bad (car args) "static-if requires a literal boolean or boolean constant")]))]
               [(if) (arity a args 3) (branch (car args) (cadr args) (lambda () (sub (caddr args))))]
               [(cond) (branches args)]
               [else
                (let* ([helper (assq op helpers)]
                       [macro? (and helper (eq? (cadddr helper) 'defmacro))]
                       [vs (if macro? (map (lambda (x) (lambda () (sub x))) args) (map sub args))])
                  (if helper
                      (begin
                        (when (memq op stack) (bad a "Recursive shader helper ~a" op))
                        (arity a vs (length (cadr helper)))
                        (expression (caddr helper) (map cons (cadr helper) vs)
                                    (cons op stack) (+ depth 1)))
                      (operation a op vs)))]))]
          [else (bad a "Expected a shader expression")])))

    (define (compile-stage main)
      (define xs (items main))
      (define stage (raw (caddr xs)))
      (define vertex? (eq? stage ':vertex))
      (define compute? (eq? stage ':compute))
      (define clauses (cdddr xs))
      (define body (car (last-pair clauses)))
      (define header (list-head clauses (- (length clauses) 1)))
      (define env '())
      (define inputs '())
      (define textures '())
      ;; Only top-level phases can synchronize. No helper, conditional or
      ;; early exit can skip a barrier, including in the partial last group.
      (define (compute-body)
        (define parts (cdr (items body)))
        (unless (and shared (pair? parts)) (bad body "Expected (shared size) and a phases result"))
        (let loop ([xs parts] [dirty? #f])
          (if (null? (cdr xs))
              (begin
                (when dirty? (bad (car xs) "Insert (barrier) before the phases result"))
                (set! reading? #t)
                (expression (car xs) env '() 0))
              (let* ([a (car xs)] [op (tag a)] [args (cdr (items a))])
                (case op
                  [(barrier)
                   (arity a args 0)
                   (emit 'void op '())
                   (loop (cdr xs) #f)]
                  [(atomic-add! atomic-max!)
                   (arity a args 2)
                   (let ([vs (map (lambda (item) (expression item env '() 0)) args)])
                     (for-each (lambda (item v) (require-type item v 'float)) args vs)
                     (emit 'void op vs))
                   (loop (cdr xs) #t)]
                  [else (bad a "Expected atomic-add!, atomic-max! or barrier")])))))
      (define seen '())
      (define (bind! a key v)
        (when (assq key env) (bad a "Duplicate stage binding ~a" key))
        (set! env (cons (cons key v) env)))
      (define (slot f)
        (let ([type (cadr f)] [index (caddr f)])
          (if (eq? type 'mat4)
              (emit 'mat4 'mat4
                (map (lambda (k) (make-operand 'vec4 (format "params[~a]" (+ index k)))) (iota 4)))
              (make-operand type (format "params[~a].~a" index (substring "xyzw" 0 (width type)))))))
      (set! steps '()) (set! counter 0) (set! visits 0) (set! fields '()) (set! varyings #f)
      (set! group #f) (set! shared #f) (set! reading? #f)
      (set! current-stage stage)
      (when compute?
        (unless (and (pair? header) (= (length (items (car header))) 2))
          (bad main "Expected :compute [index value] (workgroup size) expression"))
        (let ([p (parameters (car header))])
          (bind! main (car p) (make-operand 'float "float(idx)"))
          (bind! main (cadr p) (make-operand 'vec4 "recordValue")))
        (set! header (cdr header)))
      (for-each
        (lambda (a)
          (define key (tag a))
          (define args (cdr (items a)))
          (when (memq key seen) (bad a "Duplicate stage declaration ~a" key))
          (set! seen (cons key seen))
          (case key
            [(shared)
             (arity a args 1)
             (set! shared (raw (car args)))
             (unless (and compute? (fixnum? shared) (<= 1 shared 4096))
               (bad a "Compute shared size must be an integer from 1 through 4096"))]
            [(workgroup)
             (arity a args 1)
             (set! group (raw (car args)))
             (unless (and compute? (fixnum? group) (<= 1 group 128))
               (bad a "Compute workgroup size must be an integer from 1 through 128"))]
            [(inputs)
             (when compute? (bad a "Compute receives [index value]"))
             (set! inputs (field-layout a 'inputs))
             (when (> (length inputs) 16) (bad a "At most 16 stage inputs"))
             (for-each (lambda (f i)
               (bind! a (car f) (make-operand (cadr f) (format "inputData.a~a" i))))
               inputs (iota (length inputs)))]
            [(uniforms)
             (set! fields (field-layout a 'uniforms))
             (for-each (lambda (f) (bind! a (car f) (slot f))) fields)]
            [(textures)
             (arity a args 1)
             (set! textures (parameters (car args)))
             (when (or compute? (> (length textures) 8)) (bad a "Graphics stages support up to eight textures"))
             (for-each (lambda (key i) (bind! a key (make-operand 'texture (format "image~a" i))))
                       textures (iota (length textures)))]
            [else (bad a "Unknown stage declaration")]))
        header)
      (when (and compute? (not group)) (bad main "Expected (workgroup size)"))
      (when (and shared (not (eq? (tag body) 'phases))) (bad body "Expected (phases ... result)"))
      (let ([result (if shared (compute-body) (expression body env '() 0))])
        (require-type body result (if vertex? 'vertex 'vec4))
        (make-shader fields (reverse steps) result stage inputs varyings textures group shared)))
    (define (pipeline)
      (let* ([v (assq ':vertex stages)] [f (assq ':fragment stages)] [c (assq ':compute stages)])
        (cond
          [c (when (or v f) (bad (cdr c) "Keep compute in a separate pipeline"))
             (list (compile-stage (cdr c)))]
          [else
           (unless (and v f) (bad (cdar stages) "A graphics pipeline needs :vertex and :fragment"))
           (let* ([vertex (compile-stage (cdr v))] [fragment (compile-stage (cdr f))]
                  [out (map (lambda (p) (list (car p) (operand-type (cdr p)))) (shader-outputs vertex))]
                  [in (map (lambda (p) (list-head p 2)) (shader-inputs fragment))])
             (unless (equal? out in)
               (bad (cdr f) "Fragment inputs ~s do not match vertex outputs ~s" in out))
             (list vertex fragment))])))
    (for-each
      (lambda (a)
        (let ([xs (items a)])
          (case (tag a)
            [(defconst)
             (unless (and (= (length xs) 3)
                          (or (real? (raw (caddr xs))) (boolean? (raw (caddr xs)))))
               (bad a "Expected (defconst name number-or-boolean)"))
             (let ([key (declare (cadr xs) (map car constants))])
               (set! constants (cons (cons key (expression (caddr xs) '() '() 0)) constants)))]
            [(defn defmacro)
             (unless (= (length xs) 4) (bad a "Expected a name, argument list and expression"))
             (let ([key (declare (cadr xs) (map car helpers))])
               (set! helpers (cons (list key (parameters (caddr xs)) (cadddr xs) (tag a)) helpers)))]
            [(defshader)
             (unless (>= (length xs) 4) (bad a "Incomplete defshader"))
             (unless (eq? (raw (cadr xs)) (string->symbol name))
               (bad (cadr xs) "Shader name must match the filename ~a.moi" name))
             (let ([stage (raw (caddr xs))])
               (unless (memq stage '(:vertex :fragment :compute)) (bad (caddr xs) "Unknown shader stage"))
               (when (or (and main (not pipeline?)) (assq stage stages)) (bad a "Duplicate shader stage"))
               (set! stages (cons (cons stage a) stages)))
             (set! main a)]
            [else (bad a "Expected defn or defshader")]))) forms)
    (when (and (not main) (not (eq? pipeline? 'library)))
      (raise (make-shader-language-error name 0 0 "Missing defshader")))
    (cond
      [(eq? pipeline? 'library) (when main (bad main "Shader libraries may only contain helpers, macros and constants"))]
      [pipeline? (pipeline)]
      [else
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
        (set! fields (cond [block (field-layout block 'canvas)]
                           [(= 4 (length params)) (list (list (cadddr params) 'vec4 0))]
                           [else '()]))
        (let* ([env (append (map variable (list-head params 3)
                                  '(texture vec2 vec4) '("image" "uv" "color"))
                            (map uniform fields))]
               [last (car (last-pair body))]
               [result (expression last env '() 0)])
          (require-type last result 'vec4)
          (make-shader fields (reverse steps) result 'canvas '() #f '() #f #f))))]))

  (include "tools/cli/shader-stages.ss")
  (define (shader-source program backend)
    (define gl? (eq? backend 'glsl))
    (define hlsl? (eq? backend 'hlsl))
    (define out (open-output-string))
    (define (type-name t)
      (cond [(or gl? (memq t '(float bool))) (symbol->string t)]
            [(eq? t 'mat4) "float4x4"] [else (format "float~a" (width t))]))
    (define (infix args separator)
      (apply string-append (car args) (map (lambda (item) (string-append separator item)) (cdr args))))
    (define (call fn args) (string-append fn "(" (infix args ", ") ")"))
    (define (render-effect op args)
      (case op
        [(barrier) (fprintf out "    ~a;\n" (group-barrier hlsl?))]
        [else
         (let ([i (car args)] [v (cadr args)] [add? (eq? op 'atomic-add!)])
           (fprintf out "    if (idx < limits.x && ~a >= 0.0 && ~a < ~a.0 && ~a > 0.0)\n"
                    i i (shader-shared program) v)
           (fprintf out (if hlsl? "        Interlocked~a(scratch[uint(~a)], uint(min(~a, 16777215.0)));\n"
                            "        atomic_fetch_~a_explicit(&scratch[uint(~a)], uint(min(~a, 16777215.0)), memory_order_relaxed);\n")
                    (if hlsl? (if add? "Add" "Max") (if add? "add" "max")) i v))]))
    (define (render op args)
      (case op
        [(input-at shared-ref)
         (let* ([i (car args)] [input? (eq? op 'input-at)]
                [size (if input? "inputCount" (format "~au" (shader-shared program)))]
                [slot (format "min(uint(max(~a, 0.0)), ~a - 1u)" i size)])
           (format "(~a >= 0.0 && ~a < float(~a)) ? ~a : ~a" i i size
             (cond [input? (format (if hlsl? "asfloat(dataIn.Load4(~a * 16u))" "dataIn[~a]") slot)]
                   [hlsl? (format "float(scratch[~a])" slot)]
                   [else (format "float(atomic_load_explicit(&scratch[~a], memory_order_relaxed))" slot)])
             (if input? "float4(0.0, 0.0, 0.0, 0.0)" "0.0")))]
        [(vec2 vec3 vec4)
         (call (type-name op) (if (and hlsl? (= (length args) 1))
                                  (make-list (width op) (car args)) args))]
        [(mat4)
         (let ([m (call (type-name 'mat4) args)]) (if hlsl? (call "transpose" (list m)) m))]
        [(matrix-product) (if hlsl? (call "mul" args) (infix args " * "))]
        [(sample)
         (let* ([image (car args)] [sampler (string-append "sampling" (substring image 5 (string-length image)))]
                [vertex? (eq? (shader-stage program) ':vertex)])
           (case backend
             [(glsl) (call "texture" args)]
             [(hlsl) (call (string-append image (if vertex? ".SampleLevel" ".Sample"))
                           (append (cons sampler (cdr args)) (if vertex? '("0.0") '())))]
             [(metal) (call (string-append image ".sample") (append (cons sampler (cdr args))
                                                         (if vertex? '("level(0.0)") '())))]))]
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
    (if (not (eq? (shader-stage program) 'canvas))
        (stage-header program out hlsl? type-name)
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
        [else (error 'shader-source "Unknown shader backend" backend)]) out))
    (for-each
      (lambda (step)
        (let ([v (car step)] [op (cadr step)] [args (map operand-value (caddr step))])
          (if (eq? (operand-type v) 'void) (render-effect op args)
              (fprintf out "    ~a ~a = ~a;\n" (type-name (operand-type v)) (operand-value v)
                       (render op args)))))
      (shader-body program))
    (let ([value (operand-value (shader-result program))])
      (case (shader-stage program)
        [(:vertex)
         (fprintf out "    Output outputData;\n    outputData.pos = ~a;\n" value)
         (for-each (lambda (v i) (fprintf out "    outputData.a~a = ~a;\n" i (operand-value (cdr v))))
                   (shader-outputs program) (iota (length (shader-outputs program))))
         (display "    return outputData;\n}\n" out)]
        [(:compute)
         (when (shader-shared program) (display "    if (idx >= limits.x) return;\n" out))
         (fprintf out (if hlsl? "    dataOut.Store4(idx * 16, asuint(~a));\n}\n"
                                     "    dataOut[idx] = ~a;\n}\n") value)]
        [else (fprintf out "    ~a ~a;\n}\n" (if gl? "result =" "return") value)]))
    (get-output-string out)))
