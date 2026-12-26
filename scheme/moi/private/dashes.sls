(library (moi private dashes)
  (export dash-pattern for-each-dash)
  (import (chezscheme))
  (define-record-type pattern (fields dash gap phase))
  (define (valid? x) (and (real? x) (<= -1000000 x 1000000)))
  (define dash-pattern
    (case-lambda
      [(dash gap) (dash-pattern dash gap 0)]
      [(dash gap phase)
       (unless (and (valid? dash) (valid? gap) (valid? phase)
                    (>= dash .001) (>= gap .001))
         (error 'dash-pattern "expected lengths 0.001 to 1000000 and finite phase within ±1000000"))
       (make-pattern (inexact dash) (inexact gap) (mod (inexact phase) (inexact (+ dash gap))))]))
  (define (point? p)
    (and (pair? p) (pair? (cdr p)) (null? (cddr p)) (valid? (car p)) (valid? (cadr p))))
  (define (same? a b) (and (= (car a) (car b)) (= (cadr a) (cadr b))))
  ;; Stream whole visible polylines. Save only the first on-run of a loop
  ;; until we know if it shares a join with the final run.
  (define (for-each-dash points pattern closed? draw)
    (unless (and (pattern? pattern) (boolean? closed?) (procedure? draw)
                 (list? points) (<= (if closed? 3 2) (length points) 65536)
                 (for-all point? points))
      (error 'for-each-dash "expected 2–65536 points (3 for closure), dash pattern, boolean and procedure"))
    (let* ([dash (pattern-dash pattern)] [gap (pattern-gap pattern)]
           [phase (pattern-phase pattern)] [start? (< phase dash)]
           [first #f] [run '()] [budget 65536])
      (define (finish! at-end?)
        (unless (null? run)
          (let ([path (reverse run)])
            (cond
              [(and closed? start? (not first))
               (if at-end?
                   ;; No gap anywhere. Native closed strokes own the seam.
                   (let ([body (reverse (cdr run))])
                     (if (>= (length body) 3) (draw body #t) (draw path #f)))
                   (set! first path))]
              [(and at-end? first)
               (draw (append path (cdr first)) #f)
               (set! first #f)]
              [else (draw path #f)]))
          (set! run '())))
      (let loop ([a (car points)] [xs (cdr points)] [closing? #f]
                 [on? start?] [remaining (if start? (- dash phase) (- (+ dash gap) phase))])
        (cond
          [(null? xs)
           (if (and closed? (not closing?) (not (same? a (car points))))
               (loop a (list (car points)) #t on? remaining)
               (begin (finish! #t) (when first (draw first #f)) (void)))]
          [(same? a (car xs)) (loop a (cdr xs) closing? on? remaining)]
          [else
           (let* ([b (car xs)] [dx (- (inexact (car b)) (car a))]
                  [dy (- (inexact (cadr b)) (cadr a))] [len (sqrt (+ (* dx dx) (* dy dy)))])
             (let split ([pos 0.] [from a] [on? on?] [left remaining])
               (let* ([available (- len pos)]
                      [edge? (<= available (+ left 1e-9))]
                      [switch? (<= left (+ available 1e-9))]
                      [next (if edge? len (+ pos left))]
                      [to (if edge? b
                              (let ([t (/ next len)])
                                (list (+ (car a) (* t dx)) (+ (cadr a) (* t dy)))))]
                      [next-on? (if switch? (not on?) on?)]
                      [rest (if switch? (if on? gap dash) (- left available))])
                 (when switch?
                   (when (zero? budget) (error 'for-each-dash "more than 65536 dash transitions"))
                   (set! budget (- budget 1)))
                 (when on?
                   (set! run (cons to (if (null? run) (list from) run)))
                   (when switch?
                     (finish! (and closed? edge? (same? b (car points))
                                   (for-all (lambda (p) (same? p b)) (cdr xs))))))
                 (if edge? (loop b (cdr xs) closing? next-on? rest)
                     (split next to next-on? rest)))))])))))
