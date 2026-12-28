;; Export uses the production render thread, including Android and GPU.
(load "tests/probe-release.ss")
(copy "tests/offscreen.ss" (path app "main.ss"))
(copy "examples/sona/assets/fonts/Outfit_400Regular.ttf" (path app "assets/test.ttf"))
(copy "examples/sona/assets/art/disc.png" (path app "assets/disc.png"))
(when (and mobile? (not serial)) (temporary-android-key!))
(define package (built (moi "build" app "--release" "--target" platform-name)))
(define (report log)
  (for-each (lambda (s) (when (find-at s "RASTER ") (display s) (newline))) (split log "\n"))
  (has log "RASTER " "clip-cover" "aligned-six" "shape-mixed" "path-48" "slices-48" "path-text passed" "dash-512" "dash-stroke" "wrap-cold" "wrap-warm" "theme-shadow-64" "PASS offscreen" "first frame"))
(cond
  [(and mobile? serial)
   (with-apk id package (lambda ()
     (let ([pid (launch id)])
       (report (await-log (lambda () (app-log pid)) "PASS offscreen" "moi: first frame")))))]
  [mobile? (lacks (aapt "badging" package) "application-debuggable")]
  [windows?
   (unzip package (tmp "win"))
   (for-each (lambda (backend)
     (putenv "MOI_RENDERER" backend)
     (report (in-dir (tmp "win") (lambda () (ok (tmp "win/Probe.exe") "--smoke")))))
     '("default" "software" "gpu"))]
  [else (report (probe-release package (lambda (bytes) #t) "PASS offscreen"))])
