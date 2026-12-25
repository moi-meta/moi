;; Drive the real native queue. A smoke invocation only generates synthetic taps.
(load "tests/probe-release.ss")
(define archive (built (moi "publish" "tests/multitouch" "--output" temp)))
(moi "add" archive "--project" app "--target" platform-name)
(copy "tests/multitouch.ss" (path app "main.ss"))
(define package (built (moi "build" app "--release" "--target" platform-name)))
(define (report log)
  (has log "CONTACT " "PASS contacts")
  (for-each (lambda (s) (when (find-at s "CONTACT ") (display s) (newline))) (split log "\n")))
(cond
  [(and mobile? serial)
   (with-apk id package (lambda ()
     (let ([pid (launch id)])
       (report (await-log (lambda () (app-log pid)) "PASS contacts")))))]
  [mobile? (lacks (aapt "badging" package) "application-debuggable")]
  [else
   (windows-only)
   (unzip package (tmp "win"))
   (report (in-dir (tmp "win") (lambda () (ok (tmp "win/Probe.exe")))))])
