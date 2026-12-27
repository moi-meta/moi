(import (chezscheme) (prefix (moi) m:) (prefix (moi view) v:)
        (prefix (moi layout) l:) (contacts))
(define input-time (foreign-procedure "moi_ui_input_seconds" () double))
(define received '())
(define (sample phase)
  (lambda (x)
    (let ([i (- (exact (round (* (input-time) 1000))) 1000)])
      (list 'sample (if x phase 'cancel) i (or (not x) (eq? (odd? i) (< x 50)))))))
(define (surface state)
  (if (= state 3)
      (v:slider-preview (sample 'move) (v:slider 'drag "Drag" 50 0 100 1 (sample 'up)))
      (v:on-pinch (lambda (k x y nx ny) (list 'zoom k x y nx ny))
        (v:button 'pad "Pinch or tap" '(tap)))))
(define expected
  '(2 6                 ; activation, reversal across a synthetic mouse copy
    8 9 10              ; a second finger disables batching
    14 48 80 -81        ; stop at key-up, at most 32 more per delivery, commit once
    83 86 cancel        ; cancellation never commits
    89 90 91 92 -93     ; stylus touch path
    95 97 98 100 -101   ; different mouse at 98
    103 104 105 106 107 -108)) ; stylus mouse path
(define (bench)
  (define tree (v:make-tree))
  (define steps 10000)
  (define left '(contact-move 2 140 40 .2))
  (define right '(contact-move 2 150 40 .3))
  (v:reconcile! tree (surface 0) (l:bounds 0 0 320 480))
  (v:input! tree '(contact-down 1 40 20 0))
  (v:input! tree '(contact-down 2 100 20 0))
  (unless (v:input! tree right) (error 'pinch "No movement"))
  (let ([start (current-time 'time-monotonic)] [bytes (sstats-bytes (statistics))])
    (do ([i 0 (+ 1 i)]) ((= i steps)) (v:input! tree (if (odd? i) left right)))
    (let ([dt (time-difference (current-time 'time-monotonic) start)])
      (m:log-line (format "CONTACT ~a ns ~a bytes per move"
        (quotient (+ (* 1000000000 (time-second dt)) (time-nanosecond dt)) steps)
        (quotient (- (sstats-bytes (statistics)) bytes) steps))))))
(define (update state event)
  (case (car event)
    [(start) (m:with-effects 0 (m:after 'inject .15) (m:after 'finish 3.0))]
    [(timer)
     (case (cadr event)
       [(inject) (bench) (unless (= 1 (inject!)) (error 'inject "SDL queue full"))]
       [(drags) (unless (= 1 (drags!)) (error 'drags "SDL queue full"))]
       [(finish)
        (if (and (= state 3) (equal? (reverse received) expected))
            (m:log-line "PASS contacts")
            (m:log-line (format "FAIL contacts ~a ~s" state (reverse received))))
        (m:request-quit!)])
     state]
    [(zoom) (if (and (= state 0) (< (abs (- (cadr event) 2)) .01)
                     (< (caddr event) (list-ref event 4))) 1 -1)]
    [(tap) (case state [(1) 2] [(2) (m:with-effects 3 (m:after 'drags .05))] [else -1])]
    [(sample)
     (let ([i (caddr event)])
       (set! received
         (cons (if (cadddr event) (case (cadr event) [(up) (- i)] [(cancel) 'cancel] [else i])
                   'wrong-position) received)))
     state]
    [else state]))
(v:run 0 update surface)
