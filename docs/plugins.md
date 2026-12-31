# Write and publish a moi package

Package authors publish schema 2 editor metadata. For older packages that cannot run on the selected SDK, the reference generator can reuse previously rendered entries only when the package name, version and verified archive digest all match. New packages and active editor sessions never use those archived entries.

To use a package in an app, follow [installing a published package](libraries.md#install-a-published-package). To publish one, start from the smallest template that fits. Compare [moi-channels](https://github.com/moi-meta/moi-channels) for Scheme code, [moi-forms](https://github.com/moi-meta/moi-forms) for reusable form state and [moi-sound](https://github.com/moi-meta/moi-sound) for a native plugin. Each has an independent repository, manifest, version and release archive.

Packages are source distributions. Choose a lowercase namespace made of letters, digits and hyphens, beginning with a letter. Keep it independent of the consuming application's name. Start with one of these commands.

```sh
moi new measurements --kind scheme
moi new status-badge --kind ui
moi new host-info --kind native
```

Each directory has `moi-package.json`, `src/<name>.sls`, `README.md` and a placeholder `LICENSE`. The native template also provides `native/plugin.c`. The Scheme template exports `(greeting name)`, the UI template exports `(greeting key name)` and the native example exports `(platform-name)`. The UI caller owns state and passes stable keys. Pass event data to controls so each application can choose how to handle actions.

All three templates include a [package-specific `AGENTS.md`](../tools/templates/package-agents.md) for coding assistants. It covers Scheme library conventions, public exports, target support and testing a consumer. Run `moi docs package-agents` to view the same guidance for an existing package. Customize the file in your repository. It stays outside the published ZIP.

## Automatic native selection

In moi 2.16 and later, use `native.imports` when only specific libraries need the native implementation. A direct or transitive import of **any exact path** in the list selects the plugin once. Sibling libraries do not select it. Omit the list to keep the usual package-wide behavior. An explicit project `plugins` entry still requests the implementation.

Declare `{"schemeOnly": true}` as the entire target description where the Scheme code runs without a plugin. Omitting a target still means unsupported. Give the app a useful fallback on Scheme-only systems. Do not call missing foreign procedures there. The same dependency pin and import can be used across builds.

For example, this fragment keeps a reader out of desktop binaries and out of Android apps that use only `reader` or `reader/store`. The implementation lives in the package. Consumers need no feature flags.

```json
{
  "native": {
    "abi": 2,
    "sdk": {"min": "2.16.0", "before": "3.0.0"},
    "imports": ["reader/preferences"],
    "targets": {
      "windows-x64": {"schemeOnly": true},
      "linux-x64": {"schemeOnly": true},
      "macos-arm64": {"schemeOnly": true},
      "macos-x64": {"schemeOnly": true},
      "android-arm64-v8a": {"sources": ["android/java/demo/Reader.java"]},
      "android-x86_64": {"sources": ["android/java/demo/Reader.java"]}
    },
    "android": {"views": {"reader-preferences": "demo.Reader"}}
  }
}
```

Every import path must name a shipped base library. Declare at least one implemented target. Use [features](#declare-package-features) for capabilities a consumer chooses independently of the platform. Keep package declarations and the registry minimum at 2.16.0 or later.

## Declare package features

Set the minimum SDK to `2.4.0` or later in the registry and any native manifest. Add a `features` map to `moi-package.json`. This example shows a fragment of a hypothetical studio package.

```json
{
  "features": {
    "audio": {
      "description": "Load the sound tools and bundled tone.",
      "libraries": ["studio/audio"],
      "assets": ["tone.wav"]
    },
    "video": {
      "description": "Expose the video tools.",
      "libraries": ["studio/video"]
    }
  }
}
```

- Use distinct lowercase names beginning with a letter, followed by letters, digits or hyphens. The limit is 32 names of up to 32 characters each, with 96 characters across names and separators. Give each a description.
- Keep a base library. A feature owns its listed modules under `src/` (omit `.sls`) and assets under `assets/`. List each file once. Keep imports of optional libraries out of the base. Include all public modules in `moi-editor.json`.
- For a native package, `sources` lists optional C and header paths relative to `native/`. Add platform files to `features.NAME.native.targets.TARGET.sources` as in the base manifest. Existing targets may gain sources, links and system libraries. A feature can also add provider declarations, Android views, services, permissions and Maven dependencies. Existing repository approval, lock and digest rules still apply. Review new Android dependencies with `--write-lock`.
- Maps extend existing maps and arrays append in sorted feature order. Scalar settings cannot be overwritten. Base targets, SDK range, ABI and exact package requirements stay fixed. All features must coexist. The full archive is verified before selected files are staged. Keep ZIP size limits in mind even for disabled content.
- Test the default, each selection and switching back in the same project. Run `moi deps .` after changing pins. See the [network manifest](https://github.com/moi-meta/moi-network/blob/v0.6.0/moi-package.json) and [release isolation test](../tests/integration/network-features.ss) for independently selected Scheme libraries, native headers, Windows link libraries, Android permissions and SHA-256 pinned TLS runtimes.

## Native interface

Desktop targets may declare [nonvisual services](native-views.md#desktop-providers) with `services` in SDK 2.10 and later. Service names must be unique on each target, lowercase with optional digits and hyphens, beginning with a letter and at most 64 characters. A selected macOS target that links `IOBluetooth` or `CoreBluetooth` adds a Bluetooth usage explanation to the app bundle. Keep optional framework declarations inside the feature that needs them.

Read [moi_plugin.h](../platforms/shared/include/moi_plugin.h) and the [manifest reference](libraries.md). Use ABI 2 for every native plugin, set your minimum and exclusive upper SDK bounds, then list each tested target. Put portable C11 sources in `native/`, Mac files in `native/macos/`, Linux files in `native/linux/`, Windows files in `native/windows/` and Android files in `native/android/`. Use different file names across the selected set. Declare any headers or shared libraries in [archive maps](libraries.md#pinned-native-archives).

`moi new host-info --kind native` sets `native.sdk.min` to the exact SDK in use and `before` to the next major release. For example, a generator running under `1.0.0` emits a lower bound of `1.0.0` and an upper bound of `2.0.0`. Review [candidate eligibility](libraries.md#sdk-ranges) and narrow targets to those you have tested. The native ABI is independent of the SDK major. A change to the manifest needs a new package version and archive. See the [1.0 migration inventory](sdk-upgrades.md).

### Platform sources

Starting in 0.36.0, a native target can list extra `sources` relative to
`native/` and link specific SDK `systemLibraries`. Set the minimum SDK
version accordingly. This example shows the `targets` object for `host-info`.

```json
{
  "macos-arm64": {
    "sources": ["macos/platform.m"]
  },
  "macos-x64": {
    "sources": ["macos/platform.m"]
  },
  "linux-x64": {
    "systemLibraries": ["m"]
  },
  "windows-x64": {
    "sources": ["windows/platform.cpp"],
    "systemLibraries": ["winmm"]
  },
  "android-arm64-v8a": {
    "sources": ["android/java/demo/plugin/Bridge.java", "android/res/raw/host_info_message.txt"],
    "systemLibraries": ["log"]
  }
}
```

For [macOS](macos.md), set the SDK minimum to 0.41.0 or later. Each CPU has a separate manifest key. Test each one you advertise on a native Mac. Both use C11 and accept explicitly declared Objective-C `.m` files compiled with ARC. Cocoa is already linked. The system library list accepts `m`, `z`, `iconv` and `pthread`. From SDK 0.54.0 a Mac target can request `AVFoundation`, `CoreMedia` and `ImageIO` in a `frameworks` array. SDK 0.82.0 adds `Security` for optional Keychain clients. Declare it on each Mac target that uses it and set the package SDK minimum accordingly. Use `archives` to pin ZIP or tar.gz members including notices and thin Mach-O libraries. Map the regular library file to `runtime/libNAME.dylib`. The SDK checks the CPU and library type, then signs each copy in `Contents/Frameworks` before signing the app. In development the libraries live under `lib/` next to the executable. Load them at runtime using the executable location. Mac targets do not accept `links` or `exports`.

Declare each supported ABI separately. Portable and platform `.c` and `.h`
files are still selected automatically. Windows also accepts declared
`.cpp` and `.hpp` files, with C++17 and C linkage for the descriptor
and entry points shared with C. An ABI 2 Android target with Java sources
and an initializer or [view provider](native-views.md) can omit C code
when it exports no C provider table. The SDK supplies an empty descriptor.
Match the Java package to the path under `android/java/` and put its
`package` declaration on its own line. Refer to app resources through
`org.moi.scheme.R`. Use the package name with hyphens changed to underscores
and a trailing underscore for resource names. Supported folders include
`raw` (txt, json, bin, wav), `drawable` (xml, png, webp), `layout` and
`xml` (XML files). Resource qualifiers and values files are outside this format.

The [target validator](../tools/cli/plugins.ss) lists the accepted
system libraries. Each input must exist, match its platform and be declared
by at least one target. Only inputs for the selected target of an imported
plugin reach the app. Duplicate Java paths and conflicting resources fail
before compilation. The SDK owns CMake and Gradle. Packages cannot add
build scripts, compiler flags or arbitrary linker arguments. Review code
and permissions before importing a package. Plugins run with the app's privileges.

### Android dependencies and startup

The optional ABI 2 [Android manifest block](libraries.md#android-plugin-fields) applies to declared Android targets of selected plugins. Packaging an app still uses the SDK’s Gradle project. Depend on an AAR for library-owned activities, services, receivers, resources, consumer shrinker rules and ABI-filtered JNI libraries. Review the merged manifest and the SDK’s licensing obligations. Android releases enable [R8 and resource shrinking](distribution.md#shrinking-and-crash-reports) by default. Review `keepClasses` and `optionalClasses` in the Android block for vendor-specific exceptions. The project does not accept raw XML overlays, package-supplied scripts, Gradle plugins or standalone ProGuard directives.

An optional fully qualified `initializer` implements `public static void initialize(android.app.Application app)`. The SDK generates one Application subclass and calls each distinct initializer on the Android main thread in package-name order. Do not retain an activity, start blocking work or create views there. Initializers and AAR components run with the app’s privileges. Reserve this hook for process setup.

### Android library integration

The [bridge package](../tests/fixtures/aar/sample-bridge/moi-package.json) shows the two declarations for an independent [Android library](https://developer.android.com/studio/projects/android-library). The coordinate below is local to the test. Replace it with a reviewed release available to your project.

```json
{
  "maven": ["org.moi.fixture:components:1.0.0"],
  "initializer": "demo.bridge.Startup"
}
```

Put this block under `native.android`. List the [Java adapter](../tests/fixtures/aar/sample-bridge/native/android/java/demo/bridge/Startup.java) and its raw resource in each Android target. The AAR supplies its [private components](../tests/fixtures/aar/payload/AndroidManifest.xml), strings and consumer rules. Qualify provider authorities with `${applicationId}` so multiple app IDs can coexist. Use explicit intents for private components. Android can create a provider before the application initializer runs. Keep dependencies in that order.

Run the app's release build with `--write-lock`, review the compile and runtime graphs and digests, then rebuild with `--offline`. Inspect the final manifest for export flags, authorities and unexpected permissions. Test the shrunk build and remove the import to [verify exclusion](testing.md#android-library-integration). No SDK edits are required.

### Standalone native tests

For a standalone harness on SDK 0.81.0 or later, pass the checkout as `MOI_ROOT` to CMake. Update test targets that previously included `native/include`.

```cmake
target_include_directories(probe PRIVATE "${MOI_ROOT}/platforms/shared/include")
```

A package built by `moi build` already receives that include directory. Leave package sources in their own `native/` tree and keep the SDK’s shared implementation headers off the include path.

### Plugin descriptor

The SDK adds [`platforms/shared/include/`](../platforms/shared/include/) to the compiler search path. Include `moi_plugin.h` by name. The runtime owns plugin discovery and dispatch through its private plugin manager. Packages supply callbacks through the descriptor below.

Export one descriptor for your namespace. For `host-info` it looks like this.

```c
#include "moi_plugin.h"

static void start(SDL_Window *window) {
    (void)window;
    moi_plugin_bind("host_info_platform_name", (void *)SDL_GetPlatform);
}
const MoiPluginV2 moi_host_info_plugin = { .init = start };
```

In `src/host-info.sls`, use `(define platform-name (foreign-procedure "host_info_platform_name" () string))`. Match the exact C ABI and prefix foreign names. Bind during initialization. Access these symbols only in a native app, or provide a test double for host-only tests.

| Optional callback | Contract |
| --- | --- |
| `init(window)` | Runs on the SDL thread before the Scheme app starts. Register functions and initialize resources. |
| `active(foreground)` | Suspend or resume work with the app. |
| `event(event)` | Return true to consume an SDL event. Let unhandled input reach the framework. |
| `redraw()` | Optional polling callback. Installing one keeps a 12 ms maximum sleep for compatibility. Prefer the wake API below. |
| `draw(renderer)` | Render before presentation. Restore renderer state and keep the renderer borrowed. |
| `reset()` | Discard dependent textures and caches. Recreate them when next used. |
| `close()` | Stop workers and release resources in reverse plugin order. |

Keep callbacks short. Do not retain SDL events or renderers, call into Chez from unmanaged threads, or assume a full restart on a Scheme hot reload. Rebuild the dev host after changing a native import or its sources. Permissions declared in a package still require normal platform consent when applicable.

### Migrating a native plugin

moi 0.73.0 accepts only plugin ABI 2. The CLI reports the package name and version for unsupported plugin ABIs. Publish a new package version after these changes.

1. Set `native.abi` to `2` and include `moi_plugin.h`. Export a `const MoiPluginV2` with the same symbol name. Use designated initializers. A plugin that only binds functions can set just `.init`, as [Spectrum does](https://github.com/moi-meta/moi-spectrum/blob/v5.0.0/native/hsv.c).
2. For a decoder, remove `native.role` and the `.playback` slot. Declare [playback providers](#playback-providers) and retrieve the host with `moi_provider_find`. Service revisions are independent of the plugin ABI.
3. Run a [release probe](#testing-a-package-before-publication), then update dependent packages and their exact pins. For an app, follow the [upgrade steps](libraries.md#upgrading-native-plugins).

### Versioned providers

Use native ABI 2 and a minimum SDK of 0.46.0. Export `const MoiPluginV2 moi_<namespace>_plugin` with the callbacks your plugin needs. Add a `provides` object to the native manifest, for example `"provides": {"example.clock": 1}`. Keys are dotted lowercase names, each part starting with a letter and containing letters, digits or hyphens. The positive integer revision describes the table layout. It is independent of the package version and plugin ABI.

```c
typedef struct { Uint64 (*ticks)(void); } Clock;
static const Clock clock_functions = { SDL_GetTicks };
static const MoiProvider tables[] = {
    MOI_PROVIDER("example.clock", 1, clock_functions)
};
const MoiPluginV2 moi_clock_plugin = {
    .providers = tables, .provider_count = SDL_arraysize(tables)
};
```

A consumer can declare `"needs": {"example.clock": 1}` in its native manifest or just one target. Import both packages. A missing required revision or two providers of the same name and revision fail the build. Omit `needs` for optional services. Supply the same shared C layout in both packages.

```c
const Clock *clock = moi_provider_find("example.clock", 1, sizeof(Clock));
if (clock) SDL_Log("Ticks %llu", (unsigned long long)clock->ticks());
```

The manager checks table names, count, revision and nonempty storage before starting Chez. Lookup returns NULL for a missing revision or a table smaller than requested. Tables are immutable, available before the first init callback and valid through shutdown. A provider must document when its functions can run. Avoid relying on initialization order. Use a new revision for incompatible layouts. No package can supply compiler flags or build scripts. See the [independent producer and consumer](../tests/services/contracts/) and run `moi test --suite providers`.

### Playback providers

For a decoder, require `moi-playback` 0.4.0, import `(moi-playback)` and
include [moi_playback.h](../platforms/shared/include/moi_playback.h). Declare
`"provides": {"moi.playback": 1}` and `"needs": {"moi.playback.host": 1}` in
`native`. Export a static `MoiPlaybackV1` through `MOI_PROVIDER` and look up
`moi.playback.host` with `sizeof(MoiPlaybackHostV1)`. See [moi-mpv](https://github.com/moi-meta/moi-mpv/blob/v6.0.0/native/cinema.c).
The [playback package](https://github.com/moi-meta/moi-playback) owns the player, platform engines and window callbacks.
The [metadata package](https://github.com/moi-meta/moi-metadata) exposes `moi.metadata` independently.

See the [decoder test](../tests/services/provider.c) for a minimal implementation.

The host selects one provider on load. Return nonzero on successful actions,
seconds for position and duration, pixels for dimensions and a
`MOI_PLAYBACK_*` state for status. A new load and shutdown both close
active playback. Release renderer resources on reset and support repeated closes.

The host table returned by `moi_provider_find` is borrowed. Use `gain` to tint video
on Windows, `pick` to launch a system picker and `window` for the two window
actions. The Android-only `resolve` returns the number of UTF-8 bytes written
or zero. Retain takes a URI, relative lookup takes a URI and name separated
by a newline, and folder requests use a nonempty placeholder. Follow the
buffer contract in the header. `extension` passes provider-specific commands
to the active provider and returns zero when idle. Values 0–12 and 18
are reserved. Bind your package's own Scheme entry points with
`moi_plugin_bind`.

## Testing a package before publication

Add a small application at `tests/probe/main.moi` inside the package repository. Include any test-only assets in `tests/probe/assets/`. The application should exercise the public API, log `PASS package probe` using `moi/log-line` on success and draw three frames in desktop smoke mode. The test sources and assets stay out of the package ZIP.

From the SDK checkout, run `moi test --suite package-probe --source ../measurements` to build a fresh archive, install it in a temporary project and exercise a release build on the current desktop. The desktop probe uses SDL’s dummy audio driver. Use `--target x86_64 --serial emulator-5584` or `--target arm64-v8a --serial emulator-5584` to sign and test on a compatible SDK emulator. Without a serial the Android check only builds and inspects the APK. The probe resolves required packages from the SDK snapshot. Use `--registry path/to/registry-v2.json` to check a candidate with unpublished dependencies. Compare the printed SHA-256 across targets and with your release ZIP.

### Package CI

The moi-meta package repositories pin reusable workflows to a full commit in this repository. Update the workflow pin independently from the SDK revision being tested. Each caller checks out its own sources with read-only permissions. No workflow publishes a release.

- [Package checks](../.github/workflows/package-check.yml) builds a local archive on Ubuntu and runs the package’s Scheme host tests. Pull requests get this check. Direct changes to package inputs on `main` also get it. A package can supply extra checks in `.github/actions/host/action.yml`.
- [Desktop probes](../.github/workflows/package-desktop.yml) build and run a release consumer. They run separately from review. In the package’s **Actions** tab, choose **Release probe** to run all supported desktop targets or retry a specific runner. A package can provide an isolated service session in `.github/actions/probe/action.yml` or additional checks in `.github/actions/desktop/action.yml`.
- [Native engines](../.github/workflows/package-engine.yml) rebuild on engine changes to `main`. Select one target to retry a build. The optional Apple silicon cross-build verifies the architecture on Intel. It cannot establish runtime behavior on an Apple silicon machine.

For a release, verify every advertised target against the candidate. Reuse successful runs for the same commit, SDK and target. Imaging and barcode use manual consumer probes so a release event cannot repeat a candidate run. Select **candidate** when the manifest pins an unpublished engine artifact. Its SHA-256 must match before it enters the local artifact cache.

## Signed GitHub Releases

A package can have its own public repository, version history and issue tracker. Name the repository after its namespace and publish from a signed, annotated `v<version>` tag. From a moi checkout, these commands first rebuild the signed source locally, then publish after you have tested that ZIP and pushed the same tag.

```powershell
moi tools release-package --project ../measurements --repository owner/measurements --version 0.1.0
moi tools release-package --project ../measurements --repository owner/measurements --version 0.1.0 --publish
```

The second command needs GitHub CLI access and the publisher's GPG key. It checks the remote tag object, signs the checksum, uploads a draft, compares all three uploaded digests, publishes it and repeats the checks. Prerelease versions are marked as previews. A failed upload may leave a draft for review. Published assets are never replaced. Verify the signature with a trusted publisher key and compare the ZIP digest before installation.

Declare [package assets](libraries.md#package-assets) explicitly and test each target. To list a release, submit its immutable URL, digest, documentation, targets and license to the [public catalog](https://github.com/moi-meta/moi-registry#contribute). You can also distribute it directly.

## Publishing independently

For official moi packages, release the required SDK first. Verify the public SDK downloads and test the package with a clean installation of the declared minimum version on each supported target. Keep the package local or in draft until users can install that SDK. Repeat the check before merging its [registry entry](https://github.com/moi-meta/moi-registry).

1. Set the SemVer version and exact `requires` in the manifest. Choose your own distribution terms in `LICENSE`. Document imports, dependencies, supported targets, example usage and any permission requirements in `README.md`.
2. Run `moi publish host-info --output out`. This local command checks the manifest, paths, documentation and license, then writes `host-info-0.1.0.zip` and `host-info-0.1.0.zip.sha256`. The default destination is `build/publish` in the SDK. It refuses to overwrite a different archive for that version. It does not upload anything.
3. Try `moi add out/host-info-0.1.0.zip --project TestApp`. Import `(host-info)`, then build and run on every advertised target. Validate shutdown, window changes and error paths. Call `moi deps TestApp --target windows` to verify pins and compatibility. Use `moi update path/to/new.zip` to test upgrades.
4. Publish the exact ZIP and checksum on an HTTPS host you control. For GitHub, use a repository named after the package, create the release tag `v0.1.0` and attach both files. Use the actual archive as the release asset. Share its digest through a trusted channel. Issue a new version if contents change.

```sh
moi add github:owner/host-info@0.1.0 --sha256 <digest>
moi add https://example.org/releases/host-info-0.1.0.zip --sha256 <digest>
```

Use one installation command. The GitHub form checks the manifest identity and resolves to the corresponding HTTPS release asset. For a monorepo or different tag convention use the direct HTTPS URL. No central account or package server is required.

The publisher includes the manifest, license, README, optional [editor metadata](extensions.md) and allowlisted source files. It sorts names ordinally and normalizes ZIP metadata. Identical input bytes produce a reproducible ZIP. Keep source line endings consistent, for example with `* text eol=lf` in a source-only package. The SHA-256 covers the entire ZIP. Inspect dependencies before trusting their code.

## Run the generated tests

New Scheme and UI packages include `tests/check.ss`. Run `scheme --libdirs "src;../moi/scheme" --script tests/check.ss` from a package beside an SDK checkout. Use a colon between directories on Unix. The UI starter uses `moi/view/tree` so the test needs no native window.

Native packages include `tests/probe/main.moi`. Run `moi test --suite package-probe --source ../package-name` from the SDK checkout. This builds and runs a temporary release against the package ZIP. Test all advertised targets before publishing.

## GPU layers

Declare a minimum SDK of 2.23.0 when using the optional `MOI_CANVAS_LAYERS` functions in [moi_plugin.h](../platforms/shared/include/moi_plugin.h). The `MoiPluginV2` layout and ABI remain unchanged. The application selects its renderer. Call these functions on the SDL thread only. See the [native fixture](../tests/layer/native/plugin.c) and its [canvas draw](../tests/layer.ss).

1. Borrow `moi_canvas_gpu_renderer()` and `moi_canvas_gpu_device()` for the primary GPU canvas. Either can return NULL on a fallback or secondary renderer. Never claim the window, change the swapchain, present, or destroy the borrowed device.
2. Create a straight-alpha target texture with the borrowed renderer. Use its `SDL_PROP_TEXTURE_GPU_TEXTURE_POINTER` only while the SDL texture lives. Flush earlier SDL draws before submitting a GPU pass that rewrites the texture. Finish and submit that pass before compositing. Packages own their command buffers, pipelines and textures.
3. Call `moi_canvas_register_layer(texture)` once. It returns an opaque unsigned 64-bit handle, or zero for an invalid, duplicate, foreign or excess registration. Up to 32 layers can be live together. Expose the handle through a package procedure. Call `(canvas/gpu-layer handle box)` at the intended point in the view. It applies the current transform, clip, opacity and blend settings. Draw a fallback on `#f`, including for stale handles or drawing a target into itself.
4. On resize, unregister a replaced handle with `moi_canvas_unregister_layer(handle)` before destroying its texture. Repeat cleanup for all resources in both reset and close. Reset invalidates all handles, even if a new device reuses an address. Reacquire the device and create new handles on the next draw. The SDK never destroys a package's registered texture.

For [profiling](profile.md#in-app-measurements), pass `moi_canvas_layer_stats` the handle, draw count, instance count and uploaded bytes since the last report, then the current resource count and resident bytes including the target. Count shared resources once. Save a nonzero `moi_canvas_sample_token()` when submitting timed work. Later, only when a GPU result is ready, call `moi_canvas_gpu_elapsed(handle, token, nanoseconds)` on the SDL thread. It rejects retired handles and tokens after reset or resampling. Skip missing timestamps. Do not block on a fence to collect telemetry.

## Waking the renderer

From moi 0.63.0, publish frame data under your own synchronization, release your lock and call `moi_plugin_request_redraw()`. The call is thread-safe. Repeated requests coalesce until SDL checks for a frame. It never calls Scheme from the producer thread. Omit the descriptor's `redraw` callback to allow idle sleep. Stop and join producers in `close`. A package supporting older SDKs can test `#ifdef MOI_PLUGIN_REDRAW_WAKE` and keep its existing polling callback in the fallback branch.
