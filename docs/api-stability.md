# API stability

Use the status of the **import** to choose an interface. In VS Code or Zed, hover over a library name to see its status. A symbol hover describes the declaration, which can come from another library through a re-export. Check the [capability matrix](capabilities.md) separately before relying on an OS service.

## Library inventory

The [2.24 contract](../api/2.24.0.scm) adds the [shader language](shaders.md) and generated-source inspection. Existing Scheme exports and plugin ABI 2 are unchanged.

The [2.23 contract](../api/2.23.0.scm) adds four [canvas procedures](canvas.md#shared-layout-and-retained-images), a [shader manifest](canvas.md#pipeline-shaders-for-packages) and optional [GPU layer functions](plugins.md#gpu-layers). It preserves all 2.22 exports, the library inventory and the ABI 2 plugin descriptor layout.

The [2.22 contract](../api/2.22.0.scm) adds [moi/frame](frames.md), frame effects and active-time events. It retains all 2.21 exports and plugin ABI 2. There are now 42 stable libraries and three experimental ones.

The [2.21 contract](../api/2.21.0.scm) adds [moi/input](input.md) and opt-in window input notifications. It retains all 2.20 exports and plugin ABI 2.

The [2.20 contract](../api/2.20.0.scm) retains all 2.19 exports and plugin ABI 2. It adds four notification operations, `share/offer!`, the `desktopLinks` project setting and experimental Windows selection feedback. Review [notification timing changes](sdk-upgrades.md#moving-to-220) when upgrading.

The [2.19 contract](../api/2.19.0.scm) retains all 2.18 exports. Five [desktop accessibility operations](sdk-upgrades.md#moving-to-219) now report experimental support on Linux and macOS.

The [2.18 contract](../api/2.18.0.scm) adds `system/preference` and eleven [operation-level queries](capabilities.md#platform-matrix). All 2.17 calls and capability names remain valid.

The [2.17 contract](../api/2.17.0.scm) adds six [positioned text operations](canvas.md#text-along-a-path) and retains the [2.16 exports](../api/2.16.0.scm). The [2.16 contract](../api/2.16.0.scm) adds automatic native selection and retains the [2.15 exports](../api/2.15.0.scm) across 43 SDK libraries. [Base64](async.md#base64) is additive and retains all [2.14 exports](../api/2.14.0.scm). Keyboard commands, focus requests and snapshot policies retain the [2.13 signatures](../api/2.13.0.scm). Streaming transfers preserve all [2.12 exports](../api/2.12.0.scm). Shape clips and dashes retain the [2.11 exports](../api/2.11.0.scm). Multiline labels and canvas paragraphs preserve the [2.10 exports](../api/2.10.0.scm). Offscreen export and service commands retain the [2.8](../api/2.8.0.scm) and [2.7](../api/2.7.0.scm) exports. The multi-touch additions retain the [2.6 exports](../api/2.6.0.scm). Font families and slider mapping retain the [2.5 exports](../api/2.5.0.scm). The new strokes, picking and pointer APIs preserve the [2.4 exports](../api/2.4.0.scm). The 2.4 CLI and manifest additions retain the [2.3 exports](../api/2.3.0.scm). The 2.3 additions preserve the exported call shapes in the [2.2](../api/2.2.0.scm) and [2.0](../api/2.0.0.scm) contracts.

| Stable interfaces | Imports |
| --- | --- |
| Models and runtime | `moi`, `moi/async`, `moi/build`, `moi/frame`, `moi/reactive`, `moi/state` |
| Views and controls | `moi/controls`, `moi/fields`, `moi/layout`, `moi/motion`, `moi/navigation`, `moi/navigation/ui`, `moi/theme`, `moi/ui`, `moi/view`, `moi/view/tree` |
| Rendering and text | `moi/canvas`, `moi/draw`, `moi/text` |
| Data and communication | `moi/base64`, `moi/database`, `moi/files`, `moi/http`, `moi/json`, `moi/storage`, `moi/websocket` |
| Platform services | `moi/android`, `moi/camera`, `moi/clipboard`, `moi/device`, `moi/display`, `moi/documents`, `moi/gamepad`, `moi/input`, `moi/menus`, `moi/notifications`, `moi/permissions`, `moi/share`, `moi/system`, `moi/window` |
| Host tests | `moi/test`, `moi/test/screen` |

Three **experimental** interfaces need more experience before we promise their complete behavior. Check [release notes](../CHANGELOG.md) when using the diagnostics payload in `moi/diagnostics`, the Android service lifecycle in `moi/media-session` or the explicit Scheme macro library `(moi syntax)`. The ordinary [.moi application grammar](language.md) is part of the stable surface. Importing the optional Scheme library and using the app language are separate choices.

These historical imports were removed in 2.0. See the [migration guide](sdk-upgrades.md#moving-to-20) for syntax and startup changes.

| Removed library | Replacement |
| --- | --- |
| `moi/model` | Use `defstruct` in a .moi file or import it from `(moi syntax)` in Chez. |
| `moi/container` | Use `moi/view` for hosting, interaction and composition. Use `moi/ui` for declarative controls. |
| `moi/container/tree`, `moi/ui/tree` | Import `moi/view/tree` for low-level nodes and routing. |
| `moi/playback` | Pin [moi-playback and moi-metadata](libraries.md) explicitly. Use the former for playback and the latter for media tags and cover art. Choose a provider for the target. |

Libraries under `(moi private …)` are implementation details. External packages follow their own release histories. A stable interface can expose a service that is unavailable on some targets. Handle its documented fallback. Stable targets are Windows x64, Android ARM64 and x86-64, and [Linux x64](linux.md). [macOS](macos.md) remains in preview on Apple silicon and Intel.

## Change policy

For the transition to 2.0 only, we shortened the waiting period below. Existing applications can stay on the signed 1.1.0 SDK. The [roadmap](../PLAN.md#moi-20) separates removal of old interfaces from publication of 2.0 packages. All 1.x releases keep the 1.x contract.

From 1.0, publish compatible additions and deprecations in minor versions. For each deprecation, document the replacement, migration example and earliest removal in the changelog and editor help. Keep stable names and compatibility aliases through the remainder of the current major version. Allow at least two subsequent minor releases and six months after a deprecation announcement before removal at a major boundary. If the window has not elapsed, retain the name. During 0.x follow the [pre-1.0 policy](../README.md#versioning). Experimental interfaces can change in a minor release with explicit migration notes.

The [native contract](plugins.md#native-interface) stays at ABI 2. Package-owned immutable tables must remain valid through shutdown. The host resolves a name, exact revision and minimum table size. Playback, its host and metadata currently use revision 1. A breaking table layout requires a new provider revision. Call plugin lifecycle methods on the SDL thread. Borrow event and renderer arguments only during the call. Reset invalidates dependent resources. Stop producers and join workers before releasing storage on close. A worker may request a coalesced redraw through the wake API. Keep application state and Chez callbacks on their owning thread.

## Review a change

Compare the [2.0 contract](../api/2.0.0.scm) against the [1.1 contract](https://github.com/moi-meta/moi/blob/v1.1.0/api/1.1.0.scm) to review removals.

```sh
moi tools api-manifest
moi tools api-manifest --output build/proposed.scm
git diff --no-index api/2.24.0.scm build/proposed.scm
moi test --suite contract
```

The check reports the first changed row. Export to a fresh path for a complete diff. Use `--source FILE` to check a different reviewed baseline. Never overwrite an earlier release's baseline. When accepting a change, publish a new versioned file, point the checker at it, and include the compatibility decision, migration notes and tests in the same review.

The [generator](../tools/cli/api-manifest.ss) reads SDK declarations, CLI validators, platform support and public C headers. It cross-checks each export set with Chez and records argument counts, rest parameters, macro signatures and public record operations. Indirect calls can use their published signature. Grammar, event delivery and effect timing also have explicit contract rows. Tests for the application reader, runtime, native providers and release builds cover behavior that a signature comparison cannot prove. Use `moi api export` for a searchable project reference including restored dependencies.
