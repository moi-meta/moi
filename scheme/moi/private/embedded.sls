(library (moi private embedded)
  (export make-host sync! receive)
  (import (chezscheme) (prefix (moi view tree) v:) (prefix (moi layout) l:) (prefix (moi json) json:))

  ;; An incarnation lasts exactly as long as a keyed node with the same
  ;; provider and placement. Never route a queued event by user key alone.
  (define-record-type (host new-host host?)
    (fields send (mutable bindings) (mutable scene)))
  ;; Hosts can be remounted in the same process. Never recycle a channel
  ;; number while a previous Activity might still have queued an event.
  (define serial 0)
  (define (make-host send) (new-host send '() '()))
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
          (unless (positive? ((host-send h) bytes (bytevector-length bytes)))
            (error 'native-view "Android rejected view scene"))
          (host-bindings-set! h next)
          (host-scene-set! h scene)))))
  (define (receive h message)
    (let* ([parts (vector->list (json:parse message))]
           [slot (find (lambda (x) (= (cadr x) (car parts))) (host-bindings h))])
      (and slot
           (if (eq? (caar slot) 'service)
               (list 'native-service (caddr slot) (cadr parts) (caddr parts))
               (cons* 'native-view (caddr slot) (cdr parts)))))))
