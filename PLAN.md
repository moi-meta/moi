# moi roadmap

[SDK 1.0.0](https://github.com/moi-meta/moi/releases/tag/v1.0.0) starts the 1.x compatibility commitment. See the [API inventory](docs/api-stability.md), [upgrade instructions](docs/sdk-upgrades.md), [validation evidence](docs/testing.md#stable-release-coverage) and [release notes](CHANGELOG.md). Unchecked items are planned work.

## Real-time applications after Exoshell and Grimfall

Exoshell 0.3.0 runs a 30 Hz strategy simulation. Grimfall 0.8.0 runs a 60 Hz arena shooter. On both migration branches, the application code is entirely in `.moi` files. The games supply their own assets and shaders, use `moi-gpu` for instanced drawing and draw their interfaces with the moi canvas.

The [shader language](docs/shaders.md) shipped in [moi 2.24.0](https://github.com/moi-meta/moi/releases/tag/v2.24.0). [moi-gpu 0.3.0](https://github.com/moi-meta/moi-gpu/releases/tag/v0.3.0) adds asynchronous compute on desktop. Compute workgroups follow in 2.25.0. Desktop interaction and device validation remain planned. Input belongs in the SDK as `moi/input`. The only new package for the migration is `moi-gpu`. SDK, package and game versions are independent [SemVer targets](README.md#versioning). Recheck each against the combined changes since its last release. Measurements and documentation alone require no release.

### moi 2.21.0 · Keyboard and pointer input in core

- [x] Expose ordered events and per-window snapshots from the existing SDL input loop. Report physical keys, logical keys, modifiers, repeat, held state, presses and releases. Preserve a press and release between polls. Distinguish a held button from a fresh click.
- [x] Support multiple mouse buttons, click counts, wheel deltas, pointer capture, relative motion and cursor visibility. Map window coordinates to logical canvas and letterboxed content coordinates. Test resizing, fractional scaling and dragging outside the window.
- [x] Define when an application observes or consumes an event. Preserve [shortcuts and focus](docs/ui.md#keyboard-commands-and-focus), text composition, accessibility, touch, Android Back, secondary windows and existing plugin interception. Reuse `moi/gamepad` for controllers. Require no package installation or extra polling in idle apps.
- [x] Bound the queue, coalesce adjacent motion safely and report overflow. Clear held state and release capture on focus loss, suspension and window closure. Test rapid taps, simultaneous keys, repeat, lost releases and recovery in a drawing app and in native probes. Document supported operations per target.

See [moi/input](docs/input.md), [Ink](examples/ink/) and the [verification steps](docs/testing.md#keyboard-and-mouse-input). Windows release probes inject SDL events, including an out-of-bounds release. Android release checks cover packaging for both ABIs. Physical input and window-manager behavior still need hands-on verification.

### moi 2.22.0 · Frame scheduling and fixed simulation steps

- [x] Offer cancellable frame events with monotonic active time alongside [existing timers](docs/runtime.md#effects-and-timers). Coalesce redraw requests, suspend on backgrounding and resume without accumulating paused time. Verify idle sleep and cancellation during an update.
- [x] Provide a Scheme helper that returns the number of fixed steps due, remaining time and interpolation fraction. Bound catch-up after a stall and report discarded time. Let the app choose the step rate and limit. Keep simulation and effects in updates so extra paints cannot advance the world or replay sounds.
- [x] Replay synthetic timestamps at 30, 60, 120 and 144 Hz, including jitter, stalls and resume. Check elapsed time, drift and step counts. Retain a short press across frames with zero steps and consume it once across multiple steps. Test held movement throughout catch-up.

See [moi/frame](docs/frames.md), [Stride](examples/stride/) and the [verification steps](docs/testing.md#frame-scheduling). The clock tests cover scheduling and drift. Actual display pacing and hardware suspend behavior require separate platform checks.

### moi 2.23.0 · Canvas resources, shader builds and profiling

- [x] Add configurable limits and usage queries for the [ordinary and retained texture pools](docs/canvas.md#shared-layout-and-retained-images). Preserve current defaults. Exercise reservation failure, eviction, replacement, renderer reset and shutdown with alternating large scenes and frequently drawn sprites.
- [x] Extend [project shader builds](docs/canvas.md#project-shaders) to vertex and fragment stages with declared entry points and resources. Validate bindings, cache by source and toolchain, package matching DXIL, SPIR-V or Metal variants and diagnose missing compilers or variants. Preserve existing image shaders and builds without shaders.
- [x] Define how a package borrows the active GPU device and composites a texture at a chosen point in a canvas draw. Preserve transforms, clips, opacity, draw order and ownership across resize and reset. Keep [plugin ABI 2](docs/plugins.md#plugin-descriptor) compatible and renderer selection in the app.
- [x] Support an explicit screenshot request for the completed canvas, including GPU layers and overlaid controls. Verify the captured pixels, cancellation and reset. Avoid readback during ordinary frames and keep PNG encoding off the UI thread.
- [x] Extend [frame statistics](docs/profile.md) with separate canvas and package counters for draw calls, instances, upload bytes and resident resources. Report GPU timings asynchronously where supported. Distinguish unavailable readings from zero and application presents from display timing. Measure overhead with sampling on and off.

See [canvas verification](docs/testing.md#canvas-resources-and-capture), [sampling costs](docs/profile.md#sampling-cost) and [Proof](examples/proof.moi). Windows release tests covered GPU and software capture. The Linux probe used software rendering under Xvfb. Both Android ABIs built with SPIR-V. Android device checks, macOS Metal execution and the game migration measurements remain separate.

### moi-gpu 0.1.0 · Optional desktop GPU rendering

- [x] Build on moi 2.23.0. Provide vertex and index buffers, samplers, uniforms, explicit vertex layouts, reusable pipelines and batched instanced draws. Accept packed instance data with checked offsets, strides and counts. Exercise both games' mesh layouts and 16-bit and 32-bit indices.
- [x] Render into color and depth targets with optional multisampling and resolve. Composite opaque and transparent layers directly on the canvas without CPU readback. Test a scene under ordinary controls and a second shader pass between HUD layers.
- [x] Query driver, shader formats, sample counts and resource limits. Handle unsupported renderers, failed allocation and invalid handles. Release owned resources on replacement, reset and close. Recreate after recovery and leave the host device under SDK ownership.
- [x] Verify Direct3D 12 and Vulkan on Windows, Vulkan on Linux and Metal on both Mac architectures. Exercise software fallback diagnostics and a non-game mesh viewer. Record untested combinations explicitly. Evaluate Android separately after desktop parity.

See the [moi-gpu source](https://github.com/moi-meta/moi-gpu), [Facet mesh viewer](https://github.com/moi-meta/moi-gpu/tree/main/examples/viewer) and [render tests](https://github.com/moi-meta/moi-gpu/blob/main/tests/render.moi). Windows x64 release builds passed on Direct3D 12 and Vulkan. Windows tests also covered software recovery after simulated device loss and builds with and without the package. [Package CI](https://github.com/moi-meta/moi-gpu/actions/runs/52877099219) verified the same archive using Metal on Intel and Apple silicon Macs and Vulkan on Ubuntu x64. Both Ubuntu and WSL used llvmpipe. Physical Linux GPU testing and Android evaluation remain open.

### moi-gpu 0.1.1 · First-frame texture uploads

- [x] Submit sampled texture uploads before the first draw. Exoshell exposed a black first frame when the renderer sampled its terrain immediately. Check the first capture and repeat after target and device resets.

The [signed patch release](https://github.com/moi-meta/moi-gpu/releases/tag/v0.1.1) passed [desktop checks](https://github.com/moi-meta/moi-gpu/actions/runs/52888477782). The [registry update](https://github.com/moi-meta/moi-registry/pull/28) retains 0.1.0 and brings the SDK snapshot to 172 releases across 31 packages.

### moi-sound 0.5.0 · Effect banks and voice management

- [x] Extend [short sound effects](docs/libraries.md#short-sound-effects) with PCM bytevector loading, explicit sample format, rate, channel count and ownership. Prepare bounded banks off the audio callback. Support sequential and seeded random variations. Keep synthesis, recording edits and gameplay cues in each app.
- [x] Configure mixer capacity and per-group voice limits. Allow an app to stop a whole group, assign priorities and choose which voices to replace when full. Protect loops, invalidate replaced handles and report active, rejected and replaced voices. Preserve 0.4.0 defaults and existing WAV calls.
- [x] Test malformed PCM, deterministic variation, overload, clipping, mute, pause, backgrounding, device loss and unloading during playback. Measure cue latency and mixer cost under load. Keep music on `moi-playback` and `moi-mpv`.

The [0.5.0 release](https://github.com/moi-meta/moi-sound/releases/tag/v0.5.0) passed the [package probe](https://github.com/moi-meta/moi-sound/blob/v0.5.0/tests/probe/main.moi) on Windows x64, [Linux x64 and both macOS architectures](https://github.com/moi-meta/moi-sound/actions/runs/52880675308), and Android using an x86-64 emulator and ARM64 translation. The probe covers existing WAV calls, 63 PCM variations plus one WAV clip, deterministic selection and overload. The [native tests](https://github.com/moi-meta/moi-sound/blob/v0.5.0/tests/audio.c) simulate output loss and verify recovery. Physical device routing and speaker latency remain unmeasured.

On 2026-12-31 the [native benchmark](https://github.com/moi-meta/moi-sound/blob/v0.5.0/tests/measure.h) ran three times on Windows x64, Xeon E-2176M, Clang 23.1.3 `-O2`, SDL 3.4.22. Each row gives the ranges of the three run medians and 95th percentiles. Mixer cost covers 1,000 blocks of 256 stereo frames at 48 kHz after 100 warm-ups. Cue timing covers 60 starts after five warm-ups, from native play request to the first SDL dummy-device postmix block containing the cue, with the other voices looping silently.

| Voices | Mix median | Mix P95 | Cue median | Cue P95 |
| ---: | ---: | ---: | ---: | ---: |
| 32 | 52–74 µs | 54–96 µs | 13.80–14.06 ms | 19.93–20.01 ms |
| 128 | 203–305 µs | 363–419 µs | 14.72–15.89 ms | 21.09–21.39 ms |

### Release preparation and migration baselines

- [x] Update [platform capabilities](docs/capabilities.md#platform-matrix), [upgrade notes](docs/sdk-upgrades.md#moving-to-223), examples and editor help. Verify exact package pins and minimum SDKs, release builds and isolation. Follow the [independent package workflow](docs/plugins.md#publishing-independently) and preserve previous releases.
- [x] Preserve a runnable baseline for each game on moi 2.20.0. Keep Exoshell's `tools/workload.moi` and check Grimfall's seven-scene stress driver into its repository. Keep benchmark controls out of player builds. Record revisions, pins, seeds, input traces, assets, warm-up, sample lengths, expected outcomes and tolerances in each game's `benchmarks/` directory.
- [x] Pin moi 2.23.0 on separate migration branches and run the original private plugins before changing dependencies. Keep the 2.20.0 baseline commits available for comparison.

[Registry update](https://github.com/moi-meta/moi-registry/pull/27) and [moi-sound registration](https://github.com/moi-meta/moi-registry/pull/26) brought the initial 2.23.0 snapshot to 171 releases of 31 packages. [moi-gpu 0.1.0](https://github.com/moi-meta/moi-gpu/releases/tag/v0.1.0) requires the [2.23.0 SDK](https://github.com/moi-meta/moi/releases/tag/v2.23.0). The [desktop checks](https://github.com/moi-meta/moi-gpu/actions/runs/52883437043) and Windows runs tested the signed archive. [moi-sound 0.5.0](docs/libraries.md#short-sound-effects) also works with earlier 2.x SDKs. The Android billing releases in the same snapshot are independent of the games.

#### SDK comparison with the original plugins

The baseline commits are Exoshell `94ffb3f` and Grimfall `e17a367`. The first SDK-only comparison on each `migration/moi-2.23` branch kept the player code, workload and dependency pins unchanged. On 2026-12-31 both SDKs passed all 12 skirmish and 52 arena tests. Windows release builds passed package verification and Direct3D 12 launches. Grimfall also launched on Vulkan.

Three alternating pairs used the same Windows 11 PC, Xeon E-2176M, Quadro P3200, Direct3D 12, 4× MSAA, 60 Hz and dummy audio. Values are medians of the per-run percentiles in milliseconds. Each increase was within the limits recorded before the SDK change. The probes reported no texture evictions.

| Scenario | 2.20 P95 | 2.23 P95 | 2.20 P99 | 2.23 P99 |
| --- | ---: | ---: | ---: | ---: |
| Exoshell formation | 17.168 | 17.195 | 17.604 | 17.420 |
| Exoshell combat | 17.892 | 17.867 | 22.438 | 20.788 |
| Grimfall stress | 17.660 | 17.688 | 18.877 | 18.025 |

Exoshell finished with 107 units at tick 90. Its captures varied slightly even between launches of the same executable. Grimfall finished the stress scene with 137 enemies, 13 kills, 22 shots and 23 marks. Its three Windows captures matched byte for byte. After three more pairs with reversed launch order, the six-pair stress P95 medians were 17.678 and 17.674 ms. Both Linux release probes completed all seven scenes with matching captures on Vulkan under llvmpipe. The game repositories contain the per-run data and reproduction steps.

Keep input, timing, rendering and audio changes independently testable. Replace each private event handler when its core equivalent takes over to avoid double delivery.

### Exoshell 0.3.0 · Migrate the skirmish

- [x] Move from Exoshell 0.2.0 and `exo-scene` 0.1.0 to `moi/input`, `moi/window` and 30 Hz fixed steps with bounded catch-up. Check box selection, Shift orders, control groups, middle-button pan, cursor-centered zoom, minimap input, fullscreen, screenshots and focus loss.
- [x] Pin `moi-gpu` 0.1.1 and `moi-sound` 0.5.0. Batch terrain, shadows, articulated units, colonies and detail levels. Check loading all 27 clips, movement and forest loops, stereo positioning, mute and saved volumes. Keep navigation, AI, combat and artwork in Exoshell.
- [x] Run all 12 original skirmish cases and 12 new tests. Compare Windows Direct3D 12 captures, selection overlays, unit counts and victory conditions. Remove the private plugin, archive, bindings and build scripts after the paired checks. Rebuild and repeat from a clean Git export.
- [ ] Play a full match with physical controls and verify audible mixing on hardware. Automated checks used injected SDL events and dummy audio.

The [Exoshell 0.3.0 report](https://github.com/Borderliner/exoshell/blob/21aeb6248215f9626c5c9b168916b00008033ed5/benchmarks/migration-030.md) in the private game repository includes all runs and reproduction steps. The first timer-based port exceeded the combat P95 limit. The final probe followed the player's frame schedule, retaining the calibrated simulation, sample sizes and thresholds. Three Windows release pairs before removal and three after removal passed independently.

| Windows x64, median across six pairs | 0.2.0 P95 | 0.3.0 P95 | 0.2.0 P99 | 0.3.0 P99 |
| --- | ---: | ---: | ---: | ---: |
| Formation | 17.173 ms | 17.131 ms | 17.370 ms | 17.312 ms |
| Combat | 19.256 ms | 17.741 ms | 21.674 ms | 18.108 ms |

Combat on the control varied substantially. The result supports parity at 60 FPS. Median sampled peak working set increased from 184.73 to 230.62 MiB. Eight repeated battles with pauses and resizes kept 13 GPU resources and had no canvas evictions. Target and device resets passed on Windows Direct3D 12 and Linux software Vulkan. Forcing Vulkan on the Windows Quadro caused device loss even during diagnostic capture. Exoshell requires Direct3D 12 on Windows.

### Grimfall 0.8.0 · Migrate the arena

- [x] Move held movement, aiming, short clicks, weapon selection, dash and reload to `moi/input` and 60 Hz fixed steps with `moi/frame`. Check letterboxing, fullscreen, pause and focus recovery. Preserve one plasma shot per press during catch-up.
- [x] Pin `moi-gpu` 0.1.1 for the instanced cast, fallen actors, shadows and separate health shader. Check depth, layer order, camera edges and retained floor swaps. Move all 21 cues with three variations each to `moi-sound` 0.5.0. Check overlapping voices, blade impacts, reload cancellation and music continuity.
- [x] Run all 52 original model tests, including the six-level replay with 562 enemies, and seven new input and mesh tests. Compare release captures and test voice limits in the packaged probe. After the first three pairs passed, remove `grimfall-host` 0.6.0, its bindings, six vendored archives and the manual shader build. Repeat with a clean export.
- [ ] Play with physical controls and listen to overlapping effects on hardware. Automated checks used injected SDL events and dummy audio. The package mixer can produce different peaks from the original combined limiter.

The [Grimfall 0.8.0 report](https://github.com/Borderliner/grimfall/blob/f554da667727eb3d6fd18f59b4fd745005f45e70/benchmarks/migration-080.md) in the private game repository includes all seven scenes, raw measurements and reproduction steps. Both three-pair Windows x64 release comparisons passed independently. The 150-enemy replay finished with the same 137 survivors, 13 kills, 22 shots and 23 marks every time.

| Windows x64, median across six pairs | 0.7.0 | 0.8.0 |
| --- | ---: | ---: |
| Stress app FPS | 60.00 | 60.00 |
| Stress P95 | 17.641 ms | 17.538 ms |
| Stress P99 | 18.303 ms | 18.121 ms |
| Sampled peak working set across seven scenes | 162.26 MiB | 191.89 MiB |

A five-minute run kept 15 GPU resources across 96 battles with pauses, resizes and floor changes. No canvas evictions occurred and none of the 17,280 combat intervals exceeded 25 ms. Median peak working set fell from 193.21 MiB in the first 16 battles to 179.25 MiB in the last 16. Windows Direct3D 12 and Linux software Vulkan passed both reset checks and the three-pose comparison. The packaged Metal checks passed before and after removal on Intel and Apple silicon Macs. These Mac and Linux checks establish functional coverage only.

### Performance verification after each migration

The 2026-12-31 reference runs used moi 2.20.0 (checkout `1d868dc`), Exoshell `9ff5918` and Grimfall `d4e3cb6`. Three short Windows x64 release runs used a Xeon E-2176M, Quadro P3200, SDL GPU Direct3D 12, 4× MSAA and dummy SDL audio. Each range spans three runs. These are historical application timings. Remeasure both versions together before deciding parity.

| Workload | Intervals per run | App FPS | P95 frame interval |
| --- | ---: | ---: | ---: |
| Exoshell formation, 128 animated units without combat | 180 | 59.99 | 17.10–17.72 ms |
| Exoshell combat, 128 down to 107 units | 180 | 60.01–60.32 | 18.33–23.05 ms |
| Grimfall stress, 150 starting enemies | 89 | 59.92–59.95 | 17.72–17.98 ms |

- [x] Run each original and migrated workload in at least three [paired release comparisons](docs/profile.md#comparing-builds) on the calibrated Windows Direct3D 12 machine. Alternate order and match CPU, GPU, OS, driver, renderer, resolution, scaling, refresh rate, MSAA, audio route and workload.
- [ ] Establish comparable hardware baselines for other supported backends before claiming timing parity. Both games still need a physical Linux GPU. The original Grimfall 0.7.0 replay lost its device on Windows Vulkan, so that comparison stopped before testing the candidate.
- [x] Exercise sustained combat, scene changes and repeated pause, resize and reset cycles. Record app FPS, p50/p95/p99 intervals, long frames, update and draw time, allocations, peak memory, uploads and evictions where available. Separate CPU submission from GPU execution and identify missing counters.
- [x] Set tolerances from baseline variation before testing each candidate. Compare median P95 and P99 across runs for the calibrated workloads. Check long frames, gameplay and rendering, repeated uploads, resource growth and repeatable regressions against the recorded limits.
- [x] Publish the before/after tables, reproduction steps, failed checks and untested hardware in each game's repository. Link the results here. Retain the previous implementation until its paired checks pass, then remove the private archive and bindings and verify a clean release build from the new pins.

### Research · Shared 3D scene APIs

- [x] Compare mesh loading, transforms, cameras, materials and animation in both migrated games and a non-game viewer.

**Defer `moi-3d` 0.1.0.** The 2026-12-31 review found that all three applications use indexed instancing, depth targets and canvas composition. [moi-gpu 0.1.1](https://github.com/moi-meta/moi-gpu/tree/v0.1.1) already provides those operations and checks draw ranges. The clearest duplication above that API is grouping instances for reuse across draws.

| Consumer | Mesh ranges | Index addressing | Bytes per vertex / instance | How it draws |
| --- | ---: | --- | ---: | --- |
| [Exoshell 0.3.0](https://github.com/Borderliner/exoshell/tree/21aeb6248215f9626c5c9b168916b00008033ed5/app) | 75 | Local 16-bit, 74 nonzero base vertices | 16 / 48 | Up to 135 poses. Terrain and selection rings share the stream with shadow and actor draws. |
| [Grimfall 0.8.0](https://github.com/Borderliner/grimfall/tree/f554da667727eb3d6fd18f59b4fd745005f45e70/app) | 22 | Global 32-bit, base zero | 32 / 64 | Up to 512 poses. Shadows and actors share one upload. Coverage and health use separate targets. |
| [Facet viewer](https://github.com/moi-meta/moi-gpu/tree/v0.1.1/examples/viewer) | 1 | Generated 16-bit, base zero | 16 / 48 | Three static instances in one draw. Rotation changes a uniform. There is nothing to regroup. |

The host check decoded 494,484 triangles in Exoshell and 92,882 in Grimfall, then generated Facet's eight-triangle octahedron. Every index resolved to a valid vertex using first index, index count and base vertex. The asset headers, validation rules and vertex encodings differ. Even where Facet and Exoshell use identical attribute layouts, Facet writes scale and depth where Exoshell writes yaw and lift.

Exoshell projects a zoomable XZ battlefield with Y up. Grimfall feeds screen-relative positions to a Z-up shader with different projections for the menu and arena. Facet rotates the mesh in the XZ plane and projects directly into clip space. The games also encode joints, lighting, transparency and motion differently. Keep those conventions in the applications.

Both games initially had the same 13-line stable counting sort. A host check exercised every instance count from zero through each game's capacity with interleaved mesh IDs, then cleared a populated batch. Counts, byte offsets and complete records matched a reference scan in insertion order within each mesh. These checks cover correctness only.

- [ ] Revisit `moi-3d` only when both games and a non-game application such as a multi-part model viewer can share a higher-level operation such as transformed bounds, camera fitting or picking. Demonstrate that it removes application code while preserving custom shaders. Keep game rules, physics, entity management and level editing in the applications.

### moi-gpu 0.2.0 · Stable instance batching

- [x] [Publish](https://github.com/moi-meta/moi-gpu/releases/tag/v0.2.0) and [register](https://github.com/moi-meta/moi-registry/pull/29) `moi-gpu/batch`. Group packed records by integer key in caller-owned storage. Preserve order within each group. Return the active byte length and fill counts and byte offsets. Check stride, capacity, aliasing and every active key before changing outputs.
- [x] Verify that importing only the batching library omits the native plugin. Exercise 48-byte and 64-byte records, empty frames and reuse. Draw from the returned ranges on Direct3D 12, Vulkan and Metal with both target and device resets.
- [x] Remove both local sorts. Keep upload timing, transparency order and empty-frame behavior in the games. Compare release builds against both the local sorts and the original private plugins.

On 2026-12-31, three alternating Windows Direct3D 12 release pairs per game isolated the change from moi-gpu 0.1.1 to 0.2.0 on moi 2.23.0. Three more reversed the starting order against each original baseline. The same machine and thresholds as the first migration were used. All comparisons passed. The table shows medians of the per-run percentiles for the isolated change.

| Scene | P95 ms before → after | P99 ms before → after |
| --- | ---: | ---: |
| [Exoshell 0.3.1](https://github.com/Borderliner/exoshell/blob/32f20e6c7fdfc8b8d91ace06c205c4877a015712/benchmarks/batching.md) formation | 17.176 → 17.149 | 17.460 → 17.418 |
| Exoshell combat | 17.770 → 18.093 | 18.896 → 19.421 |
| [Grimfall 0.8.1](https://github.com/Borderliner/grimfall/blob/f6edbe7e5a6a953f9916722768cd0266ba648f0f/benchmarks/batching.md) stress | 17.833 → 17.622 | 19.239 → 17.958 |

Both games held about 60 app FPS. None of the 5,898 candidate intervals in the short comparisons exceeded 25 ms. Canvas evictions stayed at zero. Grimfall's three captures matched byte for byte. Exoshell's mean RGB differences stayed below 0.001 per channel on a 0–255 scale, with small differences even between control launches. A separate Chez 10.4.1 Windows x64 host diagnostic measured 16 allocated bytes per grouping call at both capacities over 10,000 calls after warm-up. The games reuse the record storage across frames.

In a separate endurance test, Exoshell 0.3.1 recorded 14 intervals over 25 ms in its first battle. Three follow-up pairs recorded 22 such intervals on 0.3.0 and 15 on 0.3.1, all in the first battle after launch. None occurred in the 42 subsequent battles. The cause of the first-battle spikes remains open. Grimfall recorded no intervals over 25 ms in eight battles. Both games kept stable resource counts and had no canvas evictions.

## General APIs after the Spool review

These are independent releases. Keep editing tools, printer commands, document formats and update policies in applications. Reuse an existing library whenever it already owns the behavior.

### moi 2.11.0 · Multiline text

- [x] Give [ordinary labels](docs/views.md#multiline-text) opt-in word and grapheme wrapping, logical alignment, explicit breaks, line spacing, line limits and overflow. Preserve the existing single-line defaults and the complete accessible name.
- [x] Share [measured paragraphs](docs/canvas.md#measured-paragraphs) with canvas drawing. Bound layout work, reuse measurements and check scale changes, mixed scripts, long tokens, emoji, scrolling and resizing. Exercise the public syntax in both editors and a Markdown preview. [Release measurements](docs/testing.md#paragraph-layout).

### moi-i18n 0.7.0 · Localized numeric input

- [x] [Convert digits and parse complete decimal fields](docs/libraries.md#localized-numeric-input) with exact results and validated grouping. Keep drafts, suffixes and range policy in the app. [Folio](examples/folio/) searches across Latin, Persian and Arabic-Indic digits without changing notes. [Regressions and benchmarks](docs/testing.md#localized-numeric-input) cover the three scripts, 0–12 decimal places, invalid fields and the input limit.

### moi 2.12.0 · Canvas geometry

- [x] Add [rounded and circular clips](docs/canvas.md#shape-clips-and-dashes) to drawing scopes. Replace the [Sona masks](examples/sona/sona/art.moi) and check nesting, transforms, antialiasing and software fallback in [release probes](docs/testing.md#canvas-geometry).
- [x] Share continuous dash runs across painters and exporters. [moi-charts 1.2.0](https://github.com/moi-meta/moi-charts/blob/v1.2.0/README.md) uses the iterator for lines and radar. Check phase, closure, solid strokes and matching PNG and SVG output in the [package probe](https://github.com/moi-meta/moi-charts/blob/v1.2.0/tests/probe/main.moi).
- [ ] Evaluate arbitrary path clips separately when an application needs nonconvex outlines or holes.

### moi-imaging 0.2.0 · Image adjustments

- [x] Add [brightness, contrast, alpha-aware blur, sharpening, RGBA matrices and source-over compositing](docs/libraries.md#image-adjustments) to the optional bitmap package. [Darkroom](examples/darkroom/) compares each adjustment with the original. The package compiles the pixel loops into its plugin and retains the pinned codecs.
- [x] Check transparent edges, clipped windows, overflowing sums and allocation limits. [Release benchmarks](docs/testing.md#image-adjustments) measure both preview and megapixel operations, including the bitmap copies. Keep full-size work outside the draw loop.

### moi 2.13.0 · Streaming transfers

- [x] [Stream HTTP responses and downloads](docs/async.md#streaming-downloads) and [read, write and copy file documents](docs/documents.md#streaming-files). Reuse worker keys, progress and cancellation. Replace local files atomically and document direct provider writes. Sona uses this for Android subtitle imports.
- [x] [Exercise limits and interrupted transfers](docs/testing.md#streaming-transfers) with a slow consumer, a truncated response, an over-budget chunked stream and a 65 MiB release download. Track cumulative bytes and Scheme allocations. Buffered uploads retain their current limit.

## Spool 2.0 migration review

[Spool's migration](https://github.com/EmotionChipMissing/Spool/blob/v2.0.0/Spool2/MOI-FEEDBACK.md) exercises the same editor on Android, Windows and Linux. Preserve the separation between portable components and application policy. Keep printer protocols and queues, installer decisions, project formats, widget design and legacy database conversion with the app. Each release below includes regression coverage, relevant release measurements, documentation and shared editor help as needed.

### moi 2.13.1 · Rendering, focus and tooling corrections

- [x] Preserve individual texels under pixel-aligned rectangular shape clips. Check nested circles, transforms, software and accelerated rendering and compare [clipped crop timings](docs/testing.md#aligned-crops-and-sheet-entry).
- [x] Preserve autofocus during animated sheet entry, including service events, early typing, dismissal, competing focus and reduced motion.
- [x] Align editor and lint handling of record field names with the compiler while still validating value expressions. Allow headless tests to import storage without opening application data.

### moi 2.13.2 · Android input latency

- [x] Measure [Android drag latency](docs/testing.md#android-drag-latency) on the Galaxy A34. Disable touch-generated mouse events by default. Allow one guarded poll for a waiting motion on an eligible drag. Median paint age fell from 81.64 to 6.18 ms on Vulkan at about 120 FPS.
- [x] Keep the [32-event bound and input ordering](docs/ui.md#drag-sampling) across continuous swipes, reversals, release, cancellation and multiple contacts. Test mouse IDs, synthetic copies and both SDL stylus mappings in a deterministic release fixture. Raw drawing stays path-sensitive.
- [ ] Confirm the injected pen and mouse cases with physical Android peripherals when available.

### moi 2.14.0 · Keyboard commands, focus and snapshots

- [x] Route [primary-window shortcuts](docs/ui.md#keyboard-commands-and-focus) through the focused control and ancestors within the active modal or page. Protect fields, composition, AltGr, navigation and accessibility. Focus a unique mounted key after layout. [Folio](examples/folio/) uses Ctrl+F or Command+F to open Search.
- [x] Query [snapshot capabilities](docs/canvas.md#snapshot-capabilities) and opt into fallback shadows. Preserve strict exports and explicit errors for live backdrops. Interrupt theme captures, check restored pixels and [benchmark focus, commands and readback](docs/testing.md#keyboard-commands-and-snapshots) in release probes.

### moi-imaging 0.3.0 · Photo import and exact composition

- [x] [Fit a photo](docs/libraries.md#photo-import-and-exact-regions) after EXIF orientation. Distinguish invalid, unsupported and over-budget inputs. Bound stored pixels separately from the result and [measure peak memory](docs/testing.md#photo-import-and-exact-regions) on large PNG, JPEG and WebP files.
- [x] Replace integer regions with exact RGBA bytes, including hidden RGB. Clip both rectangles, read original pixels during self-copies and distinguish replacement from source-over blending. [Darkroom](examples/darkroom/) compares three panels. Release benchmarks cover six regions in one batch.

### moi-network 0.3.0 · TCP and network cost

- [x] Add [optional asynchronous TCP clients](docs/libraries.md#tcp-clients-and-network-cost) for numeric IPv4 and IPv6 endpoints. Share worker limits and cancellation, bound reads and writes, enforce session and operation deadlines and close on callback exit. The [echo example](https://github.com/moi-meta/moi-network/blob/v0.3.0/example/main.moi) distinguishes local acceptance from a verified reply.
- [x] Keep `cost` independent from `tcp` and `multicast`. Report metered, unmetered or unknown on a worker. Missing policy and macOS return unknown. [Release probes and benchmarks](docs/testing.md#tcp-loopback-and-network-cost) cover loopback, backpressure, EOF and feature isolation. Both editors use the selected package's guides.

### moi-network 0.4.0 · DNS and connection racing

- [x] Add [`tcp/resolve` and hostname connections](docs/libraries.md#tcp-clients-and-network-cost) on bounded background workers. Offer automatic, IPv4-only and IPv6-only selection. Keep the numeric fast path, existing `tcp` feature, worker keys and callbacks. The [example](https://github.com/moi-meta/moi-network/blob/v0.4.0/example/main.moi) resolves a name without requiring a server.
- [x] Stagger interleaved addresses using [Happy Eyeballs](https://www.rfc-editor.org/rfc/rfc8305.html). Share the connection deadline across lookup and attempts. Close losing sockets and discard late answers after cancellation. [Regression tests and release probes](docs/testing.md#hostname-fallback) cover dual-stack fallback, stalls, cleanup and latency without public DNS.

### moi-network 0.5.0 · Authenticated TLS clients

- [x] Add an independent [`tls` feature](docs/libraries.md#authenticated-tls-clients) sharing worker and stream operations with TCP. The [runtime comparison](https://github.com/moi-meta/moi-network/blob/v0.5.0/README.md#runtime-and-trust) favors rustls with platform trust and a single I/O implementation. Plain builds omit the engine. Neither mode depends on moi-crypto.
- [x] Prefer TLS 1.3 with TLS 1.2 interoperability. Verify the original identity and certificate chain, support SNI and ALPN, share the connection deadline and cancel without plaintext retry. [Release tests and benchmarks](docs/testing.md#authenticated-tls-streams) cover invalid certificates, wrong names, stalls, negotiation and isolation. Windows, Linux, both Mac architectures and the Android emulator ran the release probes. Android ARM64 passed build and packaging checks only.

### moi-network 0.6.0 · TLS identities and sessions

- [x] Add [endpoint profiles](docs/libraries.md#tls-profiles-and-client-identities) for mutual TLS, exclusive private roots and leaf-first peer inspection. The native signer parses the borrowed PKCS#8 key before returning. Dispose profiles at logout or shutdown. Local fixtures test valid and rejected identities with credential-free failure codes.
- [x] Isolate bounded in-memory resumption by host, port, ordered ALPN offer, trust and client identity. Reuse defaults to off. [Regression tests and release benchmarks](docs/testing.md#mutual-tls-identity-and-session-reuse) cover expiry, invalidation, server restart, verified handshake kind and client allocation volume. TLS 1.2 consistently improved in these tests. TLS 1.3 latency varied by host.

### moi-crypto 0.5.0 · File identity

- [x] Add [one-shot, incremental and binary port SHA-256](docs/services.md#file-checksums) in moi-crypto 0.5.0 using one portable implementation across all targets. Keep BLAKE2b-256 unchanged. [Release probes and benchmarks](docs/testing.md#file-identity) cover standard vectors, reusable slices, invalid state transitions, worker ownership, large streams and allocation.

### moi 2.15.0 · Byte encoding and Android plugin integration

- [x] Deliver [padded standard and URL-safe Base64](docs/async.md#base64) with strict validation, incremental slices and [release measurements](docs/testing.md#base64). Reuse the codec for development sessions and inspector snapshots.
- [x] Verify [independent Android libraries](docs/testing.md#android-library-integration) on both release ABIs. The API 35 emulator ran the provider, receiver, activity and initializer. Manifest merging, consumer rules, resource shrinking and exclusion worked with the existing schema.

### moi-bluetooth 0.4.0 · Pairing capabilities

- [x] [Report connection modes](docs/libraries.md#bluetooth-on-desktop-and-android) per service, open system settings and request OS-assisted Classic pairing where supported. Keep RFCOMM restricted to paired devices. [Verify permissions, refusal, cancellation and a fresh Galaxy A34 to Windows bond](docs/testing.md#bluetooth-pairing).

### moi 2.16.0 · Automatic native selection

- [x] [Select native code by target and imported library](docs/plugins.md#automatic-native-selection). Allow explicit Scheme-only targets without placeholder native implementations. Keep existing packages and feature flags working. Test sibling imports, missing targets, invalid declarations and duplicate selection.

### moi-settings 0.5.0 · Android preference import

- [x] [Import selected SharedPreferences](docs/services.md#android-preference-import) from the same app exactly once when no recoverable settings exist. Ship one package. The reader follows the import and Android target automatically. [Check both APKs](docs/testing.md#android-preference-import), retries, recovery and unchanged source values.

### moi 2.17.0 · Positioned text

- [x] Reuse native line shaping and the existing label cache. Expose [baseline advance, bounds and logical cluster ranges](docs/canvas.md#text-along-a-path). Keep paragraphs, text fields and font lifetimes intact.
- [x] Draw a connected line along a sampled baseline with alignment, offset and tint. Exercise it in [Characters](examples/characters/), VS Code and Zed.
- [x] [Compare path draws with clipped slices](docs/testing.md#positioned-text) in release builds. Check Persian, Latin, mixed directions, marks, joined emoji, runtime fonts and straight-path parity on each host. Pixel-identical cross-platform rasterization remains separate.

### moi 2.18.0 · Native adapters and capability reporting

- [x] Give mandatory [host adapters](platforms/README.md#finding-a-backend) common source names and one CMake contract. Split combined services by responsibility. Preserve the shared SDL implementations and keep private host headers out of the plugin ABI.
- [x] Keep the existing service families. Add [operation-level capability rows](docs/capabilities.md#platform-matrix) for accessibility, preferences, notification access and sharing feedback. Expose a single-read preference query that distinguishes missing values from disabled settings.
- [x] Check real host responses independently of the catalog, including absent preferences and disabled services. [Benchmark](docs/testing.md#capability-queries) hot lookups and native reads separately. Use the reading example to show how to handle a missing value.

### moi 2.19.0 · Desktop accessibility

- [x] Publish [nested controls](docs/ui.md#accessibility) on Linux AT-SPI and macOS AppKit. Retain identity and focus across sibling changes and detach retired rows and modal backgrounds.
- [x] Use the existing event queues for plain-text replacement, logical selection, paging and explicit slider steps. Announce changed live labels once. Reject stale actions, secret field edits and invalid ranges.
- [x] Add [independent client checks and benchmarks](docs/testing.md#assistive-technology) for both adapters. Measure Linux bus round trips and AppKit publication separately. Keep the five desktop capabilities experimental.
- [ ] Listen to Orca and VoiceOver on physical desktops. Verify focus return, one spoken update, password privacy and mixed-direction selections before promoting any operation to supported.

### moi 2.20.0 · System integration

- [x] Discover [system preferences](docs/system.md) through the Linux settings portal and matching desktop schemas. Track service loss and recovery, distinguish missing values and check Android contrast by API level.
- [x] Move [notification](docs/integration.md#local-notifications) queries, delivery and withdrawal to a bounded worker. Test stalls, capacity, timeouts, cancellation, slot reuse and shutdown with a controlled service.
- [x] Report Windows share selections and let apps offer explicit copy or email fallbacks. Opt in to [desktop protocol handlers](docs/navigation.md#platform-delivery) with ownership checks and cold and running delivery tests. See [release measurements and manual checks](docs/testing.md#system-integration).

### moi 2.24.0 · Write shaders in moi

One SDK release covers four phases. The build host reads a restricted, typed language and emits native shaders. Keep the compiler out of app runtimes. Preserve handwritten shaders and the existing canvas fallback. Applications using image effects need no package. The optional `moi-gpu` package owns explicit graphics and compute pipelines.

- [x] **1. Canvas fragments.** Compile `shaders/*.moi` with `defshader`, scalar and vector inference, swizzles, texture sampling, uniform fields, local bindings, conditionals and math. Diagnose errors at the original file and position. Verify matching pixels and fallback behavior, cached compilation, invalidation and release packaging.
- [x] **2. Graphics pipelines.** Share typed helper functions across stages. Lower vertex inputs, varyings, matrix operations, uniform layouts, textures and fragment outputs to the existing pipeline manifest and resource ABI. Check stage linkage before driver compilation. Exercise the result with `moi-gpu`.
- [x] **3. Specialization and development.** Expand bounded shader macros and constants at build time. Provide generated-source inspection and diagnostics. Rebuild changed stages during development, preserve the last working shader on errors and exclude debugging data from release assets.
- [x] **4. Compute.** Specify workgroups, invocation indices, storage buffer access, dispatch limits and synchronization. Test a readback against a CPU reference, unsupported devices, bounds, reset and cancellation. Keep device ownership with SDL and the host.

Each phase needs regression tests, benchmarks, examples, documentation and shared editor support for VS Code and Zed. Verify DXIL, SPIR-V and Metal with the platform toolchains. Publish the verified SDK before any package that requires it.

### [moi 2.25.0](https://github.com/moi-meta/moi/releases/tag/v2.25.0) · Cooperative compute

- [x] Support [bounded indexed input, shared counters, atomic addition and maximum, and uniform workgroup barriers](docs/shaders.md#compute). Keep storage allocation, dispatch chaining and asynchronous downloads in [moi-gpu 0.4.0](https://github.com/moi-meta/moi-gpu/releases/tag/v0.4.0).

### Planned · Desktop interaction and file opening

- [ ] Exercise menu and tray replacement, loss of a desktop service, keyboard navigation and fallback actions. Verify custom frames on multiple displays and window managers.
- [ ] Test app associations, launch, reopen and drag-and-drop independently. In particular, verify that disabling drop events leaves Finder Open delivery intact. Preserve competing installations during upgrades and removal.

### Planned · Device validation

- [ ] Check cameras, controllers, sensors and feedback against hardware where available. Exercise denial, busy, hotplug, backgrounding and reconnect. Keep controller rumble independent of device haptics.
- [ ] Separate missing adapters from missing devices and transient failures. Publish a tested hardware matrix alongside synthetic probes before promoting experimental backends.

### moi-media-session 0.1.0 · System playback controls

- [ ] Design an optional package for Android MediaSession, Windows System Media Transport Controls, Linux MPRIS and macOS Now Playing and remote commands. Keep playback and queue policy in the app.
- [ ] Validate metadata, artwork, command routing, background transitions, competing players, teardown and builds without the package. Migrate Sona while preserving the existing Android contract through the current SDK major version.

### Research · Cross-host typography and Android widgets

- [ ] Assess a deterministic raster option with pinned fonts, shaping and hinting. Measure size, speed, legibility and compatibility with native accessibility settings before committing to a backend.
- [ ] Prototype a launcher widget with durable tap delivery across warm and cold starts, acknowledgement and deduplication. Revisit shared packaging with a second consumer.

## Native services, graphics and device packages

### moi 2.10.0 · Desktop services

- [x] Mount nonvisual services from desktop packages with the same keys, binary commands, cancellation, deadlines and lifecycle events as Android. Keep visual embedding separate and omit unused providers.
- [x] Validate manifests and test replies, notifications, saturation, expiry, replacement and teardown in release builds.

### moi-bluetooth 0.3.0 · Desktop Bluetooth

- [x] Bring paired Classic devices, secure RFCOMM streams, optional discovery and optional BLE scanning, GATT and subscriptions to Windows, Linux and macOS. Leave pairing to the OS.
- [x] Document platform permissions and device identifiers, verify feature isolation, exercise release probes and distinguish adapter checks from real peripheral tests.

Spool exposed a limit when it sent whole jobs as service settings. Settings can be coalesced, commands need individual outcomes. Keep hardware protocols and codecs optional. Test the framework with independent providers. Printer drivers, label templates and APK installers stay with applications.

### moi 2.8.0 · Service commands and Android manifests

- [x] Give a mounted service bounded binary requests and replies, request IDs, backpressure, cancellation and timeouts. Reject stale replies across disposal and reconnection. Keep existing settings and event channels working.
- [x] Support versioned Android permissions and explicit location assertions. Diagnose conflicts across SDK modules, selected features and plugins. Show effective requests before packaging.
- [x] Exercise queue saturation, large transfers, worker replies and lifecycle on release fixtures. Benchmark commands and input. Recheck synthetic mouse events, simultaneous fingers and keyboard focus without changing global SDL settings in a package.

[Release probe results](docs/testing.md#service-commands-and-input) include a saturated 16-command queue and independent touch and mouse events. The emulator retained the expected IME adjustment through Home and resume. No global SDL hint or window override was needed.

### moi 2.9.0 · Offscreen canvas and typography

- [x] Render canvas artwork into a bounded immutable bitmap at a requested pixel size. Reuse the same drawing procedure for preview, exports and image processing. Exclude platform child views.
- [x] Offer scoped runtime fonts, ink bounds and text fitting. Check Unicode, malformed data, cleanup on exceptions, and parity across desktop and Android. Measure raster and measurement costs.

[Release probe results](docs/testing.md#offscreen-canvas) cover the rendering backends and the cost of synchronous readback. [Canvas guide](docs/canvas.md#exporting-artwork) explains scope and pixel limits.

### moi-imaging 0.1.0 · Portable image processing

- [x] Decode and encode PNG, JPEG and WebP with explicit pixel budgets, normalize EXIF orientation, crop, rotate, resize and transform pixel data. Add grayscale, threshold and dithering operations. Test hostile sizes and round trips.

### moi-barcode 0.1.0 · Machine-readable graphics

- [x] Generate and read QR, Code 128, EAN, UPC and Data Matrix codes. Preserve quiet zones and integer modules. Support colors, size and QR error correction. Test final pixels, Unicode, invalid input and a camera-frame path independent of file picking.

[Use both packages](docs/libraries.md#images-and-barcodes) with the same canvas bitmaps on the six SDK targets. The [release checks](docs/testing.md#image-barcode-and-bluetooth-packages) used generated input for camera frames.

### moi-bluetooth 0.1.0 · Bluetooth Classic

- [x] Separate paired-device access, optional discovery and secure RFCOMM serial sessions. Bound reads and writes, serialize transmission, cancel pending work on disconnect and report actual platform support. Verify permission isolation in release packages.

### moi-bluetooth 0.2.0 · Bluetooth Low Energy

- [x] Add optional BLE scanning, GATT discovery, characteristic reads and writes and subscriptions. Reject late callbacks after reconnect, handle denied permissions and document hardware checks separately from simulated peripherals.

[Bluetooth](docs/libraries.md#bluetooth-on-desktop-and-android) ships as one package with two optional features. Both ABIs passed the release checks. Serial and GATT behavior was simulated. [Peripheral checks](docs/testing.md#image-barcode-and-bluetooth-packages) remain manual.

## Chart Studio and moi-charts 1.x

[Chart Studio](https://github.com/moi-meta/moi-charts/tree/main/studio) is a separate playground. Motion remains the fitness example. Both use the signed moi-charts package and have independent app versions and Android identities. Keep both apps available for manual builds. A chart feature should be visible in Studio by name, with working data and a reproducible example.

### Chart Studio 0.1.0 · Explore the current library

- [x] Open on an interactive chart. Expose a searchable gallery on desktop and phone, with an inspector for colors, data, playback and speed.
- [x] Show the corresponding `.moi` example, support copying and file export, and make the distinction between plotted samples and source data clear.
- [x] Include simulated sensors and markets plus a worker-driven test of up to a million readings. Report index and window times separately from drawing.
- [x] Exercise input, keyboard access, reduced motion, narrow screens and appearance changes. Check Windows and Android release builds.

### moi-charts 1.1.0 · Hover and selection

- [x] Make pie and doughnut slices meet. Default to zero gap and outline. Animate the radius and brightness of an inspected slice, and brighten bars without adding a stripe. Support optional widths, colors, intensity, easing and duration. Respect reduced motion.
- [x] Check interrupted transitions, opt-in decoration, invalid options and seam pixels. Verify the signed package on Windows, Linux, Intel and Apple Silicon macOS and the Android build targets. Update Motion to 1.0.1 and surface the controls in Studio.

### moi-charts 1.2.0 · Animated changes

- [ ] Give marks stable identities through inserts, removals and reordering. Interpolate updates, compatible chart types, axis ranges and ticks, with explicit fallbacks for incompatible geometry.
- [ ] Add staggered entrances, line tracing, moving tooltips and per-property timing. Replay or reverse a transition from its current values. Verify hit testing, export and reduced motion mid-transition.

### moi-charts 1.3.0 · Data-driven styling

- [ ] Resolve a constant, indexed style or function against sample, segment and interaction state. Cover rising and falling lines, individual bars, corner radii and hover, selection and disabled states.
- [ ] Add image and vector markers, patterns and multiple gradient stops. Define export fallbacks, test color contrast and measure the extra cost of resolving styles.

### moi-charts 1.4.0 · Inspection and navigation

- [ ] Add pointer-following tooltips with rich view content, edge avoidance, selectable anchors and crosshairs with axis labels. Keep touch, keyboard and screen-reader access equivalent.
- [ ] Support rectangular selection and drag-to-zoom with reset, gesture arbitration and accessible controls. Add legend placement, wrapping, filtering and ordering.

### moi-charts 1.5.0 · Chart composition

- [ ] Support nested rings, configurable radial axes, floating bars, named stack groups, stacked areas and fills between curves. Include confidence intervals and separate positive and negative baselines.
- [ ] Bind series to named independent axes. Bring explicit gaps and optional maximum spans to declarative lines. Check hidden groups, raw export, localization and narrow layouts.

### moi-charts 1.6.0 · Chart extensions

- [ ] Define a versioned controller contract for data validation, geometry, drawing, interaction, accessibility, animation and export. Specify lifecycle ordering, cancellation, error isolation and cleanup.
- [ ] Prove the contract with an independently packaged chart using only public APIs. Keep existing declarations valid and extensions optional.

### moi-charts 1.7.0 · Rendering and frame pacing

- [ ] Compare an empty control with linked and streaming charts on Direct3D, SDL GPU and Android hardware. Separate scheduling, CPU preparation, rendering, presentation and input latency.
- [ ] Bound allocations, cache unchanged geometry and update only affected ranges. Set device-specific 60 and 120 Hz budgets and test memory over long runs. Record refresh rate and renderer.

### moi-charts 1.8.0 · Specialized visualizations and dashboards

- [ ] Exercise the extension contract with treemaps and Sankey diagrams. Add coordinated filtering, shared cursors, linked zoom and drill-down examples.
- [ ] Make each addition searchable and editable in Studio. Test large inputs, readable alternatives, phone layouts and export before publishing examples.

## Typography and interactive charts

### moi 2.6.0 · Text clarity and font selection

Motion exposed fuzzy labels at fractional positions and weight requests made against a single regular file. Improve type for every application while keeping chart policy in the package.

- [x] Keep ordinary glyph masks at native resolution. Compare whole and fractional origins on Android and Windows, preserve transformed artwork and benchmark release measurement and drawing.
- [x] Share explicit font faces across themes, editing, fitting and canvas painting. Keep existing paths and system fonts working. Cover invalid inputs, fallback weights, examples, API contracts and both editors.
- [x] Map custom slider tracks to irregular stops while preserving ordinary keyboard steps.

### moi-charts 0.4.0 · Interactive time series

- [x] Plot irregular numeric or timestamped XY datasets on configurable axes. Break lines at missing readings and support linear, stepped and monotone interpolation.
- [x] Share inspection across plots. Preview on hover, scrub horizontally on touch, pin points, use the keyboard and preserve vertical scrolling. Show legible units, timestamps and density-aware markers.
- [x] Give Motion linked heart rate and energy charts with meaningful simulated data, expanded inspection and a dense sampling mode. Test accuracy, responsive presentation, accessibility and performance.

[Motion 0.4.0](https://github.com/moi-meta/moi-charts/tree/v0.4.0/gallery) compares 37 one-minute readings with 433 five-second readings over a simulated 36-minute run. The [lookup benchmark](https://github.com/moi-meta/moi-charts/blob/v0.4.0/tests/benchmark.ss) measures nearest-time selection separately from rendering. On Windows x64 with Chez 10.4.1 and a Xeon E-2176M, two runs at 100,001 timestamps took 148 and 248 ns per query, averaging less than one Scheme byte allocated per query.

### moi 2.7.0 · Multi-touch input

Motion needs to distinguish a two-finger pinch from a scrub without each chart, map or drawing surface intercepting native events. Keep input in the shared host and view tree. Keep zoom limits and data selection in the application.

- [x] Track concurrent contacts by device and finger in logical coordinates, bound active state and clear it on cancellation or backgrounding.
- [x] Offer opt-in local touch streams with independent capture and two-finger pinch gestures with moving centers. Preserve ordinary controls, keyboard access, single-finger scrolling and mouse input.
- [x] Test transforms, focus loss, stale contacts, reordered or removed targets, finger replacement, scrolling and duplicate input. Add deterministic replay, release probes, performance measurements and help in both editors.
- [x] Publish the signed SDK first. Motion uses the SDK directly without bundling native gesture code.

[Release probes](tests/integration/multitouch.ss) injected two SDL contacts sharing the same low 32 bits. Windows x64 and the Android x86_64 emulator recognized the pinch and accepted a fresh tap after cancellation. Over 10,000 synthetic moves, view dispatch averaged 1.22 µs on Windows and 10.81 µs on the emulator, allocating 608 Scheme bytes per move. These figures exclude display latency. Android ARM64 was build-checked. Physical touchscreens and trackpads still need hands-on testing.

### moi-charts 0.5.0 · Data exploration

- [x] Add zoom, pan, pinch, range selection, annotations, reference lines and independent axes. Preserve the selected data coordinate across viewport changes.
- [x] Support bounded streaming updates and adaptive reduction with spike preservation. Measure frame pacing and allocations while new data arrives.

[Motion 0.5.0](https://github.com/moi-meta/moi-charts/tree/v0.5.0/gallery) shares one selected instant across two windows. The [release stream benchmark](https://github.com/moi-meta/moi-charts/tree/v0.5.0/tests/stream) retained 256 readings at 60 requested updates per second. Across 180 intervals on Windows x64, the 95th percentile between paint callbacks was 18.11 ms on Direct3D 11 and 29.29 ms on SDL GPU with Direct3D 12. On the Android x86_64 emulator with OpenGL ES, the median and 95th percentile were 21.65 and 38.23 ms. These are emulator results. Investigate GPU pacing separately from data reduction.

### moi-charts 0.6.0 · Declarative charts and shared interactions

Compose a chart from series, axes and interaction options. Keep application state in the reducer and the chart implementation in the package. Existing timeline and painter users can adopt composition one chart at a time.

- [x] Add pie, doughnut, radar, polar area, scatter, bubble, mixed line and bar plots. Support grouped, horizontal and signed bars.
- [x] Share themes, tooltips, keyboard and touch inspection, accessible legends and interruptible visibility transitions. Verify reduced motion, narrow layouts and both editors.
- [x] Expand Motion with nutrition, fitness, performance, recovery and training zones. Test hit accuracy, invalid input and visual regressions. Benchmark chart preparation and rendering separately.

[Motion Insights](https://github.com/moi-meta/moi-charts/tree/v0.6.0/gallery) exercises [declarative composition](https://github.com/moi-meta/moi-charts/blob/v0.6.0/README.md#compose-a-chart) on moi 2.7.0. The Windows x64 release benchmark rebuilt 32 signed bars and a 32-point monotone curve, a second axis, tooltip, selection and legend at 60 requested updates per second. Mean construction took 1.41 ms on Direct3D 11 and 1.23 ms on SDL GPU. Across 180 intervals per renderer the 95th percentiles between paint callbacks were 17.66 and 18.03 ms. Allocation averaged 686 and 716 kB per paint respectively. This workload differs from the 0.5.0 streaming test. Its results leave the streaming performance investigation open.

On the Android 15 x86_64 emulator with SwiftShader, the mixed release benchmark took 7.01 ms on average to construct each chart. The median paint interval was 35.22 ms and the 95th percentile was 77.07 ms. Of 180 intervals, 146 exceeded 25 ms. Allocation averaged 683 kB per paint. Measure on a physical Android device before drawing conclusions about phone performance.

### moi-charts 0.7.0 · Scales and customization

Reduce the calculations applications repeat when switching units, time spans and screen sizes.

- [x] Choose attractive tick intervals and automatic bounds across linear, logarithmic, categorical and calendar-aware time scales. Support explicit overrides.
- [x] Configure gridlines, ticks, labels, point shapes, dashed strokes, gradient fills and per-dataset styles. Avoid collisions with large type, RTL and localized labels.
- [x] Accept custom tooltip views, animation duration and easing. Keep keyboard alternatives and reduced motion.

[Motion 0.7.0](https://github.com/moi-meta/moi-charts/tree/v0.7.0/gallery) adds **Insights → Volume**. It compares real UTC months and effort durations on a log axis. The [scale and styling guide](https://github.com/moi-meta/moi-charts/blob/v0.7.0/README.md#scales-and-styling) covers explicit bounds, measured labels, independent axes, gradients, markers, dashed lines and a custom view that follows committed selection. Pointer previews stay local to the plot. Tests cover pre-1970 dates, leap years, RTL hit testing, enlarged Persian labels, manual windows and reduced motion.

[Windows release measurements](https://github.com/moi-meta/moi-charts/blob/v0.7.0/README.md#scale-and-style-benchmarks-in-070) alternate the 0.6.0 and 0.7.0 mixed fixtures with a styled variant. Across three runs, median P95 paint intervals on Direct3D 11 were 17.65, 17.62 and 17.45 ms respectively. SDL GPU measured 30.04, 30.39 and 30.26 ms in the same order. The mixed chart allocated about 3% more per paint. Keep GPU timing and allocation work in 0.9.0. On the Android 15 x86_64 emulator with SwiftShader and OpenGL ES, the styled run measured 37.03 ms P95 across 180 paints and averaged 4.83 ms per chart preparation. Physical Android performance still needs measurement.

### moi-charts 0.8.0 · Extensions and export

Let packages and applications add domain-specific visualizations without copying the interaction or layout engine.

- [x] Document custom scales, renderers, interaction strategies, drawing hooks, data labels, overlays and richer annotations. Expose programmatic inspection and selection.
- [x] Export PNG, SVG and CSV. Test dimensions, clipping, fonts, escaping and accurate raw values independently of visual reduction.

[0.8.0](https://github.com/moi-meta/moi-charts/releases/tag/v0.8.0) shares a prepared chart between the view, hit testing, inspection and export. Motion encodes on a worker and lets the user choose a document. SVG keeps Unicode text. The built-in PNG mask covers Latin-1. Supply a shaped mask for other scripts. Export CSV for full observations including hidden series.

### moi-charts 0.9.0 · Advanced visualization and performance

Use representative financial, statistical and monitoring workloads to identify where large datasets need different algorithms.

- [x] Add candlestick and OHLC plots, heatmaps, histograms, box-and-whisker and waterfall charts.
- [x] Exercise million-point datasets, incremental streaming geometry and linked dashboards with shared zoom and selection.
- [x] Measure allocations, input latency and frame pacing across renderers, including the SDL GPU regression recorded above.

[0.9.0 measurements](https://github.com/moi-meta/moi-charts/blob/v0.9.0/README.md#live-data-benchmarks-in-090) on Windows x64, Xeon E-2176M, Chez 10.4.1 reduced a million indexed points to 320 columns in 2.75 ms per window. Appends to a full 65,536-sample ring averaged 113 ns. Two linked charts took 17.91 ms P95 between paint callbacks on Direct3D 11 and 30.50 ms on SDL GPU. A changing label alone also reached 30.50 ms on SDL GPU in that run. Timing varies by session. Keep the label control and investigate runtime scheduling separately. Pointer queries and timer-to-paint costs do not measure physical input-to-display latency.

### moi-charts 1.0.0 · Stable public API

- [x] Freeze the documented API after migration trials. Publish compatibility rules, examples, interactive guides and complete editor reference entries.
- [x] Require accessibility checks with assistive technology, cross-platform visual regressions and repeatable performance budgets on release builds.

[1.0 contracts](https://github.com/moi-meta/moi-charts/blob/v1.0.0/README.md#using-1x) protect 100 names across the chart, scale and output libraries. The 0.1.0 through 0.9.0 galleries compiled with the stable package and ran 114 cases in temporary copies. Motion has nine interactive guides and 42 Windows baselines. Platform tests check rasterized regions, bidirectional selections and accessibility. An isolated Orca session checks focus, updated descriptions, legend toggles and the empty state without speech. Physical phone performance and human listening checks remain separate.

The [release fixture](https://github.com/moi-meta/moi-charts/blob/v1.0.0/README.md#release-checks-in-100) passed all eight Windows runs on the final ZIP. Linked charts measured 18.22 ms P95 on Direct3D 11 and 29.87 ms on SDL GPU. The maximum measured P95 among the prepared pointer workloads was 284 µs. The 40 ms interval budget detects regressions on this host. It does not imply 60 FPS.

## moi 2.5

### 2.5.0 · Vector graphics and local pointer input

The Motion dashboard revealed two gaps. The gauge approximated edge coverage with two solid bands and the chart only knew which column was selected. Put geometry, input and rendering in the SDK so map, drawing and dashboard apps can share them. Keep chart data, tooltips and selection policy in the package.

- [x] Antialias polygon boundaries and draw continuous native strokes with selectable caps and joins. Subdivide arcs and cubic curves according to their projected size.
- [x] Provide local pointer coordinates, opt-in repaint on motion within one node and coordinate-aware taps. Preserve scroll arbitration, clipping, capture, keyboard activation and accessibility.
- [x] Add reusable geometry hit tests, a working example, shared VS Code and Zed help, pixel and interaction regressions, and a release benchmark.

### moi-charts 0.3.0 · Interactive inspection

- [x] Use moi 2.5 strokes, arcs and antialiased fills in place of overlapping segments and the simulated gauge edge.
- [x] Preview data without changing selection, inspect individual stack segments, distinguish tap from drag, and support custom tooltip text. Demonstrate linked selection in Motion and check both themes, RTL, keyboard, reduced motion and narrow screens.

The [0.3.0 package](https://github.com/moi-meta/moi-charts/releases/tag/v0.3.0) followed the SDK release. [Motion](https://github.com/moi-meta/moi-charts/tree/v0.3.0/gallery) includes replay tests for [point inspection](https://github.com/moi-meta/moi-charts/blob/v0.3.0/gallery/tests/baselines/inspect-0.png) and [stacked layers](https://github.com/moi-meta/moi-charts/blob/v0.3.0/gallery/tests/baselines/inspect-1.png). The [renderer benchmark](docs/testing.md#vector-regression-and-benchmark) measures submission cost independently of the [sample reduction benchmark](https://github.com/moi-meta/moi-charts/blob/v0.3.0/tests/benchmark.ss).

## moi 2.4

### 2.4.0 · Opt-in package features

Android apps that use UDP should be able to opt into Wi-Fi multicast reception without installing a second package or requesting extra permissions by default. Keep the archive and SDK compatibility range verifiable independently of each project's selection.

- [x] Record a canonical feature array on each dependency. Accept comma-separated names in `moi add` and `moi update`, keep selections during upgrades, and support explicit reset. Check the entire archive and reject invalid selections before saving the project.
- [x] Select optional Scheme libraries, assets and native contributions in the resolver. Keep the base package requirements, compatible targets and ABI fixed. Use the same selection for offline restore, compilation, project API lookup, VS Code and Zed.
- [x] Move the Android Wi-Fi lease to `moi-network/multicast` in moi-network 0.2.0. Preserve the published standalone package for existing pins and document migration.
- [x] Test changing features in one project. Inspect enabled and disabled ARM64 and x86-64 release APKs for the service and both Wi-Fi permissions. Verify acquisition, pause, reacquisition and ordinary UDP on the Android 15 emulator.

Real multicast traffic, notification recovery and the Galaxy A34 performance comparison still belong to the Riviera verification below. Retain the game's original plugins until those checks pass.

## moi 2.3

### 2.3.0 · Canvas, input and native services

Riviera 0.10.1 runs on moi 2.2.0 with two app plugins, `riviera-device` and `riviera-lan`. They handle interruptions, rendering, input and local networking that other apps also need. Use Riviera as the first integration test. Give each capability an independent test and a clear [owner](docs/architecture.md#platform-and-package-boundaries). Core owns window, input, rendering and lifecycle contracts. Packages own optional platform features and vendor SDKs. The app keeps its rules, artwork and product decisions.

#### Verification record

The SDK keeps plugin ABI 2. `tests/viewport.ss` fills the LRU with 530 labels and measures one reupload of the ordinary atlas and zero with retention on Windows. The software replay checks intermediate popup frames and the Windows renderer suite exercises GPU and software resets. The Android distribution suite covers service and view coexistence, pause, resume, removal and flavor isolation on the x86-64 emulator and inspects both ARM64 release formats.

The [Windows comparison](docs/profile.md#riviera-on-windows-with-230) recorded 59.2 versus 59.3 application callbacks/s on the quieter repeat and a slowdown in the first pair under load. The [package guide](docs/libraries.md#optional-packages-for-23) tracks six independent releases. Android tests cover cancellation with a disposable placement and simulated audio focus. A live ad, real notification and Wi-Fi network remain device checks.

Riviera 0.11.0 passed 89 host tests and 27 screen checks. The moving achievement panel and its Back button now scale as one group. Only the reviewed entry frame changed. Both Android release ABIs built with the original plugins. The disposable x86-64 build rendered its menu after pause and resume on Android 15 (16 KiB pages, OpenGL ES). A UDP-only release requested only `INTERNET`. Desktop cursor tests cover scale, stale ticks, focus loss and reduced motion with a simulated window and real PNG decoding.

The Galaxy A34 comparison is deferred by request. Keep both Riviera plugins until that comparison is complete. Emulator runs and cross-compilation cannot establish display presentation rate, Wi-Fi behavior or notification recovery on the phone.

#### Canvas and interaction testing

Riviera's achievement dialog briefly flashed orange during a nested fade, and its Back button could appear before the panel. A screenshot taken after the animation misses both defects. Use this sequence to check compositing, shared geometry and replay together.

- [x] **Composite nested animations predictably.** Apply [panel opacity](docs/motion.md#sliding-a-panel) once to the finished group, including nested panels and clipped content. Test a dark dialog with a gold border and a moving button throughout entry, reversal and exit. Check for color bleed on accelerated and software renderers and document fallback behavior when a layer exceeds the memory budget.
- [x] **Simplify responsive canvas layout.** Let [canvas painters](docs/canvas.md) and controls share named bounds derived from anchors, insets, gaps and alignment. Test a bottom action bar flanked by status labels across window sizes, display scales, safe areas and right-to-left layouts. Keep hit targets aligned with the artwork as the layout changes.
- [x] **Record and replay interactions frame by frame.** Extend [screenshot tests](docs/testing.md#screenshot-tests) with timed input sequences and a deterministic clock. Support stepping through taps, drags, cancellations and interrupted animations. Report the first divergent frame with its input event, timestamp and expected, actual and difference images.
- [x] **Reuse a settled canvas layer without requiring a panel shader.** Riviera redraws a moving dialog over a static table. Its Android plugin caches that table because [backdrop capture](platforms/shared/rendering/effects.c) currently depends on panel shader support. Allow keyed reuse on ordinary SDL render targets. Invalidate on key, size, scale or renderer changes. Bound memory, avoid CPU readback and verify identical direct drawing when capture is unavailable.
- [x] **Keep frequently drawn images resident within a budget.** Riviera's felt, panorama and card atlas total 1,649,568 pixels, about 79% of the [shared texture budget](platforms/shared/rendering/media.c) before text or portraits. The game loads the felt separately to avoid repeated uploads. Add explicit image retention and release, account for memory, recover after renderer reset and measure uploads under cache pressure.

#### Window, input and diagnostics

- [x] **Coordinate movement sampling in the input router.** Riviera filters SDL motion before [moi samples scrolls and slider drags](platforms/shared/input/ui.c). Preserve enough movement to cancel a held button even when the pointer leaves and returns within one frame. Keep full paths for drawing. Replay rapid sliders, multiple fingers, focus loss and a cancelled press followed immediately by another tap.
- [x] **Resolve standard cursors from the active control.** Support pointer, hand, text, wait, grab and unavailable states with per-control overrides. Respect disabled controls, capture, window focus and touch input. Applications decide when a task is busy. A working button should remain clickable over a waiting screen.
- [x] **Let a window request a preferred refresh rate.** [Display queries](scheme/moi/display.sls) report a rate, but Riviera has to reapply its Android surface preference on resume. Handle surface replacement, unsupported requests and restoration of the system default. Test 60, 90 and 120 Hz requests independently of the app's update timer.
- [x] **Expose bounded, opt-in frame statistics.** Riviera counts draw callbacks before presentation. Offer frame intervals, percentiles, renderer identity, texture uploads, evictions and memory use without keeping an idle app awake. Distinguish application FPS from measured display presentation and missed deadlines. Report unavailable measurements explicitly. Reuse [profiling](docs/profile.md#understanding-the-trace) counters without shipping the live inspector.

#### Native services and existing packages

- [x] **Support keyed native services without a visual node.** Riviera mounts three invisible 1 × 1 [Android views](docs/native-views.md) for music, rewarded ads and a Wi-Fi multicast lock. The Bazaar, Myket and Google billing packages use the same workaround. Reuse channel identity and event delivery for configuration, pause, resume, replacement and disposal without layout, focus or accessibility bounds. Preserve plugin ABI 2. Test cancellation, late callbacks and activity recreation. Repainting must never repeat an external action.
- [x] **Extend `moi-adivery` with rewarded video.** Version 0.5.0 supports banners only. Riviera's `ClubReward` uses the same Adivery SDK 4.10.0, currently present in all six Android dependency locks. Share configuration and support explicit, individually identified requests, preparation, presentation, timeouts and cleanup. Simulate earned, skipped, failed, cancelled and duplicate replies. Deliver at most one terminal result per request. Keep chip amounts, profile eligibility and reward animation in the app. Verify that only the selected [distribution flavor](docs/distribution.md#distribution-flavors) includes the ad SDK.
- [x] **Extend `moi-playback` with configurable audio focus.** Version 0.6.0 abandons focus on temporary loss, so a notification can silence music until the next manual restart. Transfer the behavior of Riviera's `GameMusic` into an opt-in [playback policy](docs/services.md#audio-and-video). Support game and media usage, delayed focus, ducking and resuming at the same position. Verify that mute, explicit pause, permanent loss, backgrounding and disposal prevent an unintended restart. Share the playlist controller across platforms and keep short effects in `moi-sound`. Evaluate reusable queues, shuffle and repeat separately.
- [x] **Reuse `moi-crypto` for operating-system randomness.** Its `random-bytes` already covers the native entropy code in `riviera-lan`. Keep token formatting and bounded random selection in the application. Test range limits and random-source failure independently of socket availability.

#### New packages

- [x] **Create `moi-cursors` for custom desktop themes.** Riviera's native cursors follow the pointer independently of table rendering. Build on core cursor semantics with configurable image sheets, hotspots, frame timing, press, release and busy animations. Test reduced motion, scale changes, focus recovery, cleanup and system cursor fallback. Keep the artwork and game-specific timing in Riviera.
- [x] **Create `moi-network` 0.1.0 for local multiplayer and other LAN applications.** Use one package with separate libraries so file sharing and device controllers can reuse sockets without adopting a lobby protocol. Riviera's plugin has one global IPv4 socket, a fixed port and an implicit last sender. Give each socket its own lifetime and return the sender with each datagram so a later receive cannot redirect a reply. Keep the existing `moi/http` and `moi/websocket` APIs in core.
  - `moi-network/udp` provides nonblocking socket handles, configurable ports, bounded bytevectors, text helpers, explicit destinations, broadcast, multicast and structured errors.
  - `moi-network/interfaces` reports local interfaces and addresses as data so applications can offer manual connection when discovery is unavailable.
  - `moi-network/discovery` advertises and finds services in independent, cancellable sessions with timeouts. Hold the Android Wi-Fi multicast lock only while needed. Test two hosts, concurrent clients, loopback, filtered broadcasts and pause/resume.
  - Check [package isolation](docs/testing.md#packages-and-plugins) in release artifacts. A UDP-only app should include the required socket permissions and omit discovery code and multicast permissions. Use an optional companion plugin if the resolver selects native contributions only at package scope.

The broader package name leaves room for TCP, DNS, mDNS, connectivity monitoring and TLS through established libraries when applications need them. These are outside 0.1.0. Riviera retains the Igropyr room protocol, invitations, password checks, retry policy and private player snapshots.

#### Adoption and verification

- [x] **Migrate in independently testable steps.** Start with randomness, rewarded video event tests and audio focus. Define service lifetimes before moving rewarded ads and discovery, and cursor semantics before custom themes. Follow the [independent package workflow](docs/plugins.md#publishing-independently) with new versions, preserved pins, API help, examples and supported-target documentation. Verify builds with and without each optional provider.
- [ ] **Retire the two Riviera plugins only after parity checks.** Compare [release builds](docs/profile.md#comparing-builds) on Windows and a physical Galaxy A34. Record renderer, display mode, frame times and texture uploads for the same deals, dialogs and gestures. Check notification recovery, ad cancellation, animated cursors and two-client LAN play with discovery and manual join. Exercise Linux and macOS support in separate package probes and identify untested targets.

## moi 2.2

### 2.2.1 · Installer consent

- [x] Ask before changing one shell startup file or the Windows user PATH. Keep [session activation](docs/projects.md#sdk-locations) independent of that choice. Test piped installs, repeat installs and [Nix and Guix development shells](docs/linux.md#nix-and-guix).

### 2.2.0 · Motion, virtual layouts and developer tools

- [x] **Animate a panel and its controls together.** Extend [inherited layout motion](docs/motion.md#sliding-a-panel) with opacity, scale and rotation for a whole view subtree, including [custom painters](docs/canvas.md#scoped-drawing). Keep clipping, hit testing, focus and accessibility bounds aligned. Test a dialog whose Back button enters with the panel, including interrupted entry and reduced motion.
- [x] **Trace runtime failures to source.** Show the original `.moi` file, line and column for failing callbacks in development, including handlers and painters expanded from macros. Give [redacted release reports](docs/distribution.md#diagnosing-failures) an opaque location ID that developers can resolve offline with the matching build’s private source map. Test mismatched builds and keep source paths, messages and user data out of release logs.
- [x] **Add horizontal lazy lists and responsive lazy grids.** Extend [scrolling and virtualization](docs/ui.md#scrolling-and-virtualized-lists) with keyed items in both layouts. Mount only visible items plus a buffer. Verify animated jumps to an item, RTL scrolling, keyboard and accessibility navigation, and retention of the visible item when the column count changes.
- [x] **Render and compare screenshots in project tests.** Extend [headless screen tests](docs/testing.md#testing-an-app) to render canvas painters and controls offscreen with fixed dimensions, scale, fonts and animation time. Reuse `screen/pixel-differences` for tolerance checks. Save the expected, actual and difference images on failure and require an explicit action to update baselines.
- [x] **Refresh the visual inspector during a live session.** Feed the [interactive frame timeline](docs/development.md#trace-a-rebuild) from the running app. Let developers pause and resume updates while keeping the selected node in view. Show [frame phase timings](docs/profile.md#understanding-the-trace), draw calls and texture uploads together. Bound the sample history, avoid waking an idle app and keep the live inspector out of releases.

## moi 2.1

### 2.1.0 · Linux development environments

- [x] Document manual source builds for all desktop hosts. Supply a locked Nix flake and a Guix manifest for [Linux x64](docs/linux.md#nix-and-guix).
- [x] Discover the shell, compiler, host libraries and SDL backends from the active environment. Keep Ubuntu installations with only the OpenSSL 3 runtime working.
- [x] [Verify both package stores](https://github.com/moi-meta/moi/actions/runs/51283281759) with extracted release apps, native loaders, X11 rendering and font measurements on Linux runners. Full distribution desktops and Android cross-builds in these shells remain untested.

## moi 2.0

Keep [1.1.0](https://github.com/moi-meta/moi/releases/tag/v1.1.0) available for existing applications and source conversions. The 2.0 line makes a one-time exception to the 1.x deprecation waiting period. The current examples and packages already use the replacement APIs. Preserve immutable release records, app data, native plugin ABI 2 and operating system fallbacks.

### 2.0.0-alpha.1 · Remove obsolete SDK interfaces

- [x] Replace define-model and event-case with defstruct and the shared event matcher. Remove moi/model, the three UI forwarding libraries, the combined playback import and implicit media package selection.
- [x] Remove run-app, the legacy draw scheduler and implicit Scheme imports. Preserve permission callbacks, idle wakeups and explicit Chez entry points.
- [x] Retire obsolete shell and Python launchers, historical source converters, old option spellings and legacy readers from active SDK paths. Keep hash verification and historical release data.
- [x] Review the new public contract, align compiler, CLI and editor diagnostics, update migration guidance and test the SDK without depending on unpublished packages.

The [reviewed contract](api/2.0.0.scm) has 42 public libraries and 781 export rows. The [migration guide](docs/sdk-upgrades.md#moving-to-20) covers replacement APIs and SDK selection. All 24 existing package pins exclude this alpha. The [alpha release probes](https://github.com/moi-meta/moi/blob/v2.0.0-alpha.1/docs/testing.md#package-migration) used separate archives to exercise offline restore without changing the catalog.

### 2.0.0-beta.1 · Package migration

- [x] Publish [24 signed package releases](docs/sdk-upgrades.md#package-migration-table). Ship Spectrum before Swatches and Playback before mpv. Verify the signed source revisions, downloaded archive digests and exact dependencies. Keep Charts and Markdown in preview.
- [x] Update the SDK snapshot, offline reference, package READMEs and both editors. Restore all six package-dependent example manifests on Windows and both Android ABIs without compiling apps. Rehearse indirect upgrades and failed rollbacks.
- [x] Exercise media provider isolation, banner placement, retry and removal, billing commands and late replies. Verify all four store combinations in release builds for ARM64 and x86-64, including emulator launch, pause and resume. Simulate store events without purchases or live ad requests.

The [SDK 2 index](https://moi-meta.github.io/moi-registry/registry-sdk2.json) retains all 105 earlier records. The 24 new ranges admit beta.1, the named rc.1 and stable 2.x. SDKs 0.85 through 1.1 reject that range syntax, so the [previous index](https://moi-meta.github.io/moi-registry/registry-v2.json) stays unchanged. See [release probes](docs/testing.md#package-migration) and [the verified inputs](tests/fixtures/packages-200-beta1.json).

### 2.0.0-rc.1 · Release validation

- [x] Freeze [1,080 contract rows](api/2.0.0.scm) and document the only switch removal since beta. Check drift in the compiler, CLI, packages and both editor clients. Keep the stable installer on 1.1.0.
- [x] Audit the SDK and 24 package checkouts for retired modules, old plugin interfaces and stray outputs. Reproduce each package ZIP from its signed revision. Check the version and digest for all 24 active API pages. Keep the 105 earlier pins immutable.
- [x] Remove the schema 1 documentation converter, superseded inventories and old mascot signing switch and the pre-0.81 CMake cache migration. Reuse archived reference entries by exact identity. Reject release ZIPs containing local caches, bytecode, signing files or build artifacts.
- [x] Check [Windows and Android release upgrades](docs/testing.md#production-validation), package isolation and foreground repaint. Run Linux and both preview Mac desktop suites on GitHub runners. Exercise the clean Windows installer and a GitHub-built Android starter on an API 35 emulator. Keep example builds manual.
- [x] Compare launch, idle, rendering and allocations with [six paired release runs](docs/testing.md#release-comparison-for-20-rc1). Text scrolling stayed near 60 FPS. Both versions missed the frame budget on the artwork stress test.

RC1 uses the [same package pins as beta.1](docs/sdk-upgrades.md#package-migration-table). The [Windows and Android](https://github.com/moi-meta/moi/actions/runs/51024454545), [Linux](https://github.com/moi-meta/moi/actions/runs/51026340193), [macOS](https://github.com/moi-meta/moi/actions/runs/51024454356) and [clean install](https://github.com/moi-meta/moi/actions/runs/51024456262) checks exercise separate parts of the candidate. A [clean Android rerun](https://github.com/moi-meta/moi/actions/runs/51026596975) recovered from a Maven Central rate limit. Physical Android performance remains unmeasured for RC1.

### 2.0.0 · Stable SDK

- [x] Cache filtered thumbnails at device scale without changing the source size or pixel limit. Test repeated draws, zoom, full-resolution crops and renderer reset. The [paired 10,000-row benchmark](docs/testing.md#stable-20-artwork-scrolling) reduced uploads from 1,209 to 66. Repeated scrolling ran at about 60 FPS. Cold PNG decoding remains synchronous.
- [x] Repeat clean installs, upgrades, package migration and editor checks. Exercise Windows GPU rendering, Linux, both preview Mac architectures, ARM64 Android packaging and x86-64 Android 11 and 15 emulators. Include the examples in [temporary validation](https://github.com/moi-meta/moi/actions/runs/51060201574) and check [ARM64 packages](https://github.com/moi-meta/moi/actions/runs/51064274220). Physical Android GPU and unplugged energy measurements are outside this run.
- [x] Fix stale Android keyboard modes after Back. Test switching fields with the keyboard open and dismissed in a release build. Verify the emulator renderer fallback and guard the Windows Android benchmark against staging path changes.
- [x] Audit the final SDK tree, all package repositories and extracted archives again. Remove any remaining obsolete entry points, adapters, generated clutter and unused files. Keep rejection tests, actionable diagnostics, live OS support, user data migrations and immutable release history.
- [x] Publish the [SDK and signed checksums](https://github.com/moi-meta/moi/releases/tag/v2.0.0), [versioned reference](https://moi-meta.github.io/moi/v2.0.0/) and [migration guide](docs/sdk-upgrades.md#moving-to-20). Promote the stable installer after validation. Preserve signed 1.x releases and keep example downloads manual.

## After 1.0

Maintain Windows x64, Android and [Linux x64](docs/linux.md) as stable targets. Keep [macOS](docs/macos.md) in preview until distribution and native desktop validation are complete. On the 1.x line preserve the reviewed 1.0 application language, public interfaces and plugin ABI 2. Use [application validation](#application-validation) to prioritize fixes and compatible additions. See also [deferred work](#work-deferred-beyond-10).

### 1.1.0 · Documentation and API discovery

Developers should be able to choose a library and understand its public interface before installing it. The [published reference](https://moi-meta.github.io/moi/v1.1.0/) covers 1,053 SDK entries and 190 current package exports. The [registry](https://moi-meta.github.io/moi-registry/) matches each overview to its version and archive digest.

- [x] Generate a searchable GitHub Pages reference and offline HTML from public SDK declarations and verified package archives. Include permanent symbol links, version selection, platform support, guides and examples.
- [x] Extend the shared reference used by VS Code, Zed and the CLI with parameter types, defaults, errors, lifecycle, platform notes, related declarations, source links and version history. Keep older metadata readable.
- [x] Add offline package discovery and exact lookups with `moi api list`, `show`, `search` and `open`. Prefer restored project pins over the bundled catalog.
- [x] Migrate all 24 packages and the examples that pin them. Keep earlier archives and checksums intact. Show version-specific exports in the registry and link each README to its reference.
- [x] Check coverage, signatures, examples, escaping, repeatable generation, installation and migration. Give third-party authors the same publication checks.

### Android navigation

- [x] Route committed Android Back through existing view and navigation actions. Leave Back to Android at the first root and keep keyboard and modal handling ahead of page navigation. See the [1.0.1 release notes](CHANGELOG.md) and [Android Back checks](docs/testing.md#android-back).
- [ ] Evaluate interactive predictive Back for a separate 1.x minor. On API 34+, use `OnBackAnimationCallback` to feed gesture start, progress, cancellation and commit into the existing navigation transition. Associate the gesture with the current visit and the physical edge, independently of RTL. Coalesce progress to one update per frame. Coordinate with the in-app drag, restore on cancellation, and continue from the preview on commit without a second pop or entry animation. Cancel stale previews on route replacement, modal presentation, focus loss or interruption. Preserve IME priority, reduced motion and system previews at the root. Measure frame pacing and test both edges and interrupted drags before stabilizing any public API.

## Original prototype

**First milestone** — An ARM64 Android APK displays `Hello from Chez Scheme!` through SDL3. Change only the greeting in Scheme, rebuild, and verify that the new text appears. That second run proves the packaged Scheme code controls the screen.

## Implementation status

The first milestone passed on Android 11 emulators on 12 December 2026. The ARM64 APK ran with ARM translation. The x86-64 build ran directly on the emulator. Both survived repeated cold starts and pause/resume tests. The [project guide](docs/projects.md) covers the current generator and build commands.

The maintainer confirmed the demo, vibration and sensors on a physical phone. The [stability report](docs/stability.md) covers cold starts, memory, process death, real permission dialogs, hosted builds and 16 KiB emulator tests. Physical 16 KiB hardware remains unverified.

## 0.2.0 · Core framework

The public [Scheme libraries](scheme/moi.sls) link at build time. [State, events and effects](docs/runtime.md) defines the model lifecycle, queued dispatch, active-time timers and error reporting. The [project generator](README.md#create-a-project) includes a separate model library and its tests. This milestone used a Windows PowerShell CLI. The current [toolchain](docs/toolchain.md) runs in Chez Scheme.

## 0.3.0 · Rendering and layout

- [x] SDL3 renderer selection, backend and texture capability queries, and a software fallback.
- [x] Unicode text shaping and measurement with system fonts and project fonts.
- [x] Rounded rectangles, single-contour polygon paths and two-stop gradients.
- [x] Project asset packaging, PNG drawing and binary loading with a bounded texture cache.
- [x] Responsive constraints, alignment, rows, columns and stacks in [pure Scheme](docs/layout.md).
- [x] Scoped clipping, translation, scale, rotation and opacity on the [canvas](docs/canvas.md).
- [x] Stable sibling keys for hit testing and interpolation across layout changes.
- [x] Display scaling, safe-area queries and matching input coordinates.

## 0.4.0 · Declarative UI

- [x] Compose [views](docs/ui.md) from Scheme functions and immutable element descriptions.
- [x] Reconcile by parent, key and kind. Preserve interaction state when siblings move.
- [x] Provide labels, buttons, checkboxes, controlled single-line fields and custom canvas painting.
- [x] Route primary-pointer presses, drag, cancellation and long press through the existing update loop.
- [x] Traverse controls with Tab and Shift+Tab. Commit Unicode text and display IME composition.
- [x] Publish virtual Android accessibility nodes and Windows MSAA children. Queue assistive actions on the SDL thread.
- [x] Exercise the model, tree, generated project, Windows accessibility interface and Android form.

## 0.5.0 · Motion

- [x] Sample [tweens and springs](docs/motion.md) using elapsed foreground time and carry velocity across spring interruptions.
- [x] Animate the bounds of keyed controls. Use the same geometry for painting, pointer input, keyboard placement and accessibility.
- [x] Bind scalar values to painters. Follow a drag immediately and spring back on release.
- [x] Respect reduced motion on Windows and Android. Stop requesting frames when motion ends.
- [x] Test frame-rate independence, gesture interruption and the live UI scheduler on both platforms.

## 0.6.0 · Moi design system

- [x] Ship [Night, Day and High Contrast](docs/themes.md) with replaceable colors, typography, spacing, shapes and motion.
- [x] Resolve themes by subtree and preserve control identity, focus, composition and pointer capture during live switches.
- [x] Use the resolved font in text measurement, control drawing and caret positioning.
- [x] Offer solid panels and opt-in tinted glass with opaque fallbacks for software rendering, disabled transparency and insufficient contrast.
- [x] Exercise the [Theme studio](examples/themes.moi), Windows pixel tests and Android theme changes, including accessibility focus.

## 0.7.0 · Scheme macros and Daybreak

- [x] Generate immutable records with named updates and check field names at expansion time.
- [x] Match event shapes and construct conditional effects in order.
- [x] Group modifiers and canvas operations, compose keyed children and declare reusable components.
- [x] Use the new forms in the generated starter, mascot demo and [Daybreak](examples/daybreak).
- [x] Verify layout, accessibility, rendering and persisted data on Windows and Android.

## 0.8.0 · SDL GPU migration

- [x] Add an SDL GPU renderer alongside the existing SDL renderer. Keep the public Scheme drawing API stable.
- [x] Compare startup, peak memory, frame intervals and visual output on Windows and an Android emulator. Include Daybreak’s calendar and editor.
- [x] Repeat the [comparison](docs/renderer.md#0300) on a physical Android phone.
- [x] Exercise shader effects, simulated device loss and fallback rendering with no suitable GPU driver.
- [x] Keep the new backend opt-in based on the [renderer results](docs/renderer.md).

## 0.9.0 · Hot reload

- [x] [Watch Scheme files](docs/development.md) and reload changes to views and update functions in a running development build on Windows and Android.
- [x] Preserve the model and keyed UI state across compatible edits. Offer a restart when the model changes incompatibly.
- [x] Keep the last working version running if compilation fails and show the error to the developer.

## 0.10.0 · REPL and developer tools

- [x] Connect an [interactive Scheme REPL](docs/development.md#repl-and-inspector) to a running development build to inspect app state and evaluate expressions.
- [x] Add a UI inspector for the live element tree, layout bounds and focus.
- [x] Verify that release builds exclude the reload service, REPL and inspector.

## 0.11.0 · Native services

- [x] Provide [app-private](docs/services.md) file and directory operations with binary and text I/O and atomic replacement.
- [x] Support [persistent SQLite databases](docs/services.md#sqlite-databases), parameter binding, transactions, schema migrations and typed records.
- [x] [Enumerate cameras](docs/services.md#camera), request access, preview frames and save a photo. Report denial, disconnection and unavailable hardware.
- [x] [Expose peripherals](docs/services.md#clipboard-and-controllers) through portable modules, including gamepads, clipboard access, battery, sensors and haptics.
- [x] [Exercise the services](docs/services.md#verification) on Windows and Android, including lifecycle changes, cleanup and error handling.

## Milestone history from 0.12.0 through 0.71.0

Exercise each feature in an application and in focused tests. Keep Scheme in control of the model, preserve the current APIs where possible and keep app projects free of platform glue. Match [test suites](docs/testing.md) to affected targets. Record release results separately for native hardware, emulators, translated runs and hosted runners.

### 0.12.0 · Scrolling and virtualized lists

- [x] Add vertical and horizontal viewports with direct manipulation, interruptible momentum, spring overscroll and reduced motion.
- [x] Route wheel, trackpad, keyboard and accessibility actions. Resolve competing gestures and clip input, painting and semantics together.
- [x] Preserve positions across updates, expose programmatic scrolling and mount only visible rows plus a buffer for 10,000 items.
- [x] Replace Daybreak’s manual task paging with the framework list.

### 0.13.0 · Text editing

- [x] Support multiline fields, cursor placement by touch, selection handles, copy, cut, paste, select all, undo and redo.
- [x] Add password fields, numeric and email input modes, validation and error states.
- [x] Edit by grapheme and support bidirectional text and RTL layouts. Exercise Persian and Arabic input on both platforms.

### 0.14.0 · Navigation

- [x] Add screen stacks, tabs, Back handling, interactive swipe to return and deep links.
- [x] Animate screen and shared element transitions and provide reusable modal dialogs and bottom sheets.
- [x] Restore screen state across navigation and process restarts.

### 0.15.0 · Asynchronous work and networking

- [x] Deliver worker results as effects on the SDL thread with cancellation, deadlines and progress.
- [x] Support HTTP, HTTPS, JSON and WebSockets with repeatable local integration tests.
- [x] Keep database operations off the frame path with an asynchronous API.

### 0.16.0 · Fine-grained reactivity

- [x] Add opt-in signals, computed values, dependency tracking, batched updates and memoized components alongside immutable models.
- [x] Rebuild affected subtrees selectively. Inspect dependencies and measure component costs in a live session.

### 0.17.0 · Components

- [x] Add switches, radio buttons, sliders, dropdowns, date and time pickers, and search fields.
- [x] Compose cards, drawers, tabs, navigation bars, split views, responsive grids and bottom sheets.
- [x] Provide dialogs, toasts, snackbars, progress indicators, tooltips, skeletons and loading states.
- [x] Share keyboard and accessibility behavior across custom appearances and the default theme.

### 0.18.0 · Graphics

- [x] Add backdrop blur, glass surfaces and GPU shadows with affordable fallbacks.
- [x] Support SVG, advanced gradients, masks, compositing, custom shaders, image transformations and animated images.
- [x] Keep SDL GPU optional and compare rendering quality, resource use and frame times.

### 0.19.0 · Production builds and distribution

- [x] Support `moi build MyApp --release`, `moi build MyApp --release --target windows` and `moi package MyApp --format aab`.
- [x] Provide app-specific signing, independent versions, custom Windows executable names and console-free desktop packaging.
- [x] Add release optimization, crash diagnostics and dependency and package management.

### 0.20.0 · Profiling and optimization

- [x] Integrate `moi profile MyApp` with the developer tools. Report frame times, memory, GC pauses, rebuilds, layout, drawing and startup costs.
- [x] Use repeatable traces to identify bottlenecks, optimize them and catch regressions.

### 0.21.0 · Reusable APIs and macros from Sona

- [x] Review [Sona](examples/sona) for patterns other apps could use, including interruptible sheets and dialogs, scrolling titles, gesture handling and cancellation of background work.
- [x] Compare each candidate with [existing moi APIs](docs/runtime.md#choosing-a-helper). Move broadly useful behavior into the appropriate core library, keep media dependencies optional and leave player-specific decisions in Sona.
- [x] Add hygienic Scheme macros for repeated tasks such as coordinating timers and effects or composing animated controls. Document each with a before-and-after example.
- [x] Adopt the new APIs in Sona and exercise them in [Characters](examples/characters) and [Daybreak](examples/daybreak). Test expansion errors, interrupted transitions, reduced motion and keyboard input on Windows and Android.

### 0.22.0 · Opt-in Clojure-inspired syntax

- [x] Provide `(moi syntax)` as an explicit import. Expand hygienic macros into existing Chez Scheme and moi forms. Keep the standard reader, existing imports and ordinary Scheme code working unchanged.
- [x] Add `def`, `defn` and `fn` with bracketed parameter lists, optional docstrings and multiple arities. Use `case-lambda` for arity dispatch and make docstrings available in the REPL.
- [x] Support nested destructuring in function parameters and local bindings. Specify how to bind list and vector elements, remaining values and named model fields. Evaluate each source expression once.
- [x] Add `defstruct`, `defmodel`, `defview` and `defevent` for immutable records, models, views and event handlers. Reuse moi’s existing field checks, component identity and event semantics.
- [x] Provide the threading macros `->`, `->>` and `as->` and conditional bindings `when-let` and `if-let`. Document how Chez reads brackets and how to mix both styles in one library.
- [x] Publish equivalent examples in standard Scheme and `(moi syntax)`. Test both against the same behavior on Windows and Android, including macro hygiene, malformed patterns and ambiguous arities.
- [x] Compare the opt-in syntax with the original [Sona](examples/sona) player and verify equivalent playback.

### 0.23.0 · Native packages and optional media backends

- [x] Extend the [Scheme package manager](docs/libraries.md) with native packages. Keep existing source packages working. Support adding and removing dependencies through the CLI, pin versions and SHA-256 digests, and resolve only the current platform and ABI.
- [x] Specify a declarative manifest for native libraries, Scheme bindings, SDK compatibility, permissions, dependencies and license notices. Validate archives and conflicts before building. Avoid arbitrary install scripts.
- [x] Move the libmpv integration into an independently versioned first-party package. Use Sona as the first consumer, keep the platform playback API usable on its own and document migration for existing projects.
- [x] Test installation, cache reuse, upgrades, removal and live development on Windows and Android. Verify that unrelated apps download and ship no optional codecs and that a missing or invalid dependency fails with an actionable diagnostic.

### 0.24.0 · Plugin authoring and publishing

- [x] Scaffold Scheme, UI and native packages. Document the versioned C interface, lifecycle, event handling, drawing, cleanup and platform-specific sources.
- [x] Build a second native package outside the media stack and a reusable UI package. Exercise both in a real app on Windows and Android.
- [x] Validate and assemble reproducible publishing artifacts with a license, README and SHA-256 digest. Support installation from a local archive, HTTPS or a versioned GitHub release. Document how third parties publish independently.

### 0.25.0 · Package discovery and registry

- [x] Publish a versioned, searchable package index with SDK compatibility, supported targets, documentation, sources, licenses and immutable release pins. Allow independent registries.
- [x] Add CLI search, package details and installation by name or exact version. Resolve dependencies, check for conflicts and support explicit upgrades while keeping builds reproducible offline.
- [x] Publish browsable package documentation and a contribution guide. Test a new project from discovery through installation, build, update and removal on Windows and Android.

### 0.26.0 · Record access and field patterns

- [x] Prepare shared record reads for the application frontend. Read nested fields across library boundaries, evaluate each receiver once and report missing fields without exposing opaque records.
- [x] Extend the existing pattern macros with explicit field aliases and test nested patterns, rest bindings, collisions and compatibility with published Scheme code.

### 0.27.0 · Unified moi language specification

The [language specification](docs/language.md) builds on the [existing macros](docs/syntax.md) and keeps Chez Scheme as the native compiler and runtime. The [executable examples](tests/language) cover the program and library boundary.

**Readability is a design criterion for every new form.** Compare equivalent examples side by side. A reader new to Lisp should be able to identify where a value comes from, what appears on screen and which event an interaction sends. Prefer the simpler spelling when extra syntax obscures those answers.

- [x] Specify the application vocabulary and imports. Use `.moi` for new application code, `.sls` for Scheme libraries and `.ss` for scripts and legacy applications. Share procedures, records, values and events across the boundary. Keep framework internals in idiomatic Scheme.
- [x] Define one spelling for each declaration. Retain shared forms such as `let`, `if`, `cond`, `case`, `when`, `unless`, `and`, `or`, `map` and `filter`. Cover docstrings, multiple arities, threading, conditional bindings, immutable updates and event dispatch.
- [x] Specify compile-time errors for replaced forms in application source, including nested definitions. Provide equivalent functionality before retiring a spelling. Report the original file, line, column and suggested replacement.

| Purpose | moi application form | Scheme form to diagnose |
| --- | --- | --- |
| Values and named functions | `def`, `defn` | `define` |
| Anonymous and multi-arity functions | `fn`, multi-arity `fn` or `defn` | `lambda`, `case-lambda` |
| Records and immutable models | `defstruct`, `defmodel` | `define-record-type`, `define-model` |
| Views and event handlers | `defview`, `defevent` | `define-component`, `event-case` in handler definitions |

#### Namespace qualification

- [x] Choose one separator for imported names in `.moi` files. Compare `ui/button`, the existing `ui:button` convention and `ui::button` in the same view. Try `(ui/button task.title (key task.id) (on-click (list 'open task.id)))` to judge how easily readers can distinguish a library binding from a field read.
- [x] Resolve qualified names through declared imports. Check division `(/ width 2)`, existing identifiers such as `call/cc` and `call/1cc`, renamed imports, alias collisions and possible keyword literals such as `:name`. Preserve existing Scheme library prefixes during migration.

Use `/` for imported names, `.` for fields and a leading `:` for a literal symbol. Keep the familiar `?` suffix for predicates and `!` for effectful operations such as `save!`. This greeting uses [named view properties](docs/views.md).

```scheme
(defview greeting [user]
  (ui/text user.name
    (font-size 24)
    (font-weight :bold)
    (color :primary)))
```

#### Dotted field access and readable destructuring

- [x] Make `task.title`, `task.completed?` and nested reads such as `task.owner.name` first-class field access on records and models. Specify how to resolve fields across libraries, distinguish dotted names from field reads and diagnose unknown fields. Evaluate each receiver once. Keep updates explicit and immutable.
- [x] Prefer named parameters and dotted reads when several values have the same fields. For example, keep the point names visible throughout a distance calculation.

```scheme
(defstruct Point [x y])

(defn distance [start end]
  (let ([dx (- end.x start.x)]
        [dy (- end.y start.y)])
    (sqrt (+ (* dx dx) (* dy dy)))))
```

- [x] Support destructuring in function parameters and local bindings. Keep the shorthand for fields that retain their names. Evaluate an explicit alias such as `(fields Point [x as start-x] y)`, where field `x` becomes local `start-x` and `y` keeps its name. Compare it with plain dotted reads before settling the grammar. Test nested patterns, rest bindings, duplicate names and single evaluation.
- [x] Decide separately how vector literals, maps, keywords and booleans should work. Resolve the overlap between bracketed parameters and collection literals, and preserve the meaning of quoted data. Document which forms require reader support.

### 0.28.0 · Language frontend and migration

- [x] Implement a controlled application environment using hygienic macros. Expand `defn` and `defstruct` into their underlying Chez forms while rejecting those forms when handwritten. Test imports, aliases, prefixes, re-exports and rebinding. Preserve quoted symbols such as `'define` and legitimate macro expansions.
- [x] Implement dotted access and the agreed patterns with source locations intact. Use the standard Chez reader wherever possible. Isolate any necessary reader extensions to moi source and the application REPL.
- [x] Apply the same language rules to `moi check`, builds, tests, [hot reload and the application REPL](docs/development.md). Keep a separate low-level Scheme environment for framework development. Verify diagnostics and interoperation on Windows and Android.
- [x] Generate new apps in `.moi` and provide a migration tool that previews edits, converts unambiguous forms and flags cases for review. Keep existing Scheme projects and published packages working. Verify [Sona](examples/sona) against its original playback behavior and dependencies.

### 0.29.0 · Declarative UI ergonomics

Build on [`defview`](docs/syntax.md), [`container/with`](docs/ui.md), [controls](docs/controls.md), [theme tokens](docs/themes.md) and [spring motion](docs/motion.md). Keep the existing constructors, event dispatch and component identity rules.

- [x] Implement the same task card with today's API and with proposed shorthand. Use a checkbox, title, flexible space, favorite button, padding, rounded corners and a spring transition. Compare the source and macro expansions before choosing the syntax.
- [x] Use `task.title` and `task.completed?` in named properties for control values and pass `task.id` to event handlers. Support concise padding, corner radius, font size and weight overrides that compose with themes. Diagnose duplicate or unsupported properties at expansion time.
- [x] Infer keys for unambiguous static children. Keep explicit stable identities for dynamic collections and reordering. Test focus, text selection and animation continuity across insertion, deletion and hot reload.
- [x] Provide accessible icon buttons and simplify reusable components and conditional transitions. Test keyboard activation, interrupted motion and reduced motion. Verify that both task-card implementations produce the same events and accessibility semantics.

Import `(prefix (moi ui) ui/)` for the shorthand below. [Tasks](examples/tasks) implements the card with both APIs and includes each task title in the accessible names. The checkbox and star send the same ID to different handlers.

```scheme
(defview task-card [task]
  (ui/card
    (ui/row
      (ui/checkbox
        (checked task.completed?)
        (on-change (toggle-task task.id)))

      (ui/text task.title
        (font-size 16)
        (font-weight :medium))

      (ui/spacer)

      (ui/icon-button :star
        (selected task.favorite?)
        (on-click (favorite-task task.id))))

    (padding 16)
    (corner-radius 20)
    (animate :spring)))
```

### 0.30.0 · Performance on real devices

- [x] Establish [release baselines](docs/performance.md#0300-results) on Windows and a physical ARM64 Galaxy A34. Separate launch to first present, Chez startup and first scripted interaction. Record idle and peak memory, allocation rates and per-frame garbage collection time.
- [x] Complete the physical [renderer comparison](docs/renderer.md#0300) from 0.8.0. Compare the same Daybreak data, refresh rate and actions, check visual parity and report emulator results separately.
- [x] Trace Daybreak's calendar, scrolling and searching in Folio, and Sona's library over paused video. Report median and p95 frame work, slow frames and scripted response times.
- [x] Reduce boot asset processing and Folio search allocations. Trace rebuilds, layout and drawing. Bound text and geometry caches, reuse accessibility snapshots and avoid redundant clipping changes.
- [x] Adapt idle waits to SDL input and timer deadlines. Check idle loop frequency, wake latency, animation, playback and lifecycle handling.
- [x] Publish repeatable [release tests](docs/performance.md#reproduce-the-comparison) and regression budgets per device and workload.

Follow-up measurements continue in [0.39.0](#0390--windows-and-android-performance).

### 0.31.0 · Editor support and diagnostics

- [x] Build a [language server](docs/language.md#language-server) using the moi frontend. Provide completion, go-to-definition, references, hover documentation and signature help across `.moi` files, imported Scheme libraries and installed packages. Resolve renamed and prefixed imports.
- [x] Offer field completion after `task.` when its record or model is known. Navigate from `task.completed?` to its declaration and distinguish missing fields from unresolved receiver types.
- [x] Report frontend diagnostics as developers edit, suggest canonical forms and expose SDK macro expansions. Share rules with the CLI and reserve application macro evaluation for `moi check`.
- [x] Add `moi fmt` and `moi lint` with check modes for CI. Preserve comments, grouping and quoted data. Test formatting idempotence across the examples.
- [x] Ship [VS Code and Zed extensions](docs/editors.md) using the same server. Verify navigation from an application to a Scheme dependency and back in VS Code and live diagnostics in Zed.

### 0.32.0 · Visual development tools

- [x] Extend the [live inspector](docs/development.md#pick-a-control) with on-screen element selection, layout bounds and constraints. Select a control on Android or Windows and jump to its original source in the editor.
- [x] [Preview individual components](docs/development.md#preview-a-component) with sample models, screen sizes and themes. Try temporary property edits and reset them without changing application data.
- [x] [Visualize reactive dependencies](docs/development.md#trace-a-rebuild) and show which state change triggered a rebuild. Connect the graph to a frame timeline showing update, layout, drawing and GC costs.
- [x] Add [slow-motion playback](docs/development.md#slow-down-motion) for animations. Keep previews, editing hooks and inspection services out of release builds.

### 0.33.0 · SDK installation and build speed

- [x] Add [host measurements](docs/build-speed.md) for clean installation, first build, single edits, live update compilation and disk use. Exercise the benchmark on Windows and in the Linux and macOS host matrix.
- [x] Cache compiled libraries by source, dependencies, compiler, flags and target. Compile independent work in parallel. Verify that changes to macros and native packages invalidate all affected outputs.
- [x] Offer a verified Windows x64 toolchain with release library objects for Windows and both Android ABIs. Retain source builds, download platform tools on demand and support [per-project SDK pins](docs/projects.md#pin-a-project-to-an-sdk).
- [x] Move the Windows bundle test and emulator helper to PowerShell. Use [Chez Scheme for dependency planning](tools/plan.ss) and keep the one-line shell and PowerShell installers.

Build-time measurements continue in [0.39.0](#0390--windows-and-android-performance).

### 0.34.0 · Optional packages and discovery

- [x] Deliver [moi-icons, moi-forms, moi-i18n and moi-test](https://github.com/moi-meta/moi-registry/blob/main/PACKAGES.md) through the public package interface. Use them in Sona, Daybreak and Folio. Exercise all six independent packages in the [release fixture](tests/integration/ecosystem.ss).
- [x] Distribute [declared package assets](docs/libraries.md#package-assets) under package namespaces. Exclude unused assets and test-only dependencies from applications. Validate batch updates and offline builds.
- [x] Publish charts and Markdown as explicit previews. Use existing canvas drawing and UI tree primitives. Keep the existing image decoder, texture cache, mpv playback and glass rendering available through their current interfaces.
- [x] Publish a searchable [package explorer](https://moi-meta.github.io/moi-registry/) and [independent static registry](https://github.com/moi-meta/moi-registry) on GitHub Pages. Publish versioned, checksummed ZIPs on GitHub Releases. Support contributions from independent authors.

See [optional packages](#optional-packages) for future work outside the 1.0 release criteria.

### 0.35.0 · Reusable UI primitives

- [x] Give declarative views the `(moi ui)` library and put lower-level layout and runtime APIs in `(moi container)`. Use `ui/` and `container/` throughout the SDK.
- [x] Share placement, local painting, interaction state, root animation lookup and grapheme-safe text fitting across Sona and Daybreak.
- [x] Let keyed panels finish their exit motion before unmounting. Test interrupted transitions, focus, input and reduced motion.

### 0.36.0 · Native plugin capabilities and module isolation

- [x] Link camera and gamepad code only for apps using those modules. Preserve the clipboard and existing imports.
- [x] Support declared Windows C++ sources, system libraries, Android Java sources and resources. Validate paths and targets without running package build scripts.
- [x] Publish the playback provider interface and test it alongside the original ABI.

### 0.37.0 · Independent package releases

- [x] Publish Spectrum, Swatches and mpv from separate repositories. Retain the original SDK pins and immutable registry entries.
- [x] Update Palette and Sona. Verify upgrades, offline rebuilds, removal and native distribution on Windows and Android.

### 0.38.0 · Readable imports

- [x] Give `moi/ui` the named controls and `moi/view` the view tree and application loop. Keep existing container imports working for applications and pinned packages.
- [x] Infer namespaces from paths, support `path:alias`, `open` and `only`, and share the rules across builds, editors, preview and REPL.
- [x] Update the starter, migration tool and examples. Check examples for one-letter namespaces and verify release builds on Windows and Android.

### 0.39.0 · Windows and Android performance

- [x] Measure [launch through the first visible window on Windows and first present on ARM64](docs/performance.md#launch-and-frame-times). Investigate the 200 ms and 500 ms goals respectively.
- [x] Separate [submission and synchronization costs in Sona](docs/performance.md#sona-over-paused-video) over paused video. Check compositor buffer latches and input latency in a system trace.
- [x] Measure [idle energy on battery](docs/performance.md#idle-energy-on-battery) with longer, controlled runs.
- [x] Profile whole-program compilation and Android packaging. Repeat [release builds, single edits and live save-to-paint measurements](docs/build-speed.md#windows-and-android-build-times).

Daybreak reached 357 ms on Windows and 645 ms on ARM64 with the faster renderer on each device. On the A34, narrowing Chez boot writes brought Sona's launch down to 555 ms. Batching GPU state changes and reusing filtered backdrops lifted title scrolling from 32.5 to 55.3 FPS. The traces accounted for every numbered buffer submitted but lacked per-frame display deadlines.

### 0.40.0 · Linux desktop preview, reactive declarations and build cleanup

- [x] Add `defsignal`, `defcomputed`, `defmemo` and tracked `@name` reads. Cover the [signal counter](examples/signals.moi) and Reading Log in the docs and both editor clients.
- [x] Add a [Linux x64 desktop target](docs/linux.md) with a native Chez kernel, SDL3, Pango and AT-SPI. Keep the desktop toolchain independent of Android downloads.
- [x] Run extracted Counter, Tasks and Characters releases on [Ubuntu 24.04](https://github.com/moi-meta/moi/actions/runs/49505529934). Check X11 input, Unicode text, AT-SPI actions, live changes, the REPL, SDL_GPU with software Vulkan and a first frame on headless Wayland. Verify packaged fonts with two typefaces from Daybreak.
- [x] Run all three release apps under [WSLg](docs/linux.md#check-graphics-under-wslg) with Wayland and X11. Verify AT-SPI actions and check the active graphics device. Mesa's D3D12 driver used the Quadro P3200 for OpenGL. The default OpenGL and Vulkan paths used software rendering on the test machine.
- [x] Add [`moi clean`](docs/projects.md#clean-build-outputs) with a size preview, target selection and explicit cache cleanup. Limit cached programs and discard temporary benchmark and packaging builds while preserving results.
- [x] Run Daybreak and Sona from extracted Linux releases. Check pinned forms, icons and test packages, native playback providers, HTTP, WebSockets, metadata and embedded covers. Verify [mpv 2.1.0](https://github.com/moi-meta/mpv/releases/tag/v2.1.0) with upstream mpv 0.41.0 on Linux x64, Windows x64 and both Android ABIs.

### 0.41.0 · macOS desktop

- [x] Build and run extracted Counter, mascot, Tasks, Characters, fonts and effects releases on [Apple silicon and Intel GitHub runners](https://github.com/moi-meta/moi/actions/runs/49631548786). Record [desktop and Android host measurements](docs/build-speed.md#hosted-macos-desktop-builds).
- [x] Verify ad-hoc signed bundles, Cocoa window and input behavior, Core Text, accessibility actions, Metal effects and software fallback. Physical Retina displays, live IME sessions and VoiceOver still need hands-on testing.
- [x] Document [native plugin requirements](docs/plugins.md#platform-sources) and test an Objective-C plugin on both CPUs. Keep [xtool](docs/macos.md#cross-compilation) as a candidate for iOS work and use native Macs for desktop verification.

### 0.42.0 · Trace a running UI element back to its source

- [x] Extend the 0.32.0 picker from a control's definition to the exact call site that created the selected instance. Show the owning component, key, source file and line. Let developers follow a macro-generated control back to the form they wrote.
- [x] Support mouse clicks and touch in inspection mode without activating the underlying control. For custom drawing, link to the owning painter and let authors identify individual drawn regions.
- [x] Pick a repeated task in [Daybreak](examples/daybreak), follow it into the editor, then repeat after reordering the list and reloading the view. Verify that source locations stay accurate.

### 0.43.0 · Portable tooling in Chez Scheme

- [x] Run the same Chez CLI on Windows, Linux and macOS. Reserve native shell scripts for bootstrapping the pinned compiler and thin launchers. Never install PowerShell on Unix or require Bash on Windows.
- [x] Move project creation, configuration, SDK selection, package verification, compilation, caching, cleanup, tests, live tools and release builds into Scheme. Pass arguments directly to platform compilers, signing tools and device utilities.
- [x] Exercise checkout and installed commands, both editor integrations, offline packages and release builds with no cross-platform shell dependency. Keep the installation guides and CI in sync.

### 0.44.0 · Integration tests in Chez Scheme

- [x] Share assertions, bounded subprocesses, temporary projects and failure reporting across suites. Exercise the installed command and real tools with spaces and Unicode in paths.
- [x] Move compiler, editor, live development, package, release, performance and device integration checks into Chez. Keep platform adapters small and test native shell activation in the relevant shell.
- [x] Run the migrated suites in CI and document how to run each one locally. Check both success and failure paths, including corrupt files, rollback, timeouts and cleanup. Prioritize release builds.

[The integration runner](docs/testing.md#integration-runner) now covers the former PowerShell and Python fixtures and desktop release tests. The standalone shell checks exercise installation and shell activation.

### 0.45.0 · Native architecture and capability contracts

- [x] Separate the runtime, rendering, input, text, accessibility, platform adapters, plugin host and optional services. Keep existing application imports and ABI 1 headers compatible.
- [x] Publish a platform matrix and provide `moi/system` queries for supported, experimental, unavailable and unimplemented capabilities. Distinguish platform support from what an app linked.
- [x] Exercise the contract on Windows, Android, Linux and both Mac architectures. Verify optional module isolation in release builds and keep existing examples working.

The [platform matrix](docs/capabilities.md) tracks support by target. The [release probe](tests/integration/capabilities.ss) checks the API and executable with and without database and gamepad imports. [Native module boundaries](platforms/shared/README.md) now separate playback from the metadata package that provides artwork.

### 0.46.0 · Media packages and a general plugin ABI

- [x] Put public `moi_` headers in [`platforms/shared/include/`](platforms/shared/include/) and keep the [plugin manager](platforms/shared/plugins/plugin_manager.h) private. Preserve ABI 1 include names and check the boundary in package builds.
- [x] Move playback and metadata, including embedded artwork, into independent packages. Keep playlist and subtitle policy in the player. Preserve existing users through a documented migration.
- [x] Replace the playback-specific plugin slot with versioned provider contracts. Test ABI 1 compatibility and independent packages. Migrate Sona and compare release size and behavior.

### 0.47.0 · Windows, displays and documents

- [x] Support [window state, fullscreen, multiple windows, monitors, scaling, orientation and display changes](docs/windows.md). Desktop apps can add canvas windows. Android uses its activity window.
- [x] Add reusable [open, save and folder dialogs, standard directories and document handles](docs/documents.md). Handle cancellation, Android URI access and persisted grants. Exercise the APIs in [Sona](examples/sona) and [Tally](examples/tally).

### 0.48.0 · Networking parity and system integration

- [x] Complete macOS HTTP and WebSocket support and run the same transport, cancellation and error tests on every target.
- [x] Unify permission outcomes, appearance and accessibility preferences, locale and URL handling. Define fallbacks when hardware or platform policy limits an operation.

### 0.49.0 · Notifications, sharing and desktop integration

- [x] Add [notifications and sharing](docs/integration.md), [Android media controls](docs/media-session.md), clipboard HTML and desktop drops. Exercise cancellation and permission denial.
- [x] Provide [desktop menus, context menus and tray actions](docs/integration.md#desktop-menus). Document mobile alternatives and unsupported states.

### 0.50.0 · Cross-platform conformance and SDK stabilization

- [x] Run [shared release probes](docs/capabilities.md#conformance-checks) across all supported platforms. Track missing implementations separately from hardware limits and check the published matrix in CI.
- [x] Review [compatibility and remaining gaps](docs/capabilities.md#compatibility-in-0500), release packaging, startup and size. Measure Daybreak, Folio, Sona and Tally and enforce [release budgets](docs/performance.md#automated-release-checks) in CI.

### 0.51.0 · Platform hosts and independent packages

- [x] Move Android packaging and the four OS adapters into `platforms/`. Keep the common native runtime and plugin contracts shared. Build the examples through the CLI without any user-managed platform code.
- [x] Remove bundled package sources. Keep a registry snapshot for offline discovery, migrate package guides to the registry and verify existing 1.0.0 pins against immutable release archives. Test first use, offline reuse and corrupt downloads.

### 0.52.0 · Structured concurrency and messaging

- [x] Publish `moi-channels` as an independent Chez Scheme package. Support bounded and rendezvous channels, closing, timeouts, select, cancellation scopes, supervised tasks, pipelines and publish/subscribe.
- [x] Connect subscriptions to the app event loop without blocking UI or filling the four-worker queue with waiting receivers. Exercise cancellation, backpressure, shutdown and real application behavior in release builds.

### 0.53.0 · Low-latency sound effects

- [x] Publish `moi-sound` as an opt-in native plugin using SDL3 behind a backend-independent Scheme API. Support preloading, overlapping voices, volume, pitch, panning, looping, fades, sound groups and resource cleanup.
- [x] Demonstrate optional completion sounds in Daybreak. Verify mixing, foreground changes, cleanup, package isolation and release behavior across platforms. Leave spatial audio and more advanced mixing open to another backend.
- [x] Align the package and repository names for moi-mpv, moi-spectrum and moi-swatches. Upgrade Sona, Palette and editor support while keeping old versions installable.

### 0.54.0 · Downloadable examples

- [x] Generate project-specific instructions for coding assistants and provide offline guides through `moi docs`.
- [x] Port the remaining dependencies of Sona, Palette, Daybreak and Folio. Check Linux x64 and both Mac architectures.
- [x] Include every example in each of six release archives. Document each download at the top of the release and cover all archives with signed checksums.

### 0.55.0 · Language ergonomics and pattern matching

- [x] Merge application models into `defstruct` with bare required names, default pairs, checked named construction, positional construction and immutable updates.
- [x] Support typed brace patterns in bindings and views. Add nested patterns, guards and wildcards to `match` and event handlers. Keep source locations and single evaluation.
- [x] Simplify message callbacks and range limits. Improve assertion diagnostics and check native signatures.
- [x] Migrate projects, examples, documentation and starter guidance. Update the language server, formatter, VS Code and Zed. Verify release builds on every supported target.

### 0.56.0 · Readable event handlers and match clauses

- [x] Start event clauses with `on`, introduce optional guards with `when` and separate patterns from results with `=>`. Use the same guards and arrows in `match`.
- [x] Keep ordered dispatch, single evaluation, destructuring, multiple body expressions and effects. Diagnose malformed clauses at the source.
- [x] Migrate existing programs, examples, starter projects and guides. Teach the formatter, language server, VS Code and Zed the new structure.

### 0.57.0 · Scrolling, viewport insets and responsive content

- [x] Give scroll views and lazy columns themeable overlay indicators with automatic, always visible and hidden modes. Support both axes, nested panes, RTL, wheel routing, thumb dragging, cancellation, touch fading and reduced motion. Stop requesting frames when idle.
- [x] Add scrollable content padding so the final control can clear system UI without spacer rows. Keep clipping, hit testing, keyboard reveal and accessible bounds consistent.
- [x] Expose system bars, display cutouts, gesture regions and keyboard insets separately in logical units. Rebuild on changes, including changes that leave the safe rectangle unchanged. Document platform fallbacks and exercise edge-to-edge layouts.
- [x] Establish a reproducible synthetic dense table and sidebar workload for text performance. Update examples, editor help and guides alongside each milestone.

### 0.58.0 · Text rendering performance and measured virtualization

- [x] Measure cold and warm opens and scrolling, with frame percentiles, measurement and texture cache activity, rasterization, uploads, eviction causes and memory bounds. Compare alternatives on the same workload. Preserve shaping, mixed emoji, RTL and image performance.
- [x] Extend lazy columns with estimated and measured heights, indexed offsets, bounded mounting and stable anchors as width, content, typography and language change. Keep fixed extents efficient and one accessible row per logical item.
- [x] Exercise scrolling, filtering, resizing, focus and copying with wrapped records. Evaluate two-axis virtualization and pinned headers for a future optional table package.

### 0.59.0 · Advanced controls, overlays and motion consistency

- [x] Add direction-aware leading and trailing field content with shared focus styling. Keep selection, clear actions, caret, IME placement and accessibility aligned. Use it in search controls.
- [x] Coordinate stationary fading backdrops and interruptible panel entry and exit for dialogs, drawers and sheets. Isolate input, handle Back, restore focus and honor reduced motion.
- [x] Exercise page and tab changes at 100%, 125%, 150% and 175% scale, including reversal and the final settled frame. Keep related content together during motion.
- [x] Provide foreground screen-awake requests with independent owners and a normal application quit request. Document platform behavior and test lifecycle cleanup.

### 0.59.1 · Desktop title bars

- [x] Support app-drawn title bars with OS dragging, space for interactive controls, resizing and a system fallback. Preserve native window buttons on macOS.
- [x] Integrate the header into Sona, keep both rounded ends of the window controls visible at fractional scale and hide the header during fullscreen video.

### 0.60.0 · Distribution flavors and Android view providers

The [distribution guide](docs/distribution.md#distribution-flavors) and [native view contract](docs/native-views.md) describe the SDK-owned build and Android host. SDL owns its surface and event loop. Android owns the child views and their UI thread.

- [x] Resolve a named distribution and build mode before compiling. Reuse project pins and isolate outputs, assets, configuration, signing and editor lookups. Keep unflavored apps working. Select one graph per invocation so desktop builds need no Android tools.
- [x] Let selected plugins describe Android requirements as data. Use the SDK Gradle project for transitive Maven resolution, application-approved repository groups, reviewed artifact locks, manifest merging and offline packaging. Reject conflicting inputs and keep scripts out of plugins.
- [x] Mount keyed Android providers after SDL has a surface. Reuse tree layout, clipping and event wakeups. Separate inline placement from edge docking. Retain the C ABI for existing plugins and give Java views an activity-scoped host with bounded, generation-checked delivery.
- [x] Exercise [independent synthetic packages](tests/fixtures/distributions/README.md) in one shared app. Inspect both Android ABIs, APK and AAB contents, Windows isolation, inactive dependencies, lifecycle, insets, RTL, keyboard and stale callbacks. Document the [verified limits](docs/testing.md#distribution-and-native-view-checks). Store rules and commercial SDKs stay in independent packages.

### 0.61.0 · Unified testing and package cleanup

- [x] Ship [moi/test](scheme/moi/test.sls) for functions and [moi/test/screen](scheme/moi/test/screen.sls) for headless interaction tests. Share setup and assertions in one file. Cover table rows, cleanup, source locations, failure reporting and name filters.
- [x] Migrate the framework suites, example tests and generated starter. Document the workflow and teach the shared language server, VS Code and Zed about the test forms.
- [x] Remove the old SDK package source and superseded package names from the CLI and catalog. Document [migration](docs/libraries.md), keep retained pins intact and group releases under one page per package.

### 0.62.0 · Ecosystem modernization and file handling

- [x] Support user-selected [file handlers](docs/projects.md#open-files-from-the-operating-system) on desktop and Android. Preserve deep links and deliver file opens after resume.
- [x] Update [Sona](examples/sona) with immediate fullscreen controls, three tap zones, video display ownership, embedded search actions and accessible modal dialogs.
- [x] Add offset viewports, focus and accessibility queries to [screen tests](docs/testing.md#testing-an-app). Use production controls in tests and include Palette, Tally and package test starters.
- [x] Expose build versions for About screens, update both editor clients, migrate active packages to current view imports and detect retired application imports.

### 0.63.0 · Build isolation and runtime stability

- [x] Isolate release staging by application, serialize writers to shared destinations, verify compiled programs and publish complete artifacts atomically.
- [x] Bound suspended and overloaded event delivery. Add `async/flush` for pending writes on orderly shutdown, adopt it in [Folio](examples/folio) and document it in both editors.
- [x] Wake idle renderers when a plugin requests a redraw. Update [moi-mpv](https://github.com/moi-meta/moi-mpv/releases/tag/v3.1.1) and preserve callback polling for plugins that need it.
- [x] Stop [Sona](examples/sona) after a shuffled pass when repeat is off. Reconcile stale Windows file associations and protect the active Linux registration.
- [x] [Stress test](docs/testing.md#host-tests) competing releases, suspend and resume, dispatch floods, interrupted writes, subscription replacement, redraw bursts and file handler upgrades.

### 0.64.0 · Runtime correctness and scaling

- [x] Preserve each [shutdown write](docs/async.md#finishing-a-write-on-exit) result until its flush. Restrict new work to the requested job and its lane predecessors. Run every subscription cleanup and preserve the original error.
- [x] Give workers and subscriptions fair turns as space opens in a full dispatch queue. Stress sustained traffic, paused lanes and terminal result delivery.
- [x] Restore rejected [field edits](docs/ui.md) before paint, including selection and undo history. Cover identical models, composition and hidden fields.
- [x] Keep grid dimensions nonnegative through fractional resizes in both directions. Index large layouts and wide reactive computations while preserving paint order and first-read order.
- [x] Check [release scaling](docs/testing.md) and controlled fields on Windows and Android. Cover all example exports in the [editor tests](docs/editors.md) and document Sona’s remaining helpers.

### 0.65.0 · Android release size

- [x] Enable R8 code optimization and resource shrinking by default in the SDK’s [Android release builds](docs/distribution.md) for APKs and app bundles. Leave debug builds and live development unchanged.
- [x] Add targeted keep rules for JNI entry points, callbacks, classes loaded by name and resources looked up dynamically. Honor library consumer rules and document how plugins declare additional rules. Retain the mapping file for each release to decode crash reports.
- [x] Add [release regression tests](docs/testing.md) on ARM64 and x86_64 for apps with and without native plugins. Check cold start, pause and resume, native callbacks, resource loading and isolation between store flavors.
- [x] Compare matched ARM64 builds of a private Myket app. The APK fell from 13,903,162 to 9,551,588 bytes (31.3%). Compressed DEX saved 3,484,580 bytes and Android resources saved 773,624 bytes. Check offline reference content, demo banners, billing integration and simulated Pro restoration. Live transactions require a licensed test account.

### 0.66.0 · Persistent Android optimization settings

- [x] Support `androidOptimization` in [moi.json](docs/projects.md). Keep minification, resource shrinking, obfuscation and optimization enabled by default for Android releases.
- [x] Merge project, flavor and release settings by field. Validate booleans and catch misspellings before invoking Gradle. Preserve the one-build `--no-shrink` override.
- [x] Exercise APK and bundle output, mapping retention, cached rebuilds and store isolation in [regression tests](docs/testing.md). Check a private Myket app with real assets and a dedicated release certificate.

### 0.67.0 · Automatic UI identity

- [x] Generate stable private keys for static children by kind and occurrence during macro expansion. Preserve explicit IDs and require an item key in `ui/each`.
- [x] Show automatic keys in the live inspector. Update the [starter](tools/starter/), examples, [guides](docs/views.md) and shared help for VS Code and Zed.
- [x] Test repeated and nested controls, aliases, collisions, live reload, selection, captured presses and motion. [Benchmark](tests/identity-bench.ss) compilation, allocation and reconciliation against 0.66.0.

### 0.68.0 · Redefine a function in a running app

- [x] [Replace a function](docs/development.md#try-one-function) from VS Code, Zed or the REPL. Recompile project callers and explain when to reload or restart.
- [x] Switch compatible code between frames. Preserve the model, focus, scroll position and timers. Keep the last accepted definition on compilation or validation failure. Support undo and explicit save.
- [x] Change a reducer, a view and an imported helper on Windows and the Android x86_64 emulator. Verify the next event uses the new behavior in the same process without repeating the startup event.

### 0.69.0 · Inspect and rewind application state

- [x] Record a [bounded, opt-in history](docs/development.md#what-gets-recorded) of event tags and detached snapshots. Show changed fields and support explicit top-level field exclusions.
- [x] Pause delivery and display a selected model from the CLI, REPL or editor. Resume from the live head or branch with fresh queues. Document [timers, pending work and late results](docs/development.md#what-happens-to-effects).
- [x] Use recorded models without repeating effects. Explain why rewinding cannot undo file writes, database commits or network requests. [Test a Folio edit and an asynchronous save](tests/history.ss) without writing twice.

### 0.70.0 · Experiment with animations through the REPL

- [x] Select a live axis or named channel by component and key or by node ID. Inspect its value, target, velocity and curve, then change spring parameters, easing or duration from the [REPL](docs/development.md#tune-one-animation).
- [x] Pause, step, scrub, replay and retarget motion without restarting the app. Reset temporary overrides or copy the resulting [motion settings](docs/motion.md#tune-a-running-animation) into application source. Offer playback controls in both editors.
- [x] [Test Daybreak’s calendar transitions](tests/motion-lab.ss) headlessly. Tune the opening spring, reverse it midway, check continuity and reduced motion, then compare the copied curve with the live preview on a second tree.

### 0.71.0 · Author declarative language extensions

- [x] [Author a hygienic Chez macro](docs/extensions.md) with opt-in imports, a scoped binding and executable examples using the standard reader.
- [x] Resolve `moi-editor.json` from the pinned archive for hover, signatures, completion, formatting, diagnostics and local definitions in VS Code and Zed. Check inspector navigation through a renamed macro in a separate library.
- [x] Ship help in all 17 active packages. Use [field validation](https://github.com/moi-meta/moi-forms/releases/tag/v0.3.0) in Daybreak and the Report test app. Exercise channel bindings, hygiene, single evaluation, equivalent procedures and malformed forms in [integration tests](tests/integration/extensions.ss).

## Phase 1 · Finish the framework design

### 0.72.0 · SDK identity and package compatibility

The [0.71.0 registry](https://github.com/moi-meta/moi/blob/v0.71.0/registry/registry-v1.json) contains 53 releases across 17 packages. All specify an exclusive SDK upper bound of `1.0.0`. A probe of the [resolver](tools/cli/registry.ss) accepted 53 of 53 by SDK range at 0.71.0, accepted zero at 1.0.0 and raised a comparison error at `1.0.0-rc.1`. All ten current native manifests also exclude 1.0. Changing the catalog alone cannot fix those archives.

- [x] Read [VERSION](VERSION) on every host and verify both SDK archives against it. Preserve [older installed SDKs](tools/cli/versions.ss) and keep app versions, Android codes, editor versions and native ABI revisions independent.
- [x] Implement [SemVer precedence and exact pins](tests/toolchain.ss), including numeric prereleases, stable ordering, metadata, malformed versions and range boundaries. Keep installers stable by default. Pass each [editor project root](docs/editors.md#use-the-project-sdk) to the same launcher.
- [x] Generate native SDK bounds through the next major version. Verify native manifests, advertised targets, exact dependencies, shared and flavor pins, and legacy media selection. Identify incompatible pins and document [recovery](docs/libraries.md#upgrade-a-pinned-project).
- [x] [Rehearse](tests/integration/upgrade.ss) a fresh catalog install, upgrade, failed edits, offline restore and rollback across SDK identities `0.71.0`, `1.0.0-rc.1`, `1.0.0` and `1.0.1`. Reopen the original project with the signed 0.71.0 sources. Future SDKs and native package manifests are fixtures.
- [x] Preserve all published archives and hashes. [Inventory all 17 package lines](docs/sdk-upgrades.md) for the 0.85.0 migration, including the plugin ABI and target checks. Actual 1.0 support requires new tested releases.

### 0.73.0 · One native plugin ABI

Spectrum was the last current native package using the original descriptor. With all packages on ABI 2, the host can use one descriptor and one path for registering services.

- [x] Move Spectrum to ABI 2 and update Swatches. Retire the seven dependent ABI 1 releases from the active catalog, preserving their original archives and hashes.
- [x] Remove the old header, descriptor adapter, playback role and direct host accessor. Use named provider contracts for decoders. Keep provider revisions independent of the plugin ABI.
- [x] Check [manifest rejection](tests/integration/registry.ss), release plugin registration, service discovery and teardown. Refresh Palette and Sona pins and document [how to upgrade](docs/libraries.md#upgrading-native-plugins).

### 0.74.0 · Unified declarative UI

The [named-property library](scheme/moi/ui.sls) grew from 11 forms to 30. A review of Daybreak, Folio, Sona and Electronics Toolbox showed that ordinary composition often needed the same positional wrappers as custom drawing.

- [x] Make [`moi/ui`](docs/views.md) the starting point for composition. Keep `moi/view` for runners and lower-level modifiers, `moi/view/tree` for inspection and tests, and `moi/canvas` for custom artwork. All share one tree and one event model.
- [x] Add named properties for stacks, scrolling, lazy lists, controls, fields, overlays and reusable components. Preserve automatic static identity, keyed collections, accessibility, keyboard input, gestures and motion. Share the [property rules](scheme/moi/private/ui-properties.sls) with the language server.
- [x] [Compare expansions](tests/views.ss) and test single evaluation, hygiene, source positions, property conflicts, focus across reorders, bounded lists and fine-grained invalidation. [Measure compilation, allocation, reconciliation and painting](docs/performance.md#named-properties-and-positional-constructors).
- [x] Migrate [settings](examples/themes.moi), [task editing](examples/daybreak/day/editor.moi), [search](examples/folio/folio/view.moi), [media browsing](examples/sona/sona/collection.moi) and the [starter](tools/starter/main.moi). Preserve custom illustration, media and diagram painting. Publish [before-and-after code](docs/views.md#from-a-positional-field-to-named-properties) and test hover, completion, formatting and diagnostics through the shared server for VS Code and Zed.

### 0.75.0 · Complete application controls

The [booking screen](tests/control-form.moi) demonstrates one way to enter, validate and submit data. Applications own the values and validation policy. The framework handles interaction, focus and layout.

- [x] Add segments, chips, list tiles, selectable lists, autocomplete, searchable combo boxes, anchored menus and popovers, sections and accordions.
- [x] Add numeric fields, steppers, dividers, badges, avatars, wrapping layouts and empty, loading and error states using the existing theme and input system.
- [x] Coordinate submission, pending state and keyed messages. Reveal the first enabled invalid field once per failed attempt. Verify [moi-forms](https://github.com/moi-meta/moi-forms) in Daybreak and the standalone fixture without requiring it in core.
- [x] Exercise keyboard, mouse and touch input at narrow and wide sizes, interrupted transitions, dismissal, disabled controls, focus restoration and overlay scrolling. Check a Windows x64 release render and Android 15 x86_64 emulator submission. Build the ARM64 release fixture.
- [x] Exercise light, dark, high contrast and custom themes, large text, reduced motion and solid surfaces. Update the [examples](examples/README.md), [control guide](docs/controls.md) and shared VS Code and Zed language server.

### 0.75.1 · Default control layout and focus

- [x] Check [unstyled controls](tests/control-gallery.moi) on narrow and wide Windows layouts. Fit labels, numbers and validation messages to the available space and keep compound controls at their natural height.
- [x] Verify the default booking form on Android with touch, the software keyboard and Tab. Keep the system focus tint off the SDL surface. Extend root modal backdrops and outside taps through safe-area margins.

### 0.76.0 · Text and internationalization

- [x] Preserve paragraph direction and the visual caret at soft wraps. Exercise Persian and Arabic mixed with English, punctuation, numbers and emoji in the [native writing probe](docs/testing.md#mixed-script-editing) and host editing tests.
- [x] Separate composition previews from edits and undo history. Test preview selection, cancellation and candidate geometry on Windows x64 and Android x86_64. Exercise Japanese, Korean and Pinyin input with Gboard on the Android 15 emulator, including focus changes and keyboard insets.
- [x] Keep shaping and editing in moi. Add opt-in system text scaling to themes. Publish regional fallback, integer plurals and localized number and Gregorian date formatting in [moi-i18n 0.3.0](https://github.com/moi-meta/moi-i18n/tree/v0.3.0).
- [x] Verify mixed text through Folio model recovery from saved rows and language changes. Exercise save and reopen in the bilingual test form at 145% system text size. Track hardware and persistent storage checks under [application validation](#application-validation).

### 0.77.0 · Accessibility and interaction

The [accessibility bridges](docs/ui.md#accessibility) now share a hierarchy of visible controls, named groups and scroll viewports. [Release tests](docs/testing.md#assistive-technology) exercise real operating system interfaces separately from the headless tree.

- [x] Add semantic groups, descriptions, decorative content and polite live regions. Preserve individual controls, clipped bounds and lazy row identity. Document both editor clients’ shared property help.
- [x] Expose Windows UI Automation alongside MSAA and extend Android virtual nodes. Set values, edit plain text, select ranges and scroll. Protect passwords and reject stale edits and retired rows.
- [x] Keep visible focus inside keyboard-opened overlays, return it on dismissal and retain list navigation across large jumps. Exercise disabled controls and reverse traversal. Use system contrast and text scale in the editor example.
- [x] Check form validation, list navigation, modal isolation and focus return with release fixtures. Repeat the Windows form workflow using only the keyboard. Observe focus and interaction with Narrator on Windows and TalkBack on an Android 15 emulator. Record spoken feedback as a separate validation task.

## Phase 2 · Production engineering

### 0.78.0 · Runtime resilience

Restore committed data without replaying actions. See [runtime resilience](docs/testing.md#runtime-resilience) for the release fixtures, failure cases and hardware limits.

- [x] On an Android emulator, background and resume an idle frame, rotate twice, reclaim the process during a migration and revoke camera permission. Check restored pixels and one local record per simulated purchase, save and network write.
- [x] Guard against writes after SQLite rolls back a whole transaction. Force a full database, blocked migration, failed preference replacement, corrupt settings and unavailable document. Adopt [recoverable settings](docs/services.md#recoverable-settings) in Sona.
- [x] Cancel undelivered results on replacement or navigation. Exercise worker saturation, blocked work, fairness, shutdown deadlines and repeated subscription cleanup.
- [x] Exercise renderer resets, GPU resource recreation, simulated display changes, resize and repeated window creation. Check texture retirement, threads, handles, subscriptions and process memory in Windows release builds.
- [x] Map short, recoverable operations to events with [`moi/attempt`](docs/runtime.md#failures). Keep unsafe callback failures fatal and retain the original diagnostic through failing observers and cleanup.

### 0.79.0 · Performance and build speed

- [x] Measure [release builds](docs/build-speed.md#windows-and-android-build-times) in fresh processes. Record the first build and repeated edits, including planning, Scheme, linking, native checks, Gradle and packaging. Validate cache invalidation, damaged outputs, offline builds and fresh signing.
- [x] Cache the verified CLI and plan imports in process. Reuse unchanged Windows ZIP members and eligible unsigned Android builds. Wake live updates promptly after a Windows save.
- [x] Measure [startup and interaction](docs/performance.md#release-workloads) through the event loop, panel opening and dismissal, list scrolling, flicks, video decoding, idle frames, CPU, peak memory, allocation, texture use and package sizes. Publish Windows software and Android emulator results separately.
- [x] Limit repeated PNG uploads under pressure without increasing the cache. Add regression tests for reuse, replacement, event ordering, inconsistent samples and build receipts. Keep compositor measurements separate from app timing.

| Engineering goal | Observed results |
| --- | --- |
| Unchanged release build under 500 ms | Median 490 ms on Windows and 758 ms for Android ARM64 |
| Label edits under 2 s on Windows and 5 s on Android | Median 2.11 s and 7.23 s. Linking and Gradle dominate. |
| Visible live update under 300 ms | Windows save to painter took 237 ms headless and 316 ms using the normal display driver. |
| Simple scrolling within 16.67 ms p95 at 60 Hz | Windows headless 16.67 ms. Folio on the Windows display 17.04 ms. The A34 plain list took 9.70 ms at 120 Hz. |
| No unnecessary continuous rendering | Daybreak rendered one frame for the injected wake in four seconds on Windows and the A34. The Android emulator recorded eight frames. |

The [reference runs](docs/performance.md#0790-reference-runs) cover five release launches per configuration and separate A34 compositor traces. Both platforms missed the Folio search allocation limit. The [full card retest](docs/performance.md#folio-card-sizing-follow-up) covers Windows timing and Android emulator layout. The [earlier A34 results](docs/performance.md#sona-052-on-the-galaxy-a34) remain historical.

### 0.79.1 · Search, Library and Windows accessibility

- [x] Cache folded note fields on Folio’s database worker and reuse fitted card labels. Check all 50 final search results and complete preview bounds. Reduce shared drawing allocations while preserving fractional clipping and label validation.
- [x] Limit overdraw when Sona slides the Library over video. Test covered and partially visible surfaces, rounded corners and reversals. Track allocations during opening on both targets.
- [x] Read text selections through the native Windows UI Automation client on Server 2022. Test UTF-16 limits, empty selections and whole-field selection in the release fixture.
- [x] Repeat the [five-run Windows and physical A34 comparison](docs/performance.md#0791-folio-and-sona). All 41 applicable checks passed. The A34 median Library opening frame improved to 8.65 ms. Opening p95 remains above the 120 Hz goal.

### 0.80.0 · Developer experience and distribution

A developer new to Scheme should be able to install moi, correct a mistake, upgrade an app and ship it using the documentation alone.

- [x] Improve function, event and UI diagnostics at the offending source range. Verify the pinned language server. Offer conservative same-file rename, qualified SDK import fixes and package restoration suggestions in [both editors](docs/editors.md#rename-and-imports).
- [x] Generate counter and checklist projects with optional SDK pins. Check the README counter, starter tests, public hover signatures and example call shapes. Generate a [searchable HTML reference and JSON snapshot](docs/projects.md#search-and-compare-apis) from editor help and restored shared packages.
- [x] Run project diagnostics and preview SDK and dependency changes, conflicts and rollback steps with [`moi upgrade --dry-run`](docs/libraries.md#upgrade-a-pinned-project). Compare displayed signatures with `moi api diff`. Native ABI and stability classifications belong to 0.85.
- [x] Check [Windows ZIPs and Android APKs and bundles](docs/distribution.md#check-a-saved-release) with build receipts. Review identity, flavors, assets, notices, native files, symbols, R8 and Android signer continuity. APKs expose merged permissions. Bundles report requested permissions for store review. Windows Authenticode remains a separate step.
- [x] Rebuild a pinned Windows project offline from a clean source copy and verify the [standalone workflow](#ongoing-quality-and-compatibility) on Windows and Android. Check saved behavior after a cold launch, without requiring byte-identical toolchain outputs.

### 0.81.0 · Shared native host

A platform port should show which pieces it supplies and which pieces it inherits. Keep one SDL and Chez runtime, select one host at build time and keep app-specific dependencies in packages.

- [x] Move the runtime, windowing, rendering, input, service contracts and plugin headers into [platforms/shared](platforms/shared/). Give [platforms](platforms/) one CMake entry point and keep OS adapters beside their host.
- [x] Separate Android document and window integration from portable code. Check service selection, contract parity and plugin header isolation across targets. Preserve ABI 2 and package layouts.
- [x] Exercise upgrades with existing build caches, offline builds and native plugin probes. Review the external packages, examples, editor tooling and authoring instructions.

### 0.82.0 · Cryptography, secure storage and settings

Applications need recoverable preferences and a safe place for credentials. These are three independent packages with no default native dependencies.

- [x] [moi-settings](https://github.com/moi-meta/moi-settings/tree/v0.1.0) declares validated, reactive fields and versioned snapshots. [Sona](examples/sona/sona/settings.moi) migrates both legacy layouts. A newer revision stops backup rotation.
- [x] [moi-crypto](https://github.com/moi-meta/moi-crypto/tree/v0.1.0) uses OS randomness and Monocypher 4.0.3 for BLAKE2b-256 and XChaCha20-Poly1305. Check the v1 envelope against libsodium and reject modified messages. Networking and package verification remain independent.
- [x] [moi-secure-storage](https://github.com/moi-meta/moi-secure-storage/tree/v0.1.0) supports Android Keystore, Windows Credential Manager, macOS Keychain and Linux Secret Service. Keep the Android wrapping key inside Keystore. Document scope, failure, cancellation, recovery and [threat limits](docs/services.md#credentials-and-encrypted-data). A portable application-facing key handle API needs a separate use case.
- [x] Expose status-only worker effects, clear borrowed buffers and test interrupted operations, invalid input, reopening and release isolation. No plaintext fallback. The [release probes](docs/testing.md) exercise a disposable app on Windows and Android.
- [x] Share schema formatting, field diagnostics, signatures and usage examples in VS Code and Zed through package metadata.

### 0.83.0 · Application syntax

Give each delimiter a predictable role before the API freeze. A reader should be able to identify a field, a binding or a branch without counting nested parentheses.

- [x] Use braces and leading dots for all named fields, including required fields. Replace record destructuring with explicit reads. Preserve constructor and update evaluation order.
- [x] Flatten local bindings inside brackets. Keep parallel `let`, sequential `let*` and named loops distinct.
- [x] Group each branch in parentheses. Use `when` and `=>` for conditions, `on :tag [arguments]` for messages and literal alternatives for values.
- [x] Migrate applications, starter projects, package sources and guides. Keep Scheme libraries and quoted data intact.
- [x] Exercise diagnostics, expansion, scoping, navigation, formatting and live editing in the shared tooling and update VS Code and Zed.

### 0.84.0 · Data exchange, dates and reports

Apps such as Electronics Toolbox need to exchange measurements, handle local dates and produce printable documents. Ship these as independently versioned packages so unrelated applications inherit no renderer, font or time zone data.

- [x] Build [moi-csv 0.1.0](https://github.com/moi-meta/moi-csv/tree/v0.1.0) for streaming import and export. Exercise quoting, embedded line breaks, delimiters, UTF-8, bounded fields, cancellation and useful row and column diagnostics. Offer explicit spreadsheet-safe export.
- [x] Build [moi-datetime 0.1.0](https://github.com/moi-meta/moi-datetime/tree/v0.1.0) for instants, time zones, calendar arithmetic, Gregorian and Jalali dates. Define ambiguous and skipped local times, leap days, data updates and locale-aware formatting. Compare against reference fixtures.
- [x] Build [moi-pdf 0.1.0](https://github.com/moi-meta/moi-pdf/tree/v0.1.0) for reports and invoices with tables, page breaks, embedded fonts, selectable text and Persian shaping. Test multi-page output, reading order, licensing and memory bounds on mobile.
- [x] Exercise each package in [Tally](examples/tally/) and publish independent tests and editor metadata. [Compare release size](docs/reports.md#release-footprint) with and without each dependency. Keep platform printing separate from document generation.

The [release suite](tests/integration/reports.ss) streams a measurement from CSV to a dated PDF. Time-zone rules are pinned to 2026f. Jalali years 1278–1479 and short unvocalized Persian labels are supported. A full bidi paragraph engine and tagged PDF are outside this milestone.

### 0.85.0 · API stabilization and ecosystem migration

The [public API policy](README.md#versioning) now has a [reviewed baseline](https://github.com/moi-meta/moi/blob/v0.85.0/api/0.85.0.scm). The planned 1.0 feature set is frozen. Candidate validation can still uncover necessary corrections.

- [x] Classify all 47 SDK libraries. Keep 40 stable interfaces, three experimental libraries and four compatibility imports. Retain the three old UI aliases with replacements in `moi/view` and `moi/view/tree`. Prefer explicit playback and metadata packages.
- [x] Document [deprecation windows and migration](docs/api-stability.md). Retain plugin ABI 2 and revision 1 of the playback, host and metadata services. Review callback ownership, worker shutdown, target availability and fallback behavior.
- [x] Generate the SDK contract with `moi tools api-manifest`. Check export sets against Chez. Compare procedures, macro signatures, records, grammar, events, effects, CLI settings, package schemas, native headers and platform capabilities in CI alongside behavioral tests.
- [x] Publish [23 package releases](docs/sdk-upgrades.md) in registry schema 2. Preserve 57 prior releases and the frozen v1 index. Check 112 package and target combinations, preview selection, provider dependencies, Android flavors, offline upgrades and rollback with simulated candidate and stable identities.
- [x] Migrate example pins, the starter guide, Electronics Toolbox and both editors. Check all 18 examples on Windows and Android. Exercise release fixtures on Windows, Linux, both Macs and the Android emulator. Android ARM64 was build-only. Repeat on actual candidates and native devices below.

## Phase 3 · Release candidates

### 1.0.0-rc.1 · Feature freeze

- [x] Make [RC1](https://github.com/moi-meta/moi/releases/tag/v1.0.0-rc.1) opt-in. The installer preserves an existing launcher. Select the candidate per project with [`.moi-version`](docs/sdk-upgrades.md#try-rc1). Compare all 1,527 public contract rows against [0.85.0](https://github.com/moi-meta/moi/blob/v0.85.0/api/0.85.0.scm), including the grammar and plugin ABI 2. Accept only fixes and necessary compatibility corrections.
- [x] Check the Windows installer with the source and prebuilt archives, the stable launcher, pinned CLI and language server, VS Code activation, Zed WebAssembly and both highlighters. [Clean runners](https://github.com/moi-meta/moi/actions/runs/50849081995) installed the SDK on Linux x64 and both Mac architectures. A fresh Android toolchain built a pinned counter that cold-started and preserved its count across Home and resume on the 16 KiB x86-64 emulator.
- [x] Verify [23 published packages](docs/sdk-upgrades.md#validation) across 112 resolver combinations and check offline rollback. Launch the combined release on all four desktop targets and the emulator. Keep Gradle task history separate across concurrent releases. Check both Android ABIs, store isolation and preview packages. Android ARM64 is build-only for RC1.
- [x] Check all 18 example sources for Windows and Android ARM64 and run 47 host tests across eight example projects. Use disposable fixtures for release checks. Keep example binaries manual and out of SDK downloads.

### 1.0.0-rc.2 · Production validation

- [x] [Exercise release builds](docs/testing.md#production-validation) on Windows 11 x64 and a Galaxy A34 running Android 16. Verify UI Automation, Android accessibility actions, keyboard navigation, validation, emoji selection, password privacy, modal focus and a 10,000-row list. Stress 180 window lifetimes and 24 idle Android resumes with pixel checks.
- [x] Build independent RC1 and RC2 releases of a [disposable library app](tests/production.moi). Check the signed Android update, 432 multilingual records, release identity, restart and Windows archive replacement. Exercise diagnostic recovery, file failure handling and GPU recovery on Windows.
- [x] Repeat the [package and rollback checks](docs/sdk-upgrades.md#validation), run the combined 16-package app on both platforms and verify that the CLI and editor server follow candidate changes and rollback. Check all 18 example sources for Windows and ARM64 without publishing applications.
- [x] Record [measurements and limitations](docs/testing.md#production-validation). Keep real screen reader listening, unplugged energy and extended application performance work on the [application validation list](#application-validation). Repeat affected compatibility and regression suites after a blocking fix and publish another candidate if necessary.

### 1.0.0 · Stable release

The [1.x versioning rules](README.md#versioning) apply. The 1.0 release uses the [0.85.0 contract](https://github.com/moi-meta/moi/blob/v0.85.0/api/0.85.0.scm) unchanged. See [production validation](docs/testing.md#stable-release-coverage) for the scope of the sign-off.

- [x] **Public contract.** Retain 1,527 checked contract rows, the application grammar and native plugin ABI 2. Protect the 40 stable libraries, document the three experimental libraries and retain four compatibility imports.
- [x] **Ecosystem.** Check all 23 active package releases across 112 resolution combinations, combined runtime fixtures, offline restoration and rollback. Preserve earlier pins.
- [x] **Platforms.** Support Windows x64, Android ARM64 and x86-64, and Linux x64 with Ubuntu 24.04 as the reference desktop. Keep macOS on Intel and Apple silicon in preview. Document hardware limitations by target.
- [x] **Usability.** Check Windows keyboard navigation, accessibility actions, physical TalkBack speech and mixed-script editing. Align the upgrade guide, examples and both editors. Track the remaining manual cases below.
- [x] **Reliability and performance.** Check signed updates, 432 persisted records, 24 Android resumes, 180 Windows window lifetimes and release scaling against the [regression budgets](docs/performance.md).
- [x] **Distribution.** Verified [moi 1.0.0](https://github.com/moi-meta/moi/releases/tag/v1.0.0), its signed tag and checksum list, the archives and notices, and all eight published downloads. See the [release evidence](docs/testing.md#stable-release-coverage).

## Application validation

Use real applications to find gaps before freezing an API. Keep application-specific policy and assets in the app. A new framework primitive should solve the same problem in another context and have tests outside its original consumer.

- [x] Measure Daybreak startup with both renderers, Folio scroll and search, and Sona panel and list interactions on an unlocked Windows desktop and a physical Galaxy A34. Record Windows live updates, Android artwork and active video workloads, and [SurfaceFlinger latch rates](docs/performance.md#0790-reference-runs).
- [ ] Reduce long frames during Sona Library opening and list motion. Check per-buffer presentation deadlines against 8.33 ms at 120 Hz and measure unplugged idle energy separately. Promote repeatable limits to CI only after matching hardware, renderer, profile and cache state.
- [ ] Recheck the [build goals](#0790--performance-and-build-speed) after reducing link and Gradle work. Investigate Windows live update latency and rendering oversized list artwork on Android.
- [ ] Finish the [assistive technology workflow](docs/testing.md#assistive-technology) with Narrator and Orca. Check pronunciation and duplicate status updates across readers. A listener verified TalkBack form labels, validation and PIN privacy on the A34.

| Application | Workflows to preserve and test |
| --- | --- |
| [Daybreak](examples/daybreak) | Task editing, validation, calendar animation, theme changes and startup |
| [Sona](examples/sona) | Large libraries, gestures, media playback, custom drawing, sheets and fullscreen transitions |
| [Folio](examples/folio) | Offline editing, typography, folders, search, SQLite migrations, navigation and recovery |
| Electronics Toolbox | Bilingual input, responsive forms, native Android views, store flavors, billing, ads and signed updates |

- [ ] Repeat the [writing probe](docs/testing.md#mixed-script-editing) with desktop Chinese, Japanese and Korean input methods and physical ARM64 Android keyboards. Check candidate window placement, touch selection handles, keyboard insets, font fallback and shortcuts. Verify Folio through SQLite save, process restart, reopen, resize and language changes on devices.

### Proposed inventory and invoicing application

An offline-first business application would exercise connected records, dense data and long keyboard workflows that the existing media and productivity examples cover less thoroughly. Build it incrementally as a validation project. Its product feature list can evolve independently of the SDK release.

- [ ] During 0.74–0.77, create and edit customers, products and invoices. Exercise line-item validation, searchable tables, large datasets, desktop shortcuts, responsive mobile layouts, Persian and English, and accessible navigation.
- [ ] During 0.78–0.79, model SQLite relationships and migrations. Interrupt writes, restore drafts, measure long lists and test import and export with realistic datasets. Try network synchronization with retries and conflicting edits while keeping local work available offline.
- [ ] During 0.80–0.85, test printing and PDF export through optional integrations. Package and upgrade the app from a clean checkout. Feed reusable findings into the framework or independent packages.

### Ongoing quality and compatibility

- [ ] Keep [package discovery, installation, upgrades, conflict rollback and removal](tests/integration/registry.ss) in CI. Extend coverage to the SDK version boundary, offline restoration and [package-defined forms](tests/integration/extensions.ss). Check the [MIT notice](LICENSE) and separate dependency notices in packaged apps.
- [ ] Expand visual and interaction regressions across themes, scaling, screen sizes, renderers, keyboard navigation, screen readers, input methods and mixed scripts. Test platform fallbacks and the absence of unused modules. Keep release workloads separate from development diagnostics.
- [x] Run [the standalone release check](tests/integration/live.ss) on Windows x64 and Android x86_64. Pick a control, edit behavior, rewind an event, tune a transition and save selected changes. A temporary helper yields 909 in development. A cold release from a clean Git checkout yields the saved −95 on both targets.
- [ ] Inspect releases for the correct runtime, boot images, assets, native libraries and notices. Exclude the development compiler, REPL, inspector, session data and recorded history. Keep example compilation and publication manual and explicitly requested.
- [ ] Expand native Linux coverage across GPUs, display scaling, input methods and Orca. Before promoting macOS, validate both architectures on real desktops, including VoiceOver, performance, installation, signing and distribution. Document any remaining gaps in the [capability matrix](docs/capabilities.md).

## Work deferred beyond 1.0

Revisit optional `moi-auth`, `moi-qr`, `moi-archive` and `moi-image` as concrete apps require them. Keep maps and rich text outside the 1.0 scope. Review existing routing and notification support before proposing additional packages.

Keep these investigations independent of the stable release. Revisit them when a real application demonstrates the need and the underlying platform or API is ready.

- [ ] Revisit a visual drag-and-drop designer and advanced live-edit persistence, including selective multi-file review and automatic animation rewrites. Existing [live editing](docs/development.md) and [motion previews](docs/motion.md) already let developers try changes and save source.
- [ ] Explore advanced data grids, spreadsheet controls, rich text editing and integrated cloud synchronization separately. Use the business application's findings to decide which parts belong in packages.
- [ ] Evaluate additional specialized native services and new first-party packages individually. Keep the default SDK usable without optional dependencies.

### Optional packages

- [ ] Ship `moi-settings` for ordinary preferences. Provide declared defaults, validation, reactive reads, versioned migrations and recovery. Upgrade Sona without losing older preferences. Keep credentials out of settings.
- [ ] Prototype optional `moi-material`, `moi-glass`, `moi-cupertino` and `moi-fluent` styles with existing controls and accessibility fallbacks. Keep the default theme independent.
- [ ] Review remote image loading and disk caching for `moi-image`, recording and signal processing for `moi-audio`, and richer chart and Markdown rendering. Keep media downloads opt-in.
- [ ] Evaluate `moi-routing`, `moi-notifications`, `moi-pdf`, `moi-maps`, `moi-qr`, `moi-calendar` and `moi-editor` against real applications, existing APIs and platform support. Prefer separate versioned packages.

### Other platform investigations

- [ ] Investigate iOS with a small compiled Chez and SDL3 application. Validate runtime and executable-memory requirements, signing, device deployment and distribution before committing to a port.
- [ ] Evaluate the web separately. Prototype the compilation, rendering and browser integration needed to run a shared Scheme view, then measure download size, startup and interaction latency.

## UI direction

Keep layout and behavior independent of appearance. The default should feel like moi, with the mint accent and pixel robot in the demo. Applications should be able to replace the entire theme and still use the same controls. Follow platform conventions for interaction, text input and accessibility.

The current glass surface uses a translucent tint and rim. Keep reduced-motion, reduced-transparency and low-cost rendering options available as effects evolve.

## Initial validation

[Chez lists Android AArch64 support](https://github.com/cisco/ChezScheme#readme). The prototype boots a matching runtime and compiled Scheme application, allocates memory and calls C inside the APK.

### 0 · Establish the build environment

- [x] Use Windows x64, Visual Studio 2022 and the Android NDK. The Windows Chez bootstrap and its Zuo tool successfully generated both target compilers.
- [x] Pin the Chez revision, SDL3 Android archive, JDK, Gradle wrapper, Android Gradle plugin, SDK, NDK and CMake in the build configuration. Choose a minimum Android API compatible with the dependencies and use it in both native builds.
- [x] Add a preflight check for Visual Studio and SDK components. Verify the Android ABI and page size in the emulator tests. Both test images ran Android 11 with 4 KB pages.

### 1 · Build two independently testable pieces

| Work | Deliverable | How to verify |
| --- | --- | --- |
| Android shell | Start from the [SDL3 Android template](https://wiki.libsdl.org/SDL3/README-android) with its AAR, Prefab, Gradle and CMake. Subclass `SDLActivity`. Create a window and renderer in C. | Install the APK, draw a solid color, background and resume, then close and reopen. |
| Chez runtime | Build host Chez. Generate target boot files and a cross-compiler from the same revision. Cross-compile the position-independent kernel and dependencies using [NDK Clang](https://developer.android.com/ndk/guides/other_build_systems). | Check the target architecture, link the kernel into a test shared library, and verify that no host libraries leaked into it. |

Use the [Chez cross-compilation instructions](https://github.com/cisco/ChezScheme/blob/main/BUILDING). Try `tarm64le` for the Chez machine type and `aarch64-linux-android<API>` for Clang. Check the [configure script](https://github.com/cisco/ChezScheme/blob/main/configure) for Android settings inferred from the host. Record the working flags, generated headers and artifact paths. Use the generated `xpatch` on the host to build an [application boot file](https://cisco.github.io/ChezScheme/csug/use.html) that sets `scheme-start`.

### 2 · Boot Chez inside the APK

- [x] Link the kernel into the SDL app's native library. Package matching `petite.boot` and `app.boot` as assets. Start with a precompiled app that needs no compiler on the device.
- [x] On SDL's main thread, initialize Chez and register both assets with `Sregister_boot_file_bytes`. Keep the buffers alive through `Sbuild_heap`. Register the C logging function in the heap initialization hook so Scheme can resolve it during startup. Invoke `Sscheme_start` through [Chez's embedding API](https://cisco.github.io/ChezScheme/csug/foreign.html).
- [x] Have Scheme compute a value, log it through the C function, force garbage collection and repeat. Log startup stages so asset, linking and heap failures are distinguishable.

**Pass when** three cold launches produce the expected values before and after collection. If this fails, isolate the boot files, ABI and executable-memory handling in the small test app. Check the kernel build flag `WRITE_XOR_EXECUTE_CODE` and [Android page-size compatibility](https://developer.android.com/guide/practices/page-sizes) before expanding the bindings.

### 3 · Put Scheme in control of the screen

- [x] Expose event polling, clear, text and present through a small C interface. Use scaled [SDL debug text](https://wiki.libsdl.org/SDL3/SDL_RenderDebugText) for the ASCII greeting. Keep the event loop, message and drawing decisions in Scheme.
- [x] Handle urgent lifecycle events in native callbacks. Suspend drawing in the background, recover on resume and handle renderer resets. Keep Scheme execution on the SDL main thread.
- [x] Provide one documented command that builds the debug APK from a clean checkout after setup. Run the greeting-change test above, then background and resume five times. Save the APK, device details, startup log and screenshots for both greetings.

## Completed prototype work

1. **Touch and haptics.** The demo counts taps in Scheme. Each tap increments once and requests one [Android haptic effect](https://developer.android.com/develop/ui/views/haptics/haptic-feedback) through a C function, [JNI](https://wiki.libsdl.org/SDL3/SDL_GetAndroidJNIEnv) and a Java method. The counter works even when haptics are disabled or unavailable.
2. **Device services.** The demo uses [SDL battery information](https://wiki.libsdl.org/SDL3/SDL_GetPowerInfo) and accelerometer readings, with an unavailable state for missing data. The [permission test](tests/integration/permissions.ss) covers grant, denial and closing the app mid-request. Scheme receives the result on its event loop.
3. **Reusable libraries.** The same greeting runs on Android and Windows. Each target provides a separate adapter for haptics and permissions.

## Source layout

| Directory | Responsibility |
| --- | --- |
| `tools/` | Check prerequisites, build Chez, compile Scheme and stage assets |
| [`platforms/`](platforms/) | Android packaging and the four OS hosts and adapters |
| [`platforms/shared/`](platforms/shared/) | Shared runtime, SDL rendering, optional services and public plugin headers |
| `scheme/` | Portable event loop and Scheme interfaces to native functions |
| [Examples](examples/) | Runnable applications, including Daybreak, Sona and Relay |
| [Editors](editors/) | VS Code and Zed clients for the SDK language server |
| [Guides](docs/) | Application, platform and contributor documentation |
| `tests/` | Scheme tests, device smoke checks and expected log output |
