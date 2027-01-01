# Testing moi

## Shader checks

Run `moi tools test-cli` for layout, linkage, lexical expansion, type errors and storage guards. Run `moi test --suite graphics --target windows --renderer gpu` with Direct3D 12 and again with `SDL_GPU_DRIVER=vulkan`. Compare with `--renderer software`. The test samples the image produced by generated and handwritten shaders and checks the contents of the application archive. The macOS suite also compiles the graphics and compute examples. Run `moi test --suite live --target windows --application` to test an invalid edit followed by recovery.

Run `scheme --script tests/shader-benchmark.ss` with Chez 10.4.1 from the checkout. On Windows x64, a run of 2,000 iterations took 54 ms to parse and check Ripple, 72 ms to emit all three canvas sources from a checked program, 204 ms to check and emit the Sprite pipeline and 52 ms for Scale. These are host costs, excluding driver compilation and GPU execution. With `MOI_BUILD_TRACE=1`, four Windows release builds of the same three-filter fixture showed six cache hits on the unchanged build, two recompilations after changing one expression, then six hits after restoring it.

The desktop `moi-gpu` release probe compares 65 vec4 records to a CPU calculation, including a partial final workgroup. Run with both `--smoke` and `--renderer-reset` to check cleanup and stale jobs. Production code should poll once per frame. Only the test waits for a bounded interval to collect its result.

## Base64

Run `moi test` for RFC vectors, every split point through 256 binary values, both alphabets, noncanonical tails, empty slices, mutable inputs and terminal errors. The release probe uses a 1 MiB bytevector, one warmup, then five measured runs. The stream round trip uses 65,537-byte slices, discards decoded chunks and counts the bytes. The allocation column includes the output. Chez strings use four bytes per character.

| 2.15.0 release probe | Windows x64 | Android x86_64 emulator | Median Scheme allocation |
| --- | ---: | ---: | ---: |
| Encode | 14.91 ms | 29.58 ms | 5,592,480 B |
| Decode | 18.76 ms | 33.28 ms | 1,048,640 B |
| Stream round trip | 35.04 ms | 63.04 ms | 6,642,608 B |

Both ran on an Intel Xeon E-2176M. The API 35 emulator used 16 KiB pages. The timings cover CPU work before rendering. Run `moi test --suite base64` on desktop or append `--target x86_64 --serial emulator-5588` on a dedicated emulator. Use `--target arm64-v8a` without a serial to check compilation only.

## System integration

Run these suites from the checkout. Use a disposable desktop session for protocol tests. The fixtures use isolated registration data and controlled services.

```sh
./moi test --suite notices
./moi test --suite native-services --service windows
./moi test --suite links
./moi test --suite file-handlers  # Windows only
./moi test --suite capabilities
```

- The [notification fixture](../tests/integration/notices.ss) replaces only the service in a copy of the SDK. It stalls a request for 350 ms against a shortened 250 ms deadline (production uses three seconds). Check admission of 16 requests, immediate rejection of the 17th, cancellation, timeout, reuse after a late answer and shutdown. The native service test queries authorization without asking for permission.
- In the 2.20 release fixtures, enqueue took under 1 ms on Windows x64 and 1 ms on Ubuntu 24.04 x64 under WSL2. A cached status query averaged 5 ns and 4 ns respectively. The [Linux test](../tests/linux-preferences.c) measured 8.7 ns per cached contrast query over 100,000 reads and exercised a private portal's replies, signals and restart. These CPU measurements exclude notification delivery and rendering.
- On Linux use a session bus and Xvfb as in the [Linux guide](linux.md). Run `--suite linux` for portal and desktop variation tests. For Android add `--target x86_64 --serial DEVICE_ID` to the capabilities, links, native service and notification probes. Check contrast on both sides of API 34.
- The [link suite](../tests/integration/links.ss) observes cold and running events separately. A forwarding process exited in 350 ms on Windows and 363 ms on Linux in one local run each. This includes process startup and excludes any guarantee about the frame shown to the user.
- Before shipping a product, verify real alert permission prompts and display, chooser selection and dismissal, competing handlers and uninstall on each supported desktop. Check Android high contrast text on API 36 or later. The controlled probes do not cover those manual steps.

## Capability queries

