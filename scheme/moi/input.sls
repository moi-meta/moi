(library (moi input)
  (export watch! snapshot! snapshot? events dropped
          focused? x y held? pressed?
          released? scancode event? event-kind event-time
          event-scancode event-key event-repeat? event-modifiers event-button
          event-clicks event-x event-y event-dx event-dy
          capture! relative! cursor-visible! content-point)
  (import (chezscheme) (prefix (moi layout) layout/))

  (define-record-type snapshot
    (fields flags (immutable queue events) (immutable lost dropped)
            (immutable focus focused?) (immutable px x) (immutable py y)))
  (define-record-type event
    (fields kind time scancode key (immutable repeat event-repeat?) modifiers
            button clicks x y dx dy))

  (define (window who id)
    (unless (and (fixnum? id) (<= 1 id #xffffffff))
      (error who "expected a window identifier" id))
    id)
  (define (flag who value)
    (unless (boolean? value) (error who "expected a boolean" value))
    (if value 1 0))
  (define watch!
    (case-lambda
      [(id mode) (watch! id mode #t)]
      [(id mode notify?)
       (let ([action (case mode
                       [(off) 0] [(observe) 1] [(consume) 2]
                       [else (error 'watch! "expected observe, consume or off" mode)])])
         (positive? ((foreign-procedure "moi_input_watch" (unsigned-32 int int) int)
                     (window 'watch! id) action (flag 'watch! notify?))))]))
  (define (pointer who id operation enabled?)
    (positive? ((foreign-procedure "moi_input_pointer" (unsigned-32 int int) int)
                (window who id) operation (flag who enabled?))))
  (define (capture! id enabled?) (pointer 'capture! id 0 enabled?))
  (define (relative! id enabled?) (pointer 'relative! id 1 enabled?))
  (define (cursor-visible! id visible?) (pointer 'cursor-visible! id 2 visible?))

  (define (scancode name)
    (unless (and (string? name) (not (memv #\nul (string->list name))))
      (error 'scancode "expected a physical key name without NUL" name))
    (let ([code ((foreign-procedure "moi_input_key" (string) int) name)])
      (and (positive? code) code)))
  (define buttons
    (list->vector (append '(left middle right x1 x2)
                    (map (lambda (n) (string->symbol (format "mouse-~a" (+ n 6)))) (iota 27)))))
  (define (index who control)
    (if (and (fixnum? control) (<= 1 control 511)) control
        (let loop ([i 0])
          (cond [(= i (vector-length buttons)) (error who "expected a scancode or mouse button" control)]
                [(eq? control (vector-ref buttons i)) (+ 512 i)]
                [else (loop (+ i 1))]))))
  (define (test who sample control bit)
    (bitwise-bit-set? (bytevector-u8-ref (snapshot-flags sample) (index who control)) bit))
  (define (held? sample control) (test 'held? sample control 0))
  (define (pressed? sample control) (test 'pressed? sample control 1))
  (define (released? sample control) (test 'released? sample control 2))

  ;; Fixed-size native records. Decode before the next snapshot can reuse
  ;; the scratch space. Only the small flags array survives an idle read.
  (define buffer (make-bytevector (+ 560 (* 256 48))))
  (define kinds '#(key-down key-up button-down button-up motion wheel
                    focus-lost focus-gained suspend overflow))
  (define (modifiers mask)
    (fold-right (lambda (bit name acc)
                  (if (zero? (bitwise-and mask bit)) acc (cons name acc)))
                '() '(#x3 #xc0 #x300 #xc00 #x1000 #x2000 #x4000 #x8000)
                '(shift ctrl alt gui num caps mode scroll)))
  (define (decode i)
    (define offset (+ 560 (* 48 i)))
    (define (int at) (bytevector-u32-native-ref buffer (+ offset at)))
    (define (real at) (bytevector-ieee-single-native-ref buffer (+ offset at)))
    (let* ([kind (vector-ref kinds (int 8))] [code (int 12)]
           [key? (memq kind '(key-down key-up))]
           [button? (memq kind '(button-down button-up))])
      (make-event kind (/ (bytevector-u64-native-ref buffer offset) 1e9)
        (and key? (positive? code) code) (and key? (int 16))
        (and key? (positive? (int 24))) (modifiers (int 20))
        (and button? (vector-ref buttons (- code 1))) (and button? (int 24))
        (real 32) (real 36) (real 40) (real 44))))
  (define (snapshot! id)
    (let ([count ((foreign-procedure "moi_input_snapshot" (unsigned-32 u8* int) int)
                  (window 'snapshot! id) buffer (bytevector-length buffer))])
      (and (>= count 0)
           (let ([flags (make-bytevector 544)])
             (bytevector-copy! buffer 0 flags 0 544)
             (make-snapshot flags (map decode (iota count))
               (bytevector-u32-native-ref buffer 552)
               (positive? (bytevector-u32-native-ref buffer 556))
               (bytevector-ieee-single-native-ref buffer 544)
               (bytevector-ieee-single-native-ref buffer 548))))))

  ;; Preserve coordinates beyond the edges so a drag can finish outside.
  (define (content-point viewport width height px py)
    (unless (and (layout/bounds? viewport)
                 (for-all (lambda (n) (and (real? n) (finite? n))) (list width height px py))
                 (positive? width) (positive? height)
                 (positive? (layout/width viewport)) (positive? (layout/height viewport)))
      (error 'content-point "expected a nonempty viewport, positive content size and finite point"))
    (let* ([w (layout/width viewport)] [h (layout/height viewport)]
           [scale (min (/ w width) (/ h height))])
      (cons (+ (/ width 2) (/ (- px (layout/x viewport) (/ w 2)) scale))
            (+ (/ height 2) (/ (- py (layout/y viewport) (/ h 2)) scale))))))
