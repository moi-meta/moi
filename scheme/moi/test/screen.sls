(library (moi test screen)
  (export mount render! mount-at render-at! node
          focused? accessible-name role send! tap!
          text advance! pixel-differences screenshot check-screenshot input-recorder check-replay)
  (import (chezscheme) (prefix (moi private fonts) f:) (prefix (moi view tree) u:) (prefix (moi layout) l:)
          (only (moi private paint-state) frame-font frame-renderer with-fresh-paint))
  (define (render-at! tree component bounds)
    (u:reconcile! tree component bounds)
    tree)
  (define (mount-at component bounds)
    (render-at! (u:make-tree) component bounds))
  (define (render! tree component width height)
    (render-at! tree component (l:bounds 0 0 width height)))
  (define (mount component width height)
    (render! (u:make-tree) component width height))
  (define (node tree key)
    (let ([matches (filter (lambda (item) (equal? key (u:node-key item))) (u:nodes tree))])
      (unless (= (length matches) 1) (error 'node "expected a unique node" key (length matches)))
      (car matches)))
  (define (focused? tree key) (eq? (node tree key) (u:focused tree)))
  (define (accessible-name tree key) (u:node-accessible-name (node tree key)))
  (define (role tree key) (u:node-role (node tree key)))
  (define send! u:input!)
  (define tap!
    (case-lambda
      [(tree key) (tap! tree key 0)]
      [(tree key time)
       (let* ([n (node tree key)] [area (u:node-bounds n)]
              [x (+ (l:x area) (* .5 (l:width area)))]
              [y (+ (l:y area) (* .5 (l:height area)))])
         (send! tree (list 'down x y time))
         (send! tree (list 'up x y (+ time .08))))]))
  (define (text tree key) (u:node-name (node tree key)))
  (define advance! u:advance!)
  (define (pixels op path w h rgba)
    ((foreign-procedure "moi_test_pixels" (int utf-8 int int u8*) int) op path w h rgba))
  (define (physical n scale)
    (let ([v (* n scale)])
      (unless (and (integer? v) (<= 1 v 8192))
        (error 'screenshot "expected 1 to 8192 whole physical pixels per side" v))
      (exact v)))
  (define (screenshot component width height scale seconds font)
    (unless (and (foreign-entry? "moi_test_frame") (getenv "MOI_SCREEN_ROOT"))
      (error 'screenshot "run moi test PROJECT --screenshots"))
    (unless (and (real? scale) (< 0 scale) (<= scale 8)
                 (real? seconds) (finite? seconds) (>= seconds 0)
                 (or (not font) (string? font) (f:family? font)))
      (error 'screenshot "expected positive scale up to 8, nonnegative seconds and a font asset, family or #f"))
    (let* ([w (physical width scale)] [h (physical height scale)]
           [screen (l:bounds 0 0 width height)] [rgba (make-bytevector (* 4 w h))])
      (unless (positive? ((foreign-procedure "moi_test_frame" (int int double) int) w h (inexact scale)))
        (error 'screenshot "could not size the software frame"))
      (parameterize ([frame-font font])
        (with-fresh-paint (lambda () ((frame-renderer) component screen seconds))))
      (unless (= 1 (pixels 0 "" w h rgba)) (error 'screenshot "could not read frame"))
      rgba))
  (define (check-screenshot name component width height scale seconds font tolerance)
    (unless (and (string? name) (<= 1 (string-length name) 100)
                 (for-all (lambda (c) (or (char-alphabetic? c) (char-numeric? c) (memv c '(#\- #\_))))
                          (string->list name))
                 (fixnum? tolerance) (<= 0 tolerance 255))
      (error 'check-screenshot "use letters, digits, hyphens or underscores and tolerance 0 to 255"))
    (let* ([actual (screenshot component width height scale seconds font)]
           [w (physical width scale)] [h (physical height scale)]
           [file (string-append (getenv "MOI_SCREEN_BASE") "/" name ".png")]
           [prefix (string-append (getenv "MOI_SCREEN_RESULTS") "/" name)])
      (define (save path data)
        (when (file-symbolic-link? path) (error 'check-screenshot "refusing symbolic link" path))
        (unless (= 1 (pixels 2 path w h data)) (error 'check-screenshot "cannot save image" path)))
      (cond
        [(equal? (getenv "MOI_SCREEN_UPDATE") "1") (save file actual)]
        [(not (file-regular? file))
         (save (string-append prefix "-actual.png") actual)
         (error 'check-screenshot "missing baseline, review actual before --update-baselines" file)]
        [else
         (let* ([expected (make-bytevector (bytevector-length actual) 0)]
                [status (pixels 1 file w h expected)]
                [count (if (= status 1) (pixel-differences expected actual w h tolerance) (* w h))])
           (unless (zero? count)
             (let ([difference (make-bytevector (bytevector-length actual) 0)]
                   [copy (string-append prefix "-expected.png")])
               (save (string-append prefix "-actual.png") actual)
               (when (file-symbolic-link? copy) (error 'check-screenshot "refusing symbolic link" copy))
               (call-with-port (open-file-output-port copy (file-options no-fail))
                 (lambda (p) (put-bytevector p (call-with-port (open-file-input-port file) get-bytevector-all))))
               (do ([i 0 (+ i 4)]) ((= i (bytevector-length actual)))
                 (bytevector-u8-set! difference (+ i 3) 255)
                 (when (or (not (= status 1)) (different? expected actual i tolerance))
                   (bytevector-u8-set! difference i 255)))
               (save (string-append prefix "-difference.png") difference)
               (error 'check-screenshot (if (= status 1) "pixels outside tolerance" "wrong size or unreadable PNG")
                      name count))))])))
  ;; Store absolute seconds. Pointer times are injected on playback, so
  ;; gesture thresholds and animation deltas share the same clock.
  (define (validate-step previous seconds event)
    (unless (and (real? seconds) (finite? seconds) (>= seconds previous)
                 (list? event) (pair? event)
                 (case (car event)
                   [(frame cancel blur) (= 1 (length event))]
                   [(tap) (= 2 (length event))]
                   [(contact-down contact-move contact-up contact-cancel)
                    (and (= 4 (length event)) (integer? (cadr event)) (exact? (cadr event)) (>= (cadr event) 0)
                         (for-all (lambda (v) (and (real? v) (finite? v))) (cddr event)))]
                   [(pinch) (and (= 4 (length event))
                                 (for-all (lambda (v) (and (real? v) (finite? v))) (cdr event))
                                 (positive? (cadddr event)))]
                   [(down touch-down move up hover) (and (= 3 (length event))
                     (for-all (lambda (v) (and (real? v) (finite? v))) (cdr event)))]
                   [else #f]))
      (error 'check-replay "expected nondecreasing seconds and a frame, tap, pointer or cancellation" seconds event)))
  (define (input-recorder)
    (let ([steps '()] [previous 0])
      (case-lambda
        [() (reverse steps)]
        [(seconds event)
         (validate-step previous seconds event)
         (set! steps (cons (cons seconds (list-copy event)) steps))
         (set! previous seconds)])))
  (define (check-replay name initial update view steps width height scale font tolerance)
    (define tree (u:make-tree))
    (define state initial)
    (define (deliver event area)
      (let ([message (send! tree event)])
        (when message
          (for-each (lambda (m) (set! state (update state m))) (u:input-messages message))
          (render-at! tree (view state) area))))
    (unless (and (pair? steps) (list? steps)) (error 'check-replay "expected recorded frames"))
    (let loop ([i 0] [previous 0] [rest steps])
      (unless (null? rest)
        (let ([seconds (caar rest)] [event (cdar rest)])
          (define (step area)
            (when (zero? i) (render-at! tree (view state) area))
            (advance! tree (- seconds previous))
            (case (car event)
              [(frame) (void)]
              [(tap)
               (let* ([b (u:node-bounds (node tree (cadr event)))]
                      [x (+ (l:x b) (/ (l:width b) 2))] [y (+ (l:y b) (/ (l:height b) 2))])
                 (deliver (list 'down x y seconds) area)
                 (deliver (list 'up x y seconds) area))]
              [(down touch-down up move contact-down contact-move contact-up contact-cancel) (deliver (append event (list seconds)) area)]
              [else (deliver event area)])
            tree)
          (validate-step previous seconds event)
          (guard (e [else (error 'check-replay
                            (format "frame ~a at ~as after ~s: ~a" i seconds event
                              (if (message-condition? e) (condition-message e) "render failed"))
                            (if (irritants-condition? e) (condition-irritants e) '()))])
            (check-screenshot (format "~a-~a" name i) step width height scale seconds font tolerance))
          (loop (+ i 1) seconds (cdr rest)))))
    state)
  (define (different? expected actual i tolerance)
    (let channel ([j i])
      (and (< j (+ i 4))
           (or (> (abs (- (bytevector-u8-ref expected j) (bytevector-u8-ref actual j))) tolerance)
               (channel (+ j 1))))))
  (define (pixel-differences expected actual width height tolerance)
    (unless (and (fixnum? tolerance) (<= 0 tolerance 255)
                 (fixnum? width) (> width 0) (fixnum? height) (> height 0)
                 (= (* 4 width height) (bytevector-length expected) (bytevector-length actual)))
      (error 'pixel-differences "invalid RGBA8 dimensions or channel tolerance"))
    (let loop ([i 0] [count 0])
      (if (= i (bytevector-length actual)) count
          (loop (+ i 4) (if (different? expected actual i tolerance) (+ count 1) count))))))
