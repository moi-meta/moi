# Frame updates and fixed simulation steps

Import `moi/frame` to update a canvas or a UI model before presentation. [Stride](../examples/stride/main.moi) runs a 60 Hz simulation. Hold Space or the left mouse button to accelerate the marker. A tap increments the counter once. The readout shows how much simulation time the app skipped after a stall.

## Schedule an update

Return a command with [moi/with-effects](runtime.md#effects-and-timers). Each key is a symbol local to this run of the app.

| Command | Behavior |
| --- | --- |
| `(frame/request :preview)` | Send one frame event. Request again from the handler to continue. |
| `(frame/every :world)` | Send an event on each presentation opportunity until cancelled. |
| `(frame/cancel :world)` | Remove the request or subscription. An absent key is harmless. |
| `(frame/redraw)` | Repaint once, even with an unchanged model. No update event is generated. |

Handle `(frame key now dt)` in the update function. Both numbers are in seconds. The active clock starts at zero on the first foreground poll. `now` is monotonic. `dt` measures time since registration or the previous event for this key. It can be zero. Background time and time spent viewing live history are excluded. Pausing preserves subscriptions. A late frame carries the full elapsed time in one event.

- Repeating the same command for a key coalesces requests and preserves its clock. Switching between one-shot and recurring delivery replaces the registration. Timer keys are independent. Avoid the custom event name `frame` when subscribing.
- The loop takes a snapshot of due keys before routing input. Input, due timers and the ordinary message batch run before frame handlers. A handler can cancel a later key in this snapshot. New registrations wait for another poll. A one-shot is removed just before its callback.
- All frame handlers in a poll share one timestamp and a single presentation. A frame event requests a paint even if the model stays the same. Resize, UI animation and additional redraws can also paint the model. Advance the simulation and trigger sounds in updates so these paints are harmless.
- The main SDL renderer paces the loop through vertical synchronization when enabled. Otherwise the loop targets 60 Hz, sleeps between deadlines and skips missed slots. The actual rate depends on the platform and workload. Use a [timer](runtime.md#effects-and-timers) for work on an independent schedule. Cancelling the last frame removes its wakeup.

## Advance a simulation

Call `(frame/advance hz limit carry dt)` once per update. It returns an immutable batch recognized by `frame/batch?`. The helper has no clock or mutable state and works in host tests. Use positive exact integers for the simulation rate and maximum steps per update. Give finite nonnegative seconds for both time arguments. Start with zero carry, then pass the previous remainder. Reset carry when changing the simulation rate.

| Batch query | Result |
| --- | --- |
| `frame/steps` | Number of updates to run, from zero to the limit. Each advances by exactly `1 / hz` seconds. |
| `frame/remaining` | Unused seconds below one step, carried into the next call. |
| `frame/alpha` | Fraction in [0, 1) for drawing between previous and current simulation states. |
| `frame/discarded` | Whole-step seconds skipped by the limit in this batch. Keep these out of the next call. |

At 60 Hz, two 120 Hz frames together advance one step. With a limit of four, a one-second stall advances four steps and discards 56/60 seconds. A pre-existing half step of carry remains a half step. Exact inputs use exact arithmetic. Near an integer step boundary the helper rounds inexact results within 1e-10 of a step to tolerate floating-point drift.

## Sample input once

Use `(input/watch! id :consume #f)` to sample [keyboard and mouse input](input.md) in the frame update. The last argument disables separate input notifications. When consuming Escape, give the user a way to quit.

Read one snapshot per update. Hold on to a fresh press until the first simulation step can use it. Use held state for every step during catch-up. Clear pending actions on focus loss, suspension and overflow. The [Stride model](../examples/stride/stride/model.moi) combines multiple pending presses into one. Keep an ordered queue of edges instead if every press matters.

Run `moi test examples/stride` to exercise the [input cases](../examples/stride/tests/model.moi). See [runtime verification](testing.md#frame-scheduling) for the cadence and lifecycle checks.
