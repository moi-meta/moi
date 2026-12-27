(library (moi private transfers)
  (export transfer-buffer-size check-limit check-active! pump! with-port)
  (import (chezscheme))

  (define transfer-buffer-size 32768)
  (define (check-limit limit)
    (unless (and (fixnum? limit) (>= limit 0))
      (error 'transfer "expected a nonnegative byte limit" limit)))
  (define (check-active! stopped?)
    (when (stopped?) (error 'transfer "transfer cancelled")))

  ;; A callback may raise or escape. Never let a captured continuation
  ;; reuse a closed handle. A failed close on the success path is an error.
  (define (with-port port proc)
    (dynamic-wind
      (lambda () (when (port-closed? port) (error 'transfer "stream closed")))
      (lambda ()
        (call-with-values (lambda () (proc port))
          (lambda results (close-port port) (apply values results))))
      (lambda () (unless (port-closed? port)
                   (guard (e [else (void)]) (close-port port))))))

  ;; Do not read ahead of a slow sink. One extra byte distinguishes an
  ;; exact fit from overflow without emitting any excess data.
  (define (pump! input output limit report stopped?)
    (check-limit limit)
    (let ([buf (make-bytevector transfer-buffer-size)])
      (let loop ([total 0])
        (check-active! stopped?)
        (let ([n (get-bytevector-some! input buf 0 (min transfer-buffer-size (+ 1 (- limit total))))])
          (check-active! stopped?)
          (cond [(eof-object? n) total]
                [(or (zero? n) (> n (- limit total))) (error 'transfer "byte limit exceeded or stalled input" limit)]
                [else
                 (put-bytevector output buf 0 n)
                 (report (+ total n))
                 (loop (+ total n))]))))))
