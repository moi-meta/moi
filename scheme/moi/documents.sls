(library (moi documents)
  (export open! save! folder! selection standard-directory from-path
          document? locator folder? name children read-bytes read-text
          write-bytes! write-text! retain! persisted? release!
          call-with-input call-with-output! copy copy!)
  (import (chezscheme) (prefix (moi async) async:) (moi private transfers))

  ;; Store locators as data. A handle never owns an open descriptor or a
  ;; permanent grant. A provider can revoke access between any two calls.
  (define-record-type (document make-document document?)
    (fields (immutable source locator) (immutable directory folder?)))
  ;; Private operation numbers mirror services/documents/documents.h.
  (define op-open-one 1)
  (define op-open-many 2)
  (define op-save-one 3)
  (define op-pick-folder 4)
  (define op-selection 5)
  (define op-display-name 6)
  (define op-read-document 7)
  (define op-write-document 8)
  (define op-retain 9)
  (define op-persisted 10)
  (define op-release-grant 11)
  (define op-children 12)
  (define op-directory 13)

  (define maximum (* 64 1024 1024))
  (define (content? s)
    (and (> (string-length s) 10) (string=? (substring s 0 10) "content://")))
  (define (clean? s)
    (and (string? s) (positive? (string-length s)) (not (memv #\nul (string->list s)))))
  (define from-path
    (case-lambda
      [(path) (from-path path #f)]
      [(path directory?)
       (unless (and (clean? path) (or (path-absolute? path) (content? path)) (boolean? directory?))
         (error 'from-path "expected an absolute path or content URI and an optional folder flag" path))
       (make-document path directory?)]))

  ;; Selection commands run on the SDL thread. Document I/O can block on
  ;; a remote provider. Do not retain movable Scheme storage across it.
  (define invoke (foreign-procedure __collect_safe "moi_document_query" (int void* void* int) void*))
  (define put (foreign-procedure "moi_document_copy" (void* u8* size_t) void*))
  (define reply-length (foreign-procedure "moi_document_length" (void*) int))
  (define take (foreign-procedure "moi_document_take" (void* u8*) void))
  (define discard (foreign-procedure "moi_document_take" (void* void*) void))
  (define (buffer bytes proc)
    (let ([p 0] [n (bytevector-length bytes)])
      (dynamic-wind
        (lambda () (set! p (foreign-alloc (+ n 1))))
        (lambda () (put p bytes n) (foreign-set! 'unsigned-8 p n 0) (proc p))
        (lambda () (foreign-free p)))))
  (define (query op text arg)
    (buffer (string->utf8 text)
      (lambda (path)
        (let ([reply (if (bytevector? arg)
                         (buffer arg (lambda (p) (invoke op path p (bytevector-length arg))))
                         (invoke op path 0 arg))])
          (and (not (zero? reply))
               (guard (e [else (discard reply 0) (raise e)])
                 (let ([bytes (make-bytevector (reply-length reply))])
                   (take reply bytes)
                   bytes)))))))
  (define (request op text arg) (and (query op text arg) #t))
  (define (as-text bytes) (and bytes (utf8->string bytes)))

  (define (extensions values)
    (unless (and (list? values) (<= (length values) 64)
                 (for-all (lambda (s)
                   (and (clean? s) (<= (string-length s) 32)
                        (for-all (lambda (c)
                          (or (char<=? #\a c #\z) (char<=? #\A c #\Z) (char<=? #\0 c #\9)))
                          (string->list s)))) values))
      (error 'open! "expected a list of alphanumeric extensions without dots" values))
    (if (null? values) ""
        (fold-left (lambda (s x) (string-append s ";" x)) (car values) (cdr values))))
  (define open!
    (case-lambda
      [() (open! '() #f)]
      [(types) (open! types #f)]
      [(types many?)
       (unless (boolean? many?) (error 'open! "expected a multiple-selection flag"))
       (request (if many? op-open-many op-open-one) (extensions types) 0)]))
  (define (save! suggested)
    (unless (and (clean? suggested) (not (member suggested '("." "..")))
                 (not (exists (lambda (c) (memv c '(#\\ #\/ #\:))) (string->list suggested))))
      (error 'save! "expected a suggested file name without a path" suggested))
    (request op-save-one suggested 0))
  (define (folder!) (request op-pick-folder "" 0))

  ;; Native records are NUL-delimited so embedded newlines in filenames
  ;; survive. An empty directory is distinct from a cancelled dialog.
  (define (decode bytes)
    (and bytes
      (let ([s (utf8->string bytes)])
        (let loop ([start 0] [i 0] [out '()])
          (cond [(= i (string-length s)) (and (= i start) (reverse out))]
                [(char=? (string-ref s i) #\nul)
                 (and (> i (+ start 1))
                      (loop (+ i 1) (+ i 1)
                        (cons (make-document (substring s (+ start 1) i)
                                             (char=? (string-ref s start) #\D)) out)))]
                [else (loop start (+ i 1) out)])))))
  (define (selection)
    (let ([reply (query op-selection "" 0)])
      (and reply
        (case (and (positive? (bytevector-length reply)) (integer->char (bytevector-u8-ref reply 0)))
          [(#\C) 'cancelled] [(#\P) 'denied]
          [(#\D #\F) (or (decode reply) 'failed)]
          [else 'failed]))))

  (define (standard-directory kind)
    (let* ([options '(home desktop documents downloads music pictures videos)]
           [index (memq kind options)])
      (unless index (error 'standard-directory "unknown standard folder" kind))
      (let ([path (as-text (query op-directory "" (- (length options) (length index))))])
        (and (clean? path) (make-document path #t)))))
  (define (name doc)
    (let ([s (locator doc)])
      (if (content? s) (as-text (query op-display-name s 0))
          (let loop ([n (string-length s)])
            (if (and (> n 1) (memv (string-ref s (- n 1)) '(#\/ #\\)))
                (loop (- n 1))
                (let ([part (path-last (substring s 0 n))]) (if (equal? part "") s part)))))))
  (define (children doc)
    (unless (folder? doc) (error 'children "expected a folder handle"))
    (let ([s (locator doc)])
      (if (content? s) (decode (query op-children s 0))
          (guard (e [else #f])
            (map (lambda (item)
                   (let ([child (string-append s (if (memv (string-ref s (- (string-length s) 1))
                                                      '(#\/ #\\)) "" "/") item)])
                     (make-document child (file-directory? child))))
                 (directory-list s))))))
  (define read-bytes
    (case-lambda
      [(doc) (read-bytes doc (* 16 1024 1024))]
      [(doc limit)
       (unless (and (fixnum? limit) (<= 0 limit maximum))
         (error 'read-bytes "expected a byte limit up to 64 MiB" limit))
       (and (not (folder? doc)) (query op-read-document (locator doc) limit))]))
  (define (read-text doc) (as-text (read-bytes doc)))
  (define (write-bytes! doc bytes)
    (unless (and (bytevector? bytes) (<= (bytevector-length bytes) maximum))
      (error 'write-bytes! "expected at most 64 MiB of data"))
    (and (not (folder? doc)) (request op-write-document (locator doc) bytes)))
  (define (write-text! doc text) (write-bytes! doc (string->utf8 text)))

  (define replace-file (foreign-procedure "moi_replace_file" (string string) int))
  (define open-stream (foreign-procedure __collect_safe "moi_document_open" (void* int) void*))
  (define transfer (foreign-procedure __collect_safe "moi_document_transfer" (void* void* int int) int))
  (define finish (foreign-procedure __collect_safe "moi_document_finish" (void*) int))
  (define receive (foreign-procedure "moi_document_copy" (u8* void* size_t) void*))
  (define (check-file doc)
    (unless (and (document? doc) (not (folder? doc)))
      (error 'documents "expected a file document")))

  ;; The native bridge owns one Java stream for the whole callback. Only
  ;; stable foreign memory crosses the blocking JNI read/write boundary.
  (define (with-provider path writing? proc)
    (let* ([mode (if writing? 1 0)] [block (make-bytevector transfer-buffer-size)])
      (buffer block
        (lambda (memory)
          (let ([h (buffer (string->utf8 path) (lambda (p) (open-stream p mode)))])
            (define (step bytes start count)
              (let ([size (min count transfer-buffer-size)])
                (when writing?
                  (bytevector-copy! bytes start block 0 size)
                  (put memory block size))
                (let ([n (transfer h memory size mode)])
                  (when (< n 0) (error 'documents "provider transfer failed"))
                  (unless writing?
                    (receive block memory n)
                    (bytevector-copy! block 0 bytes start n))
                  n)))
            (when (zero? h) (error 'documents "cannot open provider stream"))
            (dynamic-wind
              (lambda () (unless h (error 'documents "provider stream closed")))
              (lambda ()
                (parameterize ([custom-port-buffer-size transfer-buffer-size])
                  (with-port
                    ((if writing? make-custom-binary-output-port make-custom-binary-input-port)
                      "provider" step #f #f #f)
                    proc)))
              (lambda ()
                (let ([ok (finish h)])
                  (set! h #f)
                  (when (zero? ok) (error 'documents "provider close failed"))))))))))

  (define (call-with-input doc proc)
    (check-file doc)
    (unless (procedure? proc) (error 'call-with-input "expected a binary input callback"))
    (let ([path (locator doc)])
      (if (content? path) (with-provider path #f proc)
          (with-port (open-file-input-port path) proc))))

  (define call-with-output!
    (case-lambda
      [(doc proc) (call-with-output! doc proc (lambda () #f))]
      [(doc proc stopped?)
       (check-file doc)
       (unless (and (procedure? proc) (procedure? stopped?))
         (error 'call-with-output! "expected output and cancellation callbacks"))
       (check-active! stopped?)
       (let ([path (locator doc)])
         (if (content? path)
             (with-provider path #t proc)
             (let* ([temp (format "~a/.moi-~x-~x.tmp" (path-parent path)
                                  (get-process-id) (random 1073741824))]
                    [out (open-file-output-port temp)] [installed? #f])
               (dynamic-wind
                 (lambda () (when (port-closed? out) (error 'documents "output closed")))
                 (lambda ()
                   (call-with-values (lambda () (with-port out proc))
                     (lambda results
                       (check-active! stopped?)
                       (unless (positive? (replace-file temp path))
                         (error 'documents "could not replace destination"))
                       (set! installed? #t)
                       (apply values results))))
                 (lambda ()
                   (unless installed?
                     (guard (e [else (void)]) (delete-file temp))))))))]))

  (define copy!
    (case-lambda
      [(source destination limit) (copy! source destination limit (lambda (n) (void)) (lambda () #f))]
      [(source destination limit report stopped?)
       (check-limit limit)
       (check-file source)
       (check-file destination)
       (unless (and (procedure? report) (procedure? stopped?))
         (error 'copy! "expected progress and cancellation callbacks"))
       (when (equal? (locator source) (locator destination))
         (error 'copy! "source and destination must differ"))
       (check-active! stopped?)
       (call-with-input source
         (lambda (input)
           (call-with-output! destination
             (lambda (output) (pump! input output limit report stopped?)) stopped?)))]))
  (define (copy key source destination limit)
    (async:perform key
      (lambda (report stopped?) (copy! source destination limit report stopped?))))
  (define (grant op doc mode)
    (let ([flags (case mode [(read) 1] [(write) 2] [(read-write) 3]
                   [else (error 'grant "expected read, write or read-write" mode)])])
      (and (content? (locator doc)) (request op (locator doc) flags))))
  (define retain!
    (case-lambda [(doc) (retain! doc 'read)] [(doc mode) (grant op-retain doc mode)]))
  (define persisted?
    (case-lambda [(doc) (persisted? doc 'read)] [(doc mode) (grant op-persisted doc mode)]))
  (define release!
    (case-lambda [(doc) (release! doc 'read)] [(doc mode) (grant op-release-grant doc mode)])))
