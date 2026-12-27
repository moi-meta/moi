;; Only import trusted SDK macros. An editor request must never load a
;; project's libraries, run its macro transformers or invoke application code.
(include "scheme/moi/private/vocabulary.ss")

(define (trusted-macro-import? spec)
  (and (list? spec) (pair? spec)
       (or (member spec '((moi ui) (moi test)))
           (and (memq (car spec) '(prefix rename only except))
                (pair? (cdr spec)) (trusted-macro-import? (cadr spec))))))

(define (editor-environment b)
  (define header (raw (imports b)))
  (define sets (if (and (list? header) (pair? header))
                   (application-imports "import" (cdr header)) '()))
  (cons (retired-bindings sets)
    (copy-environment
      (apply environment
        '(only (chezscheme) quote quasiquote unquote unquote-splicing
               if cond case else => begin let let* letrec letrec* let-values let*-values
               and or when unless set! do guard parameterize)
        '(only (moi private language) moi-form)
        '(moi syntax)
        (filter trusted-macro-import? sets)) #t)))

(define (expand-source a env)
  (expand (list 'moi-form a (car env)) (cdr env)))

(define retired-libraries (map car retired-imports))

(define (frontend-issues b)
  (define header (imports b))
  (define lib (library-form b))
  (define (problem a m)
    (if (annotation? a) (make-issue (start a) (end a) m) (make-issue 0 0 m)))
  (define (diagnostic e fallback)
    (define (location x)
      (and x
           (let ([a (syntax->annotation x)])
             (and (annotation? a)
                  (equal? (source-file-descriptor-path
                            (source-object-sfd (annotation-source a))) (buffer-path b))
                  a))))
    (let ([at (and (syntax-violation? e)
                   (let ([form (syntax-violation-form e)])
                     (or (location (syntax-violation-subform e)) (location form)
                         ;; Expansion can rebuild the list but retain the
                         ;; original annotation on its operator.
                         (syntax-case form ()
                           [(op . _) (location #'op)]
                           [_ #f]))))])
      (problem (or at fallback) (message e))))
  (cond
    [(not (equal? "moi" (path-extension (buffer-path b)))) (buffer-errors b)]
    [(pair? (buffer-errors b)) (buffer-errors b)]
    [(and lib (not (eq? 'export (head (nth (children lib) 2)))))
     (list (problem lib "expected a library with export and import"))]
    [(and lib (pair? (cdr (buffer-forms b))))
     (list (problem (cadr (buffer-forms b)) "one library per file"))]
    [(not (eq? 'import (head header)))
     (if (pair? (buffer-errors b)) (buffer-errors b)
         (list (problem header "start with (import ...)")))]
    [else
     (guard (e [else (list (diagnostic e header))])
       (let ([env (editor-environment b)]
             [surface (if lib (list-tail (children (car (buffer-surface b))) 4)
                          (cdr (buffer-surface b)))])
         ;; Chez reports a core transformer even for an unbound name.
         ;; Locally expanded defstruct forms install their own checkers.
         (define known #f)
         (define (record-macro? tag)
           (unless known (set! known (environment-symbols (cdr env))))
           (memq tag known))
         (append (filter-map
                   (lambda (a)
                     (guard (e [else (diagnostic e a)])
                       (expand-source (lower-application-form a (buffer-text b) record-macro?) env)
                       (when (eq? (head a) 'defstruct) (set! known #f))
                       #f))
                   surface)
                 (buffer-errors b))))]))
