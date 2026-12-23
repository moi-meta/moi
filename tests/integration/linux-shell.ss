;; Run in each development shell on an X11 display (Xvfb in CI).
(ensure (equal? host "linux") "Run this suite on Linux x64")
(load "tests/desktop-release.ss")
(desktop-setup)
(has (moi "test" counter) "0 failed")
(moi "doctor" "--project" counter "--target" host "--offline")
(test-release counter "org.moi.counter" "counter" "0.1.0")
;; A test on a foreign distribution must not pass by using the host loader
;; or finding SDL's dynamically loaded X11 backend only in /usr/lib.
(when (env "MOI_TEST_STORE")
  (let* ([store (env "MOI_TEST_STORE")]
         [lib (trim (ok "pkg-config" "--variable=libdir" "x11"))]
         [x11 (trim (ok "realpath" lib))])
    (ensure (starts? x11 store) "Unexpected X11 library directory ~a" x11)
    (for-each (lambda (app) (has (ok "readelf" "-lW" app) store))
              (list scheme (program "counter")))
    (has (ok "readelf" "-dW" (program "counter")) x11)
    (notes "Verified the Chez and application loaders and X11 libraries in ~a" store)))
(test-release fonts "test.moi.fonts" "fonts" "0.1.0")
