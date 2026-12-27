(library (moi http)
  (export request fetch response? status headers header body text
          call-with-response download! download)
  (import (chezscheme) (prefix (moi async) a:) (prefix (moi documents) doc:)
          (moi private network) (moi private transfers))

  (define-record-type response
    (fields (immutable status status) (immutable headers headers) (immutable body body)))
  (define (header res key)
    (let ([pair (find (lambda (e) (string-ci=? (car e) key)) (headers res))])
      (and pair (cdr pair))))
  (define (text res) (utf8->string (body res)))

  ;; A response port pulls bytes from the transport only on demand. The
  ;; consumer may return early. A caller that reads to EOF gets a length
  ;; check even on backends that report a premature disconnect as EOF.
  (define (read-response h res limit proc)
    (define length-field (header res "Content-Length"))
    (define expected
      (and length-field (not (header res "Transfer-Encoding"))
           (not (memv (status res) '(204 304)))
           (<= 1 (string-length length-field) 20)
           (for-all char-numeric? (string->list length-field))
           (string->number length-field)))
    (define block (make-bytevector transfer-buffer-size))
    (define count 0)
    (define eof? #f)
    (define failed? #f)
    (define (read! bytes start requested)
      (cond [failed? (error 'http "stream failed")]
            [eof? 0]
            [else
             (set! failed? #t)
             (let ([n (read-stream! h block
                        (min requested transfer-buffer-size (+ 1 (- limit count))))])
               (when (> n (- limit count)) (error 'http "response exceeds byte limit" limit))
               (set! count (+ count n))
               (when (and expected (or (> count expected) (and (zero? n) (< count expected))))
                 (error 'http "incomplete HTTP response" expected count))
               (set! eof? (zero? n))
               (bytevector-copy! block 0 bytes start n)
               (set! failed? #f)
               n)]))
    (when (and expected (> expected limit)) (error 'http "response exceeds byte limit" limit))
    (parameterize ([custom-port-buffer-size transfer-buffer-size])
      (with-port (make-custom-binary-input-port "HTTP response" read! #f #f #f)
        (lambda (port) (proc res port)))))

  (define call-with-response
    (case-lambda
      [(url limit proc) (call-with-response url limit proc '() 60)]
      [(url limit proc fields) (call-with-response url limit proc fields 60)]
      [(url limit proc fields seconds)
       (check-limit limit)
       (unless (procedure? proc) (error 'call-with-response "expected a response callback"))
       (call-with-transport "GET" url fields #f seconds transfer-buffer-size
         (lambda (h)
           (let* ([code (start-stream! h)] [res (make-response code (response-headers h) #vu8())])
             (read-response h res limit proc))))]))

  (define download!
    (case-lambda
      [(url destination limit) (download! url destination limit '() 60)]
      [(url destination limit fields) (download! url destination limit fields 60)]
      [(url destination limit fields seconds)
       (download! url destination limit fields seconds (lambda (n) (void)) (lambda () #f))]
      [(url destination limit fields seconds report stopped?)
       (unless (and (doc:document? destination) (not (doc:folder? destination))
                    (procedure? report) (procedure? stopped?))
         (error 'download! "expected a file document, progress and cancellation callbacks"))
       (check-active! stopped?)
       (call-with-response url limit
         (lambda (res port)
           (unless (and (<= 200 (status res) 299) (not (= 206 (status res)))
                        (not (header res "Content-Range")))
             (error 'download! "expected a complete successful HTTP response" (status res)))
           (doc:call-with-output! destination
             (lambda (out) (pump! port out limit report stopped?)) stopped?))
         fields seconds)]))

  (define download
    (case-lambda
      [(key url destination limit) (download key url destination limit '() 60)]
      [(key url destination limit fields) (download key url destination limit fields 60)]
      [(key url destination limit fields seconds)
       (a:perform key (lambda (report stopped?)
                        (download! url destination limit fields seconds report stopped?))
                  seconds)]))

  (define fetch
    (case-lambda
      [(method url) (fetch method url '())]
      [(method url fields) (fetch method url fields #f)]
      [(method url fields data) (fetch method url fields data 15)]
      [(method url fields data seconds) (fetch method url fields data seconds (* 4 1024 1024))]
      [(method url fields data seconds limit)
       (unless (member method '("GET" "HEAD" "POST" "PUT" "PATCH" "DELETE"))
         (error 'fetch "unsupported HTTP method" method))
       (when (and data (member method '("GET" "HEAD"))) (error 'fetch "unexpected request body"))
       (call-with-transport method url fields data seconds limit
         (lambda (h)
           (let ([code (execute! h)])
             (make-response code (response-headers h) (payload h)))))]))

  (define (request key method url . options)
    (let ([seconds (if (>= (length options) 3) (list-ref options 2) 15)])
      (a:perform key
        (lambda (report cancelled?) (apply fetch method url options))
        seconds))))
