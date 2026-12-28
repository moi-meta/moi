;; Install only a new test app on a disposable emulator. The source fixture
;; runs inside the same application sandbox and never enters the package.
(ensure (option 'source) "Supply --source path/to/moi-settings")
(load "tests/probe-release.ss")
(define checkout (absolute (option 'source)))
(define archive (built (moi "publish" checkout "--output" temp)))
(define main (path app "main.moi"))
(define (add! zip) (moi "add" zip "--project" app "--target" platform-name))
(define (release)
  (built (moi "build" app "--release" "--target" platform-name)))
(define (inspect file enabled?)
  (define modules (lines (path (release-work build platform-name id) "modules.txt")))
  (expect (and (member "plugin:moi-settings" modules) #t) => enabled?)
  (when mobile?
    (let ([dex (bytevector->string (entry-bytes file "classes.dex") (make-transcoder (latin-1-codec)))])
      ((if enabled? has lacks) dex "moi-settings-import")
      (lacks (aapt "badging" file) "application-debuggable")))
  (printf "Verified ~a preference reader ~s, ~a bytes\n" platform-name enabled? (size file)))
(define (check-import)
  (let ([file (release)])
    (inspect file #t)
    (when serial
      (with-apk id file
        (lambda ()
          (for-each (lambda (origin)
            (let* ([pid (launch id)]
                   [log (await-log (lambda () (app-log pid))
                          (cat "PASS settings " origin) "PASS preferences unchanged" "moi: first frame")])
              (for-each (lambda (line)
                (let ([i (find-at line "BENCH ")]) (when i (printf "~a\n" (drop line i)))))
                (split log "\n"))
              (shell "am" "force-stop" id))) '("imported" "current")))))))
(when (and mobile? (not serial)) (temporary-android-key!))
(lacks (join (entries archive) "\n") "Seed.java" "ReaderCheck" "tests/")
(add! archive)
(if mobile?
    (begin
      (add! (built (moi "publish" (path checkout "tests/android/fixture") "--output" temp)))
      (copy (path checkout "tests/android/main.moi") main)
      (check-import)
      (moi "remove" "prefs-fixture" "--project" app))
    (begin
      (copy (path checkout "tests/desktop/main.moi") main)
      (let ([file (release)])
        (inspect file #f)
        (probe-release file (lambda (binary) (ensure (> (bytevector-length binary) 0) "Empty executable")) "PASS desktop fallback"))))
;; The same project now imports only the store. A stale service or compiled
;; module from the preceding build must not survive the import change.
(copy (path checkout "tests/probe/main.moi") main)
(let ([file (release)])
  (inspect file #f)
  (let ([log (probe-release file (lambda (binary) (ensure (> (bytevector-length binary) 0) "Empty executable")) "PASS package probe")])
    (when (string? log)
      (for-each (lambda (line)
        (let ([start (find-at line "BENCH ")]) (when start (printf "~a\n" (drop line start)))))
        (split log "\n")))))
