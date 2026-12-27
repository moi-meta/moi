(import (chezscheme) (prefix (moi) m:) (prefix (moi view) v:) (prefix (moi controls) c:))
(import (prefix (moi layout) l:) (prefix (moi canvas) canvas:))
(define (bench name count work)
  (work)
  (let ([start (current-time 'time-monotonic)] [bytes (bytes-allocated)])
    (do ([i 0 (+ 1 i)]) ((= i count)) (work))
    (let ([dt (time-difference (current-time 'time-monotonic) start)])
      (m:log-line (format "COMMAND ~a ~a ~a ns/op ~a bytes/op" (canvas:backend) name
        (quotient (+ (* 1000000000 (time-second dt)) (time-nanosecond dt)) count)
        (quotient (- (bytes-allocated) bytes) count))))))
(define (measure)
  (define t (v:make-tree))
  (v:reconcile! t
    (v:on-shortcut '(primary k) '(open)
      (apply v:column 'root 0 'start
        (map (lambda (i) (v:button i "Command" '(other))) (iota 100))))
    (l:bounds 0 0 320 6000))
  (bench "focus-100" 2000
    (lambda () (unless (v:focus-key! t 99) (error 'focus "missing target"))))
  (bench "dispatch-100" 10000
    (lambda () (unless (equal? '(open) (v:input! t '(shortcut primary k)))
                 (error 'shortcut "missed command")))))
(define expected '((focus) (ready) (digit) (print) (step) (open) (edit "proj") (edit "ok") (submit)))
(define (update state event)
  (case (car event)
    [(start) (measure) state]
    [(pause resume system-changed stop) state]
    [else
     (unless (and (pair? expected) (equal? event (car expected)))
       (error 'commands "unexpected command" event expected))
     (set! expected (cdr expected))
     (case (car event)
       [(focus) (m:with-effects state (v:request-focus 'missing) (v:request-focus 'ready))]
       [(open) (m:with-effects "" (v:request-focus 'query))]
       [(edit) (cadr event)]
       [(submit) (m:log-line "PASS native shortcuts and focus") state]
       [else state])]))
(define page
  (v:with ([v:on-shortcut '(f1) '(focus)]
           [v:on-shortcut '(primary shift 1) '(digit)]
           [v:on-shortcut '(alt p) '(print)]
           [v:on-shortcut '(repeat f2) '(step)]
           [v:on-shortcut '(primary k) '(open)])
    (v:column 'page 4 'center
      (v:button 'other "Other" '(unexpected))
      (v:button 'ready "Ready" '(ready)))))
(define (view text)
  (c:bottom-sheet 'modal page
    (and text (v:on-shortcut '(primary k) '(unexpected)
                (v:size #f 160 (v:column 'panel-content 4 'center
                  (v:button 'first "First" '(unexpected))
                  (v:on-submit '(submit) (v:field 'query "Search" text (lambda (s) (list 'edit s))))))))
    '(dismiss)))
(v:run #f update view)
