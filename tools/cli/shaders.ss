;; Package shaders live under shaders/pipelines. The top-level fragment
;; programs used by canvas/shader-image keep their original ABI.
(define (shader-tools format)
  (define (required p tool)
    (ensure (file? p) "Missing ~a for ~a shaders. Expected ~a" tool format p)
    p)
  (cond
    [(equal? format "dxil")
     (let ([dir (path (slashes (env "WindowsSdkVerBinPath" "")) "x64")])
       (map (lambda (n) (required (path dir n) "Windows SDK DXC"))
            '("dxc.exe" "dxcompiler.dll" "dxil.dll")))]
    [(equal? format "metallib")
     (map (lambda (n)
            (guard (e [else (fail "Missing Xcode Metal compiler tool ~a" n)])
              (required (trim (capture "xcrun" "-sdk" "macosx" "--find" n)) n)))
          '("metal" "metallib"))]
    [(equal? target "linux")
     (let ([file (find file? (map (lambda (d) (path d "glslc")) (split (env "PATH" "") sep)))])
       (ensure file "Missing glslc for SPIR-V shaders. Install the Vulkan shader compiler.")
       (list file))]
    [else
     (install! "shaders")
     (list (required (exe (path android "ndk/28.2.13676358/shader-tools"
                           (cat (if mac? "darwin" host) "-x86_64/glslc"))) "NDK glslc"))]))

;; Single-stage, self-contained files with explicit SDL bindings. Ignore
;; comments, including commented-out registers. Forbid hidden dependencies.
(define (shader-code file metal?)
  (define s (text file))
  (define out (open-output-string))
  (let loop ([i 0])
    (cond
      [(= i (len s)) (get-output-string out)]
      [(and (< (+ i 1) (len s)) (char=? (string-ref s i) #\/)
            (char=? (string-ref s (+ i 1)) #\/))
       (loop (or (find-at s "\n" i) (len s)))]
      [(and (< (+ i 1) (len s)) (char=? (string-ref s i) #\/)
            (char=? (string-ref s (+ i 1)) #\*))
       (let ([end (find-at s "*/" (+ i 2))])
         (ensure end "Unterminated shader comment in ~a" file)
         (loop (+ end 2)))]
      [(char=? (string-ref s i) #\#)
       (let ([end (or (find-at s "\n" i) (len s))])
         (ensure (and metal? (equal? (trim (substring s i end)) "#include <metal_stdlib>"))
                 "Use self-contained pipeline shaders without preprocessor directives in ~a" file)
         (loop end))]
      [else (write-char (string-ref s i) out) (loop (+ i 1))])))

(define (shader-entry? source stage entry metal?)
  ;; Preserve identifier boundaries. A suffix of another function name
  ;; cannot satisfy the requested entry, even with whitespace before '('.
  (define (id? c) (or (alnum? c) (char=? c #\_)))
  (define (skip i pred)
    (if (and (< i (len source)) (pred (string-ref source i))) (skip (+ i 1) pred) i))
  (let next ([i 0] [qualified? (not metal?)])
    (let ([start (skip i (lambda (c) (not (id? c))))])
      (and (< start (len source))
           (let* ([end (skip start id?)] [word (substring source start end)]
                  [j (skip end char-whitespace?)])
             (or (and qualified? (equal? word entry) (< j (len source)) (char=? (string-ref source j) #\())
                 (next end (or qualified? (equal? word stage)))))))))

(define (shader-bindings! stage entry resources file metal?)
  (define source (shader-code file metal?))
  (define code (list->string (remp char-whitespace? (string->list source))))
  (define (count name max)
    (let ([n (ref resources name 0)])
      (ensure (and (fixnum? n) (<= 0 n max)) "Invalid ~a count in ~a (0..~a)" name file max)
      n))
  (define ns (count "samplers" 16))
  (define nt (count "storageTextures" 8))
  (define nb (count "storageBuffers" 8))
  (define nu (count "uniformBuffers" 4))
  (define space (if (equal? stage "vertex") 0 2))
  (define (expected prefix n set)
    (map (lambda (i) (if metal? (format "~a(~a)" prefix i) (format "~a~a,space~a" prefix i set))) (iota n)))
  (define (arguments marker end)
    (map (lambda (part)
           (let ([pos (find-at part end)])
             (ensure pos "Incomplete shader binding in ~a" file)
             (take part pos)))
      (cdr (split code marker))))
  (define actual
    (if metal?
        (filter (lambda (s) (exists (lambda (p) (starts? s p)) '("texture(" "sampler(" "buffer(")))
                (arguments "[[" "]]"))
        (arguments "register(" ")")))
  (define wanted
    (if metal?
        (append (expected "texture" (+ ns nt) 0) (expected "sampler" ns 0) (expected "buffer" (+ nu nb) 0))
        (append (expected "t" (+ ns nt nb) space) (expected "s" ns space) (expected "b" nu (+ space 1)))))
  (ensure (shader-entry? source stage entry metal?)
          "Missing ~a entry ~a in ~a" stage entry file)
  (ensure (equal? (sorted wanted) (sorted actual))
          "Shader bindings for ~a in ~a expected ~s, found ~s" stage file wanted actual)
  (append (map (lambda (i) (cons space i)) (iota (+ ns nt nb)))
          (map (lambda (i) (cons (+ space 1) i)) (iota nu))))

;; glslc may remove unused resources or introduce implicit ones. Verify
;; DescriptorSet and Binding decorations on the actual module, even on hits.
(define (verify-spirv! file expected)
  (define b (bytes file))
  (define n (bytevector-length b))
  (define sets '())
  (define slots '())
  (ensure (and (>= n 20) (= (u32 b 0) #x07230203) (zero? (mod n 4))) "Invalid SPIR-V module ~a" file)
  (let loop ([i 20])
    (when (< i n)
      (let* ([words (u16 b (+ i 2))] [end (+ i (* 4 words))])
        (ensure (and (> words 0) (<= end n)) "Invalid SPIR-V instruction in ~a" file)
        (when (and (= words 4) (= (u16 b i) 71)) ; OpDecorate
          (let ([pair (cons (u32 b (+ i 4)) (u32 b (+ i 12)))])
            (case (u32 b (+ i 8))
              [(33) (set! slots (cons pair slots))]
              [(34) (set! sets (cons pair sets))])))
        (loop end))))
  (ensure (and (= (length sets) (length slots) (length expected))
               (for-all (lambda (binding)
                          (exists (lambda (item)
                                    (and (= (cdr item) (car binding))
                                         (member (cons (car item) (cdr binding)) slots)))
                                  sets))
                        expected))
          "Compiled SPIR-V bindings differ from declarations in ~a. Check unused or implicit resources." file))

(define (compile-shader! stage entry input format tools identity out)
  (define flags
    (cond [(equal? format "dxil")
           (list "-T" (cond [(equal? stage "vertex") "vs_6_0"]
                           [(equal? stage "compute") "cs_6_0"] [else "ps_6_0"])
                 "-E" entry "-Qstrip_debug" "-Qstrip_reflect" "-Fo" out input)]
          [(and (equal? format "spv") (equal? (ext input) "frag"))
           (list "-fshader-stage=fragment" "-Werror" "-O" "-o" out input)]
          [(equal? format "spv")
           (list "-x" "hlsl" (cat "-fshader-stage=" stage) (cat "-fentry-point=" entry)
                 "-fauto-combined-image-sampler" "-Werror" "-O" "-o" out input)]
          [else '()]))
  (define key (hash-strings (list "pipeline-1" format identity stage entry (hash-file input)
                                (join (remove input (remove out flags)) " "))))
  (define cache (under build (path "cache/shaders" key)))
  (define (compile!)
    (trace "Compiling ~a shader ~a" format entry)
    (if (equal? format "metallib")
        (scratch work (lambda (d)
          (let ([air (path d "shader.air")])
            (run "xcrun" "-sdk" "macosx" "metal" "-c" input "-o" air)
            (run "xcrun" "-sdk" "macosx" "metallib" air "-o" out))))
        (apply run (car tools) flags))
    (ensure (and (file? out) (<= 1 (size out) mib)) "Expected 1 byte to 1 MiB of ~a for ~a" format entry))
  (mkdirs (parent out))
  (no-clobber out)
  (if cache?
      (with-writer "pipeline-shaders"
        (lambda ()
          (if (restore cache (list out))
              (trace "Reusing ~a shader ~a" format entry)
              (begin (compile!) (store-group cache (list out))))))
      (compile!)))

(define (check-shader file name read src-dir)
  (ensure (<= (size file) 262144) "Shader source too large: ~a" file)
  (let ([src (text file)])
    (guard (e [(shader-language-error? e)
               (let* ([lib (shader-error-file e)]
                      [file (if (starts? lib "lib/") (under src-dir lib) file)]
                      [src (if (starts? lib "lib/") (text file) src)])
               (let loop ([i 0] [line 1] [col 1])
                 (cond [(or (>= i (shader-error-start e)) (= i (len src)))
                        (fail "~a:~a:~a: ~a" file line col (shader-error-message e))]
                       [(char=? (string-ref src i) #\newline) (loop (+ i 1) (+ line 1) 1)]
                       [else (loop (+ i 1) line (+ col 1))])))])
      (read name src (lambda (lib)
        (let ([path (under src-dir (cat "lib/" lib ".moi"))])
          (and (file? path) (<= (size path) 262144) (text path))))))))


(define (project-shaders! dest)
  (define src (and project (path project "shaders")))
  (define manifest (and src (dir? (safe! src)) (under src "pipelines.json")))
  (define formats (cond [(and desktop? mac?) '("metallib")]
                        [(and desktop? windows?) '("dxil" "spv")]
                        [else '("spv")]))
  (define compilers '())
  (define (compiler format)
    (or (assoc format compilers)
        (let* ([tools (shader-tools format)]
               [version (cond [(equal? format "metallib") (capture "xcrun" "--show-sdk-version")]
                              [(equal? format "spv") (capture (car tools) "--version")] [else ""])]
               [item (list format tools (hash-strings (cons version (map hash-file tools))))])
          (set! compilers (cons item compilers))
          item)))
  (define result empty)
  (define pipeline-dir (and manifest (under src "pipelines")))
  (define (generate stage prefix program)
    (define (emit backend)
      (let ([s (shader-source program backend)])
        (when (option 'show-shaders) (printf "--- ~a (~a) ---\n~a" prefix backend s))
        s))
    (cond
      [dest
       (scratch work
         (lambda (d)
           (for-each
             (lambda (format)
               (let* ([tool (compiler format)]
                      [backend (cond [(equal? format "metallib") 'metal]
                                     [(and (equal? format "spv") (eq? (shader-stage program) 'canvas)) 'glsl]
                                     [else 'hlsl])]
                      [ext (if (eq? backend 'glsl) "frag" (symbol->string backend))]
                      [input (path d (cat "stage." ext))]
                      [out (under dest (path "shaders" (cat prefix "." format)))])
                 (save input (emit backend))
                 (compile-shader! stage (if (eq? backend 'metal) "main0" "main")
                                  input format (cadr tool) (caddr tool) out)
                 (when (and (equal? format "spv") (not (eq? (shader-stage program) 'canvas)))
                   (let* ([compute? (equal? stage "compute")] [space (if (equal? stage "vertex") 0 2)]
                          [storage (if compute? '((0 . 0) (1 . 0) (2 . 0)) '())]
                          [uniforms (if (null? (shader-fields program)) '()
                                        (if compute? '((2 . 1)) (list (cons (+ 1 space) 0))))]
                          [samplers (map (lambda (i) (cons space i)) (iota (length (shader-textures program))))])
                     (verify-spirv! out (append storage uniforms samplers)))))) formats)))]
      [(option 'show-shaders)
       (for-each emit (if (eq? (shader-stage program) 'canvas) '(glsl hlsl metal) '(hlsl metal)))]))
  (define (compile-pipeline file)
    (define name (stem file))
    (define (schema f)
      (obj (cons "name" (symbol->string (car f))) (cons "type" (symbol->string (cadr f)))
           (cons "slot" (caddr f))))
    (ensure (and (token? name "_-") (letter? (string-ref name 0)) (equal? name (string-downcase name)))
            "Expected a lowercase pipeline name starting with a letter in ~a" file)
    (ensure (not (ref result name #f)) "Duplicate shader pipeline ~a" name)
    (let ([stages (check-shader (under pipeline-dir file) name read-pipeline-shader src)])
      (set! result (with result name
        (fold-left (lambda (spec p)
          (let* ([stage (substring (symbol->string (shader-stage p)) 1 (len (symbol->string (shader-stage p))))]
                 [group (shader-group p)]
                 [resources (obj (cons "uniformBuffers" (+ (if group 1 0) (if (pair? (shader-fields p)) 1 0)))
                                 (cons "samplers" (length (shader-textures p))))]
                 [data (obj (cons "entry" (if (member "metallib" formats) "main0" "main"))
                            (cons "resources" resources) (cons "formats" (list->vector formats))
                            (cons "inputs" (list->vector (map schema (shader-inputs p))))
                            (cons "uniforms" (list->vector (map schema (shader-fields p))))
                            (cons "uniformBytes" (* 16 (shader-slots p)))
                            (cons "textures" (list->vector (map symbol->string (shader-textures p)))))])
            (generate stage (cat "pipelines/" name "." stage) p)
            (with spec stage (if group
              (with (with data "workgroup" group) "resources"
                    (with (with resources "storageBuffers" 1) "readWriteStorageBuffers" 1))
              data)))) empty stages)))))
  (define (canvas-files files)
    (define used '())
    (for-each
      (lambda (file)
        (let* ([name (stem file)] [key (string-downcase name)] [input (under src file)])
          (ensure (and (token? name "_-") (letter? (string-ref name 0)))
                  "Use a shader name starting with a letter in ~a" file)
          (when (or (member key used)
                    (exists (lambda (suffix) (member (cat key suffix) files)) '(".hlsl" ".frag" ".metal")))
            (fail "Duplicate canvas shader ~a. Choose one .moi or handwritten source family." name))
          (set! used (cons key used))
          (generate "fragment" name (check-shader input name read-canvas-shader src))))
      (filter (lambda (file) (and (equal? (ext file) "moi") (file? (under src file)))) (names src))))
  (define (process name stage spec)
    (validate-keys spec '("entry" "resources" "hlsl" "metal") (cat name "." stage))
    (let* ([entry (ref spec "entry")] [resources (ref spec "resources")]
           [prefix (cat name "." stage)] [metal? (member "metallib" formats)]
           [language (if metal? "metal" "hlsl")] [source (ref spec language)])
      (ensure (and (token? entry "_") (not (digit? (string-ref entry 0)))) "Invalid shader entry for ~a" prefix)
      (validate-keys resources '("samplers" "storageTextures" "storageBuffers" "uniformBuffers") prefix)
      (ensure (and (token? source "._-") (equal? (ext source) language))
              "Missing ~a variant for ~a" language prefix)
      (let ([input (under src (path "pipelines" source))])
        (ensure (file? input) "Missing ~a variant for ~a at ~a" language prefix input)
        (let ([bindings (shader-bindings! stage entry resources input metal?)])
          (when dest
            (for-each (lambda (format)
              (let ([tool (compiler format)]
                    [out (under dest (path "shaders/pipelines" (cat prefix "." format)))])
                (compile-shader! stage entry input format (cadr tool) (caddr tool) out)
                (when (equal? format "spv") (verify-spirv! out bindings)))) formats))))
      (obj (cons "entry" entry) (cons "resources" resources) (cons "formats" (list->vector formats)))))
  (when manifest (canvas-files (map string-downcase (names src))))
  (when (file? manifest)
    (let ([data (read-json manifest)])
      (ensure (and (json:object? data) (pair? (keys data))) "Expected named programs in shaders/pipelines.json")
      (for-each (lambda (name)
        (let ([program (ref data name)])
          (ensure (and (token? name "_-") (equal? name (string-downcase name))) "Invalid shader program name ~s" name)
          (validate-keys program '("vertex" "fragment") name)
          (let* ([v (process name "vertex" (ref program "vertex"))]
                 [f (process name "fragment" (ref program "fragment"))])
            (set! result (with result name (obj (cons "vertex" v) (cons "fragment" f))))))) (keys data))))
  (when (and pipeline-dir (dir? pipeline-dir))
    (for-each compile-pipeline
      (filter (lambda (file) (and (equal? (ext file) "moi") (file? (under pipeline-dir file))))
              (names pipeline-dir))))
  (when (and dest (pair? (keys result)))
    (let ([out (under dest "shaders/pipelines.json")])
      (no-clobber out)
      (write-json out result))))
