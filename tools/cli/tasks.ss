;; Repository tasks are explicit so project files can never register commands.
(define (invoke . args) (apply run scheme "--script" (path root "tools/moi.ss") args))
(case (and input (string->symbol input))
  [(test-plugin test-provider test-network test-tar) (load "tests/desktop-probes.ss")]
  [(package-examples release-guide package-demo package-sdk package-editors release-package) (load "tools/cli/distribute.ss")]
  [(verify-apks verify-demo) (load "tests/distribution.ss")]
  [(build-speed) (load "tests/build-speed.ss")]
  [(api-manifest) (load "tools/cli/api-manifest.ss")]
  [(resolve-location)
   (ensure (and (option 'source) (option 'id)) "Expected --source FILE.map --id BUILD.SITE")
   (let ([ids (split (option 'id) ".")])
     (call-with-input-file (absolute (option 'source))
       (lambda (p)
         (ensure (and (= 2 (length ids)) (equal? (read p) (car ids))) "Location belongs to a different build.")
         (let loop ([entry (read p)])
           (ensure (and (pair? entry) (string? (cdr entry))) "Unknown location or invalid source map.")
           (if (equal? (car entry) (cadr ids)) (printf "~a\n" (cdr entry)) (loop (read p)))))))]
  [(reference) (load "tools/cli/reference.ss")]
  [(unicode) (load "tools/cli/unicode.ss")]
  [(test-cli) (run scheme "--libdirs" "scheme" "--script" "tests/toolchain.ss")]
  [else (fail "Unknown SDK task ~a" input)])
