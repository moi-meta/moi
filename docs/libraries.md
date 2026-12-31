# Scheme and native packages

[Browse packages](https://github.com/moi-meta/moi-registry/blob/main/PACKAGES.md) or run `moi search`. Use `moi info name` to inspect the source, license, supported targets and exact dependencies. Run `moi add name` from the project directory.

Use packages to share Chez Scheme libraries, UI components and optional native plugins between projects. A package is a ZIP of source libraries, a manifest and an optional `LICENSE`. The consuming project records the exact versions and hashes. You can keep archives alongside your project or host them at HTTPS URLs.

## Automatic platform support

As of moi 2.16, one package can ship native code for selected operating systems and Scheme implementations for the others. Install it once. Import the library you need. The SDK follows transitive imports and the build target to select the implementation. A package author can [declare exact native imports and Scheme-only targets](plugins.md#automatic-native-selection). A missing target still fails the build.

## Package features

Since moi 2.4, packages can ship optional libraries, assets and native code in one verified ZIP. Features start disabled. Run `moi info moi-network` for descriptions from the bundled reference. From your project, choose one of these commands.

| Intent | Command |
| --- | --- |
| Add ordinary networking | `moi add moi-network` |
| Add networking with Android Wi-Fi multicast reception | `moi add moi-network --features multicast` |
| Authenticate a TLS server | `moi add moi-network@0.6.0 --features tls` |
| Enable DNS, TCP clients and advisory connection cost | `moi add moi-network@0.6.0 --features cost,tcp` |
| Enable it on an existing installation and update | `moi update moi-network --features multicast` |
| Clear the selection at an exact version | `moi update moi-network@0.6.0 --no-features` |

For several features, pass one comma-separated argument, for example `moi add moi-bluetooth --features ble,discovery` for [Bluetooth](#bluetooth-on-desktop-and-android). Entries in `moi.json` contain a sorted `"features": ["ble", "discovery"]` array alongside the exact version, source and digest. You can edit this array and run `moi deps . --offline` to change the selection without upgrading a version. An empty or omitted array on a pin selects the base package.

`moi update` preserves the selection. With a single package, `--features` replaces its full selection and `--no-features` clears it. Remove imports of disabled libraries. Unknown, empty and duplicate names stop the edit before it changes the project. As with other pins, a flavor may own a distinct selection when the dependency is declared in that flavor. A shared pin applies to every flavor. Flags do not propagate to dependencies.

Read the [migration example](sdk-upgrades.md#moving-to-24) and the [authoring guide](plugins.md#declare-package-features).

## Install a published package

From a generated project, run the following for the [short sound effects package](https://github.com/moi-meta/moi-sound).

```sh
moi info moi-sound
moi add moi-sound@0.5.0
moi deps
```

Import `moi-sound:sound` to call `sound/load`. Commit the updated `moi.json` with the code that uses the package. Run `moi deps` in a fresh checkout. Check each intended target before choosing a dependency. A package can support fewer hosts than the SDK, even when it contains only Scheme. Preview releases need their full version, for example `moi-charts@0.1.0-preview.5`.

## Upgrade a pinned project

See the [2.0 migration guide](sdk-upgrades.md) for all 24 package versions, earlier SDKs and rollback.

Start with `moi doctor --project . --host-only` to check the selected SDK, entry file, configuration and package archives. Add `--target arm64-v8a` in place of `--host-only` to check the Android tools and package targets. Supply `--flavor NAME` to inspect that flavor's development settings. Use `--offline` to require cached downloads.

Run `moi upgrade --dry-run --project . --target arm64-v8a` from the **destination SDK**. Unlike normal commands, this preview reads the existing SDK pin without switching to it. It reports the proposed pin, resolves direct and transitive packages with the update resolver, and checks archives and conflicts. The SDK caches may fill. The project, lock files and SDK selection stay untouched. An older destination is rejected. A project with no pin can stay unpinned.

Preview shared dependencies first, then each flavor with `--flavor NAME`. A flavor preview uses the shared pins currently on disk. Save the original project and pin in version control before applying the changes. Set the desired `.moi-version`, run `moi update` with the same project, target and registry, then repeat for each flavor. Review the diff, rerun tests and keep the last working SDK installed. To roll back, restore the original files together.

Keep `.moi-version` and `moi.json` in the same commit. Install the [exact SDK](projects.md#pin-a-project-to-an-sdk) first. On a working branch, change the SDK pin, then run `moi deps . --offline` to check the existing graph. A missing download needs an online restore. A rejected SDK range needs a compatible package release.

`moi update` takes newer compatible stable releases for direct registry pins and resolves their exact dependencies. Preview, URL and local pins require an explicit update. Use `moi update NAME@VERSION` for an exact release. Build metadata distinguishes pins but never makes an update newer. For equal precedence, discovery sorts by the full version string in ascending order.

Update shared packages first. For each Android flavor, check both ABIs. Substitute your own flavor name for `store`.

```sh
moi update --flavor store --target arm64-v8a
moi deps . --flavor store --target arm64-v8a
moi deps . --flavor store --target x86_64
moi deps . --flavor store --target arm64-v8a --offline
```

If a flavor needs another version of a shared dependency, select a release that agrees with the shared pin or update its owner first. Each failed edit leaves `moi.json` untouched. To undo a multi-command migration, restore both files together and reopen the project with its original SDK. Builds never consult a live catalog to replace an incompatible pin.

### SDK ranges

`min` is inclusive and `before` is exclusive. Registry schema 2 is required. A prerelease SDK must match the prerelease minimum or a named entry in `candidates`. Build metadata is ignored for this comparison. Candidates must be unique prereleases inside the range.

```json
{"min":"2.0.0-beta.1","before":"3.0.0","candidates":["2.0.0-rc.1"]}
```

This example admits beta.1, the named rc.1 and stable 2.x versions. It excludes the alpha, beta.2, rc.2 and 3.0.0. Candidate opt-in lets release validation run against the same immutable archives. Verify the SDK before recommending it for deployment. A registry entry may narrow a native manifest’s range and targets. It cannot expand either.

## Images and barcodes

On moi 2.9 or newer, add only the operations your app needs. The commands below use the public registry so they work with the original 2.9.0 installer snapshot. The packages support all six targets.

```sh
moi add moi-imaging@0.3.0 --registry https://moi-meta.github.io/moi-registry/registry-sdk2.json
moi add moi-barcode@0.1.0 --registry https://moi-meta.github.io/moi-registry/registry-sdk2.json
```

Both use immutable [canvas bitmaps](canvas.md#exporting-artwork). A QR code can go straight to the display. To save one as PNG, compose the two packages.

```scheme
(import
  moi-barcode:barcode
  moi-imaging:imaging)

(defn qr-png [message]
  (imaging/encode (barcode/make-code :qr message 6) :png))
```

[moi-imaging](https://github.com/moi-meta/moi-imaging/tree/v0.3.0) normalizes EXIF orientation when decoding PNG, JPEG or WebP. For full resolution, set a pixel budget before allocating with `(imaging/decode bytes 1000000)`. It returns `#f` for rejected input. Reuse the result across frames.

[moi-barcode](https://github.com/moi-meta/moi-barcode/tree/v0.1.0) supports QR, Data Matrix, Code 128, EAN-8, EAN-13, UPC-A and UPC-E. Keep the blank border and scale in whole modules. Use `barcode/read-code` on bitmaps or `barcode/read-frame` on grayscale or RGBA rows with a byte stride. Only live camera use needs camera access. The app owns the camera and decides how often to sample it.

### Photo import and exact regions

[Darkroom](../examples/darkroom/) uses moi-imaging 0.3.0 to load a 1920 × 1280 PNG into a 384 × 256 preview. Use the live registry command above if your SDK snapshot predates this release.

```scheme
(import
  moi/canvas
  moi-imaging:imaging)

(defn preview [bytes]
  (let [photo (imaging/decode-to-fit bytes 400 1024 409600 12000000)]
    (case photo
      [(invalid) "Check the file for damage."]
      [(unsupported) "Choose a still PNG, JPEG or WebP."]
      [(over-budget) "Choose a smaller photo."]
      [else photo])))

(defn panels [background photo]
  (imaging/copy-regions background
    (list
      (imaging/region photo 0 0 32 32 8 4)
      (imaging/region photo 32 0 32 32 40 4))))
```

Width and height constrain the displayed image after EXIF orientation. The optional fourth argument reduces the result to fit that many pixels. The fifth rejects larger source images before decoding pixels. Defaults and maxima are 2,097,152 output pixels and 16,777,216 source pixels. The encoded limit is 16 MiB and each side can be at most 16,384 pixels. Smaller originals keep their size. Errors are truthy symbols, so check `canvas/bitmap?` or handle each result explicitly. Decode outside the drawing loop. [Codec memory measurements](testing.md#photo-import-and-exact-regions) show how progressive JPEG storage affects peak memory.

Each `region` specifies the source, x, y, width, height, destination left and top in integer pixels. Both rectangles clip together. Later entries replace earlier pixels exactly, even at zero alpha. Self-copies read the original bitmap. For a single rectangle call `(imaging/copy-region background photo 0 0 32 32 8 4)`. For transparency blending use `composite`. [Full contract](https://github.com/moi-meta/moi-imaging/blob/v0.3.0/README.md#exact-regions-in-030).

### Image adjustments

[Darkroom](../examples/darkroom/main.moi) compares each adjustment with the same original bitmap. All six procedures accept canvas bitmaps and return new ones. Processing is synchronous. Resize large previews before filtering and keep expensive work outside drawing callbacks. See [measurements and allocation limits](testing.md#image-adjustments).

```scheme
(import moi-imaging:imaging)

(defn overlay [photo mark]
  (let* [lighter (imaging/brightness photo 12)
         vivid (imaging/contrast lighter 1.15)
         detailed (imaging/sharpen vivid 0.6)]
    (imaging/composite detailed mark 16 16 0.8)))
```

Brightness adds a byte offset. Contrast scales RGB around 127.5. Sharpening preserves alpha. Use `(imaging/blur photo 4)` for a nine-pixel-wide box filter. Transparent colors have no weight, and the window shrinks at edges. `composite` places the second bitmap over the first and accepts negative offsets. For a channel swap, tint or alpha change, `imaging/color-matrix` accepts four rows of five values in one flat vector. See [arguments, examples and ranges](https://github.com/moi-meta/moi-imaging/blob/v0.2.0/README.md#image-adjustments-in-020).

## Bluetooth on desktop and Android

Use [moi-bluetooth 0.4.0](https://github.com/moi-meta/moi-bluetooth/tree/v0.4.0) on moi 2.10 or newer. The base install lets you list paired Classic devices, request pairing where supported and open secure RFCOMM connections. SDK 2.8 and 2.9 projects can keep the Android-only 0.2.0 pin.

```sh
moi add moi-bluetooth@0.4.0 --registry https://moi-meta.github.io/moi-registry/registry-sdk2.json
```

Add `--features discovery` for Classic discovery, `--features ble` for BLE scanning and GATT, or `--features ble,discovery` for both. On Android each scanning feature requires the [location assertion](#scoped-permissions). Only set `"androidNeverForLocation": true` when the app never uses scan results to infer physical location. Check runtime permissions separately.

Mount each service with a distinct key, wait for its ready event, then check adapter status. Match replies to the [command ID](native-views.md#binary-service-commands). A paused or unmounted owner releases its connection. Rediscover services and restore subscriptions after reconnecting. See the [BLE example](https://github.com/moi-meta/moi-bluetooth/blob/v0.4.0/tests/ble/main.moi).

To decide which actions to show, send `(bluetooth/capabilities! :radio)` to the mounted Classic service. Decode its matching successful reply with `(bluetooth/capabilities bytes)`. Classic reports `:paired-rfcomm` and may include `:pair` or `:settings`. The optional services report `:discovery` and `:gatt` on their own keys. Check adapter power and permission separately with `bluetooth/status!`.

- When the user selects a Classic device, stop discovery. If `:pair` is present, use `(bluetooth/pair! :radio address 60000)` to request OS confirmation with a 60-second timeout. The [Android example](https://github.com/moi-meta/moi-bluetooth/blob/v0.4.0/tests/pair/main.moi) shows the request and cancellation flow.
- When `:settings` is available, offer `(bluetooth/open-settings! :radio)`. A successful handoff only confirms that settings opened. macOS preview uses this path. Android 12+ needs `BLUETOOTH_CONNECT` for direct pairing. On Android 8–11 the base package uses settings unless the app already has `BLUETOOTH_ADMIN`.
- After returning, cancelling or timing out, refresh `(bluetooth/paired! :radio)`. The OS can finish pairing after the app stops waiting. Confirm the bond before opening a separate RFCOMM connection. See the [provider details](https://github.com/moi-meta/moi-bluetooth/blob/v0.4.0/README.md#pair-a-classic-device).

Windows uses WinRT. Linux requires BlueZ and system bus access. macOS preview uses IOBluetooth and CoreBluetooth. Its BLE scans return opaque UUIDs and the pairing flag is always false. Pass the scan identifier unchanged to `ble/connect!`. Use `bluetooth/status!` on the mounted key to check the adapter. `view/native-views?` describes visual embedding only.

## Optional packages for 2.3

These [catalog](https://moi-meta.github.io/moi-registry/) capabilities first shipped in 2.3. On 2.4 or newer, moi-network 0.6.0 offers independent `multicast`, `cost`, `tcp` and `tls` features. SDK 2.3 uses moi-network 0.1.0 and the separate moi-multicast 0.1.0 package. Earlier projects can keep their existing pins.

| Need | Add | Usage |
| --- | --- | --- |
| IPv4 datagrams or LAN discovery | [moi-network 0.6.0](https://github.com/moi-meta/moi-network) | Import `moi-network/udp`, `moi-network/interfaces` or `moi-network/discovery` independently. Poll without blocking and reply to the address returned with each packet. Validate peers and messages in your app. |
| Encrypted streams | [moi-network with tls](#authenticated-tls-clients) | Verify the server with platform or private trust. Optionally supply a client identity and reuse sessions. |
| Hostnames, TCP streams or cost policy | [moi-network with tcp or cost](#tcp-clients-and-network-cost) | Return a keyed effect from update. The worker owns each connection. |
| Android Wi-Fi multicast reception | [moi-network with multicast](#package-features) | Mount `multicast/listen` only during reception. It releases the Wi-Fi lease on pause or disposal. Leave it out of unicast apps. |
| Animated desktop pointers | [moi-cursors 0.1.0](https://github.com/moi-meta/moi-cursors) | Load PNG strips for semantic pointer shapes. Keep [system pointers](ui.md) as the fallback. |
| Android rewarded video | [moi-adivery 0.6.0](https://github.com/moi-meta/moi-adivery) | Mount `ads/rewarded` on an existing owner. Match a terminal event to the active serial before updating the app. A prepared event grants no reward. |
| Android audio interruptions or ordered tracks | [moi-playback 0.7.0](https://github.com/moi-meta/moi-playback) | Choose `playback/audio-focus!` before loading the Android platform player. Use the playlist controller for ordered transitions. |
| libmpv decoding | [moi-mpv 6.1.0](https://github.com/moi-meta/moi-mpv) | Pairs with playback 0.7.0. The optional Android focus policy applies to the system player. The decoder remains mpv 0.41.0. |

For a UDP listener, run `moi add moi-network`. A socket owns its port until closed. Read one packet per poll or bound the number you drain per frame. A return value of `#f` means the receive queue is empty.

```scheme
(import moi-network/udp)

(defn poll-echo [socket]
  (let [packet (udp/receive! socket)]
    (when (and packet (not (udp/socket-error? packet)))
      (udp/send! socket (vector-ref packet 0)
        (vector-ref packet 1) (vector-ref packet 2)))))
```

See the [two-sender test](https://github.com/moi-meta/moi-network/blob/v0.6.0/tests/probe/main.moi) for opening, polling and closing sockets and cancelling a discovery session. Prefer manual connection when networks filter discovery.

### Authenticated TLS clients

Use `moi add moi-network@0.6.0 --features tls` for protocols that need their own encrypted byte stream. Pass the original server name. A numeric address requires a matching IP certificate. For web requests use the SDK HTTP client.

```scheme
(import
  moi
  moi-network/tls)

(defn connection-info [client report cancelled?]
  (list (tls/version client) (tls/alpn client)))

(defevent update [state event]
  (on :connect []
    => (moi/with-effects "Connecting"
         (tls/perform :service "example.org" 443 connection-info '("http/1.1") 15 10 :auto)))
  (on :worker [:service :done info] => (format "Verified ~a" info))
  (on :worker [:service :failed reason]
    => (if (tls/failure? reason) (symbol->string (tls/failure-kind reason)) "Callback failed"))
  (on :worker [:service :timeout _] => "Timed out")
  (else => state))
```

The example requires HTTP/1.1 through ALPN. Omit the list and trailing options to accept no ALPN with a 30-second session and 10 seconds for DNS, connection and handshake combined. The worker starts application I/O only after system trust and identity checks. There is no plaintext fallback.

Keep the client on the worker. Use `tls/read!` and `tls/write-all!` with the TCP limits below. A clean TLS close yields EOF. Treat a truncated exchange as a failure. Cancel with the same worker key. The [package guide](https://github.com/moi-meta/moi-network/blob/v0.6.0/README.md#authenticated-tls-clients) explains stream sharing, failure kinds and runtime selection. The engine is absent when the feature is off.

#### TLS profiles and client identities

Create an endpoint profile when the native runtime starts. Pass it to subsequent workers. This [example](https://github.com/moi-meta/moi-network/blob/v0.6.0/example/main.moi) uses `(tls/profile "example.org" 443 '("http/1.1") 120)` for a two-minute reuse window. Use `(tls/perform-with :service profile connection-info 15 10 :auto)` in place of the one-shot effect above. A server may decline reuse. Use `tls/resumed?` to see the actual outcome. Read a response to process TLS 1.3 tickets.

For mutual authentication, pass the client certificates and key as DER bytevectors. For instance, `(tls/profile host 443 '() 0 #f (list leaf intermediate) key)` uses platform trust without session reuse. A nonempty CA list instead of `#f` replaces platform trust for this endpoint. Keep private keys out of assets, logs and application state. Clear the mutable PKCS#8 input on both success and failure. See the [ownership and trust rules](https://github.com/moi-meta/moi-network/blob/v0.6.0/README.md#tls-profiles-and-mutual-authentication).

Inspect `(tls/peer-chain client)` only on the owning worker. It returns fresh leaf-first copies and may omit the root. A resumed connection can report the original chain. To refresh trust, use `tls/forget-sessions!`. Cancel active keys and call `tls/dispose!` on logout or shutdown. An admitted connection can finish after disposal.

### TCP clients and network cost

The [echo client](https://github.com/moi-meta/moi-network/blob/v0.6.0/example/main.moi) sends four bytes to a loopback echo server at 127.0.0.1 port 9000. It accepts a reply split across reads, checks each byte and handles early EOF. The resolve and cost buttons work without a server. **Check TLS** is the only button that contacts example.org. From the project directory, use the public registry if your SDK snapshot predates the package.

```sh
moi add moi-network@0.6.0 --features cost,tcp,tls --registry https://moi-meta.github.io/moi-registry/registry-sdk2.json
```

Import `moi-network/tcp` and return `(tcp/perform :hello "localhost" 9000 handle 5 2 :auto)` from update with `moi/with-effects`. The session has five seconds including queue time, with up to two seconds shared by name resolution and all connection attempts. The worker calls `(handle client report cancelled?)`. Always keep the client on that worker. It closes on return or error. To stop it earlier, use `tcp/close!` there or return `(async/cancel :hello)` from update.

To list addresses without connecting, return `(tcp/resolve :addresses "localhost" :auto 3)`. The worker delivers `(worker addresses done ("::1" "127.0.0.1"))` for this example. The family defaults to `:auto` and the timeout to ten seconds. A lookup returns up to eight distinct addresses per family. Pass the original name directly to `tcp/perform` to connect while answers are arriving.

- Use ASCII hostnames or unbracketed IPv4 and IPv6 addresses. Numeric addresses bypass DNS. Both operations accept `:ipv4` or `:ipv6` to restrict the family. Automatic connections stagger IPv6 and IPv4 attempts and close the losing sockets before the callback. This is plain TCP without authentication or encryption.
- Cancel with the same worker key. OS lookups can outlive cancellation, so the resolver discards late answers and bounds concurrent native calls at eight. Check for `resolve` with `tcp/failure-operation`. Its failure kind is `lookup` for no usable address or `busy` for a saturated resolver.
- `tcp/read!` yields a nonempty chunk of up to the requested size (1 byte to 1 MiB) or an EOF object. Bound your message length and check `eof-object?` before decoding.
- `tcp/write-all!` accepts up to 16 MiB under one deadline. Its count records local acceptance. Require an application acknowledgement before marking a remote operation complete. On a failed write, use `tcp/failure?` and `tcp/failure-transferred` to inspect partial progress.
- A session deadline delivers a worker timeout event. An operation deadline delivers a failed event with a TCP condition. Progress may coalesce. The [package guide](https://github.com/moi-meta/moi-network/tree/v0.6.0#tcp-clients) covers defaults and worker limits.

For cost alone, enable `cost`, import `moi-network/cost` and return `(cost/perform :connection)` as an effect. Handle `(worker connection done value)` with `metered`, `unmetered` or `unknown`. Android adds ACCESS_NETWORK_STATE. Windows uses Network List Manager. Linux requires an explicit NetworkManager signal. macOS and unavailable signals yield `unknown`. Ask before large transfers when policy is unclear. Cost cannot establish connectivity.

## Create a library

A [package-defined form](extensions.md) is a regular exported Chez macro. Place optional `moi-editor.json` beside `moi-package.json` to supply signatures, examples and editing rules. Set an SDK minimum of 0.71.0 or higher for archives containing this file. Older versions stay available through their existing pins.

Put this in `Amounts/moi-package.json`.

```json
{ "name": "amounts", "version": "1.0.0" }
```

Create `Amounts/src/amounts.sls`.

```scheme
(library (amounts)
  (export add-tax)
  (import (chezscheme))
  (define (add-tax amount percentage)
    (+ amount (* amount (/ percentage 100)))))
```

Run `moi package Amounts --format library`. The command prints a path under `build/libraries/` and the archive’s SHA-256 digest. Copy the ZIP to `Counter/vendor/amounts-1.0.0.zip`. Keep the ZIP outside `assets/` so it does not ship with your app.

## Import it

Run `moi add Counter/vendor/amounts-1.0.0.zip --project Counter` from the parent directory. Inside a project, omit `--project`. Local paths are resolved from the current directory and saved relative to the project. An HTTPS URL needs `--sha256` with the digest from the publisher. Use `moi update path/to/new.zip` to replace an existing pin and `moi remove amounts` to remove it. Each command validates the resulting dependency set before replacing `moi.json`.

To make the same change by hand, add the following field to `Counter/moi.json`, replacing the placeholder with the 64 hexadecimal digits printed by the command.

```json
"dependencies": {
  "amounts": {
    "version": "1.0.0",
    "source": "vendor/amounts-1.0.0.zip",
    "sha256": "<digest>"
  }
}
```

Run `moi deps Counter` to check all pins without compiling. Add `amounts` to the import list in `main.moi`. `(amounts/add-tax 100 17)` now evaluates to `117`.

Only use trusted packages. The hash verifies the archive against the pin you supply. Scheme macros can execute during compilation. Concurrent downloads of the same archive verify the winning cache entry before reuse. HTTPS archives are cached by digest under `moi-cache/libraries` in the SDK. Local files are resolved relative to `moi.json`. A changed archive, incorrect version, namespace collision or missing requirement fails before compilation. When editing by hand, update the version, source and digest together.

## Rules

- Use lowercase ASCII names starting with a letter, followed by letters, digits or hyphens. The package owns its namespace. For example, `(amounts tax)` lives at `src/amounts/tax.sls`. Use only `.sls` files under `src/`. The framework and standard Scheme namespaces are reserved.
- A library can declare `"requires": {"amounts": "1.0.0"}`. Registry installs resolve these pins automatically. When adding a standalone ZIP, install its dependencies first or pass `--registry` to resolve them. A single exact version of each must satisfy all requirements.
- Include at most 512 entries and 8 MiB uncompressed per archive. Application builds copy each package’s `LICENSE` into `NOTICES.txt`. Packages cannot provide build scripts. Native plugins may contain the declarative inputs described below.
- `check`, `test`, `build`, `run`, `dev` and project releases use the same pins. Restart live development after changing dependencies. The [integration test](../tests/integration/libraries.ss) shows a project with two packages.

## Test dependencies

The [testing toolkit](testing.md#testing-an-app) ships with the SDK. Use `moi add NAME --dev` for additional test-only dependencies. `moi test` and `moi deps` verify the full graph. App builds, checks, live sessions and releases skip test-only archives before downloading or extracting them. Import test libraries from files in `tests/`. Updating a direct pin preserves its scope.

The lock records `dev: true` on explicitly requested test roots and recomputes `testOnly: true` on every pin reachable exclusively through them. An application dependency always wins if both scopes share a library. One exact version still has to satisfy both scopes. Remove and add a direct dependency to change its scope.

## Package assets

Declare individual public files relative to the package's `assets/` directory in `moi-package.json`. Both `moi publish` and `moi package --format library` include only listed files. Use the same names at every display scale.

```json
{ "name": "symbols", "version": "0.1.0", "assets": ["ui/dot.svg", "body.ttf"] }
```

In a `.moi` file importing `moi/canvas`, call `(canvas/svg "packages/symbols/ui/dot.svg" bounds tint)`. Use `canvas/asset-bytes` for raw data. The namespace is `packages/<package>/<declared path>`. Keep this path free in the app. Importing any library in that namespace activates its declared files and the required SVG or GIF decoder. An unimported dependency contributes no assets. Restart live development after changing asset imports. Project Android exclusions apply only to app assets.

Paths use lowercase ASCII letters, numbers, dashes and underscores with forward slashes. Begin each segment with a letter or digit. The [allowlist](../tools/cli/libraries.ss) includes fonts, pictures, audio and data. Packaging a font or a data format does not add a renderer for it. Linked files, duplicate declarations, unsafe names, missing files and extra archive assets fail verification. The existing per-package size and entry limits apply. Include any required notices in LICENSE.

## Native plugins

A package can expose a Scheme interface backed by C. Keep bindings under `src/` and add `LICENSE`, `native/plugin.c` and a `native` object to `moi-package.json`. A minimal manifest looks like this.

```json
{
  "name": "sample",
  "version": "1.0.0",
  "native": {
    "abi": 2,
    "sdk": { "min": "2.0.0", "before": "3.0.0" },
    "targets": {
      "windows-x64": {}, "linux-x64": {}, "macos-arm64": {}, "macos-x64": {},
      "android-arm64-v8a": {}, "android-x86_64": {}
    },
    "permissions": []
  }
}
```

The SDK range has an inclusive lower bound and an exclusive upper bound. Only list supported targets. Android permission names such as `android.permission.VIBRATE` are printed during verification and included when building the plugin. Runtime permission prompts remain the app's responsibility. The installer accepts no shell, Gradle or CMake instructions from a package. Only install trusted plugins. Native code runs with the application's privileges.

See [platform sources](plugins.md#platform-sources) for Windows C++, macOS Objective-C, Android Java and resource files, and system libraries.

Put shared C11 source and header files directly in `native/`, with optional platform files in `native/windows/`, `native/linux/`, `native/macos/` and `native/android/`. Use distinct lowercase file names. Include `moi_plugin.h` and define a `const MoiPluginV2 moi_sample_plugin` descriptor. Replace hyphens in the package name with underscores. In `init`, use `moi_plugin_bind` to register package-prefixed foreign procedures. The [header](../platforms/shared/include/moi_plugin.h) defines optional foreground, SDL event, redraw, draw, reset and shutdown hooks. The [integration test](../tests/integration/native-services.ss) creates a plugin from scratch.

An import of a library in the package's namespace activates its native code. An unused pin does not activate the plugin. Restart `moi dev` after changing the native dependency set. Run `moi deps MyApp --target windows` or select an Android ABI to check target support.

### Android plugin fields

Add an `android` object under `native` in an ABI 2 manifest. Continue declaring Java sources, resources and target ABIs as before. Packages can include this block even when an app has no flavors.

```json
{
  "maven": ["example.tiles:widget:1.2.0"],
  "constraints": ["example.tiles:common:1.1.0"],
  "repositories": {"example.tiles": "https://maven.example.org/releases"},
  "minSdk": 26,
  "compileSdk": 35,
  "initializer": "demo.tiles.Startup",
  "views": {"tile": "demo.tiles.Tile"},
  "metadata": {"demo.tiles.CLIENT": "$client"},
  "placeholders": {"widgetClient": "$client"},
  "permissions": ["demo.tiles.BIND"],
  "queryPackages": ["demo.tiles.service"],
  "queryActions": ["demo.tiles.SHOW"]
}
```

Coordinates here are illustrative. See [a real AAR dependency](../tests/fixtures/distributions/sample-ocean/moi-package.json). Every field is optional. The highest required minimum API wins, with a floor of 26. The installed compile SDK is 35. Applications can set `androidTargetSdk` to 35 or 36. Metadata and placeholder strings are literal or refer to a public distribution setting with `$`. Metadata values enter the manifest via generated placeholders. Invalid names, conflicting definitions and missing settings fail. AAR manifests still go through Android’s merger. Inspect them for additional permissions and exported components.

The [lock procedure](distribution.md#android-dependency-locks) covers explicit version selections for conflicting transitive modules and custom repository approval.

### Scoped permissions

With a native SDK minimum of 2.8.0, both `native.permissions` and `native.android.permissions` accept a mixture of names and objects. Keep custom permission namespaces in the Android block. A feature can contribute only the permissions needed when enabled.

```json
{
  "permissions": [
    {"name": "android.permission.BLUETOOTH", "maxSdkVersion": 30},
    "android.permission.BLUETOOTH_CONNECT",
    {"name": "android.permission.BLUETOOTH_SCAN", "usesPermissionFlags": "neverForLocation"}
  ]
}
```

Only claim `neverForLocation` for Bluetooth scanning when the application never derives physical location from the results. The app must explicitly set `"androidNeverForLocation": true` in `moi.json` or the selected flavor. This assertion can filter some beacons. A package cannot opt the app in. See [Android Bluetooth permissions](https://developer.android.com/develop/connectivity/bluetooth/bt-permissions).

Run `moi deps .` to review the selected packages. The build combines matching declarations and rejects conflicting limits or flags, including conflicts with plain names. Manifest entries do not grant runtime access. Check the merged manifest for contributions from third-party Android libraries.

Each `views` key names one [Android view provider](native-views.md) with a public no-argument Java constructor. Two packages cannot own the same key in one build. For an Android Java-only target with an initializer or view and no C API, omit the C descriptor. The SDK generates an empty ABI 2 descriptor. The [Grove package](../tests/fixtures/distributions/sample-grove) demonstrates this path. Application initialization and provider mounts are separate callbacks.

Android [release builds](distribution.md#shrinking-and-crash-reports) honor AAR consumer rules. moi also keeps selected plugin Java bridge classes and their nested classes by source path, plus staged Android resources that a plugin can look up by name. Match the Java filename and package path to the class. Put library rules in the AAR where possible. Starting with moi 0.65.0, two optional arrays under `native.android` cover specific gaps.

- `"keepClasses": ["demo.tiles.ReflectiveFactory"]` preserves the named class, its members and nested classes for JNI or reflection. Prefer ordinary Java references for statically reachable code.
- `"optionalClasses": ["demo.optional.UnusedAdapter"]` suppresses a missing-class warning for that exact type. Use it only after confirming the app never takes that optional code path. It neither installs the class nor makes a required dependency optional.

Both fields require fully qualified class names. Wildcards and raw rules are rejected. Set the package’s minimum moi version to at least 0.65.0 when using either field. Test each affected ABI and flavor in release mode.

### Pinned native archives

A native manifest may add `shared` archives and per-target `archives`. On macOS, map the regular file for each CPU to `runtime/libNAME.dylib` and load it from [the signed app bundle](plugins.md#platform-sources). Each is an array of objects with `url` (HTTPS ZIP, 7z on Windows or tar.gz on Linux and macOS), `sha256` and `files`. Map literal archive members to `include/path/name.h`, `notice/name.txt` or, for target-specific binaries, `runtime/name.dll` on Windows and `runtime/libname.so` on Android. Keep headers private to the package. Put any additional attribution and distribution terms in `LICENSE`. The build includes selected notices in `NOTICES.txt`.

Linux targets can map a regular file to `runtime/libexample.so.2` and list `"links": ["libexample.so.2"]`. Match the ELF SONAME. The executable loads these libraries from its adjacent `lib/` directory. Only explicitly mapped files are extracted. Archive symlinks are rejected for selected members.

Windows targets can specify `"exports": {"example.dll": ["example_init"]}` to link C imports with delay loading. Android targets can specify `"links": ["libexample.so"]`. Declare every runtime dependency that needs to ship, including libraries loaded indirectly. The CLI rejects conflicting names and checks binary architectures. Only imported plugins fetch archives for a build. Downloads are limited to 256 MiB and checked by digest on every use under `moi-cache/artifacts`. No package-supplied install commands run. Review native code and its dependencies as carefully as your own code.

## Android purchases and banners

The [live catalog](https://moi-meta.github.io/moi-registry/) offers six optional Android packages for arm64-v8a and x86_64. Each sample has a complete `moi.json` and `main.moi`. Use the matching store flavor from that sample. The commands below select versions for SDK 2.0.0. See the [previous versions](sdk-upgrades.md#package-migration-table) for 1.1.0.

| Package and sample | Install in the sample | Import | Purpose |
| --- | --- | --- | --- |
| [Google Play Billing](https://github.com/moi-meta/moi-google-billing/tree/v0.4.0/example) | `moi add moi-google-billing@0.4.0 --flavor play` | `moi-google-billing:billing` | One-time purchases, restoration and acknowledgement |
| [AdMob](https://github.com/moi-meta/moi-google-ads/tree/v0.4.0/example) | `moi add moi-google-ads@0.4.0 --flavor play` | `moi-google-ads:ads` | Fixed-size banners and Google UMP privacy options |
| [Café Bazaar](https://github.com/moi-meta/moi-cafebazaar-billing/tree/v0.3.0/example) | `moi add moi-cafebazaar-billing@0.3.0 --flavor bazaar` | `moi-cafebazaar-billing:billing` | One-time purchases and inventory restoration |
| [Myket Billing](https://github.com/moi-meta/moi-myket-billing/tree/v0.4.0/example) | `moi add moi-myket-billing@0.4.0 --flavor myket` | `moi-myket-billing:billing` | One-time purchases and inventory restoration |
| [Adivery](https://github.com/moi-meta/moi-adivery/tree/v0.6.0/example) | `moi add moi-adivery@0.6.0 --flavor myket` | `moi-adivery:ads` | Inline and docked banners or rewarded video with separate application and placement IDs |
| [Tapsell](https://github.com/moi-meta/moi-tapsell/tree/v0.4.0/example) | `moi add moi-tapsell@0.4.0 --flavor myket` | `moi-tapsell:ads` | Inline and docked mediation banners |

On moi 0.64.0, keep the 0.1.0 Adivery pin. When upgrading to 0.65.0, select 0.2.0 for its two optional MBridge declarations. The underlying Adivery SDK stays at 4.10.0.

Make sure each selected build can resolve its imports. Keep Android-only libraries out of shared desktop code. Myket needs an explicit `androidRepositories` entry for `ir.myket` at `https://maven.myket.ir`. Its billing SDK includes an advertising ID dependency even without a banner provider. Review the [dependency locks](distribution.md#android-dependency-locks) and merged permissions for each release.

Both billing packages use a keyed `billing/session` in a root stack. Send numbered requests from user actions and handle [native view events](native-views.md) in the reducer. Treat events as notifications and verify transactions independently before granting access. Use test accounts, test placements and vendor-specific consent flows when evaluating the samples.

## Desktop GPU layers

On moi 2.25.0 or later in the 2.x series, add [moi-gpu 0.4.0](https://github.com/moi-meta/moi-gpu/blob/v0.4.0/README.md) to a desktop project using `"renderer": "gpu"`.

```sh
moi add moi-gpu@0.4.0 --registry https://moi-meta.github.io/moi-registry/registry-sdk2.json
```

Import `moi-gpu/batch:batch` for [stable instance batching](https://github.com/moi-meta/moi-gpu/blob/v0.4.0/README.md#stable-instance-batching) in Scheme. `batch/group!` fills caller-owned counts and byte offsets for a packed instance stream. Keep order-sensitive draws separate. This import alone leaves out the GPU plugin.

Import `moi-gpu:gpu` to render. Check the driver and sample counts in `(gpu/capabilities)` before allocating a target. If the driver is unavailable, keep a fallback view. The [Facet viewer](https://github.com/moi-meta/moi-gpu/tree/v0.4.0/examples/viewer) builds [pipeline shaders](canvas.md#pipeline-shaders-for-packages), draws instances into a depth target and places the result between canvas layers. Rebuild stale resources after a reset and release owned handles on close. The SDK owns the device.

For [compute](https://github.com/moi-meta/moi-gpu/blob/v0.4.0/README.md#compute), compile a [kernel](shaders.md#compute) and submit packed `vec4` records with `gpu/dispatch!`. To keep intermediate records on the GPU, upload to a [`:storage` buffer](https://github.com/moi-meta/moi-gpu/blob/v0.4.0/README.md#resident-storage), chain `gpu/dispatch-into!` passes between distinct buffers and start `gpu/download!` on the last one. Poll `gpu/read-result!` on later frames and release the job after completion or cancellation. [Canvas image filters](shaders.md) work with the SDK alone.

## Short sound effects

Run `moi add moi-sound` and place a short WAV file at `assets/sounds/complete.wav`. The [plugin](https://github.com/moi-meta/moi-sound) uses SDL3 directly and works independently of the media packages. Preload a clip on the app thread, then start a voice in response to a user action.

```scheme
(import moi-sound:sound)

(def clip (sound/load "sounds/complete.wav"))
(def effects (sound/group 'effects))

(defn confirm! []
  (when clip
    (sound/play! clip :group effects :volume 0.55)))
```

Each call starts a separate voice. Keep the handle to stop or fade a loop, and use `(sound/mute! effects)` to silence the group. Loading and playback can return `#f`, so the UI should still work when audio is unavailable. Use `(sound/unload! clip)` when the clip is no longer needed. [Daybreak](../examples/daybreak/main.moi) loads on opt-in and releases the clip on opt-out.

[moi-sound 0.5.0](https://github.com/moi-meta/moi-sound/blob/v0.5.0/README.md) also accepts interleaved PCM. If your SDK snapshot predates this release, install it from the live registry.

```sh
moi add moi-sound@0.5.0 --registry https://moi-meta.github.io/moi-registry/registry-sdk2.json
```

For example, `(sound/load-pcm samples :f32le 32000 2)` copies a bytevector of little-endian stereo floats. Use `(sound/bank clips)` to cycle through a list of loaded clips or `(sound/bank clips :random 42)` for reproducible selection. Keep the clips loaded while using the bank. Only successful calls to `play!` advance it.

The default mixer rejects new starts when all 32 voices are busy. Use `(sound/capacity! 64)` and `(sound/limit! effects 12)` to adjust global and group limits. An incoming cue can opt into replacement with `:priority 10 :replace :lowest-priority`. Higher priorities, loops and paused voices are protected. Inspect `(sound/voice-statistics effects)` for active, rejected and replaced counts. To freeze a group, call `(sound/pause! effects)` and pass a second argument of `#f` to resume. Use `(sound/stop! effects)` to end the whole group.

## Upgrading native plugins

From SDK 0.73.0, all native packages must use [plugin ABI 2](plugins.md#migrating-a-native-plugin). The active catalog excludes older Spectrum and Swatches versions. Use a named update for the direct dependency, since a batch update skips versions absent from the catalog.

- For Swatches, run `moi update moi-swatches`. Swatches 7.0.0 brings in Spectrum 5.0.0 automatically.
- For Spectrum alone, run `moi update moi-spectrum`. If both packages are direct pins, run `moi update` to upgrade both together.
- For mpv, run `moi update moi-mpv`. Version 6.1.0 pins moi-playback 0.7.0. If both are direct registry dependencies, use `moi update` to upgrade them together. Projects using playback alone can run `moi update moi-playback`.

Run `moi deps .`, review the new pins, then restart the development host. No Scheme API changes are needed for these upgrades from SDK 0.72.0. The [previous catalog](https://github.com/moi-meta/moi/blob/v0.72.0/registry/registry-v1.json) and published archives remain available.

## Migrating media projects

Since SDK 0.46.0, playback and metadata are independent packages. The SDK includes the provider interface and compatibility imports. The native implementations come from signed package releases.

| To use | Run in the project | Import in a `.moi` file |
| --- | --- | --- |
| Tags, directory listing and cover art | `moi add moi-metadata` | `moi-metadata:metadata` |
| The Windows or Android player | `moi add moi-playback` | `moi-playback:playback` |
| libmpv on Windows, Linux, macOS or Android | `moi add moi-mpv` | `moi-playback:playback` and `moi-mpv:mpv` |

```scheme
(import
  moi-playback:playback
  moi-metadata:metadata
  moi-mpv:mpv)
```

For Scheme libraries, use `(prefix (moi-playback) playback/)` and `(prefix (moi-metadata) metadata/)`. Change the prefix on `display-name`, `directory-entries`, `media-tags`, `cover-art` and `cover-rgba` to `metadata/`. Keep file and folder selection, playback and video calls under `playback/`. Keep playlist and subtitle policy in the application. See [Sona](../examples/sona).

Add explicit dependencies for `moi-playback` and `moi-metadata` as needed. Linux and macOS also require a playback provider. [Sona](../examples/sona/moi.json) pairs moi-mpv 6.1.0 with moi-playback 0.7.0. See the [package migration table](sdk-upgrades.md#package-migration-table) for both SDK lines.

Use `moi add moi-mpv@6.1.0` for the [moi-mpv package](https://github.com/moi-meta/moi-mpv) with 2.3. Use 6.0.0 for SDKs 2.0–2.2. Use 5.0.0 on moi 1.1 and 4.0.0 on moi 0.85 and 1.0. Keep 3.2.2 on SDKs 0.71–0.84 and moi-mpv 3.2.0 on SDKs 0.54–0.70. Use moi-mpv 3.0.0 on SDKs 0.46–0.53. It depends on moi-playback and works without moi-metadata. Restart the development host after changing native packages.

Starting with moi 0.61.0, the registry lists only the current package names. Before upgrading, use your previous SDK to remove old direct pins for `mpv`, `swatches`, `spectrum` and `moi-test`. If you already upgraded, remove those entries and their unused indirect pins from `moi.json` together. Review flavor-specific dependencies too. The CLI no longer resolves `sdk:` sources.

Add the replacements with `moi add moi-mpv`, `moi add moi-swatches` or `moi add moi-spectrum` as needed. Swatches includes Spectrum. Import `moi-mpv:mpv`, `moi-swatches:swatches` and `moi-spectrum:spectrum` to preserve the call prefixes. Tests import `(open moi/test)` and `moi/test/screen` with no extra pin. Use `screen/text` with `expect` for labels and compare `screen/pixel-differences` with zero for images. Run `moi deps` and commit the reviewed project file.

The [registry snapshot](../registry/registry-v2.json) supports offline discovery. For a live lookup on SDK 2, use `moi search --registry https://moi-meta.github.io/moi-registry/registry-sdk2.json`. SDKs 0.85 through 1.1 keep their [previous index](https://moi-meta.github.io/moi-registry/registry-v2.json). Both use schema 2. Older SDKs cannot parse a prerelease minimum combined with named candidates. Package archive hashes are SHA-256 digests of the ZIP bytes. Native archives are separate downloads. The first build fetches only the headers and selected ABI. Only one plugin may provide `moi.playback` at a given revision. See [playback providers](plugins.md#playback-providers).

To return to system playback on Windows or Android, remove calls to the decoder, drop the `moi-mpv:mpv` import, run `moi remove moi-mpv` followed by `moi add moi-playback` and rebuild. Platform codecs and available features vary by device.

## Authoring

See [Write and publish a moi package](plugins.md) for Scheme, UI and native templates, the plugin lifecycle, reproducible archives and GitHub Releases.

## Current view imports

For new applications use `moi/view` and `moi/view/tree`. The editor and `moi lint` flag retired imports in `.moi` code, including aliases and nested import sets. The SDK keeps older Scheme libraries for existing immutable package releases.

Swatches 7.0.0 uses `moi/view`. Use `moi update moi-swatches` and review the changed dependency pins.

## Localized numeric input

[moi-i18n 0.7.0](https://moi-meta.github.io/moi/v2.11.0/#moi-i18n@0.7.0)
works on all six targets with stable moi 2.x. Use the live registry when
your SDK snapshot predates the package.

```sh
moi add moi-i18n@0.7.0 --registry https://moi-meta.github.io/moi-registry/registry-sdk2.json
```

```scheme
(import moi-i18n:i18n)

(defn submitted-amount [locale text]
  (let [n (i18n/parse-number locale text)]
    (and n (<= 0 n 10000) n)))

(submitted-amount :fa "۱٬۲۳۴٫۵۰")  ; 2469/2
(submitted-amount :en "12,34")      ; #f
(i18n/number-text :ar 2469/2 2)     ; "١٬٢٣٤٫٥٠"
(i18n/ascii-digits "A۰١2")          ; "A012"
(i18n/localize-digits :fa "A-007")  ; "A-۰۰۷"
```

Keep the field's draft as text. On submission, `parse-number` returns an
exact integer or rational, including zero, or `#f` for an incomplete,
malformed or oversized field. Apply range and unit rules in your app.
Use `number-text` for display with a chosen number of decimal places.

- You can mix Latin, Persian and Arabic-Indic digits. All locales accept
  `1,234.50` and `.5`. Persian and Arabic also accept `۱٬۲۳۴٫۵۰` and `٫۵`.
  Stick to one separator convention in a field. After the first group of
  one to three digits, each group needs three digits.
- Use a single optional `+`, `-` or `−`. Surrounding whitespace counts
  toward the 4,096-character limit. The [full grammar](https://github.com/moi-meta/moi-i18n/blob/v0.7.0/README.md#localized-numeric-input)
  covers direction marks. Exponents, suffixes and a trailing decimal point
  fail validation.
- For identifiers or search, the digit converters preserve other
  characters and leading zeroes. They can return the original string.
  [Folio](../examples/folio/folio/model.moi) folds both search keys and
  queries, leaving the stored title and body intact.

## Markdown previews

On Windows and Android with SDK 2.11.0 or later, run `moi add moi-markdown@0.1.0-preview.7`.
Import `moi-markdown:markdown` and put `(markdown/preview :article body)` in a vertical
scroll view. Headings, paragraphs and lists wrap by word. Fenced code keeps
indentation and explicit breaks, with [grapheme wrapping](views.md#multiline-text)
on narrow screens. See the [Report fixture](../tests/ecosystem/main.moi) and
[package reference](https://moi-meta.github.io/moi/v2.11.0/#moi-markdown@0.1.0-preview.7).
Existing pins to 0.1.0-preview.6 continue to resolve on earlier 2.x SDKs.
