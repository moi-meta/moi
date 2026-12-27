# Darkroom

Compare seven edits of the same sunset with [moi-imaging 0.3.0](https://github.com/moi-meta/moi-imaging/blob/v0.3.0/README.md). The generated [1920 × 1280 PNG](assets/sunset.png) exceeds the full-size canvas pixel budget. Darkroom uses `decode-to-fit` to make a 384 × 256 bitmap once, without photo library access or camera permission.

From the SDK checkout, run `moi deps examples/darkroom` and `moi run examples/darkroom --target windows`. Change the target to `linux` or `macos` on those hosts, or use `moi run examples/darkroom --serial DEVICE_ID` on Android.

Use **Previous** and **Next** to change the preset. **Show original** temporarily displays the source. **Show edit** returns to the selected preset.

[The preview code](main.moi) builds the small variants once. The painter only draws the selected bitmap. For a full-resolution editor, bound decoding, resize a preview and compute the final result separately. See the [allocation measurements](../../docs/testing.md#image-adjustments).

**Triptych** copies two 128-pixel strips into the original with `copy-regions`. Compare cool tones on the left with the unchanged center and higher contrast on the right. **Double exposure** uses `composite` to blend two layers.

Run `moi test examples/darkroom` to check navigation and comparison. The [package tests](https://github.com/moi-meta/moi-imaging/blob/v0.3.0/tests/probe/main.moi) check the pixel arithmetic. The [release benchmark](../../docs/testing.md#photo-import-and-exact-regions) uses this PNG.
