# Upgrade moi

## Moving to 2.24

Existing canvas shaders and pipeline manifests continue to work. The SDK now treats `.moi` files in `shaders/` and `shaders/pipelines/` as [GPU programs](shaders.md). Move unrelated files outside these directories. Choose unique names for generated and handwritten programs. Use VS Code or Zed 0.73.0 for shader help. Canvas effects need no package. Explicit compute jobs require the separate desktop package `moi-gpu` 0.3.0.

## Moving to 2.23

The new [desktop GPU package](libraries.md#desktop-gpu-layers) requires 2.23.0. Test existing native renderers on the new SDK before porting them. Keep one owner for input and frame updates during the transition. [moi-sound 0.5.0](libraries.md#short-sound-effects) can be upgraded independently. Existing WAV calls keep the 32-voice limit and reject new starts when full.

For Android, [Café Bazaar Billing 0.5.0](https://github.com/moi-meta/moi-cafebazaar-billing/blob/v0.5.0/README.md) and [Myket Billing 0.6.0](https://github.com/moi-meta/moi-myket-billing/blob/v0.6.0/README.md) add `purchase-for` for orders issued by your server. Both work from SDK 2.3.0. Keep each store in its own flavor. Existing purchase and restore commands remain available.

Keep the current project settings and package pins to retain existing behavior. The [texture pools](canvas.md#shared-layout-and-retained-images) still default to 8 MiB each. Existing image shaders continue to use top-level files. Reserve `shaders/pipelines.json` for the [new pipeline manifest](canvas.md#pipeline-shaders-for-packages).

Packages using the [GPU layer functions](plugins.md#gpu-layers) need a minimum SDK of 2.23.0. Keep native ABI 2 and leave renderer selection to the app. Existing frame fields remain available. Read the nested `canvas` and `package` records for [additional counters](profile.md#in-app-measurements). Use a dedicated async key for each [screenshot](canvas.md#capturing-the-completed-canvas).

## Moving to 2.22

Import [`moi/frame`](frames.md) to request a frame or subscribe to presentation updates. Existing timers and custom messages keep their behavior. If you already dispatch a custom `frame` message, give it a distinct name before subscribing. Remove the old simulation timer when switching to frames to avoid advancing twice.

Keep the remainder from `frame/advance` in your model. [Stride](../examples/stride/) demonstrates interpolation, bounded catch-up and input handling. Rebuild with the SDK to use the higher-resolution SDL clock. Existing package pins and plugin ABI 2 remain compatible.

## Moving to 2.21

Existing applications keep their input routing. Import [`moi/input`](input.md) and rebuild the native host to watch a window. Start in `observe` mode for a UI app. When replacing a canvas plugin, remove its key and mouse interception as you enable `consume`. A native plugin can still intercept primary events first.

Read each snapshot once per update. Keep a press until your next simulation step and cancel pending actions on focus loss, suspension or overflow. [Ink](../examples/ink/main.moi) shows capture and cleanup during a drag. Existing package pins and plugin ABI 2 remain compatible.

## Moving to 2.20

Rebuild your app with the new runtime. Existing imports, procedure arities, package locks and native plugin ABI 2 remain valid.

- If you decide whether to send an alert from `notifications/status`, switch to `notifications/query!` for a fresh result. The cached answer can start at `unknown`. `show!` and `cancel!` report admission. Use `post!` and `withdraw!` to get the [service response](integration.md#local-notifications). Handle an immediate rejection and a three-second timeout. `stop!` cancels a ticket, while `withdraw!` removes a notification by ID.
- Windows may deliver `(share selected)`. Never wait for a dismissal or count a selection as delivery. Keep `share/text!` for sheet-only actions. Use [`share/offer!`](integration.md#sharing-text) when the label also tells the user about a fallback.
- Setting `linkScheme` alone keeps the existing Android behavior. To handle links on desktop, enable `desktopLinks` and follow the [installation steps](navigation.md#platform-delivery). [Folio](../examples/folio/) demonstrates both paths.
- On Linux, preference values can arrive after startup. Enable [system watching](system.md) to react to updates while preserving any explicit app overrides.

## Moving to 2.19

Linux and macOS now return `'experimental` for `accessibility-hierarchy`, `accessibility-text-edit`, `accessibility-text-selection`, `accessibility-scroll` and `accessibility-live-regions`. The corresponding `system/supports?` calls return true. A bridge can be linked even when the accessibility bus or a reader is absent. Existing public signatures and plugin ABI 2 are unchanged.

Use stable keys for dynamic rows. An automation client should descend through [groups and scroll panes](ui.md#accessibility) and reacquire a retired row or a control restored after a modal. Remove any application workaround that announces the same status twice. The SDK picks up the new Linux text source automatically. Custom builds should reconfigure from `platforms`.

## Moving to 2.18

Existing preference getters keep their fallback values. Use [`system/preference`](system.md#reading-a-setting-without-a-fallback) when an explicit off setting should override an app default but a missing reading should leave it alone. Compare with `'unknown` explicitly. The watcher also reports a change between an unknown and an observed setting.

The [capability list](capabilities.md#platform-matrix) grows by eleven entries. Match symbols instead of positions or a fixed length. Existing broad queries keep their meaning. For example, check `'accessibility-text-selection` for selection through assistive technology. Ordinary keyboard selection is independent.

Reconfigure custom CMake builds that name private host files. The [new adapter layout](../platforms/README.md#finding-a-backend) preserves public plugin ABI 2 and requires no package manifest changes. The CLI handles this automatically.

## Moving to 2.17

Existing labels, paragraphs and text fields keep their signatures. For curved lettering use [`canvas/shape-text` and `canvas/draw-text-path`](canvas.md#text-along-a-path) with SDK 2.17.0 or later. Shape inside the export callback when the target scale differs from the screen. VS Code and Zed 0.66.0 include the updated guides.

## Moving to 2.16

Existing app manifests and pins need no changes. Authors can add [exact native imports and Scheme-only targets](plugins.md#automatic-native-selection) to a new package version with a minimum SDK of 2.16.0. Use the same imports in VS Code and Zed. The project SDK selects the native implementation during the build.

## Moving to 2.15

Existing applications, package manifests and lock files need no migration. Import [`moi/base64`](async.md#base64) for padded standard or URL-safe data. If a protocol uses unpadded tokens or folded lines, review its format before replacing a decoder. Both editors 0.64.0 use the SDK for the new signatures and examples.

For Android libraries, keep manifest components and consumer rules in the AAR. The [integration test](testing.md#android-library-integration) demonstrates the existing initializer and resource paths with shrinking enabled. No new manifest keys or permissions are required.

## Moving to 2.14

Existing applications and package pins can stay as they are. Add [primary-window shortcuts](ui.md#keyboard-commands-and-focus) where a plugin previously forwarded chords such as Ctrl+K. Remove the matching native interception when adopting a binding. Native handlers still run first. Keep native handling for raw key-up events and specialized repeat behavior.

Use `view/request-focus` in the same update that opens a sheet or selects a tab. No timer or remount is needed. The three-argument `canvas/render-to-bitmap` stays strict. Choose [the shadow fallback](canvas.md#snapshot-capabilities) explicitly for theme captures. VS Code and Zed 0.63.0 use the 2.14 SDK for these signatures and examples.

## Moving to 2.13

For 2.13.2, rebuild Android apps with the new SDK. Remove workarounds
that disable `SDL_POLL_SENTINEL` or force `SDL_TOUCH_MOUSE_EVENTS=0`.
Keep the poll guard enabled. Native plugins should use SDL finger events
for touch and mouse events for physical mice. Existing Scheme callbacks
and package pins work unchanged. See [drag sampling](ui.md#drag-sampling).

Patch 2.13.1 keeps the 2.13.0 API and package contracts. Update the project
pin and restart the editor server to pick up record diagnostics. Remove
delayed remounts used solely to focus an entering sheet. Test any custom
crop workaround against [aligned rectangular clips](testing.md#aligned-crops-and-sheet-entry)
before removing it.

Existing HTTP requests and document reads keep their limits and return values.
Use [streaming downloads](async.md#streaming-downloads) and
[document copies](documents.md#streaming-files) for larger data.
Streaming operations require a byte budget for downloads and copies and
raise on failure. Check `failed` and `timeout` on worker effects. Provider
writes can be partial. Packages using the new exports need moi 2.13.0.

## Moving to 2.12

Existing rectangular scissors and solid paths keep their call shapes.
Use [shape clips](canvas.md#shape-clips-and-dashes) to replace fixed-size
image masks. Remove an old mask from assets after checking every use.
Keep `clip` for an axis-aligned canvas rectangle. Use `clip-rounded` with
radius zero for a rectangle that follows the current transform.
Set the SDK minimum to 2.12.0 in packages using these APIs.

Install `moi add moi-charts@1.2.0` or run `moi update moi-charts@1.2.0`
for the [shared dash geometry](https://moi-meta.github.io/moi/v2.12.0/#moi-charts@1.2.0/line-style).
`(charts/line-style 2 7 4 -2)` starts two units before the next dash.
The same cuts appear in SVG and PNG. Existing one- and three-argument
calls work unchanged. Projects on SDK 2.7–2.11 can keep moi-charts 1.1.0.

## Moving to 2.11

Existing labels keep their single-line layout. Add `(wrap :word)` to
[read-only text](views.md#multiline-text) and remove fixed heights where
the parent should grow. Replace character-count estimates in painters with
[measured paragraphs](canvas.md#measured-paragraphs). Libraries that call
these APIs require SDK 2.11.0 or later.

## Moving to 2.10

Existing applications need no changes. Plugins can implement [desktop services](native-views.md#desktop-providers) with the same application commands as Android. Set the plugin SDK minimum to 2.10.0 when adding desktop services or Bluetooth frameworks. Check readiness through provider events. `view/native-views?` still reports whether visual embedding is available.

## Moving to 2.9

Existing applications can rebuild without manifest changes. Use [offscreen export](canvas.md#exporting-artwork) to share drawing code between previews and saved images. [Runtime typography](canvas.md#runtime-typography) adds scoped fonts, ink bounds and size fitting. Keep the 2.8 service and permission declarations unchanged.

## Moving to 2.8

Existing providers can keep their settings and notifications. Use [service commands](native-views.md#binary-service-commands) for independent requests, bytevectors, cancellation and terminal replies. Declare a native SDK minimum of 2.8.0 for packages that use commands or [scoped Android permissions](libraries.md#scoped-permissions). Review permission flags in each flavor. ABI 2 and the public 2.7 signatures remain available.

## Moving to 2.7

Rebuild with the SDK to use [multi-touch](ui.md#multi-touch). No project setting, permission or plugin is needed. Ordinary controls still take one primary touch. Use `view/on-pinch` on a plot or image to keep single-finger controls, or `view/on-touch` for independent strokes. Custom hosts dispatching contact events should iterate `view/input-messages` so a single interruption can cancel multiple strokes. The standard view runners already do this.

The 2.7.0 SDK archive contains the previous chart catalog. Install [moi-charts 1.1.0](https://moi-meta.github.io/moi/v2.7.0/#moi-charts@1.1.0/chart) from the public catalog to compose charts from series, axes and interaction options. Substitute `update` for `add` to upgrade an existing dependency.

```sh
moi add moi-charts@1.1.0 --registry https://moi-meta.github.io/moi-registry/registry-sdk2.json
```

In 1.1.0, pie and doughnut slices meet by default. A bar brightens without an inset line. Set `(charts/bar-indicator 2 #x4228a8)` to draw one. The highlight takes 160 ms and reverses from its current value. Set `(charts/hover-animation 0)` to snap or `(charts/hover-highlight 0)` to disable the color change. For slices, control spacing, radius and outline separately with `slice-gap`, `slice-expand` and `slice-outline`. Each accepts zero to disable it. Reduced motion skips the transition.

Try these options in [Chart Studio](https://github.com/moi-meta/moi-charts/tree/main/studio). Choose **Bar** or **Pie**, scroll the **Style** inspector to **Hover & selection**, then open **Code** to copy the corresponding declarations.

[Motion](https://github.com/moi-meta/moi-charts/tree/v1.0.0/gallery) has nine interactive **Insights** reports. Try **Guide** in Balance to inspect a heatmap cell, then compare the running total in the waterfall. Use **Run details** to inspect two linked timelines. Earlier SDKs can keep their existing chart pins.

**Upgrading a 0.x project** · Existing chart, painter, gauge and timeline calls work in 1.0. Keep series names and source indices stable. Use calendar scales for whole Unix seconds in UTC and time scales for elapsed durations. Add `charts/prepare` for repeated inspection or export. Use `moi-charts/output` for PNG, SVG or original CSV observations. Push live samples from one owner and publish immutable readings to your model. See [the stable API and migration notes](https://github.com/moi-meta/moi-charts/blob/v1.0.0/README.md#using-1x).

## Moving to 2.6

All 2.5 call shapes and native plugin ABI 2 remain available. A font path still selects one file. Use [font families](canvas.md#font-families) to select several weights. Glyph metrics now follow whole raster pixels on all hosts. At fractional scale or type sizes, review tight line breaks and screenshot baselines. Only ordinary translated text snaps to the physical pixel grid. Rotation and zoom preserve their transforms.

Custom sliders can use [pointer mapping](canvas.md#mapping-irregular-stops) to navigate nonuniform data. Existing sliders keep their linear track.

The SDK 2.6.0 archive includes the earlier 0.3.0 chart catalog entry. For [time series and linked inspection](https://moi-meta.github.io/moi/v2.6.0/#moi-charts@0.4.0/timeline), install the separately released package with the public catalog. Use `update` in place of `add` for a project that already depends on moi-charts.

```sh
moi add moi-charts@0.4.0 --registry https://moi-meta.github.io/moi-registry/registry-sdk2.json
```

## Moving to 2.5

SDK 2.5.0 keeps the 2.4 call shapes and native plugin ABI 2. Review [canvas strokes and inspection](canvas.md#strokes-and-inspection) when replacing segment loops. Review screenshot changes around filled polygon boundaries before updating baselines. Unprefixed Scheme imports that also define names such as `line` can use `prefix` or `except`. Normal slash imports already separate them. Update the SDK, both editor clients and any project version pin together.

## Moving to 2.4

Existing projects can keep their pins. SDK 2.4.0 adds [opt-in package features](libraries.md#package-features) and retains the 2.3 Scheme API and plugin ABI 2. Update `.moi-version` if your project pins an SDK.

For Android Wi-Fi multicast, replace the standalone `moi-multicast` dependency with the `multicast` feature of `moi-network`. If both packages are installed, run the following in the project directory.

```sh
moi update moi-network@0.2.0 --features multicast
moi remove moi-multicast
moi deps .
```

If you only had `moi-multicast`, use `moi add` for the first command. Pass `--flavor NAME` for flavor-owned pins. Change the import to `moi-network/multicast`. The existing `multicast/listen` calls and event names stay the same.

```scheme
(import
  moi-network/multicast
  moi/ui)

(defview lobby [searching?]
  (multicast/listen :lan searching? (ui/text "Local devices")))
```

The service holds a Wi-Fi multicast lock while active and releases it on pause or removal. It returns the owner unchanged on desktop. Join multicast groups with `udp/join!` separately. Apps using ordinary UDP or directed broadcasts can omit the feature and both additional Android Wi-Fi permissions.

## Moving to 2.3

moi 2.3.0 preserves the 2.x application call shapes and native plugin ABI 2. The new two-argument `view/at` accepts a rectangle. Existing five-argument calls still work. Keep keyed `canvas/backdrop` callbacks free of effects on every renderer, since ordinary render targets now reuse them too. A pointer leaving a button cancels activation even near its edge.

Use [keyed services](native-views.md#services-without-a-view) for providers without visual content. Existing view and dock providers continue to work. A service requires a package that explicitly implements MoiService. Check the [replay guide](testing.md#replaying-input) and [frame measurements](profile.md#in-app-measurements) before comparing rendering changes.

For a pinned project, install 2.3.0 and set `.moi-version` to `2.3.0`. Keep your current package pins or adopt [the new packages](libraries.md#optional-packages-for-23) separately. Update moi-mpv and moi-playback together. Existing Adivery banners work without adding a rewarded placement.

## Moving to 2.2

The last 2.2 patch is 2.2.1. Projects using 2.0 or 2.1 can keep their package versions, lock files and editor clients. The [2.2 API contract](api-stability.md) preserves the 2.0 call shapes and native plugin ABI 2.

The [installation commands](../README.md#installation) ask before changing future sessions. Reinstalling keeps any existing shell hooks. To undo a previous Unix installer's PATH change, remove only its `# moi SDK launcher` marker and the following line that sources `.moi/env` or `.moi/env.fish` from each affected startup file. On Windows, remove only the moi launcher directory from the user PATH.

- Try [panel motion](motion.md#sliding-a-panel), [lazy rows and grids](ui.md#scrolling-and-virtualized-lists), [screenshot tests](testing.md#screenshot-tests) and the [live timeline](development.md#trace-a-rebuild) independently.
- Archive each release’s [private source map](distribution.md#diagnosing-failures) with its symbols. Existing apps gain location IDs after recompilation with 2.2.

## Moving to 2.1

For Nix or Guix, follow the [Linux development shell guide](linux.md#nix-and-guix). Start with a separate toolchain directory when changing package stores. Existing projects on other platforms need no source changes.

## Moving to 2.0

Projects on beta.1 or RC1 can keep their [24 package versions](#package-migration-table). For a 1.x application, keep the 1.1 SDK and its package pins together until you can migrate the whole project.

For an SDK source checkout that still has CMake output from the retired top-level native directory, review `moi clean --dry-run` and clean the affected desktop target with `moi clean --target windows` (substitute `linux` or `macos` as appropriate) before rebuilding. See [cleanup scope](projects.md#clean-build-outputs). Fresh installs need no cleanup.

1. Save your sources, package pins and Android locks. If Charts or Markdown shares a graph with other packages, remove those preview pins using `moi remove NAME` with the old SDK first. Batch updates skip previews and reject mixed SDK ranges. Pin any projects staying on 1.1.0 before running the [installer](../README.md#installation). Clear any prerelease override in `MOI_VERSION`.
2. If you have a global `MOI_REGISTRY` override, unset it for this project or [select the SDK 2 catalog](libraries.md#sdk-ranges). Run `upgrade --dry-run --project . --target windows` with the installed 2.3 executable, for example `& "$HOME/.moi/sdk/moi/2.3.0/moi.cmd" upgrade --dry-run --project . --target windows` in PowerShell. On Unix use the corresponding `moi` launcher and target. Review the indirect pins for Playback and Spectrum.
3. Put `2.3.0` in [`.moi-version`](projects.md#pin-a-project-to-an-sdk), confirm with `moi docs` and apply the source changes below. Use `moi update` for shared packages and `moi update --flavor NAME --target arm64-v8a` for each Android flavor. Restore removed previews with `moi add moi-charts@0.1.0-preview.5` or `moi add moi-markdown@0.1.0-preview.6`, preserving flavor and `--dev` flags. For a single existing preview pin use `moi update NAME@VERSION`.
4. Review the pins, run `moi deps .`, restart the editor server, then run `moi check .` and `moi test .`. Repeat restore with `--offline` for each target. Review Android lock changes before shipping. To roll back, restore the saved files and prior SDK pin together.

| Old spelling or behavior | Migration |
| --- | --- |
| `define-model`, `moi/model` | Use `(defstruct Counter {.count 0})` and `(Counter-new {})`. In [Chez](syntax.md#reducers-in-chez-scheme) import `defstruct` and use bracketed defaults. Replace higher-order constructor references with a thunk such as `(lambda () (counter-new))`. Rename any field called `new`. |
| `event-case` | Use `defevent` for a reducer or `match` for an expression. Keep a final fallback. |
| `moi/container` | Use `moi/view` for hosting and `moi/ui` for declarative controls. |
| `moi/container/tree` or `moi/ui/tree` | Use `moi/view/tree`. |
| `moi/playback` | Declare playback and metadata dependencies separately and choose a provider. See [Sona’s manifest](../examples/sona/moi.json) for the mpv provider. |
| `run-app` | Use `moi/run` or `view/run`. Handle taps in the reducer. Return a changed model on each timer event that should repaint. A draw return value no longer schedules a frame. |
| Headerless Scheme program | Write an explicit `(import (chezscheme) (moi) ...)`. The raw Scheme and live-reload paths remain available. |
| Historical converters and scripts | Run source conversions with [1.1.0](https://github.com/moi-meta/moi/blob/v1.1.0/docs/language.md#migrate-a-scheme-app) first. Use `moi.cmd` or `./moi`, with options such as `--target` and `--host-only`. |
| Package authoring | Use [registry schema 2](libraries.md#sdk-ranges) and [editor schema 2](extensions.md). A prerelease minimum admits that exact candidate. Name other tested candidates explicitly. Native plugin ABI 2 and service revisions are unchanged. |

## Upgrading to stable 1.1.0

The following instructions apply to projects staying on the 1.x line. Set `MOI_VERSION` to `1.1.0` for the installer and pin the project.

The application language and native plugin ABI are unchanged. The new [public reference](https://moi-meta.github.io/moi/v1.1.0/) includes every registered release. Package pins for moi 1.0.x end before 1.1.0. Update shared dependencies first, then each flavor. Use the [1.0.1 instructions](https://github.com/moi-meta/moi/blob/v1.0.1/docs/sdk-upgrades.md) for Back navigation and the [0.85 migration](#move-a-working-checkout) for older applications.

## Upgrade a project

1. Save a working revision including `.moi-version`, `moi.json` and `moi-lock/`. Keep the old SDK installed. When upgrading an installed app, back up representative data and keep the signing key.
If your app uses Charts or Markdown previews, remove those pins with the previous SDK before switching. Re-add the exact new preview versions after updating the stable dependencies. For local archives or direct URLs, replace the pin using the corresponding author release.

2. Run the [stable installer](../README.md#installation) with `MOI_VERSION` unset. A stable install updates the default launcher for **unpinned projects**. Pin any project that needs to keep its old SDK before you install. For an exact install after a newer version ships, set `MOI_VERSION` to `1.1.0` just for the installer.
3. Preview the change from the installed 1.1.0 SDK, even when the project still selects an older one. Substitute your `MOI_SDK` root if customized.

**Windows PowerShell**

```powershell
& "$HOME/.moi/sdk/moi/1.1.0/moi.cmd" upgrade --dry-run --project . --target windows
```

**Linux x64 and macOS preview**

```sh
"$HOME/.moi/sdk/moi/1.1.0/moi" upgrade --dry-run --project . --target linux
```

Use `--target macos` on a Mac. Preview shared dependencies before updating store flavors. Review the [package migration table](#package-migration-table). The dry run leaves project files untouched.

4. Put the single line `1.1.0` in [`.moi-version`](projects.md#pin-a-project-to-an-sdk) next to `moi.json`. Run `moi docs` at the project root and check the version. Restart the [editor language server](editors.md#use-the-project-sdk).
5. Run `moi update` from the app root. For each Android flavor, preview with `moi upgrade --dry-run --project . --flavor NAME --target arm64-v8a`, then run `moi update --flavor NAME --target arm64-v8a`. Restore any preview dependencies using the exact versions in the SDK 1.1 column. Check the diff and verify each shipping target. For example, on Windows run

```sh
moi deps . --target windows
moi check . --target windows
moi test .
moi deps . --target windows --offline
moi build . --target windows --release
```

Test the new build over a previous installation with real data. The [production suite](testing.md#production-validation) shows how to verify Windows archive replacement and signed Android updates.

To roll back development, restore the original sources, package pins and locks together. Explicitly pin the previous SDK if the project used to rely on the default. Restart the language server, confirm `moi docs` and rerun the previous tests. Changing the SDK pin cannot downgrade an installed app or undo a database migration.

## Try RC2

To reproduce the second candidate, use the [archived RC2 instructions](https://github.com/moi-meta/moi/blob/v1.0.0-rc.2/docs/sdk-upgrades.md#try-rc2). An explicit prerelease install preserves an existing launcher.

## Try RC1

To reproduce the first candidate, use the [archived RC1 instructions](https://github.com/moi-meta/moi/blob/v1.0.0-rc.1/docs/sdk-upgrades.md#try-rc1). Restore the matching project pin and restart the language server.

## Move a working checkout

1. Save your sources, `.moi-version`, `moi.json`, any local packages and `moi-lock/` in version control. Run your tests on the original SDK. Keep it installed. Use a separate working branch for the upgrade.
2. Use the [installer](../README.md#installation) with `MOI_VERSION=0.85.0` for this intermediate step. From the new SDK, run `moi upgrade --dry-run --project PATH --target windows` and repeat for each target. For Android add `--flavor NAME` for each store. Check both `arm64-v8a` and `x86_64`. A preview can fill the download cache. It leaves the project untouched.
3. Apply the source changes below. Set the project pin to `0.85.0`. Run the following in the project directory. Substitute your target and repeat `moi update --flavor NAME --target arm64-v8a` for each applicable flavor after updating the shared pins.

```sh
moi update --target windows
moi deps . --target windows
moi check . --target windows
moi test .
moi deps . --target windows --offline
```

4. Review the [dependency diff](libraries.md#upgrade-a-pinned-project). Bulk update selects compatible stable packages. Upgrade previews explicitly, for example `moi update moi-charts@0.1.0-preview.3`. Revisit direct URL and local pins separately. Preserve test-only dependencies and check both shared and release-only flavor settings. Never widen the SDK bounds inside a published package.
5. Check optimized builds on every shipping target. For Android, review changes to Maven artifacts and checksums before committing regenerated locks. [Normal builds require the reviewed locks](libraries.md). Close development hosts and restart both the app and language server after a native dependency change.
6. If any step fails, restore the original sources, pins and locks together. Switch to the old SDK and run `moi deps . --offline` followed by the original tests. A missing cached archive needs a connected restore of that exact version.

## Earlier SDKs

- **0.83 and 0.84** already use the current application grammar. The library classifications add guidance. Existing projects can keep compatible 0.x packages on 0.85.0. Select new package versions before switching to 1.0.0.
- **0.73 through 0.82** use the [1.1.0 source converter](https://github.com/moi-meta/moi/blob/v1.1.0/docs/language.md#upgrading-from-082) on a separate copy before installing 2.0.
- **0.61 through 0.72** also require the [ABI 2 upgrade](libraries.md#upgrading-native-plugins). Use explicit package updates for versions absent from the bundled catalog. Keep existing application versions and signing identities separate from SDK changes.
- For older projects, work through the intervening [release notes](../CHANGELOG.md). Use the matching migration command for each earlier grammar. Replace retired package names and the old testing packages before importing `(open moi/test)` and `moi/test/screen`. Automated direct migration from every historical release is outside the tested path.

## Package migration table

The [catalog](../registry/registry-v2.json) keeps all 105 earlier pins. All 24 current pins admit beta.1, RC1 and stable 2.x. When upgrading from beta.1 or RC1, change the SDK pin and run `moi deps . --offline` to check the cached archives. The package pins stay the same. Other prereleases need a separate opt-in. Preview packages require an exact version.

| Package | SDK 1.1 | SDK 2.0 RC1 | Targets | Exact requirement |
| --- | --- | --- | --- | --- |
| [moi-adivery](https://moi-meta.github.io/moi/v2.0.0/#moi-adivery@0.5.0) | 0.4.0 | 0.5.0 | Android | — |
| [moi-channels](https://moi-meta.github.io/moi/v2.0.0/#moi-channels@0.4.0) | 0.3.0 | 0.4.0 | All six | — |
| [moi-charts](https://moi-meta.github.io/moi/v2.0.0/#moi-charts@0.1.0-preview.5) | 0.1.0-preview.4 | 0.1.0-preview.5 | Windows and Android | — |
| [moi-crypto](https://moi-meta.github.io/moi/v2.0.0/#moi-crypto@0.4.0) | 0.3.0 | 0.4.0 | All six | — |
| [moi-csv](https://moi-meta.github.io/moi/v2.0.0/#moi-csv@0.4.0) | 0.3.0 | 0.4.0 | All six | — |
| [moi-datetime](https://moi-meta.github.io/moi/v2.0.0/#moi-datetime@0.4.0) | 0.3.0 | 0.4.0 | All six | — |
| [moi-forms](https://moi-meta.github.io/moi/v2.0.0/#moi-forms@0.6.0) | 0.5.0 | 0.6.0 | All six | — |
| [moi-google-ads](https://moi-meta.github.io/moi/v2.0.0/#moi-google-ads@0.4.0) | 0.3.0 | 0.4.0 | Android | — |
| [moi-google-billing](https://moi-meta.github.io/moi/v2.0.0/#moi-google-billing@0.4.0) | 0.3.0 | 0.4.0 | Android | — |
| [moi-i18n](https://moi-meta.github.io/moi/v2.0.0/#moi-i18n@0.6.0) | 0.5.0 | 0.6.0 | All six | — |
| [moi-icons](https://moi-meta.github.io/moi/v2.0.0/#moi-icons@0.5.0) | 0.4.0 | 0.5.0 | All six | — |
| [moi-markdown](https://moi-meta.github.io/moi/v2.0.0/#moi-markdown@0.1.0-preview.6) | 0.1.0-preview.5 | 0.1.0-preview.6 | Windows and Android | — |
| [moi-metadata](https://moi-meta.github.io/moi/v2.0.0/#moi-metadata@0.5.0) | 0.4.0 | 0.5.0 | All six | — |
| [moi-mpv](https://moi-meta.github.io/moi/v2.0.0/#moi-mpv@6.0.0) | 5.0.0 | 6.0.0 | All six | moi-playback@0.6.0 |
| [moi-myket-billing](https://moi-meta.github.io/moi/v2.0.0/#moi-myket-billing@0.4.0) | 0.3.0 | 0.4.0 | Android | — |
| [moi-pdf](https://moi-meta.github.io/moi/v2.0.0/#moi-pdf@0.4.0) | 0.3.0 | 0.4.0 | All six | — |
| [moi-playback](https://moi-meta.github.io/moi/v2.0.0/#moi-playback@0.6.0) | 0.5.0 | 0.6.0 | All six | — |
| [moi-secure-storage](https://moi-meta.github.io/moi/v2.0.0/#moi-secure-storage@0.4.0) | 0.3.0 | 0.4.0 | All six | — |
| [moi-settings](https://moi-meta.github.io/moi/v2.0.0/#moi-settings@0.4.0) | 0.3.0 | 0.4.0 | All six | — |
| [moi-sound](https://moi-meta.github.io/moi/v2.0.0/#moi-sound@0.4.0) | 0.3.0 | 0.4.0 | All six | — |
| [moi-spectrum](https://moi-meta.github.io/moi/v2.0.0/#moi-spectrum@5.0.0) | 4.0.0 | 5.0.0 | All six | — |
| [moi-swatches](https://moi-meta.github.io/moi/v2.0.0/#moi-swatches@7.0.0) | 6.0.0 | 7.0.0 | All six | moi-spectrum@5.0.0 |
| [moi-tapsell](https://moi-meta.github.io/moi/v2.0.0/#moi-tapsell@0.4.0) | 0.3.0 | 0.4.0 | Android | — |
| [moi-cafebazaar-billing](https://moi-meta.github.io/moi/v2.0.0/#moi-cafebazaar-billing@0.3.0) | 0.2.0 | 0.3.0 | Android | — |

All six means Windows x64, Linux x64, macOS ARM64 and x64, and Android ARM64 and x86-64. Both Android ABIs are included wherever Android appears. Package releases retain their own [licenses and support policies](libraries.md). macOS remains in preview.

## Validation

Run `moi test --suite upgrade` for resolver conflicts and launcher rollback. Run `moi test --suite package-upgrade` for the [real package and offline restore checks](testing.md#package-migration). Use the 1.1.0 SDK to reproduce its historical migration matrix.

On 1.0.0, the combined 16-package release ran on Windows x64 and a physical Galaxy A34. See the [release evidence](testing.md#stable-release-coverage) for upgrade, input and rendering coverage.

In RC1 the [release probe](../tests/integration/compat-release.ss) combined all 16 six-target packages. It ran on Windows x64, Linux x64, both Mac architectures and the Android x86-64 emulator. Android ARM64 was build-only. The [preview fixture](../tests/integration/ecosystem.ss) ran on Windows and built for both Android ABIs. The [store fixture](../tests/integration/store-packages.ss) exercised Play Billing with AdMob and Myket Billing with either Adivery or Tapsell. Each pair built with a fresh lock and rebuilt offline. Launch, pause and resume ran on the emulator. These tests avoid live purchases and ad delivery. See [testing](testing.md) for reproduction.

RC2 repeated the published package and rollback checks and ran the combined 16-package release on Windows x64 and a physical Galaxy A34. See the [RC1 validation matrix](../PLAN.md#100-rc1--feature-freeze) for the other hosts and the [RC2 results](testing.md#production-validation) for device, renderer and test limits.