Run `moi test --suite capabilities` on desktop or add `--target x86_64 --serial emulator-5554` on a dedicated Android emulator. With no serial the Android test inspects the release binary only. The core and optional builds both exercise [preference readers](system.md#reading-a-setting-without-a-fallback). The tests check expected missing settings and real readings independently of the catalog, without changing preferences. The [host tests](../tests/capabilities.ss) also supply deterministic off, on, absent and scaled values. Run `moi test --suite native-services --service windows` for the window and notification contract.

The core probe performs one warmup, then measures elapsed monotonic time per call over 100,000 catalog lookups or 100 native reads. These are averages from one 2.18.0 release run on a Xeon E-2176M. The emulator used API 35, x86-64, 16 KiB pages and a 720 × 1280 display. Rendering is outside the timed section.

| Operation | Windows x64 | Android emulator |
| --- | ---: | ---: |
| Named target, accessibility selection | 16 ns | 39 ns |
| Linked implementation, share result | 15 ns | 75 ns |
| Current reduced motion setting | 2,896 ns | 633 ns |

These numbers describe the cost of each query in its own environment. The emulator cannot predict physical ARM64 timing. Avoid polling the OS during a draw. Use `system/watch!` and keep settings in application state.

## Positioned text

Run `./moi test --suite offscreen` on desktop. For Android add `--target x86_64 --serial emulator-5554` using the serial from `adb devices`, or use `--target arm64-v8a` for a build-only check. [The probe](../tests/offscreen.ss) compares straight paths pixel for pixel with ordinary labels on the same host. It checks mixed directions, accents, joined emoji, repeated curved draws, clipped opacity, invalid paths, overlong input and scoped font expiry.

The 2.17.0 release probe used a Windows x64 Xeon E-2176M and a 720 × 1280 Android API 35 x86_64 emulator with 16 KiB pages. Times below are microseconds per call after warm-up, rounded. They measure CPU time elapsed while preparing or submitting a draw. They exclude presentation and readback. The clipped comparison approximates the earlier technique, using 48 overlapping clips and rotations of one cached mixed Persian and Latin label. The path uses 48 segments with a shared texture. This is a microbenchmark, not a frame-rate measurement.

| Target | Shape a line, 50 calls | Draw path, 100 calls | Draw slices, 40 calls |
| --- | ---: | ---: | ---: |
| Windows Direct3D 11 | 44.26 | 7.64 | 235.30 |
| Windows software | 44.57 | 11.56 | 771.19 |
| Windows SDL_GPU Direct3D 12 | 50.96 | 6.99 | 259.15 |
| Android emulator OpenGL ES 2 | 437.41 | 10.23 | 822.95 |

The line itself costs more to prepare than to reuse. Cache it while animating the path. The Android emulator is useful for correctness and comparison within one run. Physical ARM64 device timing remains unmeasured.

## Android preference import

Use a checkout of [moi-settings 0.5.0](https://github.com/moi-meta/moi-settings/tree/v0.5.0) beside this SDK checkout. The Android fixture creates two private preference files in a disposable app. Never point it at production data.

```sh
./moi test --suite settings-import --source ../moi-settings --target windows
./moi test --suite settings-import --source ../moi-settings --target arm64-v8a
./moi test --suite settings-import --source ../moi-settings --target x86_64 --serial emulator-5554
```

Use the serial from `adb devices`. Omit it for a build-only Android check. The suite inspects the release module list and Android DEX, then rebuilds the same project with only the store. A connected emulator also verifies import, a force-stop, recovery on restart and unchanged preferences. Windows checks both the desktop fallback and the portable store. The package probe covers damaged files, retries and preserving a newer save.

Release measurements for moi 2.16.0 and moi-settings 0.5.0 on an Intel Xeon E-2176M are medians of five batches. The Android emulator ran API 35 x86_64 with 16 KiB pages and OpenGL ES 2. These measure Scheme and local file operations, independent of frame rendering.

| Operation | Windows x64 | Android emulator | Calls per batch |
| --- | ---: | ---: | ---: |
| Fill and validate defaults | 256 ns | 709 ns | 10,000 |
| Retry with existing snapshot, including file I/O | 304 µs | 43 µs | 50 |
| Decode seven selected fields | Android only | 3.52 µs | 1,000 |

The decode measurement excludes Android storage and service round trips. ARM64 passed release build and inclusion checks only. These timings do not predict phone performance.

## Keyboard commands and snapshots

Run `moi test` for focused and nested shortcuts, inert ancestors, duplicate keys, modal entry and exit, keyboard traversal, IME composition and accessibility activation. Run `moi test examples/folio` and `moi test examples/folio --screenshots` for the model and the real search view in the software test host.

Run `moi test --suite commands` and `moi test --suite offscreen` on desktop. For each Android probe add `--target x86_64 --serial emulator-5584` on the dedicated 16 KiB emulator. Omit the serial for an ABI build check. The commands suite instruments a disposable SDK copy. It feeds SDL keyboard, composition and committed text events through the primary window input path. It checks wrong-window and modifier rejection, repeat, same-model focus, opening a sheet, immediate text entry, select-all and submission. It does not exercise a physical keyboard layout or a real IME.

The 2.14.0 release probes measured these costs on an Intel Xeon E-2176M development PC. The input benchmark uses a tree of 100 buttons, targets the last control 2,000 times and dispatches a root binding 10,000 times from that control. Each average excludes initial setup and OS input delivery. A focus lookup allocated 144 Scheme bytes and dispatch allocated 64 bytes on both targets.

| Target | Focus lookup | Command dispatch |
| --- | ---: | ---: |
| Windows x64, SDL software | 3.93 µs | 2.55 µs |
| Android 15 x86-64 emulator, OpenGL ES | 27.83 µs | 14.77 µs |

The offscreen probe interrupts 12 theme captures and compares every subsequent frame byte for byte with the expected theme. It checks transparent shadow edges, strict rejection, prohibited backdrop operations and restoration of the previous policy. A 64 × 64 frame with a fallback shadow averaged 0.39 ms on Windows Direct3D 11, 0.51 ms on Windows software, 0.99 ms on Windows SDL GPU and 2.11 ms on the Android emulator over 40 synchronous captures each. Larger readbacks and physical devices can differ substantially.

## Android drag latency

Run the [drag probe](../tests/integration/input-latency.ss) on an unlocked
portrait test phone. The command builds an instrumented **release** in a
scratch SDK, installs a new test package, drives the foreground list with
ADB and removes the app. It changes no phone settings.

```sh
moi test --suite input-latency --target arm64-v8a --serial SERIAL --physical --runs 3
moi test --suite input-latency --target arm64-v8a --serial SERIAL --physical --runs 3 --renderer default
```

Each run interleaves three one-second swipes over a 10,000-row lazy list.
The first uses the SDK setting, the next forces touch-generated mouse
events on, the last turns them off. The SDL poll sentinel stays enabled.
`moved` counts frames with fresh motion. `frames` includes repainting the
same position. The [recorder](../tests/input-latency.h) times the selected
SDL sample at paint and after a successful `SDL_RenderPresent`. This omits
hardware sampling, Android delivery before SDL and display scanout.

Galaxy A34 (SM-A346E), Android 16, ARM64. Each table entry is the median
of three swipe results for that setting. Time columns give p50 / p95 in
milliseconds. The comparison used the same recorder on 2.13.1 with the
new default-setting assertion omitted.

| SDK and renderer | Mouse copies | FPS | Fresh frames | Paint age | Present return age |
| --- | --- | ---: | ---: | ---: | ---: |
| 2.13.1 Vulkan | Default on | 119.9 | 118 | 81.64 / 120.64 | 88.95 / 128.28 |
| 2.13.1 Vulkan | Forced off | 120.0 | 61 | 11.90 / 15.43 | 20.11 / 22.97 |
| 2.13.2 Vulkan | Default off | 120.2 | 118 | 6.18 / 7.68 | 13.63 / 14.92 |
| 2.13.2 Vulkan | Forced on | 120.0 | 117 | 6.54 / 7.72 | 13.95 / 15.00 |
| 2.13.2 OpenGL ES | Default off | 120.2 | 117 | 7.08 / 8.27 | 14.44 / 15.76 |

Use `--target x86_64 --serial emulator-5584` without `--physical` for a
functional check on the dedicated 16 KiB emulator. Compare timing on the
same hardware and refresh rate. Use `moi test --suite multitouch --target windows`
for deterministic [queue regressions](../tests/multitouch/README.md) including
release, cancellation, device changes, pen mappings and rapid reversals.
The fixture injects SDL events. Physical mouse and stylus behavior still
needs a peripheral check.

## Aligned crops and sheet entry

The [offscreen release probe](../tests/offscreen.ss) crops six regions of a
320 × 320 pattern inside a circle. It checks all four channels against the
same draw without per-layer clips. The two results must be byte-identical.
Against the input bytes the Windows paths were exact. OpenGL ES on the
Android emulator rounded some gradient values by one level in both draws.

On Windows x64 (Xeon E-2176M), one warm run of 100 batches measured the
following CPU submission times in microseconds per six crops. The 2.13.0
baseline recorded the mismatch before the assertion was enabled. Readback
is outside the timing. These measurements vary with machine load.

| Renderer | 2.13.0 | 2.13.1 |
| --- | ---: | ---: |
| Direct3D 11 | 42.02 | 32.22 |
| SDL software | 48.87 | 31.65 |
| SDL_GPU Direct3D 12 | 36.02 | 30.19 |

Run `scheme --libdirs scheme --script tests/identity-bench.ss sheet` to
measure first reconciliation on fresh headless trees. On the same host,
medians over seven sets of 1,000 mounts were 9.12 µs without a focus
request and 11.29 µs with one. This measures Scheme work only. The
[control tests](../tests/controls.ss) deliver text before the first tick
and check focus after Tab, early dismissal and reduced motion.

## Streaming transfers

Run `moi test --suite network` on desktop or append `--target x86_64 --serial SERIAL`
for a dedicated Android emulator. Use `--target arm64-v8a --build-only` to
check release packaging without a device. The loopback server and client
reuse small buffers. The test pauses the consumer every 128 reads, checks
the final byte and length, and rejects a single whole-body allocation by
requiring total Chez allocation below half the payload. It also checks
abandoned ports, deadlines, cancellation after progress, truncation,
redirects, partial content and chunked responses at and above budget.

| Release probe on Xeon E-2176M | Bytes downloaded | Progress calls | Elapsed | Chez bytes allocated |
| --- | ---: | ---: | ---: | ---: |
| Windows x64, WinHTTP | 68,157,457 | 2,081 | 216 ms | 409,872 |
| Android x86_64 emulator, OkHttp over adb reverse | 68,157,457 | 8,321 | 4,846 ms | 1,311,200 |

These are individual loopback runs including the artificial pauses and file
replacement. They measure Scheme allocation, excluding native and JVM memory.
The renderer is outside the measurement. Emulator timing does not predict
phone throughput. The transfer pump consumes at most 32 KiB per step.

Run `moi test --suite native-services --service documents` for empty files,
callback failures, cancellation before replacement, exact budgets, closed
ports, missing providers and temporary-file cleanup. For a provider test,
select a disposable Android document, write and reread it, then interrupt
a second copy. The provider may retain the partial write. Keep original
documents out of this test. A separate Android x86_64 release check used
the system Downloads picker, copied 196,609 bytes out and back, compared
the bytes, then rewrote and read back a two-byte file.

## Canvas geometry

Run `moi test` for the dash iterator and editor regressions. Run
`moi test --suite offscreen --target windows` for the release raster
probe. On Android use `--target x86_64 --serial SERIAL` with a disposable
emulator. The probe checks a rotated, reflected and nested clip, restored
state after exceptions, texture sampling, Sona artwork, a dashed right
angle and a closed dash that should equal a solid stroke.

On an Intel Xeon E-2176M, these are microseconds per operation from one
2.12.0 release run. Each batch repeats 100 times after warmup. The first
three columns measure CPU submission inside a 64×64 target, excluding
final readback. The last measures splitting a 512-point line in Chez.
The host was also running validation jobs. These observations measure
individual operations. Frame times also depend on GPU and display work.

| Renderer | Plain image | Rounded clip | Dashed stroke | Split 512 |
| --- | ---: | ---: | ---: | ---: |
| Windows x64 Direct3D 11 | 1.82 | 24.49 | 19.18 | 121.08 |
| Windows x64 SDL_GPU | 0.73 | 12.67 | 17.05 | 61.19 |
| Windows x64 software | 1.29 | 37.68 | 32.23 | 88.63 |
| Android x86_64 emulator, OpenGL ES 2 | 3.68 | 65.92 | 37.76 | 251.11 |

All four paths produced intermediate alpha around a radius-24 circle
with no holes inside radius 21 and no leaks beyond radius 26. The
Android timing is specific to the emulator. ARM64 has a separate build check.

On Windows also compare the Motion and Chart Studio screenshot suites
against the previous baselines. Pixel alignment for flat-ended software
strokes must leave solid curves, grid lines and round caps unchanged.

## Localized numeric input

Run `moi test examples/folio` for saved text, mixed keyboards and queries.
The [package regressions](https://github.com/moi-meta/moi-i18n/blob/v0.7.0/tests/check.ss)
cover 468 round trips through English, Persian and Arabic formatting
at 0–12 decimal places. They also cover invalid grouping, mixed separators,
direction marks, incomplete edits and the 4,096-character boundary.
With both repositories side by side, run the following from the SDK.
Use a semicolon between library directories on Windows.

```sh
scheme --libdirs '../moi-i18n/src:scheme' --script ../moi-i18n/tests/check.ss
scheme --libdirs '../moi-i18n/src:scheme' --script ../moi-i18n/tests/bench.ss
moi test --suite package-probe --source ../moi-i18n --target windows
```

These are seven-batch **host** medians on Windows x64, Xeon E-2176M,
Chez 10.4.1. The [benchmark](https://github.com/moi-meta/moi-i18n/blob/v0.7.0/tests/bench.ss)
checks results and reports allocation including returned values. Timing
varies with load and does not gate CI.

| moi-i18n 0.7.0 | ns per call | Bytes per call |
| --- | ---: | ---: |
| Unchanged ASCII search key | 68 | 0 |
| Mixed-script search key | 89 | 48 |
| Localize digits | 221 | 96 |
| Parse English / Persian / Arabic | 346 / 572 / 380 | 160 / 160 / 128 |
| Reject invalid grouping | 174 | 96 |
| Format and parse | 1,979 | 1,872 |
| Parse 4,096 digits | 276,210 | 478,684 |

The archive passed release probes on Windows x64 and an Android x86-64
emulator. Android ARM64 was cross-compiled only. Run `moi test --suite extensions`
for package hover, signatures and navigation and `moi test --suite api`
for current and older package documentation.

## Paragraph layout

Run `moi test` for the [host cases](../tests/views.ss) covering reflow,
scroll height, narrow rows, padding, graphemes, mixed direction, overflow,
cache keys and accessible names. The [offscreen probe](../tests/offscreen.ss)
also checks pixel bounds, a blank line and right alignment. It measures
100 layouts cycling through 40 widths, then 1,000 lookups at one width.
The short sample mixes Arabic and Latin text and an explicit newline.

| 2.11.0 release probe | New layout | Cached layout |
| --- | ---: | ---: |
| Windows x64 Direct3D 11 | 42.54 µs | 0.55 µs |
| Windows x64 software | 44.19 µs | 0.60 µs |
| Windows x64 SDL GPU | 43.36 µs | 0.54 µs |
| Android API 35 x86_64 emulator, OpenGL ES | 197.72 µs | 1.31 µs |

These are per-operation means on an Intel Xeon E-2176M. The cold loop
misses moi's paragraph cache but may reuse native glyphs. Timings exclude
drawing. ARM64 was compile-checked only.

Run `scheme --libdirs scheme --script tests/identity-bench.ss` against
both SDK library trees to compare the cost of rebuilding 32 single-line
rows as their width changes. This headless Chez check uses the median
of seven batches of 1,000 rebuilds. With the subtree flags sharing one
word, both 2.10.0 and 2.11.0 allocated about 192.35 kB per tree on x64.
The host timings vary with system load and include no GPU work.

## Offscreen canvas

Run `moi test --suite offscreen` for the desktop, or append `--target x86_64 --serial emulator-5590` for Android. The [release probe](../tests/offscreen.ss) checks pixels, isolation from window transforms, nested capture, exceptions, typography with Arabic and Latin text, invalid fonts and scope cleanup. It measures 50 ink scans, 200 warm size searches and 20 complete 256 × 128 exports including allocation and synchronous readback.

| 2.9 release probe | Ink | Fit | Export |
| --- | ---: | ---: | ---: |
| Windows x64 Direct3D 11 | 1.85 ms | 10 µs | 14.13 ms |
| Windows x64 software | 1.20 ms | 7 µs | 0.53 ms |
| Windows x64 SDL GPU | 0.98 ms | 7 µs | 31.63 ms |
| Android x86_64 emulator OpenGL ES | 0.44 ms | 11 µs | 1.43 ms |

These are means from a single run. Export stalls while the GPU returns pixels. Keep a bitmap across frames and export on demand. ARM64 passed the release build check. Physical Android timing remains unmeasured.

## Photo import and exact regions

The [moi-imaging 0.3.0 probe](https://github.com/moi-meta/moi-imaging/blob/v0.3.0/tests/probe/main.moi) covers all eight EXIF orientations on nonsquare photos, truncated streams, invalid limits, independent budgets, self-copies, transparency and ordered overlap. A pixel oracle checks 100 combinations of clipped source and destination rectangles. Six strips from the same source must reconstruct a 320 × 320 image in less than 1,300,000 bytes of Scheme allocation.

Run `moi test --suite package-probe --source ../moi-imaging` and `moi test --suite code-image --target windows`. For an Android emulator use `--target x86_64 --serial emulator-5584`. The [release workload](../tests/fixtures/code-image/main.moi) imports Darkroom’s PNG and copies six horizontal strips into a blank bitmap. Each run takes the median of five calls after one warmup, including the bitmap copies. The table shows the median and range of three runs. Scheme allocation excludes codec memory.

| Workload | Windows x64 | Android 15 emulator | Scheme allocation |
|---|---:|---:|---:|
| PNG 1920 × 1280 → 384 × 256 | 25.21 ms (13.33–25.31) | 20.82 ms (20.21–24.47) | 787,040 B |
| Six strips, 256 × 256 | 0.44 ms (0.20–0.70) | 0.87 ms (0.32–1.15) | 787,840 B |
| Six strips, 1024 × 1024 | 7.39 ms (5.81–8.92) | 15.88 ms (11.39–70.03) | 12,584,320 B |

These are CPU operations on an Intel Xeon E-2176M with the default Windows renderer and a 16 KiB x86-64 Android emulator using SwiftShader. ARM64 passed the build check. Keep large batches outside the frame loop. Emulator timing does not predict phone latency.

The [native measurement tool](https://github.com/moi-meta/moi-imaging/blob/v0.3.0/engine/measure.c) generates deterministic gradients in a separate process. Each Windows x64 Release process decodes one fixture five times. Peak working set includes the executable, libraries, encoded input, codec workspace and result. The initial working set was 3.69 MiB. Timing is the mean per call. [Reproduction commands](https://github.com/moi-meta/moi-imaging/blob/v0.3.0/README.md#native-photo-benchmarks).

| Source | Result | Peak working set | Decode |
|---|---|---:|---:|
| PNG 1440 × 2960 | 400 × 822 | 5.23 MiB | 37.6 ms |
| Interlaced PNG 1440 × 2960 | 400 × 822 | 5.25 MiB | 63.4 ms |
| JPEG 4000 × 3000 | 400 × 300 | 4.81 MiB | 9.0 ms |
| Progressive JPEG 4000 × 3000 | 400 × 300 | 39.05 MiB | 63.2 ms |
| Lossy WebP 4000 × 3000 | 400 × 300 | 4.90 MiB | 54.4 ms |

Progressive JPEG retains coefficients between scans. File structure, codec and compression affect total memory, even at the same output dimensions. Limit source pixels as well as result size.

## Image adjustments

The [moi-imaging 0.2.0 release probe](https://github.com/moi-meta/moi-imaging/blob/v0.2.0/tests/probe/main.moi) checks clipped blur windows against exact Scheme sums. It covers invisible RGB, partially transparent layers, negative offsets, invalid controls and overflow on a white megapixel image. Run `moi test --suite package-probe --source ../moi-imaging` from the SDK checkout.

The [combined benchmark](../tests/fixtures/code-image/main.moi) runs under `moi test --suite code-image --target windows`. For Android use `--target x86_64 --serial emulator-5590` with your emulator serial. Each entry is the median of five calls after one warmup, including the bitmap copies. The input is a four-quadrant RGBA bitmap with opaque, translucent and fully transparent areas. Timing covers CPU work before the first frame and excludes rendering, decoding and file access.

| Operation | Windows 256² | Windows 1024² | Android 256² | Android 1024² | Allocated at 1024² |
| --- | ---: | ---: | ---: | ---: | ---: |
| Brightness +16 | 0.19 ms | 2.86 ms | 2.66 ms | 19.49 ms | 8.00 MiB |
| Contrast ×1.25 | 0.21 ms | 2.95 ms | 1.24 ms | 20.15 ms | 8.00 MiB |
| Swap red and blue | 1.22 ms | 19.65 ms | 2.84 ms | 50.68 ms | 8.00 MiB |
| Blur, radius 2 | 2.09 ms | 31.49 ms | 4.73 ms | 61.41 ms | 12.02 MiB |
| Blur, radius 64 | 2.94 ms | 33.70 ms | 7.09 ms | 93.79 ms | 12.02 MiB |
| Sharpen ×1 | 2.02 ms | 27.19 ms | 5.45 ms | 106.25 ms | 12.02 MiB |
| Source-over at 60% | 2.03 ms | 21.32 ms | 3.55 ms | 98.92 ms | 12.00 MiB |

These are individual release runs on an Intel Xeon E-2176M, Windows x64 with the default renderer and an Android 15 x86-64 emulator with SwiftShader. ARM64 passed the release build check. Emulator timings cannot predict phone latency.

Chez `bytes-allocated` measures allocation per operation, including the column workspace and returned bitmap. It excludes the pre-existing input and does not measure peak process memory. The test allows three full buffers, 16 bytes per column and 64 KiB of bookkeeping. A wider blur reuses the same column sums. Prefer a cached thumbnail for interactive edits. [Darkroom](../examples/darkroom/) shows how to reuse the original across selections.

## Image, barcode and Bluetooth packages

From the SDK checkout, run `moi test --suite package-probe --source ../moi-imaging` and repeat with `../moi-barcode`. Each command publishes a disposable ZIP and builds a release app against its digest. For an Android emulator append `--target x86_64 --serial emulator-5590` with the actual serial.

Windows x64 and Android x86-64 release probes verified [image round trips](https://github.com/moi-meta/moi-imaging/blob/v0.1.0/tests/probe/main.moi), corrupt dimensions, all eight EXIF orientations, alpha preservation and [seven code formats](https://github.com/moi-meta/moi-barcode/blob/v0.1.0/tests/probe/main.moi). The barcode test reads generated pixels and padded camera-style rows. Both ARM64 APKs built. A live camera remains a separate check.

Run `moi test --suite code-image --target windows` or `moi test --suite code-image --target x86_64 --serial emulator-5590` to exercise the [combined example](../tests/fixtures/code-image/main.moi). After warmup, 30 verified round trips from Persian text to QR, PNG, bitmap and text averaged **4.65 ms on Windows x64** and **6.60 ms on the x86-64 Android emulator**. The CPU work runs before the first frame and excludes GPU readback, file I/O and live camera capture. These are single release runs.

For [Bluetooth 0.2.0](https://github.com/moi-meta/moi-bluetooth/tree/v0.2.0/tests), compare the base, `discovery`, `ble` and `ble,discovery` release APKs. Both Android ABIs passed manifest and provider isolation checks. Only the scanning variants declare scan and legacy location permissions. The Android emulator exercised denied access and Home/resume. JVM tests exercise serial I/O and simulated GATT queue behavior. Before deploying to a peripheral, verify pairing, granted access, reconnect, actual packet sizes and notification delivery with that device.

### Bluetooth pairing

Run the [0.4.0 tests](https://github.com/moi-meta/moi-bluetooth/tree/v0.4.0/tests) with the base service and with `ble,discovery`. Check the modes on each key even when access is denied. Simulated tests cover permission errors, refusal, cancellation and retry. To check a fresh bond, use a consenting test peer, verify the initial paired lists, compare the OS confirmation codes and query both lists again. A settings launch alone cannot establish success.

The ARM64 release probe on a Galaxy A34 (Android 16) exercised denied and granted access, an existing bond and a fresh phone-initiated bond with a Windows PC. Both peers reported the new pairing. Windows and the Android API 35 x86_64 emulator opened settings. The Android probe paused and resumed with the same process ID on return. The Linux tests used a private BlueZ simulation. A physical RFCOMM or BLE data transfer needs a suitable peripheral.

The release [package probe](https://github.com/moi-meta/moi-bluetooth/blob/v0.4.0/tests/probe/main.moi) measures decoding the capability reply and checking for `:paired-rfcomm` after warmup. Median of five batches of 10,000 calls on a Xeon E-2176M host was 103 ns per call on Windows x64 and 106 ns on the Android x86_64 emulator. Each allocated 48 bytes per call. This excludes radio and OS dialog latency.

### Desktop Bluetooth

The [0.3.0 regression tests](https://github.com/moi-meta/moi-bluetooth/tree/v0.3.0/tests) exercise command framing and three independent mounts. A Windows x64 release with Direct3D 11 reported Classic and BLE ready and enumerated a paired device. Both scans returned zero nearby devices. The WinRT loopback test exercises binary reads, writes, disconnect and backpressure. Ubuntu runs a private D-Bus service that passes a real socket FD and simulates BlueZ device discovery, GATT values, writes and notifications.

Linux and macOS release probes run the Classic-only and combined packages. Android release APKs built for ARM64 and x86-64. The API 35 x86-64 emulator exercised denied and granted access and Home/resume. These checks do not verify a physical RFCOMM or GATT peripheral. Before deployment, exercise a paired serial echo device, a known read/write characteristic, notification delivery, adapter power loss and reconnect on the intended systems.

## Canvas resources and capture

On Windows, run the renderer suite below with `SDL_GPU_DRIVER=vulkan` and again with `SDL_GPU_DRIVER=direct3d12` on hardware that supports both. The probes resize the hidden startup window from 360 to 512 logical units wide. A colored marker at x = 476 must appear in all three smoke frames and both application screenshots, including after renderer resets. With Vulkan validation enabled, check for out-of-bounds copies as well as device loss. A PNG with the expected dimensions alone cannot establish that the copied pixels were valid.

Run `moi test --suite renderers --require-gpu` on a GPU-equipped Windows host. Omit the flag for a fallback-only machine. The release probe alternates two 4 MiB scenes in one slot with a retained sprite, tests failed replacements, shrinks, restores after reset and checks software recovery. A [separate plugin](../tests/layer/native/plugin.c) submits a GPU clear pass and tests replacement, stale tokens, reset and shutdown. The normal application loop cancels and supersedes requests. The [pixel assertions](../tests/integration/renderers.ss) decode two explicit PNGs and check transform, clipping, opacity and layer order. The package timing value is synthetic.

Run `moi test --suite graphics --target windows --renderer gpu` for shader diagnostics, archive entries and image-shader rendering. The macOS suite checks both compiled Metal stages. For Android, inspect the release APK for SPIR-V and run the graphics suite on the target device. Use `MOI_BUILD_TRACE=1` for cache reuse messages. Edit one stage and rebuild to check that only its variants recompile.

## Frame scheduling

Run `moi test` to replay the [frame tests](../tests/frame.ss) through the production Scheme loop using a scripted native clock. They cover idle waits, cancellation from input and timers, one-shot rearming, redraws with an unchanged model, missed frames and background time. Ten seconds of jittered presentation at each of 30, 60, 120 and 144 Hz should produce 300 steps at 30 Hz and 600 at 60 Hz.

Run `moi test examples/stride` for short presses, held movement during catch-up and focus reset. Build [Stride](../examples/stride/) with `moi build examples/stride --target windows --release` or the matching target. Check that the marker moves, holding Space accelerates it and a quick press counts once. Background and resume on a device and check the skipped-time counter. The scripted clock tests verify accounting independently of display pacing.

## Keyboard and mouse input

Run `moi test` for coordinate mapping, letterbox margins, fractional scale, resize and invalid geometry. The [native plugin fixture](../tests/services/plugin.ss) exercises the real SDL dispatcher in a desktop release. Use `moi test --suite native-services --service plugin --target windows` on Windows. The fixture injects events into its own queue. It checks physical and logical keys, simultaneous holds, repeats, short clicks, wheel direction, plugin interception, overflow, focus loss, suspend and resume, shortcut routing, text composition and secondary window isolation.

Run `moi test --suite capabilities` with and without a target to check release linkage and the platform matrix. Android targets without a serial check packaging only. For a manual desktop check, run [Ink](../examples/ink/), draw outside each edge and release. Return directly to the canvas and clear with one right click. On X11 the first button event after re-entry can lack a window ID. Only a watched window with mouse focus should receive that click. Check drag cancellation on focus loss and repeat after resizing. Check a text field and a shortcut in observe mode. Desktop capture and relative mouse behavior depend on the window manager.

## Touch input

Run `moi test --suite multitouch` on Windows or append `--target x86_64 --serial emulator-5584` for an Android emulator. With `--target arm64-v8a` alone the suite checks a release build. The [fixture](../tests/multitouch/native/contacts.c) injects two distinct 64-bit SDL finger IDs, expands the distance, cancels one finger and reuses an ID for a tap. It measures 10,000 view-tree moves separately from rendering. Device-generated contacts and trackpad behavior require a hardware check.

In a screen replay use `(seconds contact-down id x y)`, then `contact-move`, `contact-up` or `contact-cancel` with the same fields. Interleave IDs to test pinch. Use `(seconds pinch x y factor)` for an indirect zoom. For direct tree input, seconds comes last, as in `'(contact-down 1 50 80 0.1)`.

## Host regressions

`moi test` runs the [motion inspector regressions](../tests/motion-lab.ss). They load Daybreak’s calendar curve declarations into a headless panel, reverse a spring, compare a copied curve on an independent tree, and verify reduced motion, channel isolation, invalid arguments and unmount cleanup. The `live --application` suite also exercises track selection, scrubbing, curve export and both editors’ shared commands through a running app.

`moi test` covers [development history](development.md#inspect-and-rewind-state), including a headless edit with Folio’s model and a temporary asynchronous file writer. It checks exclusion, copy isolation, bounds, stale selections, one write across rewind and cancellation of old worker results. The live application suite runs the CLI, REPL and editor actions against the same app, verifies the displayed values and checks timer suspension, resumption and cancellation on a branch.

Run `moi test` for automatic UI identity regressions, including a 2,048-child group. Run `moi test --suite identity` for the [host benchmark](performance.md#automatic-ui-keys) and the [named versus positional comparison](performance.md#named-properties-and-positional-constructors). Use `moi test --suite live --target windows --application` to check inspector metadata and node reuse across reloads.

Use `moi test --suite list` to see the suites in your checkout. For a documentation change, compile complete samples with `moi check path/to/main.moi --target windows` on Windows or substitute the local desktop target. When a sample imports packages, use a project with those pins and run `moi deps` first. The [example directory](../examples/README.md) lists runnable projects and their model tests.

For an app you created, run `moi test Counter` from the directory containing `Counter/`. The [project guide](projects.md#check-test-and-run) explains how the CLI discovers tests.

For the framework, follow [Building from source](projects.md#building-from-source). Run `./moi test` on Linux or macOS and `.\moi.cmd test` on Windows. Integration suites use the same commands on each supported host. The Windows installer test needs PowerShell 7 to run the installer. Run builds and integration suites one at a time. Several tests replace the generated files for their target.

For [release performance checks](performance.md#release-workloads), use Tally, Daybreak, Folio and Sona. The Windows CI job checks Tally against [software rendering limits](performance.md#automated-release-checks) and exercises the analysis against synthetic traces. The [conformance probes](capabilities.md#conformance-checks) check the platform matrix, release size and optional module isolation.

Workloads and build-speed tests keep logs, traces and measurements in `build/workloads` and `build/speed`. Their temporary SDKs, projects and compiled files go in a separate `build/scratch` directory for each run. Packaging, native service probes and release isolation checks also discard their temporary files on success or failure. After a process interruption, use [`moi clean --dry-run`](projects.md#clean-build-outputs) to check for leftovers. The Windows installer suite creates a disposable SDK. The Unix bootstrap test needs a separate SDK directory.

Run `moi test --suite package-assets --target windows` and repeat with `arm64-v8a` or `x86_64` to check namespaced assets, binary fidelity, decoder inclusion, rejected paths and unused pins in release artifacts.

Run `moi test --suite ecosystem` on Windows to install five independent packages, run a component test, build all three release targets without an index, inspect packaged SVGs and notices and launch the Windows ZIP. Use `--registry https://moi-meta.github.io/moi-registry/registry-sdk2.json` for the live directory or `--source path/to/zips` for the same five local ZIPs. The [test project](../tests/ecosystem) includes both preview packages.

## Testing an app

The SDK includes `moi/test` for assertions and `moi/test/screen` for headless views. No package install is required. Put a file such as `tests/counter.moi` in your project. You can exercise functions and interactions in the same file.

```scheme
(import
  (open moi/test)
  moi/test/screen
  moi/view/tree)

(defevent update [count event]
  (on :increment [] => (+ count 1))
  (else => count))

(test-each "Increment" [before after]
  [[0 1] [4 5]]
  (expect (update before '(increment)) => after))

(test "Tap to increment"
  (defn counter [n] (tree/button :add (number->string n) '(increment)))
  (def page (screen/mount (counter 0) 320 60))
  (def event (screen/tap! page :add))
  (expect event => '(increment))
  (screen/render! page (counter (update 0 event)) 320 60)
  (expect (screen/text page :add) => "1"))
```

Use `screen/mount-at` and `screen/render-at!` with a `layout/bounds` rectangle to exercise an offset viewport. For example, `(screen/mount-at form (layout/bounds 429 0 360 640))` places a pane beside a sidebar. Use `screen/focused?`, `screen/role` and `screen/accessible-name` with the tree and a unique key. All three report missing and ambiguous keys. A role or label checks the model of the control. Use `tree/semantics` to also check whether assistive technology can reach it.

See [Daybreak's editor controls](../examples/daybreak/day/editor.moi) and [tests](../examples/daybreak/tests/model.moi) for sharing real actions between a painted app and a headless test. Import `moi/view/tree` for controls you want to test without a native renderer.

Run `moi test .` or `moi test . --filter increment`. The filter matches a case-insensitive substring of a test name including the row number, such as `Increment [2]`. Each file runs in its own Chez process. Imports and top-level setup still run, so put side effects inside named tests. A row’s expressions run only when selected. A failed named test leaves the remaining cases runnable. Failures, unmatched filters and file errors produce a nonzero exit status. Uncaught errors outside tests stop the run.

| Form | Contract |
| --- | --- |
| `(test "name" body ...)` | Use a nonempty name. Local definitions can follow actions. Keep mutable state local to the test. |
| `(test-each "name" [x y] [[1 2] [2 3]] body ...)` | Run an independent body for each row. Every row must match the argument count. |
| `(expect actual => expected)` | Evaluate actual then expected once each and compare with `equal?`. Failures report the source location and both values. |
| `(expect predicate)` | Require a truthy result. Use `(expect (eq? a b))` for identity or `(expect (= a b))` for numeric equality. |
| `(expect-near actual => expected tolerance)` | Absolute error must be at most the finite, nonnegative tolerance. |
| `(expect-raises error? expression)` | Require an exception accepted by the predicate. Other exceptions propagate. |
| `(with-fixture [port (open-input-string "ok") (close-port port)] body ...)` | Bind the resource and run cleanup when the body exits, including on failure. |

Use `screen/node` for unique keys, `screen/send!` for raw input events and `screen/advance!` to advance animations by seconds without sleeping. A tap returns the release message. Apply the reducer and render the next view yourself. `screen/pixel-differences` compares two decoded RGBA8 bytevectors given width, height and channel tolerance (0 through 255). The harness does not capture native windows, decode images or simulate OS services.

Chez scripts can import `(moi test)` and `(prefix (moi test screen) screen/)`. In a standalone script, a failing test raises immediately. Keep these imports in test files so they stay out of app builds.

### Screenshot tests

### Replaying input

Use a pure reducer and a view of one argument. Each step compares the next named baseline on one mounted tree. Times are nondecreasing absolute seconds from zero. The test clock advances before dispatch. A tap emits down and up at the key’s center at the same instant. Use separate pointer steps to test hold duration. Effects and external clocks stay outside the replay.

```scheme
(def record (screen/input-recorder))
(record 0 '(frame))
(record .01 '(tap open))
(record .06 '(down 54 32))
(record .08 '(move 80 37))
(record .09 '(cancel))
(record .14 '(frame))
(screen/check-replay "dialog" initial update view (record) 320 480 2 "fixed.ttf" 1)
```

You can also pass a list such as `'((0 frame) (.05 touch-down 40 20) (.10 up 40 20) (.2 blur))`. The first mismatch stops the sequence with its zero-based index, seconds and input. For example, frame 2 uses `dialog-2.png` and the usual expected, actual and difference files. The return value on success is the final model.

### Single frames

Put a separate suite in `tests/screenshots/main.moi`. This keeps ordinary `moi test .` runs independent of the desktop toolchain. Each invocation runs in a fresh directory with the project's staged assets. Only the compiled host is reused between runs. Import your project's views as usual. Here is a complete example.

```scheme
(import
  (open moi/test)
  moi/test/screen
  moi/ui)

(test "Back button"
  (screen/check-screenshot "back"
    (ui/button "Back" (on-click '(back)))
    160 56 2 0 #f 1))
```

Run `moi test . --screenshots`. A missing baseline fails and saves the actual PNG under the SDK's `build/screenshots/<id>/<host>/`. After reviewing the image, explicitly run `moi test . --screenshots --update-baselines` to write the PNG in `tests/baselines/`. Commit approved images with the suite. Use `--filter TEXT` to update only selected tests. A mismatch saves expected, actual and red-on-black difference PNGs, leaving the baseline untouched.

Arguments after the element are logical width, logical height, scale, elapsed animation seconds, default font asset (or `#f` for the host default), and inclusive byte tolerance per channel. A positive scale up to 8 must produce whole pixel dimensions up to 8192 per side. `screen/screenshot` takes the same arguments without the name and tolerance and returns packed RGBA8 bytes. The hidden SDL software renderer paints the normal controls and canvas callbacks. Use a bundled font such as `"fonts/Regular.ttf"` and the same host for repeatability. Platform text shaping can differ. Keep wall clocks, network data and OS surfaces out of fixtures.

## Integration runner

Integration suites can use `(same actual expected)` for structural equality or `(expect = actual expected)` for numerical equality. Both evaluate operands once from left to right and include the expression and values on failure.

`moi test` also compares literal foreign procedure declarations in the SDK and tools. Add package sources with `scheme --script tests/foreign.ss ../moi-playback/src ../moi-mpv/src` from the checkout. The check allows bytevector and raw pointer views of the same address. It compares Scheme declarations with one another. Native integration tests still need to exercise the C implementation.

Run `moi test` for the framework or `moi test path/to/app` for a project.
From a checkout, use `./moi` on Unix or `.\moi.cmd` on Windows. Set up the
target toolchain with `moi setup` first.

```text
moi test --suite list
moi test --suite runner
moi test --suite docs
moi test --suite language
moi test --suite build-cache
```

Each suite runs in a fresh Chez process. The runner gives each invocation its
own directory under `build/scratch` and removes it on success or error.
Child processes have a deadline. An unexpected exit reports the command and
captured output. The runner self-test checks quoting, merged output, timeout
and cleanup. The docs suite checks offline guides and SDK selection from
outside the checkout. It applies the example from the generated `AGENTS.md`
to a fresh app and runs its checks. The language suite checks source locations and diagnostics.
The cache suite changes macro dependencies without changing timestamps,
then exercises corrupt cache recovery.

| Command | What it checks |
| --- | --- |
| `moi test --suite lsp` | Real language server requests through the launcher, including diagnostics, hover and navigation. |
| `moi test --suite capabilities` | Build and run the [native capability](capabilities.md) probe with and without database and gamepad imports. Use the host desktop (under Xvfb on headless Linux) or add `--target arm64-v8a` or `--target x86_64` to inspect APKs. Add `--serial emulator-PORT` to sign temporarily and run both Android fixtures on a dedicated SDK emulator. |
| `moi test --suite device-modules --target windows` | Native symbols follow the imported modules after successive release builds. Also accepts Android ABIs. |
| `moi test --suite native-services --service plugin --build-only` | Compile and inspect a native plugin without launching an app. Set `--target x86_64` to check Android Java and resource packaging. |
| `moi test --suite profile-regression` | Compare profiler reports against synthetic inputs. |
| `moi test --suite core-scaling --target windows` | Measure computed and layout growth and reject a controlled edit in a release app. |
| `moi test --suite performance-regression` | Validate startup comparisons and detect missing or inconsistent timestamps. |
| `moi test --suite workload-regression` | Exercise workload reports, response ordering, texture counters and budgets with synthetic data. |
| `moi test --suite texture-scan` | Check Windows release PNG reuse and replacement under a fixed pixel limit. |
| `moi test --suite idle-regression` | Check battery interval calculations and malformed samples. |

The `core-scaling` suite builds a disposable release app. Windows CI uses SDL’s dummy video driver and software rendering. On a dedicated moi Android emulator, run `moi test --suite core-scaling --target x86_64 --serial emulator-5554` with its serial. Without a serial, an Android run checks packaging only.

Each CPU measurement uses the median of seven warmed samples with collection before timing. The two sizes alternate first position in each pair and each sample processes 16,000 inputs. This reduces bias from changing CPU clocks and sample length. Pass `--runs 5` to test five independent launches. Each must pass. Increasing distinct inputs from 500 to 4,000 or stack children from 400 to 3,200 must cost at most 24 times the smaller measurement, with a 0.2 ms floor on the limit for fast machines. This leaves room for allocation and scheduling noise while catching a return to quadratic growth. The suite also rejects an edit without changing the model and checks the focused editor on the next paint. These timings exclude presentation and GPU work.

### Paired gallery benchmark

For a paired Windows comparison, verify the [1.1.0 signature and checksums](https://github.com/moi-meta/moi/releases/tag/v1.1.0), then run the command below from the candidate checkout. To compare with RC1, substitute the [signed 2.0.0-rc.1 source ZIP](https://github.com/moi-meta/moi/releases/tag/v2.0.0-rc.1). Only the synthetic 10,000-row gallery accepts a source archive for paired runs. Both the gallery and production upgrade tests reject other archive digests. Both SDKs build before timing starts. Each pair alternates which SDK launches first. Use an even run count, keep the desktop visible and record the backend and refresh rate.

```powershell
.\moi.cmd test --suite workloads --target windows --app gallery --runs 6 --source dist/v1.1.0/moi-source.zip
```

The suite prints both summaries and saves each run. The results directory contains the candidate measurements and a `baseline/` directory with 1.1.0 measurements. Run `moi test --suite workload-summary --source DIRECTORY` to reproduce either summary. Each column reports the median of the per-run measurements. A supplied budget applies to the candidate.

### Stable 2.0 artwork scrolling

Run the following command on Windows with the [signed RC1 source archive](https://github.com/moi-meta/moi/releases/tag/v2.0.0-rc.1) in the indicated directory.

```powershell
.\moi.cmd test --suite workloads --target windows --app gallery --runs 6 --source dist/v2.0.0-rc.1/moi-source.zip
```

Six alternating release pairs on a Xeon E-2176M, Windows x64, Direct3D 11 and a 60 Hz display used the same recorder, 10,000 rows and eight 768 × 768 PNG assets drawn at 48 × 48. The table uses the same nearest-rank summary as the RC1 comparison below. Texture counts and peak memory cover the whole run.

| Measurement | 2.0.0-rc.1 | 2.0.0 |
| --- | ---: | ---: |
| Artwork frame time, p95 | 49.80 ms | 17.17 ms |
| Artwork FPS including first decode | 19.50 | 57.19 |
| Swipe frame time, p95 | 37.66 ms | 17.24 ms |
| Text scroll frame time, p95 | 17.12 ms | 17.22 ms |
| Artwork allocation per frame | 50.97 KiB | 50.97 KiB |
| Texture uploads | 1,209 | 66 |
| Peak cached pixels | 1,899,023 | 467,457 |
| Peak working set | 119.04 MiB | 78.43 MiB |
| Idle working set | 71.07 MiB | 71.01 MiB |
| Process to visible window | 397 ms | 416 ms |

All six pairs improved artwork frame time. RC1 varied substantially between runs. On 2.0 the first artwork frame still took 34–106 ms to decode the source files. The next 60 intervals averaged about 60 FPS in each run. These figures describe repeated artwork on this computer. Unique full-size covers, cold loading and lower-powered devices can behave differently. Use [pre-sized thumbnails](canvas.md) when first display latency matters.

A separate six-pair run against the [1.1.0 release](https://github.com/moi-meta/moi/releases/tag/v1.1.0) on the same machine measured 31.72 to 59.03 FPS including the first decode. Artwork p95 fell from 38.40 to 16.99 ms and uploads fell from 1,368 to 66. Each comparison uses its own alternating runs.

The [release texture test](../tests/texture-scan.ss) counts uploads independently of frame pacing. It draws eight thumbnails eight times, checks original dimensions and requires only eight uploads before testing a magnified draw and an atlas crop. The older full-size scan still exercises eviction. The shared cache remains limited to 2,097,152 pixels.

### Release comparison for 2.0 RC1

Windows x64, Xeon E-2176M, Direct3D 11, 60 Hz. Six alternating pairs of release launches used identical recorder code and the same gallery. Values are the workload summary's nearest-rank 50th percentile of each set of six measurements. Frame times are per-run 95th percentiles. The idle period includes one deliberate wake.

| Measurement | 1.1.0 | 2.0.0-rc.1 |
| --- | ---: | ---: |
| Process to visible window | 395 ms | 402 ms |
| Idle working set | 71.012 MiB | 71.031 MiB |
| Idle frames in four seconds | 1 | 1 |
| Wake to dispatch | 0.132 ms | 0.130 ms |
| Open / dismiss | 16.98 / 17.02 ms | 17.12 / 16.82 ms |
| Text scroll | 17.03 ms | 17.04 ms |
| Text scroll allocation | 45.69 KiB/frame | 45.69 KiB/frame |
| Artwork scroll | 34.92 ms | 37.65 ms |
| Artwork allocation | 50.97 KiB/frame | 50.97 KiB/frame |
| Swipe with artwork | 35.03 ms | 35.05 ms |

The artwork phase exceeded a 60 Hz frame budget on both versions. Two separate five-run batches in each order also showed a higher RC1 summary for artwork. In the paired test RC1 was faster in five of six pairs, with overlapping ranges (28.25–39.56 ms on RC1 and 32.34–42.79 ms on 1.1.0). Both recorded roughly 1,350 texture uploads per run. Recheck texture churn before stable. These desktop measurements cannot predict phone performance.

### Additional workloads

For a release workload, start with `moi test --suite workloads --target windows --app gallery,video --runs 1`.
See [performance](performance.md#release-workloads) for comparisons and trace analysis.
Run the [Linux desktop](linux.md) or [Mac desktop](macos.md) suite on the corresponding host.
The Windows accessibility suites use the system .NET Framework compiler for their MSAA and UI Automation clients.
The network suite uses the .NET 8 SDK on PATH or in `$MOI_SDK/dotnet8` for its local HTTPS and WebSocket server.

To add a suite, put a Chez script in `tests/integration/NAME.ss` and use the
helpers in [integration.ss](../tests/integration.ss). Keep fixtures under
`tmp` and exercise commands through `moi` or `bad`. A failing assertion
must exit nonzero. Add the invocation to the relevant platform workflow.

## Distribution and native view checks

Run these commands from the SDK checkout. The first packages local plugins and tests the project and target errors without an Android build. Each Android run resolves dependencies for both providers, checks missing and altered locks, then builds offline. Supply `--offline` to the suite to require a warm cache from the start.

```sh
moi test --suite distributions
moi test --suite distributions --build --target windows
moi test --suite distributions --build --target x86_64
moi test --suite distributions --build --target arm64-v8a
```

The Windows test checks the base ZIP and starts the executable. Android checks public metadata, permissions, queries, DEX classes, resources, assets and library markers in release APKs and bundles. Packaging validates native ELF load alignment on both formats and APK zip alignment. The [manual checks](../tests/fixtures/distributions/README.md#exercise-the-host) cover readiness, geometry, keyboard, navigation modes, disposal and stale callbacks. Host tests in `tests/ui.ss` exercise keyed updates and event rejection without Android.

Add `--serial emulator-5584` to either Android command to sign both fixture APKs with a disposable key and check startup, native view callbacks, Home and resume on a dedicated SDK emulator. Use the serial of a running test AVD that supports the target ABI. The suite removes its temporary apps. See [R8 diagnostics](distribution.md#shrinking-and-crash-reports) when investigating a release-only failure.

The initial runtime checks used Android 15 on the x86-64 16 KiB emulator with a locally signed release build. ARM64 was inspected at package level. The checks do not establish device performance, GPU renderer behavior, API 26–29 keyboard compatibility, TalkBack order or leak freedom for a third-party SDK.

## Host tests

The runtime stress cases cover 100 pause and resume cycles, a 10,000-event burst, 1,000 subscription replacements and ordered final writes on close. They check timeout, failure, late wakeups and cleanup. The native plugin fixture sends 10,000 redraw requests in one burst.

```powershell
.\moi.cmd doctor
.\moi.cmd test
.\moi.cmd test examples/daybreak
```

The first suite checks [Sona’s queue and playback behavior](../examples/sona/tests/queue.moi) and exercises Scheme services, the event loop, macros, layout, motion, themes, UI, the mascot model and performance comparison thresholds. The second checks Daybreak’s model and file recovery. Neither needs a window, an Android device or Python.

### Measuring build speed

Run `moi tools build-speed --target arm64-v8a --runs 3` from a Git checkout with a prepared SDK. On Windows also run it with `--target windows`. Each run extracts HEAD into a new directory, generates a counter and measures the first release build, then 1–15 unchanged builds paired with distinct label edits. One pair is the default. The check verifies boot file reuse and rejects stale output after an edit. Use `--warm-framework` to include a separate preparation step. Signing credentials are cleared for this process.

Find wall times, medians, nearest-rank p95 and phase measurements in `build/speed/<run>/results.json`. Read the logs alongside the report. A missing Gradle phase with a verified output hit means Gradle did not run. The first build uses a fresh checkout with prepared tools and may access the host's Gradle cache. Use at least 20 samples across runs to study tails. For small samples the reported p95 is the slowest observation.

The script reports milliseconds and bytes in `build/speed/<run>/results.json`. The reload value is the median of three project compilations after an initial warm-up. It excludes change detection, device transfer and drawing. The first build may include platform provisioning or Gradle downloads. For installation timing, use `moi test --suite install` on Windows. Add `--source path/to/moi-sdk-windows-x64.zip` to check a prebuilt SDK, reject corrupt archives, verify warm caches and build the first Windows release. The test uses a local archive of Git HEAD, a temporary user profile and a disposable SDK. On Unix, point `MOI_SDK` at an empty directory and run `sh tests/install.sh` to exercise the piped installer before Chez is available. On Linux, run `sh tests/install.sh --shells` with Bash, Zsh, Fish and util-linux `script` to test consent in a temporary home. The Nix and Guix jobs check that installation skips startup files inside their development shells.

### GitHub Actions

[SDK checks](../.github/workflows/checks.yml) runs the host, language, editor and documentation suites for pull requests and on `main`. A new push supersedes older automatic runs on the same branch or pull request. Manual runs remain independent. Feature branch pushes and version tags do not launch another build matrix.

[Stability](../.github/workflows/stability.yml) runs Windows and Android packaging in the background on relevant main and release branch pushes. Release branches and manual runs also exercise clean installation and Android builds on Linux and macOS. The [Linux](../.github/workflows/linux-desktop.yml) and [macOS](../.github/workflows/macos-desktop.yml) suites follow relevant changes to the platform or shared runtime. Registry snapshot updates alone skip platform builds. The [development shell checks](../.github/workflows/linux-shells.yml) cover Nix, Guix and shell activation. Emulator and device checks run separately.

Use the host result for routine review. Inspect failed background tests and rerun the affected workflow when needed. Before a release, verify the affected targets on the candidate commit. Select **Run workflow** when automatic filters skipped a required target. Keep **examples** off unless an example build was requested. The package migration workflow defaults to a clean install, bypassing the desktop cache. Never cache signing material, user profiles or release output.

## Runtime resilience

Use the following checks from a Windows checkout. The native tests build disposable release fixtures. They do not need an app signing key, a store account or a physical phone.

| Command | What it checks |
| --- | --- |
| `moi test` | Four busy worker slots, 64 jobs including those running, 1,000 replacements, ordered delivery, fair polling, paused results, cancellation after navigation, cleanup and shutdown deadlines. |
| `moi test --suite diagnostics` | Fail an update, its error observer and cleanup. Relaunch and check that only the original sanitized report survives. |
| `moi test --suite native-services --service database --target windows` | Trigger a full database with a page limit, roll back inside a nested transaction and block a second connection during migration. Check the original rows and schema after reopening. |
| `moi test --suite native-services --service files --target windows` | Corrupt the primary and then the backup, reject oversized input and block backup replacement. Check [snapshot recovery](services.md#recoverable-settings) and preservation of the originals. |
| `moi test --suite renderers --require-gpu` | Inject SDL display, render target and device events. After each reset, check the emptied texture cache, rerendered images, gradients, filters and pixel samples. Exercise device loss separately with software fallback. |
| `moi test --suite resilience` | Create, resize, paint and close 180 secondary windows with SDL’s dummy video driver and software renderer. Interrupt alternate paints. Replace one subscription per cycle and verify all 180 disposals on shutdown. |
| `moi test --suite reclamation --target x86_64 --serial emulator-5572` | On a dedicated [moi emulator](#android-emulators), resume an idle frame, rotate twice, background the app and kill it during a migration. Revoke camera access after recovery. Check permissions, a missing document, schema, stored data and screen pixels after relaunch. Substitute your emulator serial. |

The Windows x64 process test samples thread count, handle count, private bytes and working set after 20, 100 and 180 cycles. It allows up to two additional threads, 12 handles and 32 MiB of private memory after warm-up. Working set is reported for comparison. These limits catch large regressions. Use longer runs to investigate sustained growth. The GPU check uses an actual renderer with simulated events. Physically moving between monitors and losing a device still need hardware testing.

The Android fixture uses local records for a purchase, a save and a network write. Relaunch reads the saved page and checks one record per action. It never submits a transaction or takes a photo. For real remote operations, persist an operation ID and reconcile its outcome with the service before retrying. Neither a restored view nor an interrupted client can infer whether a server committed the request. The storage tests simulate write failures and database exhaustion, with no power cut or filling of the host disk.

## Production validation

Use [production.ss](../tests/integration/production.ss) to build two versions of a [small library app](../tests/production.moi) and verify their packaged releases. The first version writes 432 records with Persian, English and emoji to private storage. The update must read the exact bytes, report its own SDK and app versions and start again without reseeding. Omit `--source` to build both apps with the checkout, as the Windows CI job does. For a cross-SDK test, verify the signed checksums of the [1.1.0 source ZIP](https://github.com/moi-meta/moi/releases/tag/v1.1.0) first. Both production and gallery tests require its exact SHA-256 digest before extraction.

```powershell
$prior = 'dist/v1.1.0/moi-source.zip'
.\moi.cmd test --suite production --target windows --source $prior --runs 20
.\moi.cmd test --suite automation --background
.\moi.cmd test --suite resilience
.\moi.cmd test --suite diagnostics
.\moi.cmd test --suite core-scaling --target windows --runs 5
.\moi.cmd test --suite compat-release --target windows
```

For an isolated Android emulator, run the production test with `--target x86_64 --serial emulator-5554` instead of `--target windows`. Substitute your emulator serial.

For physical Android tests, choose an unlocked ARM64 test phone and keep it connected. These commands install temporary release apps with fresh IDs, take foreground focus and remove the fixtures afterward. The production test uses Home, taps the fixture and captures the display to check its pixels. Keep other apps and private notifications off the screen. The accessibility test uses a temporary instrumentation client. Use a dedicated emulator for tests that change system settings, permissions or rotation.

```powershell
$device = '--target','arm64-v8a','--physical','--serial','DEVICE_SERIAL'
.\moi.cmd test --suite production @device --source $prior --runs 24
.\moi.cmd test --suite automation-android @device --runs 3
.\moi.cmd test --suite core-scaling @device --runs 5
.\moi.cmd test --suite compat-release @device
```

Replace `DEVICE_SERIAL` with the exact serial from `adb devices`. Production accepts 1–60 runs and defaults to six. Android accessibility and core scaling accept 1–10 runs and default to one. The physical-device path rejects emulators, missing serials, other suites and existing fixture IDs. A disposable signing key is shared by the two APK versions within one run. The test checks the signer and version code, installs the update in place, changes a static frame with a tap, checks the same process and visible pixels after each resume without a touch, then stops the process and verifies a fresh launch.

### RC2 observations

| Release fixture | Observed on December 21, 2026 |
| --- | --- |
| Windows 11 x64, Xeon E-2176M | The original archive seeded all 432 records. Each of 20 updated processes restored them and reported the correct release identity. Median elapsed time for one software smoke process, including three frames and exit, was 171 ms. |
| Galaxy A34, Android 16, ARM64, USB | Installed app version 2.0.0 from RC1, then 2.0.1 from RC2 with the same test key. All 24 Home and resume cycles restored the green frame in the same process. A cold restart reset the transient frame and preserved all 432 records. Six memory samples ranged from 71,524 to 73,668 KiB PSS. |
| Recovery and input | On Windows, 180 software window cycles disposed all subscriptions. Threads and handles stayed at 10 and 300 at cycles 100 and 180. GPU reset, software fallback, file recovery and sanitized diagnostics passed separately. Background UI Automation exercised editing and list navigation. The A34 completed three accessibility passes from fresh processes. |
| Packages and examples | The combined release containing all 16 cross-platform packages ran on Windows and the A34. All 18 examples passed source checks for Windows and ARM64, with 47 host tests across eight projects. |

These are fixture and process measurements. They do not predict frame rates in a media player or launch latency for a user's project. The Android test exercises a local APK update. Store delivery, an upgrade signed with an app owner's key, unscripted long sessions, spoken feedback and foreground Windows typing require separate checks. See [application validation](../PLAN.md#application-validation).

With the earlier sequential measurement, a single A34 process reported 0.4933 ms for 400 children and 17.5555 ms for 3,200, exceeding the 24× limit. The interleaved probe above kept that limit. All five independent launches of the release probe on each platform passed the growth and controlled-edit checks. Median times across processes follow.

| Target | 500 → 4,000 computed inputs | 400 → 3,200 stack children |
| --- | --- | --- |
| Windows x64, software | 0.0523 → 0.4125 ms | 0.4398 → 4.3202 ms |
| Galaxy A34, SDL GPU | 0.0435 → 0.3990 ms | 0.3488 → 3.0660 ms |

The benchmark measures CPU work before rendering. The first outlier remains unexplained. No runtime speedup is implied.

## Stable release coverage

The 1.0.0 review used SDK release fixtures. The 1,527 public contract rows still match the [reviewed baseline](api-stability.md). The [package tests](sdk-upgrades.md#validation) check 112 resolver combinations. Runtime checks combine the 16 packages shared by all targets in one application.

| Environment | Evidence and limits |
| --- | --- |
| Windows 11 x64 | An RC2 archive wrote 432 multilingual records. Each of 20 processes using the 1.0.0 replacement restored them. Median process time was 202.5 ms for three software frames and exit. The 180-cycle resource test, foreground keyboard sequence, UI Automation, selection, validation and modal focus return passed. Narrator started, but speech capture was inconclusive. |
| Galaxy A34, Android 16, ARM64 over USB | An in-place signed update from the RC2 fixture retained the 432 records. All 24 idle resumes passed the pixel check. A cold restart restored the data. Three accessibility passes and five scaling runs passed. A listener confirmed that TalkBack spoke the controls and validation error without reading the test PIN. The writing probe passed grapheme, wrapping and IME geometry assertions. Editing, saving and reopening a mixed Persian and English note in the form worked across a language change. |
| Linux x64 | The [Ubuntu 24.04 suite](../.github/workflows/linux-desktop.yml) checks X11 with Xvfb, headless Wayland, software Mesa OpenGL and Vulkan, packaged fonts, AT-SPI actions and extracted releases. With RC2 and 1.0.0, WSLg also ran X11 and Wayland using Mesa D3D12 on a Quadro P3200 for OpenGL. Vulkan used llvmpipe. No claim of native GPU throughput or universal desktop compatibility follows from these runs. |
| Android 15, x86-64 emulator with 16 KiB pages | The starter APK from the clean Linux runner was signed with a disposable test key. A cold launch and a return from Home produced identical screenshots. Three accessibility passes and the combined package release passed on this emulator. |
| macOS preview | The [Intel (15) and Apple silicon (26) jobs](../.github/workflows/macos-desktop.yml) check packaging, ad-hoc signing, Metal, input and accessibility actions. Local signing does not cover Developer ID distribution or notarization. |

The [published commit](https://github.com/moi-meta/moi/tree/v1.0.0) passed [Windows and Android stability](https://github.com/moi-meta/moi/actions/runs/50879932140), [Linux desktop](https://github.com/moi-meta/moi/actions/runs/50879967915), [both Mac architectures](https://github.com/moi-meta/moi/actions/runs/50879976581) and [clean installs with published packages](https://github.com/moi-meta/moi/actions/runs/50879957997). The default installer selected 1.0.0 in an isolated Ubuntu home with cached toolchains. A newly pinned starter passed all three host tests. The release includes example sources. Compiled example downloads remain a separate manual step. All 18 examples passed Windows and Android source checks. Eight example projects ran 47 host tests.

The default popup was checked with release builds on Windows, Linux, the Android emulator and the Galaxy A34. On the A34 a reopened dialog matched its original screenshot and Back restored focus. Sona's host tests cover interrupted menu transitions at three viewport sizes.

The manual checks still open are spoken Narrator and Orca output, duplicate announcements, pronunciation and physical Chinese, Japanese and Korean IME candidate placement. Native Linux graphics drivers and fractional display scaling also need broader coverage. The writing form reopens an in-memory value. The separate production fixture checks persistent data across processes. These checks do not replace testing an application's own signed update or store integration.

## Assistive technology

The [accessibility fixture](../tests/accessibility.moi) combines a scrollable form, a 10,000-row list and a dialog. The release suites use disposable projects. The AppKit controls test also publishes a small synthetic tree to a visible Cocoa window.

| Environment | Command | Coverage |
| --- | --- | --- |
| Windows x64 | `moi test --suite automation` | Read the UI Automation hierarchy, edit and select text, toggle, set a slider, jump to the last row, reject a retired provider, confirm modal isolation and focus return. Check Home, Page Down, End and Enter through Windows key messages. |
| Dedicated Android emulator | `moi test --suite automation-android --serial emulator-5566` | Run an isolated instrumentation client. Check the virtual tree, password masking, validation, emoji selection, slider and switch actions, page scrolling, stale rows and dialog focus. Substitute the AVD’s serial. |
| Linux x64 | `SDL_VIDEO_DRIVER=x11 dbus-run-session -- xvfb-run -a ./moi test --suite linux` | An [AT-SPI process](../tests/linux-access.c) outside the release app checks grouping, replacement, Hebrew and emoji offsets, step size, scrolling, live updates, retired rows and a modal. See [dependencies](linux.md). |
| macOS | `./moi test --suite macos` then `./moi test --suite macos-controls` | An [AppKit client](../tests/macos/client.m) drives public selectors, and the host checks the resulting SDL events and announcement payload. The [external AX process](../tests/macos/reader.m) runs against the Contact release only if it already has permission. It never prompts. |

The Linux client times 50 successive synchronous AT-SPI character-count requests after selecting a mixed-direction range. Each call includes the session bus and the app’s event loop. On Ubuntu 24.04 in WSL2, Xvfb, software SDL and Orca 46.1 with speech disabled, the first build averaged 40.55 ms per query. A short wait during bursts reduced the median of five release run averages to 2.28 ms (2.27–2.42 ms). Idle waits return to 40 ms after 80 ms without GLib work. Orca logged five status announcements across the five runs. The test password was absent from the log.

The macOS controls test times 1,000 publications of six existing nodes in an optimized build, with assertions enabled. Its `ACCESS AppKit` line reports nanoseconds per publication. It measures the adapter inside the application. Compare results on the same host and architecture. Neither benchmark measures audible speech latency.

On Windows, keep the temporary Access window in front while the keyboard-only pass runs. If Windows blocks automatic focus, select that window within 25 seconds. For unattended tests use `moi test --suite automation --background`. This still runs the UI Automation workflow and list navigation but skips typing into the foreground window. The managed client drives edits and asks a native Windows SDK client to read the selected text through `IUIAutomationTextRange`. The selection probe checks a caret, a complete field, reselection and reads bounded on either side of a UTF-16 surrogate pair. The old .NET Framework selection reader crashed inside `RawTextRange_GetText` on Windows Server 2022.

For a manual pass, copy the fixture over `main.moi` in a disposable project. Run it with Narrator on Windows, TalkBack on Android, Orca on Linux and VoiceOver on macOS. Submit an empty address, find the error, enter a valid address, change Alerts and Level and select a distant row. Save, check that only the dialog is reachable, then close it and verify focus returns to Save. Repeat on Windows with the reader off using Tab, Shift+Tab, Enter, arrows, Home, Page Down and End. Check visible focus, large text, high contrast and reduced motion. On Android repeat with the keyboard open.

Record speech and focus observations separately. A focus outline or a passing API assertion cannot establish what a reader says. Listen for group names, the error, a single status announcement and the absence of password contents. See [stable release coverage](#stable-release-coverage) for the physical TalkBack check and remaining speech tests.

## Mixed-script editing

Run `moi test` for the Unicode boundary corpus, composition and history regressions. Run `moi test examples/folio` for note recovery, locale changes and reopening from saved rows. The model tests use in-memory rows.

For native testing, create a disposable project with `moi new Writing --id org.moi.writing` and add `moi add moi-i18n@0.7.0 --project Writing --registry https://moi-meta.github.io/moi-registry/registry-sdk2.json`. Copy [writing.moi](../tests/writing.moi) as `Writing/main.moi` and [writing-probe.sls](../tests/writing-probe.sls) beside it. Build a release for the target under test. The entry point runs assertions against the native shaper, then opens a bilingual form. Look for `PASS native writing` in the host log. The probe uses private APIs to inspect the caret.

1. Select the embedded English text, drag a selection handle, cut and paste, then undo. Compare the restored punctuation, digits, Arabic marks and emoji. Use Home and End on wrapped lines and Ctrl+Home and Ctrl+End across paragraphs.
2. With a Japanese keyboard, type nihon and choose 日本. Check that Undo skips the unfinished reading. Repeat with Korean 한글 and Pinyin nihao → 你好. Try cancelling an unfinished word and switching fields. Candidate placement belongs to the keyboard when it uses its own suggestion strip.
3. Increase the system text size and reopen the probe. Check that the selected field clears the keyboard, including after a resize. Save, edit again, change language and reopen. This fixture keeps one saved value in memory.

## Application controls

`moi test` exercises the [control regressions](../tests/controls.ss) with pointer, touch and keyboard events on the host. Run `moi test examples/daybreak` for the optional validator integration.

Start with [the static control gallery](../tests/control-gallery.moi). Copy it into a disposable project as `main.moi` and build a desktop release. It needs no packages or app styling. Choose a page with `PLAIN_PAGE` (`basic`, `plain`, `choices`, `messages`, `menu` or `popover`) and set `PLAIN_W` and `PLAIN_H` in logical units. Start with the default theme, then repeat with `PLAIN_STYLE` set to `day`, `large`, `contrast` and `rtl`. Use the executable’s `--smoke` argument for PNG captures. Check the first frame for sizing and use the interactive probe for settled motion, focus and input.

For a release probe, create a disposable project with `moi new Booking`, run `moi add moi-forms@0.6.0 --project Booking` and replace its `main.moi` with [the booking fixture](../tests/control-form.moi). Run `moi build Booking --target windows --release`. Repeat with `x86_64` or `arm64-v8a` and the [Android signing settings](#release-packages).

On a narrow screen, open the City picker, choose Paris, hide the software keyboard if it appears and scroll down to Book. Submit with the first two fields empty. Check that the viewport reveals Name and displays both errors. Type a name, press Tab, type 3 and press Enter. Wait for Saved. Try an outside tap on the More menu, then open it again with the keyboard and dismiss with Escape. On a wide screen, confirm the chips fit on a single line and the controls keep their values after resizing.

On Android, compare a background pixel away from any control before and after pressing Tab. In the default booking fixture a pixel in the side margin halfway down the display stays at `#111b25` while the outline moves from Name to Tickets. The platform’s focus highlight on the SDL surface used to tint the whole window. Open More and verify that the same pixel darkens with the rest of the backdrop. Tap there to dismiss, then repeat with Android Back. Both paths should restore the original color. Check the actual focus outline as well as the background.

## Windows integration

| Command | Coverage |
| --- | --- |
| `moi test --suite live --application` | Verify picking and source locations, preview isolation, slow motion, model and signal changes and HTML export. Check reload, REPL isolation, keyed focus, selection and motion through list edits. Try a view from an unsaved editor buffer, replace a reducer and an imported helper, reject broken code, undo and save. Check the process, timer, focus, scroll position and startup count across edits. Add `--target x86_64 --serial emulator-5584` for Android. |
| `moi test --suite access --app sona --background` | Title bar hit testing, window controls, fullscreen, playback, volume, favorites and filtering in Sona. |
| `moi test --suite build-isolation` | Build two generated Windows releases concurrently, compare boot digests and packaged identities against serial builds, then reverse the order and contend for the same destination. Repeat with `--target x86_64` or `--target arm64-v8a` to check optimized Android APKs and isolated Gradle task history. |
| `moi test --suite file-handlers` | Exercise upgrades, obsolete type removal and unrelated associations in a disposable Windows registry key. Linux desktop release tests also exercise competing installations. |
| `moi test --suite credentials` | Install the two optional security packages, suppress cancelled and private worker results, seal a disposable record and recover it in a second process. Requires an unlocked desktop store. Use `--target x86_64 --serial emulator-5580` for two Android launches. A target without a serial only checks the APK. |
| `moi test --suite extensions` | Publish an unknown package locally, reject malformed metadata, run the [authoring guide](extensions.md), and check scoped completion, diagnostics, formatting and expansion in independent clients. |
| `moi test --suite projects` | Generate a project in a path with spaces. Verify overwrite protection, app metadata and assets on Windows and Android. |
| `moi test --suite canvas` | Check clipping, paths, gradients, PNGs, multilingual labels and a local Arial font. |
| `moi test --suite android-release` | Build a new project with and without a temporary key. Check APK and bundle signatures, versions, native symbols, distinct R8 mappings and an unshrunk control build. Toggle `androidOptimization` on the same project and check that disabled passes and restored defaults take effect after cached builds. Pass `--target arm64-v8a` or `--target x86_64` and `--serial emulator-5584` for launch and resume on a compatible SDK emulator. |
| `moi test --suite profile-compare --baseline before --candidate after` | Compare matching [frame traces](profile.md#comparing-builds). The host suite checks this comparison with synthetic regressions. |
| `moi test --suite profile` | Record a timer-driven view, a cached component, a forced collection and phase timings. Also run with `--target x86_64 --serial emulator-5584` or `--target arm64-v8a --serial emulator-5584`. |
| `moi test --suite libraries` | Build and import two pinned source packages, check notices, reject missing requirements, malformed paths and incorrect hashes. Add `--target arm64-v8a` to cross-compile. Run `moi test --suite live --library` for reload coverage. |
| `moi test --suite diagnostics` | Crash a release callback with sensitive fixture data. Check local redaction, recovery after relaunch and removal. |
| `moi test --suite desktop-release` | Inspect the ZIP, executable name, GUI subsystem and symbols and run the extracted release. |
| `moi test --suite themes` | Check three palettes, nested themes and opaque fallbacks. |
| `moi test --suite native-services --service documents` | Check Unicode paths, empty and oversized files, truncation, unavailable providers and Android system picker cancellation on an emulator. |
| `moi test --suite native-services --service windows` | Check monitor metrics, secondary drawing, close isolation, error recovery and Android's single-window behavior. |
| `moi test --suite native-services --service metadata` | Read a directory, tags and cover art on desktop. Check invalid content URIs on Android. Assert that the player is absent. |
| `moi test --suite native-services --service playback` | Prepare a silent two-second color test, play, display, pause, seek, change speed and reach the end. Use `--target x86_64 --serial emulator-5584` or `--target arm64-v8a --serial emulator-5584` for Android. |
| `moi test --suite native-services --service workers` | Run 128 short jobs while the UI thread keeps executing. Add `--target x86_64 --serial emulator-5582` or `--target arm64-v8a --serial emulator-5582` to exercise Android thread teardown. |
| `moi test --suite network` | Run the HTTP client against a loopback server, including JSON, binary data, worker cancellation, timeouts, redirects, size limits, fragmented WebSocket messages, close frames and untrusted HTTPS and WSS certificates. Add `--target x86_64 --serial emulator-5582` or `--target arm64-v8a --serial emulator-5582` for Android. The test removes its ADB reverse mapping on exit. |
| `moi test --suite animation` | Check interrupted slides, keyboard focus, marquee clocks, worker effects and reduced motion. |
| `moi test --suite access` | Exercise keyboard input, focus, state and activation through the Windows accessibility bridge. When the test window cannot take foreground focus, use `--background` to feed the same keys to SDL from a test-only build. Add `--app scroll` to page through 10,000 rows and activate the last item. Use `--app daybreak` to check scrolling, editing and filtering with a temporary 96-task file. Use `--app studio` to select a room and check the drawer, bottom sheet and dialog. Use `--app reading` to change a slider value through MSAA and check switch, radio and progress states. Use `--app folio` to launch a note by URI and verify a background SQLite save. |
| `moi test --suite graphics --renderer gpu` | Check blur boundaries, shadow falloff, glass fallback, project shader variants and uniforms. Sample color stops, SVG, animated GIF, masks, blending and image transformations. Also run with `--renderer software` on Windows and `--target x86_64 --serial emulator-5584` or `--target arm64-v8a --serial emulator-5584` on the dedicated 720 × 1280 emulator. |
| `moi test --suite renderers --require-gpu` | Check GPU image filters, simulated device loss and fallback. Omit `--require-gpu` when testing on a host without a supported driver. |
| `moi test --suite live --target windows` | Test hot reload, REPL evaluation, inspection, error recovery, file locks and restart. |
| `moi test --suite live --application --build --target windows` | Rehearse a standalone release after picking, editing, rewinding and tuning motion. The test saves a reducer and view, leaves an imported helper unsaved, checks out just the saved sources with Git and builds offline with caching disabled. It runs `release check` and verifies the cold result of the next increment is −95. Replace `--target windows` with `--target x86_64 --serial emulator-5580` for the dedicated Android emulator. |
| `moi test --suite windows` | Unpack the Windows ZIP, capture three software-rendered frames and check starter generation, mocked services and startup failures. |

## Android library integration

Run `moi test --suite android-aar --target x86_64 --serial emulator-5588` on a dedicated emulator and `moi test --suite android-aar --target arm64-v8a` for packaging. Both paths use release shrinking, temporary signing and a disposable project. The [fixture](../tests/integration/android-aar.ss) compiles an independent AAR with JDK 17. Only its test group resolves to a local Maven directory inside the temporary SDK copy. No package can configure that repository in production.

The test compares both lock graphs against the AAR digest, builds offline, then checks the merged manifest, DEX, retained entry point, used resources and discarded payload. The emulator resolves a provider, dispatches a private broadcast, opens a labeled activity and returns to a frame. A second build removes only the import and must exclude the whole contribution.

## Android emulators

The [emulator helper](../tools/cli/emulator.ss) runs on Windows x64 with hardware virtualization. It prepares a dedicated 720 × 1280 Android Virtual Device (AVD) on first use. Choose one profile, start it in a separate terminal and wait for Android to finish booting. Keep it unlocked. Add `--headless` to hide the emulator window.

| Profile | Start command | ADB serial | Execution |
| --- | --- | --- | --- |
| Android 11 · `moi30` | `moi emulator x86_64` | `emulator-5580` | x86-64 |
| Android 11 · `moiarm` | `moi emulator arm64-v8a` | `emulator-5582` | ARM64 through translation |
| Android 15 · `moi16k` | `moi emulator 16k` | `emulator-5584` | x86-64 or translated ARM64, 16 KiB pages |

Android emulators use the default SDL renderer for GPU projects. Vulkan initialization can crash the app on Android 11 or terminate the emulator on the 16 KiB Android 15 image. The release capability test exercises this fallback. The emulator graphics suite with `--renderer gpu` requires the fallback log, rejects the GPU backend and checks the frame pixels. Use Windows `moi test --suite renderers --require-gpu` for GPU-only checks. Physical devices keep the requested renderer.

Use disposable emulators for these checks. Tests install apps, send input, stop processes and exercise system dialogs. The clipboard test writes and clears text. A translated ARM64 run provides compatibility coverage. Measure phone performance on physical hardware.

### Android Back

Use an unlocked, disposable portrait AVD with the AOSP gesture and three-button navigation overlays and an installed software keyboard. The suite also accepts an Android 16 AVD named `moi36`. Create that profile separately with an API 36 Google APIs x86-64 image and a 720 × 1280 display at 320 dpi. Substitute its serial from `adb devices`.

```sh
moi test --suite back-android --serial emulator-5594 --target x86_64
moi test --suite back-android --serial emulator-5584 --target x86_64
moi test --suite back-android --serial emulator-5580 --target x86_64
```

The [fixture](../tests/back.moi) starts three visits deep. The [suite](../tests/integration/back-android.ss) installs a disposable signed release, taps the actual system button, swipes from both edges and sends Back and Escape keys. It checks the settled page, root handoff, tabs, a custom action, nested panels, the IME, pause, resume, background process recreation and two quick Back presses. It sends a cancelled touch sequence where the input tool supports it. The suite restores the original navigation overlay and hardware-keyboard IME setting on exit. API 36 runs targets 36 and 35. API 35 runs target 35 and the older profile runs target 36.

Run the [distribution checks](#distribution-and-native-view-checks) with `--serial` to exercise Back after resume with a native tile mounted. The Windows `automation` suite checks Escape on a release dialog, including in background mode. Headless navigation tests cover composition, RTL, stale visit IDs and interrupted dismissal.

For the 1.0.1 fix, the x86-64 release fixture passed on Android 16 with targets 36 and 35, Android 15 with target 35 and Android 11 with target 36. Windows x64 release automation verified Escape. Android 15 also passed both native tile checks after resume. Android testing used emulators and injected key events. Continuous system gesture previews and physical hardware were outside this test run.

### Build the mascot demo

```powershell
.\moi.cmd build --target arm64-v8a
.\moi.cmd build --target x86_64
.\moi.cmd tools verify-apks
```

The Chez APK test checks both signatures, package identity, boot images, ABI and 16 KiB ZIP and ELF alignment. Rebuild the demo after tests that package a different app. The two demo APKs share the same application ID, so install one at a time.

### Launch and lifecycle

Run the group for your active profile in a second terminal. The `android` and `stability` suites install and restart the mascot on a dedicated SDK emulator. They check the ABI and expected page size for the selected profile. Pass `--source path/to/apks` to use archived builds. The launch tests save screenshots and logs in `build/checks/<abi>/`. The stability tests run five cold launches, kill the background process, verify recovery and save reports in `build/stability/`. See the [archived stability results](stability.md) for prior measurements.

```powershell
# Android 11, x86-64
moi test --suite android --serial emulator-5580 --target x86_64
moi test --suite stability --serial emulator-5580 --target x86_64
moi test --suite android-diagnostics --serial emulator-5580
moi test --suite permissions --serial emulator-5580
```

The diagnostics and permission suites use disposable packages and remove them after testing. The diagnostics fixture raises a Scheme exception and checks for one error in its log. The permission fixture requires the English Android 11 image. It exercises interruption, denial, grant and repeat requests for activity recognition without reading activity data.

```powershell
# Android 11, translated ARM64
moi test --suite android --serial emulator-5582 --target arm64-v8a
```

```powershell
# Android 15, 16 KiB pages
moi test --suite stability --serial emulator-5584 --target x86_64
moi test --suite stability --serial emulator-5584 --target arm64-v8a
```

### Interaction and native services

Run `moi test` to check the shared host boundary and the Scheme, C and Java document contracts. Run `moi test --suite build-cache` to exercise CMake cache migration and `moi test --suite package-author` to check the generated package instructions. The [shared host guide](../platforms/shared/) describes which files belong to each adapter. For standalone packages, run `moi test --suite package-probe --source ../moi-sound --target windows` against a trusted checkout.

- **Themes.** Start the mascot demo on **Hello** in Night mode. Run `moi test --suite theme-demo --serial emulator-5582` to check all three backgrounds, the tap count and accessible focus.
- **Forms.** Run `moi test --suite ui-android --serial emulator-5582 --expect-keyboard` to test editing, keyboard layout and accessibility. Omit `--expect-keyboard` when Android hides the software keyboard. See [accessibility coverage](ui.md#accessibility).
- **Reading log.** Run `moi test --suite controls --serial emulator-5584` to check Android widget roles, checked states, slider touch and arrow keys. Add `--target arm64-v8a` to exercise translation on the same emulator. With `--studio` the test changes months, checks drawer isolation and Back, chooses a room and checks a temporary sheet screenshot for side gaps.
- **Display policy and quit.** Run `moi test --suite lifecycle --target windows` and `moi test --suite lifecycle --serial emulator-5584`. Check repeated owners and one orderly stop. The emulator also checks the window manager during Home, resume and release of the final owner.
- **Folio.** Use `moi test --suite folio --serial emulator-5584 --target arm64-v8a` to check an idle redraw after Home, open a deep link, edit a draft, force-stop the test app, restore it, move and save a note, restart and search. Omit `--target` to use native x86-64.
- **Editor.** Run `moi test --suite ui-android --serial emulator-5584 --fields` with the software keyboard enabled on Android 15. The disposable release app switches between multiline, email, numeric and password fields both while the keyboard is open and after Back dismisses it. The test checks Android’s active input type, email validation and password masking.
- **Scrolling.** Run `moi test --suite ui-android --serial emulator-5584 --scroll` to swipe a [virtual list](ui.md#scrolling-and-virtualized-lists), check accessible rows, jump to the end and activate the final item.
- **Motion.** Run `moi test --suite animation --serial emulator-5582` for x86-64 or append `--target arm64-v8a` on an ARM64-capable emulator. The compiled test interrupts a slide, checks keyboard activation and dismissal, verifies reduced motion and runs a timer alongside a background worker.
- **Live development.** Run `moi test --suite live --target x86_64 --serial emulator-5580` to test the [watcher, REPL and inspector](development.md). Add `--network` to exercise live HTTP and WebSocket imports and check the permission on the installed app. Add `--cinema` to check the optional libmpv bridge in the live REPL.
- **Native services.** Follow the [service test matrix](services.md#verification) for files, SQLite, cameras and peripherals. The emulator helper disables cameras by default. The camera suite requires a separate configuration with emulated front and rear cameras.

## Editor packages

The host suite runs [formatter and index tests](../tests/editor-tools.ss) and a [protocol integration test](../tests/integration/lsp.ss). See [building the clients](editors.md#building-the-clients) to package a VSIX and Zed development extension, run the VS Code test host and check live diagnostics in Zed.

The hover tests read each public library's export list, including nested libraries and renamed exports. They request help at call sites in both `.moi` and `.sls` buffers and check the signature, description, result and example. When adding an API, document it in [the editor reference](../tools/editor/help.ss) under its defining library. Use `@` in an example for the name at the cursor and `%` for a sibling's prefix. Every module that re-exports the binding must also export those siblings.

Every pin in the offline package registry needs a help entry. The tests inspect bundled libraries and locally cached package sources, including sublibraries. Run `moi deps` for the relevant example before testing an external package on a fresh checkout. The tests never fetch or run package code.

The protocol test checks that opening an unchanged library leaves its importers' diagnostics alone. It then edits a docstring in memory and closes the library without saving. Hover in the importing file must show the edit and then the original text.

### Maven resolution

Run `moi test --suite maven` after Android setup. It builds a temporary file repository, resolves competing transitive versions offline, verifies identical lock output, exercises an explicit version override and rejects a substituted direct dependency, changing versions, missing locks, graph changes and modified bytes.

## Package migration

Use `moi test --suite store-packages --target x86_64 --serial SERIAL` on a disposable emulator for Play with Google Ads, Myket with Adivery or Tapsell, and Café Bazaar with Adivery. For ARM64 build checks use `--target arm64-v8a` without a serial. Each flavor writes a release lock, rebuilds offline and checks package isolation. The runtime checks cover startup, pause and resume. Live ads, purchases and store callbacks require separate provider testing.

Run `moi tools api-manifest` to compare the SDK against the [reviewed baseline](api-stability.md). The `contract` suite checks added, removed and changed rows. The `package-upgrade` suite replays the [original 24-package migration](sdk-upgrades.md#package-migration-table). It checks exact candidate eligibility, rejection of previous pins, upgrades of both indirect providers, offline restore and rollback. It also checks the reference page and archive digest for every compatible package version in the current registry, including older versions that remain selectable. It loads the six Android adapters from verified ZIPs and simulates banner events, retries, billing commands and late replies at the native-view boundary. It also checks the example manifests offline without building the apps.

Run `moi test --suite compat-release` to restore all sixteen cross-platform packages, verify their pins with the registry unavailable and run one release consumer on the current desktop. For Android add `--target arm64-v8a` or `--target x86_64`. A dedicated emulator selected with `--serial` enables runtime checks. The [package migration workflow](../.github/workflows/package-migration.yml) installs a fresh SDK on Linux and both Macs by default. Its Android job builds a pinned starter and saves the unsigned x86_64 APK and checksum for one day for separate emulator validation.

Download the `android-counter` artifact from the trusted run, then pass the extracted directory to `moi test --suite installed-counter --source DIRECTORY --serial emulator-5554`. The test checks the digest and package identity, signs a disposable copy, verifies the first frame and lifecycle logs, then removes the fixture. The serial must name a dedicated x86-64 moi emulator. The checksum travels with the APK and cannot establish the identity of the publisher.

Clear the workflow’s **clean** option to run from the checkout. On Android this builds ARM64 release probes for the shared providers, UI packages, credential storage and four store combinations. These checks inspect the packages without launching them. The credentials probe checks both package digests against the SDK 2 fixture. Use `--source DIRECTORY` with that probe to test locally reproduced ZIPs.

Pass `--source tests/fixtures/packages-200-beta1.json` to `compat-release` to reproduce new package archives from trusted commits. Use the 1.1.0 SDK for the historical `tests/fixtures/packages-110.json` manifest.

## Report packages

Run `moi test --suite reports --target windows` to compare a clean baseline with the three individual packages and all three together. The [fixture](../tests/integration/reports.ss) checks asset isolation, notices, the embedded font license and a real conversion. Repeat with `--target arm64-v8a` or `--target x86_64` to inspect release APKs. Supply `--serial emulator-5584` on a matching SDK emulator to sign, install and launch each temporary package. Run one Android target at a time. Use `--source path/to/zips` when testing unpublished candidate archives.

Run `moi test --suite extensions` for the package metadata and editor checks. The independent [CSV](https://github.com/moi-meta/moi-csv/tree/v0.4.0/tests), [calendar](https://github.com/moi-meta/moi-datetime/tree/v0.4.0/tests) and [PDF](https://github.com/moi-meta/moi-pdf/tree/v0.4.0/tests) tests include strict decoding, transition fixtures, bounded pagination and text extraction. See [measurements and limitations](reports.md#release-footprint).

## Typography regression and benchmark

Run `moi test --suite typography` on Windows at 100%, 125%, 150%, 175% or 200% scaling. With a dedicated 720-pixel, 320 dpi emulator run `moi test --suite typography --target x86_64 --serial emulator-5584`. The same suite without a serial builds a release APK for the selected ABI.

The release fixture draws seven pairs of labels from 12 to 16 units, including fractional sizes. Each pair compares an explicit asset with the equivalent face from a family translated by 0.18 units. It checks fitting and measurement, requires visible ink and allows less than 1% mask difference. A test on the Android 15 x86-64 emulator at 2× reproduced the blur before the fix. The Windows software case at 125% also exposed a one-pixel error when translation was applied twice with intermediate float rounding.

On a Xeon E-2176M, Windows x64 at 125%, 240 warmed measure-and-draw submissions averaged 1.94 µs for a single file and 2.03 µs for a family on Direct3D 11. The corresponding SDL GPU figures were 1.79 and 1.53 µs. Both paths allocated 417 Scheme bytes per iteration. Compare repeated runs on the same host. These figures exclude presentation and cold font loading.

## Vector regression and benchmark

Run `moi test --suite vectors --require-gpu` on Windows with a working GPU. Omit the strict flag on hosts that need the fallback. The release fixture samples both polygon windings, partial coverage, round and square caps, butt ends, a closed join, reflected geometry, arcs, repeated points and cubic curves. It prints the actual backend, microseconds and Scheme bytes per 32-point trace over 32 submissions after warmup. The comparison draws 31 rotated rounded rectangles, then one connected polyline. These numbers include CPU submission and exclude presentation. Timing is informational on shared runners. The graphics suite also samples strokes on Android.

On 25 December 2026 the Windows x64 release fixture on a Xeon E-2176M reported the following single-run submission costs. Scheme allocation fell from 41,705 to 2,393 bytes per trace on all three paths. The actual renderer is checked in the log.

| Backend | Separate segments | Connected stroke |
| --- | ---: | ---: |
| Direct3D 11 | 391 µs | 52 µs |
| SDL GPU | 127 µs | 21 µs |
| Software | 490 µs | 124 µs |

## Service commands and input

Run `moi test --suite desktop-services` on a desktop host. This builds a temporary release provider, checks invalid declarations, separates services from visual embedding and exercises escaped notifications, 16 reserved replies, overflow, deadlines, cancellation and replacement. The Bluetooth package has separate radio probes.

Run `moi test --suite distributions --build --target x86_64 --serial emulator-5590` on a dedicated SDK emulator. The ocean provider sends 13 binary echoes, an exception, a timeout and a cancellation in one burst. Check admission refusal, duplicate cancellation, content after mutating the caller buffer, terminal capacity and unmount during a pending job. Exercise both flavors and confirm only ocean requests the scoped permissions. On API 30+ the styled window should retain `adjustNothing` before and after Home.

Run `moi test --suite multitouch --build --target windows` and repeat with the emulator target and serial. The injected input stream includes a pinch, cancellation, a reused finger ID, synthetic mouse events and a separate mouse click. Each physical action should activate only once. The movement benchmark measures Scheme dispatch over 10,000 calls.

On Windows x64, SDK 2.8.0 release probes measured 3.81 µs per synthetic move. On the x86-64 Android 16 KiB emulator with OpenGL ES, the mean was 11.11 µs. Both allocated 608 Scheme bytes per move. The Android command burst returned 1,712,936 bytes in 442 ms including scheduling, buffer copies and content verification. These are single runs on a shared development machine. Rerun on the intended hardware before choosing a latency budget.

## Release packages

### SDK release

Read the SDK identity from [VERSION](../VERSION) and use it in the source ZIP’s `moi-<version>/` prefix. Both the source and Windows toolchain archives must contain the same version. The editor clients and Android demo code have separate version counters. For a candidate, create and publish the GitHub release with `--prerelease --latest=false`. Verify `releases/latest` still returns the previous stable release and test both an explicit install and an unpinned project.

Stage `moi-source.zip`, `moi-sdk-windows-x64.zip`, the VS Code and Zed packages, `registry/registry-v2.json` and `CHANGELOG.md` in a fresh directory. Continue to [check the API reference](#check-the-api-reference) and [sign the downloads](#sign-the-downloads). The [SDK guide](../tools/cli/sdk-guide.md) lists the downloads. Any leftover app archives or APKs stop the release.

### Build every example

Only run this section on an explicit request for example builds. The Stability, Linux desktop and macOS desktop workflows have an optional **examples** input for manual runs. Use `moi test --with-examples` for the extra host tests or append `--with-examples` to the Linux or macOS integration suite.

Use a clean checkout at the release commit. Keep credentials and the distribution directory outside tracked files. Use the same Android demo keystore across releases. On Windows set `ANDROID_USER_HOME` to the directory containing the established demo `debug.keystore`. The builds use the release profile with a test certificate. Check the certificate against the last release before uploading.

```powershell
.\moi.cmd tools package-examples --target windows --output dist/v1.0.0
.\moi.cmd tools package-examples --target arm64-v8a --output dist/v1.0.0
.\moi.cmd tools package-examples --target x86_64 --output dist/v1.0.0
```

Dispatch **Linux desktop** and **macOS desktop** at the same commit with the `examples` input enabled. Download the three artifacts whose names end in `-examples` after confirming the run commit and result. Put their contents directly into the same distribution directory. To reproduce locally use `./moi tools package-examples --target linux` under a desktop session, or `./moi tools package-examples --target macos` on each Mac architecture. The default destination is `build/distribution`.

The tool builds each top-level `.moi` file and each project containing `moi.json` in `examples/`. Support directories such as `demo/` are excluded. Add `--dry-run` to review the launch paths. Each target produces one full collection plus a standalone mascot. Packaging extracts the result again, compares its files, launches each desktop app through its first frame, checks Mac signatures and verifies the Android package IDs, ABI and signing certificate. A missing dependency or failed app stops packaging. Desktop archives contain ready-to-run folders or app bundles. Android archives contain individual APKs.

### Check the API reference

Run `moi tools reference --source registry/registry-v2.json --output build/reference-check` with a fresh destination. The generator verifies package archive digests, reads all versions as data and produces standalone HTML, SDK JSON and package JSON. A local catalog can use adjacent package ZIPs for rehearsal. Review the diff before copying `packages.json` into `registry/reference.json`. When adding candidate packages, link them to the matching versioned API reference, keep the previous stable pins accessible and leave the default SDK reference on the stable version. Older versions retain their original documentation and source pins. Source links for GitHub packages use the repository's `v<version>` tag.

Run `moi test --suite api`, `moi test --suite extensions` and `moi test --suite package-upgrade`. For the browser regression, make `playwright-core` and `axe-core` available to Node and set `CHROME_PATH` to Edge or Chromium. Run `node tests/reference.cjs build/reference-check/index.html`. Use the live URL instead of the filename to repeat the checks after deployment.

Release packaging regenerates the reference and checks it against the bundled index. Publish the contents of `build/reference/v<version>` under the same version on the Pages branch. Keep earlier directories. Point the root at the newest stable version, preserving deep links.

### Sign the downloads

On GitHub Actions, **Check package migration** defaults to every platform. Select a single platform to repeat one check. Android always starts with a clean installation. Its release build backs off twice for a Maven Central 429 response. Other failures stop the job immediately.

The guide checks the source ZIP for a single versioned root. Both SDK archives reject local build outputs, Python scripts and bytecode, dependency caches and signing keys. The Windows kit includes the Chez sources needed to rebuild the kernel, LZ4 library sources and license notices. It skips upstream repository automation, LZ4 tests, samples and Meson tooling. Generate it from the tested tree with `git archive`.

For a regular SDK release, run the following from the tested commit. For an explicitly requested release with apps, stage all six collections and standalone demos alongside the SDK files and add `--with-examples` to `release-guide`.

```powershell
.\moi.cmd tools release-guide --source dist/v1.1.0 --output build/release-notes.md
gpg --armor --detach-sign dist/v1.1.0/SHA256SUMS.txt
gpg --verify dist/v1.1.0/SHA256SUMS.txt.asc dist/v1.1.0/SHA256SUMS.txt
```

The command checks the exact file list and versioned notes. With `--with-examples`, it also verifies the [app download table](../tools/cli/release-guide.md), all six inventories and archived READMEs before writing `SHA256SUMS.txt` and the guide. Keep the notes outside the upload directory. Use the generated Markdown as the draft body, compare every uploaded file and SHA-256 digest with the local directory, then publish. Never reuse a released version.

### Check the standalone mascot

The packaging script stages the mascot as a project and runs the same `--release` compiler and native packaging path as other apps. It verifies the local Android demo certificate and compares packaged boot files, notices and mascot artwork with the production outputs.

```powershell
.\moi.cmd tools package-demo
.\moi.cmd tools verify-demo --source build/distribution
```

For archived mascot upgrades signed with the original certificate, use the verification tools from the matching signed SDK tag. The 2.0 release guide lists one signing lineage per ABI.

Stage the Windows ZIP and both APKs from `build/distribution/`. Other Windows builds can overwrite the convenience copy in `build/`. Pass `--source build/distribution` to `moi test --suite android` or `moi test --suite stability` to run the exact distribution builds. Android may reject a downgrade or an upgrade signed with another key. Use a fresh test AVD for incompatible installations.

To verify a downloaded release, place `moi-windows-x64.zip`, `moi-arm64-v8a.apk` and `moi-x86_64.apk` together in a directory such as `dist/v1.0.0`. Run this from the matching checkout after preparing the two Android targets.

```powershell
moi tools verify-demo --source dist/v1.0.0
```

This check compares the packaged boot images with fresh development builds. Each development host must load all 40 runtime libraries and exclude the host testing libraries `moi/test` and `moi/test/screen`. It decompresses the records without executing the downloaded Scheme code. On Windows, every probe must also match a development build converted to Chez's native VFASL format. The check verifies that the mascot excludes the reload service, REPL compiler, picker, preview controls, frame tracing, native test fixtures, optional SQLite and media backends, and Android camera permission. The CLI signs both demo APKs with one local test certificate. Inspect older demos using the matching SDK tag. Use your own signing configuration for store distribution.

For performance work, see [Android startup and memory](performance.md) and [Daybreak renderer measurements](renderer.md).

## Packages and plugins

Run `moi test --suite package-features` for comma-separated selection, update and reset, offline restore, flavor isolation, API visibility and rollback. For Android, check out [moi-network 0.6.0](https://github.com/moi-meta/moi-network/tree/v0.6.0) beside the SDK. Reuse one project to expose stale permissions, DEX, native bindings or cached sources.

```sh
moi test --suite network-features --source ../moi-network --target arm64-v8a
moi test --suite network-features --source ../moi-network --target x86_64 --serial emulator-5584
```

Both commands inspect release APKs with all four features, multicast only, TLS only, TCP only, cost only and UDP alone. They check the TLS library and Java trust bridge alongside permissions and native bindings. The second command also launches each selection on a dedicated 16 KiB emulator and checks multicast lock reacquisition on resume. A device and a multicast-capable access point are needed to verify real Wi-Fi packet delivery.

### TCP loopback and network cost

Use the [client fixture](https://github.com/moi-meta/moi-network/blob/v0.4.0/tests/tcp/main.ss) with the matching package checkout. The release probe adds a private loopback peer only to its temporary app. No external server or port forwarding is required.

```sh
moi test --suite network-client --source ../moi-network
moi test --suite network-client --source ../moi-network --target arm64-v8a
moi test --suite network-client --source ../moi-network --target x86_64 --serial emulator-5588
```

The desktop and serial runs cover IPv4 and IPv6, short reads, EOF, refusal, close, worker ownership, operation and session deadlines, cancellation and a cost snapshot. The build-only command checks the ARM64 release APK. In the stall test the peer accepts but never reads. A 16 MiB write must time out with a positive, incomplete local count. The package host tests also saturate the shared queue and expire a request before admission.

For each timed exchange the peer checks the full byte sequence before returning `ACK`. Time includes worker scheduling, connect, a 1 MiB write, acknowledgement, EOF and cleanup. Discard one warmup and report the median of five trials. The cancellation sample measures from peer setup through cancellation of a pending read and teardown.

| 0.3.0 release probe, December 2026 | Median exchange | Cancellation | Cost |
| --- | ---: | ---: | --- |
| Windows x64, SDL software, two runs | 4.611 and 13.620 ms | 23 and 26 ms | unmetered |
| Ubuntu 24.04 x64 under WSL, SDL software | 1.404 ms | 22 ms | unknown |
| Android API 35 x86-64, 16 KiB emulator, SwiftShader, two runs | 7.356 and 5.764 ms | 27 ms both runs | unmetered |
| [Ubuntu 24.04 x64 runner](https://github.com/moi-meta/moi-network/actions/runs/52162718609), SDL software | 1.181 ms | 21 ms | unknown |
| [macOS 15 arm64 runner](https://github.com/moi-meta/moi-network/actions/runs/52162740844), SDL software | 6.579 ms | 28 ms | unknown |
| [macOS 15 Intel runner](https://github.com/moi-meta/moi-network/actions/runs/52162746489), SDL software | 2.488 ms | 21 ms | unknown |

The first three rows used an Intel Xeon E-2176M host. Scheduler load affects these short trials, especially on Windows. Use the measurements as a baseline for the same environment. Loopback cannot measure real network throughput, physical Android performance or billing policy changes.

### Hostname fallback

The 0.4.0 fixture resolves `localhost` to both loopback addresses and listens
only on IPv4. `NETWORK hostname-us` measures peer setup, worker startup, name
resolution, IPv6 to IPv4 fallback, a one-byte write, the first byte of the
reply and teardown. It checks one callback per trial. `NETWORK acknowledged-MiB-us`
uses a numeric address and the full acknowledgement as above. Both columns
are medians of five release trials after a warmup.

| 0.4.0 release probe, December 2026 | Local hostname fallback | Numeric 1 MiB exchange |
| --- | ---: | ---: |
| Windows x64, SDL software | 256.340 ms | 6.029 ms |
| Ubuntu 24.04 x64 under WSL, SDL software | 13.380 ms | 3.805 ms |
| Android API 35 x86-64, 16 KiB emulator, SwiftShader | 42.924 ms | 9.377 ms |
| [Ubuntu 24.04 x64](https://github.com/moi-meta/moi-network/actions/runs/52167656259), SDL software | 10.742 ms | 1.177 ms |
| [macOS 15 arm64](https://github.com/moi-meta/moi-network/actions/runs/52167709256), SDL software | 50.994 ms | 2.670 ms |
| [macOS 15 Intel](https://github.com/moi-meta/moi-network/actions/runs/52167716087), SDL software | 38.762 ms | 3.877 ms |

The first three runs used the same Xeon host as the 0.3.0 probes. A pending
first attempt gives the other family a turn after 250 ms. Immediate failure
can advance the next attempt after 10 ms. The Windows time is consistent
with the longer interval. These measurements exclude public DNS and mobile
networks. Android ARM64 was build-only.

The package runs a [virtual clock test](https://github.com/moi-meta/moi-network/blob/v0.4.0/tests/race.c)
for delayed answers, address ordering, failure and socket cleanup. Its
[stalled resolver test](https://github.com/moi-meta/moi-network/blob/v0.4.0/tests/resolver.c)
holds eight OS calls at a test barrier, releases the callers, checks that
the ninth request is rejected and verifies that all slots become reusable.

### Authenticated TLS streams

Use [moi-network 0.5.0](https://github.com/moi-meta/moi-network/tree/v0.5.0) beside the SDK. With the runtime cached, the default [probe](../tests/integration/network-tls.ss) uses only loopback. A stalled server must time out, cancellation must suppress late results and a plaintext reply must never reach the application callback. Set `MOI_NETWORK_LIVE=1` to also verify example.org using platform trust, negotiate HTTP/1.1 with ALPN, exchange encrypted bytes and close twice.

```sh
moi test --suite network-tls --source ../moi-network
moi test --suite network-tls --source ../moi-network --target arm64-v8a
moi test --suite network-tls --source ../moi-network --target x86_64 --serial emulator-5588
cargo test --locked --release --manifest-path ../moi-network/engine/Cargo.toml -- --nocapture
```

The [engine tests](https://github.com/moi-meta/moi-network/blob/v0.5.0/engine/src/tests.rs) create a temporary identity inside the test process. They cover untrusted and mismatched certificates, SNI, required and missing ALPN, authenticated EOF, abrupt closure and cancellation. The timer surrounds a full client handshake on an established loopback socket. It excludes DNS, trust-store loading, server setup and payload transfer. These are medians of five release samples after warmup. There is no renderer in this test.

| [Host](https://github.com/moi-meta/moi-network/actions/runs/52171873083) | TLS 1.3 | TLS 1.2 |
| --- | ---: | ---: |
| Windows Server 2022 x64 | 14.18 ms | 29.36 ms |
| Ubuntu 22.04 x64 | 3.61 ms | 5.91 ms |
| macOS 15 ARM64 | 12.16 ms | 21.73 ms |
| macOS 15 Intel | 11.31 ms | 18.41 ms |
| Local Android 15 x86_64 emulator, 16 KiB pages | 12.11 ms | 15.19 ms |

The live release apps negotiated TLS 1.3 on Windows x64, Ubuntu 24.04 x64, [both macOS hosts](https://github.com/moi-meta/moi-network/actions/runs/52173542701) and the emulator. With cancellation requested at 80 ms, those stalled-peer probes returned in 87–102 ms from start. The 250 ms connection deadline returned in 251–300 ms. These include scheduling and teardown.

For the same UDP fixture, changing from no features to TLS alone increased the release APK from 5,207,040 to 6,341,705 bytes on ARM64 and from 5,514,234 to 6,845,504 bytes on x86_64. The ARM64 checks cover compilation and archive contents only. Physical Android timing and device trust policies remain unmeasured.

### Mutual TLS, identity and session reuse

Run the commands above with [moi-network 0.6.0](https://github.com/moi-meta/moi-network/tree/v0.6.0). Its release probe checks the 32-profile limit, invalid roots and keys, stale queued effects, double disposal and independent copies of the live peer chain. The Android isolation suite checks that the two profile bindings follow the TLS feature. Set `MOI_NETWORK_LIVE=1` only when example.org is reachable. Timeouts on that path are failures. The offline fixtures need no Internet once dependencies are cached.

The [engine tests](https://github.com/moi-meta/moi-network/blob/v0.6.0/engine/src/sessions.rs) require a real client certificate on a loopback server and check both ends of a full and resumed exchange. The tests reject missing and untrusted identities, mismatched key material, cross-endpoint reuse and malformed roots. They expire a cache generation, invalidate it, restart the server, overwrite the caller's input key and verify the peer chain on both kinds of connection.

The [release benchmark](https://github.com/moi-meta/moi-network/blob/v0.6.0/README.md#mutual-tls-measurements-for-060) reports nine-sample medians for each protocol and mode, verifying the handshake kind for every sample. Gross client-thread allocation fell from about 29.7 kB to 22.0 kB for TLS 1.3 and to 17.6 kB for TLS 1.2. These counts exclude the cache and resident process memory. TLS 1.2 was faster on all five test targets. TLS 1.3 time increased on Windows x64 and was nearly unchanged on Apple silicon. The Android measurements are from the x86_64 emulator. ARM64 was build-only.

### File identity

Run the [moi-crypto 0.5.0 release probe](https://github.com/moi-meta/moi-crypto/blob/v0.5.0/tests/probe/main.moi) from the SDK checkout. Use the Android serial of a disposable emulator.

```sh
moi test --suite package-probe --source ../moi-crypto
moi test --suite package-probe --source ../moi-crypto --target x86_64 --serial emulator-5554
moi test --suite package-probe --source ../moi-crypto --target arm64-v8a
```

The [file checksum APIs](services.md#file-checksums) share a portable SHA-256 implementation. Compare full digest bytes with [RFC 6234](https://www.rfc-editor.org/rfc/rfc6234) vectors and independent fixtures. The probe exercises the million-byte vector, empty messages, partial blocks, a reused buffer across garbage collection, a stream one byte over the one-shot limit, invalid slices, use after finish, worker ownership and port errors. The earlier BLAKE2b-256 and encryption fixtures still run.

Each cell shows median elapsed milliseconds per 1 MiB message after one warmup and seven checked release samples. The port case includes opening an in-memory port and allocating its read buffer. Input creation, file I/O and rendering are excluded.

| Target | One call | 4 KiB slices | 64 KiB slices | Binary port |
| --- | ---: | ---: | ---: | ---: |
| Windows x64, Xeon E-2176M | 4.86 | 5.06 | 4.63 | 5.23 |
| [Ubuntu 24.04 x64](https://github.com/moi-meta/moi-crypto/actions/runs/52181110970) | 3.49 | 3.51 | 3.60 | 3.43 |
| [macOS 15 Apple silicon](https://github.com/moi-meta/moi-crypto/actions/runs/52181105490) | 6.22 | 3.86 | 5.10 | 7.33 |
| [macOS 15 Intel](https://github.com/moi-meta/moi-crypto/actions/runs/52181086074) | 6.24 | 5.24 | 6.16 | 5.45 |
| Android 15 x86_64 emulator, 16 KiB pages | 22.88 | 16.51 | 21.32 | 15.32 |

The measured Chez allocation per digest was 48 bytes for one call, 336 bytes for either slice size and 65,856 bytes for the port. These counts exclude the existing input and native stack. Timing varies with load, particularly on the emulator. Android ARM64 was build-only.

For a separate Windows x64 release check beyond 32-bit byte counts, feed one zero-filled 1 MiB buffer 4,096 times and then its first 17 bytes. On the same Xeon, this took 18.50 seconds. Chez reported 48 additional bytes from the first update through finalization, excluding the existing state and buffer. The digest matched .NET IncrementalHash. Keep this longer run separate from the routine smoke test.

```scheme
(import moi-crypto:crypto)

(defn large-digest []
  (def buffer (make-bytevector 1048576 0))
  (def state (crypto/sha256-start))
  (do ([i 0 (+ i 1)]) ((= i 4096))
    (crypto/sha256-update! state buffer))
  (crypto/sha256-update! state buffer 0 17)
  (crypto/sha256-finish! state))
```

The expected SHA-256 in hexadecimal is `0a05f7ccc43a8e6c830fd3b8ad9dfc0129ce8f65fd6cc96be998988a1871fe21`.

### Package tooling and native plugins

Run `moi test --suite package-probe --source ../PACKAGE` against a trusted checkout. The probe builds a release from the package ZIP. Lines containing `BENCH ` in its output are printed from that marker onward. Report only public measurements on those lines. With `--target arm64-v8a` or `--target x86_64` and no serial the suite uses a disposable signing key and checks packaging only. Add `--serial SERIAL` to execute on a test emulator.

Run `moi test --suite package-cli`, `moi tools test-cli` and `moi test --suite package-author`. The tests cover transactional edits, checksums, target compatibility, archive constraints, scaffolding, stable publication and cached HTTPS sources. Use `moi test --suite native-services --service plugin` to run the local bridge alongside the Swatches → Spectrum dependency. Run `moi test --suite native-services --service provider` to check the decoder and host contracts. Both use plugin ABI 2.

For the real [Palette project](../examples/palette), run `moi test --suite access --app palette --background` on Windows. Run `moi test --suite palette --target arm64-v8a --serial emulator-5580` on a dedicated moi emulator, adjusting the serial and ABI as needed. This test publishes the packages into a scratch project, installs and runs that app, selects a color and copies a hex value to the emulator clipboard. It removes its own app afterward.

Run `moi test --suite upgrade` for an isolated [SDK upgrade and rollback](sdk-upgrades.md#validation). It checks both Android ABI pins without compiling an app. The [Windows installation suite](../tests/integration/install.ss) accepts `--source PATH` to test the prebuilt toolchain ZIP with a clean user profile.

Run `moi test --suite registry --target windows --build` and repeat with `arm64-v8a` and `x86_64`. The suite installs all SDK catalog releases and creates a second local index with upgrades, invalid entries and deliberate conflicts. It builds a fresh app with registry access disabled before and after updates and removal. Omit `--build` for a compile-only pass.
