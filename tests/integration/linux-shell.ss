;; Run in each development shell on an X11 display (Xvfb in CI).
(ensure (equal? host "linux") "Run this suite on Linux x64")
(load "tests/desktop-release.ss")
(desktop-setup)
(has (moi "test" counter) "0 failed")
(test-release counter "org.moi.counter" "counter" "0.1.0")
(test-release fonts "test.moi.fonts" "fonts" "0.1.0")
(moi "doctor" "--target" host "--offline")
