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
      "(test \"each run starts with clean assets and working files\"\n"
      "  (expect (file-exists? \"content/fixed.ttf\"))\n"
      "  (expect (not (file-exists? \"previous-run\")))\n"
      "  (call-with-output-file \"previous-run\" (fn [out] (display \"seen\" out))))\n"
      "(test \"panel clip moves inside a stationary viewport\"\n"
      "  (expect (pixels (view/clip-children (ui/stack\n"
      "    (view/panel-motion #f 1 .5 0 :quick (ui/canvas tile)))))\n"
      "    => (pixels (ui/canvas reference))))\n"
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
  (has (moi "test" app "--screenshots") "PASS panel pixels")
  (render "#x52ba84")
  (unchanged baseline (lambda () (moi "test" app "--screenshots")))
  (render "#xff0011")
  (unchanged baseline (lambda () (bad "pixels outside tolerance" "test" app "--screenshots")))
  (for-each (lambda (suffix) (must-exist (cat result "-" suffix ".png")))
            '("expected" "actual" "difference"))
  (expect (bytes baseline) => (bytes (cat result "-expected.png")))
  (expect (not (equal? (hash-file baseline) (hash-file (cat result "-actual.png"))))))
