(library (moi private input-batch)
  (export collect-input input-batch? input-batch-events next-motion)
  (import (chezscheme))
  ;; Only the live window dispatcher can read additional native events.
  (define next-motion (make-parameter #f))
  ;; Focus loss can end several captures at once. Do not overload user lists.
  (define-record-type input-batch (fields events))
  (define (collect-input messages)
    (let ([events (filter values messages)])
      (cond [(null? events) #f] [(null? (cdr events)) (car events)]
            [else (make-input-batch events)]))))
