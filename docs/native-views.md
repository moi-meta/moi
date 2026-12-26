# Native services and Android view providers

Use a native view when an installed SDK owns a real Android control. For ordinary labels, fields, animation and scrolling, [moi views](ui.md) keep the same rendering and input behavior across platforms. The Android adapter is experimental. It is absent unless a selected package declares providers. Windows, Linux and macOS have no embedded view backend.

## Services without a view

On any target attach a provider to an owner using `(view/native-service :device "test-echo" "hello" owner)`. Send commands from a handler after the provider reports readiness. `view/native-views?` tests visual embedding only. It remains false on desktop.

### Desktop providers

Declare `"services": ["test-echo"]` in each supported desktop target with a minimum SDK of 2.10.0. Export `const MoiDesktopService moi_service_test_echo` with C linkage. Replace hyphens with underscores. Keep the ordinary ABI 2 plugin descriptor. See [the header](../platforms/shared/include/moi_service.h) and [fixture](../tests/fixtures/desktop-service/native/echo.c).

The SDL thread calls `open`, then optional `update` with settings and direction, `command`, optional `cancel` and `active`, and finally `close`. Copy borrowed arguments and dispatch blocking work to workers. Return a non-null state from `open`. Use `moi_service_emit` for best-effort events and `moi_service_reply` exactly once per command. Both copy data and can run on a worker. Deadlines use elapsed SDL time, including queueing, and wake an idle loop. Cancellation and expiry retire the ID before calling the provider. Stop outstanding work on close. A new owner never receives an old mount's events.

### Android providers

For billing, music or a Wi-Fi multicast lease, attach a provider to an existing owner with `(view/native-service :music "soundtrack" settings page)`. The modifier creates no layout, hit-test, focus or accessibility node. Use one distinct service key per scene. Keep the owner keyed and mounted while the work is active. The reducer receives `(native-service key kind data)`.

Register the class through the same Android `views` factory. Implement [MoiService](../platforms/android/app/src/views/java/org/moi/scheme/MoiService.java) with `attach(Activity, Channel)` instead of returning a child. Configuration, pause, resume, configuration changes and disposal follow the provider lifecycle below. Skip `ready` and size notifications. Up to 64 combined providers share the scene limit. Removing the owner, changing provider or recreating the host invalidates old channels.

Android coalesces scene snapshots. Use settings for the latest desired state. Existing providers that encode actions in settings must still deduplicate requests and await terminal replies. Use the command channel for new actions.

## Binary service commands

Attach a provider using `view/native-service`. Wait for its configuration or ready event before submitting work. Call `view/service-command!` on the app thread, preferably in an effect. The key must already be in the last published tree. The first `start` event precedes that tree.

```scheme
(defn read-device [send!]
  (let [id (view/service-command! :reader "read" (bytevector 0 255) 5000)]
    (send! (if id (list :started id) '(unavailable)))))

(defevent update [state event]
  (on :read [] => (moi/with-effects state read-device))
  (on :service-reply [:reader id status bytes]
    => (handle-result state id status bytes))
  (else => state))
```

The host copies the bytes before returning. Names use 1–64 visible ASCII characters without spaces. A positive integer identifies an accepted command. A missing mount, unavailable backend, wrong thread or full queue returns `#f` without submitting. Malformed commands raise an error. Each direction accepts up to 1 MiB per command. Split larger data into chunks and wait for acknowledgments to bound memory. Sixteen shared slots reserve terminal capacity separately from ordinary notifications.

Override `MoiService.command(String name, byte[] input, Request reply)`. Android calls it on the UI thread in submission order. Send expensive work to a bounded executor. Completion can arrive in any order. The first terminal result wins. A provider without an implementation returns an error. See the [Java example](../tests/fixtures/distributions/sample-ocean/native/android/java/demo/ocean/Monitor.java) and [app-side stress test](../tests/fixtures/distributions/app/main.moi).

| Provider action | Reducer status | Payload |
| --- | --- | --- |
| `reply.succeed(bytes)` | `done` | A copy of the binary result |
| `reply.fail(message)` or handler exception | `error` | UTF-8 diagnostic, possibly empty |
| `view/cancel-service-command!` wins | `cancelled` | Empty bytevector |
| Deadline expires | `timeout` | Empty bytevector |

Timeouts use Android UI uptime, including queue wait, from 1 to 600000 ms. A blocked main thread delays timeout delivery. `view/cancel-service-command!` takes a request ID and returns whether a cancellation was queued. Completion can win the race. Override `cancel(long id)` to interrupt work and check `reply.active()` before continuing. On removal, the host invalidates the mount, interrupts pending work and suppresses stale replies. Also release resources in `close()`. Process death has no delivery guarantee. A timeout or disconnect can leave an external action in an unknown state. Confirm durable actions independently before retrying.

## Choose a placement

