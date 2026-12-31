<p align="center">
  <a href="https://github.com/moi-meta"><img src="https://raw.githubusercontent.com/moi-meta/.github/main/profile/horizon.svg" width="100%" alt="moi — the mint pixel robot at sunrise over a mountain lake"></a>
</p>

# moi

**Build native apps with Chez Scheme and SDL3.** Describe a screen, send events to an update function and let moi draw the result. Edit a running app, jump from a control to its source, then package the saved program with the same CLI.

[Install](#installation) · [Build from source](#build-from-source) · [First project](#create-a-project) · [Guides](docs/README.md) · [API reference](https://moi-meta.github.io/moi/v2.24.0/) · [Packages](https://moi-meta.github.io/moi-registry/) · [Stable downloads](https://github.com/moi-meta/moi/releases/latest) · [Release notes](CHANGELOG.md)

**[moi 2.25.0](docs/shaders.md#compute)** adds indexed reads and workgroup counters to compute shaders. Try [Counts](examples/shaders/pipelines/counts.moi) with a partial last group.

**[moi 2.24.0](docs/shaders.md)** lets you write canvas effects, vertex and fragment pipelines and compute kernels in moi. Start with [Ripple](examples/shaders/ripple.moi) and inspect the GPU code with `moi check . --show-shaders`.

**[moi 2.23.0](docs/sdk-upgrades.md#moving-to-223)** adds [texture budgets and screenshots](docs/canvas.md#shared-layout-and-retained-images), [package GPU layers](docs/plugins.md#gpu-layers) and [frame counters](docs/profile.md#in-app-measurements). Try [Proof](examples/proof.moi) to capture a frame in memory.

[moi 2.21.0](docs/sdk-upgrades.md#moving-to-221) adds [keyboard and mouse input](docs/input.md) to the SDK. Watch a window for ordered events or poll a snapshot for held keys and short clicks. Draw a stroke in [Ink](examples/ink/) and release the mouse outside the window.

[moi 2.20.0](docs/sdk-upgrades.md#moving-to-220) adds [asynchronous notifications and sharing fallbacks](docs/integration.md), [desktop deep links](docs/navigation.md#platform-delivery) and better [system preference discovery](docs/system.md). Try [Folio](examples/folio/) or the [reading log](examples/reading.moi).

[moi 2.19.0](docs/sdk-upgrades.md#moving-to-219) brings nested controls, text editing, selection, scrolling and live updates to the experimental [Linux and macOS accessibility bridges](docs/ui.md#accessibility). Try the [editor](examples/editor.moi) and [10,000-row list](examples/list.moi).

[moi 2.18.0](docs/sdk-upgrades.md#moving-to-218) reports [individual platform operations](docs/capabilities.md#platform-matrix). Check whether an accessibility bridge can select text or a share sheet reports a result. The [reading log](examples/reading.moi) reads the system text scale and handles missing settings.

[moi 2.17.0](docs/sdk-upgrades.md#moving-to-217) draws [shaped text along paths](docs/canvas.md#text-along-a-path). Try Persian, Latin and emoji in [Characters](examples/characters/). Reuse a line across frames and inspect cluster positions in logical units.

[moi 2.16.0](docs/sdk-upgrades.md#moving-to-216) lets [packages select native code automatically](docs/plugins.md#automatic-native-selection) by platform and imported library. Use the same dependency on desktop and Android. A portable import can stay entirely in Scheme even when a sibling library provides a native service.

[moi 2.15.0](docs/sdk-upgrades.md#moving-to-215) supports Windows x64, Linux x64 and Android. macOS remains in preview on Apple silicon and Intel. [Encode binary data](docs/async.md#base64) with a standard or URL-safe alphabet and [integrate Android libraries](docs/plugins.md#android-library-integration) through package declarations.

[Bind keyboard shortcuts and focus controls](docs/ui.md#keyboard-commands-and-focus) in the primary window. Try **Ctrl+F** or **Command+F** in [Folio](examples/folio/) to search your notes. [Capture a theme with shadows](docs/canvas.md#snapshot-capabilities) for a transition.

[Clip artwork and draw dashed paths](docs/canvas.md#shape-clips-and-dashes) in a custom painter. See how [Sona](examples/sona/sona/art.moi) rounds album covers without mask images.

[Render a canvas to a bitmap](docs/canvas.md#exporting-artwork), measure text and load a font for one drawing operation. [Darkroom](examples/darkroom/) uses [moi-imaging 0.3.0](docs/libraries.md#photo-import-and-exact-regions) to fit a large PNG into a preview, adjust colors and copy panels pixel for pixel. [Read barcodes](docs/libraries.md#images-and-barcodes) from bitmaps or camera frames. [Bluetooth 0.4.0](docs/libraries.md#bluetooth-on-desktop-and-android) reports connection modes and lets apps request Classic pairing or open system settings where supported. Secure RFCOMM, optional discovery and BLE are available on Windows, Linux, macOS and Android.

Send [binary service commands](docs/native-views.md#binary-service-commands) with request IDs, cancellation and timeouts. [Scope Android permissions](docs/libraries.md#scoped-permissions) by SDK version and review the selected package features.

[Choose explicit font weights](docs/canvas.md#font-families) for themed controls and custom text. Small labels now stay aligned to physical pixels at fractional origins.

[Handle simultaneous touches and pinch gestures](docs/ui.md#multi-touch) in Scheme. [Draw smooth paths](docs/canvas.md#strokes-and-inspection) with native strokes, arcs, cubic curves and opt-in local pointer tracking. [Install moi-charts 1.2.0](docs/sdk-upgrades.md#moving-to-213) for interactive charts, linked live data and PNG, SVG and CSV export. [Chart Studio](https://github.com/moi-meta/moi-charts/tree/main/studio) lets you edit data, preview bar and pie highlights, and copy a working moi example. Explore nine guided reports in [Motion Insights](https://github.com/moi-meta/moi-charts/tree/v1.0.0/gallery), or pinch and pan the linked time series under **Run details**.

Upgrading a 1.x project? Follow the [migration guide](docs/sdk-upgrades.md#moving-to-20) and [update the package pins together](docs/sdk-upgrades.md#package-migration-table). Choose [package features](docs/libraries.md#package-features) with a comma-separated list. For example, `moi add moi-network --features cost,tcp` enables [hostname resolution, TCP clients and network cost](docs/libraries.md#tcp-clients-and-network-cost). For an [authenticated TLS stream with optional client identity](docs/libraries.md#authenticated-tls-clients), use `moi add moi-network@0.6.0 --features tls`.

<p align="center">
  <img src="docs/daybreak.png" width="240" alt="Daybreak task list at sunrise with a hot air balloon above the mountains">
  <img src="docs/daybreak-night.png" width="240" alt="The same Daybreak tasks under a starry night sky">
</p>

[Daybreak](examples/daybreak) uses the same view code for both themes. Its [model](examples/daybreak/day/model.moi) decides when a task is complete. Its [app](examples/daybreak/main.moi) saves the change, triggers haptics and plays a chime if the user enabled sound.

## Installation

The installer downloads the latest stable source release, checks its SHA-256 digest and prepares Chez for editing and tests. The first build fetches missing tools for the chosen target. Android builds need several GB of disk space.

**Windows PowerShell 5.1 or PowerShell 7**

```powershell
irm https://raw.githubusercontent.com/moi-meta/moi/main/install.ps1 | iex
```

**Linux and macOS with Bash or Zsh**

```sh
curl -fsSL https://raw.githubusercontent.com/moi-meta/moi/main/install.sh | sh && . "$HOME/.moi/env"
```

**Linux and macOS with Fish**

```fish
curl -fsSL https://raw.githubusercontent.com/moi-meta/moi/main/install.sh | sh && source "$HOME/.moi/env.fish"
```

These commands activate moi in the current terminal. **Press Enter to leave future sessions unchanged.** The installer asks before editing the displayed shell startup file or the Windows user PATH. Without an interactive terminal it skips that step. [Nix and Guix users](docs/linux.md#nix-and-guix) can work from a checkout without a global install.

Review the [Windows](install.ps1) or [Unix](install.sh) installer before running it. The launcher lives in `$HOME/.moi/bin`. See [manual activation and automation](docs/projects.md#sdk-locations) to manage PATH yourself or change the toolchain directory. The default is the latest stable release. For a reproducible build, [pin an exact SDK](docs/projects.md#pin-a-project-to-an-sdk) alongside `moi.json`. The CLI, VS Code and Zed can use that installation. See [upgrading pinned packages](docs/libraries.md#upgrade-a-pinned-project).

| Build host | Desktop target | What to have ready |
| --- | --- | --- |
| Windows x64 | `windows` | Visual Studio 2022 with **Desktop development with C++** and the Windows SDK for native builds. Fresh installs can use the prebuilt Chez toolchain. |
| Linux x64 | [`linux`](docs/linux.md) | GCC, Make, curl, tar, unzip and development files for zlib and OpenSSL. See [Ubuntu dependencies](docs/linux.md#build-a-first-app) or use the [Nix or Guix shell](docs/linux.md#nix-and-guix). |
| Intel or Apple silicon Mac | [`macos` preview](docs/macos.md) | Xcode command line tools, CMake and Ninja. Some Android tools may require Rosetta on Apple silicon. |

All three hosts can build Android ARM64 and x86-64 apps. Desktop builds use the host OS and architecture. Check the [capability matrix](docs/capabilities.md) and each package’s targets before choosing a service.

## Build from source

Install Git and the prerequisites above. You can run the SDK directly from a checkout without a global install or changes to your shell profile.

```sh
git clone https://github.com/moi-meta/moi.git
cd moi
```

**Linux x64** · On NixOS, run `nix develop` with flakes enabled. On Guix, run `guix shell -m manifest.scm`. Stay in that shell for the commands below. On Ubuntu, install the [desktop dependencies](docs/linux.md#build-a-first-app) first.

```sh
./moi setup --target linux
./moi doctor --target linux
./moi new ../Counter --id org.example.counter
./moi test ../Counter
./moi build ../Counter --target linux --release
```

**Windows x64** · Run in PowerShell with the Visual Studio C++ workload installed.

```powershell
.\moi.cmd setup --target windows
.\moi.cmd doctor --target windows
.\moi.cmd new ..\Counter --id org.example.counter
.\moi.cmd test ..\Counter
.\moi.cmd build ..\Counter --target windows --release
```

**macOS preview** · Run in a native terminal on [Apple silicon or Intel](docs/macos.md) with the Xcode command line tools, CMake and Ninja installed.

```sh
./moi setup --target macos
./moi doctor --target macos
./moi new ../Counter --id org.example.counter
./moi test ../Counter
./moi build ../Counter --target macos --release
```

The first invocation downloads and verifies the pinned Chez Scheme source if missing, then builds the compiler and CLI adapter. Desktop setup fetches the target dependencies. The release build writes an archive to `build/release/org.example.counter/`. To open a window during development, use `./moi run ../Counter --target linux` or the equivalent for your host.

For just the compiler and CLI, use `./moi setup --host-only` and `./moi doctor --host-only`. Set `MOI_SDK` to an empty directory before the first command for an isolated toolchain. [Build details and Android targets](docs/projects.md#building-from-source) · [Nix and Guix notes](docs/linux.md#nix-and-guix)

## Create a project

```sh
moi doctor --host-only
moi new Counter --name "Tap Counter" --id com.example.counter
moi check Counter
moi test Counter
```

For a [packing list with keyboard tests](docs/projects.md#choose-a-starter), run `moi new Travel --template checklist --pin`. The optional pin keeps the CLI and editors on the SDK that created the project. Run `moi doctor --project Travel --host-only` to diagnose setup, or `moi api search --filter ui/checkbox` to look up a control offline.

Open `Counter/main.moi` and `Counter/app/model.moi` in [VS Code or Zed](docs/editors.md). The [starter](tools/starter/) includes a view, an update function and a headless test. The SDK supplies the native host and packaging project.

Each new project includes [`AGENTS.md`](tools/starter/AGENTS.md) so coding assistants can follow an interaction from the view to the model and its tests. Customize it with your own conventions. Run `moi docs` for the installed SDK’s guides, `moi docs language` for syntax or `moi docs views` for UI examples. [Existing projects](docs/projects.md#coding-assistants) can use the same guidance.

| Run on | Command |
| --- | --- |
| Windows | `moi run Counter --target windows` |
| Linux | `moi run Counter --target linux` |
| macOS | `moi run Counter --target macos` |
| Android phone | `moi run Counter --target arm64-v8a --serial DEVICE_ID` |
| Android emulator | `moi run Counter --target x86_64 --serial EMULATOR_ID` |

For Android, enable USB debugging and authorize the host or start an emulator. Use `moi setup --target arm64-v8a` to prepare a phone build and `moi doctor` to find the serial. `moi build Counter` defaults to an ARM64 APK. The [project guide](docs/projects.md) explains the manifest, output paths and cleanup.

## A counter in moi

This [complete single-file app](examples/minimal.moi) keeps the model as one number. The button sends `(increment)` and the next view displays the new count.

```scheme
(import
  moi/ui
  moi/view)

(defevent update [count event]
  (on :increment []
    => (+ count 1))
  (else => count))

(defview view [count]
  (ui/inset
    (ui/column (options (gap :md))
      (ui/spacer)
      (ui/text (format "Count  ~a" count))
      (ui/button "Add one" (on-click '(increment)))
      (ui/spacer))
    (padding 20)))

(view/run 0 update view)
```

Save the snippet as `Count.moi` and run `moi check Count.moi`. The two spacers get distinct [automatic keys](docs/views.md#keep-identity-stable) at compile time. For a list that can change order, use `(ui/each [task tasks] (key task.id) (ui/text task.title))` so identity follows each task.

Use [`moi/ui`](docs/views.md) to compose screens, from a simple row to a searchable list with a modal sheet. `moi/view` runs the screen and supplies lower-level constructors and modifiers. A library can use a readable alias such as `moi-sound:sound`. See the [application language](docs/language.md) for models, field access and conditions.

### Work with records and messages

[Tasks](examples/tasks/) uses one declaration for data and state. Start each field with a dot. Supply a default to make it optional. Read each handler from top to bottom. `on` names the event, `when` checks an optional condition and `=>` starts the result.

```scheme
(defstruct Task {
  .id
  .title
  .done? #f
})
(def first-task (Task-new {.id 1 .title "Read a book"}))

(defevent update-task [task event]
  (on :toggle [id]
    when (= id task.id)
    => (Task-update task {.done? (not task.done?)}))
  (else => task))

(defn caption [task]
  (if task.done? (string-append "✓ " task.title) task.title))
```

See [records and matching](docs/language.md#immutable-records) and the [0.82 migration guide](https://github.com/moi-meta/moi/blob/v1.1.0/docs/language.md#upgrading-from-082) before migrating existing declarations.

### Update one part of a view

Keep durable app state in the model. For a value with a small set of readers, [signals and computed values](docs/reactive.md) can update just the relevant subtree. In the [signal counter](examples/signals.moi), `defsignal` owns the count, `defcomputed` derives the caption and `defmemo` tracks the button’s reads.

## Test functions and views

New projects include [a model test](tools/starter/tests/model.moi). Run `moi test Counter` or narrow the run with `moi test Counter --filter counter`. A single file can test a function and the screen that uses it.

```scheme
(import
  (open moi/test)
  moi/test/screen
  moi/view/tree
  (open app/model))

(test "Increment from a tap"
  (def page (screen/mount (tree/button :add "Add" '(increment)) 240 60))
  (expect (update initial (screen/tap! page :add)) => 1))
```

See [testing an app](docs/testing.md#testing-an-app) for table-driven cases, fixtures, error checks and rendering updated state.

## Edit a running app

Run `moi dev Counter --target windows`, replacing `windows` with your desktop target. For a phone, use `moi dev Counter --serial DEVICE_ID`. Leave the watcher running.

1. Tap **Add one** twice.
2. Change **Add one** to **Add ten** in `Counter/main.moi` and `(+ count 1)` to `(+ count 10)` in `Counter/app/model.moi`. Save both files.
3. The count stays at **2**. Tap **Add ten** to reach **12**. [Update the test](docs/development.md#try-a-live-edit) if you keep the edit.

To [try just one function](docs/development.md#try-one-function), leave the change unsaved and open **Code Actions** inside `update` in VS Code or Zed. Choose **moi: Try update in running app**. Undo it without resetting the count, or save the file to keep it. The REPL offers the same workflow with `,replace` and `,undo`.

### Step through a bug

Run `moi history --target windows --record 60` in another terminal. Tap the button twice, then run `moi history --target windows --back`. The running app shows the model after the first tap. Use `--resume` to return to the latest state or `--branch` to continue from the earlier one. [See how to exclude private fields and handle pending work](docs/development.md#inspect-and-rewind-state).

### Tune a transition

In a running project with a transition, open `moi repl --target windows` and type `,motion`. Select a track, scrub to a particular time and try a different spring. [Tune Daybreak’s calendar](docs/motion.md#tune-a-running-animation) and copy the result into your view. VS Code and Zed offer playback controls in **Code Actions**.

### Find the code behind a control

Run these commands from a second terminal, using the same target. Click the button after starting the picker. Substitute `code` for `zed` to open VS Code.

```sh
moi inspect --target windows --pick --editor zed
moi inspect --target windows --output frames.html
moi repl --target windows
```

[Trace a rebuild](docs/development.md#trace-a-rebuild) in the report or [pick a repeated task in Daybreak](examples/daybreak#inspect-a-task). A native dependency change requires a fresh host build. See [live development](docs/development.md) for what survives a reload.

## Packages

[moi-i18n 0.7.0](docs/libraries.md#localized-numeric-input) parses localized decimal fields and converts Latin, Persian and Arabic-Indic digits. In [Folio](examples/folio/), typing `042` finds `۰۴۲` and `٠٤٢` without changing the saved note.

[Tally](examples/tally/) counts CSV records and exports a dated report. Install [moi-csv](https://github.com/moi-meta/moi-csv), [moi-datetime](https://github.com/moi-meta/moi-datetime) or [moi-pdf](https://github.com/moi-meta/moi-pdf) independently. The [reporting guide](docs/reports.md) shows how to stream measurements into a PDF with Persian text and Jalali dates.

Use [moi-settings](docs/services.md#recoverable-settings) for preferences, including [one-time Android imports](docs/services.md#android-preference-import), and [moi-secure-storage](docs/services.md#credentials-and-encrypted-data) for tokens. [moi-crypto](https://github.com/moi-meta/moi-crypto) adds authenticated encryption and [streaming SHA-256 checksums](docs/services.md#file-checksums). Each package is optional.

Packages can also [teach the editors new forms](docs/extensions.md). Try `forms/validate-fields` in [Daybreak](examples/daybreak/day/model.moi) or `channels/select` in [Relay](examples/relay/tests/count.moi). Restore pins with `moi deps .` to enable hover, completion, formatting and diagnostics.

Use the SDK’s [catalog snapshot](registry/registry-v2.json) or browse [the live directory](https://moi-meta.github.io/moi-registry/). For example, add short sound effects to the counter.

```sh
moi search sound
moi info moi-sound
moi add moi-sound --project Counter
```

Import `moi-sound:sound` and [load a WAV asset](docs/libraries.md#short-sound-effects). Commit `moi.json` with its source URLs, versions, targets and hashes. Use `moi deps Counter` to restore packages after cloning. See [package management](docs/libraries.md) and [writing a plugin](docs/plugins.md).

For Android, add [billing and banner packages](docs/libraries.md#android-purchases-and-banners) to the flavors that use them. Each store and ad network has its own package, sample project and release history.

## Build a release

Choose **one** command for the desired artifact. Set the app’s `version` and `versionCode` in `moi.json` first.

| Output | Command |
| --- | --- |
| Android APK | `moi build Counter --target arm64-v8a --release` |
| Android App Bundle | `moi package Counter --format aab` |
| Windows ZIP | `moi build Counter --target windows --release` |
| Linux tarball | `moi build Counter --target linux --release` |
| macOS app in a ZIP | `moi build Counter --target macos --release` |

The CLI prints the path under `build/release/<id>/`. Configure [Android signing](docs/distribution.md#signing) for an installable release. Mac apps use local ad-hoc signing. See [distribution](docs/distribution.md) for platform requirements. Preview cleanup with `moi clean --dry-run`. [`moi clean`](docs/projects.md#clean-build-outputs) preserves release packages.

The [latest release](https://github.com/moi-meta/moi/releases/latest) includes the SDK, editor extensions, package catalog and signed checksums. [Example sources](examples/) ship with the SDK. Prebuilt apps are optional. [Version 0.60.0](https://github.com/moi-meta/moi/releases/tag/v0.60.0) includes the six platform collections and standalone robot demos.

## Examples

| App | What to explore |
| --- | --- |
| [Daybreak](examples/daybreak) | Animated task list, theme switching, persistence and optional sound effects |
| [Sona](examples/sona) | Music, video, queues, subtitles and Android media controls |
| [Folio](examples/folio) | SQLite notebooks, search and right-to-left layouts |
| [Relay](examples/relay) | Supervised workers, bounded channels and cancellation |
| [Palette](examples/palette) | A reusable UI package backed by a native color library |
| [All examples](examples/README.md) | Smaller demos for text, gestures, cameras, lists, theming and desktop windows |

## Guides

Start with the [documentation index](docs/README.md) or follow a path below.

- **Build a screen** · [Named properties](docs/views.md) · [UI tree](docs/ui.md) · [Controls and forms](docs/controls.md#complete-a-form) · [Layout](docs/layout.md) · [Motion](docs/motion.md)
- **Connect state and services** · [Events and effects](docs/runtime.md) · [Background work](docs/async.md) · [Native services](docs/services.md) · [Platform support](docs/capabilities.md)
- **Work on the SDK** · [Architecture](docs/architecture.md) · [Toolchain](docs/toolchain.md) · [Testing](docs/testing.md) · [Roadmap](PLAN.md)

## Verification

Run `moi test Counter` for the project. From the SDK checkout, run `.\moi.cmd test` on Windows or `./moi test` on Unix. Use `test --suite list` on the same launcher to discover [integration suites](docs/testing.md#integration-runner). [Release measurements](docs/performance.md) identify their devices and build profiles.

## License

The moi framework, documentation and original example code are available under the [MIT License](LICENSE). Application builds include the framework license in `NOTICES.txt`.

Third-party code, fonts and other assets retain their own licenses. See the [package directory](https://github.com/moi-meta/moi-registry/blob/main/PACKAGES.md#distribution-and-terms) for the notices shipped with separately versioned packages.

## Versioning

moi follows [Semantic Versioning 2.0.0](https://semver.org/spec/v2.0.0.html), starting with `0.1.0`. Git tags use a `v` prefix, as in `v1.0.0`.

- **Before 1.0.0**, compatible fixes increment the patch number. Features, deprecations and breaking changes increment the minor number and reset the patch to zero. The [release notes](CHANGELOG.md) identify breaking changes.
- **From 1.0.0**, incompatible changes require a major release, compatible features and deprecations require a minor release, and compatible fixes require a patch release.

The [API stability guide](docs/api-stability.md) classifies all 42 SDK libraries in 2.0. Follow the [upgrade guide](docs/sdk-upgrades.md) to move a project and its packages together.

The public API covers the documented CLI commands, project settings, [runtime behavior](docs/runtime.md) and [Scheme procedures and macros](docs/runtime.md#public-libraries). Libraries under `(moi private …)` are internal. See the [roadmap](PLAN.md) for milestone status.
