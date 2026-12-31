# moi for VS Code

**2.24** · Open `shaders/ripple.moi` in a project. Hover over `defshader`, `uniforms` and `sample`, complete vector operations and try an invalid `uv.z` to see the compiler's diagnostic.

**2.23** · In [Proof](https://github.com/moi-meta/moi/blob/v2.24.0/examples/proof.moi), hover over `canvas/screenshot` for cancellation and worker events. Inspect `canvas/texture-budgets!` and `canvas/texture-usage` for per-renderer limits and reservations.

**2.22** · In [Stride](https://github.com/moi-meta/moi/blob/v2.24.0/examples/stride/main.moi), hover over `frame/every` for timing and cancellation. Follow `frame/advance` in the [simulation](https://github.com/moi-meta/moi/blob/v2.24.0/examples/stride/stride/model.moi) for catch-up limits and interpolation.

**2.21** · In [Ink](https://github.com/moi-meta/moi/blob/v2.24.0/examples/ink/main.moi), hover over `input/watch!` for event routing and `input/snapshot!` for the lifetime of a press. Follow the definition of `input/event-kind` to the [core input library](https://github.com/moi-meta/moi/blob/v2.24.0/scheme/moi/input.sls).

**2.20** · In the [reading log](https://github.com/moi-meta/moi/blob/v2.24.0/examples/reading.moi), hover over `share/offer!` to see the explicit fallback choices. Import `moi/notifications` and inspect `notifications/post!` and `notifications/stop!` for callback results, timeouts and cancellation. [Folio](https://github.com/moi-meta/moi/blob/v2.24.0/examples/folio/moi.json) shows the desktop link setting.

**2.19** · Open the [row selector](https://github.com/moi-meta/moi/blob/v2.24.0/examples/list.moi). Inspect `semantic-group` and `live-region`, or hover over `view/live-region` in the [editor example](https://github.com/moi-meta/moi/blob/v2.24.0/examples/editor.moi). Check the [desktop accessibility limits](https://github.com/moi-meta/moi/blob/v2.24.0/docs/ui.md#accessibility).

**2.18** · In the [reading log](https://github.com/moi-meta/moi/blob/v2.24.0/examples/reading.moi), hover over `system/preference` to see which settings can return `'unknown`. Go to Definition opens `moi/system`. Compare `system/capability-status` for a named target with `system/supports?` for the running app. See [individual operations](https://github.com/moi-meta/moi/blob/v2.24.0/docs/capabilities.md#platform-matrix).

**2.17** · In [Characters](https://github.com/moi-meta/moi/blob/v2.24.0/examples/characters/main.moi), hover over `canvas/shape-text` and `canvas/draw-text-path` for line limits, alignment and offsets. Use signature help for optional font and weight arguments. [Cluster positions](https://github.com/moi-meta/moi/blob/v2.24.0/docs/canvas.md#text-along-a-path) use Scheme indices.

**Settings 0.5** · Run `moi deps .` and import `moi-settings/shared-preferences:legacy`. Hover over `legacy/read!` for the worker contract and desktop fallback. Go to Definition opens the pinned source. The build selects the reader automatically on Android. See the [startup example](https://github.com/moi-meta/moi-settings/blob/v0.5.0/examples/import/main.moi).

**2.16** · [Automatic native selection](https://github.com/moi-meta/moi/blob/v2.24.0/docs/plugins.md#automatic-native-selection) follows imports and the build target. Hover and Go to Definition still use the same installed Scheme sources. Run `moi deps .` after updating a pin.

**moi-bluetooth 0.4.0** · Import `moi-bluetooth:bluetooth` in a project with the package installed. Hover over `bluetooth/capabilities` for the supported modes or [`bluetooth/pair!`](https://moi-meta.github.io/moi/v2.24.0/#moi-bluetooth@0.4.0/pair!) for the address, timeout and cancellation rules. Go to Definition opens the installed source. `bluetooth/open-settings!` reports whether the system settings opened. Refresh `bluetooth/paired!` on return.

**2.15** · Import `moi/base64`. Hover `base64/decode` for the padding rules or `base64/update!` for slice arguments. Try the [streaming loop](https://github.com/moi-meta/moi/blob/v2.24.0/tests/fixtures/base64/main.moi) and navigate to `base64/finish!`.

**2.14** · Hover `on-shortcut` in [Folio](https://github.com/moi-meta/moi/blob/v2.24.0/examples/folio/folio/view.moi) and `view/request-focus` in its update function. Check `canvas/target-supports?` and the optional `:shadow-fallback` policy before exporting a view.

**2.13.2** · Hover `view/scroll-view` or `view/slider-preview` for drag sampling. Use `view/on-touch` to keep the full path of a drawing stroke.

**2.13.1** · Try an imported record update such as `(Draft-update draft {.doc (validate text)})`. The editor checks the value and keeps `.doc` available for field navigation. Hover `autofocus` for sheet entry behavior.

**2.13** · Hover `documents/copy!` in [the Sona subtitle importer](https://github.com/moi-meta/moi/blob/v2.24.0/examples/sona/sona/subtitles.moi) for the limit and cancellation callbacks. Compare `http/download` with `http/call-with-response` in the [streaming guide](https://github.com/moi-meta/moi/blob/v2.24.0/docs/async.md#streaming-downloads).

**2.12** · Open the [Sona artwork painter](https://github.com/moi-meta/moi/blob/v2.24.0/examples/sona/sona/art.moi). Hover `clip-rounded` in `canvas/with` or jump to its definition. Compare `canvas/dashed-path` and `canvas/for-each-dash` in the [geometry guide](https://github.com/moi-meta/moi/blob/v2.24.0/docs/canvas.md#shape-clips-and-dashes).

**2.11** · Hover over `wrap` or `max-lines` inside `ui/text`, then compare `canvas/layout-text` and `canvas/draw-text`. [Try a multiline label](https://github.com/moi-meta/moi/blob/v2.24.0/docs/views.md#multiline-text).

**[moi-i18n 0.7.0](https://github.com/moi-meta/moi/blob/main/docs/libraries.md#localized-numeric-input)** · After `moi deps .`, import `moi-i18n:i18n`. Hover `i18n/parse-number` for exact results, grouping and invalid fields. Try Go to Definition on `i18n/ascii-digits` in [Folio](https://github.com/moi-meta/moi/blob/main/examples/folio/folio/model.moi) or use `i18n/localize-digits` for display.

**Package help** · Run `moi deps .` in [Darkroom](https://github.com/moi-meta/moi/tree/main/examples/darkroom). Hover over `imaging/decode-to-fit` for independent source and output limits, or `imaging/copy-regions` for clipping and overlap order. `imaging/region` describes bitmap pixels. `canvas/region` names an area for the live inspector. Projects pinned to 0.2.0 still show `imaging/blur` and `imaging/composite` without the new helpers. Go to Definition opens the pinned `moi-imaging.sls`. Projects on 0.1.0 retain the original ten procedures. Hover over `imaging/decode` or `barcode/read-frame` for pixel and stride limits. For Bluetooth, enable `ble` and import `moi-bluetooth/ble` to see `ble/subscribe!` and its notification format. [See installation commands](https://github.com/moi-meta/moi/blob/main/docs/libraries.md#images-and-barcodes).

**[moi-charts 1.2.0](https://moi-meta.github.io/moi/v2.24.0/#moi-charts@1.2.0)** · Run `moi deps .` to restore completions, hover guides and Go to Definition for the version in `moi.json`. Try `(charts/line-style 2 7 4 -2)` for a phase offset. Explore `charts/hover-animation`, `charts/bar-indicator` and `charts/slice-gap` in [Chart Studio](https://github.com/moi-meta/moi-charts/blob/main/studio/lab/plot.moi) to see timing, color and width options. In [Motion](https://github.com/moi-meta/moi-charts/blob/v1.0.0/gallery/activity/dashboard.moi), hover `charts/heatmap` and `charts/matrix-labels` or follow `charts/prepare` to its implementation. Import `moi-charts/scale` for `scale/live-trace` and `moi-charts/output` for `output/png`, `output/svg` and `output/csv`. Older pins retain their original help.

**2.9** · Hover the [offscreen canvas and typography APIs](https://github.com/moi-meta/moi/blob/v2.24.0/docs/canvas.md#exporting-artwork) to see export limits, face lifetime, ink coordinates and fitted sizes.

**2.8** · Hover over `view/service-command!` or `view/cancel-service-command!` for payload limits, reply events and cancellation. [Try the Android provider](https://github.com/moi-meta/moi/blob/v2.24.0/docs/native-views.md#binary-service-commands).

**2.7** · Hover over `view/on-touch` for contact phases or `view/on-pinch` for local centers and scale. Use `view/input-messages` in custom test loops. [Compare the two modes](https://github.com/moi-meta/moi/blob/v2.24.0/docs/ui.md#multi-touch).

**2.6** · Hover over `theme/font-family` to choose real weight assets, `theme/font-face` to check fallback or `view/slider-mapping` to handle irregular data. [See the type example](https://github.com/moi-meta/moi/blob/v2.24.0/docs/canvas.md#font-families).

**2.5** · Hover over `canvas/arc`, `layout/in-arc?` and `view/local-pointer` to see angle direction, hit widths and touch lifetime. [Try the interactive painter](https://github.com/moi-meta/moi/blob/v2.24.0/docs/canvas.md#strokes-and-inspection).

**2.4** · After editing `moi.json`, run `moi deps .` and restart the language server. Hover, completion and Go to Definition use the exact package version and features selected for the project. The same ZIP can expose different libraries in two workspaces.

In [moi-crypto 0.5.0](https://github.com/moi-meta/moi-crypto/blob/v0.5.0/README.md#file-identity), import `moi-crypto:crypto`. Signature help for `crypto/sha256-update!` shows both the whole-buffer and slice forms. Hover over `crypto/sha256-port` for ownership and I/O behavior. Go to Definition opens the pinned Scheme source.

Try the [network example](https://github.com/moi-meta/moi-network/blob/v0.6.0/example/main.moi) with `moi add moi-network@0.6.0 --features cost,tcp,tls`. Hover over `tls/profile` for certificate formats and cache limits, `tls/perform-with` for deadlines and `tls/peer-chain` for inspection. `tls/resumed?` distinguishes full and resumed handshakes. `tls/forget-sessions!` clears the cache and `tls/dispose!` retires the identity. Use `tcp/resolve` for the address list, `tcp/perform` for family selection and deadlines, `tcp/read!` for EOF, `tcp/write-all!` for local completion and `cost/perform` for platform limits. Go to Definition opens the selected module. If you also need the Android Wi-Fi lease, select `--features cost,multicast,tcp,tls` and import `moi-network/multicast`. Run `moi info moi-network` for all available features. Project help follows the features selected in `moi.json`.

Explore the [API reference](https://moi-meta.github.io/moi/v2.24.0/) before installing packages. Hover over a binding to inspect its arguments, defaults, result, failure modes and examples where documented. The **API reference** link opens the matching release for a registered dependency. Run `moi deps .` after changing pins and restart the language server.

Hover over an SDK import such as `moi/ui` to check whether the library is stable or experimental. Hover over `ui/text` for its signature, example and declaring interface. Retired imports and declarations produce diagnostics pointing to replacements. Package and local declarations keep their own help. See the [stability guide](https://github.com/moi-meta/moi/blob/v2.24.0/docs/api-stability.md).

Open the project root as a single workspace folder. With the installed moi launcher, the server follows the exact SDK in [`.moi-version`](https://github.com/moi-meta/moi/blob/v2.24.0/docs/projects.md#pin-a-project-to-an-sdk). Use `2.20.0` for package features. Projects using older releases can keep their existing SDK pin. Run `moi docs` in that directory to confirm which SDK is active. Reload the window after changing the pin.

With 2.4, run `moi deps .` to restore [package-defined forms](https://github.com/moi-meta/moi/blob/v2.24.0/docs/extensions.md). Hover over `forms/validate-fields` for an example, complete `receive` inside `channels/select` or jump from a received value to its binding. Format Document and diagnostics use the pinned rules without running package macros.

For [CSV, dates and PDF](https://github.com/moi-meta/moi/blob/v2.24.0/docs/reports.md), open Tally after `moi deps .`. Hover over `csv/write-safe-row!`, inspect the cancellation argument of `pdf/write-report` or navigate to `dt/format-date` in the pinned source.

Use **Rename Symbol** on a local parameter or private definition. In a file with `(import)`, place the cursor on `ui/text` and choose **Import moi/ui** in Code Actions. A missing registry package gets a suggested command for review. The editor never installs it. Run `moi api search --filter ui/text` to see the same documentation offline.

Open **Code Actions** in a `defview` or `defmemo` and choose **Inspect live animations**. [Select a track in the REPL](https://github.com/moi-meta/moi/blob/v2.24.0/docs/motion.md#tune-a-running-animation), then use Code Actions to pause, step, resume, replay or reset it.

Run `moi dev` and open **Code Actions** in a `defevent`. Choose **Record model history** for 60 snapshots of all fields. Step back to see the earlier view, then resume from the latest state or branch from the selected ID. For private data, [start with field exclusions](https://github.com/moi-meta/moi/blob/v2.24.0/docs/development.md#what-gets-recorded) in the terminal.

Hover over `screen/mount-at`, `screen/render-at!`, `screen/focused?`, `screen/role` or `screen/accessible-name` in a test importing `moi/test/screen`. Each entry describes its arguments, result and a usage example.

Install the [moi SDK](https://github.com/moi-meta/moi#installation) and download [moi-language-0.73.0.vsix](https://github.com/moi-meta/moi/releases/download/v2.24.0/moi-language-0.73.0.vsix) from SDK 2.24.0. Choose **Extensions → Install from VSIX…** or run `code --install-extension moi-language-0.73.0.vsix`. Open a trusted project with a `.moi` file.

Import `moi/async` and hover over `async/flush` to see how to wait for a pending write during shutdown. The same language server recognizes moi-mpv 3.1.1.

Run `moi dev` with the same SDK as the editor. Change a function without saving, then open **Code Actions** inside its definition. Choose **moi: Try … in running app** for your target or **moi: Undo last live edit** to restore the previous behavior. [Try a reducer in the starter app](https://github.com/moi-meta/moi/blob/v2.24.0/docs/development.md#try-one-function).

Hover over `ui/column` or `ui/spacer` for automatic keys. Hover over `key` inside `ui/each` to see when item IDs are required. See [UI identity](https://github.com/moi-meta/moi/blob/v2.24.0/docs/views.md#keep-identity-stable).

Hover over `async/flush` to check write ordering, `async/watch` for queue pressure and `view/field` for rejected edits. Sona’s exported helpers include hover documentation.

Write named tests with (open moi/test) and import moi/test/screen for headless views. Hover over expect for both forms, or jump from a row argument to its declaration in test-each. See the [testing guide](https://github.com/moi-meta/moi/blob/v2.24.0/docs/testing.md#testing-an-app).

Use `on`, `when` and `=>` in event handlers. Hover over each marker for help, then use Go to Definition on a payload name in a guard or result. See the [event and matching guide](https://github.com/moi-meta/moi/blob/v2.24.0/docs/language.md#match-a-value).

Run `moi deps` in the project folder before navigating into a package. Hover over a procedure for its arguments and examples. Ctrl+click a module path in `import` to open its library.

The extension starts `moi lsp`. Use **Go to Definition**, **Find All References**, **Format Document** and **moi: Show Macro Expansion**. Type `.` after a model value or `/` after an import prefix for completion.

To target a checkout, set the user setting `moi.server.path` to an absolute path to `moi.cmd` on Windows or `moi` on Linux and macOS and provide `MOI_SDK` in the editor environment. Reload the window after changing the setting. The extension runs in trusted workspaces.

[Editor guide](https://github.com/moi-meta/moi/blob/main/docs/editors.md) · [MIT license](https://github.com/moi-meta/moi/blob/main/LICENSE)
