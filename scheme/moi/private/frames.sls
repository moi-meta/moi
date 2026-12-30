(library (moi private frames)
  (export request every cancel redraw command?
          make-schedule schedule! due deliver! deadline)
  (import (chezscheme))

  ;; Effects may be reused. Only the loop owns the mutable registrations.
  (define-record-type command (fields kind key))
  (define (keyed kind key)
    (unless (symbol? key) (error kind "expected a symbol for the frame key" key))
    (make-command kind key))
  (define (request key) (keyed 'request key))
  (define (every key) (keyed 'every key))
  (define (cancel key) (keyed 'cancel key))
  (define repaint (make-command 'redraw #f))
  (define (redraw) repaint)

  (define-record-type entry (fields key kind (mutable last) (mutable live?)))
  (define-record-type (schedule new-schedule schedule?)
    (fields (mutable entries) (mutable next)))
  (define (make-schedule) (new-schedule '() +inf.0))
  (define (deadline s) (schedule-next s))
  (define (retire! s entry)
    (entry-live?-set! entry #f)
    (schedule-entries-set! s (remq entry (schedule-entries s))))

  (define (schedule! s now effect invalidate!)
    (let ([key (command-key effect)] [kind (command-kind effect)])
      (if (eq? kind 'redraw)
          (invalidate!)
          (let ([old (find (lambda (item) (eq? key (entry-key item))) (schedule-entries s))])
            ;; Repeating the same request must not postpone it or reset dt.
            (unless (and old (eq? (entry-kind old) kind))
              (when old (retire! s old))
              (unless (eq? kind 'cancel)
                (schedule-entries-set! s
                  (append (schedule-entries s) (list (make-entry key kind now #t))))))))))

  ;; Snapshot before handling input and timers. A new request waits for the
  ;; next poll. Cancelling an entry invalidates it even in this snapshot.
  (define (due s now)
    (if (>= now (deadline s)) (schedule-entries s) '()))

  (define (deliver! s batch now handle interval)
    (for-each
      (lambda (item)
        (when (entry-live? item)
          (let ([dt (- now (entry-last item))])
            (if (eq? 'request (entry-kind item))
                (retire! s item)
                (entry-last-set! item now))
            (handle (list 'frame (entry-key item) now dt)))))
      batch)
    ;; Vsync blocks at present. Without it, advance from the prior deadline
    ;; and skip missed slots so a slow frame cannot cause a burst or drift.
    (cond
      [(null? (schedule-entries s))
       (unless (infinite? (deadline s)) (schedule-next-set! s +inf.0))]
      [(or (pair? batch) (infinite? (deadline s)))
       (let ([period (interval)] [next (deadline s)])
         (schedule-next-set! s
           (cond [(zero? period) now]
                 [(infinite? next) (+ now period)]
                 [else
                  (let ([target (+ next (* period (+ 1 (floor (/ (- now next) period)))))])
                    (if (> target now) target (+ now period)))])))])))
