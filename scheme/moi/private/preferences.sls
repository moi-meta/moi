(library (moi private preferences)
  (export preference read-preference preferred-locales watch-preferences! preferences-changed? glass-allowed?)
  (import (chezscheme))

  ;; Keep plain Chez usable for offline capability queries and tooling.
  (define query (and (foreign-entry? "moi_system_preference")
                     (foreign-procedure "moi_system_preference" (int) double)))
  (define tags (and (foreign-entry? "moi_preferred_locales")
                    (foreign-procedure "moi_preferred_locales" () string)))
  ;; Query once. In particular 0 is an observed "off", distinct from
  ;; a missing host, missing setting or unsupported version of the OS.
  (define (read-preference query name)
    (define (sample key) (if query (query key) -1))
    (define (flag key)
      (let ([n (sample key)]) (cond [(= n 0) #f] [(= n 1) #t] [else 'unknown])))
    (case name
      [(appearance)
       (let ([n (sample 0)]) (cond [(= n 1) 'light] [(= n 2) 'dark] [else 'unknown]))]
      [(reduced-motion) (flag 1)]
      [(high-contrast) (flag 2)]
      [(reduced-transparency) (flag 3)]
      [(text-scale)
       (let ([n (sample 4)]) (if (and (finite? n) (positive? n)) n 'unknown))]
      [else (error 'preference "unknown system preference" name)]))
  (define (preference name) (read-preference query name))

  ;; SDL supplies language and optional region, without a guarantee of
  ;; script information. Preserve order and discard empty entries.
  (define (preferred-locales)
    (let ([s (if tags (tags) "")])
      (let loop ([i 0] [start 0] [out '()])
        (cond
          [(or (= i (string-length s)) (char=? (string-ref s i) #\,))
           (let* ([tag (list->string
                         (map (lambda (c) (if (char=? c #\_) #\- c))
                              (string->list (substring s start i))))]
                  [next (if (or (string=? tag "") (member tag out)) out (cons tag out))])
             (if (= i (string-length s)) (reverse next) (loop (+ i 1) (+ i 1) next)))]
          [else (loop (+ i 1) start out)]))))

  (define (snapshot)
    (cons (preferred-locales) (map preference '(appearance reduced-motion high-contrast reduced-transparency text-scale))))
  (define previous #f)
  (define deadline 0)
  (define (watch-preferences! enabled?)
    (unless (boolean? enabled?) (error 'watch! "expected a boolean" enabled?))
    (set! previous (and enabled? (snapshot)))
    (set! deadline 0))
  (define (preferences-changed? now resumed?)
    (and previous (or resumed? (>= now deadline))
         (let* ([current (snapshot)] [changed? (not (equal? previous current))])
           (set! previous current)
           (set! deadline (+ now .5))
           changed?)))

  ;; Multiple glass surfaces can share a frame. Avoid a registry or
  ;; workspace query for each surface, and never query for solid controls.
  (define glass? #t)
  (define refresh-at 0)
  (define (glass-allowed?)
    (let ([now (real-time)])
      (when (>= now refresh-at)
        (set! glass? (not (or (eq? #t (preference 'reduced-transparency))
                             (eq? #t (preference 'high-contrast)))))
        (set! refresh-at (+ now 500)))
      glass?)))
