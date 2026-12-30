# Keyboard and mouse input

Import `moi/input` for direct access to a window's keyboard and mouse. The SDK links it automatically, including through another library. There is no package to install. Use [UI commands](ui.md#keyboard-commands-and-focus) for ordinary shortcuts, text controls for composed text and [gamepads](services.md#clipboard-and-controllers) for controller input.

[Ink](../examples/ink/main.moi) draws from a drag, clears with C or right-click and cancels the stroke on focus loss. Run `moi run examples/ink --target windows` from the SDK checkout. Use the local launcher and the appropriate desktop target.

## Choose a window and routing mode

Call `(input/watch! id mode)` during an update, usually at startup. Get the primary ID from `(window/primary)` or use the ID returned by [window/open!](windows.md). Native operations run on the application thread. A watch lasts until disabled or the window closes. The call returns false for a closed window or allocation failure.

| Mode | Routing |
| --- | --- |
| `'observe` | Collect input and preserve ordinary routing, including canvas taps, UI commands and secondary window events. |
| `'consume` | Own the window's keyboard and mouse events. A canvas can handle Escape itself. Provide a way to leave the app. |
| `'off` | Release pointer modes, discard pending samples and stop delivery. |

Native plugins still get first refusal on primary key and mouse events. A plugin that consumes a key prevents it reaching the watch. Secondary windows retain their own routing. Focus changes, touch, text composition, accessibility actions and Android Back keep their normal paths. Synthetic mouse events from touch are ignored. Use observe while editing text. Consuming physical keys or clicks would prevent controls receiving navigation or pointer actions.

The default notification is `(input id)` in the update function. Several events can share a notification. Read once with `(input/snapshot! id)`. An earlier read can drain a pending notification. For a simulation that already ticks, use `(input/watch! id 'consume #f)` to disable notifications and sample once per update. Neither mode starts a timer. Do not drain input while painting.

## Read one sample

A snapshot is independent of later reads. A closed or unwatched ID returns `#f`. An idle watched window returns a snapshot with an empty event list. `input/focused?`, `input/x` and `input/y` report keyboard focus and the last logical pointer position. Until a pointer position is available, both coordinates are zero.

Cache a physical key with `(input/scancode "W")` or `(input/scancode "Left Shift")`. SDL returns a layout-independent location and an unknown name gives `#f`. Use a valid scancode or a button symbol such as `'left`, `'middle`, `'right`, `'x1`, `'x2` or `'mouse-6` through `'mouse-32` with these queries.

| Query | Meaning |
| --- | --- |
| `(input/held? sample code)` | Down at the end of the sample. Held state starts empty and follows events received since watching began. |
| `(input/pressed? sample code)` | At least one fresh press since the previous read. Auto-repeat is excluded. |
| `(input/released? sample code)` | At least one release since the previous read. |

A short click can set both edge flags while held is false. Use `(input/events sample)` when order or the number of presses matters. If an update runs multiple simulation steps, apply a press once. Carry it forward if no step runs.

- `input/event-kind` gives `key-down`, `key-up`, `button-down`, `button-up`, `motion`, `wheel`, `focus-lost`, `focus-gained`, `suspend` or `overflow`. `input/event-time` is the SDL timestamp in seconds.
- Key events supply `input/event-scancode`, the logical SDL keycode in `input/event-key` and `input/event-repeat?`. Button events supply `input/event-button` and `input/event-clicks`. Unrelated fields return `#f`. `input/event-modifiers` lists active modifier symbols. Key events use the event's modifiers and mouse events use SDL state at dispatch.
- Pointer events supply `input/event-x` and `input/event-y` in logical canvas coordinates. Motion deltas use `input/event-dx` and `input/event-dy`, positive right and down. Wheel deltas use the same fields in fractional steps, positive right and up. Consecutive motion with the same device and modifiers keeps the last position and adds the deltas.
- Each window holds up to 256 records. On overflow, the watch discards the backlog, clears held state, releases pointer modes and queues `overflow` before the new event. `input/dropped` counts records discarded by overflow since the last read. Focus loss, hiding, minimizing and suspension also discard stale actions. Cancel any application-owned drag or pending action on these resets.

## Coordinates and pointer control

SDL applies the renderer's scale and logical presentation. For a second, app-defined letterbox, `(input/content-point viewport 1280 720 x y)` maps a logical point into centered 1280 × 720 content fitted inside a layout rectangle. It returns an `(x . y)` pair. Recompute the viewport after resize and check the bounds before starting a selection. Coordinates outside the content stay outside so dragging beyond an edge works.

Use `(input/capture! id #t)` during a drag and release with `#f`. For continuous mouse motion use `(input/relative! id #t)` and the deltas. Use `(input/cursor-visible! id #f)` to hide the cursor. Restore it with `#t`. These operations need a watched desktop window and may fail without focus or backend support. Check the returned boolean. A reset or closing the watch releases its pointer modes.

See the [capability matrix](capabilities.md#platform-matrix). Android hardware keyboard and mouse events are experimental. The three desktop pointer controls return `#f` on Android.
