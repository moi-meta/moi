;; Run in a fresh Chez process. Pass "baseline" for SDKs before 0.67.
(import (chezscheme) (prefix (moi view tree) tree/) (prefix (moi layout) layout/))
(define env (environment '(chezscheme) '(prefix (moi ui) ui/) '(prefix (moi view tree) tree/)))
(define area (layout/bounds 0 0 800 20000))
(define (now)
  (let ([t (current-time 'time-monotonic)])
    (+ (* 1000000000 (time-second t)) (time-nanosecond t))))
(define (measure name count run)
  (define-values (times sizes)
    (begin
      (run)
      (let loop ([n 7] [times '()] [sizes '()])
        (if (= n 0) (values times sizes)
            (begin
              (collect)
              (let* ([bytes (sstats-bytes (statistics))] [start (now)])
                (do ([i 0 (+ i 1)]) ((= i count)) (run))
                (let* ([duration (- (now) start)] [size (- (sstats-bytes (statistics)) bytes)])
                  (loop (- n 1) (cons duration times) (cons size sizes)))))))))
  (printf "  ~a: ~,2f us, ~d bytes per iteration~%" name
    (/ (list-ref (sort < times) 3) count 1000.0)
    (round (/ (list-ref (sort < sizes) 3) count))))
;; Explicit entry and plain entry share geometry. Measure the incremental
;; cost on a fresh tree without depending on an OS keyboard or a timer.
(when (member "sheet" (command-line))
  (for-each
    (lambda (request?)
      (let* ([box (layout/bounds 0 0 360 640)]
             [field (tree/field 'query "Search" "" list)]
             [panel (tree/size 360 180
                      (tree/column 'form 4 'center
                        (tree/button 'first "First" '(first))
                        (if request? (tree/autofocus field) field)))]
             [sheet (tree/modal-layer 'sheet (tree/spacer 'page) panel '(dismiss) 'sheet #t)])
        (measure (if request? "sheet with autofocus" "sheet without autofocus") 1000
          (lambda ()
            (let ([t (tree/make-tree)])
              (tree/reconcile! t sheet box)
              (unless (eq? request? (and (tree/focused t) #t))
                (error 'sheet "wrong focus at mount")))))))
    '(#f #t))
  (exit 0))
;; Rebuild a plain tree after every resize. Keep this compatible with
;; older SDKs so paragraph metadata can be measured in isolation.
(let ([tree (tree/make-tree)] [rows (iota 32)] [frame 0])
  (define (line i)
    (tree/row i 6 'start
      (tree/size 36 28 (tree/spacer 'left))
      (tree/label 'value "A short title")
      (tree/size 36 28 (tree/spacer 'right))))
  (tree/set-reduced-motion! tree #t)
  (measure "32 single-line rows" 1000
    (lambda ()
      (set! frame (+ frame 1))
      (tree/reconcile! tree (apply tree/column 'list 0 'start (map line rows))
        (layout/bounds 0 0 (+ 360 (mod frame 3)) 1200)))))
(define (profile label body)
  (define code `(lambda (s) ,body))
  (define start (now))
  (define first (expand code env))
  (define cold (- (now) start))
  (define build (eval code env))
  (define tree (tree/make-tree))
  (define (render) (tree/reconcile! tree (build "Hello") area))
  (display label) (newline)
  (printf "  first-expand: ~,2f us~%" (/ cold 1000.0))
  (measure 'expand 20 (lambda () (expand code env)))
  (measure 'compile-including-expansion 10 (lambda () (eval code env)))
  (measure 'build 2500 (lambda () (build "Hello")))
  (measure 'build-and-reconcile 150 render)
  (printf "  mounted ~d nodes~%" (length (tree/nodes tree))))
(define (wide explicit?)
  (define (item i)
    (if explicit?
        `(ui/text s (key ',(string->symbol (format "item~a" i))))
        '(ui/text s)))
  `(ui/column ,@(map item (iota 128))))
(parameterize ([generate-inspector-information #f])
  ;; Exclude library initialization from the first expansion measurement.
  (expand '(ui/text "ready") env)
  (profile "Mixed" '(ui/row (ui/text s) (ui/spacer) (ui/button "Open" (on-click '(open)))))
  (profile "128 explicit" (wide #t))
  (unless (member "baseline" (command-line))
    (profile "128 automatic" (wide #f))
    ;; Read just the two screen bodies so the headless run needs no SDL.
    (call-with-input-file "tests/ui-paint.ss"
      (lambda (port)
        (read port) ; imports
        (for-each (lambda (kind)
                    (let ([form (read port)])
                      (unless (equal? (cadr form) (list kind 's))
                        (error 'identity "expected a settings screen" kind))
                      (profile (format "Settings ~a" kind) (caddr form))))
                  '(positional named))))))
