# Profiling

Capture a project for five seconds by default. Choose a longer window to interact with the app.

```sh
moi profile Counter --target windows --seconds 10 --output counter.json
moi profile Counter --serial DEVICE_ID
moi profile Counter --target x86_64 --serial EMULATOR_ID
```

With a path, moi runs the same development host as `moi dev`. It starts the app, records for 1 to 3600 seconds after the host reports ready, collects the profile and stops the session. Use the same Android test app ID and data precautions as [live development](development.md). Without a path, `moi profile --target windows` takes a snapshot from an existing Windows development session without stopping or resetting it. The default target is ARM64 Android.

By default traces go under `build/profiles/` in the SDK checkout. `--output` selects a JSON file relative to your working directory. Reusing an output path replaces that file. Keep traces for the same project, workload, target and renderer when comparing changes. The compiler, development service and measurement hooks add overhead. For release comparisons use [isolated renderer runs](renderer.md) and actual release builds.

## Understanding the trace

The [live inspector](development.md#trace-a-rebuild) shows these timings beside `draw_calls` (canvas paint submissions before SDL batching) and `texture_uploads` (new uploads to the media texture cache). GPU driver calls and independent native plugin draws are outside these counters. An idle window retains its last frame.

The console reports nearest-rank percentiles. Schema 1 stores a `columns` array and a `samples` array of numeric rows. The last 360 completed frames are kept in chronological order. `frames` counts all frames since startup. No application values, labels or user events are included. Profiling never requests an extra redraw.

| Field | Meaning |
| --- | --- |
| `heap_ready_us`, `first_frame_us` | Time from native main to initialization of the Chez heap and to the first completed presentation. Excludes process creation and Android activity startup. |
| `process_peak_kib` | Peak working set on Windows or maximum resident set on Android. Zero means unavailable. Dedicated GPU memory is excluded. |
| `chez_bytes`, `chez_peak_bytes` | Current and peak memory reported by Chez. These overlap process memory. |
| `gc_count`, `gc_us` | Cumulative collection count and elapsed collection time reported by Chez. |
| `at_us`, `frame_us` | Presentation timestamp since native entry, and active loop time from dispatch through presentation including waits within present. |
| `interval_us` | Time between presentations including idle gaps. The first interval is zero and excluded from the summary. |
| `update_us` | Time in application update callbacks since the previous presentation. Includes updates that returned the same model. Effect execution is separate. Older schema 1 files may omit this column. |
| `view_us`, `layout_us` | Evaluation of the root description and reconciliation including memoized children. Zero is expected on paint-only frames. |
| `semantics_us` | Accessibility publication checks and keyboard synchronization. |
| `draw_us`, `present_us` | UI or canvas draw submission and renderer presentation. These measure CPU elapsed time. GPU execution and scanout are outside the measurement. |
| `views`, `components` | Root view and memoized or lazy child builds in this iteration. For per-component totals run `moi inspect` during live development. |
| Row `gc_count`, `gc_us` | Collections and aggregate GC pause time since the preceding sample. A long interval can contain multiple pauses. The initial interval includes development initialization after loading the tracer. |

An idle screen can contain a single frame. A long interval on such a screen is expected. Check `frame_us` and the phase columns to separate work from inactivity. Avoid comparing emulator results to native phone timings.

## Comparing builds

The [changing label test](../tests/profile.ss) updates a number 40 times, keeps a memoized title unchanged and requests a collection. Run the same command against each revision on an otherwise idle machine. Use separate directories, for example `before` and `after`.

```powershell
foreach ($n in 1..3) {
    .\moi.cmd profile tests/profile.ss --target windows --seconds 3 --output "after/text-$n.json"
}
moi test --suite profile-compare --baseline before --candidate after --pattern 'text-*.json' --metric draw_us
```

The comparison takes the median of at least three runs per side. By default it checks each run’s 95th percentile and fails above 1.25 times the baseline. Change `--percentile` or `--max-ratio` to set a different test budget. `--metric first_frame_us` and `--metric process_peak_kib` compare the whole-run readings directly. The script assumes comparable workloads. Use a single case per pattern.

### Riviera on Windows with 2.3.0

Two pairs of Windows x64 release builds ran the same scripted menu, table, deal, dialog and language changes on a Xeon E-2176M and Quadro P3200. The SDL renderer was Direct3D 11 at 1440 × 800, scale 1.25, on a 60 Hz desktop with dummy audio. Both executables used Riviera 0.10.1 assets, the same workload and the original local plugins. Each run warmed up for one lap and measured the next three. The first pair shared the host with other development work. For the repeat we stopped the emulator and Android builds and reversed the order.

| Run order | SDK | Callbacks/s | Median interval | p95 interval | p95 drawing | Intervals over 50 ms | Texture uploads |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| First | 2.2.0 | 59.0 | 16.68 ms | 28.85 ms | 2.72 ms | 2 | 1,920 |
| Second | 2.3.0 | 49.8 | 16.73 ms | 47.60 ms | 3.91 ms | 103 | 1,945 |
| Repeat first | 2.3.0 | 59.2 | 16.69 ms | 27.61 ms | 3.37 ms | 7 | 1,983 |
| Repeat second | 2.2.0 | 59.3 | 16.68 ms | 28.54 ms | 3.18 ms | 4 | 1,927 |

The repeat shows similar callback rates, with slightly higher draw cost and more uploads on 2.3.0. The first pair shows how much the result varied under load. These measurements do not establish presentation rate, a speedup or parity on a phone. Keep the two local plugins until an equivalent device comparison covers input, Wi-Fi and interruptions.

For a reproducible cache check, run `moi test --suite renderers --require-gpu` on Windows. The [release workload](../tests/viewport.ss) fills the ordinary cache with 530 distinct labels between draws. Redrawing the evicted PNG costs one upload. Repeating with explicit retention costs zero. This isolates eviction from the game's animation and presentation timing.

### Windows measurements for 0.20.0

A new text string used to initialize the Windows text and bitmap factories again. Reusing these objects on the drawing thread retains the same layouts, grayscale masks and tinting. All three software-rendered theme captures matched byte for byte before and after the change.

| Workload | Metric | Before | After |
| --- | --- | ---: | ---: |
| Changing label | Median draw | 5.359 ms | 0.685 ms |
| Changing label | 95th percentile draw | 7.214 ms | 1.102 ms |
| Daybreak | First draw | 138.9 ms | 48.9 ms |
| Daybreak | First frame | 618.8 ms | 482.0 ms |
| Daybreak | Peak working set | 99.2 MiB | 98.6 MiB |

[All twelve runs](profile-windows.csv) used three-second captures in fresh, hidden Windows development processes with the default renderer. Daybreak used an isolated data directory. Each cell reports the median of three runs. Both builds used the development host from `2d86a89` to isolate the text change. The small memory difference is inconclusive. Use a release build for user-facing startup measurements.

## In-app measurements

The `canvas` and `package` entries of `frame-statistics` are association lists. For example, `(cdr (assq :draw-calls (cdr (assq :canvas stats))))` reads the canvas count from an enabled sampler.

| Key | Canvas | Package |
| --- | --- | --- |
| `draw-calls` | Successful logical geometry submissions since sampling began, including layer composites | Reported draw calls since sampling began |
| `instances` | One per geometry submission | Reported instances across draws |
| `upload-bytes` | Estimated RGBA8 cache uploads since sampling began | Reported upload bytes since sampling began |
| `resources`, `resident-bytes` | Live ordinary and retained textures and estimated RGBA8 bytes | Latest totals for currently registered layers |
| `gpu-ms` | `#f` on SDL 3.4, which exposes no portable timestamp queries | Sum of completed GPU measurements for this sampling session, or `#f` before any arrive |

Canvas counts exclude clears, legacy debug drawing, internal effect passes and driver batching. Package activity requires [explicit reports](plugins.md#gpu-layers). Each layer starts with one resource and its estimated texture bytes. The package's `gpu-samples` counts accepted measurements. Zero duration is a valid sample. The host never substitutes CPU submission time for GPU time.

### Sampling cost

On 2026-12-31, the [release probe](../tests/layer.ss) on Windows x64, Xeon E-2176M and Quadro P3200 measured CPU time to submit 1,000 rectangles per batch. Each of five fresh processes per renderer warmed up, then alternated the order of 21 pairs with sampling disabled and enabled at 120 intervals. These are paired differences between each process's medians, in nanoseconds per draw. Other build checks were running on the host.

| SDL renderer | Median change | Range across runs |
| --- | ---: | ---: |
| GPU | +16 ns | −64 to +71 ns |
| Software | +17 ns | −44 to +31 ns |

Variation exceeded the median change on both renderers. This test excludes queries, presentation, screenshots and game workloads. Measure each game's release build separately.

### Presentation intervals

`(canvas/sample-frames! 120)` starts a fresh rolling window of 1–240 intervals on the current renderer. Zero disables it. It adds no timers or redraws. Read `(canvas/frame-statistics)` for an association list, or `#f` while disabled. `intervals-ms` runs oldest to newest. `app-fps`, `p50-ms`, `p95-ms` and `p99-ms` need consecutive successful presents. A long idle interval counts. Restart sampling around each active scenario. `renderer` names the backend. `uploads` and `evictions` count cache activity since sampling began. `texture-bytes` estimates current RGBA pixels including `retained-bytes`, excluding targets, driver padding and external textures. `presentation-fps` and `missed-deadlines` are explicitly `#f`. Use a platform trace for those figures.
