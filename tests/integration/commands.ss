;; Drive the real primary window key mapping and view loop. Never install
;; the injection hook in the SDK or send input to the user's desktop.
(load "tests/probe-release.ss")
(load "tests/fixture-sdk.ss")
(define clone (tmp "sdk"))
(define main (path clone "platforms/shared/runtime/main.c"))
(copy-fixture-sdk clone)
(when windows? (shorten-android-staging! (path clone "platforms/android/app/build.gradle")))
(copy "tests/commands.h" (path clone "platforms/shared/runtime/commands.h"))
(patch main "bool injected = false;" "bool injected = false;\n#include \"commands.h\"")
(copy "tests/commands.ss" (path app "main.ss"))
(define package (built (ok scheme "--script" (path clone "tools/moi.ss") "build" app "--release"
                          "--target" platform-name)))
(define log (probe-release package (lambda (bytes) #t) "PASS native shortcuts and focus"))
(when (or serial (not mobile?))
  (has log "COMMAND " "dispatch-100" "focus-100")
  (for-each (lambda (s) (when (find-at s "COMMAND ") (display s) (newline))) (split log "\n")))
