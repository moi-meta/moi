(library (moi private capture)
  (export screenshot present-canvas! invalidate-view!)
  (import (chezscheme) (only (moi private native) present)
          (only (moi private workers) watch cancel perform lane-busy?))

  ;; Watch owns the request until the next present. Starting the worker
  ;; under the same key disposes the watch and transfers cancellation.
  (define invalidate-view! (make-parameter #f))
  (define pending (make-thread-parameter #f))
  (define lane (gensym "png"))
  (define (screenshot key)
    (lambda (send!)
      (when (pending) ((cancel (car (pending))) send!))
      ((watch key
         (lambda (wake!)
           (let ([request (cons key send!)])
             (pending request)
             ((invalidate-view!))
             (values (lambda () #f)
                     (lambda () (when (eq? request (pending)) (pending #f)))))))
       send!)))

  (define (encode rgba w h)
    ;; Pin only the worker's private buffer across the collecting call.
    (define stream
      (dynamic-wind (lambda () (lock-object rgba))
        (lambda ()
          ((foreign-procedure __collect_safe "moi_encode_png" (u8* int int) void*) rgba w h))
        (lambda () (unlock-object rgba))))
    (define copy (foreign-procedure "moi_png_bytes" (void* u8* int) int))
    (when (zero? stream) (error 'screenshot "PNG encoding failed"))
    (dynamic-wind void
      (lambda ()
        (let ([n (copy stream #vu8() 0)])
          (unless (positive? n) (error 'screenshot "empty PNG"))
          (let ([data (make-bytevector n)])
            (unless (= n (copy stream data n)) (error 'screenshot "incomplete PNG"))
            data)))
      (lambda () ((foreign-procedure "moi_close_png" (void*) boolean) stream))))

  (define (present-canvas!)
    (let ([request (pending)])
      (if (not request) (present)
          (let* ([size (make-bytevector 8 0)]
                 [busy? (lane-busy? lane)]
                 [ready? (and (not busy?) (positive? ((foreign-procedure "moi_capture_size" (u8*) int) size)))]
                 [w (bytevector-s32-native-ref size 0)] [h (bytevector-s32-native-ref size 4)]
                 [rgba (and ready? (make-bytevector (* 4 w h)))]
                 [ok? (if rgba
                          (positive? ((foreign-procedure "moi_present_frame" (u8* int int) int) rgba w h))
                          (begin (present) #f))])
            ((perform (car request)
               (lambda (report stopped?)
                 (when busy? (error 'screenshot "PNG encoder busy"))
                 (unless ok? (error 'screenshot "canvas readback unavailable or exceeds 16 megapixels"))
                 (encode rgba w h))
               #f lane)
             (cdr request)))))))
