(import (chezscheme) (only (moi test) expect expect-raises) (prefix (moi layout) l:) (only (moi state) event-fn))
(expect (= 3 (l:clamp 1 3 6) (l:clamp 3 1 6) (l:clamp 6 1 3)))
(expect (guard (e [(assertion-violation? e) #t]) (l:clamp 0 1 0) #f))
(expect ((event-fn 'edit) #f) => '(edit #f))
(let* ([n 0] [send (event-fn 'field (begin (set! n (+ n 1)) n) 2)])
  (expect (map send '(a b)) => '((field 1 2 a) (field 1 2 b)))
  (expect (= n 1)))
(define b (l:bounds 10 20 100 60))
(define a (l:item 'a 20 16))
(define c (l:item 'c #f #f))
(define (check box expected)
  (expect (map (lambda (f) (f box)) (list l:x l:y l:width l:height)) => expected))
(define r (l:row b 4 'center a c))
(check (l:bounds-of r 'a) '(10 42 20 16))
(check (l:bounds-of r 'c) '(34 20 76 60))
(check (l:bounds-of (l:column b 4 'end a c) 'a) '(90 20 20 16))
(expect (eq? (l:hit-test r 10 42) 'a))
(expect (not (l:hit-test r 30 42)))
(expect (not (l:hit-test r 110 30)))
(expect (eq? (l:hit-test (l:stack b 'center 'center c a) 60 50) 'a))
(define limited (l:row b 0 'start (l:item 0 (l:flex 2 10 22) #f) c))
(check (l:bounds-of limited 'c) '(32 20 78 60))
(define narrow (l:row (l:bounds 0 0 10 10) 2 'start a (l:item 'b 20 2)))
(check (l:bounds-of narrow 'a) '(0 0 4 10))
(check (l:inset b 200) '(110 80 0 0))
(define swap (l:row b 4 'center c a))
(check (l:bounds-of (l:interpolate r swap 1/2) 'a) '(50 42 20 16))
(expect (not (l:bounds-of (l:interpolate r (l:row b 0 'start c) 1) 'a)))
(expect-raises condition? (l:row b 0 'start a a))
(expect-raises condition? (l:flex 1 4 2))
(expect (not (l:hit-test (l:row b 0 'start) 5 0)))
(display "PASS responsive layout, constraints, hit tests and identity\n")

;; Shrink through the point where capped gaps consume the entire axis.
(for-each
  (lambda (direction)
    (for-each
      (lambda (span)
        (let* ([items (map (lambda (k) (l:item k #f #f)) (iota 32))]
               [wide (apply l:grid (l:bounds 0 0 320.0 span) 4 16 direction items)]
               [tall (apply l:grid (l:bounds 0 0 span 320.0) 8 16 direction items)])
          (do ([i 0 (+ i 1)]) ((= i 32))
            (expect (zero? (l:height (l:bounds-of wide i))))
            (expect (zero? (l:width (l:bounds-of tall i)))))))
      '(58 58.0 0.0 0.1 112.0)))
  '(ltr rtl))
(do ([n 2 (+ n 1)]) ((> n 16))
  (do ([p 1 (+ p 1)]) ((> p 2400))
    (let ([box (l:bounds-of (l:grid (l:bounds 0 0 (/ p 10.0) 300.0) n 16 'ltr c) 'c)])
      (expect (>= (l:width box) 0)))))
(expect-raises condition? (l:bounds 0 0 -0.01 1))
(display "PASS fractional grid gap limits in both directions and on both axes\n")

(for-each
  (lambda (n)
    (let* ([keys (append (list 'a (string-copy "title") (expt 2 80)) (iota (- n 3)))]
           [children (map (lambda (k) (l:item k #f #f)) keys)]
           [from (apply l:stack b 'start 'start children)]
           [to (apply l:stack (l:bounds 30 40 100 60) 'start 'start
                 (cons (l:item 'new #f #f) (cdr children)))]
           [mid (l:interpolate from to 1/2)])
      (check (l:bounds-of mid (string-copy "title")) '(20 30 100 60))
      (check (l:bounds-of mid (expt 2 80)) '(20 30 100 60))
      (check (l:bounds-of mid 'new) '(30 40 100 60))
      (expect (not (l:bounds-of mid 'a)))
      (expect (= (l:hit-test mid 50 50) (- n 4)))
      (expect-raises condition?
        (apply l:stack b 'start 'start (cons (l:item "title" 1 1) children)))))
  '(16 17 3200))
(display "PASS indexed placement and interpolation preserve key equality and hit order\n")

(for-each
  (lambda (scale)
    (for-each
      (lambda (w)
        (let* ([safe (l:inset (l:bounds 0 0 (/ w scale) 520) 12 16 24 32)]
               [bar (lambda (dir)
                      (l:anchored-row safe 400 52 'center 'end dir 8 'center
                        (l:item 'score #f 16) (l:item 'play 60 48) (l:item 'chips #f 16)))]
               [left (bar 'ltr)] [right (bar 'rtl)] [play (l:bounds-of left 'play)])
          (expect (= 438 (l:y play)))
          (expect (= (l:x (l:bounds-of left 'score)) (l:x (l:bounds-of right 'chips))))
          (expect (= (l:x play) (l:x (l:bounds-of right 'play))))
          (expect (eq? 'play (l:hit-test right (+ 1 (l:x play)) 440)))
          (expect (not (l:hit-test left (- (l:x play) 1) 460)))))
      '(360 900 2340)))
  '(1 3/2 2))
(expect-raises condition? (l:anchor b 40 20 'start 'end 'invalid))
(check (l:anchor b 40 20 'start 'end 'rtl) '(70 60 40 20))

(let ([points '((0 0) (10 0) (10 10) (5 5) (0 10))] [pi (acos -1)])
  (for-each
    (lambda (path)
      (expect (l:in-polygon? path 5 5))
      (expect (l:in-polygon? path 5 4))
      (expect (not (l:in-polygon? path 5 9))))
    (list points (reverse points)))
  (expect (l:near-path? '((2 1) (2 1) (4 1)) 1 5 1))
  (expect (not (l:near-path? points 1 0 5)))
  (expect (l:in-arc? 10 10 5 pi (* 2 pi) 2 10 5))
  (expect (l:in-arc? 10 10 5 0 (- pi) 2 15 11))
  (expect (not (l:in-arc? 10 10 5 0 (- pi) 2 10 15)))
  (expect (not (l:in-arc? 10 10 5 pi pi 2 5 10)))
  (expect (l:in-arc? 10 10 5 0 (* -4 pi) 2 10 15)))
