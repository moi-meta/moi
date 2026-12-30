(import (chezscheme) (prefix (moi frame) frame/) (prefix (moi) moi:)
        (only (moi private native) mock!) (only (moi private loop) run-ui)
        (only (moi test) test expect expect-raises))

(test "Fixed steps preserve exact fractions and discard only excess whole steps"
  (let ([first (frame/advance 60 4 0 1/120)])
    (expect (frame/batch? first))
    (expect (frame/steps first) => 0)
    (expect (frame/alpha first) => 1/2)
    (let ([late (frame/advance 60 4 (frame/remaining first) 3)])
      (expect (frame/steps late) => 4)
      (expect (frame/remaining late) => 1/120)
      (expect (frame/alpha late) => 1/2)
      (expect (frame/discarded late) => 176/60)))
  (expect (frame/steps (frame/advance 60 4 0 (- 1/60 1/1000000000000))) => 0)
  (expect (frame/steps (frame/advance 60 4 0 (- 1/60 .0009))) => 0))

(test "Invalid keys, step rates, limits and time cannot enter the scheduler"
  (for-each (lambda (make) (expect-raises condition? (make 42)))
            (list frame/request frame/every frame/cancel))
  (for-each (lambda (args) (expect-raises condition? (apply frame/advance args)))
    '((0 4 0 1) (60.0 4 0 1) (60 0 0 1) (60 1/2 0 1) (60 4 -1 0)
      (60 4 1/60 0) (60 4 0 -1) (60 4 +nan.0 0) (60 4 0 +inf.0))))

