# Characters

Type or paste text to compare graphemes with Unicode code points. The opening example includes an e with a combining accent and a hand with a skin tone. Each pair forms a single grapheme. The preview lists up to 20 code points.

In 0.2.0, try `سلام 42 fi` in the curved preview. [The painter](main.moi) fits a single line to the available width, shapes it once and reuses it during motion. It skips multiline input and strings over 2,048 characters. The field and code point readout stay available. See [positioned text](../../docs/canvas.md#text-along-a-path).

```powershell
.\moi.cmd test examples/characters
.\moi.cmd run examples/characters --target windows
.\moi.cmd build examples/characters --target arm64-v8a --release
```

The [model](characters/model.moi) uses [`extend-effects`](../../docs/runtime.md#composing-updates) to keep the edit timer and cancel the previous worker in one update. After 180 ms without edits, [`perform-when`](../../docs/async.md#conditional-work) starts the count. Clearing the field cancels both the timer and the work.

The [view](main.moi) keeps the last result mounted during [`view/slide`](../../docs/motion.md#sliding-a-panel). A long sequence scrolls with [`view/marquee`](../../docs/motion.md#scrolling-a-title). Reduced motion holds it at the start. The label keeps the full preview for assistive technology. Everything runs locally without a media or network library.
