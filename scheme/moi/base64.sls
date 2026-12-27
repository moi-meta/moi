;; RFC 4648 sections 3–5. Both alphabets always use canonical padding.
(library (moi base64)
  (export encode decode encoder decoder update! finish!)
  (import (chezscheme))

  (define standard "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/")
  (define url      "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_")
  (define (inverse alphabet)
    (let ([table (make-bytevector 128 255)])
      (do ([i 0 (+ i 1)]) ((= i 64) table)
        (bytevector-u8-set! table (char->integer (string-ref alphabet i)) i))))
  (define standard-values (inverse standard))
  (define url-values (inverse url))

  ;; Never keep a reference to the caller's buffer or accumulate output.
  (define-record-type codec
    (sealed #t) (opaque #t)
    (fields owner encoding? table (mutable tail) (mutable status)))
  (define (start encoding? alphabet)
    (make-codec (get-thread-id) encoding?
      (case alphabet
        [(standard) (if encoding? standard standard-values)]
        [(url) (if encoding? url url-values)]
        [else (error 'base64 "expected standard or url alphabet")])
      (if encoding? #vu8() "") 'open))
  (define encoder
    (case-lambda [() (encoder 'standard)] [(alphabet) (start #t alphabet)]))
  (define decoder
    (case-lambda [() (decoder 'standard)] [(alphabet) (start #f alphabet)]))

  (define (validate! c)
    (unless (and (codec? c) (= (codec-owner c) (get-thread-id)))
      (error 'base64 "expected a codec owned by this thread"))
    (unless (memq (codec-status c) '(open padded))
      (error 'base64 "codec already finished or failed")))

  (define (encode-part c input offset count last?)
    (define alphabet (codec-table c))
    (define tail (codec-tail c))
    (define prefix (bytevector-length tail))
    (define n (+ prefix count))
    (define groups (quotient n 3))
    (define rest (- n (* groups 3)))
    (define out (make-string (* 4 (if (and last? (> rest 0)) (+ groups 1) groups)) #\=))
    (define (at i)
      (if (< i prefix) (bytevector-u8-ref tail i)
          (bytevector-u8-ref input (+ offset (- i prefix)))))
    (define (put j v) (string-set! out j (string-ref alphabet (fxand v 63))))
    (do ([i 0 (+ i 3)] [j 0 (+ j 4)]) ((= j (* groups 4)))
      (let ([a (at i)] [b (at (+ i 1))] [d (at (+ i 2))])
        (put j (fxsrl a 2))
        (put (+ j 1) (fxior (fxsll a 4) (fxsrl b 4)))
        (put (+ j 2) (fxior (fxsll b 2) (fxsrl d 6)))
        (put (+ j 3) d)))
    (cond
      [(zero? rest) (codec-tail-set! c #vu8())]
      [last?
       (let ([a (at (* groups 3))] [b (if (= rest 2) (at (- n 1)) 0)] [j (* groups 4)])
         (put j (fxsrl a 2))
         (put (+ j 1) (fxior (fxsll a 4) (fxsrl b 4)))
         (when (= rest 2) (put (+ j 2) (fxsll b 2))))]
      [else
       (let ([left (make-bytevector rest)])
         (do ([i 0 (+ i 1)]) ((= i rest))
           (bytevector-u8-set! left i (at (+ (* groups 3) i))))
         (codec-tail-set! c left))])
    out)

  (define (invalid! c)
    (codec-status-set! c 'failed)
    (codec-tail-set! c "")
    (error 'base64 "invalid or noncanonical padded Base64"))

  (define (decode-part c input offset count last?)
    (define table (codec-table c))
    (define tail (codec-tail c))
    (define prefix (string-length tail))
    (define n (+ prefix count))
    (define rest (remainder n 4))
    (define end (- n rest))
    (define (at i)
      (if (< i prefix) (string-ref tail i)
          (string-ref input (+ offset (- i prefix)))))
    (define (value i)
      (let* ([ch (char->integer (at i))]
             [v (if (< ch 128) (bytevector-u8-ref table ch) 255)])
        (if (< v 64) v (invalid! c))))
    (when (or (and (eq? (codec-status c) 'padded) (positive? count))
              (and last? (positive? rest)))
      (invalid! c))
    ;; Only the final complete quartet can be short. Check unused bits
    ;; before accepting it, including when the two '=' arrive separately.
    (let* ([pad (if (and (> n 0) (= n end) (char=? (at (- n 1)) #\=))
                    (if (char=? (at (- n 2)) #\=) 2 1) 0)]
           [out (make-bytevector (- (* 3 (quotient n 4)) pad))])
      (do ([i 0 (+ i 4)] [j 0 (+ j 3)]) ((= i end))
        (let* ([short (if (= (+ i 4) end) pad 0)]
               [a (value i)] [b (value (+ i 1))]
               [d (if (= short 2) 0 (value (+ i 2)))]
               [e (if (> short 0) 0 (value (+ i 3)))])
          (when (or (and (= short 2) (not (zero? (fxand b 15))))
                    (and (= short 1) (not (zero? (fxand d 3)))))
            (invalid! c))
          (bytevector-u8-set! out j (fxior (fxsll a 2) (fxsrl b 4)))
          (when (< short 2)
            (bytevector-u8-set! out (+ j 1) (fxior (fxsll (fxand b 15) 4) (fxsrl d 2))))
          (when (= short 0)
            (bytevector-u8-set! out (+ j 2) (fxior (fxsll (fxand d 3) 6) e)))))
      (when (> pad 0) (codec-status-set! c 'padded))
      (let ([left (make-string rest)])
        (do ([i 0 (+ i 1)]) ((= i rest))
          (let ([ch (at (+ end i))])
            (unless (and (= i 2) (char=? ch #\=) (zero? (fxand (value (+ end 1)) 15)))
              (value (+ end i)))
            (string-set! left i ch)))
        (codec-tail-set! c left))
      out))

  (define (step c input offset count last?)
    (validate! c)
    (let* ([length ((if (codec-encoding? c) bytevector-length string-length) input)]
           [size (if count count length)])
      (unless (and (fixnum? offset) (fixnum? size) (<= 0 offset length) (<= 0 size (- length offset)))
        (error 'base64 "input slice out of range"))
      ((if (codec-encoding? c) encode-part decode-part) c input offset size last?)))
  (define update!
    (case-lambda
      [(c input) (step c input 0 #f #f)]
      [(c input offset count)
       (unless (fixnum? count) (error 'base64 "expected an integer count"))
       (step c input offset count #f)]))
  (define (finish! c)
    (validate! c)
    (let ([out (step c (if (codec-encoding? c) #vu8() "") 0 0 #t)])
      (codec-status-set! c 'finished)
      (codec-tail-set! c #f)
      out))
  (define encode
    (case-lambda
      [(bytes) (encode bytes 'standard)]
      [(bytes alphabet) (step (encoder alphabet) bytes 0 #f #t)]))
  (define decode
    (case-lambda
      [(text) (decode text 'standard)]
      [(text alphabet) (step (decoder alphabet) text 0 #f #t)])))
