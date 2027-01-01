# moi documentation

[Create a project](../README.md#create-a-project) · [Build from source](../README.md#build-from-source) · [Example apps](../examples/README.md) · [API reference](https://moi-meta.github.io/moi/) · [Package registry](https://moi-meta.github.io/moi-registry/)

Run `moi docs` to list the guides in your installed SDK. Use `moi docs index` to read this page offline or `moi api search --filter ui/button` to look up a control. You can also [export a project reference and compare SDK signatures](projects.md#search-and-compare-apis).

## From a counter to an application

1. **Run the starter.** [Install moi](../README.md#installation), generate a [project](projects.md), and connect [VS Code or Zed](editors.md). Run its headless tests before opening a window.
2. **Follow one event.** Learn the [application language](language.md) and trace a button press through [state, events and effects](runtime.md). Use [signals and memoized views](reactive.md) when a small part of a screen changes often.
3. **Build a screen.** Start with [named properties](views.md), then look at the [view tree](ui.md), [controls](controls.md), [responsive layout](layout.md), [navigation](navigation.md) and [themes](themes.md).
4. **Make changes live.** [Pick a control or use the REPL](development.md), [animate a transition](motion.md) and [profile a frame](profile.md).
5. **Ship a build.** Check [platform support](capabilities.md), [pin libraries](libraries.md), [test functions and views](testing.md#testing-an-app) and [package a release](distribution.md).

Examples use the installed `moi` command unless they refer to files in the SDK checkout. To run that checkout’s CLI from its root, use `.\moi.cmd` on Windows or `./moi` on Linux and macOS. An unqualified build targets Android ARM64. Specify `--target windows`, `--target linux` or `--target macos` for the local desktop.

## Find a feature

| I want to… | Read | Try |
| --- | --- | --- |
| Handle shortcuts, pointer input and gestures | [Keyboard and focus](ui.md#keyboard-commands-and-focus), [mouse input](input.md) and [multi-touch](ui.md#multi-touch) | [Ink](../examples/ink/) |
| Run a simulation at a fixed rate | [Frame updates](frames.md) | [Stride](../examples/stride/) |
| Draw images, typography, paths or glass | [Canvas](canvas.md) and [renderer choices](renderer.md) | [Daybreak](../examples/daybreak/) |
| Write image effects, mesh shaders or compute kernels | [Shader language](shaders.md) and [desktop GPU layers](libraries.md#desktop-gpu-layers) | [Ripple](../examples/shaders/ripple.moi), [Sprite](../examples/shaders/pipelines/sprite.moi) and [Counts](../examples/shaders/pipelines/counts.moi) |
| Capture a frame or export an image | [Retained images](canvas.md#shared-layout-and-retained-images) and [bitmap export](canvas.md#exporting-artwork) | [Proof](../examples/proof.moi) |
| Save preferences or protect data | [Recoverable settings](services.md#recoverable-settings) and [OS credential stores](services.md#credentials-and-encrypted-data) | [Sona](../examples/sona/sona/settings.moi) |
| Process data, use SQLite or talk to a server | [Async work, channels, JSON, HTTP and WebSockets](async.md) and [native services](services.md) | [Relay](../examples/relay/) and [Folio](../examples/folio/) |
| Move large files with progress and cancellation | [Streaming downloads](async.md#streaming-downloads) and [file copies](documents.md#streaming-files) | [Sona subtitles](../examples/sona/sona/subtitles.moi) |
| Exchange CSV, convert dates and generate a PDF | [Report packages](reports.md) | [Tally exports](../examples/tally/tally/exports.moi) |
| Open files, save documents or use multiple windows | [Documents](documents.md) and [windows and displays](windows.md) | [Tally](../examples/tally/) |
| Follow the OS theme, locale or motion preference | [System preferences and links](system.md) | [Theme studio](../examples/themes.moi) |
| Notify, share, add menus or use the tray | [Desktop and mobile integration](integration.md) | [Capability checks](capabilities.md) |
| Play a sound or build a media player | [Sound effects](libraries.md#short-sound-effects), [playback](services.md#audio-and-video) and [Android media sessions](media-session.md) | [Sona](../examples/sona/) |
| Reuse Scheme or publish a plugin | [Package-defined forms](extensions.md), [Scheme syntax](syntax.md), [library locks](libraries.md) and [package authoring](plugins.md) | [Palette](../examples/palette/) |
| Select Android SDKs by edition | [Distribution flavors](distribution.md#distribution-flavors), [manifest fields](libraries.md#android-plugin-fields) and [native views](native-views.md) | [Native tiles](../tests/fixtures/distributions/README.md) |

## Upgrade a project

Read the [release notes](../CHANGELOG.md) and [migration guide](sdk-upgrades.md) before changing an [SDK pin](projects.md#pin-a-project-to-an-sdk). Check the [package migration table](sdk-upgrades.md#package-migration-table), [update dependencies](libraries.md#upgrade-a-pinned-project) and run the project tests on each target.

## Understand the SDK

- [API stability](api-stability.md) explains the compatibility policy and how to check the public API manifest.
- [Project structure](projects.md#project-structure) covers the generated files, including [instructions for coding assistants](projects.md#coding-assistants).
- [Architecture](architecture.md) connects the compiler, event loop, native host and package system. [Toolchain](toolchain.md) covers launchers and host dependencies.
- [Platform hosts](../platforms/) describe the Android and desktop adapters. See the [Linux](linux.md) and [macOS](macos.md) setup guides for Linux x64 requirements and macOS preview limits.
- [Testing](testing.md) lists the available suites, emulator checks and distribution procedures. [Contributor guidance](../AGENTS.md) maps changes to source files and checks.
- [Performance](performance.md), [build times](build-speed.md) and [historical Android stability runs](stability.md) record measured configurations. Compare like builds and devices when reproducing a result.
