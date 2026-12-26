(library (moi private paint-state)
  (export matrix alpha scissor shape-clips blend with-fresh-paint frame-font frame-renderer frame-origin
          panel-boundary panel-projection panel-box panel-point)
  (import (chezscheme) (prefix (moi layout) l:))
  (define panel-boundary (make-parameter #f))
  (define panel-projection (make-parameter #f))
  (define (panel-point state x y inverse?)
    (let* ([cx (list-ref state 3)] [cy (list-ref state 4)]
           [scale (if inverse? (/ (cadr state)) (cadr state))]
           [angle (if inverse? (- (caddr state)) (caddr state))]
           [c (* scale (cos angle))] [s (* scale (sin angle))])
      (cons (+ cx (* c (- x cx)) (* s (- cy y)))
            (+ cy (* s (- x cx)) (* c (- y cy))))))
  ;; Canvas scissors are axis-aligned. Use the same enclosure as semantics.
  (define (panel-box state box)
    (let* ([w (/ (l:width box) 2)] [h (/ (l:height box) 2)]
           [p (panel-point state (+ (l:x box) w) (+ (l:y box) h) #f)]
           [a (* (cadr state) (abs (cos (caddr state))))]
           [b (* (cadr state) (abs (sin (caddr state))))]
           [dx (+ (* a w) (* b h))] [dy (+ (* b w) (* a h))])
      (l:bounds (- (car p) dx) (- (cdr p) dy) (* 2 dx) (* 2 dy))))
  (define matrix (make-parameter '(1 0 0 1 0 0)))
  (define alpha (make-parameter 1))
  (define scissor (make-parameter '(0 0 -1 -1)))
  (define shape-clips (make-parameter #f))
  (define blend (make-parameter 0))
  (define frame-font (make-parameter #f))
  (define frame-origin (make-parameter #f))
  (define frame-renderer (make-parameter #f))
  (define (with-fresh-paint thunk)
    (parameterize ([matrix '(1 0 0 1 0 0)] [alpha 1] [scissor '(0 0 -1 -1)] [blend 0]
                   [shape-clips #f] [panel-boundary #f] [panel-projection #f])
      (thunk))))
