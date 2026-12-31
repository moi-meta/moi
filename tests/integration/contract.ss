;; Compare whole snapshots, independently of the docs-only api export.
(define baseline "api/2.24.0.scm")
(define copy (tmp "candidate.scm"))
(define original (replace (text baseline) "\r" ""))
(define (compare) (moi "tools" "api-manifest" "--source" copy))
(has (moi "tools" "api-manifest") "public contract rows")
(moi "tools" "api-manifest" "--output" copy)
(expect (text copy) => original)
;; A 2.x extension must retain every previously exported call shape.
(let ([rows (make-hashtable equal-hash equal?)])
  ;; Compare arities and parameter lists as data. Adding an overload to
  ;; view/at or canvas/render-to-bitmap must preserve every old call.
  (define (compatible? old new)
    (or (equal? old new)
        (and new (eq? (cadddr old) 'procedure) (eq? (cadddr new) 'procedure)
             (= 6 (length old) (length new))
             (for-all (lambda (i)
                        (for-all (lambda (x) (member x (list-ref new i))) (list-ref old i)))
                      '(4 5)))))
  (define (exports file visit)
    (for-each (lambda (line)
                (when (starts? line "(export ")
                  (let ([row (read (open-input-string line))])
                    (visit (cons (cadr row) (caddr row)) row))))
              (lines file)))
  (exports baseline (lambda (key row) (hashtable-set! rows key row)))
  (for-each
    (lambda (version)
      (exports (cat "api/" version ".scm")
        (lambda (key old)
          (ensure (compatible? old (hashtable-ref rows key #f)) "Changed ~a export ~s" version old))))
    '("2.0.0" "2.2.0" "2.3.0" "2.4.0" "2.5.0" "2.6.0" "2.7.0" "2.8.0" "2.9.0" "2.10.0" "2.11.0" "2.12.0" "2.13.0" "2.14.0" "2.15.0" "2.16.0" "2.17.0" "2.18.0" "2.19.0" "2.20.0" "2.21.0" "2.22.0" "2.23.0")))
(has original "\"texture-budgets!\"" "\"texture-usage\"" "\"gpu-layer\"" "\"screenshot\"" "moi_canvas_register_layer" "(shader pipelines")
(has original "(library \"moi/frame\" stable" "(event frame (frame key active-seconds elapsed-seconds)"
  "(effect frame request every cancel redraw)")
(has original "(library \"moi/input\" stable" "(event watched-input (input window-id)")
(has original "(package native imports exact-libraries schemeOnly explicit-target)")
(has original "(library \"moi/base64\" stable" "\"update!\" procedure (2 4)" "\"decode\" procedure (1 2)")
(has original "\"on-shortcut\"" "(on-shortcut (2)" "\"focus-key!\"" "\"request-focus\""
     "\"render-to-bitmap\" procedure (3 4)" "\"target-supports?\"")
(has original "\"call-with-response\"" "\"download!\"" "\"download\"" "\"copy!\"" "\"copy\""
     "\"call-with-input\"" "\"call-with-output!\"")
(has original "\"clip-rounded\"" "\"clip-circle\"" "\"dash-pattern\"" "\"dashed-path\"" "\"for-each-dash\"")
(has original "(export \"moi/system\" \"preference\" procedure (1)")
(has original "\"shape-text\"" "\"shaped-text?\"" "\"text-advance\"" "\"text-bounds\"" "\"text-clusters\"" "\"draw-text-path\"")
(has original "\"layout-text\"" "\"paragraph\"" "\"draw-text\"" "(max-lines (1)" "(line-height (1)" "(overflow (1)")
(has original "androidNeverForLocation" "maxSdkVersion" "usesPermissionFlags")
(has original "moi_service.h" "MoiDesktopService" "moi_service_reply" "moi_service_emit" "\"services\"")
(has original "service-command!" "cancel-service-command!" "(service-reply key request-id status bytes)")
(has original "no-features" "features template" "\"package feature\"" "\"feature native\"")
(has original "\"native-service\"" "\"frame-statistics\"" "\"check-replay\"" "\"pointer-style\"")
(has original "\"lazy-row\"" "\"lazy-grid\"" "\"scroll-to-item\"" "\"panel-motion\""
     "\"check-screenshot\"" "update-baselines")
(unchanged copy (lambda () (bad "Already exists" "tools" "api-manifest" "--output" copy)))
(has (compare) "Verified")
(has original "desktopLinks" "(notification-queue 16 3000)" "\"post!\" procedure (4)" "\"offer!\" procedure (3)")
(has original "(library \"moi/view\" stable" "(library \"moi/diagnostics\" experimental"
  "(export \"moi\" \"run\" procedure (3 4)" "(export \"moi/ui\" \"text\" macro"
  "(record \"moi/layout\" \"x\" region read left)" "(event timer" "(effect procedure"
  "(cli switches" "(settings \"tools/cli/project.ss\" \"moi.json\"" "(editor-schema"
  "(control text " "(record \"moi/layout\" \"bounds\" region constructor" "(event window"
  "(native-abi 2" "(capability rendering" "(grammar reserved")
(lacks original "compatibility-only" "moi/container" "moi/ui/tree" "moi/playback" "moi/model"
  "(export \"moi\" \"define-model\"" "(export \"moi\" \"event-case\"" "(export \"moi\" \"run-app\""
  "(library \"moi/private/" "serial focus hover capture")
(for-each (lambda (edit)
  (ensure (not (equal? edit original)) "Fixture did not change")
  (save copy edit)
  (unchanged copy (lambda () (bad "API drift at row" "tools" "api-manifest" "--source" copy))))
  (list (cat original "(unexpected)\n")
        (substring original 0 (find-at original "(native-abi 2"))
        (replace original "(grammar reserved" "(grammar changed")
        (replace original "(native-abi 2" "(native-abi 3")
        (replace original "\"run\" procedure (3 4)" "\"run\" procedure (3)")))
