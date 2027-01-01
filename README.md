<p align="center">
  <a href="https://github.com/moi-meta"><img src="https://raw.githubusercontent.com/moi-meta/.github/main/profile/horizon.svg" width="100%" alt="moi’s mint robot watching the sun rise over a mountain lake"></a>
</p>

# moi

**moi is a reactive UI framework for Android, Windows and Linux**, with [macOS in preview](docs/macos.md). Chez Scheme compiles your app to native code. SDL3 handles windows, input and rendering.

Write your views, state transitions and [GPU shaders](docs/shaders.md) in `.moi` files. While the app runs, you can jump from a control to its source, change a function or rewind to an earlier state.

[Install](#installation) · [First project](#create-a-project) · [Build from source](#build-from-source) · [Examples](#examples) · [Guides](docs/README.md) · [API reference](https://moi-meta.github.io/moi/) · [Packages](https://moi-meta.github.io/moi-registry/)

## A counter in moi

This complete app stores its state in one number. The button sends an event, `update` returns the next count, and `view` describes the screen.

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

Save it as `Count.moi` and run `moi check Count.moi` after installation. You can also [generate a project](#create-a-project) with separate files for the model, view and tests.

## Installation

Choose the command for your shell. The installer downloads the [latest stable SDK](https://github.com/moi-meta/moi/releases/latest), checks the archive hashes and prepares Chez Scheme. It asks before changing your shell profile or Windows user PATH. Press **Enter** at the prompt to leave future sessions unchanged.

**Windows · PowerShell 5.1 or 7**

```powershell
irm https://raw.githubusercontent.com/moi-meta/moi/main/install.ps1 | iex
```

**Linux and macOS · Bash or Zsh**

```sh
curl -fsSL https://raw.githubusercontent.com/moi-meta/moi/main/install.sh | sh && . "$HOME/.moi/env"
```

**Linux and macOS · Fish**

```fish
curl -fsSL https://raw.githubusercontent.com/moi-meta/moi/main/install.sh | sh && source "$HOME/.moi/env.fish"
```

Review the [Windows](install.ps1) or [Unix](install.sh) installer, [manage PATH yourself](docs/projects.md#sdk-locations) or [build from source](#build-from-source).

| Build host | Desktop prerequisites |
| --- | --- |
| Windows x64 | Visual Studio 2022 with **Desktop development with C++** and the Windows SDK |
| [Linux x64](docs/linux.md) | Install the [Ubuntu dependencies](docs/linux.md#build-a-first-app) or use a [Nix or Guix shell](docs/linux.md#nix-and-guix) |
| [macOS · preview](docs/macos.md) | Apple silicon or Intel, Xcode command line tools, CMake and Ninja |

Build desktop apps on the matching OS and architecture. All three hosts can build Android ARM64 and x86-64 apps. The first build fetches missing target tools. Allow several GB for Android.

## Create a project

Run these commands in the directory where you want to create `Counter/`. The tests run without a window or device.

```sh
moi doctor --host-only
moi new Counter --name "Tap Counter" --id com.example.counter
moi check Counter
moi test Counter
```

Open `Counter/` in [VS Code or Zed](docs/editors.md). The SDK supplies the Android activity and desktop window. The [generated project](docs/projects.md#project-structure) contains your screen in [`main.moi`](tools/starter/main.moi), the update function in [`app/model.moi`](tools/starter/app/model.moi) and its tests in [`tests/model.moi`](tools/starter/tests/model.moi).

### Edit a running app

Run one command from the parent of `Counter/`. Leave the watcher running while you edit.

| Target | Start a live session |
| --- | --- |
| Windows | `moi dev Counter --target windows` |
| Linux | `moi dev Counter --target linux` |
| macOS | `moi dev Counter --target macos` |
| Android phone | `moi dev Counter --target arm64-v8a --serial DEVICE_ID` |
| Android emulator | `moi dev Counter --target x86_64 --serial EMULATOR_ID` |

For Android, enable USB debugging and authorize the computer, or start an emulator. Replace the serial placeholder with the ID from `moi doctor`.

1. Tap **Add one** twice. The count is **2**.
2. In `Counter/main.moi`, change **Add one** to **Add ten**. In `Counter/app/model.moi`, change `(+ count 1)` to `(+ count 10)`. Save both files.
3. The label changes and the count stays at **2**. Tap **Add ten** to reach **12**.

[Update the test](docs/development.md#try-a-live-edit) if you keep the edit. You can also [try one function without saving](docs/development.md#try-one-function), [pick a control to find its source](docs/development.md#pick-a-control), [rewind state](docs/development.md#inspect-and-rewind-state) or [tune a running animation](docs/motion.md#tune-a-running-animation).

## Examples

<p align="center">
  <a href="examples/daybreak/"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/daybreak-night.png"><img src="docs/daybreak.png" width="28%" alt="Daybreak task list with category labels and a daily progress indicator"></picture></a>
  <a href="examples/sona/"><img src="docs/sona-windows.png" width="68%" alt="Sona playing a track on Windows with its searchable library open beside the player"></a>
</p>

| Project | What to look for |
| --- | --- |
| [Daybreak](examples/daybreak/) | Follow a task from an animated editor through validation, storage and optional sound effects. |
| [Sona](examples/sona/) | Browse a music library, queue video and connect playback to Android media controls. |
| [Folio](examples/folio/) | Search SQLite notes and switch between left-to-right and right-to-left layouts. |
| [Relay](examples/relay/) | Start two background producers, receive messages and cancel work. |
| [Stride](examples/stride/) | Drive a fixed-step simulation with keyboard or mouse input. |

[Browse all examples](examples/README.md) or explore [reactive signals](examples/signals.moi), [virtual lists](examples/list.moi) and [a ripple shader](examples/shaders/ripple.moi).

## Packages

Use the [package registry](https://moi-meta.github.io/moi-registry/) to check supported targets and browse public APIs. For example, to [add sound effects](docs/libraries.md#short-sound-effects) to the counter, stop the watcher and run these commands from the parent of `Counter/`.

```sh
moi search sound
moi info moi-sound
moi add moi-sound --project Counter
```

Commit `Counter/moi.json` with its exact versions and hashes. Run `moi deps Counter` after cloning. The CLI uses the [bundled catalog](registry/registry-v2.json) by default. To use a newer release, pass `--registry https://moi-meta.github.io/moi-registry/registry-sdk2.json` to `moi add`.

[Package features](docs/libraries.md#package-features) · [Upgrade dependencies](docs/libraries.md#upgrade-a-pinned-project) · [Write a plugin](docs/plugins.md)

## Build a release

Set the app version in `Counter/moi.json` and increment `versionCode` for Android updates. Choose one output. Without `--target`, `moi build` defaults to Android ARM64.

| Output | Command |
| --- | --- |
| Android APK | `moi build Counter --target arm64-v8a --release` |
| Android App Bundle | `moi package Counter --format aab` |
| Windows ZIP | `moi build Counter --target windows --release` |
| Linux tarball | `moi build Counter --target linux --release` |
| macOS app in a ZIP | `moi build Counter --target macos --release` |

The CLI prints the output path under `build/release/<id>/`. Configure [Android signing](docs/distribution.md#signing) for an installable release. Mac apps use local ad-hoc signing. See [distribution](docs/distribution.md) for store requirements and [cleanup](docs/projects.md#clean-build-outputs) for removing intermediate files.

## Build from source

Install Git and the [prerequisites for your host](#installation). Run the checkout’s launcher directly to keep your installed SDK and shell profile unchanged.

```sh
git clone https://github.com/moi-meta/moi.git
cd moi
```

Each recipe creates a new `Counter/` next to the checkout. Choose a directory where that name is available. The first invocation prepares the pinned Chez compiler. Set `MOI_SDK` to an empty directory first if you want an isolated toolchain.

<details>
<summary><strong>Windows x64 · PowerShell</strong></summary>

```powershell
.\moi.cmd setup --target windows
.\moi.cmd doctor --target windows
.\moi.cmd new ..\Counter --id org.example.counter
.\moi.cmd test ..\Counter
.\moi.cmd build ..\Counter --target windows --release
```

</details>

<details>
<summary><strong>Linux x64 · Ubuntu, NixOS and Guix</strong></summary>

On Ubuntu, install the [desktop dependencies](docs/linux.md#build-a-first-app). On NixOS, run `nix develop` with flakes enabled. On Guix, run `guix shell -m manifest.scm`. Stay in that shell for the build.

```sh
./moi setup --target linux
./moi doctor --target linux
./moi new ../Counter --id org.example.counter
./moi test ../Counter
./moi build ../Counter --target linux --release
```

</details>

<details>
<summary><strong>macOS preview · Apple silicon and Intel</strong></summary>

```sh
./moi setup --target macos
./moi doctor --target macos
./moi new ../Counter --id org.example.counter
./moi test ../Counter
./moi build ../Counter --target macos --release
```

</details>

For the compiler and CLI alone, use `setup --host-only` and `doctor --host-only` with the same launcher. See [building from source](docs/projects.md#building-from-source) for Android setup and [testing](docs/testing.md) for the SDK test suites.

## Guides

- **Write an app** · [Language](docs/language.md) · [Views](docs/views.md) · [State and effects](docs/runtime.md) · [Testing](docs/testing.md#testing-an-app)
- **Draw and animate** · [Canvas](docs/canvas.md) · [Motion](docs/motion.md) · [Input](docs/input.md) · [Frame scheduling](docs/frames.md) · [GPU shaders](docs/shaders.md)
- **Use the platform** · [Native services](docs/services.md) · [Platform support](docs/capabilities.md) · [Accessibility](docs/ui.md#accessibility)
- **Work on moi** · [Architecture](docs/architecture.md) · [Toolchain](docs/toolchain.md) · [Performance](docs/performance.md) · [Roadmap](PLAN.md)

Run `moi docs` for offline guides or `moi api search --filter ui/button` to look up a control. The [documentation index](docs/README.md) pairs each topic with working code.

## Versioning

moi follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html). Use [`moi new Counter --pin`](docs/projects.md#pin-a-project-to-an-sdk) to keep the CLI and editors on the same SDK version. The public API covers documented CLI commands, project settings, runtime behavior and [public libraries](docs/runtime.md#public-libraries). Libraries under `(moi private …)` are internal.

- **Since 1.0** · Breaking changes to stable APIs require a major release. Compatible features and deprecations increment the minor version. Compatible fixes increment the patch version.
- **Before 1.0** · Fixes incremented the patch version. Features, deprecations and breaking changes incremented the minor version.

[API stability policy](docs/api-stability.md) · [Release notes](CHANGELOG.md) · [Upgrade guide](docs/sdk-upgrades.md)

## License

The framework, documentation and original example code use the [MIT License](LICENSE). Application builds include the framework license in `NOTICES.txt`. Third-party code, fonts, assets and [packages](https://github.com/moi-meta/moi-registry/blob/main/PACKAGES.md#distribution-and-terms) retain their own licenses.
