(bad "--screenshots" "test" (tmp "app") "--update-baselines")
(with-project (app "Panels" "--id" "org.moi.panels")
  (define source (path app "tests/screenshots/main.moi"))
  (define baseline (path app "tests/baselines/dialog.png"))
  (define result (path build "screenshots/org.moi.panels" host "dialog"))
  (define (render color)
    (save source (cat
      "(import (open moi/test) moi/test/screen moi/ui moi/view moi/canvas moi/layout app/model)\n"
      "(defn art [tree node] (canvas/rectangle (view/node-bounds node) " color "))\n"
      "(defn tile [tree node]\n"
      "  (let [box (layout/bounds 0 0 20 20)]\n"
      "    (canvas/clip box (fn [] (canvas/rectangle box #x52ba83)))))\n"
      "(defn reference [tree node] (canvas/rectangle (layout/bounds 25 25 10 10) #x52ba83))\n"
      "(defn pixels [el] (screen/screenshot el 100 100 1 0 #f))\n"
      "(defn medal [tree node]\n"
      "  (canvas/rectangle (layout/bounds 8 8 84 84) #xffaa00)\n"
      "  (canvas/rectangle (layout/bounds 12 12 76 76) #x101010))\n"
      "(defn ink [tree node] (canvas/rectangle (layout/bounds 8 8 84 84) #x101010))\n"
      "(defn gold [tree node] (canvas/rectangle (layout/bounds 8 8 84 84) #xffaa00))\n"
      "(defn nested [under]\n"
      "  (view/clip-children (ui/stack (view/panel-motion #f .5 1 0 :quick\n"
      "    (ui/stack (view/panel-motion #f .5 1 0 :quick\n"
      "      (ui/stack (ui/canvas under) (ui/canvas ink))))))))\n"
      "(defn popup [shown]\n"
      "  (view/clip-children (ui/stack\n"
      "    (view/panel-motion shown 0 .92 0 :quick (ui/stack\n"
      "      (ui/canvas medal)\n"
      "      (view/panel-motion shown 0 .8 0 :quick\n"
      "        (ui/button \"Back\" (key :back) (size 60 24) (on-click '(toggle))))))\n"
      "    (ui/button \"Toggle\" (key :toggle) (size 60 20) (on-click '(toggle))))))\n"
      "(test \"each run starts with clean assets and working files\"\n"
      "  (expect (file-exists? \"content/fixed.ttf\"))\n"
      "  (expect (not (file-exists? \"previous-run\")))\n"
      "  (call-with-output-file \"previous-run\" (fn [out] (display \"seen\" out))))\n"
      "(test \"occluded gold never bleeds into a nested group\"\n"
      "  (expect (pixels (nested gold)) => (pixels (nested ink))))\n"
      "(test \"panel clip moves inside a stationary viewport\"\n"
      "  (expect (pixels (view/clip-children (ui/stack\n"
      "    (view/panel-motion #f 1 .5 0 :quick (ui/canvas tile)))))\n"
      "    => (pixels (ui/canvas reference))))\n"
      "(test \"interrupt a clipped nested fade\"\n"
      "  (expect (screen/check-replay \"medal\" #f (fn [s e] (not s)) popup\n"
      "    '((0 frame) (.01 tap toggle) (.05 frame) (.07 tap toggle) (.10 frame)\n"
      "      (.13 down 50 50) (.14 move 80 80) (.15 cancel) (.45 frame))\n"
      "    100 100 2 \"fixed.ttf\" 1) => #f))\n"
      "(test \"panel pixels\"\n"
      "  (screen/check-screenshot \"dialog\"\n"
      "    (view/panel-motion #t .3 .7 .3 :quick\n"
      "      (ui/column (ui/canvas art (size 180 72)) (ui/button \"Back\" (on-click '(back)))))\n"
      "    240 160 2 .07 \"fixed.ttf\" 1))\n")))
  (copy "examples/daybreak/assets/fonts/400Regular/Outfit_400Regular.ttf" (path app "assets/fixed.ttf"))
  (render "#x52ba83")
  (bad "missing baseline" "test" app "--screenshots")
  (expect (not (file? baseline)))
  (moi "test" app "--screenshots" "--update-baselines")
  (must-exist baseline)
  (must-exist (path app "tests/baselines/medal-8.png"))
  (has (moi "test" app "--screenshots") "PASS panel pixels")
  ;; Reject the first divergent intermediate frame, even when both endpoints
  ;; match. Swapping in the closed frame also guards against a no-op replay.
  (let* ([file (path app "tests/baselines/medal-3.png")]
         [correct (bytes file)]
         [closed (bytes (path app "tests/baselines/medal-0.png"))]
         [prefix (path build "screenshots/org.moi.panels" host "medal-3")])
    (expect (not (equal? correct closed)))
    (save file closed)
    (let ([log (bad "frame 3 at 0.07s after (tap toggle)" "test" app "--screenshots")])
      (has log "pixels outside tolerance")
      (lacks log "frame 4 at"))
    (expect (bytes (cat prefix "-expected.png")) => closed)
    (expect (bytes (cat prefix "-actual.png")) => correct)
    (must-exist (cat prefix "-difference.png"))
    (save file correct))
  (render "#x52ba84")
  (unchanged baseline (lambda () (moi "test" app "--screenshots")))
  (render "#xff0011")
  (unchanged baseline (lambda () (bad "pixels outside tolerance" "test" app "--screenshots")))
  (for-each (lambda (suffix) (must-exist (cat result "-" suffix ".png")))
            '("expected" "actual" "difference"))
  (expect (bytes baseline) => (bytes (cat result "-expected.png")))
  (expect (not (equal? (hash-file baseline) (hash-file (cat result "-actual.png"))))))