| Need | Use | Layout owner |
| --- | --- | --- |
| An inline widget or a map in a scrolling column | `(view/size 220 50 (view/native-view :preview "tile" "day"))` | The tree allocates an ordinary rectangle. The platform child sits above the SDL pixels there. |
| A floating Android control | Place a sized `view/native-view` in a `view/stack` using `view/at`. | The stack reserves no extra sibling space. Keep the area underneath clear of other actions. |
| A footer which only occupies space after loading | `(view/native-dock :footer "tile" "day")` as a child of a root stack | The marker has zero size. Android measures the provider and reserves the actual bottom strip outside the SDL surface. Only one dock can be mounted. |
| A platform dialog or checkout flow | A provider may present its own Android dialog from the current activity. | The provider must dismiss it and release callbacks on close. A dialog is a separate Android window. |
| A composited texture, shader, shared transition or video surface | [Canvas](canvas.md) or a specialized rendering plugin | An Android child cannot be sampled as part of the SDL scene. |

Check `(view/native-views?)` to choose a fallback before creating elements. It reports whether the compiled host includes the adapter. An unknown provider emits an error. For two products with the same UI, let each package register the same logical name and use [one flavor per provider](distribution.md#distribution-flavors). Never select both owners.

The first argument is a stable key within its parent. Use distinct keys when your reducer must tell events apart. The second and third arguments are a provider name and a public settings string. For structured settings encode JSON. Pass the application’s palette or other preferences explicitly. The host forwards the resolved RTL flag. Changing settings updates an existing mount. Moving a keyed sibling preserves it. Removing it, changing provider or changing placement invalidates its channel. Reusing the same key later creates a fresh instance.

```scheme
(defevent update [model event]
  (on :native-view [key kind data width height]
    => (handle-widget model key kind data width height))
  (else => model))
```

Events enter the usual app-thread reducer. `kind` and `data` are strings. The host uses `"size"` for changes in full size, rounded to integer Android dp, and `"error"` for provider failures. Other events carry zero sizes. Inline sizes describe the allocated box before clipping. Use explicit constraints for inline views. A provider with an asynchronous natural size can send an event and the reducer can update the next layout. Keep side effects out of the view function.

## Implement a provider

Declare both the Java source path on each supported Android target and a mapping such as `"views": {"tile": "demo.ocean.Tile"}` in [native.android](libraries.md#android-plugin-fields). The CLI generates a factory with direct constructor calls only for selected providers. A class must implement [MoiView](../platforms/android/app/src/views/java/org/moi/scheme/MoiView.java) with a public no-argument constructor. See [the working implementation](../tests/fixtures/distributions/sample-ocean/native/android/java/demo/ocean/Tile.java).

1. `mount(activity, channel)` returns one unattached Android View. It runs after SDL installs content in the started activity. Set a natural or explicit pixel size for docks. Convert dp with the current density. For inline views the host assigns the size.
2. `update(settings, rtl)` runs on first configuration and changes. Call `channel.ready(true)` after a successful load. Use `ready(false)` on failure or to release dock space while retaining the provider. Inline visibility leaves its layout box intact. Remove the element to release that space.
3. `resume`, `pause` and `configurationChanged` follow activity lifecycle and configuration. Recompute density-dependent sizes in the last callback. A hidden or clipped child remains mounted. Android can kill a process without calling close. Keep durable state outside the view.
4. `close()` follows invalidation on removal or destruction. Cancel work, remove listeners and discard activity, child and dialog references. Keep long-lived workers independent of activities. A channel holds a weak reference to its slot. `alive()` is a hint, never a lifetime guarantee.

Provider methods run on Android’s UI thread. From workers use `channel.onUi(work)` for short UI work. It rejects a closed channel or more than 32 pending jobs per instance. Queued work is canceled on removal. `channel.emit(name, data)` returns false on disposal, overflow or invalid length. Names have at most 64 UTF-16 units. The encoded JSON message must fit in 4095 UTF-8 bytes. The event queue has 32 slots per process. Coalesce progress notifications and retain authoritative state separately. The API does not guarantee delivery of purchases or other durable transactions. No worker calls Chez. A wakeup triggers the SDL thread, which rejects events from retired instances.

## Geometry and interaction limits

- Only changed snapshots cross JNI. The sender coalesces pending layouts on the way to Android. A scene has at most 64 views and 256 KiB. Settings have at most 8192 Scheme characters. A native view can lag a moving SDL frame.
- The host clips inline controls to their scroll and explicit clip ancestors, surface coordinates and usable window edges. Native children receive Android touch, focus, accessibility and gestures directly. There is no synthesized duplicate actionable node. Nested native scrolling, cross-layer keyboard traversal and TalkBack reading order require app-specific testing.
- Inert or disabled native nodes are hidden, including a modal’s underlying page. Arbitrary SDL siblings cannot draw above an Android child. Hide the child during a custom transition if it must pass behind SDL. Rounded clips, affine transforms, opacity, glass sampling, offscreen captures and SurfaceView composition are unsupported. No renderer-specific texture access is required.
- The dock clears system bars, cutouts and mandatory gestures on API 30+. Ordinary back-swipe regions remain tappable. It collapses during keyboard display, on pause and when it cannot fit. Inline children are clipped against the IME. API 26–29 use the visible window frame and a keyboard estimate. Read the resulting [surface-relative insets](ui.md) once. Do not subtract the dock height or the bottom system bar again.
- The [example and verification steps](../tests/fixtures/distributions/README.md) use synthetic buttons. Provider-specific advertising, billing, privacy, policy and credential handling stay outside the framework.
