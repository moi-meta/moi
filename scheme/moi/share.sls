(library (moi share)
  (export text! email! offer!)
  (import (chezscheme) (moi private integration) (only (moi clipboard) write-text!))

  (define (text! title text)
    (check-text 'text! title 120)
    (check-text 'text! text 65536)
    (case (action 5 0 title text)
      [(1) 'opened] [(4) 'busy] [else 'unavailable]))

  ;; A fallback must follow a user choice. Never copy or start a second
  ;; handoff after a dismissal, an asynchronous failure or a busy picker.
  (define (offer! title text fallback)
    (unless (memq fallback '(copy email none))
      (error 'offer! "expected copy, email or none" fallback))
    (when (eq? fallback 'email)
      (check-text 'offer! title 120)
      (check-text 'offer! text 4096)
      (when (exists (lambda (c) (char<? c #\space)) (string->list title))
        (error 'offer! "email subject must be a single line")))
    (let ([result (text! title text)])
      (if (eq? result 'unavailable)
          (case fallback
            [(copy) (if (write-text! text) 'copied 'unavailable)]
            [(email) (if (email! title text) 'drafted 'unavailable)]
            [else 'unavailable])
          result)))

  (define (escape value)
    (let ([bytes (string->utf8 value)] [digits "0123456789ABCDEF"])
      (with-output-to-string
        (lambda ()
          (do ([i 0 (+ i 1)]) ((= i (bytevector-length bytes)))
            (let ([n (bytevector-u8-ref bytes i)])
              (if (or (<= 65 n 90) (<= 97 n 122) (<= 48 n 57))
                  (write-char (integer->char n))
                  (begin (write-char #\%)
                         (write-char (string-ref digits (quotient n 16)))
                         (write-char (string-ref digits (remainder n 16)))))))))))
  (define (email! subject body)
    (check-text 'email! subject 120)
    (check-text 'email! body 4096)
    (when (exists (lambda (c) (char<? c #\space)) (string->list subject))
      (error 'email! "subject must be a single line"))
    (= 1 ((foreign-procedure "moi_open_url" (string) int)
          (string-append "mailto:?subject=" (escape subject) "&body=" (escape body))))))
