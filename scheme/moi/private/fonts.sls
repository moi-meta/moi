(library (moi private fonts)
  (export family family? resolve font-path?)
  (import (chezscheme))

  (define (font-path? v)
    (or (not v)
        (and (string? v) (> (string-length v) 0)
             (let loop ([i 0] [first? #t])
               (if (= i (string-length v)) (not first?)
                   (let ([ch (string-ref v i)])
                     (and (not (memv ch '(#\\ #\: #\nul)))
                          (not (and first? (memv ch '(#\. #\/))))
                          (loop (+ i 1) (char=? ch #\/)))))))))
  ;; Resolve once, without file IO in measurement or painting. Ties
  ;; choose the lighter available face. Preserve its actual weight so
  ;; Pango selects the right member even when several share a family.
  (define-record-type faces (fields slots))
  (define family? faces?)
  (define (family regular medium semibold bold)
    (define (entry path n)
      (and path (cons (string->immutable-string path) n)))
    (unless (and regular (for-all font-path? (list regular medium semibold bold)))
      (error 'font-family "expected a regular font asset and optional relative asset paths"))
    (let ([r (entry regular 400)] [m (entry medium 500)]
          [s (entry semibold 600)] [b (entry bold 700)])
      (make-faces (vector r (or m r) (or s m b r) (or b s m r)))))
  (define (resolve family weight)
    (vector-ref (faces-slots family)
      (case weight
        [(normal) 0] [(medium) 1] [(semibold) 2] [(bold) 3]
        [else (error 'font-face "unknown font weight" weight)]))))
