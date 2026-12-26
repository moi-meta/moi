# Darkroom

Compare the same sunset with six adjustments from [moi-imaging 0.2.0](https://github.com/moi-meta/moi-imaging/blob/v0.2.0/README.md). The example generates its own 192 × 128 bitmap. It needs no photo library access, camera permission or downloaded sample image.

From the SDK checkout, run `moi deps examples/darkroom` and `moi run examples/darkroom --target windows`. Change the target to `linux` or `macos` on those hosts, or use `moi run examples/darkroom --serial DEVICE_ID` on Android.

Use **Previous** and **Next** to change the preset. **Show original** temporarily displays the source. **Show edit** returns to the selected preset.

[The preview code](main.moi) builds the small variants once. The painter only draws the selected bitmap. For a full-resolution editor, bound decoding, resize a preview and compute the final result separately. See the [allocation measurements](../../docs/testing.md#image-adjustments).

Run `moi test examples/darkroom` to check navigation and comparison. The [package tests](https://github.com/moi-meta/moi-imaging/blob/v0.2.0/tests/probe/main.moi) check the pixel arithmetic in release builds.
