(library (moi private locations)
  (export at-source with-locations failure-location install-location-build!)
  (import (chezscheme))

  ;; Marks survive macro expansion without wrapping application procedures
  ;; or changing their arity, multiple values or tail calls.
  (define marker (gensym))
  (define last-site (make-thread-parameter #f))
  (define build #f)
  (define (install-location-build! id) (set! build id))
  (define (failure-location)
    (and (last-site) (if build (string-append build "." (last-site)) (last-site))))
  (define (with-locations thunk)
    (last-site #f)
    (with-exception-handler
      (lambda (e)
        (last-site (continuation-marks-first (current-continuation-marks) marker #f))
        (raise-continuable e))
      thunk))
  (meta define (source-of x)
    (let ([a (syntax->annotation x)])
      (and (annotation? a)
           (call-with-values
             (lambda () (locate-source-object-source (annotation-source a) #t #t))
             (case-lambda
               [(file line col)
                (and (equal? (path-extension file) "moi") (format "~a:~a:~a" file line col))]
               [() #f])))))
  (meta define (location-token site)
    (let ([file (getenv "MOI_LOCATION_MAP")])
      (if (or (not file) (string=? file "")) site
          (let ([id (gensym->unique-string (gensym))])
            (call-with-port
              (open-output-file file 'append)
              (lambda (out)
                (write (cons id site) out) (newline out)))
            id))))
  (define-syntax at-source
    (lambda (stx)
      (syntax-case stx ()
        [(_ (candidate ...) body)
         (let ([site (exists source-of (syntax->list #'(candidate ...)))])
           (if site
               #`(with-continuation-mark marker #,(location-token site) body)
               #'body))]))))
