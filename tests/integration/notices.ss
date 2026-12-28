;; No OS permission prompts or outgoing notifications in this suite.
(load "tests/probe-release.ss")
(load "tests/fixture-sdk.ss")
(define clone (tmp "sdk"))
(copy-fixture-sdk clone)
(when windows? (shorten-android-staging! (path clone "platforms/android/app/build.gradle")))
(define worker (path clone "platforms/shared/runtime/notices.c"))
(patch worker "#define MOI_NOTICE_TIMEOUT 3000" "#define MOI_NOTICE_TIMEOUT 250")
(patch worker "#include \"runtime/integration.h\""
  (cat "#define MOI_NOTICE_TEST\n#include \"runtime/integration.h\"\n" (text "tests/notice-service.h")))
(patch worker "answer = moi_system_action(" "answer = simulated(")
(copy "tests/notices.ss" (path app "main.ss"))
(define package (built (ok scheme "--script" (path clone "tools/moi.ss") "build" app "--release"
                          "--target" platform-name)))
(define log (probe-release package (lambda (bytes) #t) "PASS notice queue"))
(when (or serial (not mobile?))
  (has log "NOTICE enqueue" "NOTICE status")
  (for-each (lambda (s) (when (find-at s "NOTICE ") (display s) (newline))) (split log "\n")))
