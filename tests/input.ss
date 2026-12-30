(import (chezscheme) (prefix (moi input) input/) (only (moi layout) bounds)
        (only (moi test) test expect expect-raises))

(test "Centered content respects inset viewports, fractional scale and resize"
  (let ([wide (bounds 10 5 1800 900)] [tall (bounds 10 5 1600 1000)])
    (expect (input/content-point wide 1280 720 110 5) => '(0 . 0))
    (expect (input/content-point tall 1280 720 10 55) => '(0 . 0))
    (expect (input/content-point wide 1280 720 910 455) => '(640 . 360))
    (expect (input/content-point tall 1280 720 810 505) => '(640 . 360))
    (expect (input/content-point wide 1280 720 111.25 6.25) => '(1.0 . 1.0))))

(test "Outside drags and black bars remain outside the content"
  (expect (input/content-point (bounds 0 0 1800 900) 1280 720 0 450) => '(-80 . 360))
  (expect (input/content-point (bounds 0 0 1600 900) 1280 720 1700 1000) => '(1360 . 800)))

(test "Reject invalid content dimensions and non-finite pointer positions"
  (expect-raises condition? (input/content-point (bounds 0 0 0 5) 1 1 0 0))
  (expect-raises condition? (input/content-point (bounds 0 0 1 1) -1 1 0 0))
  (expect-raises condition? (input/content-point (bounds 0 0 1 1) 1 1 +nan.0 0)))
