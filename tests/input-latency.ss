(import (chezscheme) (prefix (moi view) v:))
(define paint! (foreign-procedure "latency_paint" () void))
(define feed
  (v:paint (lambda (tree node) (paint!))
    (v:lazy-column 'feed (list->vector (iota 10000)) values
      (lambda (index)
        (v:size #f 64 (v:label 'item (format "Scroll test   ~a" index)))) 64)))
(v:run 0 (lambda (state event) state) (lambda (state) feed))
