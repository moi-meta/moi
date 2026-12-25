;; Shared by the resolver and language server. The first 64 characters
;; still identify the published archive. '+' cannot occur in a flag.
(define (package-cache-key pin)
  (define (valid? s)
    (and (string? s) (<= 1 (string-length s) 32)
         (char<=? #\a (string-ref s 0) #\z)
         (for-all (lambda (c) (or (char<=? #\a c #\z) (char<=? #\0 c #\9) (char=? c #\-)))
                  (string->list s))))
  (let* ([flags (vector->list (json:ref pin "features" '#()))]
         [sha (string-downcase (json:ref pin "sha256"))])
    (unless (and (for-all valid? flags) (<= (length flags) 32))
      (error 'features "Expected up to 32 lowercase feature names of at most 32 characters"))
    (let ([key (apply string-append sha (map (lambda (s) (string-append "+" s)) (list-sort string<? flags)))])
      (when (> (string-length key) 160) (error 'features "Combined feature names exceed 96 characters"))
      key)))