;; The production loop reads the scripted clock and receives actual poll codes.
(define (replay timeline period update draw)
  (define time 0.0)
  (define waits '())
  (define paints 0)
  (mock! 'poll
    (lambda ()
      (if (null? timeline) 1
          (let ([item (car timeline)])
            (set! timeline (cdr timeline))
            (set! time (car item))
            (cadr item)))))
  (mock! 'seconds (lambda () time))
  (mock! 'frame-interval (lambda () period))
  (mock! 'wait-event (lambda (n) (set! waits (cons n waits))))
  (mock! 'active (lambda () 1))
  (mock! 'delay-ms (lambda (n) (expect (= n 50))))
  (mock! 'close-sensor void)
  (mock! 'present (lambda () (set! paints (+ 1 paints))))
  (mock! 'log-line (lambda (_) (void)))
  (run-ui 0 update draw (lambda (issue) (raise (moi:failure-condition issue)))
    (lambda (code now) (values #f (and (= code 2) '(button)))))
  (expect (zero? ((scheme-start))))
  (list paints (reverse waits)))

(define (static model now) #f)

(test "One-shot requests rearm once per poll and redraws share a presentation"
  (define received '())
  (define (update m e)
    (case (car e)
      [(start) (moi:with-effects m (frame/request 'a) (frame/request 'a) (frame/request 'b))]
      [(frame)
       (set! received (cons e received))
       (if (zero? m)
           (moi:with-effects 1 (frame/cancel 'b) (frame/request 'a) (frame/redraw) (frame/redraw))
           m)]
      [(button) (moi:with-effects m (frame/redraw) (frame/redraw))]
      [else m]))
  (expect (replay '((0 0) (.25 0) (.5 0) (.6 2) (.7 0)) 0.0 update static)
          => '(4 (500)))
  (expect (reverse received) => '((frame a .25 .25) (frame a .5 .25))))

(test "Input and timers can cancel due frames without cancelling each other"
  (define received '())
  (define (update m e)
    (set! received (cons e received))
    (case (car e)
      [(start) (moi:with-effects m (frame/every 'a) (frame/request 'b) (moi:after 'a .125))]
      [(button) (moi:with-effects m (frame/cancel 'a))]
      [(timer) (moi:with-effects m (frame/cancel 'b))]
      [else m]))
  (expect (replay '((0 0) (.125 2) (.25 0)) .125 update static) => '(1 (500 500)))
  (expect (reverse received) => '((start) (button) (timer a .125) (stop))))

(test "Paced subscriptions sleep, skip stalled slots and freeze in the background"
  (define received '())
  (define (update m e)
    (case (car e)
      [(start) (moi:with-effects m (frame/every 'move))]
      [(frame)
       (set! received (cons e received))
       (if (= (length received) 3) (moi:with-effects m (frame/cancel 'move)) m)]
      [else m]))
  (expect (replay '((0 0) (0 0) (.125 0) (.125 3) (4 0) (20 4)
                    (20.125 0) (21.0625 0) (21.125 0)) .125 update static)
          => '(5 (125 500)))
  (expect (reverse received) => '((frame move .125 .125) (frame move .25 .125)
                                   (frame move 1.1875 .9375))))

(test "A paint or resize cannot advance a simulation or repeat an effect"
  (define sounds 0)
  (define (update m e)
    (case (car e)
      [(start) (moi:with-effects m (frame/request 'world))]
      [(frame) (moi:with-effects (+ m 1) (lambda (_) (set! sounds (+ 1 sounds))))]
      [else m]))
  (expect (replay '((0 0) (.0625 5) (.125 5) (.125 5) (.25 5)) .125 update static)
          => '(5 ()))
  (expect sounds => 1))

(test "A replacement waits for another poll and a backwards clock cannot inflate dt"
  (define received '())
  (define (update m e)
    (case (car e)
      [(start) (moi:with-effects m (frame/every 'a) (frame/every 'b))]
      [(frame)
       (set! received (cons e received))
       (case (cadr e)
         [(a) (moi:with-effects m (frame/cancel 'a) (frame/request 'b))]
         [else m])]
      [else m]))
  (expect (replay '((1 0) (1.25 0) (1.125 0) (1.5 0)) .25 update static)
          => '(3 (250)))
  (expect (reverse received) => '((frame a .25 .25) (frame b .5 .25))))

(test "Fallback presentation keeps its phase after a stall without replaying missed slots"
  (define received '())
  (define (update m e)
    (case (car e)
      [(start) (moi:with-effects m (frame/every 'a))]
      [(frame) (set! received (cons e received)) (moi:with-effects m (frame/every 'a))]
      [else m]))
  (expect (replay '((0 0) (.4375 0) (.4375 0) (.5 0)) .125 update static)
          => '(3 (63)))
  (expect (reverse received) => '((frame a .4375 .4375) (frame a .5 .0625))))

(test "Multiple live keys use one timestamp and one presentation"
  (define received '())
  (define (update m e)
    (case (car e)
      [(start) (moi:with-effects m (frame/request 'a) (frame/request 'b))]
      [(frame) (set! received (cons e received)) (moi:with-effects m (frame/redraw))]
      [else m]))
  (expect (replay '((0 0) (.125 5) (.25 0)) 0.0 update static) => '(2 (500)))
  (expect (reverse received) => '((frame a .125 .125) (frame b .125 .125))))

(test "Jittered 30, 60, 120 and 144 Hz presentations preserve 30 and 60 Hz simulation time"
  (for-each
    (lambda (rate)
      (let ([samples (map (lambda (i)
                            (list (inexact (+ (/ i rate) (if (odd? i) 1/2000 0))) 0))
                          (iota (+ 1 (* 10 rate))))])
        (for-each
          (lambda (hz)
            (define carry 0)
            (define total 0)
            (define elapsed 0)
            (define (update m e)
              (case (car e)
                [(start) (moi:with-effects m (frame/every 'world))]
                [(frame)
                 (let ([b (frame/advance hz 4 carry (cadddr e))])
                   (set! elapsed (+ elapsed (cadddr e)))
                   (set! total (+ total (frame/steps b)))
                   (set! carry (frame/remaining b))
                   (expect (zero? (frame/discarded b)))
                   (expect (<= 0 (frame/alpha b)))
                   (expect (< (frame/alpha b) 1))
                   (expect (< (abs (- elapsed (caddr e))) 1e-10))
                   m)]
                [else m]))
            (expect (car (replay samples 0.0 update static)) => (length samples))
            (expect total => (* 10 hz))
            (expect (< (abs (- elapsed 10)) 1e-10))
            (expect (< carry 1e-10)))
          '(30 60))))
    '(30 60 120 144)))
