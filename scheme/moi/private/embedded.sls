(library (moi private embedded)
  (export make-host sync! receive current-host submit! cancel!)
  (import (chezscheme) (prefix (moi view tree) v:) (prefix (moi layout) l:) (prefix (moi json) json:))

  ;; An incarnation lasts exactly as long as a keyed node with the same
  ;; provider and placement. Never route a queued event by user key alone.
  (define-record-type (host new-host host?)
    (fields send owner (mutable bindings) (mutable scene)))
  ;; Hosts can be remounted in the same process. Never recycle a channel
  ;; number while a previous Activity might still have queued an event.
  (define serial 0)
  (define current-host (make-parameter #f))
  (define (make-host send) (new-host send (get-thread-id) '() '()))
  (define (app-thread? host) (and host (= (host-owner host) (get-thread-id))))
  (define (submit! key name bytes timeout-ms)
    (unless (and (string? name) (<= 1 (string-length name) 64)
                 (for-all (lambda (c) (char<=? #\! c #\~)) (string->list name))
                 (bytevector? bytes) (<= (bytevector-length bytes) 1048576)
                 (fixnum? timeout-ms) (<= 1 timeout-ms 600000))
      (error 'service-command! "expected a printable ASCII name, at most 1 MiB and a 1..600000 ms timeout"))
    (let* ([h (current-host)]
           [slot (and (app-thread? h) (find (lambda (s) (and (eq? (caar s) 'service) (equal? (caddr s) key)))
                              (host-bindings h)))])
      (and slot
           (let ([token ((foreign-procedure "moi_service_command" (integer-64 string u8* int int) integer-64)
                          (cadr slot) name bytes (bytevector-length bytes) timeout-ms)])
             (and (positive? token) token)))))
  (define (cancel! token)
    (and (app-thread? (current-host)) (integer? token) (exact? token) (<= 1 token #x7fffffffffffffff)
         (positive? ((foreign-procedure "moi_service_cancel" (integer-64) int) token))))
  (define (sync! h tree scale)
    (define next '())
    (define dock #f)
    (define (pixel n) (exact (round (* n scale))))
    (define (rect b)
      (list (pixel (l:x b)) (pixel (l:y b))
            (pixel (+ (l:x b) (l:width b))) (pixel (+ (l:y b) (l:height b)))))
    (define keys (make-hashtable equal-hash equal?))
    (define (bind identity key)
      (let* ([old (assoc identity (host-bindings h))]
             [id (if old (cadr old) (begin (set! serial (+ 1 serial)) serial))])
        (set! next (cons (list identity id key) next))
        id))
    (define (services n)
      (map
        (lambda (description)
          (let ([key (car description)] [type (cadr description)])
            (when (hashtable-contains? keys key)
              (error 'native-service "duplicate service key" key))
            (hashtable-set! keys key #t)
            (vector (bind (list 'service (v:node-id n) key type) key)
                    type (caddr description) #f (eq? (v:node-direction n) 'rtl))))
        (v:node-services n)))
    (define (describe n)
      (let* ([config (v:node-value n)] [type (car config)] [docked? (caddr config)]
             [identity (list (v:node-id n) type docked?)]
             [id (bind identity (v:node-key n))])
        (when docked?
          (when dock (error 'native-dock "only one bottom dock can be mounted"))
          (set! dock #t))
        (list->vector
          (append (list id type (cadr config) docked? (eq? (v:node-direction n) 'rtl)
                        (v:native-visible? tree n))
                  (rect (v:node-bounds n)) (rect (v:node-visible-bounds n))))))
    (let ([scene (apply append
                   (map (lambda (n)
                          (let ([metadata (services n)])
                            (if (eq? (v:node-role n) 'native-view)
                                (cons (describe n) metadata) metadata)))
                        (v:nodes tree)))])
      (unless (equal? scene (host-scene h))
        (let ([bytes (string->utf8 (json:stringify (list->vector scene)))])
          (when (or (> (length scene) 64) (> (bytevector-length bytes) 262144))
            (error 'native-view "scene exceeds 64 providers or 256 KiB"))
          (if (host-send h)
              (unless (positive? ((host-send h) bytes (bytevector-length bytes)))
                (error 'native-view "Android rejected view scene"))
              (begin
                (for-each
                  (lambda (row)
                    (when (= (vector-length row) 5)
                      ((foreign-procedure "moi_desktop_service" (integer-64 string string boolean) void)
                       (vector-ref row 0) (vector-ref row 1) (vector-ref row 2) (vector-ref row 4))))
                  scene)
                ((foreign-procedure "moi_desktop_commit" () void))))
          (host-bindings-set! h next)
          (host-scene-set! h scene)))))
  (define (receive h message)
    (let* ([parts (vector->list (json:parse message))]
           [slot (find (lambda (x) (= (cadr x) (car parts))) (host-bindings h))])
      (cond
        [(integer? (cadr parts))
         ;; A terminal reply owns a separate byte buffer. Consume even a
         ;; stale completion so a detached service cannot retain its bytes.
         (let* ([size (cadddr parts)] [data (make-bytevector size)]
                [status (vector-ref '#(#f done error cancelled timeout) (caddr parts))])
           (and (positive? ((foreign-procedure "moi_service_bytes" (u8* int) int) data size))
                slot (eq? (caar slot) 'service)
                (list 'service-reply (caddr slot) (cadr parts) status data)))]
        [(not slot) #f]
        [(eq? (caar slot) 'service) (list 'native-service (caddr slot) (cadr parts) (caddr parts))]
        [else (cons* 'native-view (caddr slot) (cdr parts))]))))
