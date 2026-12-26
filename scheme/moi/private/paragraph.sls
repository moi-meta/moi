(library (moi private paragraph)
  (export style prepare metric-scale metric-line
          layout? layout-width layout-height layout-size layout-font layout-weight
          layout-align layout-step layout-rows layout-truncated? lines)
  (import (chezscheme) (only (moi text) grapheme-breaks text-direction)
          (prefix (moi layout) l:) (only (moi private control-metrics) measure-width))

  ;; Keep wrapping independent of SDL. A headless tree supplies its own
  ;; metrics. The renderer measures the actual shaped string, including
  ;; the ellipsis, rather than adding up individual glyph widths.
  (define (style wrap limit leading align overflow)
    (unless (memq wrap '(word grapheme none))
      (error 'paragraph "expected word, grapheme or none" wrap))
    (unless (or (not limit) (and (fixnum? limit) (<= 1 limit 4096)))
      (error 'paragraph "expected #f or 1 to 4096 lines" limit))
    (unless (and (real? leading) (<= 1 leading 8))
      (error 'paragraph "expected line-height from 1 to 8" leading))
    (unless (memq align '(start center end left right))
      (error 'paragraph "expected start, center, end, left or right" align))
    (unless (memq overflow '(clip ellipsis))
      (error 'paragraph "expected clip or ellipsis" overflow))
    (list wrap limit leading align overflow))

  (define-record-type layout
    (fields width height size font weight align step rows truncated?))
  ;; Store the directed paint string and final shaped extent with each
  ;; visible line. Never hand a cached list spine to the caller.
  (define (lines layout) (map (lambda (row) (string-copy (car row))) (layout-rows layout)))
  (define (break-lines text width size font weight options)
    (define wrap (car options))
    (define limit (or (cadr options) 4096))
    (define step (ceiling (* size (caddr options))))
    (define align (list-ref options 3))
    (define dots? (eq? (list-ref options 4) 'ellipsis))
    (define ends (list->vector (grapheme-breaks text)))
    (define last (- (vector-length ends) 1))
    (define (index i) (vector-ref ends i))
    (define (ch i) (string-ref text (index i)))
    (define (newline? i) (memv (ch i) '(#\newline #\return #\x2028 #\x2029)))
    (define (space? i)
      (and (char-whitespace? (ch i)) (not (memv (ch i) '(#\xa0 #\x202f)))))
    (define (slice a b) (substring text (index a) (index b)))
    (define (paragraph-end i)
      (if (or (= i last) (newline? i)) i (paragraph-end (+ i 1))))
    (define (trim a b)
      (if (and (> b a) (space? (- b 1))) (trim a (- b 1)) b))
    (define (skip i end)
      (if (and (< i end) (space? i)) (skip (+ i 1) end) i))
    (define (word a b)
      (cond [(<= b a) #f]
            [(space? (- b 1)) (let ([j (trim a b)]) (and (> j a) j))]
            [else (word a (- b 1))]))
    (define (direct s dir)
      (if (or (zero? (string-length s)) (eq? dir 'neutral) (eq? dir (text-direction s)))
          s (string-append (if (eq? dir 'rtl) "\x200f;" "\x200e;") s)))
    (define (measure s)
      (if (string=? s "") 0 ((measure-width) s size font weight)))
    ;; Exponential probing keeps a narrow column of long words linear in
    ;; the input length. Native labels accept at most 8192 scalars.
    (define (fit a end dir suffix)
      (define (fits? b)
        (and (<= (- (index b) (index a)) 8190)
             (<= (measure (direct (string-append (slice a b) suffix) dir)) width)))
      (let probe ([lo a] [hi (min end (+ a 8))])
        (cond [(fits? hi)
               (if (= hi end) end (probe hi (min end (+ hi (- hi a)))))]
              [else
               (let search ([lo lo] [hi hi])
                 (let ([m (div (+ lo hi) 2)])
                   (cond [(= m lo) lo]
                         [(fits? m) (search m hi)]
                         [else (search lo m)])))])))
    (define (emit a b dir lost?)
      (let* ([ellipsize? (and lost? dots?)]
             [shown (cond
                      [ellipsize?
                       (if (> (measure "…") width) ""
                           (let* ([n (fit a b dir "…")] [n (if (eq? wrap 'word) (trim a n) n)])
                             (string-append (slice a n) "…")))]
                      [(> (- (index b) (index a)) 8190) "\xfffd;"]
                      [else (slice a b)])]
             [s (string->immutable-string shown)]
             [paint (string->immutable-string (direct s dir))]
             [box (and (metric-line) (not (string=? paint ""))
                       ((metric-line) size paint font weight))])
        (list s paint (if box (l:width box) (measure paint)) (and box (l:height box)))))
    (let block ([a 0] [left limit] [out '()] [lost? #f])
      (let* ([end (paragraph-end a)] [dir (text-direction (slice a end))])
        (let line ([a a] [left left] [out out] [lost? lost?])
          (let* ([bound (fit a end dir "")]
                 [cut? (< bound end)]
                 [soft? (and cut? (not (eq? wrap 'none)))]
                 [split (and soft? (eq? wrap 'word)
                             (if (space? bound) (trim a bound) (word a bound)))]
                 [b (cond [(not cut?) end]
                          [(and split (> split a)) split]
                          [else (max bound (+ a 1))])]
                 [next (cond [(not soft?) end] [(and split (> split a)) (skip b end)] [else b])]
                 [more? (or (< next end) (< end last))]
                 [elide? (or (and cut? (or (not soft?) (= bound a)))
                             (and (= left 1) more?))]
                 [row (emit a b dir elide?)]
                 [out (cons row out)] [lost? (or lost? elide?)])
            (cond [(or (= left 1) (not more?))
                   (make-layout width (* step (length out)) size font weight align step (reverse out) lost?)]
                  [(< next end) (line next (- left 1) out lost?)]
                  [else (block (+ end 1) (- left 1) out lost?)]))))))

  ;; Keep a small per-thread cache. Compare immutable snapshots so mutating
  ;; a caller's string cannot invalidate the key. Bypass large documents.
  (define recent (make-thread-parameter '()))
  (define metric-scale (make-parameter (lambda () 1)))
  (define metric-line (make-parameter #f))
  (define (prepare text width size font weight options)
    (unless (and (string? text) (<= (string-length text) 65536)
                 (real? width) (finite? width) (>= width 0)
                 (real? size) (< 0 size 1025))
      (error 'layout-text "expected up to 65536 characters, finite nonnegative width and a valid font size"))
    (let* ([scale ((metric-scale))]
           [font (if (string? font) (string->immutable-string font) font)]
           [key (and (<= (string-length text) 8192)
                     (list (measure-width) (metric-line) scale width size font weight options text))]
           [found (and key (assoc key (recent)))])
      (if found (cdr found)
          (let ()
            (do ([i 0 (+ i 1)]) ((= i (string-length text)))
              (when (char=? #\nul (string-ref text i)) (error 'layout-text "embedded NUL")))
            (let ([result (break-lines text width size font weight options)])
              (when key
                (let ([saved (list (measure-width) (metric-line) scale width size font
                                   weight options (string->immutable-string text))]
                      [prior (recent)])
                  (recent (cons (cons saved result)
                                (if (< (length prior) 24) prior (list-head prior 23))))))
              result))))))
