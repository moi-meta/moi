(library (moi frame)
  (export request every cancel redraw advance
          batch? steps remaining alpha discarded)
  (import (chezscheme) (only (moi private frames) request every cancel redraw))

  (define-record-type batch
    (fields (immutable count steps) (immutable carry remaining)
            (immutable fraction alpha) (immutable lost discarded)))

  ;; Work in steps to keep exact timestamps exact. Only snap inexact values
  ;; within a tiny fraction of a tick, never a genuine early frame.
  (define (advance hz limit carry elapsed)
    (unless (and (integer? hz) (exact? hz) (positive? hz)
                 (integer? limit) (exact? limit) (positive? limit))
      (error 'advance "expected a positive exact rate and catch-up limit" hz limit))
    (unless (and (real? carry) (finite? carry) (<= 0 carry) (< (* carry hz) 1)
                 (real? elapsed) (finite? elapsed) (>= elapsed 0))
      (error 'advance "expected less than one step of carry and nonnegative finite seconds" carry elapsed))
    (let ([total (+ (* hz carry) (* hz elapsed))])
      (unless (finite? total) (error 'advance "elapsed time exceeds numeric range" elapsed))
      (let* ([units (if (and (inexact? total) (>= total 0.5)
                             (< (abs (- total (round total))) 1e-10))
                        (round total) total)]
             [whole (exact (floor units))]
             [fraction (- units whole)]
             [count (min limit whole)])
        (make-batch count (/ fraction hz) fraction (/ (- whole count) hz))))))
