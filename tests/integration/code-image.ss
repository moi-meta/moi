;; Check the documented QR-to-PNG recipe with both published engines loaded.
(load "tests/probe-release.ss")
(copy "tests/fixtures/code-image/main.moi" (path app "main.moi"))
(for-each (lambda (pin)
  (moi "add" pin "--project" app "--target" platform-name))
  '("moi-imaging@0.3.0" "moi-barcode@0.1.0"))
(copy "examples/darkroom/assets/sunset.png" (path app "assets/sunset.png"))
(define package (built (moi "build" app "--release" "--target" platform-name)))
(define (report log)
  (has log "QR-PNG " "RGBA 256 " "RGBA 1024 " "copy-six " "fit-photo " "first frame")
  (for-each (lambda (s)
              (when (or (find-at s "QR-PNG ") (find-at s "RGBA ")) (display s) (newline)))
            (split log "\n")))
(cond
  [(and mobile? serial)
   (with-apk id package (lambda ()
     (let ([pid (launch id)])
       (report (await-log (lambda () (app-log pid)) "QR-PNG " "moi: first frame")))))]
  [mobile? (lacks (aapt "badging" package) "application-debuggable")]
  [windows?
   (unzip package (tmp "win"))
   (report (smoke (tmp "win") (tmp "win/Probe.exe")))]
  [else (probe-release package (lambda (bytes) #t) "QR-PNG ")])
